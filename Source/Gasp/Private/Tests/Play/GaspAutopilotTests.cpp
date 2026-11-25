// Tests for the altitude hold (backlog F9; Steve, 2026-11-25), run on a headless FRigSim built as the game builds a
// rig: the starting load (UGaspRigSimComponent::AddStartingLoad), plus a burner between a hydrogen tank and an oxygen
// tank from the piece table (hydrogen at 200 bar, oxygen at 100 bar), at rest at its heated float. Then a load is set
// down and the hour after is measured.
//
// The rules checked: with hold on, the rig gets back to its target after a 380 kg tank and stays there for an hour;
// without hold it sinks away as F8 found; the burner is only lit with the reactor at full and the rig sinking (or
// more than the holding band below its target, climbing slower than planned); a new
// target is reached at a steady rate without overshooting; and the frame rate changes nothing.
// Gasp.Sim.Autopilot.Report prints the numbers for the design: the 380 kg tank and a tonne, hold off and on.

#include "GaspPlayTestWorld.h"

#include "Play/Build/GaspBuildPieces.h"
#include "Play/Rig/GaspRigSimComponent.h"
#include "Sim/GaspAltitudeHold.h"
#include "Sim/GaspGas.h"
#include "Sim/GaspHeatTuning.h"
#include "Sim/GaspRigSim.h"

#if WITH_DEV_AUTOMATION_TESTS

namespace GaspAutopilotTest
{
	using namespace Gasp::Sim;

	constexpr int32 AutopilotStepsPerSecond = 60;
	constexpr double AutopilotHydrogenPressure = 200.0e5;
	constexpr double AutopilotOxygenPressure = 100.0e5;
	constexpr double AutopilotFillKelvin = 165.0;

	/** Within this of the target counts as holding, game m (AltitudeHoldTuning::HoldingBand). */
	constexpr double AutopilotBand = AltitudeHoldTuning::HoldingBand;

	/** Adds a build piece's plumbing and load to a headless rig as the build component would. Returns its F3 pieces. */
	TArray<int32> AutopilotAddPiece(FRigSim& Sim, FName Id, const FVector& CentreCm)
	{
		const FGaspPieceDef* Def = GaspBuild::FindPiece(Id);
		check(Def);
		TArray<int32> Pieces;
		for (int32 Volume = 0; Volume < Def->FluidVolumeCount(); ++Volume)
		{
			Pieces.Add(Sim.GetFluids().AddPiece(Def->FluidVolume));
		}
		if (Def->Kind == EGaspPieceKind::Burner)
		{
			Sim.SetBurnerFeeds(Pieces[0], Pieces[1]);
		}
		Sim.AddLoad(Def->DryMassKg, CentreCm / 100.0, Pieces);
		return Pieces;
	}

	/** The starter rig with a burner fed from a full hydrogen tank and a full oxygen tank, at rest at its float. */
	struct FAutopilotRig
	{
		FAutopilotRig()
		{
			Sim = MakeUnique<FRigSim>();
			Sim->SetReactorInstalled(false);
			UGaspRigSimComponent::AddStartingLoad(*Sim, GetDefault<AGaspRig>()->O2CanisterSpots);
			// Starboard, as gasp.Rig.Demo lays it out: hydrogen tank -> burner <- oxygen tank.
			const TArray<int32> Fuel = AutopilotAddPiece(*Sim, TEXT("Tank"), FVector(25.0, 175.0, 100.0));
			const TArray<int32> Burner = AutopilotAddPiece(*Sim, TEXT("Burner"), FVector(175.0, 175.0, 95.0));
			const TArray<int32> Oxygen = AutopilotAddPiece(*Sim, TEXT("Tank"), FVector(325.0, 175.0, 100.0));
			Sim->GetFluids().Connect(Fuel[0], Burner[0]);
			Sim->GetFluids().Connect(Burner[1], Oxygen[0]);
			Sim->FillPiece(Fuel[0], EGasSpecies::H2, AutopilotHydrogenPressure, AutopilotFillKelvin);
			Sim->FillPiece(Oxygen[0], EGasSpecies::O2, AutopilotOxygenPressure, AutopilotFillKelvin);
			Sim->StartFlightAtHeatedFloat();
			Start = Sim->GetState().Altitude;
		}

		double OxygenKg() const { return Sim->GetHeat().GetOxygenBurned() * MolarMassOf(EGasSpecies::O2); }

		TUniquePtr<FRigSim> Sim;
		double Start = 0.0;
	};


	/** What a run did, measured every fixed step. */
	struct FAutopilotRun
	{
		double Lowest = TNumericLimits<double>::Max();
		double Highest = TNumericLimits<double>::Lowest();
		/** Last time the rig was outside the band round the target, s (0 if never). */
		double LastOutside = 0.0;
		/** Fastest climb and descent, m/s. */
		double FastestClimb = 0.0;
		double FastestDescent = 0.0;
		double BurnerSeconds = 0.0;
		int32 BurnerLightings = 0;
		double VentSeconds = 0.0;
		/** Steps where the hold lit the burner without the reactor at full and the rig sinking or below the band. */
		int32 BurnerRuleBroken = 0;
		/** Steps where it did so without the reactor at full and the rig sinking (the literal rule). */
		int32 BurnerLitNotSinking = 0;
		bool bCrushed = false;
	};

	/** Runs fixed steps up to a step count, measuring against the hold's target (or a given one with hold off). */
	void AutopilotRunTo(FAutopilotRig& Rig, int64 StepCount, double Target, FAutopilotRun& Run)
	{
		FRigSim& Sim = *Rig.Sim;
		const FAltitudeHold& Hold = Sim.GetAltitudeHold();
		bool bWasLit = Sim.GetHeat().GetBurnerThrottle() > 0.0;
		while (Sim.GetStepCount() < StepCount && !Run.bCrushed)
		{
			// The state the autopilot reads at the start of this step.
			const double SpeedBefore = Sim.GetState().VerticalSpeed;
			const double AltitudeBefore = Sim.GetState().Altitude;
			Sim.Step();
			const double Seconds = (double)Sim.GetStepCount() / AutopilotStepsPerSecond;
			const double Altitude = Sim.GetState().Altitude;
			Run.Lowest = FMath::Min(Run.Lowest, Altitude);
			Run.Highest = FMath::Max(Run.Highest, Altitude);
			Run.FastestClimb = FMath::Max(Run.FastestClimb, Sim.GetState().VerticalSpeed);
			Run.FastestDescent = FMath::Max(Run.FastestDescent, -Sim.GetState().VerticalSpeed);
			if (FMath::Abs(Altitude - Target) > AutopilotBand)
			{
				Run.LastOutside = Seconds;
			}
			const double Burner = Sim.GetHeat().GetBurnerThrottle();
			if (Burner > 0.0)
			{
				Run.BurnerSeconds += 1.0 / AutopilotStepsPerSecond;
				Run.BurnerLightings += bWasLit ? 0 : 1;
				if (Hold.IsEngaged() && !Hold.IsHeld(EHoldControl::Burner))
				{
					const bool bReactorFull = Sim.GetHeat().GetReactorThrottle() >= 1.0;
					const bool bSinking = SpeedBefore < 0.0;
					const bool bBelowBand = AltitudeBefore < Hold.GetTarget() - AltitudeHoldTuning::HoldingBand
						&& SpeedBefore < Hold.GetReadout().PlannedClimb;
					Run.BurnerRuleBroken += bReactorFull && (bSinking || bBelowBand) ? 0 : 1;
					Run.BurnerLitNotSinking += bReactorFull && bSinking ? 0 : 1;
				}
			}
			bWasLit = Burner > 0.0;
			if (Sim.GetHeat().GetVentOpening() > 0.0)
			{
				Run.VentSeconds += 1.0 / AutopilotStepsPerSecond;
			}
			Run.bCrushed = Sim.GetBuoyancy().IsPastCrushDepth();
		}
	}

	int64 AutopilotMinutes(double Minutes) { return (int64)FMath::RoundToInt(Minutes * 60.0 * AutopilotStepsPerSecond); }

	/** One line of a run: where it was at each minute, then its extremes, settling and fuel. */
	FString AutopilotDescribe(FAutopilotRig& Rig, double Target, TConstArrayView<double> Minutes, FAutopilotRun& Run)
	{
		FString Line;
		for (const double Minute : Minutes)
		{
			AutopilotRunTo(Rig, AutopilotMinutes(Minute), Target, Run);
			if (Run.bCrushed)
			{
				return Line + FString::Printf(TEXT("  past crush depth by %.0f min"), Minute);
			}
			Line += FString::Printf(TEXT("  %.0f min %+.1f m (%+.3f m/s, O2 %.0f kg)"), Minute, Rig.Sim->GetState().Altitude - Rig.Start,
				Rig.Sim->GetState().VerticalSpeed, Rig.OxygenKg());
		}
		return Line + FString::Printf(TEXT("; lowest %+.1f m, highest %+.1f m; last outside +-%.0f m of the target at %.1f min; burner %.0f s (lit %d times), vent %.0f s; reactor ends at %.0f%%"),
			Run.Lowest - Rig.Start, Run.Highest - Rig.Start, AutopilotBand, Run.LastOutside / 60.0,
			Run.BurnerSeconds, Run.BurnerLightings, Run.VentSeconds, 100.0 * Rig.Sim->GetHeat().GetReactorThrottle());
	}
}

// ---------------------------------------------------------------------------------------------------------------
// The design numbers: 380 kg and a tonne set down on the rig, hold off and on, over an hour; and moving the target.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspAutopilotReportTest, "Gasp.Sim.Autopilot.Report", GaspPlayTest::PlayTestFlags)

bool FGaspAutopilotReportTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	using namespace GaspAutopilotTest;
	{
		FAutopilotRig Rig;
		AddInfo(FString::Printf(TEXT("Test rig: the starter rig plus a burner between a hydrogen tank (200 bar) and an oxygen tank (100 bar): %.0f kg, reactor %.0f%%, at rest at its float, %.2f m"),
			Rig.Sim->GetTotalMass(), 100.0 * Rig.Sim->GetHeat().GetReactorThrottle(), Rig.Start));
	}
	struct FCase { const TCHAR* Name; double Kg; bool bHold; EHoldBurnerRule Rule; };
	const FCase Cases[] = {
		{ TEXT("+380 kg, hold off"), 380.0, false, EHoldBurnerRule::WhenBelowBand },
		{ TEXT("+380 kg, hold on"), 380.0, true, EHoldBurnerRule::WhenBelowBand },
		{ TEXT("+380 kg, hold on, burner only while sinking"), 380.0, true, EHoldBurnerRule::OnlyWhenSinking },
		{ TEXT("+1 t, hold off"), 1000.0, false, EHoldBurnerRule::WhenBelowBand },
		{ TEXT("+1 t, hold on"), 1000.0, true, EHoldBurnerRule::WhenBelowBand },
		{ TEXT("+1 t, hold on, burner only while sinking"), 1000.0, true, EHoldBurnerRule::OnlyWhenSinking },
	};
	const double Minutes[] = { 1.0, 5.0, 10.0, 20.0, 30.0, 60.0 };
	for (const FCase& Case : Cases)
	{
		FAutopilotRig Rig;
		FAltitudeHoldConfig Config;
		Config.BurnerRule = Case.Rule;
		Rig.Sim->GetAltitudeHold().SetConfig(Config);
		if (Case.bHold)
		{
			Rig.Sim->GetAltitudeHold().Engage(Rig.Start);
		}
		Rig.Sim->AddLoad(Case.Kg, FVector(0.0, 0.0, 1.0));
		FAutopilotRun Run;
		AddInfo(FString::Printf(TEXT("%s:"), Case.Name) + AutopilotDescribe(Rig, Rig.Start, Minutes, Run));
	}

	// Moving the target 50 m up and down from rest.
	for (const double Move : { 50.0, -50.0 })
	{
		FAutopilotRig Rig;
		Rig.Sim->GetAltitudeHold().Engage(Rig.Start + Move);
		FAutopilotRun Run;
		const FString Line = AutopilotDescribe(Rig, Rig.Start + Move, Minutes, Run);
		AddInfo(FString::Printf(TEXT("Target %+.0f m: overshoot %.2f m, fastest climb %.3f m/s, descent %.3f m/s;"), Move,
			Move > 0.0 ? FMath::Max(0.0, Run.Highest - Rig.Start - Move) : FMath::Max(0.0, Rig.Start + Move - Run.Lowest),
			Run.FastestClimb, Run.FastestDescent) + Line);
	}
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// The key test: a 380 kg tank set down. With hold on the rig is back within 2 m of its target in 15 minutes and stays
// there to the end of the hour; with hold off it sinks away, as F8 found.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspAutopilotHoldsAfterTankTest, "Gasp.Sim.Autopilot.HoldsAfterTank", GaspPlayTest::PlayTestFlags)

bool FGaspAutopilotHoldsAfterTankTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	using namespace GaspAutopilotTest;
	constexpr double TankKg = 380.0;
	constexpr double SettleMinutes = 15.0;

	FAutopilotRig Off;
	Off.Sim->AddLoad(TankKg, FVector(0.0, 0.0, 1.0));
	FAutopilotRun OffRun;
	AutopilotRunTo(Off, AutopilotMinutes(60.0), Off.Start, OffRun);
	AddInfo(FString::Printf(TEXT("Hold off: %+.1f m after an hour (lowest %+.1f m)"), Off.Sim->GetState().Altitude - Off.Start, OffRun.Lowest - Off.Start));
	TestTrue(TEXT("without hold the rig sinks away: over 500 m down after an hour"), Off.Sim->GetState().Altitude - Off.Start < -500.0);

	FAutopilotRig On;
	On.Sim->GetAltitudeHold().Engage(On.Start);
	On.Sim->AddLoad(TankKg, FVector(0.0, 0.0, 1.0));
	FAutopilotRun OnRun;
	AutopilotRunTo(On, AutopilotMinutes(60.0), On.Start, OnRun);
	AddInfo(FString::Printf(TEXT("Hold on: lowest %+.1f m, last outside +-%.0f m at %.1f min, %+.3f m after an hour; %.0f kg of oxygen burned, burner %.0f s; reactor ends at %.0f%%"),
		OnRun.Lowest - On.Start, AutopilotBand, OnRun.LastOutside / 60.0, On.Sim->GetState().Altitude - On.Start, On.OxygenKg(),
		OnRun.BurnerSeconds, 100.0 * On.Sim->GetHeat().GetReactorThrottle()));
	TestFalse(TEXT("not crushed"), OnRun.bCrushed);
	TestTrue(TEXT("back within 2 m of the target within 15 minutes, and there for the rest of the hour"), OnRun.LastOutside <= SettleMinutes * 60.0);
	TestTrue(TEXT("it never falls more than 60 m"), OnRun.Lowest - On.Start > -60.0);
	TestTrue(TEXT("and it never overshoots above the target by more than 1 m"), OnRun.Highest - On.Start < 1.0);
	TestTrue(TEXT("holding on the reactor at the end, not the burner"), On.Sim->GetHeat().GetBurnerThrottle() == 0.0 && On.Sim->GetHeat().GetReactorThrottle() < 1.0);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// The burner is the last resort: lit only with the reactor at full and the rig sinking or below its band, never when
// nothing is wrong.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspAutopilotBurnerLastTest, "Gasp.Sim.Autopilot.BurnerOnlyWhenNeeded", GaspPlayTest::PlayTestFlags)

bool FGaspAutopilotBurnerLastTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	using namespace GaspAutopilotTest;

	// Undisturbed: the hold trims on the reactor alone.
	{
		FAutopilotRig Rig;
		const double Reactor = Rig.Sim->GetHeat().GetReactorThrottle();
		Rig.Sim->GetAltitudeHold().Engage(Rig.Start);
		FAutopilotRun Run;
		AutopilotRunTo(Rig, AutopilotMinutes(30.0), Rig.Start, Run);
		AddInfo(FString::Printf(TEXT("Undisturbed 30 min: within %.4f m; reactor %.1f%% -> %.1f%%; burner %.0f s"),
			FMath::Max(Run.Highest - Rig.Start, Rig.Start - Run.Lowest), 100.0 * Reactor, 100.0 * Rig.Sim->GetHeat().GetReactorThrottle(), Run.BurnerSeconds));
		TestTrue(TEXT("undisturbed, it holds within 0.1 m"), Run.Highest - Rig.Start < 0.1 && Rig.Start - Run.Lowest < 0.1);
		TestEqual(TEXT("and never lights the burner"), Run.BurnerSeconds, 0.0);
	}

	// Loaded: 380 kg and a tonne. The burner is needed, but only by the rule.
	for (const double Kg : { 380.0, 1000.0 })
	{
		FAutopilotRig Rig;
		Rig.Sim->GetAltitudeHold().Engage(Rig.Start);
		Rig.Sim->AddLoad(Kg, FVector(0.0, 0.0, 1.0));
		FAutopilotRun Run;
		AutopilotRunTo(Rig, AutopilotMinutes(30.0), Rig.Start, Run);
		AddInfo(FString::Printf(TEXT("+%.0f kg: burner %.0f s, lit %d times; %d steps lit while not sinking (climbing back from below the band); %.0f kg of oxygen"),
			Kg, Run.BurnerSeconds, Run.BurnerLightings, Run.BurnerLitNotSinking, Rig.OxygenKg()));
		TestTrue(FString::Printf(TEXT("+%.0f kg: the burner is used"), Kg), Run.BurnerSeconds > 0.0);
		TestEqual(FString::Printf(TEXT("+%.0f kg: only with the reactor at full and the rig sinking or below its band"), Kg), Run.BurnerRuleBroken, 0);
		TestTrue(FString::Printf(TEXT("+%.0f kg: the burner doesn't flicker (lit at most 3 times)"), Kg), Run.BurnerLightings <= 3);
	}

	// The literal rule, for comparison: only while sinking.
	{
		FAutopilotRig Rig;
		FAltitudeHoldConfig Config;
		Config.BurnerRule = EHoldBurnerRule::OnlyWhenSinking;
		Rig.Sim->GetAltitudeHold().SetConfig(Config);
		Rig.Sim->GetAltitudeHold().Engage(Rig.Start);
		Rig.Sim->AddLoad(380.0, FVector(0.0, 0.0, 1.0));
		FAutopilotRun Run;
		AutopilotRunTo(Rig, AutopilotMinutes(30.0), Rig.Start, Run);
		TestTrue(TEXT("burner only while sinking: it is used"), Run.BurnerSeconds > 0.0);
		TestEqual(TEXT("burner only while sinking: only with the reactor at full and the rig sinking"), Run.BurnerLitNotSinking, 0);
	}

	// A held burner is the player's: the hold leaves it alone.
	{
		FAutopilotRig Rig;
		FAltitudeHold& Hold = Rig.Sim->GetAltitudeHold();
		Hold.Engage(Rig.Start);
		Hold.SetHeld(EHoldControl::Burner, true);
		Rig.Sim->GetHeat().SetBurnerThrottle(0.3);
		FAutopilotRun Run;
		AutopilotRunTo(Rig, AutopilotMinutes(0.5), Rig.Start, Run);
		TestEqual(TEXT("a held burner stays where the player put it"), Rig.Sim->GetHeat().GetBurnerThrottle(), 0.3);
		Hold.SetHeld(EHoldControl::Burner, false);
		Rig.Sim->Step();
		TestEqual(TEXT("let go, the hold takes it back (and shuts it: the rig is climbing)"), Rig.Sim->GetHeat().GetBurnerThrottle(), 0.0);
	}
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// Moving the target climbs or descends at a steady rate, never faster than planned, and stops without overshooting.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspAutopilotTargetChangeTest, "Gasp.Sim.Autopilot.TargetChange", GaspPlayTest::PlayTestFlags)

bool FGaspAutopilotTargetChangeTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	using namespace GaspAutopilotTest;
	constexpr double OvershootLimit = 1.0;
	constexpr double SettleMinutes = 30.0;
	for (const double Move : { 30.0, -30.0 })
	{
		FAutopilotRig Rig;
		Rig.Sim->GetAltitudeHold().Engage(Rig.Start + Move);
		FAutopilotRun Run;
		AutopilotRunTo(Rig, AutopilotMinutes(45.0), Rig.Start + Move, Run);
		const double Overshoot = Move > 0.0 ? Run.Highest - (Rig.Start + Move) : (Rig.Start + Move) - Run.Lowest;
		const double Backwards = Move > 0.0 ? Rig.Start - Run.Lowest : Run.Highest - Rig.Start;
		AddInfo(FString::Printf(TEXT("Target %+.0f m: within +-%.0f m from %.1f min; overshoot %.3f m; fastest climb %.3f m/s, descent %.3f m/s; went the wrong way by %.3f m; %.0f kg of oxygen"),
			Move, AutopilotBand, Run.LastOutside / 60.0, Overshoot, Run.FastestClimb, Run.FastestDescent, Backwards, Rig.OxygenKg()));
		TestTrue(FString::Printf(TEXT("%+.0f m: there within %.0f minutes"), Move, SettleMinutes), Run.LastOutside <= SettleMinutes * 60.0);
		TestTrue(FString::Printf(TEXT("%+.0f m: overshoot under %.1f m"), Move, OvershootLimit), Overshoot < OvershootLimit);
		TestTrue(FString::Printf(TEXT("%+.0f m: never faster than the planned limit (+10%%)"), Move),
			Run.FastestClimb <= AltitudeHoldTuning::MaxClimb * 1.1 && Run.FastestDescent <= AltitudeHoldTuning::MaxDescent * 1.1);
		TestTrue(FString::Printf(TEXT("%+.0f m: never heads the wrong way by more than 0.5 m"), Move), Backwards < 0.5);
		TestTrue(FString::Printf(TEXT("%+.0f m: the burner doesn't flicker (lit at most 3 times)"), Move), Run.BurnerLightings <= 3);
	}
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// The frame rate changes nothing: the hold runs on the fixed step, so at the same step count every run is identical,
// with a load set down and the target moved mid-run.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspAutopilotFrameRateTest, "Gasp.Sim.Autopilot.FrameRateIndependent", GaspPlayTest::PlayTestFlags)

bool FGaspAutopilotFrameRateTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	using namespace GaspAutopilotTest;
	constexpr int64 LoadStep = 600;
	constexpr int64 TargetStep = 3 * 60 * AutopilotStepsPerSecond;
	constexpr int64 EndStep = 6 * 60 * AutopilotStepsPerSecond;
	struct FResult { double Altitude, Speed, Gas, Reactor, Burner, Vent, Oxygen; };
	auto Run = [&](double Frame) -> FResult
	{
		FAutopilotRig Rig;
		Rig.Sim->GetAltitudeHold().Engage(Rig.Start);
		const int64 Actions[] = { LoadStep, TargetStep, EndStep };
		for (const int64 Action : Actions)
		{
			// Frames up to the action's step exactly: the last frame before it is shortened to land on it.
			while (Rig.Sim->GetStepCount() < Action)
			{
				const double Left = (double)(Action - Rig.Sim->GetStepCount()) * HeatTuning::FixedStep;
				Rig.Sim->Advance(FMath::Min(Frame, Left));
			}
			if (Action == LoadStep)
			{
				Rig.Sim->AddLoad(380.0, FVector(0.0, 0.0, 1.0));
			}
			else if (Action == TargetStep)
			{
				Rig.Sim->GetAltitudeHold().NudgeTarget(10.0);
			}
		}
		const FRigHeatModel& Heat = Rig.Sim->GetHeat();
		AddInfo(FString::Printf(TEXT("Frame %.4f s: step %lld, alt %.9f m, climb %.9f m/s, gas %.9f K, reactor %.9f, burner %.9f, O2 %.6f kg"),
			Frame, Rig.Sim->GetStepCount(), Rig.Sim->GetState().Altitude, Rig.Sim->GetState().VerticalSpeed, Heat.GetGasTemperature(),
			Heat.GetReactorThrottle(), Heat.GetBurnerThrottle(), Rig.OxygenKg()));
		TestEqual(TEXT("ran to the same step"), Rig.Sim->GetStepCount(), EndStep);
		return { Rig.Sim->GetState().Altitude, Rig.Sim->GetState().VerticalSpeed, Heat.GetGasTemperature(), Heat.GetReactorThrottle(),
			Heat.GetBurnerThrottle(), Heat.GetVentOpening(), Rig.OxygenKg() };
	};
	const FResult Reference = Run(1.0 / 60.0);
	for (const double Frame : { 1.0 / 30.0, 1.0 / 144.0, 0.1, 1.0 / 59.0 })
	{
		const FResult Other = Run(Frame);
		TestTrue(FString::Printf(TEXT("frame %.4f s: bit-identical to 60 Hz at the same step"), Frame),
			Other.Altitude == Reference.Altitude && Other.Speed == Reference.Speed && Other.Gas == Reference.Gas && Other.Reactor == Reference.Reactor
			&& Other.Burner == Reference.Burner && Other.Vent == Reference.Vent && Other.Oxygen == Reference.Oxygen);
	}
	return true;
}

#endif // WITH_DEV_AUTOMATION_TESTS
