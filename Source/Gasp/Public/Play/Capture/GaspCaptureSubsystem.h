// Capture harness (backlog S6): puts the game into the state named by -state=<name> and, when -CaptureOut=<path>
// is given, saves one 1280x800 PNG there and quits.
//
// Log lines start with "GaspCapture:". The last one is "GaspCapture: OK <path>" or "GaspCapture: FAILED: <reason>";
// tools/capture.ps1 reads them. Exit status 0 on success, 1 on failure.

#pragma once

#include "CoreMinimal.h"
#include "Containers/Ticker.h"
#include "Subsystems/GameInstanceSubsystem.h"

#include "GaspCaptureSubsystem.generated.h"

class ACameraActor;

UCLASS()
class GASP_API UGaspCaptureSubsystem : public UGameInstanceSubsystem
{
	GENERATED_BODY()

public:
	virtual bool ShouldCreateSubsystem(UObject* Outer) const override;
	virtual void Initialize(FSubsystemCollectionBase& Collection) override;
	virtual void Deinitialize() override;

private:
	enum class EStep : uint8
	{
		WaitForMap,
		WarmUp,
		WaitForScreenshot,
		Done,
	};

	bool Tick(float DeltaTime);
	bool SetUpCamera(UWorld* World);
	void OnScreenshotCaptured(int32 InWidth, int32 InHeight, const TArray<FColor>& Pixels);
	void Finish(bool bSuccess, const FString& Message);

	FName StateName;
	FString MapPath;
	FString OutputPath;
	FVector CameraLocation = FVector::ZeroVector;
	FRotator CameraRotation = FRotator::ZeroRotator;
	float CameraFOV = 90.f;
	bool bPlayerView = false;
	FString LateCommand;
	bool bLateCommandDone = false;
	float SettleSeconds = 0.f;
	double LateCommandSeconds = 0.0;

	EStep Step = EStep::WaitForMap;
	bool bOpenLevelRequested = false;
	int32 WarmUpFrames = 0;
	double WarmUpSeconds = 0.0;
	double StepStartSeconds = 0.0;
	double LastProgressLogSeconds = 0.0;

	TWeakObjectPtr<ACameraActor> Camera;
	FTSTicker::FDelegateHandle TickHandle;
	FDelegateHandle ScreenshotHandle;
};
