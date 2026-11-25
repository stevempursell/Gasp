// Tests for the machines wired to the simulation (backlog F8). Two kinds:
// - In a headless game world (GaspPlayTestWorld.h) with a rig flying on its simulation, as L_Deck's does: pieces are
//   placed through the rig's build component, so every volume, load and machine comes from the game's own code.
// - On a headless FRigSim with the starting load the game uses (UGaspRigSimComponent::AddStartingLoad), for runs of
//   minutes and hours, built from the piece table's own masses and volumes.
// They check rules: a load off to one side tilts the rig towards it and removing it levels it, scooping makes the rig
// heavier and sink unless heat is raised, the reactor moves it the right way, the burner eats a tank's oxygen and stops
// at empty, the condenser condenses water at the water deck and its heat reaches the envelope, every element is
// conserved, the rig starts at a sane altitude, and the frame rate changes nothing. StarterRigReport prints the
// starter rig's behaviour over ten minutes and an hour.

#include "GaspPlayTestWorld.h"

#include "Play/Build/GaspBuildPiece.h"
#include "Play/Build/GaspBuildPieces.h"
#include "Play/Build/GaspRigBuildComponent.h"
#include "Play/Rig/GaspRigSimComponent.h"
#include "Play/Vitals/GaspVitalsComponent.h"
#include "Sim/GaspAtmosphere.h"
#include "Sim/GaspHeatTuning.h"
#include "Sim/GaspMachineTuning.h"
#include "Sim/GaspRigSim.h"
#include "Sim/GaspWorldAltitude.h"

#if WITH_DEV_AUTOMATION_TESTS

namespace GaspIntegrationTest
{
	using namespace Gasp::Sim;

	constexpr int32 IntegrationStepsPerSecond = 60;

	/** Element totals of everything in the plumbing and every sink. */
	TArray<double> IntegrationElements(const FFluidContents& Contents)
	{
		TArray<double> Totals;
		for (int32 Element = 0; Element < ChemicalElementCount; ++Element)
		{
			Totals.Add(Contents.GetElementMoles(static_cast<EElement>(Element)));
		}
		return Totals;
	}

	/** A world with a rig flying on its simulation and the player at the player start. */
	struct FIntegrationScene
	{
		FIntegrationScene()
		{
			Rig = World.SpawnSimRig();
			Player = World.SpawnPlayer(Rig, GaspRigLoads::PlayerStartSpot);
			World.Tick();
			Build = Rig->GetBuild();
			Sim = &Rig->GetRigSim()->GetSim();
		}

		void RunSeconds(double Seconds)
		{
			const int32 Frames = (int32)FMath::RoundToInt(Seconds * IntegrationStepsPerSecond);
			for (int32 Frame = 0; Frame < Frames; ++Frame)
			{
				World.Tick();
			}
		}

		const FGaspPlacedPiece* Place(const TCHAR* Id, double X, double Y, int32 Turns = 0)
		{
			FGaspPlacement Placement;
			Placement.PieceId = Id;
			Placement.Centre = FVector(X, Y, 0.0);
			Placement.Turns = Turns;
			return Build->FindPlaced(Build->Place(Placement));
		}

		GaspPlayTest::FPlayWorld World;
		AGaspRig* Rig = nullptr;
		AGaspPlayerCharacter* Player = nullptr;
		UGaspRigBuildComponent* Build = nullptr;
		FRigSim* Sim = nullptr;
	};

	/** A headless rig with the game's starting load, at rest at its heated float altitude. */
	TUniquePtr<FRigSim> IntegrationStarterRig()
	{
		TUniquePtr<FRigSim> Sim = MakeUnique<FRigSim>();
		Sim->SetReactorInstalled(false);
		UGaspRigSimComponent::AddStartingLoad(*Sim, GetDefault<AGaspRig>()->O2CanisterSpots);
		Sim->StartFlightAtHeatedFloat();
		return Sim;
	}

	/** Adds a build piece's plumbing and load to a headless rig as the build component would. Returns its F3 pieces. */
	TArray<int32> IntegrationAddPiece(FRigSim& Sim, FName Id, const FVector& CentreCm)
	{
		const FGaspPieceDef* Def = GaspBuild::FindPiece(Id);
		check(Def);
		TArray<int32> Pieces;
		for (int32 Volume = 0; Volume < Def->FluidVolumeCount(); ++Volume)
		{
			Pieces.Add(Sim.GetFluids().AddPiece(Def->FluidVolume));
		}
		switch (Def->Kind)
		{
		case EGaspPieceKind::Scoop: Sim.AddScoop(Sim.GetFluids().AddScoop(Pieces[0])); break;
		case EGaspPieceKind::Condenser: Sim.AddCondenser(Pieces[0]); break;
		case EGaspPieceKind::Burner: Sim.SetBurnerFeeds(Pieces[0], Pieces[1]); break;
		case EGaspPieceKind::Reactor: Sim.SetReactorInstalled(true); break;
		default: break;
		}
		Sim.AddLoad(Def->DryMassKg, CentreCm / 100.0, Pieces);
		return Pieces;
	}

	/** Runs whole seconds of fixed steps. */
	void IntegrationRunSeconds(FRigSim& Sim, double Seconds)
	{
		const int64 Steps = (int64)FMath::RoundToInt(Seconds * IntegrationStepsPerSecond);
		for (int64 Step = 0; Step < Steps; ++Step)
		{
			Sim.Step();
		}
	}

	double IntegrationDegrees(double Radians) { return FMath::RadiansToDegrees(Radians); }
}

// ---------------------------------------------------------------------------------------------------------------
// The rig starts inside the atmosphere table, at the working layer, where the sky, the suit and the sim agree.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspIntegrationStartAltitudeTest, "Gasp.Integration.StartAltitude", GaspPlayTest::PlayTestFlags)

bool FGaspIntegrationStartAltitudeTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	using namespace GaspIntegrationTest;
	FIntegrationScene Scene;
	TestTrue(TEXT("the rig flies on its simulation"), Scene.Sim->IsFlying());
	TestTrue(TEXT("the rig's motion source is the simulation"), Cast<UGaspSimRigMotion>(Scene.Rig->MotionSource) != nullptr);
	TestEqual(TEXT("the starter reactor is placed"), Scene.Build->GetPlacedOfKind(EGaspPieceKind::Reactor).Num(), 1);
	TestTrue(TEXT("the reactor is wired"), Scene.Sim->IsReactorInstalled());

	const double Altitude = Scene.Sim->GetState().Altitude;
	const double DeckAltitude = WorldAltitude::GameAltitudeFromWorldZ(Scene.Rig->GetActorLocation().Z);
	const FAtmosphereSample Air = FAtmosphereModel::Get().Sample(FRigBuoyancy::ToModelAltitude(Altitude));
	AddInfo(FString::Printf(TEXT("Start: game altitude %.2f m (model %.2f km), world Z %.0f cm, %.4f bar, %.1f K, mass %.0f kg, gas %.1f K"),
		Altitude, FRigBuoyancy::ToModelAltitude(Altitude) / 1000.0, Scene.Rig->GetActorLocation().Z, Air.Pressure / 1.0e5, Air.Temperature,
		Scene.Sim->GetTotalMass(), Scene.Sim->GetHeat().GetGasTemperature()));
	TestFalse(TEXT("the air there is inside the table"), Air.bClamped);
	TestTrue(TEXT("it starts at the working layer, within 50 m of the 1 bar level"), FMath::Abs(Altitude) < 50.0);
	TestTrue(TEXT("between 0.9 and 1.1 bar"), Air.Pressure > 0.9e5 && Air.Pressure < 1.1e5);
	TestEqual(TEXT("the deck sits at the simulated altitude"), DeckAltitude, Altitude, 0.01);

	// The suit breathes the same air the envelope does.
	Scene.RunSeconds(0.5);
	const FGaspAmbient Suit = Scene.Player->GetVitals()->GetAmbient();
	TestEqual(TEXT("the suit's air temperature is the sim's"), Suit.Temperature, Scene.Sim->GetHeat().GetReadout().AmbientTemperature, 0.05);
	TestEqual(TEXT("the suit's air pressure is the sim's"), Suit.Pressure, Scene.Sim->GetHeat().GetReadout().AmbientPressure, 10.0);

	// The world rig carries exactly the starting load the game sizes it for.
	TUniquePtr<FRigSim> Headless = IntegrationStarterRig();
	TestEqual(TEXT("the world rig's mass is the starting load"), Scene.Sim->GetTotalMass(), Headless->GetTotalMass(), 1e-6);
	TestEqual(TEXT("the world rig starts at the headless rig's altitude"), Altitude, Headless->GetState().Altitude, 1e-6);

	// Left alone for a minute, it holds.
	Scene.RunSeconds(60.0);
	AddInfo(FString::Printf(TEXT("After 60 s: %.3f m, climb %+.4f m/s, pitch %+.2f deg, roll %+.2f deg"), Scene.Sim->GetState().Altitude,
		Scene.Sim->GetState().VerticalSpeed, IntegrationDegrees(Scene.Sim->GetState().Pitch), IntegrationDegrees(Scene.Sim->GetState().Roll)));
	TestEqual(TEXT("it holds altitude over a minute"), Scene.Sim->GetState().Altitude, Altitude, 0.2);
	TestTrue(TEXT("it trims within a degree of level"), FMath::Abs(IntegrationDegrees(Scene.Sim->GetState().Pitch)) < 1.0 && FMath::Abs(IntegrationDegrees(Scene.Sim->GetState().Roll)) < 1.0);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// A full tank on the starboard side tilts the rig towards it; taking it away levels the rig again.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspIntegrationTankTiltsRigTest, "Gasp.Integration.TankTiltsRig", GaspPlayTest::PlayTestFlags)

bool FGaspIntegrationTankTiltsRigTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	using namespace GaspIntegrationTest;
	FIntegrationScene Scene;
	Scene.RunSeconds(20.0);
	const double RollBefore = Scene.Sim->GetState().Roll;
	const double MassBefore = Scene.Sim->GetTotalMass();

	const FGaspPlacedPiece* Tank = Scene.Place(TEXT("Tank"), 25.0, 475.0);
	if (!TestNotNull(TEXT("the tank is placed by the starboard rail"), Tank))
	{
		return false;
	}
	const double Moles = Scene.Sim->FillPiece(Tank->FluidPieces[0], EGasSpecies::O2, 200.0e5, 165.0);
	Scene.Sim->SyncLoads();
	const double TankKg = Scene.Sim->GetLoadMass(Tank->LoadId);
	AddInfo(FString::Printf(TEXT("Tank: %.0f mol of oxygen, %.0f kg with the tank"), Moles, TankKg));
	TestEqual(TEXT("the rig carries the tank and its oxygen"), Scene.Sim->GetTotalMass(), MassBefore + TankKg, 1e-6);

	Scene.RunSeconds(40.0);
	const double RollLoaded = Scene.Sim->GetState().Roll;
	const double StarboardZ = Scene.Rig->DeckToWorld(FVector(0.0, 500.0, 0.0)).Z;
	const double PortZ = Scene.Rig->DeckToWorld(FVector(0.0, -500.0, 0.0)).Z;
	AddInfo(FString::Printf(TEXT("Roll %+.3f deg before, %+.3f deg with the tank; starboard rail %.1f cm below port"),
		IntegrationDegrees(RollBefore), IntegrationDegrees(RollLoaded), PortZ - StarboardZ));
	TestTrue(TEXT("the rig rolls to starboard (right side down) by more than a degree"), IntegrationDegrees(RollLoaded - RollBefore) > 1.0);
	TestTrue(TEXT("the deck's starboard side is lower in the world"), StarboardZ < PortZ - 10.0);

	TestTrue(TEXT("the tank is removed"), Scene.Build->Remove(Tank->Actor.Get()));
	TestEqual(TEXT("its mass is off the rig"), Scene.Sim->GetTotalMass(), MassBefore, 1e-6);
	Scene.RunSeconds(60.0);
	const double RollAfter = Scene.Sim->GetState().Roll;
	AddInfo(FString::Printf(TEXT("Roll after removing it: %+.3f deg"), IntegrationDegrees(RollAfter)));
	TestEqual(TEXT("removing it levels the rig back to its old trim (deg)"), IntegrationDegrees(RollAfter), IntegrationDegrees(RollBefore), 0.05);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// Scooping air into tanks makes the rig heavier by exactly what it took in, and it sinks unless heat is raised.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspIntegrationScoopingSinksTest, "Gasp.Integration.ScoopingSinks", GaspPlayTest::PlayTestFlags)

bool FGaspIntegrationScoopingSinksTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	using namespace GaspIntegrationTest;
	// Three identical rigs with a scoop feeding four tanks (10 m^3): one never scoops, one scoops, one scoops with the
	// reactor at full.
	struct FRun { const TCHAR* Name; bool bScoop; double Throttle; double Altitude = 0.0; double Mass = 0.0; double Scooped = 0.0; };
	FRun Runs[] = { { TEXT("no scoop"), false, MachineTuning::StarterReactorThrottle }, { TEXT("scooping"), true, MachineTuning::StarterReactorThrottle }, { TEXT("scooping, reactor at full"), true, 1.0 } };
	double StartAltitude = 0.0;
	for (FRun& Run : Runs)
	{
		TUniquePtr<FRigSim> Sim = IntegrationStarterRig();
		StartAltitude = Sim->GetState().Altitude;
		const double MassBefore = Sim->GetTotalMass();
		const TArray<int32> Scoop = IntegrationAddPiece(*Sim, TEXT("Scoop"), FVector(25.0, -225.0, 95.0));
		int32 Previous = Scoop[0];
		for (int32 Tank = 0; Tank < 4; ++Tank)
		{
			const TArray<int32> Pieces = IntegrationAddPiece(*Sim, TEXT("Tank"), FVector(-125.0 - 150.0 * Tank, -225.0, 100.0));
			Sim->GetFluids().Connect(Previous, Pieces[0]);
			Previous = Pieces[0];
		}
		const double DryAdded = Sim->GetTotalMass() - MassBefore;
		// Re-float with the new pieces, so all three runs start at rest from the same place.
		Sim->StartFlightAtHeatedFloat();
		StartAltitude = Sim->GetState().Altitude;
		Sim->GetHeat().SetReactorThrottle(Run.Throttle);
		Sim->SetScoopsRunning(Run.bScoop);
		IntegrationRunSeconds(*Sim, 600.0);
		Sim->SyncLoads();
		Run.Altitude = Sim->GetState().Altitude;
		Run.Mass = Sim->GetTotalMass();
		Run.Scooped = Sim->GetFluids().GetScooped().GetMass();
		AddInfo(FString::Printf(TEXT("%s: from %.3f m to %.3f m in 10 min; mass %.3f kg (pieces %.0f kg, scooped %.3f kg)"),
			Run.Name, StartAltitude, Run.Altitude, Run.Mass, DryAdded, Run.Scooped));
	}
	TestEqual(TEXT("scooping makes the rig heavier by exactly what it took in"), Runs[1].Mass - Runs[0].Mass, Runs[1].Scooped, 1e-6);
	TestTrue(TEXT("it took in air"), Runs[1].Scooped > 10.0);
	TestTrue(TEXT("the scooping rig sinks below the one that does not"), Runs[1].Altitude < Runs[0].Altitude);
	TestTrue(TEXT("the scooping rig ends below where it started"), Runs[1].Altitude < StartAltitude);
	TestTrue(TEXT("with the reactor raised, the scooping rig does not sink"), Runs[2].Altitude > StartAltitude);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// The reactor throttle moves the rig: more heat climbs, less sinks.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspIntegrationReactorThrottleTest, "Gasp.Integration.ReactorThrottle", GaspPlayTest::PlayTestFlags)

bool FGaspIntegrationReactorThrottleTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	using namespace GaspIntegrationTest;
	const double Throttles[] = { MachineTuning::StarterReactorThrottle, 1.0, 0.6 };
	double Ends[3] = {};
	double Start = 0.0;
	for (int32 Index = 0; Index < 3; ++Index)
	{
		TUniquePtr<FRigSim> Sim = IntegrationStarterRig();
		Start = Sim->GetState().Altitude;
		Sim->GetHeat().SetReactorThrottle(Throttles[Index]);
		IntegrationRunSeconds(*Sim, 600.0);
		Ends[Index] = Sim->GetState().Altitude;
		AddInfo(FString::Printf(TEXT("Reactor at %.0f%%: %.3f m -> %.3f m in 10 min (gas %.1f K)"), 100.0 * Throttles[Index], Start, Ends[Index], Sim->GetHeat().GetGasTemperature()));
	}
	TestEqual(TEXT("at the starter throttle it holds within 0.1 m"), Ends[0], Start, 0.1);
	TestTrue(TEXT("full throttle climbs more than a metre"), Ends[1] > Start + 1.0);
	TestTrue(TEXT("a lower throttle sinks more than a metre"), Ends[2] < Start - 1.0);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// The burner takes oxygen from the tank its oxygen end reaches, at F4's rate, and stops when the tank is down to the
// air's pressure (all a feed can push out).

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspIntegrationBurnerUsesOxygenTest, "Gasp.Integration.BurnerUsesOxygen", GaspPlayTest::PlayTestFlags)

bool FGaspIntegrationBurnerUsesOxygenTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	using namespace GaspIntegrationTest;
	FIntegrationScene Scene;
	const FGaspPlacedPiece* Fuel = Scene.Place(TEXT("Tank"), -125.0, 175.0);
	const FGaspPlacedPiece* Burner = Scene.Place(TEXT("Burner"), 25.0, 175.0);
	const FGaspPlacedPiece* Oxygen = Scene.Place(TEXT("Tank"), 175.0, 175.0);
	if (!TestTrue(TEXT("hydrogen tank, burner and oxygen tank placed"), Fuel && Burner && Oxygen))
	{
		return false;
	}
	FFluidSystem& Fluids = Scene.Sim->GetFluids();
	TestEqual(TEXT("the fuel tank joins the burner's fuel end"), Fluids.GetNetworkOf(Fuel->FluidPieces[0]), Fluids.GetNetworkOf(Burner->FluidPieces[0]));
	TestEqual(TEXT("the oxygen tank joins the burner's oxygen end"), Fluids.GetNetworkOf(Oxygen->FluidPieces[0]), Fluids.GetNetworkOf(Burner->FluidPieces[1]));
	TestTrue(TEXT("the rig has a burner"), Scene.Sim->HasBurner());

	// 10 bar of oxygen: about 80 s at full burn. 50 bar of hydrogen: more than enough.
	Scene.Sim->FillPiece(Fuel->FluidPieces[0], EGasSpecies::H2, 50.0e5, 165.0);
	Scene.Sim->FillPiece(Oxygen->FluidPieces[0], EGasSpecies::O2, 10.0e5, 165.0);
	auto OxygenInTank = [&]() { return Fluids.GetNetwork(Fluids.GetNetworkOf(Oxygen->FluidPieces[0]))->GetGasMoles(EGasSpecies::O2); };
	const double OxygenStart = OxygenInTank();
	const double BurnedStart = Scene.Sim->GetHeat().GetOxygenBurned();

	Scene.Sim->GetHeat().SetBurnerThrottle(1.0);
	Scene.RunSeconds(10.0);
	const double Used = OxygenStart - OxygenInTank();
	const double Burned = Scene.Sim->GetHeat().GetOxygenBurned() - BurnedStart;
	AddInfo(FString::Printf(TEXT("First 10 s: %.1f mol of oxygen out of the tank, %.1f burned (full rate %.1f mol/s)"), Used, Burned, HeatTuning::BurnerOxygenPerSecond));
	TestEqual(TEXT("every mole burned came out of the oxygen tank"), Used, Burned, 1e-6 * OxygenStart);
	TestEqual(TEXT("at F4's full rate"), Burned / 10.0, HeatTuning::BurnerOxygenPerSecond, 0.01 * HeatTuning::BurnerOxygenPerSecond);

	// Run on, watching for the moment the burn stops: then the tank is down to the air's pressure at that altitude.
	// (The rig carries 1.1 t more than its starting load, so it sinks through all this and the air thickens after.)
	const double AltitudeAtLight = Scene.Sim->GetState().Altitude;
	double PressureAtStop = 0.0;
	double AmbientAtStop = 0.0;
	for (int32 Frame = 0; Frame < 110 * IntegrationStepsPerSecond; ++Frame)
	{
		Scene.World.Tick();
		if (AmbientAtStop == 0.0 && Scene.Sim->GetHeat().GetReadout().OxygenBurnRate < 0.01 * HeatTuning::BurnerOxygenPerSecond)
		{
			PressureAtStop = Fluids.GetNetwork(Fluids.GetNetworkOf(Oxygen->FluidPieces[0]))->GetPressure();
			AmbientAtStop = Scene.Sim->GetHeat().GetReadout().AmbientPressure;
		}
	}
	const FFluidVolume* Tank = Fluids.GetNetwork(Fluids.GetNetworkOf(Oxygen->FluidPieces[0]));
	const double Ambient = Scene.Sim->GetHeat().GetReadout().AmbientPressure;
	AddInfo(FString::Printf(TEXT("Burn stopped with the tank at %.0f Pa against %.0f Pa of air. After 120 s: tank %.0f Pa, air %.0f Pa, burn rate %.4f mol/s O2, %.1f mol left; rig %.1f m -> %.1f m"),
		PressureAtStop, AmbientAtStop, Tank->GetPressure(), Ambient, Scene.Sim->GetHeat().GetReadout().OxygenBurnRate, OxygenInTank(),
		AltitudeAtLight, Scene.Sim->GetState().Altitude));
	TestTrue(TEXT("the burn stopped"), AmbientAtStop > 0.0);
	TestEqual(TEXT("it stopped when the tank was down to the air's pressure"), PressureAtStop, AmbientAtStop, 0.01 * AmbientAtStop);
	TestTrue(TEXT("and it stays stopped (under 1% of its full rate)"), Scene.Sim->GetHeat().GetReadout().OxygenBurnRate < 0.01 * HeatTuning::BurnerOxygenPerSecond);
	TestTrue(TEXT("the tank never holds more than the air's pressure after"), Tank->GetPressure() <= Ambient * 1.001);
	TestEqual(TEXT("the burner made one water for every hydrogen"), Scene.Sim->GetHeat().GetWaterMade(), Scene.Sim->GetHeat().GetHydrogenBurned(), 1e-9);
	TestEqual(TEXT("and two hydrogen for every oxygen"), Scene.Sim->GetHeat().GetHydrogenBurned(), 2.0 * Scene.Sim->GetHeat().GetOxygenBurned(), 1e-6);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// At the water deck, a condenser between the scoop and the tank condenses the air's water; its heat reaches the
// envelope gas when the rig flies.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspIntegrationCondenserTest, "Gasp.Integration.CondenserAtWaterDeck", GaspPlayTest::PlayTestFlags)

bool FGaspIntegrationCondenserTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	using namespace GaspIntegrationTest;
	const double WaterDeck = (FAtmosphereModel::Get().CloudBaseAltitude(EGasSpecies::H2O) - 2000.0) / BuoyancyTuning::GameToModelAltitudeScale;
	double Condensed[2] = {};
	for (int32 Run = 0; Run < 2; ++Run)
	{
		FRigSim Sim;
		Sim.SetGroundAltitude(WaterDeck);
		const TArray<int32> Scoop = IntegrationAddPiece(Sim, TEXT("Scoop"), FVector(25.0, -225.0, 95.0));
		const TArray<int32> Condenser = IntegrationAddPiece(Sim, TEXT("Condenser"), FVector(-125.0, -225.0, 80.0));
		const TArray<int32> Tank = IntegrationAddPiece(Sim, TEXT("Tank"), FVector(-275.0, -225.0, 100.0));
		Sim.GetFluids().Connect(Scoop[0], Condenser[0]);
		Sim.GetFluids().Connect(Condenser[0], Tank[0]);
		Sim.SetScoopsRunning(true);
		Sim.SetCondensersRunning(Run == 1);
		IntegrationRunSeconds(Sim, 180.0);
		const FFluidVolume* Network = Sim.GetFluids().GetNetwork(Sim.GetFluids().GetNetworkOf(Tank[0]));
		Condensed[Run] = Network->GetCondensedMoles(EGasSpecies::H2O);
		AddInfo(FString::Printf(TEXT("Condenser %s at game %.0f m: %.2f bar, %.1f K, %.2f g of water condensed, %.0f kJ taken out"),
			Run == 1 ? TEXT("on") : TEXT("off"), WaterDeck, Network->GetPressure() / 1.0e5, Network->GetTemperature(),
			Condensed[Run] * MolarMassOf(EGasSpecies::H2O) * 1000.0, Sim.GetCondenserHeatTotal() / 1000.0));
		if (Run == 1)
		{
			TestEqual(TEXT("the condenser holds its set temperature"), Network->GetTemperature(), MachineTuning::CondenserDefaultTemperature, 1.0);
			TestTrue(TEXT("it took heat out"), Sim.GetCondenserHeatTotal() > 0.0);
		}
	}
	TestTrue(TEXT("the condenser condenses at least three times the water compression alone does"), Condensed[1] > 3.0 * Condensed[0] && Condensed[1] > 0.0);

	// Flying: every joule the condenser takes out reaches the envelope gas (one step later).
	TUniquePtr<FRigSim> Flying = IntegrationStarterRig();
	const TArray<int32> Scoop = IntegrationAddPiece(*Flying, TEXT("Scoop"), FVector(25.0, -225.0, 95.0));
	const TArray<int32> Condenser = IntegrationAddPiece(*Flying, TEXT("Condenser"), FVector(-125.0, -225.0, 80.0));
	Flying->GetFluids().Connect(Scoop[0], Condenser[0]);
	// Warm the condenser's air first, so it has heat to take at the cold working layer.
	FFluidContents Warm;
	Warm.GasMoles[static_cast<int32>(EGasSpecies::H2)] = 50.0;
	Warm.InternalEnergy = 50.0 * FFluidVolume::GasMolarEnergy(EGasSpecies::H2, 350.0);
	Flying->GetFluids().AddToPiece(Condenser[0], Warm);
	Flying->SetCondensersRunning(true);
	IntegrationRunSeconds(*Flying, 10.0);
	Flying->SetCondensersRunning(false);
	Flying->Step();
	AddInfo(FString::Printf(TEXT("Flying: condenser took %.1f kJ; the envelope gas received %.1f kJ"),
		Flying->GetCondenserHeatTotal() / 1000.0, Flying->GetHeat().GetOtherHeatTotal() / 1000.0));
	TestTrue(TEXT("the flying condenser took heat out"), Flying->GetCondenserHeatTotal() > 1000.0);
	TestEqual(TEXT("all of it went into the envelope gas"), Flying->GetHeat().GetOtherHeatTotal(), Flying->GetCondenserHeatTotal(), 1e-6);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// Every element is conserved across building, scooping, condensing, burning and deconstructing.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspIntegrationElementsConservedTest, "Gasp.Integration.ElementsConserved", GaspPlayTest::PlayTestFlags)

bool FGaspIntegrationElementsConservedTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	using namespace GaspIntegrationTest;
	FIntegrationScene Scene;
	const double MassBefore = Scene.Sim->GetTotalMass();
	const int32 Placed = Scene.Rig->GetRigSim()->BuildDemo();
	TestEqual(TEXT("the demo plant is built"), Placed, 6);
	Scene.Sim->GetHeat().SetBurnerThrottle(1.0);
	// The working layer's air is 165 K: set the condenser below it so it freezes ammonia out of the scooped air.
	Scene.Sim->SetCondenserTemperature(150.0);
	Scene.RunSeconds(30.0);
	TestTrue(TEXT("the scoop took air in"), Scene.Sim->GetFluids().GetScooped().GetTotalMoles() > 0.0);
	TestTrue(TEXT("the burner burned"), Scene.Sim->GetHeat().GetOxygenBurned() > 0.0);
	TestTrue(TEXT("the condenser ran"), Scene.Sim->GetCondenserHeatTotal() > 0.0);

	// Deconstruct everything the demo built.
	for (AGaspBuildPiece* Piece : Scene.Build->GetPieces())
	{
		if (Piece->GetPieceId() != FName(TEXT("Reactor")))
		{
			TestTrue(FString::Printf(TEXT("%s removed"), *Piece->GetPieceId().ToString()), Scene.Build->Remove(Piece));
		}
	}
	Scene.RunSeconds(1.0);
	TestEqual(TEXT("no plumbing left"), Scene.Sim->GetFluids().GetNetworkIds().Num(), 0);
	TestEqual(TEXT("the rig is back to its starting mass"), Scene.Sim->GetTotalMass(), MassBefore, 1e-6);

	FFluidContents In = Scene.Sim->GetFluids().GetScooped();
	In.Add(Scene.Sim->GetSupplied());
	const TArray<double> Expected = IntegrationElements(In);
	const TArray<double> Now = IntegrationElements(Scene.Sim->GetAllFluid());
	const TCHAR* Names[] = { TEXT("H"), TEXT("He"), TEXT("C"), TEXT("N"), TEXT("O") };
	for (int32 Element = 0; Element < ChemicalElementCount; ++Element)
	{
		AddInfo(FString::Printf(TEXT("%s: %.6f mol in, %.6f mol in pipes and sinks"), Names[Element], Expected[Element], Now[Element]));
		TestEqual(FString::Printf(TEXT("%s is conserved"), Names[Element]), Now[Element], Expected[Element], 1e-9 * FMath::Max(1.0, Expected[Element]));
	}
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// The frame rate changes nothing: at the same fixed-step count, every frame size gives bit-identical state, with
// actions (scoop, burner, a load, the vent) at the same steps.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspIntegrationFrameRateTest, "Gasp.Integration.FrameRateIndependent", GaspPlayTest::PlayTestFlags)

bool FGaspIntegrationFrameRateTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	using namespace GaspIntegrationTest;
	struct FResult { double Altitude, Speed, Pitch, Roll, Gas, Mass, Pressure, Burned; };
	auto RunAt = [](double FrameLength) -> FResult
	{
		TUniquePtr<FRigSim> Sim = IntegrationStarterRig();
		const TArray<int32> Scoop = IntegrationAddPiece(*Sim, TEXT("Scoop"), FVector(25.0, -225.0, 95.0));
		const TArray<int32> Tank = IntegrationAddPiece(*Sim, TEXT("Tank"), FVector(-125.0, -225.0, 100.0));
		Sim->GetFluids().Connect(Scoop[0], Tank[0]);
		const TArray<int32> Fuel = IntegrationAddPiece(*Sim, TEXT("Tank"), FVector(-125.0, 175.0, 100.0));
		const TArray<int32> Burner = IntegrationAddPiece(*Sim, TEXT("Burner"), FVector(25.0, 175.0, 95.0));
		const TArray<int32> Oxygen = IntegrationAddPiece(*Sim, TEXT("Tank"), FVector(175.0, 175.0, 100.0));
		Sim->GetFluids().Connect(Fuel[0], Burner[0]);
		Sim->GetFluids().Connect(Burner[1], Oxygen[0]);
		Sim->FillPiece(Fuel[0], EGasSpecies::H2, 20.0e5, 165.0);
		Sim->FillPiece(Oxygen[0], EGasSpecies::O2, 5.0e5, 165.0);

		// Frames as given, shortened to 1 ms near each action so every run acts at exactly the same step.
		auto RunTo = [&Sim, FrameLength](int64 Target)
		{
			while (Sim->GetStepCount() < Target)
			{
				const double Left = (Target - Sim->GetStepCount()) * HeatTuning::FixedStep;
				Sim->Advance(Left > 2.0 * FrameLength ? FrameLength : 0.001);
			}
		};
		Sim->SetScoopsRunning(true);
		RunTo(600);
		Sim->GetHeat().SetBurnerThrottle(1.0);
		RunTo(1200);
		Sim->AddLoad(500.0, FVector(5.0, 3.0, 0.0));
		RunTo(1800);
		Sim->GetHeat().SetBurnerThrottle(0.0);
		Sim->GetHeat().SetVentOpening(0.5);
		RunTo(2400);
		Sim->GetHeat().SetVentOpening(0.0);
		RunTo(3600);
		const FRigFlightState& State = Sim->GetState();
		return { State.Altitude, State.VerticalSpeed, State.Pitch, State.Roll, Sim->GetHeat().GetGasTemperature(), Sim->GetTotalMass(),
			Sim->GetFluids().GetNetwork(Sim->GetFluids().GetNetworkOf(Tank[0]))->GetPressure(), Sim->GetHeat().GetOxygenBurned() };
	};

	const FResult Reference = RunAt(1.0 / 60.0);
	AddInfo(FString::Printf(TEXT("At step 3600: %.6f m, %+.6f m/s, pitch %+.4f deg, roll %+.4f deg, gas %.3f K, %.3f kg, tank %.0f Pa, %.1f mol O2 burned"),
		Reference.Altitude, Reference.Speed, IntegrationDegrees(Reference.Pitch), IntegrationDegrees(Reference.Roll), Reference.Gas, Reference.Mass, Reference.Pressure, Reference.Burned));
	TestTrue(TEXT("the run did something: it burned and moved"), Reference.Burned > 0.0 && Reference.Roll != 0.0);
	for (const double Frame : { 1.0 / 30.0, 1.0 / 144.0, 0.1, 1.0 / 59.0 })
	{
		const FResult Other = RunAt(Frame);
		const bool bSame = Other.Altitude == Reference.Altitude && Other.Speed == Reference.Speed && Other.Pitch == Reference.Pitch
			&& Other.Roll == Reference.Roll && Other.Gas == Reference.Gas && Other.Mass == Reference.Mass
			&& Other.Pressure == Reference.Pressure && Other.Burned == Reference.Burned;
		TestTrue(FString::Printf(TEXT("frames of %.4f s give bit-identical state (altitude off by %g m)"), Frame, Other.Altitude - Reference.Altitude), bSame);
	}
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// What the starter rig does on its own: the report for the PM, and a check that it holds.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspIntegrationStarterRigReportTest, "Gasp.Integration.StarterRigReport", GaspPlayTest::PlayTestFlags)

bool FGaspIntegrationStarterRigReportTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	using namespace GaspIntegrationTest;
	TUniquePtr<FRigSim> Sim = IntegrationStarterRig();
	const double Start = Sim->GetState().Altitude;
	AddInfo(FString::Printf(TEXT("Starter rig: %.0f kg, reactor %.0f%% (%.2f MW), gas %.1f K, starts at %.3f game m (%.4f bar), pitch %+.3f deg, roll %+.3f deg"),
		Sim->GetTotalMass(), 100.0 * Sim->GetHeat().GetReactorThrottle(), Sim->GetHeat().SteadyDeliveredHeat(Sim->GetHeat().GetReactorThrottle()) / 1.0e6,
		Sim->GetHeat().GetGasTemperature(), Start, Sim->GetHeat().GetReadout().AmbientPressure / 1.0e5,
		IntegrationDegrees(Sim->GetState().Pitch), IntegrationDegrees(Sim->GetState().Roll)));
	double MaxOff10 = 0.0;
	double MaxOff60 = 0.0;
	for (const double Minute : { 1.0, 10.0, 30.0, 60.0 })
	{
		while (Sim->GetStepCount() < (int64)(Minute * 60.0 * IntegrationStepsPerSecond))
		{
			Sim->Step();
			const double Off = FMath::Abs(Sim->GetState().Altitude - Start);
			MaxOff60 = FMath::Max(MaxOff60, Off);
			if (Sim->GetStepCount() <= 600 * IntegrationStepsPerSecond)
			{
				MaxOff10 = MaxOff60;
			}
		}
		AddInfo(FString::Printf(TEXT("  %2.0f min: %.4f m (%+.4f), climb %+.5f m/s, pitch %+.3f deg, roll %+.3f deg, gas %.2f K"),
			Minute, Sim->GetState().Altitude, Sim->GetState().Altitude - Start, Sim->GetState().VerticalSpeed,
			IntegrationDegrees(Sim->GetState().Pitch), IntegrationDegrees(Sim->GetState().Roll), Sim->GetHeat().GetGasTemperature()));
	}
	AddInfo(FString::Printf(TEXT("Largest excursion: %.4f m in 10 min, %.4f m in an hour"), MaxOff10, MaxOff60));
	TestTrue(TEXT("it holds within 0.1 m over 10 minutes"), MaxOff10 < 0.1);
	TestTrue(TEXT("it holds within 0.1 m over an hour"), MaxOff60 < 0.1);

	// Disturbed: what building does to it, unattended. A load is set down at the deck's centre at t = 0, with the
	// reactor at the starter throttle and then at full. Reported, not asserted: these are numbers for the design.
	struct FCase { const TCHAR* Name; double Kg; double Throttle; };
	const FCase Cases[] = {
		{ TEXT("player steps off (-100 kg)"), -100.0, MachineTuning::StarterReactorThrottle },
		{ TEXT("one empty tank (+380 kg)"), 380.0, MachineTuning::StarterReactorThrottle },
		{ TEXT("one empty tank (+380 kg), reactor at full"), 380.0, 1.0 },
		{ TEXT("a tonne of plant (+1000 kg), reactor at full"), 1000.0, 1.0 },
	};
	for (const FCase& Case : Cases)
	{
		TUniquePtr<FRigSim> Loaded = IntegrationStarterRig();
		const double From = Loaded->GetState().Altitude;
		if (Case.Kg > 0.0)
		{
			Loaded->AddLoad(Case.Kg, FVector(0.0, 0.0, 1.0));
		}
		else
		{
			// The player's load is the one after the canisters' (AddStartingLoad's order).
			const TArray<int32> Ids = UGaspRigSimComponent::AddStartingLoad(*MakeUnique<FRigSim>(), GetDefault<AGaspRig>()->O2CanisterSpots);
			Loaded->SetLoadDryMass(Ids[GetDefault<AGaspRig>()->O2CanisterSpots.Num()], 0.0);
		}
		Loaded->GetHeat().SetReactorThrottle(Case.Throttle);
		const double Float = Loaded->GetHeat().FindHeatedFloatAltitude();
		double Lowest = From;
		double Highest = From;
		FString Line = FString::Printf(TEXT("%s: from %.1f m (new heated float %.1f m):"), Case.Name, From, Float);
		bool bCrushed = false;
		for (const double Minute : { 1.0, 10.0, 60.0 })
		{
			while (Loaded->GetStepCount() < (int64)(Minute * 60.0 * IntegrationStepsPerSecond) && !bCrushed)
			{
				Loaded->Step();
				Lowest = FMath::Min(Lowest, Loaded->GetState().Altitude);
				Highest = FMath::Max(Highest, Loaded->GetState().Altitude);
				bCrushed = Loaded->GetBuoyancy().IsPastCrushDepth();
			}
			Line += bCrushed ? FString::Printf(TEXT("  past crush depth by %.0f min"), Minute)
				: FString::Printf(TEXT("  %.0f min %.1f m (%+.2f m/s)"), Minute, Loaded->GetState().Altitude, Loaded->GetState().VerticalSpeed);
			if (bCrushed)
			{
				break;
			}
		}
		AddInfo(Line + FString::Printf(TEXT("; lowest %.1f m, highest %.1f m"), Lowest, Highest));
	}
	return true;
}

#endif // WITH_DEV_AUTOMATION_TESTS
