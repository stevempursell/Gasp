// Tests for Deck performance (backlog F14): the Deck profile, its detection, the benchmark route and its CSV.

#include "HAL/IConsoleManager.h"
#include "Math/RandomStream.h"
#include "Misc/AutomationTest.h"
#include "Misc/PackageName.h"
#include "Play/Perf/GaspBenchmark.h"
#include "Play/Perf/GaspDeckProfile.h"
#include "Scalability.h"

#if WITH_DEV_AUTOMATION_TESTS

namespace GaspPerfTestHelpers
{
	constexpr EAutomationTestFlags PerfTestFlags = EAutomationTestFlags::EditorContext | EAutomationTestFlags::EngineFilter;

	FString CVarString(const TCHAR* Name)
	{
		const IConsoleVariable* Variable = IConsoleManager::Get().FindConsoleVariable(Name);
		return Variable ? Variable->GetString() : FString(TEXT("<missing>"));
	}

	float CVarFloat(const TCHAR* Name)
	{
		const IConsoleVariable* Variable = IConsoleManager::Get().FindConsoleVariable(Name);
		return Variable ? Variable->GetFloat() : -12345.f;
	}

	/** What one simulated run of the route saw, per scene. */
	struct FRouteRecord
	{
		FString Scene;
		FString Map;
		FRotator View;
		FString Setup;
		double FirstMeasuredEnd = -1.0;
		double LastMeasuredEnd = -1.0;
		double MeasuredSeconds = 0.0;
		double LongestFrame = 0.0;
		TArray<FGaspBenchFrame> Frames;
	};

	/**
	 * Drives the route's scene clocks the way the benchmark subsystem does, with frame lengths from NextFrame, and
	 * records what each scene measured. The fake frame's thread times are fixed fractions of its length.
	 */
	TArray<FRouteRecord> SimulateRoute(TFunctionRef<double(int32 FrameIndex)> NextFrame)
	{
		TArray<FRouteRecord> Records;
		int32 FrameIndex = 0;
		for (const FGaspBenchScene& Scene : GaspBench::GetRoute())
		{
			FRouteRecord& Record = Records.AddDefaulted_GetRef();
			Record.Scene = Scene.Name;
			Record.Map = Scene.MapPath;
			Record.View = Scene.ViewRotation;
			Record.Setup = Scene.SetupCommand;

			FGaspBenchClock Clock(GaspBench::WarmUpSeconds, GaspBench::MeasureSeconds);
			for (int32 Guard = 0; Guard < 1000000; ++Guard)
			{
				const double Dt = NextFrame(FrameIndex++);
				Record.LongestFrame = FMath::Max(Record.LongestFrame, Dt);
				const EGaspBenchPhase Phase = Clock.Advance(Dt);
				if (Phase == EGaspBenchPhase::Finished)
				{
					break;
				}
				if (Phase == EGaspBenchPhase::Measure)
				{
					if (Record.FirstMeasuredEnd < 0.0)
					{
						Record.FirstMeasuredEnd = Clock.Elapsed;
					}
					Record.LastMeasuredEnd = Clock.Elapsed;
					Record.MeasuredSeconds += Dt;
					FGaspBenchFrame Frame;
					Frame.FrameMs = Dt * 1000.0;
					Frame.GameMs = Frame.FrameMs * 0.4;
					Frame.RenderMs = Frame.FrameMs * 0.5;
					Frame.GpuMs = Frame.FrameMs * 0.8;
					Frame.RhiMs = Frame.FrameMs * 0.3;
					Record.Frames.Add(Frame);
				}
			}
		}
		return Records;
	}
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspDeckProfileAppliesTest, "Gasp.Play.Perf.DeckProfileApplies", GaspPerfTestHelpers::PerfTestFlags)

bool FGaspDeckProfileAppliesTest::RunTest(const FString& Parameters)
{
	using namespace GaspPerfTestHelpers;

	// The editor never picks the Deck profile by itself: the project's own settings are on. (They have no Lumen either:
	// the project never turned it on, and the engine's default is off. The Deck profile turns it off regardless.)
	TestTrue(TEXT("the editor starts on the normal profile"), GaspDeck::GetActiveProfile() == EGaspGraphicsProfile::Normal);
	TestEqual(TEXT("normal: virtual shadow maps are on (the project's setting)"), CVarString(TEXT("r.Shadow.Virtual.Enable")), FString(TEXT("1")));

	// Remember the normal state as the game produces it.
	const Scalability::FQualityLevels NormalLevels = Scalability::GetQualityLevels();
	TMap<FString, FString> NormalValues;
	for (const FGaspDeckSetting& Setting : GaspDeck::GetDeckSettings())
	{
		TestNotNull(FString::Printf(TEXT("%s exists"), Setting.Name), IConsoleManager::Get().FindConsoleVariable(Setting.Name));
		NormalValues.Add(Setting.Name, CVarString(Setting.Name));
	}

	GaspDeck::ApplyProfile(EGaspGraphicsProfile::Deck, TEXT("test"));
	TestTrue(TEXT("deck: the active profile is Deck"), GaspDeck::GetActiveProfile() == EGaspGraphicsProfile::Deck);
	TestEqual(TEXT("deck: Lumen global illumination is off"), CVarFloat(TEXT("r.DynamicGlobalIlluminationMethod")), 0.f);
	TestEqual(TEXT("deck: Lumen reflections are off"), CVarFloat(TEXT("r.ReflectionMethod")), 0.f);
	TestEqual(TEXT("deck: the frame cap is the Deck target"), CVarFloat(TEXT("t.MaxFPS")), (float)GaspDeck::DeckMaxFps);
	for (const FGaspDeckSetting& Setting : GaspDeck::GetDeckSettings())
	{
		TestEqual(FString::Printf(TEXT("deck: %s is %s"), Setting.Name, Setting.Value), CVarFloat(Setting.Name), FCString::Atof(Setting.Value));
	}
	const GaspDeck::FDeckScalability& Want = GaspDeck::GetDeckScalability();
	const Scalability::FQualityLevels DeckLevels = Scalability::GetQualityLevels();
	TestEqual(TEXT("deck: view distance quality"), DeckLevels.ViewDistanceQuality, Want.ViewDistance);
	TestEqual(TEXT("deck: shadow quality"), DeckLevels.ShadowQuality, Want.Shadow);
	TestEqual(TEXT("deck: global illumination quality"), DeckLevels.GlobalIlluminationQuality, Want.GlobalIllumination);
	TestEqual(TEXT("deck: reflection quality"), DeckLevels.ReflectionQuality, Want.Reflection);
	TestEqual(TEXT("deck: post-process quality"), DeckLevels.PostProcessQuality, Want.PostProcess);
	TestEqual(TEXT("deck: texture quality"), DeckLevels.TextureQuality, Want.Texture);
	TestEqual(TEXT("deck: effects quality"), DeckLevels.EffectsQuality, Want.Effects);
	TestEqual(TEXT("deck: shading quality"), DeckLevels.ShadingQuality, Want.Shading);
	TestEqual(TEXT("deck: resolution quality is native"), DeckLevels.ResolutionQuality, 100.f);
	TestEqual(TEXT("deck: scalability's Lumen switch is off too"), CVarFloat(TEXT("r.Lumen.DiffuseIndirect.Allow")), 0.f);

	// Applying Deck twice must not lose the normal values it saved the first time.
	GaspDeck::ApplyProfile(EGaspGraphicsProfile::Deck, TEXT("test, again"));

	GaspDeck::ApplyProfile(EGaspGraphicsProfile::Normal, TEXT("test"));
	TestTrue(TEXT("normal: the active profile is Normal"), GaspDeck::GetActiveProfile() == EGaspGraphicsProfile::Normal);
	for (const FGaspDeckSetting& Setting : GaspDeck::GetDeckSettings())
	{
		TestEqual(FString::Printf(TEXT("normal: %s is back"), Setting.Name), CVarString(Setting.Name), NormalValues.FindRef(Setting.Name));
	}
	TestTrue(TEXT("normal: the scalability levels are back"), Scalability::GetQualityLevels() == NormalLevels);
	TestEqual(TEXT("normal: virtual shadow maps are back on"), CVarString(TEXT("r.Shadow.Virtual.Enable")), FString(TEXT("1")));
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspDeckDetectTest, "Gasp.Play.Perf.DeckDetect", GaspPerfTestHelpers::PerfTestFlags)

bool FGaspDeckDetectTest::RunTest(const FString& Parameters)
{
	auto Pick = [](const TCHAR* Line, const TCHAR* Env, bool bWine, int32 W, int32 H)
	{
		FGaspDeckDetectInput Input;
		Input.CommandLine = Line;
		Input.SteamDeckEnv = Env;
		Input.bUnderWine = bWine;
		Input.ScreenWidth = W;
		Input.ScreenHeight = H;
		return GaspDeck::Choose(Input).Profile;
	};
	const EGaspGraphicsProfile Deck = EGaspGraphicsProfile::Deck;
	const EGaspGraphicsProfile Normal = EGaspGraphicsProfile::Normal;

	TestTrue(TEXT("a Windows PC with nothing set is normal"), Pick(TEXT("Gasp.exe"), TEXT(""), false, 1920, 1080) == Normal);
	TestTrue(TEXT("a Windows PC with a 1280x800 screen but no Proton is normal"), Pick(TEXT(""), TEXT(""), false, 1280, 800) == Normal);
	TestTrue(TEXT("SteamDeck=1 picks the Deck"), Pick(TEXT(""), TEXT("1"), true, 1280, 800) == Deck);
	TestTrue(TEXT("SteamDeck=1 picks the Deck even docked to a bigger screen"), Pick(TEXT(""), TEXT("1"), true, 2560, 1440) == Deck);
	TestTrue(TEXT("SteamDeck=0 is not the Deck"), Pick(TEXT(""), TEXT("0"), false, 1920, 1080) == Normal);
	TestTrue(TEXT("Proton with a 1280x800 screen picks the Deck"), Pick(TEXT(""), TEXT(""), true, 1280, 800) == Deck);
	TestTrue(TEXT("Proton on a desktop screen is normal"), Pick(TEXT(""), TEXT(""), true, 1920, 1080) == Normal);
	TestTrue(TEXT("-deck forces the Deck on a PC"), Pick(TEXT("Gasp.exe -deck -windowed"), TEXT(""), false, 1920, 1080) == Deck);
	TestTrue(TEXT("-nodeck wins on a Deck"), Pick(TEXT("Gasp.exe -nodeck"), TEXT("1"), true, 1280, 800) == Normal);
	TestTrue(TEXT("-nodeck wins over -deck"), Pick(TEXT("-deck -nodeck"), TEXT(""), false, 1920, 1080) == Normal);
	TestTrue(TEXT("a longer switch is not -deck"), Pick(TEXT("-deckhand"), TEXT(""), false, 1920, 1080) == Normal);

	FGaspDeckDetectInput Plain;
	TestFalse(TEXT("every choice says why"), GaspDeck::Choose(Plain).Reason.IsEmpty());
	TestFalse(TEXT("this PC is not running under Proton"), GaspDeck::IsUnderWine());
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspBenchRouteTest, "Gasp.Play.Perf.BenchRouteRepeatable", GaspPerfTestHelpers::PerfTestFlags)

bool FGaspBenchRouteTest::RunTest(const FString& Parameters)
{
	using namespace GaspPerfTestHelpers;
	const TArray<FGaspBenchScene>& Route = GaspBench::GetRoute();

	// The route covers the heavy scenes the brief names, once each, on maps that exist.
	for (const TCHAR* Needed : { TEXT("deck-plant"), TEXT("helm-sky"), TEXT("dive-crush"), TEXT("tow"), TEXT("build-wheel") })
	{
		TestTrue(FString::Printf(TEXT("the route visits %s"), Needed), Route.ContainsByPredicate([Needed](const FGaspBenchScene& S) { return S.Name == Needed; }));
	}
	TSet<FString> Names;
	for (const FGaspBenchScene& Scene : Route)
	{
		TestFalse(FString::Printf(TEXT("%s is on the route once"), *Scene.Name), Names.Contains(Scene.Name));
		Names.Add(Scene.Name);
		TestEqual(FString::Printf(TEXT("%s is written in lower case, as the CSV and docs spell it"), *Scene.Name), Scene.Name, Scene.Name.ToLower());
		TestTrue(FString::Printf(TEXT("%s's map exists"), *Scene.Name), FPackageName::DoesPackageExist(Scene.MapPath));
	}
	TestTrue(TEXT("the route is the same object every time it is asked for"), &GaspBench::GetRoute() == &Route);

	// Run the route at very different frame rates, steady and ragged. Each run must visit the same scenes in the same
	// order with the same views and commands, and measure the same window of real time.
	FRandomStream Ragged(1234);
	const TArray<TArray<FRouteRecord>> Runs = {
		SimulateRoute([](int32) { return 1.0 / 30.0; }),
		SimulateRoute([](int32) { return 1.0 / 40.0; }),
		SimulateRoute([](int32) { return 1.0 / 144.0; }),
		SimulateRoute([](int32) { return 0.1; }),
		SimulateRoute([&Ragged](int32) { return Ragged.FRandRange(0.004, 0.06); }),
		SimulateRoute([](int32 Frame) { return Frame % 97 == 0 ? 0.5 : 1.0 / 60.0; }), // hitches
	};
	const TArray<FRouteRecord>& First = Runs[0];
	for (int32 RunIndex = 0; RunIndex < Runs.Num(); ++RunIndex)
	{
		const TArray<FRouteRecord>& Run = Runs[RunIndex];
		if (!TestEqual(FString::Printf(TEXT("run %d visits every scene"), RunIndex), Run.Num(), Route.Num()))
		{
			continue;
		}
		for (int32 Index = 0; Index < Run.Num(); ++Index)
		{
			const FRouteRecord& R = Run[Index];
			const FString Label = FString::Printf(TEXT("run %d, %s"), RunIndex, *R.Scene);
			TestTrue(Label + TEXT(": same scene in the same place"), R.Scene == First[Index].Scene);
			TestEqual(Label + TEXT(": same map"), R.Map, First[Index].Map);
			TestTrue(Label + TEXT(": same view"), R.View.Equals(First[Index].View, 0.0));
			TestEqual(Label + TEXT(": same setup"), R.Setup, First[Index].Setup);

			// Measuring starts once the warm-up's seconds are over (within one frame) and lasts its seconds (within one frame).
			TestTrue(Label + TEXT(": measures after the warm-up"), R.FirstMeasuredEnd >= GaspBench::WarmUpSeconds);
			TestTrue(Label + TEXT(": starts measuring within a frame of the warm-up's end"), R.FirstMeasuredEnd < GaspBench::WarmUpSeconds + R.LongestFrame + 1e-9);
			TestTrue(Label + TEXT(": stops measuring at the window's end"), R.LastMeasuredEnd <= GaspBench::WarmUpSeconds + GaspBench::MeasureSeconds);
			TestTrue(Label + TEXT(": measures the window's seconds, within a frame"),
				FMath::Abs(R.MeasuredSeconds - GaspBench::MeasureSeconds) <= R.LongestFrame + 1e-9);
		}
	}
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspBenchCsvTest, "Gasp.Play.Perf.BenchCsv", GaspPerfTestHelpers::PerfTestFlags)

bool FGaspBenchCsvTest::RunTest(const FString& Parameters)
{
	using namespace GaspPerfTestHelpers;

	// Results from frames the route's own clock produced.
	FRandomStream Ragged(99);
	const TArray<FRouteRecord> Run = SimulateRoute([&Ragged](int32) { return Ragged.FRandRange(0.02, 0.04); });
	TArray<FGaspBenchResult> Results;
	for (const FRouteRecord& Record : Run)
	{
		Results.Add(GaspBench::Summarise(Record.Scene, TEXT("deck"), 1280, 800, GaspDeck::DeckMaxFps, Record.Frames));
	}

	const FString Csv = GaspBench::MakeCsv(Results);
	TArray<FString> Lines;
	Csv.ParseIntoArrayLines(Lines);
	const TArray<FString>& Columns = GaspBench::GetCsvColumns();
	if (!TestEqual(TEXT("a header and one row per scene"), Lines.Num(), GaspBench::GetRoute().Num() + 1))
	{
		return false;
	}
	TArray<FString> Header;
	Lines[0].ParseIntoArray(Header, TEXT(","), false);
	TestEqual(TEXT("the header names every column"), FString::Join(Header, TEXT("|")), FString::Join(Columns, TEXT("|")));
	for (const TCHAR* Needed : { TEXT("scene"), TEXT("avg_ms"), TEXT("avg_fps"), TEXT("low1_fps"), TEXT("worst_ms"), TEXT("game_ms"), TEXT("render_ms"), TEXT("gpu_ms") })
	{
		TestTrue(FString::Printf(TEXT("the CSV has %s"), Needed), Columns.Contains(Needed));
	}

	for (int32 Index = 0; Index < GaspBench::GetRoute().Num(); ++Index)
	{
		const FGaspBenchScene& Scene = GaspBench::GetRoute()[Index];
		TArray<FString> Cells;
		Lines[Index + 1].ParseIntoArray(Cells, TEXT(","), false);
		const FString Label = Scene.Name;
		if (!TestEqual(Label + TEXT(": every column has a value"), Cells.Num(), Columns.Num()))
		{
			continue;
		}
		TestEqual(Label + TEXT(": the row is this scene"), Cells[Columns.IndexOfByKey(TEXT("scene"))], Label);
		TestEqual(Label + TEXT(": the profile"), Cells[Columns.IndexOfByKey(TEXT("profile"))], FString(TEXT("deck")));
		for (int32 Column = 2; Column < Cells.Num(); ++Column)
		{
			TestTrue(FString::Printf(TEXT("%s: %s is a number"), *Label, *Columns[Column]), Cells[Column].IsNumeric());
		}
		TestTrue(Label + TEXT(": frames were measured"), FCString::Atoi(*Cells[Columns.IndexOfByKey(TEXT("frames"))]) > 0);
		const double Fps = FCString::Atod(*Cells[Columns.IndexOfByKey(TEXT("avg_fps"))]);
		TestTrue(Label + TEXT(": the average frame rate is between the fastest and slowest frames"), Fps > 1.0 / 0.04 - 0.01 && Fps < 1.0 / 0.02 + 0.01);
		TestTrue(Label + TEXT(": the 1% low is no faster than the average"), FCString::Atod(*Cells[Columns.IndexOfByKey(TEXT("low1_fps"))]) <= Fps);
	}

	const FString Summary = GaspBench::MakeSummary(Results, TEXT("Profile: deck"));
	for (const FGaspBenchScene& Scene : GaspBench::GetRoute())
	{
		TestTrue(FString::Printf(TEXT("the summary lists %s"), *Scene.Name), Summary.Contains(Scene.Name));
	}
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspBenchStatsTest, "Gasp.Play.Perf.BenchStats", GaspPerfTestHelpers::PerfTestFlags)

bool FGaspBenchStatsTest::RunTest(const FString& Parameters)
{
	// 199 frames of 10 ms and one of 50 ms: the slowest 1% is two frames (10 and 50 ms, mean 30 ms).
	TArray<FGaspBenchFrame> Frames;
	for (int32 Index = 0; Index < 200; ++Index)
	{
		FGaspBenchFrame Frame;
		Frame.FrameMs = Index == 120 ? 50.0 : 10.0;
		Frame.GpuMs = 6.0;
		Frame.GameMs = 4.0;
		Frame.RenderMs = 5.0;
		Frames.Add(Frame);
	}
	const FGaspBenchResult R = GaspBench::Summarise(TEXT("x"), TEXT("normal"), 1280, 800, 0, Frames);
	TestEqual(TEXT("frames"), R.Frames, 200);
	TestEqual(TEXT("seconds are the frames' sum"), R.Seconds, (199 * 10.0 + 50.0) / 1000.0, 1e-9);
	TestEqual(TEXT("average"), R.AvgMs, (199 * 10.0 + 50.0) / 200.0, 1e-9);
	TestEqual(TEXT("worst"), R.WorstMs, 50.0, 1e-9);
	TestEqual(TEXT("1% low"), R.Low1Fps, 1000.0 / 30.0, 1e-6);
	TestEqual(TEXT("GPU"), R.GpuMs, 6.0, 1e-9);
	TestEqual(TEXT("game"), R.GameMs, 4.0, 1e-9);

	const FGaspBenchResult Empty = GaspBench::Summarise(TEXT("y"), TEXT("normal"), 1280, 800, 0, {});
	TestEqual(TEXT("no frames, no numbers"), Empty.Frames, 0);
	TestEqual(TEXT("no frames, zero average"), Empty.AvgMs, 0.0);

	// The command line.
	FString Dir;
	TestTrue(TEXT("-GaspBench asks for it"), GaspBench::IsRequested(TEXT("Gasp.exe -GaspBench -deck")));
	TestFalse(TEXT("no -GaspBench, no benchmark"), GaspBench::IsRequested(TEXT("Gasp.exe -deck")));
	TestFalse(TEXT("the engine's -benchmark (fixed time step) is not ours"), GaspBench::IsRequested(TEXT("Gasp.exe -benchmark")));
	TestTrue(TEXT("-BenchOut= is read"), GaspBench::ParseOutputDir(TEXT("-GaspBench -BenchOut=\"D:/My Results\""), Dir));
	TestEqual(TEXT("-BenchOut= keeps its space"), Dir, FString(TEXT("D:/My Results")));
	TestFalse(TEXT("an empty -BenchOut= is no folder"), GaspBench::ParseOutputDir(TEXT("-BenchOut= -GaspBench"), Dir));
	TestTrue(TEXT("-BenchUncapped is read"), GaspBench::IsUncapped(TEXT("-GaspBench -BenchUncapped")));

	// The console variables a scene's setup sets are the ones put back after it; commands are not variables.
	const TArray<FString> Vars = GaspBench::VariablesSetBy(TEXT("gasp.Rig.HoldTime 5; gasp.Rig.Dive 40 0;gasp.Helm.Sit 1"));
	TestTrue(TEXT("HoldTime is a variable"), Vars.Contains(TEXT("gasp.Rig.HoldTime")));
	TestTrue(TEXT("Helm.Sit is a variable"), Vars.Contains(TEXT("gasp.Helm.Sit")));
	TestFalse(TEXT("Rig.Dive is a command"), Vars.Contains(TEXT("gasp.Rig.Dive")));
	return true;
}

#endif // WITH_DEV_AUTOMATION_TESTS
