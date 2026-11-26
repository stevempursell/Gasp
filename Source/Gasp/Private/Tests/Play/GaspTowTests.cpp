// Tests for the salvage tow (backlog F10), run on a headless FRigSim built as the game builds a rig
// (UGaspRigSimComponent::AddStartingLoad, at rest at its heated float) with an FTow as its step hook, as
// UGaspTowComponent sets it up. The wreck is placed with the tow's own SpawnWreckNear and fired at with its own
// grapple, so every position comes from the game's code.
//
// The rules checked: the grapple hits within range and misses beyond it or off aim; the line pulls the rig towards
// the wreck and tilts it towards the winch's side; the line snaps above its break strength and only then; reeling in
// secures the wreck and exactly its aboard mass joins the rig, at the secured point; cutting releases every load; with
// altitude hold on the rig gets back to its altitude after the wreck is secured; and the frame rate changes nothing.
// Gasp.Play.Tow.Report prints the numbers for the design.

#include "GaspPlayTestWorld.h"

#include "Components/StaticMeshComponent.h"
#include "Play/Build/GaspBuildPieces.h"
#include "Play/Helm/GaspHelm.h"
#include "Play/Helm/GaspHelmComponent.h"
#include "Play/Player/GaspPlayerCharacter.h"
#include "Play/Rig/GaspRig.h"
#include "Play/Rig/GaspRigSimComponent.h"
#include "Play/Tow/GaspTowComponent.h"
#include "Play/Tow/GaspWreck.h"
#include "Sim/GaspAltitudeHold.h"
#include "Sim/GaspGas.h"
#include "Sim/GaspRigSim.h"
#include "Sim/GaspTow.h"

#if WITH_DEV_AUTOMATION_TESTS

namespace GaspTowTest
{
	using namespace Gasp::Sim;

	constexpr int32 TowStepsPerSecond = 60;

	/** Where the tests put the wreck from the deck's origin, tow-frame m: 25 m out to starboard and 10 m down. */
	inline const FVector TowWreckOffset(0.0, 25.0, -10.0);

	int64 TowSteps(double Seconds) { return (int64)FMath::RoundToInt(Seconds * TowStepsPerSecond); }

	/** Adds a build piece's plumbing and load to a headless rig as the build component would. Returns its F3 pieces. */
	TArray<int32> TowAddPiece(FRigSim& Sim, FName Id, const FVector& CentreCm)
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

	/** A rig with a tow: the starter rig (optionally with F9's burner and full tanks), at rest at its float. */
	struct FTowRig
	{
		explicit FTowRig(bool bWithBurner = false, const FWreckConfig& Wreck = FWreckConfig(), const FTowLineConfig& Line = FTowLineConfig())
		{
			Sim = MakeUnique<FRigSim>();
			Sim->SetReactorInstalled(false);
			UGaspRigSimComponent::AddStartingLoad(*Sim, GetDefault<AGaspRig>()->O2CanisterSpots);
			if (bWithBurner)
			{
				// As F9's autopilot tests: hydrogen tank -> burner <- oxygen tank, to port so they don't lean the
				// same way as the winch.
				const TArray<int32> Fuel = TowAddPiece(*Sim, TEXT("Tank"), FVector(25.0, -175.0, 100.0));
				const TArray<int32> Burner = TowAddPiece(*Sim, TEXT("Burner"), FVector(175.0, -175.0, 95.0));
				const TArray<int32> Oxygen = TowAddPiece(*Sim, TEXT("Tank"), FVector(325.0, -175.0, 100.0));
				Sim->GetFluids().Connect(Fuel[0], Burner[0]);
				Sim->GetFluids().Connect(Burner[1], Oxygen[0]);
				Sim->FillPiece(Fuel[0], EGasSpecies::H2, 200.0e5, 165.0);
				Sim->FillPiece(Oxygen[0], EGasSpecies::O2, 100.0e5, 165.0);
			}
			Sim->StartFlightAtHeatedFloat();
			Start = Sim->GetState().Altitude;
			Tow = MakeUnique<FTow>(Wreck, Line);
			Sim->SetStepHook(Tow.Get());
		}
		~FTowRig()
		{
			Sim->SetStepHook(nullptr);
		}

		void RunTo(int64 Step)
		{
			while (Sim->GetStepCount() < Step)
			{
				Sim->Step();
			}
		}
		void RunFor(double Seconds) { RunTo(Sim->GetStepCount() + TowSteps(Seconds)); }

		double OxygenKg() const { return Sim->GetHeat().GetOxygenBurned() * MolarMassOf(EGasSpecies::O2); }

		TUniquePtr<FRigSim> Sim;
		TUniquePtr<FTow> Tow;
		double Start = 0.0;
	};

	/** What a tow run did, sampled every step. */
	struct FTowRun
	{
		double Lowest = TNumericLimits<double>::Max();
		double MaxRoll = 0.0;
		double MaxPitch = 0.0;
		double PeakTension = 0.0;
		double SecuredAt = -1.0;   // s
		double LastOutside = 0.0;  // s, outside the hold band
	};

	/** Fires at the wreck, waits, reels in until secured (or a time limit), then runs on to an end time. */
	void TowFullRun(FTowRig& Rig, double WaitSeconds, double EndSeconds, FTowRun& Run, double Band = AltitudeHoldTuning::HoldingBand)
	{
		FRigSim& Sim = *Rig.Sim;
		FTow& Tow = *Rig.Tow;
		const int64 ReelStep = Sim.GetStepCount() + TowSteps(WaitSeconds);
		const int64 EndStep = TowSteps(EndSeconds);
		while (Sim.GetStepCount() < EndStep)
		{
			if (Sim.GetStepCount() == ReelStep && Tow.IsAttached())
			{
				Tow.SetReeling(true);
			}
			Sim.Step();
			const FRigFlightState& State = Sim.GetState();
			const double Seconds = (double)Sim.GetStepCount() / TowStepsPerSecond;
			Run.Lowest = FMath::Min(Run.Lowest, State.Altitude);
			Run.MaxRoll = FMath::Max(Run.MaxRoll, State.Roll);
			Run.MaxPitch = FMath::Max(Run.MaxPitch, FMath::Abs(State.Pitch));
			Run.PeakTension = FMath::Max(Run.PeakTension, Tow.GetTension());
			if (Run.SecuredAt < 0.0 && Tow.GetLastEvent() == ETowEvent::Secured)
			{
				Run.SecuredAt = Seconds;
			}
			if (FMath::Abs(State.Altitude - Rig.Start) > Band)
			{
				Run.LastOutside = Seconds;
			}
		}
	}

	/** A wreck whose hard point is a given distance from the winch along a tow-frame direction, at rest. */
	FWreckState TowWreckAt(const FTow& Tow, const FRigSim& Sim, const FVector& Direction, double Distance)
	{
		FWreckState State;
		State.Position = Tow.GetWinchPoint(Sim) + Direction.GetSafeNormal() * Distance - Tow.GetWreckConfig().HardPoint;
		State.Velocity = Tow.GetFreeVelocity();
		return State;
	}
}

// ---------------------------------------------------------------------------------------------------------------
// The design numbers: the wreck, the line, and a full tow with hold off and on.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspTowReportTest, "Gasp.Play.Tow.Report", GaspPlayTest::PlayTestFlags)

bool FGaspTowReportTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	using namespace GaspTowTest;
	const FWreckConfig Wreck;
	const FTowLineConfig Line;
	AddInfo(FString::Printf(TEXT("Wreck %.0f kg (%.0f kg comes aboard, %.0f kg of metal salvage), sinks %.2f m/s free, drifts %.2f m/s past the rig; line %.0f m range, %.0f N/m, %.0f N s/m, breaks at %.0f N, reels %.2f m/s"),
		Wreck.MassKg, Wreck.AboardKg, Wreck.MetalKg, Wreck.SinkSpeed, Wreck.WindOffset.Size(), Line.Range, Line.Stiffness, Line.Damping,
		Line.BreakStrength, Line.ReelSpeed));

	// Towing without reeling: the pull, the drag and the tilt, minute by minute.
	for (const bool bHold : { false, true })
	{
		FTowRig Rig(true);
		if (bHold)
		{
			Rig.Sim->GetAltitudeHold().Engage(Rig.Start);
		}
		Rig.Tow->SpawnWreckNear(*Rig.Sim, TowWreckOffset);
		const EGrappleResult Result = Rig.Tow->FireGrappleAtWreck(*Rig.Sim);
		FString Text = FString::Printf(TEXT("Towing, no reeling, hold %s (fired: %d):"), bHold ? TEXT("on") : TEXT("off"), (int32)Result);
		for (const double Seconds : { 10.0, 30.0, 60.0, 120.0, 300.0, 600.0 })
		{
			Rig.RunTo(TowSteps(Seconds));
			const FRigFlightState& State = Rig.Sim->GetState();
			const FVector Hard = Rig.Tow->GetHardPoint();
			const FVector Winch = Rig.Tow->GetWinchPoint(*Rig.Sim);
			Text += FString::Printf(TEXT("  %.0f s: alt %+.2f m (%+.3f m/s), roll %+.2f deg, pitch %+.2f deg, drift (%+.2f, %+.2f) m, tension %.0f N, line %.1f m, wreck %+.1f m out %+.1f m below the winch, O2 %.0f kg%s"),
				Seconds, State.Altitude - Rig.Start, State.VerticalSpeed, FMath::RadiansToDegrees(State.Roll), FMath::RadiansToDegrees(State.Pitch),
				State.DriftX, State.DriftY, Rig.Tow->GetTension(), Rig.Tow->GetLineLength(), Hard.Y - Winch.Y, Winch.Z - Hard.Z, Rig.OxygenKg(),
				Rig.Tow->IsAttached() ? TEXT("") : TEXT(" (line not attached)"));
		}
		AddInfo(Text);
	}

	// The game's own rig (reactor, no burner), towing ten minutes with hold on: what the tow capture shows.
	{
		FTowRig Rig(false);
		Rig.Sim->GetAltitudeHold().Engage(Rig.Start);
		Rig.Tow->SpawnWreckNear(*Rig.Sim, TowWreckOffset);
		Rig.Tow->FireGrappleAtWreck(*Rig.Sim);
		FString Text(TEXT("Starter rig towing, hold on, no reeling:"));
		for (const double Seconds : { 60.0, 300.0, 600.0, 1200.0 })
		{
			Rig.RunTo(TowSteps(Seconds));
			const FRigFlightState& State = Rig.Sim->GetState();
			Text += FString::Printf(TEXT("  %.0f s: alt %+.2f m (%+.3f m/s), roll %+.2f deg, pitch %+.2f deg, drift (%+.1f, %+.1f) m, tension %.0f N, reactor %.0f%%"),
				Seconds, State.Altitude - Rig.Start, State.VerticalSpeed, FMath::RadiansToDegrees(State.Roll), FMath::RadiansToDegrees(State.Pitch),
				State.DriftX, State.DriftY, Rig.Tow->GetTension(), 100.0 * Rig.Sim->GetHeat().GetReactorThrottle());
		}
		AddInfo(Text);
	}

	// The full tow: fire, wait 30 s, reel in, secure, then an hour.
	for (const bool bHold : { false, true })
	{
		FTowRig Rig(true);
		if (bHold)
		{
			Rig.Sim->GetAltitudeHold().Engage(Rig.Start);
		}
		Rig.Tow->SpawnWreckNear(*Rig.Sim, TowWreckOffset);
		Rig.Tow->FireGrappleAtWreck(*Rig.Sim);
		FTowRun Run;
		const double MassBefore = Rig.Sim->GetTotalMass();
		TowFullRun(Rig, 30.0, 60.0 * 60.0, Run);
		AddInfo(FString::Printf(TEXT("Full tow, hold %s: secured at %.0f s, peak tension %.0f N, largest roll %+.2f deg, pitch %.2f deg, lowest %+.2f m; mass %+.0f kg; after an hour %+.2f m (%+.4f m/s), roll %+.2f deg; last outside +-2 m at %.1f min; O2 %.0f kg; salvage %.0f kg"),
			bHold ? TEXT("on") : TEXT("off"), Run.SecuredAt, Run.PeakTension, FMath::RadiansToDegrees(Run.MaxRoll), FMath::RadiansToDegrees(Run.MaxPitch),
			Run.Lowest - Rig.Start, Rig.Sim->GetTotalMass() - MassBefore, Rig.Sim->GetState().Altitude - Rig.Start, Rig.Sim->GetState().VerticalSpeed,
			FMath::RadiansToDegrees(Rig.Sim->GetState().Roll), Run.LastOutside / 60.0, Rig.OxygenKg(), Rig.Tow->GetSalvageMetalKg()));
	}

	// The game's own rig (no burner): the same full tow, hold on.
	{
		FTowRig Rig(false);
		Rig.Sim->GetAltitudeHold().Engage(Rig.Start);
		Rig.Tow->SpawnWreckNear(*Rig.Sim, TowWreckOffset);
		Rig.Tow->FireGrappleAtWreck(*Rig.Sim);
		FTowRun Run;
		TowFullRun(Rig, 30.0, 60.0 * 60.0, Run);
		AddInfo(FString::Printf(TEXT("Starter rig, no burner, full tow, hold on: secured at %.0f s, lowest %+.2f m, after an hour %+.2f m (%+.4f m/s)"),
			Run.SecuredAt, Run.Lowest - Rig.Start, Rig.Sim->GetState().Altitude - Rig.Start, Rig.Sim->GetState().VerticalSpeed));
	}
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// The grapple hits within its range and misses beyond it, and misses when aimed off the hard point.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspTowGrappleRangeTest, "Gasp.Play.Tow.GrappleRange", GaspPlayTest::PlayTestFlags)

bool FGaspTowGrappleRangeTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	using namespace GaspTowTest;
	const FVector Direction(0.3, 1.0, -0.4);
	const double Range = FTowLineConfig().Range;

	for (const double Distance : { 5.0, Range - 0.5, Range + 0.5, 2.0 * Range })
	{
		FTowRig Rig;
		Rig.Tow->SpawnWreck(TowWreckAt(*Rig.Tow, *Rig.Sim, Direction, Distance));
		const double Measured = Rig.Tow->GetDistanceToWreck(*Rig.Sim);
		const EGrappleResult Result = Rig.Tow->FireGrappleAtWreck(*Rig.Sim);
		const bool bInRange = Distance <= Range;
		TestTrue(FString::Printf(TEXT("the wreck is placed %.1f m from the winch"), Distance), FMath::IsNearlyEqual(Measured, Distance, 1.0e-6));
		TestTrue(FString::Printf(TEXT("at %.1f m the grapple %s"), Distance, bInRange ? TEXT("hits") : TEXT("misses (out of range)")),
			Result == (bInRange ? EGrappleResult::Hit : EGrappleResult::OutOfRange));
		TestEqual(FString::Printf(TEXT("at %.1f m the line is %s"), Distance, bInRange ? TEXT("attached") : TEXT("still stowed")), Rig.Tow->IsAttached(), bInRange);
		if (bInRange)
		{
			TestTrue(TEXT("the line is paid out to the hit"), FMath::IsNearlyEqual(Rig.Tow->GetRestLength(), Distance, 1.0e-6));
			TestTrue(TEXT("firing again with the line out does nothing"), Rig.Tow->FireGrappleAtWreck(*Rig.Sim) == EGrappleResult::LineOut);
		}
	}

	// Off aim: in range, but aimed twice the cone off the hard point.
	{
		FTowRig Rig;
		Rig.Tow->SpawnWreck(TowWreckAt(*Rig.Tow, *Rig.Sim, Direction, 20.0));
		const FVector ToWreck = Rig.Tow->GetHardPoint() - Rig.Tow->GetWinchPoint(*Rig.Sim);
		const FVector Off = ToWreck.RotateAngleAxis(2.0 * Rig.Tow->GetLineConfig().AimConeDegrees, FVector::UpVector);
		const FVector Near = ToWreck.RotateAngleAxis(0.5 * Rig.Tow->GetLineConfig().AimConeDegrees, FVector::UpVector);
		TestTrue(TEXT("aimed twice the cone off the hard point, it misses"), Rig.Tow->FireGrapple(*Rig.Sim, Off) == EGrappleResult::OffAim);
		TestTrue(TEXT("and the line stays stowed"), !Rig.Tow->IsAttached());
		TestTrue(TEXT("aimed half the cone off, it hits"), Rig.Tow->FireGrapple(*Rig.Sim, Near) == EGrappleResult::Hit);
	}

	// No wreck.
	{
		FTowRig Rig;
		TestTrue(TEXT("with no wreck there is nothing to hit"), Rig.Tow->FireGrappleAtWreck(*Rig.Sim) == EGrappleResult::NoWreck);
	}
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// The line pulls the rig towards the wreck (sideways and down) and tilts it towards the winch's side.
//
// A free rig is nearly neutral vertically, so with hold off it mostly follows the sinking wreck down and the line
// carries little. The load builds when the altitude hold resists, so both rigs here hold their altitude (F9's test rig,
// with its burner), as a player towing would.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspTowPullsAndTiltsTest, "Gasp.Play.Tow.PullsAndTilts", GaspPlayTest::PlayTestFlags)

bool FGaspTowPullsAndTiltsTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	using namespace GaspTowTest;
	constexpr double Seconds = 600.0;

	// A twin with the wreck drifting free: the rig as it would be without the line.
	FTowRig Free(true);
	Free.Sim->GetAltitudeHold().Engage(Free.Start);
	Free.Tow->SpawnWreckNear(*Free.Sim, TowWreckOffset);
	Free.RunFor(Seconds);

	FTowRig Towing(true);
	Towing.Sim->GetAltitudeHold().Engage(Towing.Start);
	Towing.Tow->SpawnWreckNear(*Towing.Sim, TowWreckOffset);
	TestTrue(TEXT("the grapple hits"), Towing.Tow->FireGrappleAtWreck(*Towing.Sim) == EGrappleResult::Hit);
	Towing.RunFor(Seconds);

	const FRigFlightState& F = Free.Sim->GetState();
	const FRigFlightState& T = Towing.Sim->GetState();
	AddInfo(FString::Printf(TEXT("After %.0f s: free twin alt %+.3f m, roll %+.3f deg, drift (%.3f, %.3f); towing alt %+.3f m, roll %+.3f deg, pitch %+.3f deg, drift (%.3f, %.3f) m, tension %.0f N"),
		Seconds, F.Altitude - Free.Start, FMath::RadiansToDegrees(F.Roll), F.DriftX, F.DriftY, T.Altitude - Towing.Start,
		FMath::RadiansToDegrees(T.Roll), FMath::RadiansToDegrees(T.Pitch), T.DriftX, T.DriftY, Towing.Tow->GetTension()));

	TestTrue(TEXT("the line is taut"), Towing.Tow->IsAttached() && Towing.Tow->GetTension() > 0.0);
	TestTrue(TEXT("without the line the rig doesn't drift at all"), F.DriftX == 0.0 && F.DriftY == 0.0);
	TestTrue(TEXT("the line drags the rig sideways towards the wreck (starboard) by over a metre"), T.DriftY > 1.0);
	TestTrue(TEXT("and down: over a metre below its free twin"), T.Altitude < F.Altitude - 1.0);
	// The winch is on the starboard rail, so leaning towards it is rolling right side down (positive).
	TestTrue(TEXT("the winch is on the starboard side"), Towing.Tow->GetLineConfig().WinchPoint.Y > 0.0);
	TestTrue(TEXT("the rig lists towards the winch: over 1.5 degrees more than its free twin"), T.Roll > F.Roll + FMath::DegreesToRadians(1.5));

	// Hold off: it is dragged down with the wreck, much further than the twin that holds.
	FTowRig Off;
	Off.Tow->SpawnWreckNear(*Off.Sim, TowWreckOffset);
	Off.Tow->FireGrappleAtWreck(*Off.Sim);
	Off.RunFor(Seconds);
	AddInfo(FString::Printf(TEXT("Hold off, starter rig: alt %+.2f m, roll %+.3f deg, drift (%.2f, %.2f) m, tension %.0f N"), Off.Sim->GetState().Altitude - Off.Start,
		FMath::RadiansToDegrees(Off.Sim->GetState().Roll), Off.Sim->GetState().DriftX, Off.Sim->GetState().DriftY, Off.Tow->GetTension()));
	TestTrue(TEXT("hold off, the wreck drags the rig down over 20 m in ten minutes"), Off.Sim->GetState().Altitude - Off.Start < -20.0);
	TestTrue(TEXT("and sideways towards it"), Off.Sim->GetState().DriftY > 1.0);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// The line snaps above its break strength, and only then.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspTowLineBreaksTest, "Gasp.Play.Tow.LineBreaks", GaspPlayTest::PlayTestFlags)

bool FGaspTowLineBreaksTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	using namespace GaspTowTest;
	constexpr double Seconds = 600.0;

	// The peak tension of a tow with a line that can't break.
	double Peak = 0.0;
	{
		FTowLineConfig Unbreakable;
		Unbreakable.BreakStrength = TNumericLimits<double>::Max();
		FTowRig Rig(true, FWreckConfig(), Unbreakable);
		Rig.Sim->GetAltitudeHold().Engage(Rig.Start);
		Rig.Tow->SpawnWreckNear(*Rig.Sim, TowWreckOffset);
		Rig.Tow->FireGrappleAtWreck(*Rig.Sim);
		Rig.RunFor(Seconds);
		Peak = Rig.Tow->GetPeakTension();
		AddInfo(FString::Printf(TEXT("Peak tension over %.0f s: %.0f N (the wreck weighs %.0f N; the line breaks at %.0f N)"),
			Seconds, Peak, FWreckConfig().MassKg * 10.4, FTowLineConfig().BreakStrength));
		TestTrue(TEXT("the line is under load"), Peak > 1000.0);
		TestTrue(TEXT("the game's line holds that tow"), Peak < FTowLineConfig().BreakStrength);
	}

	for (const double Fraction : { 0.9, 1.1 })
	{
		FTowLineConfig Line;
		Line.BreakStrength = Fraction * Peak;
		FTowRig Rig(true, FWreckConfig(), Line);
		Rig.Sim->GetAltitudeHold().Engage(Rig.Start);
		Rig.Tow->SpawnWreckNear(*Rig.Sim, TowWreckOffset);
		Rig.Tow->FireGrappleAtWreck(*Rig.Sim);
		Rig.RunFor(Seconds);
		const bool bShouldBreak = Fraction < 1.0;
		TestTrue(FString::Printf(TEXT("a line of %.0f%% of the peak tension %s"), 100.0 * Fraction, bShouldBreak ? TEXT("breaks") : TEXT("holds")),
			(Rig.Tow->GetLastEvent() == ETowEvent::Broke) == bShouldBreak && Rig.Tow->IsAttached() != bShouldBreak);
		if (bShouldBreak)
		{
			TestTrue(TEXT("it broke at a tension above its strength"), Rig.Tow->GetPeakTension() > Line.BreakStrength);
			TestTrue(TEXT("and the rig carries nothing from it"), Rig.Sim->GetBuoyancy().GetExternalForce().IsZero() && Rig.Tow->GetTension() == 0.0);
			TestTrue(TEXT("the wreck is free, not secured"), Rig.Tow->HasWreck() && Rig.Tow->GetSecuredCount() == 0);
		}
		else
		{
			TestTrue(TEXT("its tension never passed its strength"), Rig.Tow->GetPeakTension() <= Line.BreakStrength);
		}
	}
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// Reeling in secures the wreck: its aboard mass joins the rig at the secured point, and its metal is recorded.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspTowReelSecuresTest, "Gasp.Play.Tow.ReelSecures", GaspPlayTest::PlayTestFlags)

bool FGaspTowReelSecuresTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	using namespace GaspTowTest;
	FTowRig Rig;
	Rig.Tow->SpawnWreckNear(*Rig.Sim, TowWreckOffset);
	const double MassBefore = Rig.Sim->GetTotalMass();
	const int32 LoadsBefore = Rig.Sim->GetLoadCount();
	const FVector ComBefore = Rig.Sim->GetBuoyancy().GetCentreOfMass();
	TestTrue(TEXT("the grapple hits"), Rig.Tow->FireGrappleAtWreck(*Rig.Sim) == EGrappleResult::Hit);
	const double StartLength = Rig.Tow->GetRestLength();

	Rig.Tow->SetReeling(true);
	const int64 Limit = Rig.Sim->GetStepCount() + TowSteps(StartLength / Rig.Tow->GetLineConfig().ReelSpeed + 120.0);
	while (Rig.Sim->GetStepCount() < Limit && Rig.Tow->GetSecuredCount() == 0)
	{
		TestTrue(TEXT("while towing, the wreck's mass is not on the rig's loads"), Rig.Sim->GetLoadCount() == LoadsBefore);
		Rig.Sim->Step();
	}
	const double Seconds = (double)Rig.Sim->GetStepCount() / TowStepsPerSecond;
	AddInfo(FString::Printf(TEXT("Line %.1f m reeled in at %.2f m/s: secured after %.0f s"), StartLength, Rig.Tow->GetLineConfig().ReelSpeed, Seconds));

	const FWreckConfig& Wreck = Rig.Tow->GetWreckConfig();
	TestTrue(TEXT("the wreck is secured"), Rig.Tow->GetSecuredCount() == 1 && Rig.Tow->GetLastEvent() == ETowEvent::Secured);
	TestTrue(TEXT("the line is back on the drum and the wreck's frame cut loose"), !Rig.Tow->IsAttached() && !Rig.Tow->HasWreck());
	TestTrue(TEXT("one load more on the rig"), Rig.Sim->GetLoadCount() == LoadsBefore + 1);
	const int32 Load = Rig.Tow->GetSecuredLoads()[0];
	TestTrue(TEXT("the load is the wreck's aboard mass"), Rig.Sim->GetLoadMass(Load) == Wreck.AboardKg);
	TestTrue(TEXT("the rig's mass went up by exactly that"), FMath::IsNearlyEqual(Rig.Sim->GetTotalMass() - MassBefore, Wreck.AboardKg, 1.0e-6));
	// The centre of mass moved as a point mass at the secured point would move it.
	const FVector Expected = (ComBefore * MassBefore + Rig.Tow->GetLineConfig().SecuredPoint * Wreck.AboardKg) / (MassBefore + Wreck.AboardKg);
	TestTrue(TEXT("the centre of mass moved as for a point mass at the secured point"), Rig.Sim->GetBuoyancy().GetCentreOfMass().Equals(Expected, 1.0e-6));
	TestTrue(TEXT("its metal is recorded as salvage"), Rig.Tow->GetSalvageMetalKg() == Wreck.MetalKg);

	Rig.Sim->Step();
	TestTrue(TEXT("once secured the line pulls on nothing"), Rig.Sim->GetBuoyancy().GetExternalForce().IsZero());
	Rig.RunFor(120.0);
	TestTrue(TEXT("and the rig settles listing to starboard, where the tank cluster hangs"), Rig.Sim->GetState().Roll > 0.0);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// Cutting the line releases every load from it.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspTowCutReleasesTest, "Gasp.Play.Tow.CutReleases", GaspPlayTest::PlayTestFlags)

bool FGaspTowCutReleasesTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	using namespace GaspTowTest;
	FTowRig Rig;
	Rig.Sim->GetAltitudeHold().Engage(Rig.Start);
	Rig.Tow->SpawnWreckNear(*Rig.Sim, TowWreckOffset);
	const double MassBefore = Rig.Sim->GetTotalMass();
	const int32 LoadsBefore = Rig.Sim->GetLoadCount();
	Rig.Tow->FireGrappleAtWreck(*Rig.Sim);
	Rig.RunFor(300.0);
	TestTrue(TEXT("the line is taut before the cut"), Rig.Tow->GetTension() > 500.0 && !Rig.Sim->GetBuoyancy().GetExternalForce().IsZero());

	Rig.Tow->Cut();
	TestTrue(TEXT("cut: the line is stowed"), !Rig.Tow->IsAttached() && Rig.Tow->GetLastEvent() == ETowEvent::Cut);
	Rig.Sim->Step();
	TestTrue(TEXT("from the next step the rig feels no force from it"), Rig.Sim->GetBuoyancy().GetExternalForce().IsZero());
	TestTrue(TEXT("no tension"), Rig.Tow->GetTension() == 0.0);
	TestTrue(TEXT("no load was added or left behind"), Rig.Sim->GetLoadCount() == LoadsBefore && Rig.Sim->GetTotalMass() == MassBefore);
	TestTrue(TEXT("nothing salvaged"), Rig.Tow->GetSalvageMetalKg() == 0.0);
	TestTrue(TEXT("the wreck is free"), Rig.Tow->HasWreck());

	// The wreck goes back to its free drift.
	Rig.RunFor(60.0);
	TestTrue(TEXT("a minute later the wreck is sinking and drifting freely again"), Rig.Tow->GetWreck().Velocity.Equals(Rig.Tow->GetFreeVelocity(), 1.0e-3));
	TestTrue(TEXT("and still the rig feels nothing"), Rig.Sim->GetBuoyancy().GetExternalForce().IsZero());
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// With altitude hold on (normal mode), the rig gets back to its altitude after the wreck is secured.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspTowHoldRecoversTest, "Gasp.Play.Tow.HoldRecovers", GaspPlayTest::PlayTestFlags)

bool FGaspTowHoldRecoversTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	using namespace GaspTowTest;
	constexpr double SettleMinutes = 20.0;

	FTowRig Rig(true);
	Rig.Sim->GetAltitudeHold().Engage(Rig.Start);
	Rig.Tow->SpawnWreckNear(*Rig.Sim, TowWreckOffset);
	TestTrue(TEXT("the grapple hits"), Rig.Tow->FireGrappleAtWreck(*Rig.Sim) == EGrappleResult::Hit);
	FTowRun Run;
	TowFullRun(Rig, 30.0, 60.0 * 60.0, Run);
	AddInfo(FString::Printf(TEXT("Hold on: secured at %.0f s; lowest %+.2f m; last outside +-%.0f m at %.1f min; %+.3f m after an hour; %.0f kg of oxygen"),
		Run.SecuredAt, Run.Lowest - Rig.Start, AltitudeHoldTuning::HoldingBand, Run.LastOutside / 60.0, Rig.Sim->GetState().Altitude - Rig.Start, Rig.OxygenKg()));

	TestTrue(TEXT("the wreck was secured"), Run.SecuredAt > 0.0);
	TestTrue(TEXT("the tow pulled the rig out of the band"), Run.LastOutside > 0.0);
	TestTrue(FString::Printf(TEXT("back within 2 m of the target within %.0f minutes of securing, and there to the end of the hour"), SettleMinutes),
		Run.LastOutside <= Run.SecuredAt + SettleMinutes * 60.0);
	TestFalse(TEXT("not crushed"), Rig.Sim->GetBuoyancy().IsPastCrushDepth());
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// The frame rate changes nothing: fire, reel and secure at the same steps give bit-identical states.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspTowFrameRateTest, "Gasp.Play.Tow.FrameRate", GaspPlayTest::PlayTestFlags)

bool FGaspTowFrameRateTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	using namespace GaspTowTest;
	const int64 FireStep = TowSteps(2.0);
	const int64 ReelStep = TowSteps(30.0);
	const int64 EndStep = TowSteps(180.0);

	struct FResult
	{
		FRigFlightState Rig;
		FWreckState Wreck;
		double Tension = 0.0;
		double Mass = 0.0;
		int32 Secured = 0;
		int32 Events = 0;
	};

	auto RunAt = [&](double Frame)
	{
		FTowRig Rig(true);
		Rig.Sim->GetAltitudeHold().Engage(Rig.Start);
		Rig.Tow->SpawnWreckNear(*Rig.Sim, TowWreckOffset);
		// Advance by frames, shortening them to 1 ms near each action step so every run acts at exactly that step.
		auto AdvanceTo = [&](int64 Step)
		{
			while (Rig.Sim->GetStepCount() < Step)
			{
				Rig.Sim->Advance(Step - Rig.Sim->GetStepCount() > 10 ? Frame : 0.001);
			}
		};
		AdvanceTo(FireStep);
		Rig.Tow->FireGrappleAtWreck(*Rig.Sim);
		AdvanceTo(ReelStep);
		Rig.Tow->SetReeling(true);
		AdvanceTo(EndStep);
		FResult Result;
		Result.Rig = Rig.Sim->GetState();
		Result.Wreck = Rig.Tow->GetWreck();
		Result.Tension = Rig.Tow->GetTension();
		Result.Mass = Rig.Sim->GetTotalMass();
		Result.Secured = Rig.Tow->GetSecuredCount();
		Result.Events = Rig.Tow->GetEventCount();
		TestTrue(FString::Printf(TEXT("frame %.4f s lands on the end step"), Frame), Rig.Sim->GetStepCount() == EndStep);
		return Result;
	};

	const FResult Reference = RunAt(1.0 / 60.0);
	AddInfo(FString::Printf(TEXT("At step %lld: alt %.6f m, roll %.6f deg, drift (%.6f, %.6f), secured %d, events %d"), EndStep,
		Reference.Rig.Altitude, FMath::RadiansToDegrees(Reference.Rig.Roll), Reference.Rig.DriftX, Reference.Rig.DriftY, Reference.Secured, Reference.Events));
	TestTrue(TEXT("the reference run secured the wreck"), Reference.Secured == 1);
	for (const double Frame : { 1.0 / 30.0, 1.0 / 144.0, 0.1, 1.0 / 59.0 })
	{
		const FResult Other = RunAt(Frame);
		const bool bSame = Other.Rig.Altitude == Reference.Rig.Altitude && Other.Rig.VerticalSpeed == Reference.Rig.VerticalSpeed
			&& Other.Rig.Pitch == Reference.Rig.Pitch && Other.Rig.Roll == Reference.Rig.Roll && Other.Rig.DriftX == Reference.Rig.DriftX
			&& Other.Rig.DriftY == Reference.Rig.DriftY && Other.Rig.DriftSpeedY == Reference.Rig.DriftSpeedY
			&& Other.Wreck.Position == Reference.Wreck.Position && Other.Tension == Reference.Tension && Other.Mass == Reference.Mass
			&& Other.Secured == Reference.Secured && Other.Events == Reference.Events;
		TestTrue(FString::Printf(TEXT("frame %.4f s: bit-identical to 1/60 s at step %lld"), Frame, EndStep), bSame);
	}
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// In the world: a flying rig puts a wreck in the sky and draws it where its tow has it; seated at the helm, A fires
// the grapple, D-pad right reels in while held, D-pad left cuts; the line is drawn only while it is out; and the rig's
// deck follows the simulation's drift.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspTowHelmControlsTest, "Gasp.Play.Tow.HelmControls", GaspPlayTest::PlayTestFlags)

bool FGaspTowHelmControlsTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	GaspPlayTest::FPlayWorld World;
	AGaspRig* Rig = World.SpawnSimRig();
	AGaspPlayerCharacter* Player = World.SpawnPlayer(Rig, Rig->HelmSpot - FVector(130.0, 0.0, 0.0), 0.f);
	for (int32 Frame = 0; Frame < 30; ++Frame)
	{
		World.Tick();
	}
	UGaspTowComponent* TowComponent = Rig->GetTow();
	UGaspHelmComponent* Helm = Player->GetHelm();
	if (!TestNotNull(TEXT("the rig has a tow"), TowComponent) || !TestNotNull(TEXT("the player has a helm component"), Helm))
	{
		return false;
	}
	FTow& Tow = TowComponent->GetTow();
	FRigSim& Sim = Rig->GetRigSim()->GetSim();
	TestTrue(TEXT("the tow steps with the rig's simulation"), Sim.GetStepHook() == &Tow);
	TestTrue(TEXT("a flying rig puts a wreck in the sky"), Tow.HasWreck() && TowComponent->GetWreckActor() != nullptr);
	if (AGaspWreck* Wreck = TowComponent->GetWreckActor())
	{
		const FVector Expected = UGaspTowComponent::TowToWorld(Rig->GetPlacedTransform(), Tow.GetWreck().Position);
		TestTrue(TEXT("the wreck is drawn where the tow has it (within 1 cm)"), Wreck->GetActorLocation().Equals(Expected, 1.0));
	}

	TestTrue(TEXT("sat at the helm"), Helm->SitAtHelmInReach());
	TowComponent->SpawnWreck(GaspTowSpawn::NearOffset);
	Helm->FireGrapple();
	TestTrue(TEXT("A fires the grapple: the line is fast to the wreck"), Tow.IsAttached() && Tow.GetLastEvent() == ETowEvent::Hit);
	World.Tick();
	TArray<UStaticMeshComponent*> Meshes;
	Rig->GetComponents(Meshes);
	const UStaticMeshComponent* const* Line = Meshes.FindByPredicate([](const UStaticMeshComponent* Mesh) { return Mesh->GetFName() == TEXT("TowLine"); });
	TestTrue(TEXT("the line is drawn while it is out"), Line && (*Line)->IsVisible());

	Helm->SetReelInput(true);
	TestTrue(TEXT("D-pad right held reels in"), Tow.IsReeling());
	const double Before = Tow.GetRestLength();
	for (int32 Frame = 0; Frame < 60; ++Frame)
	{
		World.Tick();
	}
	TestTrue(TEXT("and the line shortens"), Tow.GetRestLength() < Before - 0.1);
	Helm->SetReelInput(false);
	TestFalse(TEXT("let go, the reel stops"), Tow.IsReeling());

	Helm->CutTowLine();
	TestTrue(TEXT("D-pad left cuts the line"), !Tow.IsAttached() && Tow.GetLastEvent() == ETowEvent::Cut);
	World.Tick();
	TestTrue(TEXT("the line is no longer drawn"), Line && !(*Line)->IsVisible());
	TestTrue(TEXT("and the rig feels nothing from it"), Sim.GetBuoyancy().GetExternalForce().IsZero());

	// The deck follows the simulation's sideways drift.
	const FRigFlightState State = Sim.GetInterpolatedState();
	const FVector DeckDrift = Rig->GetActorLocation() - Rig->GetPlacedTransform().GetLocation();
	AddInfo(FString::Printf(TEXT("Drift (%.3f, %.3f) m; deck moved (%.1f, %.1f) cm"), State.DriftX, State.DriftY, DeckDrift.X, DeckDrift.Y));
	TestTrue(TEXT("the line dragged the rig sideways in the simulation"), State.DriftY != 0.0 || State.DriftX != 0.0);
	TestTrue(TEXT("and the deck shows it (rig placed facing +X; within 2 cm of smoothing)"),
		FMath::IsNearlyEqual(DeckDrift.X, State.DriftX * 100.0, 2.0) && FMath::IsNearlyEqual(DeckDrift.Y, State.DriftY * 100.0, 2.0));
	Helm->Stand();
	return true;
}

#endif
