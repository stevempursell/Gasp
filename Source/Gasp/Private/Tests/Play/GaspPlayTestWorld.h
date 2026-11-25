// A headless game world for the Play-lane tests (backlog F5, shared with F6): no renderer, a rig in it, ticked at
// 60 Hz by the test. Include only from test files.

#pragma once

#include "Components/CapsuleComponent.h"
#include "Engine/Engine.h"
#include "Engine/World.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/WorldSettings.h"
#include "HAL/IConsoleManager.h"
#include "Misc/AutomationTest.h"
#include "Play/Player/GaspPlayerCharacter.h"
#include "Play/Rig/GaspRig.h"
#include "Play/Rig/GaspRigMotionSource.h"

#if WITH_DEV_AUTOMATION_TESTS

namespace GaspPlayTest
{
	inline constexpr EAutomationTestFlags PlayTestFlags = EAutomationTestFlags::EditorContext | EAutomationTestFlags::EngineFilter;
	inline constexpr float FrameSeconds = 1.f / 60.f;

	// High in the sky, well away from the world origin, as the rig will be.
	inline const FVector RigStart(0.f, 0.f, 300000.f);

	/** A headless game world with a rig in it. Destroys everything when it goes out of scope. */
	class FPlayWorld
	{
	public:
		FPlayWorld()
		{
			// A capture run may have held the rig; tests always run it.
			HoldVar = IConsoleManager::Get().FindConsoleVariable(TEXT("gasp.Rig.HoldTime"));
			if (HoldVar)
			{
				SavedHold = HoldVar->GetFloat();
				HoldVar->Set(-1.f, ECVF_SetByCode);
			}

			const FName WorldName = MakeUniqueObjectName(nullptr, UWorld::StaticClass(), TEXT("GaspPlayTestWorld"));
			FWorldContext& Context = GEngine->CreateNewWorldContext(EWorldType::Game);
			World = UWorld::CreateWorld(EWorldType::Game, false, WorldName, GetTransientPackage());
			World->AddToRoot();
			Context.SetCurrentWorld(World);
			World->InitializeActorsForPlay(FURL());
			World->GetWorldSettings()->NotifyBeginPlay();
			SavedFrameCounter = GFrameCounter;
		}

		~FPlayWorld()
		{
			World->BeginTearingDown();
			World->EndPlay(EEndPlayReason::Quit);
			GFrameCounter = SavedFrameCounter;
			GEngine->ShutdownWorldNetDriver(World);
			World->DestroyWorld(true);
			World->SetPhysicsScene(nullptr);
			GEngine->DestroyWorldContext(World);
			World->RemoveFromRoot();
			if (HoldVar)
			{
				HoldVar->Set(SavedHold, ECVF_SetByCode);
			}
		}

		/** Spawns the rig with its default scripted motion, after letting a test change the motion first. */
		AGaspRig* SpawnRig(TFunctionRef<void(UGaspScriptedRigMotion&)> Configure)
		{
			AGaspRig* Rig = World->SpawnActorDeferred<AGaspRig>(AGaspRig::StaticClass(), FTransform(RigStart));
			// F5-F7's tests run the scripted motion, not the simulation (F8).
			Rig->bUseSimulation = false;
			if (UGaspScriptedRigMotion* Scripted = Cast<UGaspScriptedRigMotion>(Rig->MotionSource))
			{
				Configure(*Scripted);
			}
			Rig->FinishSpawning(FTransform(RigStart));
			return Rig;
		}

		/** Spawns the rig flying on its simulation, as L_Deck's does (F8): starter pieces placed, at its float altitude. */
		AGaspRig* SpawnSimRig()
		{
			AGaspRig* Rig = World->SpawnActorDeferred<AGaspRig>(AGaspRig::StaticClass(), FTransform(RigStart));
			Rig->bUseSimulation = true;
			Rig->FinishSpawning(FTransform(RigStart));
			return Rig;
		}

		AGaspRig* SpawnRig()
		{
			return SpawnRig([](UGaspScriptedRigMotion&) {});
		}

		/** Spawns the player standing at a deck-local point, facing a deck-local yaw. */
		AGaspPlayerCharacter* SpawnPlayer(AGaspRig* Rig, const FVector& LocalFeet, float LocalYaw = 0.f)
		{
			const float HalfHeight = GetDefault<AGaspPlayerCharacter>()->GetCapsuleComponent()->GetScaledCapsuleHalfHeight();
			const FVector Location = Rig->DeckToWorld(LocalFeet + FVector(0.f, 0.f, HalfHeight + 2.f));
			const FRotator Rotation(0.f, Rig->GetActorRotation().Yaw + LocalYaw, 0.f);
			FActorSpawnParameters Params;
			Params.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
			return World->SpawnActor<AGaspPlayerCharacter>(AGaspPlayerCharacter::StaticClass(), Location, Rotation, Params);
		}

		void Tick()
		{
			World->Tick(LEVELTICK_All, FrameSeconds);
			// Tick functions run once per engine frame number, so step it as the engine would (as the engine's own
			// FTestWorldWrapper does). Put back when the world goes.
			++GFrameCounter;
		}

		UWorld* World = nullptr;

	private:
		IConsoleVariable* HoldVar = nullptr;
		float SavedHold = -1.f;
		uint64 SavedFrameCounter = 0;
	};

	/** The player's feet (bottom of the capsule) in the deck's frame. */
	inline FVector FeetOnDeck(const AGaspRig* Rig, const AGaspPlayerCharacter* Player)
	{
		const float HalfHeight = Player->GetCapsuleComponent()->GetScaledCapsuleHalfHeight();
		return Rig->WorldToDeck(Player->GetActorLocation() - FVector(0.f, 0.f, HalfHeight));
	}

	inline bool IsOnRig(const AGaspRig* Rig, const AGaspPlayerCharacter* Player)
	{
		const UPrimitiveComponent* Base = Cast<UPrimitiveComponent>(Player->GetMovementBaseObject());
		return Player->GetCharacterMovement()->IsMovingOnGround() && Base && Base->GetOwner() == Rig;
	}
}

#endif // WITH_DEV_AUTOMATION_TESTS
