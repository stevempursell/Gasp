// The run (backlog F13). See GaspRunSubsystem.h.

#include "Play/Run/GaspRunSubsystem.h"

#include "Engine/World.h"
#include "GameFramework/Character.h"
#include "GameFramework/PlayerController.h"
#include "InputCoreTypes.h"
#include "Kismet/GameplayStatics.h"
#include "Play/Rig/GaspRig.h"
#include "Play/Rig/GaspRigSimComponent.h"

DEFINE_LOG_CATEGORY_STATIC(LogGaspRun, Log, All);

const TCHAR* LexToString(EGaspRunEndReason Reason)
{
	switch (Reason)
	{
	case EGaspRunEndReason::None:    return TEXT("none");
	case EGaspRunEndReason::RigLost: return TEXT("the rig sank past crush depth");
	default:                         return TEXT("?");
	}
}

UGaspRunSubsystem* UGaspRunSubsystem::Get(const UObject* WorldContext)
{
	const UWorld* World = WorldContext ? WorldContext->GetWorld() : nullptr;
	return World ? World->GetSubsystem<UGaspRunSubsystem>() : nullptr;
}

bool UGaspRunSubsystem::DoesSupportWorldType(const EWorldType::Type WorldType) const
{
	return WorldType == EWorldType::Game || WorldType == EWorldType::PIE;
}

TStatId UGaspRunSubsystem::GetStatId() const
{
	RETURN_QUICK_DECLARE_CYCLE_STAT(UGaspRunSubsystem, STATGROUP_Tickables);
}

EGaspDeathOutcome UGaspRunSubsystem::ReportPlayerDied(ACharacter* Player, EGaspDeathCause Cause)
{
	if (HasEnded())
	{
		return EGaspDeathOutcome::None;
	}
	++PlayerDeaths;
	UE_LOG(LogGaspRun, Display, TEXT("Run: the player died of %s (death %d this run). Respawning at the clip point; the run goes on."),
		LexToString(Cause), PlayerDeaths);
	OnPlayerDied.Broadcast(Player, Cause);
	return EGaspDeathOutcome::RespawnAtClip;
}

void UGaspRunSubsystem::EndRun(EGaspRunEndReason Reason, const AGaspRig* Rig)
{
	if (HasEnded() || Reason == EGaspRunEndReason::None)
	{
		return;
	}
	EndReason = Reason;
	const UWorld* World = GetWorld();
	EndedAtSeconds = World ? World->GetRealTimeSeconds() : 0.0;
	if (Rig && Rig->GetRigSim())
	{
		const Gasp::Sim::FRigSim& Sim = Rig->GetRigSim()->GetSim();
		LostAltitude = Sim.GetHull().IsLost() ? Sim.GetHull().GetLostAltitude() : Sim.GetAltitude();
	}
	UE_LOG(LogGaspRun, Display, TEXT("Run: over, because %s (at game %.2f m). Showing the end screen."), LexToString(Reason), LostAltitude);

	if (World)
	{
		for (FConstPlayerControllerIterator It = World->GetPlayerControllerIterator(); It; ++It)
		{
			if (APlayerController* Controller = It->Get())
			{
				Controller->SetIgnoreMoveInput(true);
				Controller->SetIgnoreLookInput(true);
			}
		}
	}
	OnRunEnded.Broadcast(Reason);
}

bool UGaspRunSubsystem::CanRestart() const
{
	const UWorld* World = GetWorld();
	return HasEnded() && World && World->GetRealTimeSeconds() - EndedAtSeconds >= RestartDelaySeconds;
}

FString UGaspRunSubsystem::GetRestartMapPath() const
{
	const UWorld* World = GetWorld();
	return World ? UWorld::RemovePIEPrefix(World->GetOutermost()->GetName()) : FString();
}

void UGaspRunSubsystem::Restart()
{
	UWorld* World = GetWorld();
	if (!World || bRestartRequested)
	{
		return;
	}
	bRestartRequested = true;
	const FString MapPath = GetRestartMapPath();
	UE_LOG(LogGaspRun, Display, TEXT("Run: restarting (reloading %s)."), *MapPath);
	UGameplayStatics::OpenLevel(World, FName(*MapPath));
}

void UGaspRunSubsystem::Tick(float DeltaTime)
{
	if (!CanRestart() || bRestartRequested)
	{
		return;
	}
	const APlayerController* Controller = GetWorld()->GetFirstPlayerController();
	if (Controller && (Controller->WasInputKeyJustPressed(EKeys::Gamepad_FaceButton_Bottom)
		|| Controller->WasInputKeyJustPressed(EKeys::Enter) || Controller->WasInputKeyJustPressed(EKeys::SpaceBar)))
	{
		Restart();
	}
}
