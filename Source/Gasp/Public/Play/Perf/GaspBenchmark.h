// Deck performance (backlog F14): the benchmark route and its numbers.
//
// Started with -GaspBench (never -benchmark, the engine's fixed-time-step mode), the game plays a fixed route through the float test's heavy scenes, measures each for a
// fixed number of seconds, writes a CSV and a short text summary, and quits. Everything here is pure (no world), so
// the route, the clock and the files are tested headless; GaspBenchmarkSubsystem drives them in the game.

#pragma once

#include "CoreMinimal.h"

/** One stop on the route: a fresh load of a map, put into a state with console commands, seen from a fixed view. */
struct GASP_API FGaspBenchScene
{
	/** Short name, used in the CSV. A string, not an FName: an FName shows the first spelling any code registered ("Tow"). */
	FString Name;
	/** What it shows, for the summary. */
	const TCHAR* Description = TEXT("");
	/** Long package name of the map, loaded afresh for every scene. */
	FString MapPath;
	/** The player's view direction (control rotation), set once the player is in the map. */
	FRotator ViewRotation = FRotator::ZeroRotator;
	/** Console commands run before the map loads, separated by ";". Console variables they set are put back after the scene. */
	const TCHAR* SetupCommand = TEXT("");
};

enum class EGaspBenchPhase : uint8
{
	WarmUp,
	Measure,
	Finished,
};

/** One measured frame, in milliseconds. */
struct GASP_API FGaspBenchFrame
{
	double FrameMs = 0.0;
	double GameMs = 0.0;
	double RenderMs = 0.0;
	double GpuMs = 0.0;
	double RhiMs = 0.0;
};

/** One scene's numbers. */
struct GASP_API FGaspBenchResult
{
	FString Scene;
	FString Profile;
	int32 Width = 0;
	int32 Height = 0;
	/** The frame cap in force (t.MaxFPS), 0 for none. */
	int32 MaxFps = 0;
	int32 Frames = 0;
	double Seconds = 0.0;
	double AvgMs = 0.0;
	double AvgFps = 0.0;
	/** The mean frame rate over the slowest 1% of frames (at least one frame). */
	double Low1Fps = 0.0;
	double WorstMs = 0.0;
	double GameMs = 0.0;
	double RenderMs = 0.0;
	double GpuMs = 0.0;
	double RhiMs = 0.0;
};

/** A scene's clock, in real seconds: warm up, then measure, then done. Frames play no part in it. */
struct GASP_API FGaspBenchClock
{
	double WarmUpSeconds = 0.0;
	double MeasureSeconds = 0.0;
	double Elapsed = 0.0;

	FGaspBenchClock() = default;
	FGaspBenchClock(double InWarmUp, double InMeasure) : WarmUpSeconds(InWarmUp), MeasureSeconds(InMeasure) {}

	/** The phase at a moment, counted from the scene's start. A frame belongs to the phase its end falls in. */
	EGaspBenchPhase PhaseAt(double Seconds) const;

	/** Moves the clock on by one frame and returns the phase the frame ended in. */
	EGaspBenchPhase Advance(double DeltaSeconds);
};

namespace GaspBench
{
	/** Seconds each scene settles before measuring (streaming, auto exposure, shader warm-up), then measures. */
	inline constexpr double WarmUpSeconds = 6.0;
	inline constexpr double MeasureSeconds = 15.0;

	/** The route, in order. The same on every run. */
	GASP_API const TArray<FGaspBenchScene>& GetRoute();

	/** The CSV's columns, in order. */
	GASP_API const TArray<FString>& GetCsvColumns();

	/** Sums up one scene's frames. */
	GASP_API FGaspBenchResult Summarise(const FString& Scene, const FString& Profile, int32 Width, int32 Height, int32 MaxFps,
		const TArray<FGaspBenchFrame>& Frames);

	/** The CSV text: a header row, then one row per result. */
	GASP_API FString MakeCsv(const TArray<FGaspBenchResult>& Results);

	/** The text summary: a header (what ran, where) and one block per scene. */
	GASP_API FString MakeSummary(const TArray<FGaspBenchResult>& Results, const FString& Header);

	/** True when the command line asks for the benchmark (-GaspBench). Not -benchmark: that is the engine's own switch, which fixes the time step and ignores the frame cap. */
	GASP_API bool IsRequested(const TCHAR* CommandLine);

	/** Reads -BenchOut=<folder>. False when absent or empty. */
	GASP_API bool ParseOutputDir(const TCHAR* CommandLine, FString& OutDir);

	/** True with -BenchUncapped: no frame cap during the benchmark, to see the headroom. */
	GASP_API bool IsUncapped(const TCHAR* CommandLine);

	/** The console variables a scene's setup commands set (the first word of each command that names one). */
	GASP_API TArray<FString> VariablesSetBy(const TCHAR* SetupCommand);
}
