// Capture harness (backlog S6). See GaspCaptureSubsystem.h.

#include "Play/Capture/GaspCaptureSubsystem.h"

#include "AssetCompilingManager.h"
#include "Camera/CameraActor.h"
#include "Camera/CameraComponent.h"
#include "Engine/Engine.h"
#include "Engine/GameInstance.h"
#include "Engine/GameViewportClient.h"
#include "Engine/World.h"
#include "GameFramework/Pawn.h"
#include "GameFramework/PlayerController.h"
#include "GameMapsSettings.h"
#include "HAL/FileManager.h"
#include "ImageUtils.h"
#include "Kismet/GameplayStatics.h"
#include "Misc/CommandLine.h"
#include "Misc/FileHelper.h"
#include "Misc/PackageName.h"
#include "Misc/Paths.h"
#include "Play/Capture/GaspCaptureStates.h"
#include "ShaderCompiler.h"
#include "UnrealClient.h"

DEFINE_LOG_CATEGORY_STATIC(LogGaspCapture, Log, All);

namespace
{
	// Let auto exposure, Lumen and streaming settle before the shot.
	constexpr int32 MinWarmUpFrames = 120;
	constexpr double MinWarmUpSeconds = 3.0;
	// Give up if the map never loads or the screenshot never arrives.
	constexpr double StepTimeoutSeconds = 300.0;
}

bool UGaspCaptureSubsystem::ShouldCreateSubsystem(UObject* Outer) const
{
	FString Name;
	return !GIsEditor && GaspCapture::ParseStateName(FCommandLine::Get(), Name);
}

void UGaspCaptureSubsystem::Initialize(FSubsystemCollectionBase& Collection)
{
	Super::Initialize(Collection);

	FString Name;
	GaspCapture::ParseStateName(FCommandLine::Get(), Name);
	const FGaspCaptureState* State = GaspCapture::FindState(Name);
	if (!State)
	{
		Finish(false, FString::Printf(TEXT("unknown state '%s'. Known states: %s"), *Name, *GaspCapture::ListStateNames()));
		return;
	}
	if (!FPackageName::DoesPackageExist(State->MapPath))
	{
		Finish(false, FString::Printf(TEXT("state '%s' needs map %s, which does not exist"), *Name, *State->MapPath));
		return;
	}

	StateName = State->Name;
	MapPath = State->MapPath;
	CameraLocation = State->CameraLocation;
	CameraRotation = State->CameraRotation;
	CameraFOV = State->CameraFOV;
	bPlayerView = State->bPlayerView;
	LateCommand = State->LateCommand ? State->LateCommand : TEXT("");
	SettleSeconds = State->SettleSeconds;

	if (State->SetupCommand && *State->SetupCommand && GEngine)
	{
		TArray<FString> Commands;
		FString(State->SetupCommand).ParseIntoArray(Commands, TEXT(";"), true);
		for (FString& Command : Commands)
		{
			Command.TrimStartAndEndInline();
			UE_LOG(LogGaspCapture, Display, TEXT("GaspCapture: running '%s'"), *Command);
			GEngine->Exec(nullptr, *Command);
		}
	}

	// F12: a clean capture has no HUD and no debug readout, for UX to draw frames over.
	if (GaspCapture::IsCleanCapture(FCommandLine::Get()) && GEngine)
	{
		UE_LOG(LogGaspCapture, Display, TEXT("GaspCapture: clean capture: HUD and debug readout off"));
		GEngine->Exec(nullptr, TEXT("gasp.Hud.Show 0"));
		GEngine->Exec(nullptr, TEXT("gasp.Vitals.Show 0"));
	}

	if (GaspCapture::ParseOutputPath(FCommandLine::Get(), OutputPath))
	{
		OutputPath = FPaths::ConvertRelativePathToFull(OutputPath);
	}

	// Start in the state's map instead of the project's default map.
	UGameMapsSettings::SetGameDefaultMap(MapPath);

	UE_LOG(LogGaspCapture, Display, TEXT("GaspCapture: state '%s', map %s, output %s"),
		*StateName.ToString(), *MapPath, OutputPath.IsEmpty() ? TEXT("(none, staying in the state)") : *OutputPath);

	StepStartSeconds = FPlatformTime::Seconds();
	TickHandle = FTSTicker::GetCoreTicker().AddTicker(FTickerDelegate::CreateUObject(this, &UGaspCaptureSubsystem::Tick));
}

void UGaspCaptureSubsystem::Deinitialize()
{
	FTSTicker::GetCoreTicker().RemoveTicker(TickHandle);
	if (ScreenshotHandle.IsValid())
	{
		UGameViewportClient::OnScreenshotCaptured().Remove(ScreenshotHandle);
		ScreenshotHandle.Reset();
	}
	Super::Deinitialize();
}

bool UGaspCaptureSubsystem::Tick(float DeltaTime)
{
	const double Now = FPlatformTime::Seconds();
	if (Step == EStep::Done)
	{
		return false;
	}
	if (Now - StepStartSeconds > StepTimeoutSeconds)
	{
		Finish(false, FString::Printf(TEXT("timed out after %.0f s at step %d"), StepTimeoutSeconds, (int32)Step));
		return false;
	}

	UWorld* World = GetGameInstance() ? GetGameInstance()->GetWorld() : nullptr;

	switch (Step)
	{
	case EStep::WaitForMap:
	{
		if (!World || !World->HasBegunPlay())
		{
			return true;
		}
		if (World->GetOutermost()->GetName() != MapPath)
		{
			if (!bOpenLevelRequested)
			{
				UE_LOG(LogGaspCapture, Display, TEXT("GaspCapture: opening %s (started in %s)"), *MapPath, *World->GetOutermost()->GetName());
				UGameplayStatics::OpenLevel(World, FName(*MapPath));
				bOpenLevelRequested = true;
			}
			return true;
		}
		if (!SetUpCamera(World))
		{
			return true; // No player controller yet.
		}
		if (OutputPath.IsEmpty())
		{
			UE_LOG(LogGaspCapture, Display, TEXT("GaspCapture: in state '%s'; no -CaptureOut given, so not capturing"), *StateName.ToString());
			Step = EStep::Done;
			return false;
		}
		Step = EStep::WarmUp;
		StepStartSeconds = Now;
		WarmUpFrames = 0;
		return true;
	}

	case EStep::WarmUp:
	{
		++WarmUpFrames;
		// F12: late commands run once, 30 frames in, after anything pending from the setup (a dive) has reached the world.
		if (!bLateCommandDone && WarmUpFrames >= 30 && !LateCommand.IsEmpty() && GEngine)
		{
			bLateCommandDone = true;
			LateCommandSeconds = Now;
			TArray<FString> Commands;
			LateCommand.ParseIntoArray(Commands, TEXT(";"), true);
			for (FString& Command : Commands)
			{
				Command.TrimStartAndEndInline();
				UE_LOG(LogGaspCapture, Display, TEXT("GaspCapture: running %s (late)"), *Command);
				GEngine->Exec(World, *Command);
			}
		}
		const int32 ShaderJobs = GShaderCompilingManager ? GShaderCompilingManager->GetNumRemainingJobs() : 0;
		const int32 Assets = FAssetCompilingManager::Get().GetNumRemainingAssets();
		if (ShaderJobs > 0 || Assets > 0)
		{
			if (Now - LastProgressLogSeconds > 5.0)
			{
				UE_LOG(LogGaspCapture, Display, TEXT("GaspCapture: waiting for %d shader jobs and %d assets to compile"), ShaderJobs, Assets);
				LastProgressLogSeconds = Now;
			}
			// Restart the settle time once compiling ends; compiling does not count against the timeout.
			StepStartSeconds = Now;
			WarmUpFrames = 0;
			WarmUpSeconds = Now;
			return true;
		}
		if (WarmUpSeconds == 0.0)
		{
			WarmUpSeconds = Now;
		}
		if (WarmUpFrames < MinWarmUpFrames || Now - WarmUpSeconds < MinWarmUpSeconds || (SettleSeconds > 0.f && ((!bLateCommandDone && !LateCommand.IsEmpty()) || Now - LateCommandSeconds < SettleSeconds)))
		{
			return true;
		}
		ScreenshotHandle = UGameViewportClient::OnScreenshotCaptured().AddUObject(this, &UGaspCaptureSubsystem::OnScreenshotCaptured);
		FScreenshotRequest::RequestScreenshot(/*bInShowUI*/ false);
		Step = EStep::WaitForScreenshot;
		StepStartSeconds = Now;
		return true;
	}

	case EStep::WaitForScreenshot:
	default:
		return true;
	}
}

bool UGaspCaptureSubsystem::SetUpCamera(UWorld* World)
{
	APlayerController* PlayerController = World->GetFirstPlayerController();
	if (!PlayerController)
	{
		return false;
	}

	if (bPlayerView)
	{
		// Look through the player's own camera: wait for the pawn, then point its view.
		APawn* Pawn = PlayerController->GetPawn();
		UCameraComponent* PawnCamera = Pawn ? Pawn->FindComponentByClass<UCameraComponent>() : nullptr;
		if (!PawnCamera)
		{
			return false;
		}
		PawnCamera->SetFieldOfView(CameraFOV);
		PawnCamera->SetConstraintAspectRatio(false);
		PlayerController->SetControlRotation(CameraRotation);
		PlayerController->SetViewTarget(Pawn);
		GAreScreenMessagesEnabled = false;
		UE_LOG(LogGaspCapture, Display, TEXT("GaspCapture: through the player's eyes at %s looking %s"),
			*Pawn->GetActorLocation().ToString(), *CameraRotation.ToString());
		return true;
	}

	FActorSpawnParameters Params;
	Params.Name = TEXT("GaspCaptureCamera");
	Params.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
	ACameraActor* NewCamera = World->SpawnActor<ACameraActor>(CameraLocation, CameraRotation, Params);
	if (!NewCamera)
	{
		Finish(false, TEXT("could not spawn the capture camera"));
		return false;
	}
	NewCamera->GetCameraComponent()->SetFieldOfView(CameraFOV);
	NewCamera->GetCameraComponent()->SetConstraintAspectRatio(false);
	Camera = NewCamera;

	if (APawn* Pawn = PlayerController->GetPawn())
	{
		Pawn->SetActorHiddenInGame(true);
	}
	PlayerController->SetViewTarget(NewCamera);
	GAreScreenMessagesEnabled = false;

	UE_LOG(LogGaspCapture, Display, TEXT("GaspCapture: camera at %s looking %s"), *CameraLocation.ToString(), *CameraRotation.ToString());
	return true;
}

void UGaspCaptureSubsystem::OnScreenshotCaptured(int32 InWidth, int32 InHeight, const TArray<FColor>& Pixels)
{
	if (Step != EStep::WaitForScreenshot)
	{
		return;
	}
	UGameViewportClient::OnScreenshotCaptured().Remove(ScreenshotHandle);
	ScreenshotHandle.Reset();

	if (InWidth != GaspCapture::Width || InHeight != GaspCapture::Height)
	{
		Finish(false, FString::Printf(TEXT("screenshot is %dx%d, expected %dx%d (is the window too big for the desktop?)"),
			InWidth, InHeight, GaspCapture::Width, GaspCapture::Height));
		return;
	}
	if (GaspCapture::IsImageBlank(Pixels))
	{
		Finish(false, TEXT("screenshot is black or a single flat colour"));
		return;
	}

	TArray64<uint8> Png;
	FImageUtils::PNGCompressImageArray(InWidth, InHeight, TArrayView64<const FColor>(Pixels.GetData(), Pixels.Num()), Png);
	IFileManager::Get().MakeDirectory(*FPaths::GetPath(OutputPath), /*Tree*/ true);
	if (Png.IsEmpty() || !FFileHelper::SaveArrayToFile(Png, *OutputPath))
	{
		Finish(false, FString::Printf(TEXT("could not write %s"), *OutputPath));
		return;
	}
	Finish(true, OutputPath);
}

void UGaspCaptureSubsystem::Finish(bool bSuccess, const FString& Message)
{
	Step = EStep::Done;
	if (bSuccess)
	{
		UE_LOG(LogGaspCapture, Display, TEXT("GaspCapture: OK %s"), *Message);
	}
	else
	{
		UE_LOG(LogGaspCapture, Error, TEXT("GaspCapture: FAILED: %s"), *Message);
	}
	GLog->Flush();
	FPlatformMisc::RequestExitWithStatus(/*Force*/ false, bSuccess ? 0 : 1);
}
