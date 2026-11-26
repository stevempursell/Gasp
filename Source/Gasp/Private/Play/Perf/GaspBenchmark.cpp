// Deck performance (backlog F14): the benchmark route and its numbers. See GaspBenchmark.h.

#include "Play/Perf/GaspBenchmark.h"

#include "HAL/IConsoleManager.h"
#include "Misc/Parse.h"
#include "Play/Perf/GaspDeckProfile.h"

EGaspBenchPhase FGaspBenchClock::PhaseAt(double Seconds) const
{
	if (Seconds < WarmUpSeconds)
	{
		return EGaspBenchPhase::WarmUp;
	}
	if (Seconds <= WarmUpSeconds + MeasureSeconds)
	{
		return EGaspBenchPhase::Measure;
	}
	return EGaspBenchPhase::Finished;
}

EGaspBenchPhase FGaspBenchClock::Advance(double DeltaSeconds)
{
	Elapsed += FMath::Max(0.0, DeltaSeconds);
	return PhaseAt(Elapsed);
}

const TArray<FGaspBenchScene>& GaspBench::GetRoute()
{
	// The heavy scenes of the float test, from the capture states (GaspCaptureStates.cpp) with the debug readout off
	// and the helm's controls card skipped, so only what a player sees is measured. Each loads L_Deck afresh.
	static const FString Deck = TEXT("/Game/Maps/L_Deck");
	static const TArray<FGaspBenchScene> Route = {
		{ TEXT("deck-plant"), TEXT("On the deck of the flying rig with a small plant built (scoop, condenser, tanks, burner), as the rig capture"),
			Deck, FRotator(-14.f, 0.f, 0.f), TEXT("gasp.Rig.Demo 1") },
		{ TEXT("helm-sky"), TEXT("Seated at the helm, the outside rig camera with the sky's two decks and the haze below, altitude hold on"),
			Deck, FRotator(-15.f, 35.f, 0.f), TEXT("gasp.Helm.View -15,35; gasp.Helm.Sit 2; gasp.Hud.CardSeconds 0") },
		{ TEXT("dive-crush"), TEXT("At the helm with the rig held 40 m above crush depth, deep in the haze, hull warnings up"),
			Deck, FRotator(-15.f, 35.f, 0.f), TEXT("gasp.Helm.View -15,35; gasp.Helm.Sit 1; gasp.Rig.Dive 40 0; gasp.Hud.CardSeconds 0") },
		{ TEXT("tow"), TEXT("At the helm towing the wreck abeam, 10 minutes into the tow with altitude hold on"),
			Deck, FRotator(5.f, 0.f, 0.f), TEXT("gasp.Helm.View 3,0; gasp.Helm.Sit 1; gasp.Tow.Demo 600; gasp.Hud.CardSeconds 0") },
		{ TEXT("build-wheel"), TEXT("Building on the deck: pieces laid out and the build wheel held open"),
			Deck, FRotator(-30.f, 0.f, 0.f), TEXT("gasp.Rig.HoldTime 5; gasp.Build.Demo 1") },
	};
	return Route;
}

const TArray<FString>& GaspBench::GetCsvColumns()
{
	static const TArray<FString> Columns = {
		TEXT("scene"), TEXT("profile"), TEXT("width"), TEXT("height"), TEXT("max_fps"), TEXT("frames"), TEXT("seconds"),
		TEXT("avg_ms"), TEXT("avg_fps"), TEXT("low1_fps"), TEXT("worst_ms"),
		TEXT("game_ms"), TEXT("render_ms"), TEXT("gpu_ms"), TEXT("rhi_ms"),
	};
	return Columns;
}

FGaspBenchResult GaspBench::Summarise(const FString& Scene, const FString& Profile, int32 Width, int32 Height, int32 MaxFps,
	const TArray<FGaspBenchFrame>& Frames)
{
	FGaspBenchResult Result;
	Result.Scene = Scene;
	Result.Profile = Profile;
	Result.Width = Width;
	Result.Height = Height;
	Result.MaxFps = MaxFps;
	Result.Frames = Frames.Num();
	if (Frames.IsEmpty())
	{
		return Result;
	}

	TArray<double> FrameMs;
	FrameMs.Reserve(Frames.Num());
	for (const FGaspBenchFrame& Frame : Frames)
	{
		FrameMs.Add(Frame.FrameMs);
		Result.Seconds += Frame.FrameMs / 1000.0;
		Result.GameMs += Frame.GameMs;
		Result.RenderMs += Frame.RenderMs;
		Result.GpuMs += Frame.GpuMs;
		Result.RhiMs += Frame.RhiMs;
	}
	const double Count = (double)Frames.Num();
	Result.AvgMs = Result.Seconds * 1000.0 / Count;
	Result.AvgFps = Result.AvgMs > 0.0 ? 1000.0 / Result.AvgMs : 0.0;
	Result.GameMs /= Count;
	Result.RenderMs /= Count;
	Result.GpuMs /= Count;
	Result.RhiMs /= Count;

	// 1% low: the slowest 1% of frames (at least one), averaged, as a frame rate.
	FrameMs.Sort([](double A, double B) { return A > B; });
	Result.WorstMs = FrameMs[0];
	const int32 SlowCount = FMath::Max(1, Frames.Num() / 100);
	double SlowSum = 0.0;
	for (int32 Index = 0; Index < SlowCount; ++Index)
	{
		SlowSum += FrameMs[Index];
	}
	const double SlowMs = SlowSum / SlowCount;
	Result.Low1Fps = SlowMs > 0.0 ? 1000.0 / SlowMs : 0.0;
	return Result;
}

FString GaspBench::MakeCsv(const TArray<FGaspBenchResult>& Results)
{
	FString Csv = FString::Join(GetCsvColumns(), TEXT(",")) + TEXT("\n");
	for (const FGaspBenchResult& R : Results)
	{
		Csv += FString::Printf(TEXT("%s,%s,%d,%d,%d,%d,%.3f,%.3f,%.2f,%.2f,%.3f,%.3f,%.3f,%.3f,%.3f\n"),
			*R.Scene, *R.Profile, R.Width, R.Height, R.MaxFps, R.Frames, R.Seconds,
			R.AvgMs, R.AvgFps, R.Low1Fps, R.WorstMs, R.GameMs, R.RenderMs, R.GpuMs, R.RhiMs);
	}
	return Csv;
}

FString GaspBench::MakeSummary(const TArray<FGaspBenchResult>& Results, const FString& Header)
{
	const double Target = (double)GaspDeck::DeckMaxFps;
	FString Text = TEXT("GASP benchmark\n");
	Text += Header;
	if (!Header.EndsWith(TEXT("\n")))
	{
		Text += TEXT("\n");
	}
	Text += FString::Printf(TEXT("\nTimes are averages in milliseconds. 1%% low is the frame rate over the slowest 1%% of frames.\n"
		"\"Holds %d\" means the 1%% low is at least %d fps (95%% of the Deck's target).\n\n"), GaspDeck::DeckMaxFps, FMath::RoundToInt(Target * 0.95));
	Text += FString::Printf(TEXT("%-12s %7s %7s %8s %8s %8s %8s %8s  %s\n"),
		TEXT("scene"), TEXT("avg fps"), TEXT("1% low"), TEXT("worst"), TEXT("frame"), TEXT("game"), TEXT("render"), TEXT("gpu"),
		*FString::Printf(TEXT("holds %d?"), GaspDeck::DeckMaxFps));
	for (const FGaspBenchResult& R : Results)
	{
		const bool bHolds = R.Frames > 0 && R.Low1Fps >= Target * 0.95;
		Text += FString::Printf(TEXT("%-12s %7.1f %7.1f %8.2f %8.2f %8.2f %8.2f %8.2f  %s\n"),
			*R.Scene, R.AvgFps, R.Low1Fps, R.WorstMs, R.AvgMs, R.GameMs, R.RenderMs, R.GpuMs, bHolds ? TEXT("yes") : TEXT("NO"));
	}
	Text += TEXT("\nScenes:\n");
	for (const FGaspBenchResult& R : Results)
	{
		const FGaspBenchScene* Scene = GetRoute().FindByPredicate([&R](const FGaspBenchScene& S) { return S.Name == R.Scene; });
		Text += FString::Printf(TEXT("  %-12s %s (%d frames over %.1f s)\n"), *R.Scene, Scene ? Scene->Description : TEXT(""), R.Frames, R.Seconds);
	}
	return Text;
}

bool GaspBench::IsRequested(const TCHAR* CommandLine)
{
	return CommandLine && FParse::Param(CommandLine, TEXT("GaspBench"));
}

bool GaspBench::ParseOutputDir(const TCHAR* CommandLine, FString& OutDir)
{
	OutDir.Reset();
	// FParse::Value reads past an empty value into the next switch, so a value starting with "-" counts as empty.
	return CommandLine && FParse::Value(CommandLine, TEXT("-BenchOut="), OutDir) && !OutDir.IsEmpty() && !OutDir.StartsWith(TEXT("-"));
}

bool GaspBench::IsUncapped(const TCHAR* CommandLine)
{
	return CommandLine && FParse::Param(CommandLine, TEXT("BenchUncapped"));
}

TArray<FString> GaspBench::VariablesSetBy(const TCHAR* SetupCommand)
{
	TArray<FString> Names;
	TArray<FString> Commands;
	FString(SetupCommand ? SetupCommand : TEXT("")).ParseIntoArray(Commands, TEXT(";"), true);
	for (FString& Command : Commands)
	{
		Command.TrimStartAndEndInline();
		FString Name;
		FString Rest;
		if (!Command.Split(TEXT(" "), &Name, &Rest))
		{
			Name = Command;
		}
		if (!Name.IsEmpty() && IConsoleManager::Get().FindConsoleVariable(*Name))
		{
			Names.AddUnique(Name);
		}
	}
	return Names;
}
