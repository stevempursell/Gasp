// Tests for the buoyancy core (backlog F2). They check rules (a balanced rig holds altitude, added mass sinks it,
// hotter gas raises it, an off-centre load tilts it toward the load, frame rate does not matter), and take the float
// altitude, the gas temperature and the expected trim angles from the model's own code, not from hand-made numbers.

#include "Misc/AutomationTest.h"
#include "Sim/GaspAtmosphere.h"
#include "Sim/GaspBuoyancy.h"
#include "Sim/GaspBuoyancyTuning.h"

#if WITH_DEV_AUTOMATION_TESTS

using namespace Gasp::Sim;

namespace
{
	constexpr EAutomationTestFlags BuoyancyTestFlags = EAutomationTestFlags::EditorContext | EAutomationTestFlags::EngineFilter;

	constexpr double FrameSeconds = 1.0 / 60.0;

	/** The test rig: 10 t of hardware, symmetric about the centre line, under a 100,000 m^3 envelope whose centre of
	 *  lift is 40 m above the deck. The gas temperature is the one the model says floats it at altitude 0. */
	constexpr double RigMass = 10000.0;
	constexpr double RigVolume = 100000.0;

	FEnvelopeConfig TestEnvelope()
	{
		FEnvelopeConfig Envelope;
		Envelope.Volume = RigVolume;
		Envelope.CentreOfLift = FVector(0.0, 0.0, 40.0);
		return Envelope;
	}

	void AddBalancedHardware(FRigBuoyancy& Rig)
	{
		Rig.AddMass(7000.0, FVector(0.0, 0.0, 0.0));    // deck and frame
		Rig.AddMass(500.0, FVector(5.0, 0.0, 1.0));     // machine, forward
		Rig.AddMass(500.0, FVector(-5.0, 0.0, 1.0));    // machine, aft
		Rig.AddMass(1000.0, FVector(0.0, 0.0, 40.0));   // envelope fabric and frame
		Rig.AddMass(500.0, FVector(0.0, 6.0, 1.0));     // tank, right
		Rig.AddMass(500.0, FVector(0.0, -6.0, 1.0));    // tank, left
	}

	/** A balanced 10 t rig at rest at its float altitude, which is altitude 0. */
	FRigBuoyancy MakeFloatingRig()
	{
		FRigBuoyancy Rig(TestEnvelope());
		AddBalancedHardware(Rig);
		Rig.SetGasTemperature(FRigBuoyancy::RequiredGasTemperature(Rig.GetTotalMass(), 0.0, RigVolume));
		FRigFlightState Start;
		Start.Altitude = Rig.FindFloatAltitude();
		Rig.SetState(Start);
		return Rig;
	}

	/** Feeds frame times from Next() until the rig has run exactly TargetSteps fixed steps. Near the end it switches to
	 *  1 ms frames (at most one step each) so it lands on the target without overshooting. */
	template <typename FrameSource>
	void RunToStep(FRigBuoyancy& Rig, int64 TargetSteps, FrameSource Next)
	{
		while (Rig.GetStepCount() < TargetSteps)
		{
			const int64 Remaining = TargetSteps - Rig.GetStepCount();
			double Frame = Next();
			if (Frame >= static_cast<double>(Remaining - 1) * BuoyancyTuning::FixedStep)
			{
				Frame = 0.001;
			}
			Rig.Advance(Frame);
		}
	}

	void RunFor(FRigBuoyancy& Rig, double Seconds)
	{
		const int64 Target = Rig.GetStepCount() + FMath::RoundToInt64(Seconds / BuoyancyTuning::FixedStep);
		RunToStep(Rig, Target, [] { return FrameSeconds; });
	}

	struct FSettleReport
	{
		double SettleTime = -1.0;   // s when the altitude last entered the band and stayed; -1 if it never did
		double PeakSpeed = 0.0;     // m/s, largest absolute vertical speed
		double Overshoot = 0.0;     // m, furthest past the target on the far side from the start
	};

	/** Runs for Seconds and reports when the altitude settled inside Target +/- Band. */
	FSettleReport RunAndWatchAltitude(FRigBuoyancy& Rig, double Target, double Band, double Seconds)
	{
		FSettleReport Report;
		const double StartSide = FMath::Sign(Rig.GetState().Altitude - Target);
		const int64 Steps = FMath::RoundToInt64(Seconds / BuoyancyTuning::FixedStep);
		bool bInside = false;
		for (int64 Step = 1; Step <= Steps; ++Step)
		{
			Rig.Advance(BuoyancyTuning::FixedStep);
			const FRigFlightState& State = Rig.GetState();
			const double Error = State.Altitude - Target;
			Report.PeakSpeed = FMath::Max(Report.PeakSpeed, FMath::Abs(State.VerticalSpeed));
			if (StartSide != 0.0 && FMath::Sign(Error) == -StartSide)
			{
				Report.Overshoot = FMath::Max(Report.Overshoot, FMath::Abs(Error));
			}
			const bool bNowInside = FMath::Abs(Error) <= Band;
			if (bNowInside && !bInside) { Report.SettleTime = Step * BuoyancyTuning::FixedStep; }
			if (!bNowInside) { Report.SettleTime = -1.0; }
			bInside = bNowInside;
		}
		return Report;
	}

	/** Expected steady trim angles from the model's own centre of mass and centre of lift. */
	double ExpectedPitch(const FRigBuoyancy& Rig)
	{
		const FVector D = Rig.GetCentreOfMass() - Rig.GetEnvelope().CentreOfLift;
		return FMath::Atan(D.X / D.Z);
	}

	double ExpectedRoll(const FRigBuoyancy& Rig)
	{
		const FVector D = Rig.GetCentreOfMass() - Rig.GetEnvelope().CentreOfLift;
		return FMath::Atan(-D.Y / D.Z);
	}
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspBuoyancyMassTest, "Gasp.Sim.Buoyancy.MassAndCentreOfMass", BuoyancyTestFlags)
bool FGaspBuoyancyMassTest::RunTest(const FString& Parameters)
{
	FRigBuoyancy Rig(TestEnvelope());
	AddBalancedHardware(Rig);
	TestEqual(TEXT("Total mass is the sum of the point masses"), Rig.GetTotalMass(), RigMass, 1.0e-9);
	const FVector Balanced = Rig.GetCentreOfMass();
	TestEqual(TEXT("A symmetric rig's centre of mass is on the centre line (X)"), Balanced.X, 0.0, 1.0e-12);
	TestEqual(TEXT("A symmetric rig's centre of mass is on the centre line (Y)"), Balanced.Y, 0.0, 1.0e-12);

	const int32 Tank = Rig.AddMass(0.0, FVector(10.0, 0.0, 0.0));
	TestEqual(TEXT("An empty tank adds no mass"), Rig.GetTotalMass(), RigMass, 1.0e-9);
	TestTrue(TEXT("Filling a tank by id works"), Rig.SetMass(Tank, 1000.0));
	TestEqual(TEXT("Filling a tank adds its mass"), Rig.GetTotalMass(), RigMass + 1000.0, 1.0e-9);
	TestEqual(TEXT("A forward tank moves the centre of mass forward by m x / M"), Rig.GetCentreOfMass().X,
		1000.0 * 10.0 / (RigMass + 1000.0), 1.0e-9);
	TestTrue(TEXT("Moving a tank by id works"), Rig.SetMassPosition(Tank, FVector(0.0, -10.0, 0.0)));
	TestEqual(TEXT("A tank moved to the left pulls the centre of mass left"), Rig.GetCentreOfMass().Y,
		-1000.0 * 10.0 / (RigMass + 1000.0), 1.0e-9);
	TestTrue(TEXT("Removing a tank by id works"), Rig.RemoveMass(Tank));
	TestFalse(TEXT("Removing it twice fails"), Rig.RemoveMass(Tank));
	TestFalse(TEXT("Unknown ids are refused"), Rig.SetMass(Tank, 5.0));
	TestEqual(TEXT("Mass is back where it started"), Rig.GetTotalMass(), RigMass, 1.0e-9);
	TestTrue(TEXT("Centre of mass is back on the centre line"), Rig.GetCentreOfMass().Equals(Balanced, 1.0e-12));
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspBuoyancyHoldsTest, "Gasp.Sim.Buoyancy.BalancedRigHoldsAltitude", BuoyancyTestFlags)
bool FGaspBuoyancyHoldsTest::RunTest(const FString& Parameters)
{
	// 1. Started at its float altitude, a balanced rig stays there for ten minutes, level.
	{
		FRigBuoyancy Rig = MakeFloatingRig();
		const double Float = Rig.GetState().Altitude;
		TestEqual(TEXT("The rig floats at altitude 0 with the gas temperature the model asks for"), Float, 0.0, 1.0e-6);
		double WorstDrift = 0.0;
		double WorstTilt = 0.0;
		for (int32 Second = 0; Second < 600; ++Second)
		{
			RunFor(Rig, 1.0);
			WorstDrift = FMath::Max(WorstDrift, FMath::Abs(Rig.GetState().Altitude - Float));
			WorstTilt = FMath::Max(WorstTilt, FMath::Max(FMath::Abs(Rig.GetState().Pitch), FMath::Abs(Rig.GetState().Roll)));
		}
		TestTrue(FString::Printf(TEXT("Drift over 600 s stays under 1 cm (worst %.2e m)"), WorstDrift), WorstDrift < 0.01);
		TestTrue(FString::Printf(TEXT("A balanced rig stays level (worst %.2e rad)"), WorstTilt), WorstTilt < 1.0e-9);
	}

	// 2. Displaced 20 m up or down and let go, it returns without bouncing: no more than 2 cm past its float altitude,
	//    and inside +/- 10 cm within 150 s, staying there to 300 s.
	for (const double Displacement : { 20.0, -20.0 })
	{
		FRigBuoyancy Rig = MakeFloatingRig();
		const double Float = Rig.GetState().Altitude;
		FRigFlightState Start = Rig.GetState();
		Start.Altitude += Displacement;
		Rig.SetState(Start);
		const FSettleReport Report = RunAndWatchAltitude(Rig, Float, 0.1, 300.0);
		AddInfo(FString::Printf(TEXT("Displaced %+.0f m: settled within 0.1 m after %.1f s, overshoot %.3f m, peak speed %.2f m/s"),
			Displacement, Report.SettleTime, Report.Overshoot, Report.PeakSpeed));
		TestTrue(FString::Printf(TEXT("No bounce from %+.0f m: overshoot %.3f m <= 0.02 m"), Displacement, Report.Overshoot),
			Report.Overshoot <= 0.02);
		TestTrue(FString::Printf(TEXT("Settles from %+.0f m inside 0.1 m by 150 s (took %.1f s)"), Displacement, Report.SettleTime),
			Report.SettleTime >= 0.0 && Report.SettleTime <= 150.0);
	}
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspBuoyancyAddedMassTest, "Gasp.Sim.Buoyancy.AddedMassSinks", BuoyancyTestFlags)
bool FGaspBuoyancyAddedMassTest::RunTest(const FString& Parameters)
{
	FRigBuoyancy Rig = MakeFloatingRig();
	const double Before = Rig.GetState().Altitude;
	Rig.AddMass(1000.0, FVector::ZeroVector); // a tonne of cargo on the centre line
	TestTrue(TEXT("Lift is now less than weight"), Rig.ComputeForces().Lift < Rig.ComputeForces().Weight);

	const double NewFloat = Rig.FindFloatAltitude();
	TestTrue(FString::Printf(TEXT("The new float altitude (%.2f m) is lower"), NewFloat), NewFloat < Before - 1.0);

	RunFor(Rig, 5.0);
	TestTrue(TEXT("It starts sinking"), Rig.GetState().VerticalSpeed < 0.0);

	const FSettleReport Report = RunAndWatchAltitude(Rig, NewFloat, 0.1, 400.0);
	AddInfo(FString::Printf(TEXT("+1 t: float altitude %.2f -> %.2f m, settled in 0.1 m after %.1f s more, peak sink %.2f m/s"),
		Before, NewFloat, Report.SettleTime, Report.PeakSpeed));
	TestTrue(TEXT("It settles at the new float altitude"), Report.SettleTime >= 0.0);
	TestTrue(FString::Printf(TEXT("Without bouncing (overshoot %.3f m)"), Report.Overshoot), Report.Overshoot <= 0.02);
	TestTrue(TEXT("A centred load keeps it level"), FMath::Abs(Rig.GetState().Pitch) < 1.0e-9 && FMath::Abs(Rig.GetState().Roll) < 1.0e-9);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspBuoyancyHotterTest, "Gasp.Sim.Buoyancy.HotterGasRaises", BuoyancyTestFlags)
bool FGaspBuoyancyHotterTest::RunTest(const FString& Parameters)
{
	FRigBuoyancy Rig = MakeFloatingRig();
	const double Before = Rig.GetState().Altitude;
	Rig.SetGasTemperature(Rig.GetGasTemperature() * 1.1);
	TestTrue(TEXT("Lift is now more than weight"), Rig.ComputeForces().Lift > Rig.ComputeForces().Weight);

	const double NewFloat = Rig.FindFloatAltitude();
	TestTrue(FString::Printf(TEXT("The new float altitude (%.2f m) is higher"), NewFloat), NewFloat > Before + 1.0);

	RunFor(Rig, 5.0);
	TestTrue(TEXT("It starts climbing"), Rig.GetState().VerticalSpeed > 0.0);

	const FSettleReport Report = RunAndWatchAltitude(Rig, NewFloat, 0.1, 400.0);
	TestTrue(TEXT("It settles at the new float altitude"), Report.SettleTime >= 0.0);
	TestTrue(FString::Printf(TEXT("Without bouncing (overshoot %.3f m)"), Report.Overshoot), Report.Overshoot <= 0.02);

	// Cooler gas does the opposite.
	FRigBuoyancy Cooler = MakeFloatingRig();
	Cooler.SetGasTemperature(Cooler.GetGasTemperature() * 0.9);
	TestTrue(TEXT("Cooler gas floats lower"), Cooler.FindFloatAltitude() < Before - 1.0);
	RunFor(Cooler, 5.0);
	TestTrue(TEXT("Cooler gas sinks it"), Cooler.GetState().VerticalSpeed < 0.0);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspBuoyancyTiltTest, "Gasp.Sim.Buoyancy.OffCentreLoadTilts", BuoyancyTestFlags)
bool FGaspBuoyancyTiltTest::RunTest(const FString& Parameters)
{
	// Forward load: nose down (negative pitch). Right load: right side down (positive roll). Both together: both.
	struct FCase
	{
		const TCHAR* Name;
		FVector Position;
	};
	const FCase Cases[] = {
		{ TEXT("forward"), FVector(15.0, 0.0, 0.0) },
		{ TEXT("aft"), FVector(-15.0, 0.0, 0.0) },
		{ TEXT("right"), FVector(0.0, 12.0, 0.0) },
		{ TEXT("left"), FVector(0.0, -12.0, 0.0) },
		{ TEXT("forward right"), FVector(15.0, 12.0, 0.0) },
	};
	for (const FCase& Case : Cases)
	{
		FRigBuoyancy Rig = MakeFloatingRig();
		Rig.AddMass(1000.0, Case.Position);
		const double WantPitch = ExpectedPitch(Rig);
		const double WantRoll = ExpectedRoll(Rig);

		RunFor(Rig, 2.0);
		const FRigFlightState Early = Rig.GetState();
		if (Case.Position.X != 0.0)
		{
			TestTrue(FString::Printf(TEXT("%s: pitch starts toward the load"), Case.Name),
				FMath::Sign(Early.Pitch) == -FMath::Sign(Case.Position.X));
		}
		if (Case.Position.Y != 0.0)
		{
			TestTrue(FString::Printf(TEXT("%s: roll starts toward the load"), Case.Name),
				FMath::Sign(Early.Roll) == FMath::Sign(Case.Position.Y));
		}

		RunFor(Rig, 118.0);
		const FRigFlightState Settled = Rig.GetState();
		AddInfo(FString::Printf(TEXT("1 t %s: pitch %.3f deg (expected %.3f), roll %.3f deg (expected %.3f)"), Case.Name,
			FMath::RadiansToDegrees(Settled.Pitch), FMath::RadiansToDegrees(WantPitch),
			FMath::RadiansToDegrees(Settled.Roll), FMath::RadiansToDegrees(WantRoll)));
		TestEqual(FString::Printf(TEXT("%s: pitch settles where the centre of mass hangs below the centre of lift"), Case.Name),
			Settled.Pitch, WantPitch, 1.0e-4);
		TestEqual(FString::Printf(TEXT("%s: roll settles where the centre of mass hangs below the centre of lift"), Case.Name),
			Settled.Roll, WantRoll, 1.0e-4);
		TestTrue(FString::Printf(TEXT("%s: and stays there (rates %.1e, %.1e rad/s)"), Case.Name, Settled.PitchRate, Settled.RollRate),
			FMath::Abs(Settled.PitchRate) < 1.0e-5 && FMath::Abs(Settled.RollRate) < 1.0e-5);
		TestTrue(FString::Printf(TEXT("%s: the tilt is visible, over 1 degree"), Case.Name),
			FMath::Max(FMath::Abs(Settled.Pitch), FMath::Abs(Settled.Roll)) > FMath::DegreesToRadians(1.0));
	}
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspBuoyancyFrameRateTest, "Gasp.Sim.Buoyancy.FrameRateIndependent", BuoyancyTestFlags)
bool FGaspBuoyancyFrameRateTest::RunTest(const FString& Parameters)
{
	// A busy scenario (displaced, hotter gas, off-centre load) run for two minutes of fixed steps, fed by different
	// frame times. The fixed step makes the outcome identical, not merely close.
	auto MakeScenario = []
	{
		FRigBuoyancy Rig = MakeFloatingRig();
		FRigFlightState Start = Rig.GetState();
		Start.Altitude += 10.0;
		Rig.SetState(Start);
		Rig.SetGasTemperature(Rig.GetGasTemperature() * 1.05);
		Rig.AddMass(400.0, FVector(8.0, -6.0, 0.0));
		return Rig;
	};
	const int64 Steps = FMath::RoundToInt64(120.0 / BuoyancyTuning::FixedStep);

	FRigBuoyancy Reference = MakeScenario();
	RunToStep(Reference, Steps, [] { return BuoyancyTuning::FixedStep; });
	const FRigFlightState Want = Reference.GetState();

	struct FFeed
	{
		const TCHAR* Name;
		TFunction<double()> Next;
	};
	uint32 Seed = 12345;
	TArray<FFeed> Feeds;
	Feeds.Add({ TEXT("20 fps"), [] { return 1.0 / 20.0; } });
	Feeds.Add({ TEXT("30 fps"), [] { return 1.0 / 30.0; } });
	Feeds.Add({ TEXT("90 fps"), [] { return 1.0 / 90.0; } });
	Feeds.Add({ TEXT("144 fps"), [] { return 1.0 / 144.0; } });
	Feeds.Add({ TEXT("irregular 4-60 ms"), [&Seed]
	{
		Seed = Seed * 1664525u + 1013904223u; // fixed-seed LCG, so the run is repeatable
		return 0.004 + 0.056 * (Seed >> 8) / static_cast<double>(1u << 24);
	} });

	for (const FFeed& Feed : Feeds)
	{
		FRigBuoyancy Rig = MakeScenario();
		RunToStep(Rig, Steps, Feed.Next);
		const FRigFlightState Got = Rig.GetState();
		TestEqual(FString::Printf(TEXT("%s: same altitude"), Feed.Name), Got.Altitude, Want.Altitude, 1.0e-9);
		TestEqual(FString::Printf(TEXT("%s: same vertical speed"), Feed.Name), Got.VerticalSpeed, Want.VerticalSpeed, 1.0e-9);
		TestEqual(FString::Printf(TEXT("%s: same pitch"), Feed.Name), Got.Pitch, Want.Pitch, 1.0e-9);
		TestEqual(FString::Printf(TEXT("%s: same roll"), Feed.Name), Got.Roll, Want.Roll, 1.0e-9);
	}

	// A long stall runs at most MaxStepsPerFrame steps, and the render state blends between the last two steps.
	FRigBuoyancy Stalled = MakeScenario();
	TestEqual(TEXT("A 1 s stall runs only the capped number of steps"), Stalled.Advance(1.0), BuoyancyTuning::MaxStepsPerFrame);
	FRigBuoyancy Blend = MakeScenario();
	Blend.Advance(BuoyancyTuning::FixedStep);
	const double Low = Blend.GetState().Altitude;
	Blend.Advance(BuoyancyTuning::FixedStep);
	const double High = Blend.GetState().Altitude;
	Blend.Advance(0.5 * BuoyancyTuning::FixedStep);
	TestEqual(TEXT("Half a step left over blends the render altitude halfway"), Blend.GetInterpolatedState().Altitude,
		0.5 * (Low + High), FMath::Abs(High - Low) * 1.0e-6 + 1.0e-12);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspBuoyancyNumbersTest, "Gasp.Sim.Buoyancy.ExampleNumbers", BuoyancyTestFlags)
bool FGaspBuoyancyNumbersTest::RunTest(const FString& Parameters)
{
	// Example numbers for a 10 t rig at the 1 bar level of the working layer (altitude 0), for the hand-back to
	// Steve. Each case is built as a rig and checked: lift equals weight at altitude 0.
	const FAtmosphereSample Air = FAtmosphereModel::Get().Sample(0.0);
	AddInfo(FString::Printf(TEXT("Air at altitude 0: %.0f Pa, %.1f K, %.4f kg/m3"), Air.Pressure, Air.Temperature, Air.Density));

	auto MakeRig = [](double Volume, double GasTemperature)
	{
		FEnvelopeConfig Envelope = TestEnvelope();
		Envelope.Volume = Volume;
		FRigBuoyancy Rig(Envelope);
		AddBalancedHardware(Rig);
		Rig.SetGasTemperature(GasTemperature);
		return Rig;
	};

	for (const double GasTemperature : { 220.0, 250.0, 330.0, 400.0, 500.0 })
	{
		const double Volume = FRigBuoyancy::RequiredVolume(RigMass, 0.0, GasTemperature);
		FRigBuoyancy Rig = MakeRig(Volume, GasTemperature);
		const FRigForces Forces = Rig.ComputeForces();
		AddInfo(FString::Printf(TEXT("Gas %.0f K: envelope %.0f m3 (sphere %.1f m across), %.2f t of hydrogen, stiffness %.1f N per game m"),
			GasTemperature, Volume, 2.0 * FMath::Pow(3.0 * Volume / (4.0 * UE_DOUBLE_PI), 1.0 / 3.0), Forces.GasMass / 1000.0,
			Forces.Stiffness));
		TestEqual(FString::Printf(TEXT("Gas %.0f K: that envelope's lift equals the weight at altitude 0"), GasTemperature),
			Forces.Lift, Forces.Weight, Forces.Weight * 1.0e-9);
	}

	// With a fixed gas temperature, climbing cools the air around the envelope as well as thinning it. If the gas is
	// only a little warmer than the air, the cooling wins, lift grows as the rig climbs and the float is unstable.
	// Find the gas temperature where the stiffness changes sign.
	double Cold = Air.Temperature;
	double Hot = 1000.0;
	auto Stiffness = [&MakeRig](double GasTemperature)
	{
		return MakeRig(FRigBuoyancy::RequiredVolume(RigMass, 0.0, GasTemperature), GasTemperature).ComputeForces().Stiffness;
	};
	TestTrue(TEXT("Hot gas floats stably"), Stiffness(Hot) > 0.0);
	if (Stiffness(Cold) < 0.0)
	{
		for (int32 Iteration = 0; Iteration < 60; ++Iteration)
		{
			const double Middle = 0.5 * (Cold + Hot);
			(Stiffness(Middle) > 0.0 ? Hot : Cold) = Middle;
		}
		AddInfo(FString::Printf(TEXT("Stable float at altitude 0 needs gas above %.1f K (%.2f x ambient) with a fixed gas temperature"),
			Hot, Hot / Air.Temperature));
	}

	for (const double Volume : { 75000.0, 100000.0, 150000.0, 200000.0 })
	{
		const double GasTemperature = FRigBuoyancy::RequiredGasTemperature(RigMass, 0.0, Volume);
		FRigBuoyancy Rig = MakeRig(Volume, GasTemperature);
		const FRigForces Forces = Rig.ComputeForces();
		TestEqual(FString::Printf(TEXT("Envelope %.0f m3: that gas temperature's lift equals the weight at altitude 0"), Volume),
			Forces.Lift, Forces.Weight, Forces.Weight * 1.0e-9);

		// Then 10% hotter gas: how fast it climbs, and where and when it stops.
		Rig.SetGasTemperature(GasTemperature * 1.1);
		const double NewFloat = Rig.FindFloatAltitude();
		const FSettleReport Report = RunAndWatchAltitude(Rig, NewFloat, 1.0, 900.0);
		AddInfo(FString::Printf(TEXT("Envelope %.0f m3: gas %.1f K floats (stiffness %.1f N/m); at %.1f K (+10%%) it climbs at up to %.2f m/s to %.1f game m (%.1f km real), within 1 m after %.0f s (-1 = not within 900 s)"),
			Volume, GasTemperature, Forces.Stiffness, GasTemperature * 1.1, Report.PeakSpeed, NewFloat,
			FRigBuoyancy::ToModelAltitude(NewFloat) / 1000.0, Report.SettleTime));
		TestTrue(FString::Printf(TEXT("Envelope %.0f m3: 10%% hotter gas floats higher"), Volume), NewFloat > 0.0);
		TestTrue(FString::Printf(TEXT("Envelope %.0f m3: 10%% hotter gas climbs"), Volume), Report.PeakSpeed > 0.0);
	}
	return true;
}

#endif
