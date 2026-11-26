// Tests for failure at crush depth and restart (backlog F13).
//
// Sim (headless FRigSim with the game's starting load):
// - Gasp.Sim.Crush.Bands: the warning band's edges and the loss line, from F1's crush depth.
// - Gasp.Sim.Crush.LostExactlyPastCrushDepth: an overloaded rig sinking on its own buoyancy is lost on the first fixed
//   step that ends below crush depth, and on no step before it.
// - Gasp.Sim.Crush.WarningBand: diving through the band, the hull's first sound comes on the first step inside 400 m,
//   it groans inside 150 m, and the creaks come faster as it goes down.
// - Gasp.Sim.Crush.FrameRateIndependent: the loss step, the loss altitude, the warning step and the creak count are
//   identical at five frame rates, for both a free sink and a debug dive.
// Play (headless game world, GaspPlayTestWorld.h):
// - Gasp.Play.Failure.RigLossEndsRun: a flying rig in the world ends the run on the frame its simulation passes crush
//   depth, not before; the suit stops; the end screen has its lines.
// - Gasp.Play.Failure.OxygenDeathRespawns: an oxygen death still respawns at the clip, goes through the run once, and
//   does not end the run.
// - Gasp.Play.Failure.EndScreenLayout: the end screen's text, measured in its own fonts, is centred on x = 640 at
//   1280 x 800 and clears its panel by at least 16 px at the sides and 10 px top and bottom; the panel clears the screen
//   by the same.
// - Gasp.Play.Failure.RestartRestoresStart (editor, play-in-editor on L_Deck): change everything (build a tank and fill
//   it, drain the suit, sink the rig past crush depth), restart from the end screen's path, and check the new run
//   starts as the first one did.

#include "GaspPlayTestWorld.h"
#include "EngineUtils.h"

#include "Play/Build/GaspBuildPieces.h"
#include "Play/Build/GaspRigBuildComponent.h"
#include "Play/Rig/GaspRigSimComponent.h"
#include "Play/Run/GaspRunSubsystem.h"
#include "Play/UI/GaspEndScreen.h"
#include "Play/Vitals/GaspVitalsComponent.h"
#include "Play/Vitals/GaspVitalsTuning.h"
#include "Sim/GaspAtmosphere.h"
#include "Sim/GaspHeatTuning.h"
#include "Sim/GaspHull.h"
#include "Sim/GaspRigSim.h"
#include "Sim/GaspWorldAltitude.h"

#if WITH_EDITOR
#include "Tests/AutomationCommon.h"
#include "Tests/AutomationEditorCommon.h"
#endif

#if WITH_DEV_AUTOMATION_TESTS

namespace GaspFailureTest
{
	constexpr EAutomationTestFlags SimFlags = EAutomationTestFlags::EditorContext | EAutomationTestFlags::EngineFilter;

	/** A rig with the game's starting load, flying at its heated float. */
	TUniquePtr<Gasp::Sim::FRigSim> MakeStarterRig()
	{
		TUniquePtr<Gasp::Sim::FRigSim> Sim = MakeUnique<Gasp::Sim::FRigSim>();
		UGaspRigSimComponent::AddStartingLoad(*Sim, GetDefault<AGaspRig>()->O2CanisterSpots);
		Sim->StartFlightAtHeatedFloat();
		return Sim;
	}

	/** Extra load for the free-sink runs, kg: far more than the envelope can hold up anywhere near crush depth. */
	constexpr double SinkLoadKg = 40000.0;

	/** A starter rig, overloaded and let go a little above crush depth, sinking on its own buoyancy. */
	TUniquePtr<Gasp::Sim::FRigSim> MakeSinkingRig(double MarginMetres)
	{
		using namespace Gasp::Sim;
		TUniquePtr<FRigSim> Sim = MakeStarterRig();
		const double Gas = Sim->GetHeat().GetGasTemperature();
		Sim->AddLoad(SinkLoadKg, FVector::ZeroVector);
		FRigFlightState State;
		State.Altitude = CrushDepthGameAltitude() + MarginMetres;
		Sim->StartFlight(State, Gas);
		return Sim;
	}

	/** What a run to the loss ends with. */
	struct FLossResult
	{
		int64 LostStep = -1;
		double LostAltitude = 0.0;
		int64 FirstWarningStep = -1;
		int32 Creaks = 0;
	};

	/** Advances in frames of a given length until the rig is lost (or a limit). */
	FLossResult RunToLoss(Gasp::Sim::FRigSim& Sim, double CrushFrameLength, int64 MaxSteps)
	{
		using namespace Gasp::Sim;
		int32 Guard = 0;
		while (!Sim.IsLost() && Sim.GetStepCount() < MaxSteps && ++Guard < 10000000)
		{
			Sim.Advance(CrushFrameLength);
		}
		FLossResult Result;
		Result.LostStep = Sim.GetHull().GetLostStep();
		Result.LostAltitude = Sim.GetHull().GetLostAltitude();
		Result.FirstWarningStep = Sim.GetHull().GetFirstWarningStep();
		Result.Creaks = Sim.GetHull().GetCreakCount();
		return Result;
	}
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspCrushBandsTest, "Gasp.Sim.Crush.Bands", GaspFailureTest::SimFlags)

bool FGaspCrushBandsTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	const double Crush = CrushDepthGameAltitude();
	TestEqual(TEXT("crush depth is F1's, at the x100 scale: game -2,500 m"), Crush, FAtmosphereModel::CrushDepth() / 100.0, 1e-9);
	TestEqual(TEXT("game -2,500 m"), Crush, -2500.0, 1e-6);
	TestEqual(TEXT("at world Z 50,000 cm"), WorldAltitude::WorldZFromGameAltitude(Crush), 50000.0, 1e-6);

	const double Tiny = 1e-6;
	TestTrue(TEXT("above the band the hull is sound"), HullStressAt(Crush + HullTuning::CreakBand + Tiny) == EHullStress::Sound);
	TestTrue(TEXT("at 400 m above crush depth it creaks"), HullStressAt(Crush + HullTuning::CreakBand) == EHullStress::Creaking);
	TestTrue(TEXT("just above 150 m it still creaks"), HullStressAt(Crush + HullTuning::GroanBand + Tiny) == EHullStress::Creaking);
	TestTrue(TEXT("at 150 m it groans"), HullStressAt(Crush + HullTuning::GroanBand) == EHullStress::Groaning);
	TestTrue(TEXT("exactly at crush depth the rig survives (F1: strictly below is lost)"), HullStressAt(Crush) == EHullStress::Groaning);
	TestTrue(TEXT("just below crush depth it is lost"), HullStressAt(Crush - Tiny) == EHullStress::Lost);
	TestEqual(TEXT("the band is 400 m: warnings from game -2,100 m"), Crush + HullTuning::CreakBand, -2100.0, 1e-6);

	TestEqual(TEXT("creaks every 10 s at the top of the band"), CreakIntervalAt(HullTuning::CreakBand), HullTuning::CreakIntervalAtTop, 1e-12);
	TestEqual(TEXT("and every 2 s at crush depth"), CreakIntervalAt(0.0), HullTuning::CreakIntervalAtCrush, 1e-12);
	TestTrue(TEXT("faster deeper"), CreakIntervalAt(100.0) < CreakIntervalAt(300.0));
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspCrushLostExactlyTest, "Gasp.Sim.Crush.LostExactlyPastCrushDepth", GaspFailureTest::SimFlags)

bool FGaspCrushLostExactlyTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	const double Crush = CrushDepthGameAltitude();
	TUniquePtr<FRigSim> Sim = GaspFailureTest::MakeSinkingRig(30.0);

	double Previous = Sim->GetState().Altitude;
	bool bLost = false;
	const int64 Limit = 60 * 60 * 10;
	for (int64 Step = 0; Step < Limit && !bLost; ++Step)
	{
		Sim->Step();
		const double Altitude = Sim->GetState().Altitude;
		const bool bPast = FAtmosphereModel::IsPastCrushDepth(Altitude * 100.0);
		if (Sim->IsLost() != bPast)
		{
			AddError(FString::Printf(TEXT("step %lld at game %.6f m: lost %d but past crush depth %d"), Sim->GetStepCount(), Altitude, Sim->IsLost(), bPast));
			return false;
		}
		if (Sim->IsLost())
		{
			bLost = true;
			TestTrue(TEXT("the step before ended at or above crush depth"), Previous >= Crush);
			TestTrue(TEXT("the losing step ended below it"), Altitude < Crush);
			TestEqual(TEXT("the loss is on this step"), Sim->GetHull().GetLostStep(), Sim->GetStepCount());
			TestEqual(TEXT("at this altitude"), Sim->GetHull().GetLostAltitude(), Altitude);
			AddInfo(FString::Printf(TEXT("Overloaded by %.0f kg from 30 m above crush depth: lost on step %lld (%.1f s), at game %.4f m, sinking %.2f m/s."),
				GaspFailureTest::SinkLoadKg, Sim->GetStepCount(), Sim->GetStepCount() * HeatTuning::FixedStep, Altitude, Sim->GetState().VerticalSpeed));
		}
		Previous = Altitude;
	}
	TestTrue(TEXT("the overloaded rig sank past crush depth within ten minutes"), bLost);

	// After the loss nothing moves on.
	const int64 Steps = Sim->GetStepCount();
	const double Altitude = Sim->GetState().Altitude;
	Sim->Advance(5.0);
	TestEqual(TEXT("no steps after the loss"), Sim->GetStepCount(), Steps);
	TestEqual(TEXT("the rig stays where it was lost"), Sim->GetState().Altitude, Altitude);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspCrushWarningBandTest, "Gasp.Sim.Crush.WarningBand", GaspFailureTest::SimFlags)

bool FGaspCrushWarningBandTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	const double Crush = CrushDepthGameAltitude();
	TUniquePtr<FRigSim> Sim = GaspFailureTest::MakeStarterRig();
	Sim->StartDebugDive(Crush + 500.0, 5.0);

	double Previous = Sim->GetState().Altitude;
	int64 GroanStep = -1;
	TArray<int64> CreakSteps;
	int32 LastCreaks = 0;
	while (!Sim->IsLost() && Sim->GetStepCount() < 60 * 600)
	{
		Sim->Step();
		const FHullWatch& Hull = Sim->GetHull();
		if (Hull.GetFirstWarningStep() == Sim->GetStepCount())
		{
			TestTrue(TEXT("the first warning comes inside 400 m"), Hull.GetMargin() <= HullTuning::CreakBand);
			TestTrue(TEXT("on the first step inside it"), CrushMargin(Previous) > HullTuning::CreakBand);
			TestTrue(TEXT("as a creak"), Hull.GetStress() == EHullStress::Creaking && Hull.GetCreakCount() == 1);
			AddInfo(FString::Printf(TEXT("First creak at step %lld, %.3f m above crush depth (game %.3f m)."), Sim->GetStepCount(), Hull.GetMargin(), Sim->GetState().Altitude));
		}
		if (Hull.GetFirstWarningStep() < 0 && CrushMargin(Sim->GetState().Altitude) <= HullTuning::CreakBand)
		{
			AddError(TEXT("inside the band without a warning"));
			return false;
		}
		if (Hull.GetStress() == EHullStress::Groaning && GroanStep < 0)
		{
			GroanStep = Sim->GetStepCount();
			TestTrue(TEXT("groaning starts inside 150 m"), Hull.GetMargin() <= HullTuning::GroanBand && CrushMargin(Previous) > HullTuning::GroanBand);
		}
		if (Hull.GetCreakCount() > LastCreaks)
		{
			CreakSteps.Add(Sim->GetStepCount());
			LastCreaks = Hull.GetCreakCount();
		}
		Previous = Sim->GetState().Altitude;
	}
	TestTrue(TEXT("the dive ended in the loss"), Sim->IsLost());
	TestTrue(TEXT("the hull groaned before the end"), GroanStep > 0);
	// 400 m at 5 m/s is 80 s; at 10 s falling to 2 s apart that is about 15 sounds.
	TestTrue(FString::Printf(TEXT("the hull made a run of sounds (%d)"), CreakSteps.Num()), CreakSteps.Num() >= 10);
	if (CreakSteps.Num() >= 4)
	{
		const int64 FirstGap = CreakSteps[1] - CreakSteps[0];
		const int64 LastGap = CreakSteps.Last() - CreakSteps[CreakSteps.Num() - 2];
		TestTrue(FString::Printf(TEXT("they come faster deeper (%lld steps apart at first, %lld at the end)"), FirstGap, LastGap), LastGap < FirstGap);
	}
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspCrushFrameRateTest, "Gasp.Sim.Crush.FrameRateIndependent", GaspFailureTest::SimFlags)

bool FGaspCrushFrameRateTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	const double Frames[] = { 1.0 / 60.0, 1.0 / 30.0, 1.0 / 144.0, 0.1, 1.0 / 59.0 };
	const int64 Limit = 60 * 60 * 10;

	for (const bool bDive : { false, true })
	{
		TArray<GaspFailureTest::FLossResult> Results;
		for (const double Frame : Frames)
		{
			TUniquePtr<FRigSim> Sim;
			if (bDive)
			{
				Sim = GaspFailureTest::MakeStarterRig();
				Sim->StartDebugDive(CrushDepthGameAltitude() + 450.0, 7.0);
			}
			else
			{
				Sim = GaspFailureTest::MakeSinkingRig(450.0);
			}
			Results.Add(GaspFailureTest::RunToLoss(*Sim, Frame, Limit));
		}
		const TCHAR* Kind = bDive ? TEXT("debug dive") : TEXT("free sink");
		TestTrue(FString::Printf(TEXT("%s: the rig was lost"), Kind), Results[0].LostStep > 0);
		TestTrue(FString::Printf(TEXT("%s: it was warned first"), Kind), Results[0].FirstWarningStep > 0 && Results[0].FirstWarningStep < Results[0].LostStep);
		for (int32 Index = 1; Index < Results.Num(); ++Index)
		{
			const FString At = FString::Printf(TEXT("%s at %.4f s frames"), Kind, Frames[Index]);
			TestEqual(At + TEXT(": same loss step"), Results[Index].LostStep, Results[0].LostStep);
			TestTrue(At + TEXT(": bit-identical loss altitude"), Results[Index].LostAltitude == Results[0].LostAltitude);
			TestEqual(At + TEXT(": same first warning step"), Results[Index].FirstWarningStep, Results[0].FirstWarningStep);
			TestEqual(At + TEXT(": same number of creaks"), Results[Index].Creaks, Results[0].Creaks);
		}
		AddInfo(FString::Printf(TEXT("%s from 450 m above: warned on step %lld, lost on step %lld at game %.4f m, %d creaks."),
			Kind, Results[0].FirstWarningStep, Results[0].LostStep, Results[0].LostAltitude, Results[0].Creaks));
	}
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspFailureRigLossTest, "Gasp.Play.Failure.RigLossEndsRun", GaspPlayTest::PlayTestFlags)

bool FGaspFailureRigLossTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	GaspPlayTest::FPlayWorld Play;
	AGaspRig* Rig = Play.SpawnSimRig();
	AGaspPlayerCharacter* Player = Play.SpawnPlayer(Rig, GaspRigLoads::PlayerStartSpot);
	Play.Tick();

	UGaspRunSubsystem* Run = UGaspRunSubsystem::Get(Play.World);
	if (!TestNotNull(TEXT("the game world has a run"), Run))
	{
		return false;
	}
	int32 Ended = 0;
	Run->OnRunEnded.AddLambda([&Ended](EGaspRunEndReason) { ++Ended; });
	TestFalse(TEXT("the run is on at the start"), Run->HasEnded());

	FRigSim& Sim = Rig->GetRigSim()->GetSim();
	Sim.StartDebugDive(CrushDepthGameAltitude() + 1.0, 2.0);
	int32 Frames = 0;
	while (!Run->HasEnded() && Frames < 600)
	{
		Play.Tick();
		++Frames;
		if (Sim.IsLost() != Run->HasEnded())
		{
			AddError(FString::Printf(TEXT("frame %d: the rig lost %d but the run ended %d"), Frames, Sim.IsLost(), Run->HasEnded()));
			return false;
		}
	}
	TestTrue(TEXT("the run ended"), Run->HasEnded());
	TestTrue(TEXT("because the rig was lost"), Run->GetEndReason() == EGaspRunEndReason::RigLost);
	TestTrue(TEXT("below crush depth"), Run->GetLostAltitude() < CrushDepthGameAltitude());
	// 1 m at 2 m/s is 30 steps to crush depth itself, which the hull survives; it is lost on the step that passes it.
	TestTrue(FString::Printf(TEXT("lost about 30 steps into the dive (%d)"), Frames), Frames == 30 || Frames == 31);

	const double Oxygen = Player->GetVitals()->GetVitals().OxygenKg;
	for (int32 Frame = 0; Frame < 30; ++Frame)
	{
		Play.Tick();
	}
	TestEqual(TEXT("the run ended once"), Ended, 1);
	Run->EndRun(EGaspRunEndReason::RigLost, Rig);
	TestEqual(TEXT("ending it again does nothing"), Ended, 1);
	TestEqual(TEXT("the suit stops once the run is over"), Player->GetVitals()->GetVitals().OxygenKg, Oxygen);
	TestFalse(TEXT("Restart waits a moment (half a second in)"), Run->CanRestart());
	for (int32 Frame = 0; Frame < 31; ++Frame)
	{
		Play.Tick();
	}
	TestTrue(TEXT("Restart is offered after the pause"), Run->CanRestart());
	TestEqual(TEXT("Restart reloads this map"), Run->GetRestartMapPath(), Play.World->GetOutermost()->GetName());

	const TArray<FGaspEndScreenLine> Lines = GaspEndScreen::GetLines(Run->GetEndReason());
	TestTrue(TEXT("the end screen has a title, what happened, and the prompt"), Lines.Num() >= 3
		&& Lines[0].Style == FGaspEndScreenLine::EStyle::Title && Lines.Last().Style == FGaspEndScreenLine::EStyle::Prompt);
	TestTrue(TEXT("it names the depth"), Lines[1].Text.Contains(TEXT("2,500 metres")));
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspFailureOxygenDeathTest, "Gasp.Play.Failure.OxygenDeathRespawns", GaspPlayTest::PlayTestFlags)

bool FGaspFailureOxygenDeathTest::RunTest(const FString& Parameters)
{
	GaspPlayTest::FPlayWorld Play;
	AGaspRig* Rig = Play.SpawnSimRig();
	AGaspPlayerCharacter* Player = Play.SpawnPlayer(Rig, FVector(-700.f, 300.f, 0.f));
	for (int32 Frame = 0; Frame < 30; ++Frame)
	{
		Play.Tick();
	}
	UGaspRunSubsystem* Run = UGaspRunSubsystem::Get(Play.World);
	if (!TestNotNull(TEXT("the game world has a run"), Run))
	{
		return false;
	}
	int32 Deaths = 0;
	EGaspDeathCause Cause = EGaspDeathCause::None;
	ACharacter* Who = nullptr;
	Run->OnPlayerDied.AddLambda([&](ACharacter* InPlayer, EGaspDeathCause InCause) { ++Deaths; Cause = InCause; Who = InPlayer; });

	UGaspVitalsComponent* Vitals = Player->GetVitals();
	Vitals->GetMutableVitals().OxygenKg = 0.0;
	const int32 Limit = (int32)FMath::RoundToInt(GaspVitalsTuning::HypoxiaGraceSeconds * 60.0) + 120;
	for (int32 Frame = 0; Frame < Limit && Vitals->GetDeathCount() == 0; ++Frame)
	{
		Play.Tick();
	}
	for (int32 Frame = 0; Frame < 30; ++Frame)
	{
		Play.Tick();
	}
	TestEqual(TEXT("the player died once"), Vitals->GetDeathCount(), 1);
	TestEqual(TEXT("the death went through the run once"), Deaths, 1);
	TestEqual(TEXT("the run counted it"), Run->GetPlayerDeathCount(), 1);
	TestTrue(TEXT("of hypoxia"), Cause == EGaspDeathCause::Hypoxia);
	TestTrue(TEXT("for this player"), Who == Player);
	TestFalse(TEXT("the run goes on"), Run->HasEnded());
	TestEqual(TEXT("full oxygen again"), Vitals->GetVitals().OxygenKg, GaspVitalsTuning::SuitOxygenCapacity, 0.001);
	const FVector Feet = GaspPlayTest::FeetOnDeck(Rig, Player);
	TestTrue(FString::Printf(TEXT("standing on the clip point (feet at %s)"), *Feet.ToString()),
		FVector::Dist2D(Feet, Rig->ClipPointLocal) < 10.0 && FMath::Abs(Feet.Z) < 5.0);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspFailureEndScreenLayoutTest, "Gasp.Play.Failure.EndScreenLayout", GaspPlayTest::PlayTestFlags)

bool FGaspFailureEndScreenLayoutTest::RunTest(const FString& Parameters)
{
	const TArray<FGaspEndScreenLine> Lines = GaspEndScreen::GetLines(EGaspRunEndReason::RigLost);
	TArray<FVector2D> Sizes;
	for (const FGaspEndScreenLine& Line : Lines)
	{
		const FVector2D Size = GaspEndScreen::MeasureLine(Line);
		TestTrue(FString::Printf(TEXT("'%s' measures in its font (%.0f x %.0f px)"), *Line.Text, Size.X, Size.Y), Size.X > 0.0 && Size.Y > 0.0);
		Sizes.Add(Size);
	}

	for (const FVector2D Screen : { FVector2D(1280.0, 800.0), FVector2D(1920.0, 1080.0) })
	{
		const FGaspEndScreenLayout Layout = GaspEndScreen::Layout(Lines, Sizes, Screen);
		const FString On = FString::Printf(TEXT("at %.0f x %.0f"), Screen.X, Screen.Y);
		const double Centre = Screen.X * 0.5;
		TestEqual(On + TEXT(": the panel is centred on the centre line"), Layout.Panel.GetCenter().X, Centre, 0.01);
		TestTrue(On + TEXT(": the panel clears the screen by 16 px at the sides"), Layout.Panel.Min.X >= 16.0 && Screen.X - Layout.Panel.Max.X >= 16.0);
		TestTrue(On + TEXT(": and 10 px top and bottom"), Layout.Panel.Min.Y >= 10.0 && Screen.Y - Layout.Panel.Max.Y >= 10.0);
		TestEqual(On + TEXT(": one box per line"), Layout.Lines.Num(), Lines.Num());
		for (int32 Index = 0; Index < Layout.Lines.Num(); ++Index)
		{
			const FBox2D& Box = Layout.Lines[Index];
			const FString Line = FString::Printf(TEXT("%s, line %d"), *On, Index);
			TestEqual(Line + TEXT(": centred (within half a pixel)"), Box.GetCenter().X, Centre, 0.5);
			TestTrue(FString::Printf(TEXT("%s: 16 px clear of the panel's sides (%.1f, %.1f)"), *Line, Box.Min.X - Layout.Panel.Min.X, Layout.Panel.Max.X - Box.Max.X),
				Box.Min.X - Layout.Panel.Min.X >= 16.0 && Layout.Panel.Max.X - Box.Max.X >= 16.0);
			if (Index > 0)
			{
				TestTrue(Line + TEXT(": below the line before"), Box.Min.Y >= Layout.Lines[Index - 1].Max.Y);
			}
		}
		if (!Layout.Lines.IsEmpty())
		{
			TestTrue(FString::Printf(TEXT("%s: 10 px clear of the panel's top (%.1f)"), *On, Layout.Lines[0].Min.Y - Layout.Panel.Min.Y),
				Layout.Lines[0].Min.Y - Layout.Panel.Min.Y >= 10.0);
			TestTrue(FString::Printf(TEXT("%s: and of its bottom (%.1f)"), *On, Layout.Panel.Max.Y - Layout.Lines.Last().Max.Y),
				Layout.Panel.Max.Y - Layout.Lines.Last().Max.Y >= 10.0);
		}
		AddInfo(FString::Printf(TEXT("%s: panel %.0f,%.0f to %.0f,%.0f"), *On, Layout.Panel.Min.X, Layout.Panel.Min.Y, Layout.Panel.Max.X, Layout.Panel.Max.Y));
	}
	return true;
}

#if WITH_EDITOR

namespace GaspFailureTest
{
	/** What a run starts with, read from the play-in-editor world. */
	struct FStartSnapshot
	{
		TWeakObjectPtr<UWorld> World;
		double Altitude = 0.0;
		int32 Pieces = 0;
		TArray<double> Elements;
		FGaspSuitVitals Vitals;
		bool bLost = false;
		bool bEnded = false;
	};

	UWorld* FindPlayWorld()
	{
		for (const FWorldContext& Context : GEngine->GetWorldContexts())
		{
			if (Context.WorldType == EWorldType::PIE && Context.World() && Context.World()->HasBegunPlay())
			{
				return Context.World();
			}
		}
		return nullptr;
	}

	AGaspRig* FindFlyingRig(UWorld* World)
	{
		for (TActorIterator<AGaspRig> It(World); It; ++It)
		{
			if (It->GetRigSim() && It->GetRigSim()->IsFlying())
			{
				return *It;
			}
		}
		return nullptr;
	}

	/** Reads the start of the run, once the world has its flying rig and its player. False until it does. */
	bool TakeSnapshot(FStartSnapshot& Out)
	{
		UWorld* World = FindPlayWorld();
		AGaspRig* Rig = World ? FindFlyingRig(World) : nullptr;
		APlayerController* Controller = World ? World->GetFirstPlayerController() : nullptr;
		const AGaspPlayerCharacter* Player = Controller ? Cast<AGaspPlayerCharacter>(Controller->GetPawn()) : nullptr;
		if (!Rig || !Player || !Player->GetVitals())
		{
			return false;
		}
		const Gasp::Sim::FRigSim& Sim = Rig->GetRigSim()->GetSim();
		Out.World = World;
		Out.Altitude = Sim.GetState().Altitude;
		Out.Pieces = Rig->GetBuild()->GetPieceCount();
		Out.Elements.Reset();
		const Gasp::Sim::FFluidContents All = Sim.GetAllFluid();
		for (int32 Element = 0; Element < Gasp::Sim::ChemicalElementCount; ++Element)
		{
			Out.Elements.Add(All.GetElementMoles(static_cast<Gasp::Sim::EElement>(Element)));
		}
		Out.Vitals = Player->GetVitals()->GetVitals();
		Out.bLost = Sim.IsLost();
		const UGaspRunSubsystem* Run = UGaspRunSubsystem::Get(World);
		Out.bEnded = Run && Run->HasEnded();
		return true;
	}
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspFailureRestartTest, "Gasp.Play.Failure.RestartRestoresStart", GaspFailureTest::SimFlags)

bool FGaspFailureRestartTest::RunTest(const FString& Parameters)
{
	using namespace GaspFailureTest;
	TSharedRef<FStartSnapshot> First = MakeShared<FStartSnapshot>();
	TSharedRef<FStartSnapshot> Second = MakeShared<FStartSnapshot>();
	TSharedRef<double> Deadline = MakeShared<double>(0.0);
	auto Wait = [this, Deadline](const TCHAR* What, TFunction<bool()> Done)
	{
		ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([Deadline]() { *Deadline = FPlatformTime::Seconds() + 120.0; return true; }));
		ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, Deadline, What = FString(What), Done]()
		{
			if (Done())
			{
				return true;
			}
			if (FPlatformTime::Seconds() > *Deadline)
			{
				AddError(FString::Printf(TEXT("timed out waiting: %s"), *What));
				return true;
			}
			return false;
		}));
	};

	ADD_LATENT_AUTOMATION_COMMAND(FEditorLoadMap(TEXT("/Game/Maps/L_Deck")));
	ADD_LATENT_AUTOMATION_COMMAND(FStartPIECommand(false));
	Wait(TEXT("the first run to start"), [First]() { return TakeSnapshot(*First); });

	// Change everything a restart must undo: build a tank and fill it, drain the suit, sink the rig past crush depth.
	ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, First]()
	{
		UWorld* World = First->World.Get();
		AGaspRig* Rig = World ? FindFlyingRig(World) : nullptr;
		APlayerController* Controller = World ? World->GetFirstPlayerController() : nullptr;
		AGaspPlayerCharacter* Player = Controller ? Cast<AGaspPlayerCharacter>(Controller->GetPawn()) : nullptr;
		if (!Rig || !Player)
		{
			AddError(TEXT("lost the first run's rig or player"));
			return true;
		}
		FGaspPlacement Tank;
		Tank.PieceId = TEXT("Tank");
		Tank.Centre = FVector(-125.0, -225.0, 0.0);
		const FGaspPlacedPiece* Placed = Rig->GetBuild()->FindPlaced(Rig->GetBuild()->Place(Tank));
		TestTrue(TEXT("a tank was built"), Placed && !Placed->FluidPieces.IsEmpty());
		if (Placed && !Placed->FluidPieces.IsEmpty())
		{
			Rig->GetRigSim()->GetSim().FillPiece(Placed->FluidPieces[0], Gasp::Sim::EGasSpecies::O2, 50.0e5, 165.0);
		}
		Player->GetVitals()->GetMutableVitals().OxygenKg = 0.05;
		Player->GetVitals()->GetMutableVitals().WaterLitres = 0.1;
		Rig->GetRigSim()->GetSim().StartDebugDive(Gasp::Sim::CrushDepthGameAltitude() + 1.0, 2.0);
		return true;
	}));
	Wait(TEXT("the first run to end"), [First]()
	{
		const UGaspRunSubsystem* Run = First->World.IsValid() ? UGaspRunSubsystem::Get(First->World.Get()) : nullptr;
		return Run && Run->CanRestart();
	});
	ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, First]()
	{
		UWorld* World = First->World.Get();
		AGaspRig* Rig = World ? FindFlyingRig(World) : nullptr;
		if (Rig)
		{
			TestEqual(TEXT("before the restart the rig has the tank too"), Rig->GetBuild()->GetPieceCount(), First->Pieces + 1);
			TestTrue(TEXT("and is lost"), Rig->GetRigSim()->GetSim().IsLost());
		}
		if (UGaspRunSubsystem* Run = World ? UGaspRunSubsystem::Get(World) : nullptr)
		{
			Run->Restart();
		}
		return true;
	}));
	Wait(TEXT("the run to start again"), [First, Second]()
	{
		UWorld* World = FindPlayWorld();
		return World && World != First->World.Get() && TakeSnapshot(*Second);
	});
	ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, First, Second]()
	{
		TestTrue(TEXT("a new world"), Second->World.IsValid() && Second->World.Get() != First->World.Get());
		TestEqual(TEXT("the rig is back at its start altitude (game m)"), Second->Altitude, First->Altitude, 0.05);
		TestFalse(TEXT("and not lost"), Second->bLost);
		TestFalse(TEXT("the run is on"), Second->bEnded);
		TestEqual(TEXT("only the starter pieces"), Second->Pieces, First->Pieces);
		for (int32 Element = 0; Element < First->Elements.Num() && Element < Second->Elements.Num(); ++Element)
		{
			TestEqual(FString::Printf(TEXT("fluid element %d is back at its start total (mol)"), Element), Second->Elements[Element], First->Elements[Element], 1e-6 + 1e-9 * FMath::Abs(First->Elements[Element]));
		}
		TestEqual(TEXT("full oxygen"), Second->Vitals.OxygenKg, GaspVitalsTuning::SuitOxygenCapacity, 0.002);
		TestEqual(TEXT("full water"), Second->Vitals.WaterLitres, GaspVitalsTuning::WaterReserve, 0.01);
		TestEqual(TEXT("full health"), Second->Vitals.Health, GaspVitalsTuning::MaxHealth, 1e-9);
		TestEqual(TEXT("the suit as the first run started it (oxygen)"), Second->Vitals.OxygenKg, First->Vitals.OxygenKg, 0.002);
		AddInfo(FString::Printf(TEXT("Start altitude: first run %.4f m, after restart %.4f m; pieces %d and %d."), First->Altitude, Second->Altitude, First->Pieces, Second->Pieces));
		return true;
	}));
	ADD_LATENT_AUTOMATION_COMMAND(FEndPlayMapCommand());
	return true;
}

#endif // WITH_EDITOR

#endif // WITH_DEV_AUTOMATION_TESTS
