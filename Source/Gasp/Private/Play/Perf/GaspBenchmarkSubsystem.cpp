// Deck performance (backlog F14): drives the benchmark route. See GaspBenchmarkSubsystem.h.

#include "Play/Perf/GaspBenchmarkSubsystem.h"

#include "AssetCompilingManager.h"
#include "Camera/CameraComponent.h"
#include "DynamicRHI.h"
#include "Engine/Engine.h"
#include "Engine/GameInstance.h"
#include "Engine/GameViewportClient.h"
#include "Engine/World.h"
#include "GameFramework/Pawn.h"
#include "GameFramework/PlayerController.h"
#include "HAL/FileManager.h"
#include "HAL/IConsoleManager.h"
#include "HAL/PlatformMisc.h"
#include "Kismet/GameplayStatics.h"
#include "Misc/App.h"
#include "Misc/CommandLine.h"
#include "Misc/DateTime.h"
#include "Misc/FileHelper.h"
#include "Misc/PackageName.h"
#include "Misc/Parse.h"
#include "Misc/Paths.h"
#include "Play/Capture/GaspCaptureStates.h"
#include "Play/Perf/GaspDeckProfile.h"
#include "RenderTimer.h"
#include "RHI.h"
#include "ShaderCompiler.h"
#include "UnrealClient.h"

DEFINE_LOG_CATEGORY_STATIC(LogGaspBench, Log, All);

namespace GaspBenchDriverPrivate
{
	// Give up if a map never loads.
	constexpr double BenchLoadTimeoutSeconds = 300.0;

	int32 CurrentMaxFps()
	{
		const IConsoleVariable* MaxFps = IConsoleManager::Get().FindConsoleVariable(TEXT("t.MaxFPS"));
		return MaxFps ? FMath::RoundToInt(MaxFps->GetFloat()) : 0;
	}

	void RunCommands(UWorld* World, const TCHAR* Commands)
	{
		TArray<FString> List;
		FString(Commands ? Commands : TEXT("")).ParseIntoArray(List, TEXT(";"), true);
		for (FString& Command : List)
		{
			Command.TrimStartAndEndInline();
			UE_LOG(LogGaspBench, Display, TEXT("GaspBench: running '%s'"), *Command);
			GEngine->Exec(World, *Command);
		}
	}
}

bool UGaspBenchmarkSubsystem::ShouldCreateSubsystem(UObject* Outer) const
{
	FString StateName;
	return !GIsEditor && GaspBench::IsRequested(FCommandLine::Get()) && !GaspCapture::ParseStateName(FCommandLine::Get(), StateName);
}

FString UGaspBenchmarkSubsystem::DefaultOutputDir()
{
	return FPaths::ConvertRelativePathToFull(FPaths::ProjectSavedDir() / TEXT("Benchmark"));
}

void UGaspBenchmarkSubsystem::Initialize(FSubsystemCollectionBase& Collection)
{
	Super::Initialize(Collection);

	if (!GaspBench::ParseOutputDir(FCommandLine::Get(), OutputDir))
	{
		OutputDir = DefaultOutputDir();
	}
	OutputDir = FPaths::ConvertRelativePathToFull(OutputDir);
	bUncapped = GaspBench::IsUncapped(FCommandLine::Get());
	bProfileGpu = FParse::Param(FCommandLine::Get(), TEXT("BenchProfileGpu"));

	// The engine's -benchmark fixes the time step and ignores the frame cap, which would make the numbers meaningless.
	if (FApp::IsBenchmarking() || FApp::UseFixedTimeStep())
	{
		Finish(false, TEXT("the engine's fixed time step is on (-benchmark or -UseFixedTimeStep); run with -GaspBench alone"));
		return;
	}

	for (const FGaspBenchScene& Scene : GaspBench::GetRoute())
	{
		if (!FPackageName::DoesPackageExist(Scene.MapPath))
		{
			Finish(false, FString::Printf(TEXT("scene '%s' needs map %s, which does not exist"), *Scene.Name, *Scene.MapPath));
			return;
		}
	}

	UE_LOG(LogGaspBench, Display, TEXT("GaspBench: %d scenes, %.0f s warm-up and %.0f s measured each, results to %s%s"),
		GaspBench::GetRoute().Num(), GaspBench::WarmUpSeconds, GaspBench::MeasureSeconds, *OutputDir, bUncapped ? TEXT(", uncapped") : TEXT(""));

	StepStartSeconds = FPlatformTime::Seconds();
	TickHandle = FTSTicker::GetCoreTicker().AddTicker(FTickerDelegate::CreateUObject(this, &UGaspBenchmarkSubsystem::Tick));
}

void UGaspBenchmarkSubsystem::Deinitialize()
{
	FTSTicker::GetCoreTicker().RemoveTicker(TickHandle);
	Super::Deinitialize();
}

bool UGaspBenchmarkSubsystem::Tick(float DeltaTime)
{
	using namespace GaspBenchDriverPrivate;
	const double Now = FPlatformTime::Seconds();
	if (Step == EStep::Done)
	{
		return false;
	}

	UWorld* World = GetGameInstance() ? GetGameInstance()->GetWorld() : nullptr;
	const FGaspBenchScene& Scene = GaspBench::GetRoute()[SceneIndex];

	switch (Step)
	{
	case EStep::StartScene:
	{
		// Wait for any world to be up, so the setup commands reach only the scene's own fresh map.
		if (!World || !World->HasBegunPlay())
		{
			if (Now - StepStartSeconds > BenchLoadTimeoutSeconds)
			{
				Finish(false, TEXT("the game's first map never started"));
			}
			return true;
		}
		StartScene();
		return true;
	}

	case EStep::WaitForMap:
	{
		if (Now - StepStartSeconds > BenchLoadTimeoutSeconds)
		{
			Finish(false, FString::Printf(TEXT("scene '%s': %s did not load within %.0f s"), *Scene.Name, *Scene.MapPath, BenchLoadTimeoutSeconds));
			return false;
		}
		if (!World || World == PreviousWorld.Get() || !World->HasBegunPlay() || World->GetOutermost()->GetName() != Scene.MapPath)
		{
			return true;
		}
		if (!SetUpView(World))
		{
			return true; // No player yet.
		}
		Clock = FGaspBenchClock(GaspBench::WarmUpSeconds, GaspBench::MeasureSeconds);
		Frames.Reset();
		LastTickSeconds = Now;
		Step = EStep::Run;
		UE_LOG(LogGaspBench, Display, TEXT("GaspBench: scene '%s' loaded; warming up"), *Scene.Name);
		return true;
	}

	case EStep::Run:
	{
		const double FrameSeconds = Now - LastTickSeconds;
		LastTickSeconds = Now;

		// Uncooked runs (from the editor) compile shaders as they are first seen: wait, and start the warm-up again.
		const int32 ShaderJobs = GShaderCompilingManager ? GShaderCompilingManager->GetNumRemainingJobs() : 0;
		const int32 Assets = FAssetCompilingManager::Get().GetNumRemainingAssets();
		if ((ShaderJobs > 0 || Assets > 0) && Clock.PhaseAt(Clock.Elapsed) == EGaspBenchPhase::WarmUp)
		{
			if (Now - LastProgressLogSeconds > 5.0)
			{
				UE_LOG(LogGaspBench, Display, TEXT("GaspBench: waiting for %d shader jobs and %d assets to compile"), ShaderJobs, Assets);
				LastProgressLogSeconds = Now;
			}
			Clock.Elapsed = 0.0;
			return true;
		}

		const EGaspBenchPhase Phase = Clock.Advance(FrameSeconds);
		if (Phase == EGaspBenchPhase::Measure)
		{
			FGaspBenchFrame Frame;
			Frame.FrameMs = FrameSeconds * 1000.0;
			Frame.GameMs = FPlatformTime::ToMilliseconds(GGameThreadTime);
			Frame.RenderMs = FPlatformTime::ToMilliseconds(GRenderThreadTime);
			Frame.GpuMs = FPlatformTime::ToMilliseconds(RHIGetGPUFrameCycles(0));
			Frame.RhiMs = FPlatformTime::ToMilliseconds(GRHIThreadTime);
			Frames.Add(Frame);
		}
		else if (Phase == EGaspBenchPhase::Finished)
		{
			if (bProfileGpu && ProfileFramesLeft < 0)
			{
				// After the measured window, so its hitch is not counted: one GPU profile of the scene, written to the log.
				UE_LOG(LogGaspBench, Display, TEXT("GaspBench: profiling the GPU for '%s'"), *Scene.Name);
				GEngine->Exec(World, TEXT("r.ProfileGPU.ShowUI 0"));
				GEngine->Exec(World, TEXT("profilegpu"));
				ProfileFramesLeft = 30;
				return true;
			}
			if (ProfileFramesLeft > 0)
			{
				--ProfileFramesLeft;
				return true;
			}
			ProfileFramesLeft = -1;
			FinishScene();
		}
		return true;
	}

	case EStep::Done:
	default:
		return false;
	}
}

void UGaspBenchmarkSubsystem::StartScene()
{
	UWorld* World = GetGameInstance()->GetWorld();
	const FGaspBenchScene& Scene = GaspBench::GetRoute()[SceneIndex];

	if (bUncapped)
	{
		if (IConsoleVariable* MaxFps = IConsoleManager::Get().FindConsoleVariable(TEXT("t.MaxFPS")))
		{
			MaxFps->Set(0.f, ECVF_SetByCode);
		}
	}

	// Remember every console variable this scene sets, to put back once it is measured.
	SavedVariables.Reset();
	for (const FString& Name : GaspBench::VariablesSetBy(Scene.SetupCommand))
	{
		if (const IConsoleVariable* Variable = IConsoleManager::Get().FindConsoleVariable(*Name))
		{
			SavedVariables.Emplace(Name, Variable->GetString());
		}
	}

	UE_LOG(LogGaspBench, Display, TEXT("GaspBench: scene %d of %d, '%s': %s"), SceneIndex + 1, GaspBench::GetRoute().Num(),
		*Scene.Name, Scene.Description);
	GaspBenchDriverPrivate::RunCommands(World, Scene.SetupCommand);

	PreviousWorld = World;
	UGameplayStatics::OpenLevel(World, FName(*Scene.MapPath));
	Step = EStep::WaitForMap;
	StepStartSeconds = FPlatformTime::Seconds();
}

bool UGaspBenchmarkSubsystem::SetUpView(UWorld* World)
{
	APlayerController* PlayerController = World->GetFirstPlayerController();
	APawn* Pawn = PlayerController ? PlayerController->GetPawn() : nullptr;
	if (!Pawn || !Pawn->FindComponentByClass<UCameraComponent>())
	{
		return false;
	}
	PlayerController->SetControlRotation(GaspBench::GetRoute()[SceneIndex].ViewRotation);
	GAreScreenMessagesEnabled = false;
	return true;
}

void UGaspBenchmarkSubsystem::FinishScene()
{
	const FGaspBenchScene& Scene = GaspBench::GetRoute()[SceneIndex];
	FIntPoint Size(0, 0);
	if (GEngine && GEngine->GameViewport && GEngine->GameViewport->Viewport)
	{
		Size = GEngine->GameViewport->Viewport->GetSizeXY();
	}
	const FGaspBenchResult Result = GaspBench::Summarise(Scene.Name, GaspDeck::ProfileName(GaspDeck::GetActiveProfile()), Size.X, Size.Y,
		GaspBenchDriverPrivate::CurrentMaxFps(), Frames);
	Results.Add(Result);
	UE_LOG(LogGaspBench, Display, TEXT("GaspBench: '%s' %d frames, avg %.2f ms (%.1f fps), 1%% low %.1f fps, worst %.2f ms, game %.2f, render %.2f, GPU %.2f ms"),
		*Scene.Name, Result.Frames, Result.AvgMs, Result.AvgFps, Result.Low1Fps, Result.WorstMs, Result.GameMs, Result.RenderMs, Result.GpuMs);

	RestoreVariables();

	++SceneIndex;
	if (SceneIndex >= GaspBench::GetRoute().Num())
	{
		WriteResults();
		return;
	}
	Step = EStep::StartScene;
	StepStartSeconds = FPlatformTime::Seconds();
}

void UGaspBenchmarkSubsystem::RestoreVariables()
{
	for (const TPair<FString, FString>& Saved : SavedVariables)
	{
		if (IConsoleVariable* Variable = IConsoleManager::Get().FindConsoleVariable(*Saved.Key))
		{
			Variable->Set(*Saved.Value, ECVF_SetByConsole);
		}
	}
	SavedVariables.Reset();
}

void UGaspBenchmarkSubsystem::WriteResults()
{
	const FString Profile = GaspDeck::ProfileName(GaspDeck::GetActiveProfile());
	const FString Stamp = FDateTime::Now().ToString(TEXT("%Y%m%d-%H%M%S"));
	const FString Base = OutputDir / FString::Printf(TEXT("bench-%s-%s%s"), *Stamp, *Profile, bUncapped ? TEXT("-uncapped") : TEXT(""));
	const FString CsvPath = Base + TEXT(".csv");
	const FString TextPath = Base + TEXT(".txt");

	FString Header;
	Header += FString::Printf(TEXT("Run: %s\n"), *FDateTime::Now().ToString(TEXT("%Y-%m-%d %H:%M:%S")));
	Header += FString::Printf(TEXT("Profile: %s (%s)%s\n"), *Profile, *GaspDeck::GetActiveReason(), bUncapped ? TEXT(", frame cap removed for the run") : TEXT(""));
	Header += FString::Printf(TEXT("Build: %s, %s\n"), LexToString(FApp::GetBuildConfiguration()), GDynamicRHI ? GDynamicRHI->GetName() : TEXT("no RHI"));
	Header += FString::Printf(TEXT("CPU: %s\n"), *FPlatformMisc::GetCPUBrand().TrimStartAndEnd());
	Header += FString::Printf(TEXT("GPU: %s\n"), *GRHIAdapterName);
	Header += FString::Printf(TEXT("Under Proton: %s; SteamDeck='%s'\n"), GaspDeck::IsUnderWine() ? TEXT("yes") : TEXT("no"),
		*FPlatformMisc::GetEnvironmentVariable(TEXT("SteamDeck")));
	Header += FString::Printf(TEXT("Route: %d scenes, %.0f s warm-up then %.0f s measured each\n"), GaspBench::GetRoute().Num(),
		GaspBench::WarmUpSeconds, GaspBench::MeasureSeconds);

	IFileManager::Get().MakeDirectory(*OutputDir, /*Tree*/ true);
	const FString Summary = GaspBench::MakeSummary(Results, Header);
	if (!FFileHelper::SaveStringToFile(GaspBench::MakeCsv(Results), *CsvPath, FFileHelper::EEncodingOptions::ForceUTF8WithoutBOM)
		|| !FFileHelper::SaveStringToFile(Summary, *TextPath, FFileHelper::EEncodingOptions::ForceUTF8WithoutBOM))
	{
		Finish(false, FString::Printf(TEXT("could not write %s"), *Base));
		return;
	}
	TArray<FString> Lines;
	Summary.ParseIntoArrayLines(Lines, /*bCullEmpty*/ false);
	for (const FString& Line : Lines)
	{
		UE_LOG(LogGaspBench, Display, TEXT("GaspBench| %s"), *Line);
	}
	Finish(true, CsvPath);
}

void UGaspBenchmarkSubsystem::Finish(bool bSuccess, const FString& Message)
{
	Step = EStep::Done;
	if (bSuccess)
	{
		UE_LOG(LogGaspBench, Display, TEXT("GaspBench: OK %s"), *Message);
	}
	else
	{
		UE_LOG(LogGaspBench, Error, TEXT("GaspBench: FAILED: %s"), *Message);
	}
	GLog->Flush();
	FPlatformMisc::RequestExitWithStatus(/*Force*/ false, bSuccess ? 0 : 1);
}
