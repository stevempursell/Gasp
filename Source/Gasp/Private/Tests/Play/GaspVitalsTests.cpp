// Tests for the suit vitals (backlog F6). The model tests drive FGaspSuitVitals directly; the rest build a headless
// game world with the rig and the player (GaspPlayTestWorld.h) and tick it at 60 Hz, so they read the activity, the
// air and the canisters the game itself produces.

#include "GaspPlayTestWorld.h"

#include "Camera/CameraComponent.h"
#include "Play/Build/GaspBuildToolComponent.h"
#include "Play/Player/GaspPlayerCharacter.h"
#include "Play/Vitals/GaspO2Canister.h"
#include "Play/Vitals/GaspSuitVitals.h"
#include "Play/Vitals/GaspVitalsComponent.h"
#include "Play/Vitals/GaspVitalsTuning.h"
#include "Sim/GaspAtmosphere.h"
#include "Sim/GaspBuoyancyTuning.h"

#if WITH_DEV_AUTOMATION_TESTS


namespace
{
	/** The air where L_Deck's rig and the test rig fly, from the atmosphere model, as the component reads it. */
	FGaspAmbient VitalsDeckAmbient()
	{
		return UGaspVitalsComponent::SampleAmbientAt(GaspPlayTest::RigStart.Z);
	}

	FGaspAmbient VitalsAmbientAt(double Kelvin)
	{
		FGaspAmbient Air;
		Air.Temperature = Kelvin;
		return Air;
	}

	/** Runs whole seconds of fixed steps on the model. */
	void VitalsRunSeconds(FGaspSuitVitals& Vitals, double Seconds, EGaspActivity Activity, const FGaspAmbient& Air)
	{
		const int32 Steps = (int32)FMath::RoundToInt(Seconds / GaspVitalsTuning::FixedStep);
		for (int32 Index = 0; Index < Steps; ++Index)
		{
			Vitals.Step(Activity, Air);
		}
	}

	bool VitalsBitIdentical(const FGaspSuitVitals& A, const FGaspSuitVitals& B)
	{
		return A.OxygenKg == B.OxygenKg && A.WaterLitres == B.WaterLitres && A.SuitTemperature == B.SuitTemperature
			&& A.BatteryJoules == B.BatteryJoules && A.Health == B.Health && A.HypoxiaSeconds == B.HypoxiaSeconds
			&& A.StepCount == B.StepCount && A.DeathCause == B.DeathCause;
	}
}

// ---------------------------------------------------------------------------------------------------------------
// Oxygen and water drain at their stated rates, at rest and in each activity.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspVitalsDrainRatesTest, "Gasp.Play.Vitals.DrainRates", GaspPlayTest::PlayTestFlags)

bool FGaspVitalsDrainRatesTest::RunTest(const FString& Parameters)
{
	// The stated rates come from the real figures and the body time scale.
	const double RestO2 = 0.84 / 86400.0 * GaspVitalsTuning::BodyTimeScale;
	TestEqual(TEXT("oxygen at rest is 0.84 kg/day in body time"), FGaspSuitVitals::OxygenRate(EGaspActivity::Rest), RestO2, 1e-15);
	TestEqual(TEXT("oxygen while moving is the moving multiple of rest"),
		FGaspSuitVitals::OxygenRate(EGaspActivity::Moving), RestO2 * GaspVitalsTuning::MovingMetabolicMultiplier, 1e-15);
	TestTrue(TEXT("breathing is harder in the air than walking, and walking than resting"),
		FGaspSuitVitals::OxygenRate(EGaspActivity::Airborne) > FGaspSuitVitals::OxygenRate(EGaspActivity::Moving)
		&& FGaspSuitVitals::OxygenRate(EGaspActivity::Moving) > FGaspSuitVitals::OxygenRate(EGaspActivity::Rest));
	TestEqual(TEXT("resting body heat is about 137 W"), FGaspSuitVitals::MetabolicHeat(EGaspActivity::Rest), 136.8, 0.5);

	AddInfo(FString::Printf(TEXT("A full suit lasts %.1f min at rest, %.1f min moving; water lasts %.1f min at rest"),
		GaspVitalsTuning::SuitOxygenCapacity / FGaspSuitVitals::OxygenRate(EGaspActivity::Rest) / 60.0,
		GaspVitalsTuning::SuitOxygenCapacity / FGaspSuitVitals::OxygenRate(EGaspActivity::Moving) / 60.0,
		GaspVitalsTuning::WaterReserve / FGaspSuitVitals::WaterRate(EGaspActivity::Rest) / 60.0));

	for (const EGaspActivity Activity : { EGaspActivity::Rest, EGaspActivity::Moving, EGaspActivity::Airborne })
	{
		FGaspSuitVitals Vitals;
		VitalsRunSeconds(Vitals, 60.0, Activity, VitalsDeckAmbient());
		const FString Name = LexToString(Activity);
		TestEqual(FString::Printf(TEXT("%s: one minute takes 60 s of oxygen"), *Name),
			GaspVitalsTuning::SuitOxygenCapacity - Vitals.OxygenKg, FGaspSuitVitals::OxygenRate(Activity) * 60.0, 1e-12);
		TestEqual(FString::Printf(TEXT("%s: one minute takes 60 s of water"), *Name),
			GaspVitalsTuning::WaterReserve - Vitals.WaterLitres, FGaspSuitVitals::WaterRate(Activity) * 60.0, 1e-12);
	}
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// In the world: the player at rest on the moving deck breathes at the resting rate; walking and jumping cost more.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspVitalsDrainOnDeckTest, "Gasp.Play.Vitals.DrainOnDeck", GaspPlayTest::PlayTestFlags)

bool FGaspVitalsDrainOnDeckTest::RunTest(const FString& Parameters)
{
	GaspPlayTest::FPlayWorld Play;
	AGaspRig* Rig = Play.SpawnRig();
	AGaspPlayerCharacter* Player = Play.SpawnPlayer(Rig, FVector(-500.f, -300.f, 0.f));
	UGaspVitalsComponent* Vitals = Player ? Player->GetVitals() : nullptr;
	if (!TestNotNull(TEXT("the player has vitals"), Vitals))
	{
		return false;
	}
	// Settle onto the deck.
	for (int32 Frame = 0; Frame < 30; ++Frame)
	{
		Play.Tick();
	}

	// Each phase: the oxygen used must equal the sum of each frame's rate (one fixed step per 60 Hz frame).
	auto RunPhase = [&](const TCHAR* Phase, int32 Frames, TFunctionRef<void(int32)> Drive, EGaspActivity Expected, double MinShare)
	{
		const double O2Before = Vitals->GetVitals().OxygenKg;
		const double WaterBefore = Vitals->GetVitals().WaterLitres;
		const int64 StepsBefore = Vitals->GetVitals().StepCount;
		double ExpectedO2 = 0.0, ExpectedWater = 0.0;
		int32 InActivity = 0;
		for (int32 Frame = 0; Frame < Frames; ++Frame)
		{
			Drive(Frame);
			Play.Tick();
			ExpectedO2 += FGaspSuitVitals::OxygenRate(Vitals->GetActivity()) * GaspVitalsTuning::FixedStep;
			ExpectedWater += FGaspSuitVitals::WaterRate(Vitals->GetActivity()) * GaspVitalsTuning::FixedStep;
			InActivity += Vitals->GetActivity() == Expected ? 1 : 0;
		}
		TestEqual(FString::Printf(TEXT("%s: one fixed step per frame"), Phase), Vitals->GetVitals().StepCount - StepsBefore, (int64)Frames);
		TestEqual(FString::Printf(TEXT("%s: oxygen used matches each frame's rate"), Phase), O2Before - Vitals->GetVitals().OxygenKg, ExpectedO2, 1e-9);
		TestEqual(FString::Printf(TEXT("%s: water used matches each frame's rate"), Phase), WaterBefore - Vitals->GetVitals().WaterLitres, ExpectedWater, 1e-9);
		const double Share = (double)InActivity / Frames;
		TestTrue(FString::Printf(TEXT("%s: %s most of the time (%.0f%%)"), Phase, LexToString(Expected), Share * 100.0), Share >= MinShare);
		return O2Before - Vitals->GetVitals().OxygenKg;
	};

	// Standing still on a deck that drifts at 2 m/s and heaves: rest, every frame.
	const double RestUsed = RunPhase(TEXT("standing"), 120, [](int32) {}, EGaspActivity::Rest, 1.0);
	TestEqual(TEXT("standing two seconds uses exactly the resting rate"), RestUsed, FGaspSuitVitals::OxygenRate(EGaspActivity::Rest) * 2.0, 1e-12);

	// Walking forward along the deck.
	const double WalkUsed = RunPhase(TEXT("walking"), 120, [&](int32) { Player->ApplyMoveStickAtYaw(FVector2D(0.f, 1.f), Rig->GetActorRotation().Yaw); },
		EGaspActivity::Moving, 0.8);
	TestTrue(TEXT("walking uses more oxygen than standing"), WalkUsed > RestUsed * 2.0);

	// Let the walk stop, then jump: airborne for the jump.
	for (int32 Frame = 0; Frame < 60; ++Frame)
	{
		Play.Tick();
	}
	RunPhase(TEXT("jumping"), 40, [&](int32 Frame) { if (Frame == 0) { Player->Jump(); } else if (Frame == 5) { Player->StopJumping(); } },
		EGaspActivity::Airborne, 0.7);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// The suit holds comfort on battery; a flat battery in cold air drifts toward ambient at the stated rate.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspVitalsSuitTemperatureTest, "Gasp.Play.Vitals.SuitTemperature", GaspPlayTest::PlayTestFlags)

bool FGaspVitalsSuitTemperatureTest::RunTest(const FString& Parameters)
{
	const FGaspAmbient Deck = VitalsDeckAmbient();
	AddInfo(FString::Printf(TEXT("Deck air: %.1f K, %.1f Pa at model altitude %.0f m%s"),
		Deck.Temperature, Deck.Pressure, Deck.ModelAltitude, Deck.bClamped ? TEXT(" (clamped to the table)") : TEXT("")));
	TestTrue(TEXT("the deck air is far below comfort"), Deck.Temperature < GaspVitalsTuning::ColdHarmTemperature - 50.0);

	// With battery: comfort is held, and the battery pays for exactly the heat the suit loses beyond body heat.
	{
		FGaspSuitVitals Vitals;
		const double BatteryBefore = Vitals.BatteryJoules;
		VitalsRunSeconds(Vitals, 120.0, EGaspActivity::Rest, Deck);
		TestEqual(TEXT("the heater holds comfort"), Vitals.SuitTemperature, GaspVitalsTuning::ComfortTemperature, 0.5);
		const double Shortfall = GaspVitalsTuning::HeatLossPerKelvin * (GaspVitalsTuning::ComfortTemperature - Deck.Temperature) - FGaspSuitVitals::MetabolicHeat(EGaspActivity::Rest);
		TestEqual(TEXT("heater power is the heat lost less body heat"), Vitals.HeaterWatts, Shortfall, 2.0);
		const double Used = BatteryBefore - Vitals.BatteryJoules;
		TestEqual(TEXT("the battery pays for the heater"), Used, Shortfall * 120.0 * GaspVitalsTuning::BodyTimeScale, Shortfall * 120.0 * GaspVitalsTuning::BodyTimeScale * 0.01);
		TestEqual(TEXT("health stays full"), Vitals.Health, GaspVitalsTuning::MaxHealth);
		AddInfo(FString::Printf(TEXT("Heater at rest on deck: %.0f W; a full battery lasts %.1f min"),
			Vitals.HeaterWatts, GaspVitalsTuning::BatteryCapacity / (Shortfall * GaspVitalsTuning::BodyTimeScale) / 60.0));
	}

	// Walking makes enough heat on its own: no battery used, the excess vented.
	{
		FGaspSuitVitals Vitals;
		VitalsRunSeconds(Vitals, 60.0, EGaspActivity::Moving, VitalsAmbientAt(165.0));
		TestEqual(TEXT("walking at 165 K needs no heater"), Vitals.BatteryJoules, GaspVitalsTuning::BatteryCapacity);
		TestTrue(TEXT("walking at 165 K vents heat"), Vitals.VentWatts > 0.0);
	}

	// Flat battery in the deck's cold air: each step follows the stated rate, and the whole curve follows the
	// exponential approach to the temperature body heat alone can hold, above ambient.
	{
		FGaspSuitVitals Vitals;
		Vitals.BatteryJoules = 0.0;
		const double T0 = Vitals.SuitTemperature;
		const double Rate = FGaspSuitVitals::UnheatedTemperatureRate(T0, Deck.Temperature, EGaspActivity::Rest);
		Vitals.Step(EGaspActivity::Rest, Deck);
		TestEqual(TEXT("one step cools at the stated rate"), Vitals.SuitTemperature - T0, Rate * GaspVitalsTuning::FixedStep, 1e-12);
		TestTrue(TEXT("a flat battery cools the suit"), Rate < 0.0);
		AddInfo(FString::Printf(TEXT("Flat battery on deck: suit cools %.4f K/s at first"), Rate));

		const double Equilibrium = Deck.Temperature + FGaspSuitVitals::MetabolicHeat(EGaspActivity::Rest) / GaspVitalsTuning::HeatLossPerKelvin;
		const double TimeConstant = GaspVitalsTuning::ThermalMass / (GaspVitalsTuning::HeatLossPerKelvin * GaspVitalsTuning::BodyTimeScale);
		double Previous = Vitals.SuitTemperature;
		bool bMonotonic = true;
		double HarmStart = -1.0;
		for (int32 Step = 2; Step <= 3600 * 60; ++Step)
		{
			Vitals.Step(EGaspActivity::Rest, Deck);
			bMonotonic &= Vitals.SuitTemperature < Previous;
			Previous = Vitals.SuitTemperature;
			if (HarmStart < 0.0 && Vitals.SuitTemperature < GaspVitalsTuning::ColdHarmTemperature)
			{
				HarmStart = Step * GaspVitalsTuning::FixedStep;
			}
			if (Step == 300 * 60)
			{
				const double Expected = Equilibrium + (T0 - Equilibrium) * FMath::Exp(-300.0 / TimeConstant);
				TestEqual(TEXT("after 5 minutes the suit is on the exponential toward equilibrium"), Vitals.SuitTemperature, Expected, 0.05);
			}
			if (Vitals.IsDead())
			{
				break;
			}
		}
		TestTrue(TEXT("it only ever cools"), bMonotonic);
		TestTrue(TEXT("it stays above the air"), Vitals.SuitTemperature > Deck.Temperature);
		TestTrue(TEXT("it gets cold enough to harm"), HarmStart > 0.0);
		TestTrue(TEXT("the cold kills in the end"), Vitals.DeathCause == EGaspDeathCause::Cold);
		AddInfo(FString::Printf(TEXT("Flat battery on deck: harm starts after %.0f s, death after %.0f s"), HarmStart, Vitals.StepCount * GaspVitalsTuning::FixedStep));
	}

	// Hot air beyond what the vents can dump: heat harm, then death by heat.
	{
		FGaspSuitVitals Vitals;
		for (int32 Minute = 0; Minute < 60 && !Vitals.IsDead(); ++Minute)
		{
			VitalsRunSeconds(Vitals, 60.0, EGaspActivity::Rest, VitalsAmbientAt(600.0));
		}
		TestTrue(TEXT("hot air kills by heat"), Vitals.DeathCause == EGaspDeathCause::Heat);
		AddInfo(FString::Printf(TEXT("In 600 K air the vents are beaten and heat kills after %.0f s"), Vitals.StepCount * GaspVitalsTuning::FixedStep));
	}

	// Harm grows past the thresholds and is zero inside them.
	TestEqual(TEXT("no harm at comfort"), FGaspSuitVitals::HarmRate(GaspVitalsTuning::ComfortTemperature), 0.0);
	TestEqual(TEXT("harm 10 K past cold"), FGaspSuitVitals::HarmRate(GaspVitalsTuning::ColdHarmTemperature - 10.0), GaspVitalsTuning::HarmBase + 10.0 * GaspVitalsTuning::HarmPerKelvin, 1e-12);
	TestEqual(TEXT("harm 10 K past hot"), FGaspSuitVitals::HarmRate(GaspVitalsTuning::HotHarmTemperature + 10.0), GaspVitalsTuning::HarmBase + 10.0 * GaspVitalsTuning::HarmPerKelvin, 1e-12);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// The ambient air comes from the atmosphere model at the rig's altitude, scaled as F2 scales it.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspVitalsAmbientTest, "Gasp.Play.Vitals.Ambient", GaspPlayTest::PlayTestFlags)

bool FGaspVitalsAmbientTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	// F8's mapping: world Z 300,000 cm (3 km) is game altitude 0, the 1 bar level; world Z 0 is the table's bottom.
	const FGaspAmbient AtWorking = UGaspVitalsComponent::SampleAmbientAt(300000.0);
	TestEqual(TEXT("world Z 3 km is the 1 bar level"), AtWorking.Pressure, 1.0e5, 1.0);
	TestEqual(TEXT("world Z 3 km is 165 K"), AtWorking.Temperature, 165.0, 0.01);
	TestEqual(TEXT("world Z 0 is the bottom of the atmosphere table"), UGaspVitalsComponent::SampleAmbientAt(0.0).ModelAltitude,
		FAtmosphereModel::Get().TableBottom(), 1e-6);

	// 300 game metres above the 1 bar level (30,000 cm higher) is 30 km of model altitude.
	const FGaspAmbient Up = UGaspVitalsComponent::SampleAmbientAt(330000.0);
	const FAtmosphereSample Model = FAtmosphereModel::Get().Sample(300.0 * BuoyancyTuning::GameToModelAltitudeScale);
	TestEqual(TEXT("game altitude is scaled into the model"), Up.ModelAltitude, 30000.0, 1e-6);
	TestEqual(TEXT("temperature from the model"), Up.Temperature, Model.Temperature, 1e-9);
	TestEqual(TEXT("pressure from the model"), Up.Pressure, Model.Pressure, 1e-9);

	// In the world, the component reads the rig's altitude.
	GaspPlayTest::FPlayWorld Play;
	AGaspRig* Rig = Play.SpawnRig();
	AGaspPlayerCharacter* Player = Play.SpawnPlayer(Rig, FVector(-400.f, 0.f, 0.f));
	Play.Tick();
	const FGaspAmbient Expected = UGaspVitalsComponent::SampleAmbientAt(Rig->GetActorLocation().Z);
	TestEqual(TEXT("the player's air is the rig's air"), Player->GetVitals()->GetAmbient().Temperature, Expected.Temperature, 1e-6);
	TestEqual(TEXT("the player's air pressure is the rig's"), Player->GetVitals()->GetAmbient().Pressure, Expected.Pressure, 1e-6);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// The rig's canisters refill oxygen by their stated amount and are used up.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspVitalsCanisterTest, "Gasp.Play.Vitals.Canister", GaspPlayTest::PlayTestFlags)

bool FGaspVitalsCanisterTest::RunTest(const FString& Parameters)
{
	GaspPlayTest::FPlayWorld Play;
	AGaspRig* Rig = Play.SpawnRig();
	TestEqual(TEXT("the rig places a canister on every spot"), Rig->GetO2Canisters().Num(), Rig->O2CanisterSpots.Num());
	if (!TestTrue(TEXT("the rig has canisters"), Rig->GetO2Canisters().Num() >= 2))
	{
		return false;
	}
	AGaspO2Canister* First = Rig->GetO2Canisters()[0];
	AGaspO2Canister* Second = Rig->GetO2Canisters()[1];
	TestEqual(TEXT("a canister holds the stated oxygen"), First->GetOxygenKg(), GaspVitalsTuning::CanisterOxygen);

	// Stand at the player start, 4 m aft of the middle, facing the first canister.
	const FVector FirstLocal = Rig->O2CanisterSpots[0];
	const FVector StandAt(-400.f, 0.f, 0.f);
	const float Yaw = FMath::RadiansToDegrees(FMath::Atan2(FirstLocal.Y - StandAt.Y, FirstLocal.X - StandAt.X));
	AGaspPlayerCharacter* Player = Play.SpawnPlayer(Rig, StandAt, Yaw);
	for (int32 Frame = 0; Frame < 30; ++Frame)
	{
		Play.Tick();
	}
	TestTrue(TEXT("canisters ride the deck"), Rig->WorldToDeck(First->GetActorLocation()).Equals(FirstLocal, 0.5));

	UGaspVitalsComponent* Vitals = Player->GetVitals();
	UGaspBuildToolComponent* Aim = Player->GetBuildTool();
	if (!TestNotNull(TEXT("the player has the build tool, whose crosshair aim the use trace shares"), Aim))
	{
		return false;
	}
	auto MiddleOf = [](const AGaspO2Canister* Canister) { return Canister->GetActorLocation() + Canister->GetActorUpVector() * (AGaspO2Canister::Height * 0.5f); };

	// F17: the crosshair must be on a canister. Facing it but looking 40 cm beside it, still in reach, offers nothing.
	Aim->AimAtWorld(MiddleOf(First) - Rig->GetActorRightVector() * 40.f);
	TestNull(TEXT("in reach but not aimed at: no canister"), Player->FindCanisterInReach());
	Aim->AimAtWorld(MiddleOf(Second));
	TestTrue(TEXT("aimed at the second, the second is offered, not the nearer first"), Player->FindCanisterInReach() == Second);
	Aim->AimAtWorld(MiddleOf(First));
	TestTrue(TEXT("aimed at the first, the first"), Player->FindCanisterInReach() == First);

	// A low suit takes the whole canister.
	Vitals->GetMutableVitals().OxygenKg = 0.1;
	const double Taken = Player->UseCanisterInReach();
	TestEqual(TEXT("using it refills by the stated amount"), Taken, GaspVitalsTuning::CanisterOxygen, 1e-12);
	TestEqual(TEXT("the suit gained it"), Vitals->GetVitals().OxygenKg, 0.1 + GaspVitalsTuning::CanisterOxygen, 1e-12);
	TestTrue(TEXT("the canister is used up"), First->IsEmpty());
	TestEqual(TEXT("a used canister gives nothing"), First->UseOn(*Vitals), 0.0);
	TestNull(TEXT("an empty canister under the crosshair is not offered"), Player->FindCanisterInReach());

	// Aimed at the next one along. A nearly full suit takes only what fits.
	Aim->AimAtWorld(MiddleOf(Second));
	TestTrue(TEXT("the next one is offered when aimed at"), Player->FindCanisterInReach() == Second);
	Vitals->GetMutableVitals().OxygenKg = GaspVitalsTuning::SuitOxygenCapacity - 0.1;
	TestEqual(TEXT("a nearly full suit takes what fits"), Player->UseCanisterInReach(), 0.1, 1e-12);
	TestEqual(TEXT("the suit is full"), Vitals->GetVitals().OxygenKg, GaspVitalsTuning::SuitOxygenCapacity, 1e-12);
	TestEqual(TEXT("the rest stays in the canister"), Second->GetOxygenKg(), GaspVitalsTuning::CanisterOxygen - 0.1, 1e-12);
	TestEqual(TEXT("a full suit takes nothing"), Player->UseCanisterInReach(), 0.0);

	// Turned away, nothing is in reach.
	Aim->ClearAim();
	Player->SetActorRotation(FRotator(0.f, Yaw + 180.f, 0.f));
	TestNull(TEXT("nothing in reach behind you"), Player->FindCanisterInReach());
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// F17: a canister is found by the ray it meets, not by being near: the ray against its body, its ends and its reach.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspVitalsCanisterAimTest, "Gasp.Play.Vitals.CanisterAim", GaspPlayTest::PlayTestFlags)

bool FGaspVitalsCanisterAimTest::RunTest(const FString& Parameters)
{
	// A canister standing at (100, 0, 0), tipped 10 degrees as a rolling deck would tip it.
	const FTransform At(FRotator(0.f, 0.f, 10.f), FVector(100.f, 0.f, 0.f));
	const FVector Middle = At.TransformPosition(FVector(0.f, 0.f, AGaspO2Canister::Height * 0.5f));
	const FVector Eye(-100.f, 0.f, 150.f);
	const double Radius = AGaspO2Canister::Diameter * 0.5;

	const TOptional<double> Centre = AGaspO2Canister::RayHitDistance(At, Eye, Middle - Eye);
	if (TestTrue(TEXT("a ray at its middle meets it"), Centre.IsSet()))
	{
		TestTrue(TEXT("on its near side, before its middle"), Centre.GetValue() > 0.0 && Centre.GetValue() < (Middle - Eye).Size());
		TestEqual(TEXT("about one radius before its middle"), Centre.GetValue(), (Middle - Eye).Size() - Radius, 3.0);
	}
	const FVector Side = At.GetRotation().GetRightVector();
	TestTrue(TEXT("a ray 2 cm inside its edge meets it"), AGaspO2Canister::RayHitDistance(At, Eye, Middle + Side * (Radius - 2.0) - Eye).IsSet());
	TestFalse(TEXT("a ray 10 cm outside its edge misses"), AGaspO2Canister::RayHitDistance(At, Eye, Middle + Side * (Radius + 10.0) - Eye).IsSet());
	TestTrue(TEXT("with 12 cm to spare, that ray meets it"), AGaspO2Canister::RayHitDistance(At, Eye, Middle + Side * (Radius + 10.0) - Eye, 12.0).IsSet());
	const FVector Up = At.GetRotation().GetUpVector();
	TestFalse(TEXT("a ray over its top misses"), AGaspO2Canister::RayHitDistance(At, Eye, Middle + Up * (AGaspO2Canister::Height * 0.5 + 15.0) - Eye).IsSet());
	TestFalse(TEXT("a canister behind the eye is not met"), AGaspO2Canister::RayHitDistance(At, Eye, Eye - Middle).IsSet());
	TestFalse(TEXT("a ray pointing away along its axis misses"), AGaspO2Canister::RayHitDistance(At, Middle + Up * 200.0, Up).IsSet());
	const TOptional<double> Down = AGaspO2Canister::RayHitDistance(At, Middle + Up * 200.0, -Up);
	if (TestTrue(TEXT("a ray straight down its axis meets its top"), Down.IsSet()))
	{
		TestEqual(TEXT("at its top"), Down.GetValue(), 200.0 - AGaspO2Canister::Height * 0.5, 1e-6);
	}

	// In a world: in reach only by where the ray meets it, the nearest hit wins.
	GaspPlayTest::FPlayWorld Play;
	FActorSpawnParameters Params;
	Params.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
	AGaspO2Canister* Near = Play.World->SpawnActor<AGaspO2Canister>(AGaspO2Canister::StaticClass(), FTransform(FVector(150.f, 0.f, 0.f)), Params);
	AGaspO2Canister* Far = Play.World->SpawnActor<AGaspO2Canister>(AGaspO2Canister::StaticClass(), FTransform(FVector(200.f, 0.f, 0.f)), Params);
	const FVector Eye2(0.f, 0.f, 30.f);
	TestTrue(TEXT("looking along the row, the nearer one"), AGaspO2Canister::FindInReach(Play.World, Eye2, FVector::ForwardVector) == Near);
	TestNull(TEXT("looking 45 degrees beside them, none (a cone would have offered the near one)"), AGaspO2Canister::FindInReach(Play.World, Eye2, FVector(1.f, 1.f, 0.f)));
	TestNull(TEXT("out of reach, none"), AGaspO2Canister::FindInReach(Play.World, Eye2 - FVector(GaspVitalsTuning::UseReach + 50.0, 0.f, 0.f), FVector::ForwardVector));
	TestTrue(TEXT("both exist"), Near && Far);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// Empty oxygen kills after the stated grace period; the player respawns at the clip with full vitals.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspVitalsHypoxiaTest, "Gasp.Play.Vitals.HypoxiaKills", GaspPlayTest::PlayTestFlags)

bool FGaspVitalsHypoxiaTest::RunTest(const FString& Parameters)
{
	GaspPlayTest::FPlayWorld Play;
	AGaspRig* Rig = Play.SpawnRig();
	AGaspPlayerCharacter* Player = Play.SpawnPlayer(Rig, FVector(-700.f, 300.f, 0.f));
	UGaspVitalsComponent* Vitals = Player->GetVitals();
	for (int32 Frame = 0; Frame < 30; ++Frame)
	{
		Play.Tick();
	}

	// Empty the tank now; count frames until the death.
	Vitals->GetMutableVitals().OxygenKg = 0.0;
	int32 Frames = 0;
	const int32 Limit = (int32)FMath::RoundToInt(GaspVitalsTuning::HypoxiaGraceSeconds * 60.0) + 120;
	while (Vitals->GetDeathCount() == 0 && Frames < Limit)
	{
		Play.Tick();
		++Frames;
		if (Vitals->GetDeathCount() == 0 && !Vitals->GetVitals().IsHypoxic())
		{
			AddError(TEXT("an empty tank should leave the player hypoxic until death"));
			return false;
		}
	}
	TestEqual(TEXT("the player died once"), Vitals->GetDeathCount(), 1);
	TestTrue(TEXT("of hypoxia"), Vitals->GetLastDeathCause() == EGaspDeathCause::Hypoxia);
	TestEqual(TEXT("after the grace period (frames at 60 Hz)"), Frames, (int32)FMath::RoundToInt(GaspVitalsTuning::HypoxiaGraceSeconds * 60.0));

	// Respawned with full vitals, on the clip point.
	const FGaspSuitVitals& V = Vitals->GetVitals();
	TestEqual(TEXT("full oxygen"), V.OxygenKg, GaspVitalsTuning::SuitOxygenCapacity);
	TestEqual(TEXT("full battery"), V.BatteryJoules, GaspVitalsTuning::BatteryCapacity);
	TestEqual(TEXT("full water"), V.WaterLitres, GaspVitalsTuning::WaterReserve);
	TestEqual(TEXT("full health"), V.Health, GaspVitalsTuning::MaxHealth);
	for (int32 Frame = 0; Frame < 30; ++Frame)
	{
		Play.Tick();
	}
	const FVector Feet = GaspPlayTest::FeetOnDeck(Rig, Player);
	TestTrue(FString::Printf(TEXT("standing on the clip point (feet at %s)"), *Feet.ToString()),
		FVector::Dist2D(Feet, Rig->ClipPointLocal) < 10.0 && FMath::Abs(Feet.Z) < 5.0);
	TestTrue(TEXT("on the rig"), GaspPlayTest::IsOnRig(Rig, Player));
	TestEqual(TEXT("still dead only once"), Vitals->GetDeathCount(), 1);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// Out of water slows the player but does not kill.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspVitalsDehydrationTest, "Gasp.Play.Vitals.DehydrationSlows", GaspPlayTest::PlayTestFlags)

bool FGaspVitalsDehydrationTest::RunTest(const FString& Parameters)
{
	GaspPlayTest::FPlayWorld Play;
	AGaspRig* Rig = Play.SpawnRig();
	AGaspPlayerCharacter* Player = Play.SpawnPlayer(Rig, FVector(-700.f, -300.f, 0.f));
	UGaspVitalsComponent* Vitals = Player->GetVitals();
	UCharacterMovementComponent* Movement = Player->GetCharacterMovement();
	for (int32 Frame = 0; Frame < 30; ++Frame)
	{
		Play.Tick();
	}

	auto TopSpeed = [&]()
	{
		double FastestSeen = 0.0;
		for (int32 Frame = 0; Frame < 90; ++Frame)
		{
			Player->ApplyMoveStickAtYaw(FVector2D(0.f, 1.f), Rig->GetActorRotation().Yaw);
			Play.Tick();
			FastestSeen = FMath::Max(FastestSeen, Movement->Velocity.Size2D());
		}
		for (int32 Frame = 0; Frame < 60; ++Frame)
		{
			Play.Tick();
		}
		return FastestSeen;
	};

	const double Normal = TopSpeed();
	Vitals->GetMutableVitals().WaterLitres = 0.0;
	const double Dry = TopSpeed();
	TestEqual(TEXT("walk speed is cut while dehydrated"), (double)Movement->MaxWalkSpeed, AGaspPlayerCharacter::WalkSpeed * GaspVitalsTuning::DehydratedSpeedFactor, 0.01);
	TestEqual(TEXT("the player really walks slower"), Dry / Normal, GaspVitalsTuning::DehydratedSpeedFactor, 0.03);
	TestEqual(TEXT("dehydration does not kill"), Vitals->GetDeathCount(), 0);

	Vitals->GetMutableVitals().WaterLitres = 1.0;
	Play.Tick();
	TestEqual(TEXT("water restores the walk speed"), (double)Movement->MaxWalkSpeed, (double)AGaspPlayerCharacter::WalkSpeed, 0.01);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// Frame rate does not change the result: the same fixed steps give bit-identical vitals.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspVitalsFrameRateTest, "Gasp.Play.Vitals.FrameRateIndependent", GaspPlayTest::PlayTestFlags)

bool FGaspVitalsFrameRateTest::RunTest(const FString& Parameters)
{
	// Resting in cold air on a nearly flat battery and a nearly empty tank, so every vital changes: the battery runs
	// out in a moment and the suit cools; the tank runs dry at about 51 s and the grace period runs (death at 61 s).
	const FGaspAmbient Air = VitalsDeckAmbient();
	const double Seconds = 55.0;
	const int64 TargetSteps = FMath::RoundToInt(Seconds / GaspVitalsTuning::FixedStep);

	auto Run = [&](TFunctionRef<double(int32)> FrameTime)
	{
		FGaspSuitVitals Vitals;
		Vitals.BatteryJoules = 1000.0;
		Vitals.OxygenKg = 0.01;
		int32 Frame = 0;
		while (Vitals.StepCount < TargetSteps && !Vitals.IsDead())
		{
			// Near the end, feed exactly one step at a time so every run lands on the same step count.
			const double Remaining = (TargetSteps - Vitals.StepCount) * GaspVitalsTuning::FixedStep;
			const double Dt = Remaining < 0.2 ? GaspVitalsTuning::FixedStep : FrameTime(Frame++);
			Vitals.Advance(Dt, EGaspActivity::Rest, Air);
		}
		return Vitals;
	};

	const FGaspSuitVitals At60 = Run([](int32) { return 1.0 / 60.0; });
	const FGaspSuitVitals At30 = Run([](int32) { return 1.0 / 30.0; });
	const FGaspSuitVitals At144 = Run([](int32) { return 1.0 / 144.0; });
	const FGaspSuitVitals Ragged = Run([](int32 Frame) { return (Frame % 7 == 0) ? 0.1 : (Frame % 3 == 0 ? 0.004 : 0.021); });

	TestEqual(TEXT("each run reaches the same step"), At30.StepCount, TargetSteps);
	TestTrue(TEXT("the run did something: the tank ran dry, the battery went flat and the suit cooled"),
		At60.IsHypoxic() && At60.BatteryJoules == 0.0 && At60.SuitTemperature < GaspVitalsTuning::ComfortTemperature - 0.5);
	TestTrue(TEXT("30 Hz matches 60 Hz exactly"), VitalsBitIdentical(At30, At60));
	TestTrue(TEXT("144 Hz matches 60 Hz exactly"), VitalsBitIdentical(At144, At60));
	TestTrue(TEXT("ragged frames match 60 Hz exactly"), VitalsBitIdentical(Ragged, At60));
	return true;
}

#endif // WITH_DEV_AUTOMATION_TESTS
