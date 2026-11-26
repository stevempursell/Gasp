// Deck performance (backlog F14): drives the benchmark route (GaspBenchmark.h) in the running game.
//
// Started with -GaspBench (not with -state=, which is the capture harness). For each scene: puts back the console
// variables the last scene set, runs the scene's setup commands, loads its map afresh, points the player's view,
// warms up and measures for fixed real-time seconds. Then writes bench-<date>-<profile>.csv and .txt to
// -BenchOut=<folder> (default <project>/Saved/Benchmark) and quits.
//
// Log lines start with "GaspBench:". The last is "GaspBench: OK <csv path>" or "GaspBench: FAILED: <reason>".
// Exit status 0 on success, 1 on failure.

#pragma once

#include "CoreMinimal.h"
#include "Containers/Ticker.h"
#include "Play/Perf/GaspBenchmark.h"
#include "Subsystems/GameInstanceSubsystem.h"

#include "GaspBenchmarkSubsystem.generated.h"

UCLASS()
class GASP_API UGaspBenchmarkSubsystem : public UGameInstanceSubsystem
{
	GENERATED_BODY()

public:
	virtual bool ShouldCreateSubsystem(UObject* Outer) const override;
	virtual void Initialize(FSubsystemCollectionBase& Collection) override;
	virtual void Deinitialize() override;

	/** The folder results go to by default: <project>/Saved/Benchmark, as a full path. */
	static FString DefaultOutputDir();

private:
	enum class EStep : uint8
	{
		StartScene,
		WaitForMap,
		Run,
		Done,
	};

	bool Tick(float DeltaTime);
	void StartScene();
	bool SetUpView(UWorld* World);
	void FinishScene();
	void RestoreVariables();
	void WriteResults();
	void Finish(bool bSuccess, const FString& Message);

	FString OutputDir;
	bool bUncapped = false;
	/** -BenchProfileGpu: after each scene's measured window, run profilegpu once (its tree goes to the log). */
	bool bProfileGpu = false;
	int32 ProfileFramesLeft = -1;

	int32 SceneIndex = 0;
	EStep Step = EStep::StartScene;
	double StepStartSeconds = 0.0;
	double LastTickSeconds = 0.0;
	double LastProgressLogSeconds = 0.0;
	TWeakObjectPtr<UWorld> PreviousWorld;
	bool bOpenLevelRequested = false;

	FGaspBenchClock Clock;
	TArray<FGaspBenchFrame> Frames;
	TArray<FGaspBenchResult> Results;
	/** Console variables the current scene set, with the values to put back. */
	TArray<TPair<FString, FString>> SavedVariables;

	FTSTicker::FDelegateHandle TickHandle;
};
