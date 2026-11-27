// Building on the rig (backlog F7): the player's build tool. See GaspBuildToolComponent.h.

#include "Play/Build/GaspBuildToolComponent.h"

#include "Camera/CameraComponent.h"
#include "Components/CapsuleComponent.h"
#include "Engine/World.h"
#include "GameFramework/Character.h"
#include "GameFramework/Controller.h"
#include "HAL/IConsoleManager.h"
#include "Play/Build/GaspBuildPiece.h"
#include "Play/Build/GaspPieceInfo.h"
#include "Play/Build/GaspRigBuildComponent.h"
#include "Play/Player/GaspPlayerCharacter.h"
#include "Play/Player/GaspTetherComponent.h"
#include "Play/Rig/GaspRig.h"

namespace
{
	TAutoConsoleVariable<int32> CVarGaspBuildDemo(
		TEXT("gasp.Build.Demo"),
		0,
		TEXT("1 lays out a few build pieces in front of the player start and holds the build wheel open (the capture's build state). F18: 2 lays them out with hydrogen in the tank and a second tank on the scoop's pipe, stands the player among them and aims at the valve; 3 does the same with the scoops running and aims at the pipe they fill."),
		ECVF_Default);
}

UGaspBuildToolComponent::UGaspBuildToolComponent()
{
	PrimaryComponentTick.bCanEverTick = true;
	PrimaryComponentTick.bStartWithTickEnabled = true;
	// After the rig and the player have moved this frame, so the ghost sits where the crosshair is now.
	PrimaryComponentTick.TickGroup = TG_PostPhysics;
}

const FGaspPieceDef* UGaspBuildToolComponent::GetSelectedDef() const
{
	const TArray<FGaspPieceDef>& Pieces = GaspBuild::GetPieces();
	return Pieces.IsValidIndex(Selected) ? &Pieces[Selected] : nullptr;
}

AGaspRig* UGaspBuildToolComponent::GetRig() const
{
	const AGaspPlayerCharacter* Player = Cast<AGaspPlayerCharacter>(GetOwner());
	if (Player && Player->GetTether() && Player->GetTether()->GetRig())
	{
		return Player->GetTether()->GetRig();
	}
	return GetOwner() ? AGaspRig::FindNearestRig(GetWorld(), GetOwner()->GetActorLocation()) : nullptr;
}

UGaspRigBuildComponent* UGaspBuildToolComponent::GetRigBuild() const
{
	const AGaspRig* Rig = GetRig();
	return Rig ? Rig->GetBuild() : nullptr;
}

// --- Actions (gamepad, keyboard and mouse) ----------------------------------------------------------------------------

void UGaspBuildToolComponent::WheelPressed()
{
	bWheelOpen = true;
	Highlight = INDEX_NONE;
	WheelPointer = FVector2D::ZeroVector;
}

void UGaspBuildToolComponent::WheelStick(const FVector2D& Stick)
{
	if (!bWheelOpen)
	{
		return;
	}
	const int32 Slice = GaspBuild::WheelSliceForStick(Stick, GaspBuild::GetPieces().Num());
	if (Slice != INDEX_NONE)
	{
		Highlight = Slice;
	}
}

void UGaspBuildToolComponent::WheelMouse(const FVector2D& Delta)
{
	if (!bWheelOpen)
	{
		return;
	}
	// The pointer stays on the wheel's rim at most, so turning back toward another piece answers at once.
	WheelPointer += Delta / WheelMouseRadius;
	if (WheelPointer.Size() > 1.0)
	{
		WheelPointer = WheelPointer.GetSafeNormal();
	}
	WheelStick(WheelPointer);
}

void UGaspBuildToolComponent::WheelStep(int32 Direction)
{
	const int32 Count = GaspBuild::GetPieces().Num();
	if (!bWheelOpen || Count <= 0 || Direction == 0)
	{
		return;
	}
	const int32 From = Highlight != INDEX_NONE ? Highlight : Selected;
	Highlight = ((From + (Direction > 0 ? 1 : -1)) % Count + Count) % Count;
	// The mouse pointer starts again from the middle, so a small move doesn't undo the step.
	WheelPointer = FVector2D::ZeroVector;
}

void UGaspBuildToolComponent::PickPiece(int32 Index)
{
	if (!GaspBuild::GetPieces().IsValidIndex(Index))
	{
		return;
	}
	Selected = Index;
	bWheelOpen = false;
	Highlight = INDEX_NONE;
	bBuilding = true;
	UpdateAim();
}

void UGaspBuildToolComponent::WheelReleased()
{
	if (!bWheelOpen)
	{
		return;
	}
	bWheelOpen = false;
	if (Highlight != INDEX_NONE)
	{
		Selected = Highlight;
	}
	Highlight = INDEX_NONE;
	// Letting go of the wheel always takes the tool out, on the picked piece or the last one.
	bBuilding = true;
	UpdateAim();
}

void UGaspBuildToolComponent::RotateLeft()
{
	if (bBuilding)
	{
		Turns = GaspBuild::NormaliseTurns(Turns - 1);
		UpdateAim();
	}
}

void UGaspBuildToolComponent::RotateRight()
{
	if (bBuilding)
	{
		Turns = GaspBuild::NormaliseTurns(Turns + 1);
		UpdateAim();
	}
}

void UGaspBuildToolComponent::Place()
{
	LastPlaced.Reset();
	if (!bBuilding || bWheelOpen)
	{
		return;
	}
	UpdateAim();
	UGaspRigBuildComponent* Build = GetRigBuild();
	if (!Build || !bHasGhost || GhostCheck != EGaspBuildCheck::Ok)
	{
		return;
	}
	const TArray<FBox> Blockers = GetPlayerBlockers();
	LastPlaced = Build->Place(Ghost, Blockers);
	UpdateAim();
}

void UGaspBuildToolComponent::Remove()
{
	bLastRemoveWorked = false;
	if (!bBuilding || bWheelOpen)
	{
		return;
	}
	UpdateAim();
	UGaspRigBuildComponent* Build = GetRigBuild();
	if (Build && Target.IsValid())
	{
		bLastRemoveWorked = Build->Remove(Target.Get());
	}
	UpdateAim();
}

void UGaspBuildToolComponent::PutAway()
{
	bBuilding = false;
	bWheelOpen = false;
	Highlight = INDEX_NONE;
	bHasGhost = false;
	Target.Reset();
	DestroyGhost();
}

AGaspBuildPiece* UGaspBuildToolComponent::FindValveInReach(bool* bOutOpen) const
{
	const AGaspRig* Rig = GetRig();
	UGaspRigBuildComponent* Build = GetRigBuild();
	if (!Rig || !Build)
	{
		return nullptr;
	}
	FVector Eye, Direction;
	GetView(Eye, Direction);
	const FTransform Deck = Rig->GetDeckTransform();
	AGaspBuildPiece* Piece = Build->FindPieceAlongRay(Deck.InverseTransformPosition(Eye), Deck.InverseTransformVector(Direction), GaspBuild::ValveReach);
	const FGaspPlacedPiece* Placed = Build->FindPlaced(Piece);
	if (!Placed || Placed->ValveId == 0)
	{
		return nullptr;
	}
	if (bOutOpen)
	{
		*bOutOpen = Placed->bValveOpen;
	}
	return Piece;
}

AGaspBuildPiece* UGaspBuildToolComponent::FindPieceInReach() const
{
	const AGaspRig* Rig = GetRig();
	UGaspRigBuildComponent* Build = GetRigBuild();
	if (!Rig || !Build)
	{
		return nullptr;
	}
	FVector Eye, Direction;
	GetView(Eye, Direction);
	const FTransform Deck = Rig->GetDeckTransform();
	return Build->FindPieceAlongRay(Deck.InverseTransformPosition(Eye), Deck.InverseTransformVector(Direction), GaspBuild::ValveReach);
}

bool UGaspBuildToolComponent::UsePieceInReach()
{
	AGaspBuildPiece* Piece = FindPieceInReach();
	UGaspRigBuildComponent* Build = GetRigBuild();
	return Piece && Build && GaspPieceInfo::Use(*Build, Piece);
}

bool UGaspBuildToolComponent::UseValveInReach()
{
	bool bOpen = false;
	AGaspBuildPiece* Piece = FindValveInReach(&bOpen);
	UGaspRigBuildComponent* Build = GetRigBuild();
	return Piece && Build && Build->SetValveOpen(Piece, !bOpen);
}

// --- Aim ---------------------------------------------------------------------------------------------------------

void UGaspBuildToolComponent::GetView(FVector& OutLocation, FVector& OutDirection) const
{
	const AActor* Owner = GetOwner();
	const UCameraComponent* Camera = Owner ? Owner->FindComponentByClass<UCameraComponent>() : nullptr;
	OutLocation = Camera ? Camera->GetComponentLocation() : (Owner ? Owner->GetActorLocation() : FVector::ZeroVector);

	const AGaspRig* Rig = GetRig();
	if (AimDeckPoint.IsSet() && Rig)
	{
		OutDirection = (Rig->DeckToWorld(AimDeckPoint.GetValue()) - OutLocation).GetSafeNormal();
		return;
	}
	// The crosshair: the control rotation leaned by the view's share of the deck's tilt, as the camera draws it.
	const APawn* Pawn = Cast<APawn>(Owner);
	const FRotator View = Pawn && Pawn->GetController() ? Pawn->GetController()->GetControlRotation() : (Owner ? Owner->GetActorRotation() : FRotator::ZeroRotator);
	FQuat Tilt = FQuat::Identity;
	if (const AGaspPlayerCharacter* Player = Cast<AGaspPlayerCharacter>(Owner))
	{
		Tilt = Player->GetViewTilt();
	}
	OutDirection = (Tilt * View.Quaternion()).GetForwardVector();
}

void UGaspBuildToolComponent::AimAtWorld(const FVector& WorldPoint)
{
	if (const AGaspRig* Rig = GetRig())
	{
		AimDeckPoint = Rig->WorldToDeck(WorldPoint);
	}
}

TArray<FBox> UGaspBuildToolComponent::GetPlayerBlockers() const
{
	TArray<FBox> Boxes;
	const ACharacter* Character = Cast<ACharacter>(GetOwner());
	const AGaspRig* Rig = GetRig();
	if (Character && Rig)
	{
		const UCapsuleComponent* Capsule = Character->GetCapsuleComponent();
		const float Radius = Capsule->GetScaledCapsuleRadius();
		const float HalfHeight = Capsule->GetScaledCapsuleHalfHeight();
		const FVector Feet = Rig->WorldToDeck(Character->GetActorLocation() - FVector(0.f, 0.f, HalfHeight));
		Boxes.Add(FBox(Feet + FVector(-Radius, -Radius, 0.f), Feet + FVector(Radius, Radius, 2.f * HalfHeight)));
	}
	return Boxes;
}

void UGaspBuildToolComponent::UpdateAim()
{
	bHasGhost = false;
	Target.Reset();
	const AGaspRig* Rig = GetRig();
	const UGaspRigBuildComponent* Build = Rig ? Rig->GetBuild() : nullptr;
	const FGaspPieceDef* Def = GetSelectedDef();
	if (!bBuilding || !Build || !Def)
	{
		UpdateGhostActor();
		return;
	}

	FVector Eye, Direction;
	GetView(Eye, Direction);
	const FTransform Deck = Rig->GetDeckTransform();
	const FVector Origin = Deck.InverseTransformPosition(Eye);
	const FVector Ray = Deck.InverseTransformVector(Direction).GetSafeNormal();

	// The piece to remove: the nearest one the crosshair touches.
	Target = Build->FindPieceAlongRay(Origin, Ray, GaspBuild::Reach);

	// The ghost: where the crosshair meets the floor plane, in reach.
	if (Ray.Z < -1e-3)
	{
		const double Distance = -Origin.Z / Ray.Z;
		if (Distance >= 0.0 && Distance <= GaspBuild::Reach)
		{
			const FVector FloorPoint = Origin + Ray * Distance;
			Ghost = Build->SnapPlacement(Def->Id, FloorPoint, Turns);
			GhostCheck = Build->CheckPlacement(Ghost, GetPlayerBlockers());
			bHasGhost = true;
		}
	}
	UpdateGhostActor();
}

void UGaspBuildToolComponent::UpdateGhostActor()
{
	AGaspRig* Rig = GetRig();
	if (!bHasGhost || !Rig || !GetWorld())
	{
		if (AGaspBuildPiece* Existing = GhostActor.Get())
		{
			Existing->SetActorHiddenInGame(true);
		}
		return;
	}
	const FGaspPieceDef* Def = GaspBuild::FindPiece(Ghost.PieceId);
	if (!Def)
	{
		return;
	}
	if (GhostActor.IsValid() && GhostActor->GetPieceId() != Ghost.PieceId)
	{
		DestroyGhost();
	}
	if (!GhostActor.IsValid())
	{
		FActorSpawnParameters Params;
		Params.Owner = GetOwner();
		Params.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
		AGaspBuildPiece* Spawned = GetWorld()->SpawnActor<AGaspBuildPiece>(AGaspBuildPiece::StaticClass(), Rig->GetDeckTransform(), Params);
		if (!Spawned)
		{
			return;
		}
		Spawned->Build(*Def, true);
		Spawned->AttachToComponent(Rig->GetRootComponent(), FAttachmentTransformRules::SnapToTargetNotIncludingScale);
		GhostActor = Spawned;
	}
	AGaspBuildPiece* Actor = GhostActor.Get();
	Actor->SetActorHiddenInGame(false);
	Actor->SetPlacement(Ghost);
	Actor->SetActorRelativeTransform(FTransform(FRotator(0.f, GaspBuild::TurnsToYaw(Ghost.Turns), 0.f), Ghost.Centre));
	Actor->SetGhostValid(GhostCheck == EGaspBuildCheck::Ok);
}

void UGaspBuildToolComponent::DestroyGhost()
{
	if (AGaspBuildPiece* Existing = GhostActor.Get())
	{
		Existing->Destroy();
	}
	GhostActor.Reset();
}

void UGaspBuildToolComponent::TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction)
{
	Super::TickComponent(DeltaTime, TickType, ThisTickFunction);
	if (!bDemoDone && CVarGaspBuildDemo.GetValueOnGameThread() != 0 && GetRigBuild())
	{
		RunDemo();
	}
	if (bBuilding)
	{
		UpdateAim();
	}
}

void UGaspBuildToolComponent::EndPlay(const EEndPlayReason::Type EndPlayReason)
{
	DestroyGhost();
	Super::EndPlay(EndPlayReason);
}

void UGaspBuildToolComponent::RunDemo()
{
	bDemoDone = true;
	UGaspRigBuildComponent* Build = GetRigBuild();
	if (!Build)
	{
		return;
	}
	// Across the view from the player start: a tank, a valve and a pipe running to port, and a scoop with a stub of pipe.
	auto Put = [Build](const TCHAR* Id, double X, double Y, int32 InTurns)
	{
		FGaspPlacement Placement;
		Placement.PieceId = Id;
		Placement.Centre = FVector(X, Y, 0.0);
		Placement.Turns = InTurns;
		Build->Place(Placement);
	};
	Put(TEXT("Tank"), -125.0, 175.0, 1);
	Put(TEXT("Valve"), -125.0, 75.0, 1);
	Put(TEXT("PipeStraight"), -125.0, 25.0, 1);
	Put(TEXT("Scoop"), 25.0, -175.0, 0);
	Put(TEXT("PipeStraight"), -75.0, -175.0, 0);

	// F18: the prompt captures. Hydrogen in the first tank, a second tank for the scoop to fill, and the player standing
	// between the two runs, looking at the valve (2) or at the scoop's pipe with the scoops running (3).
	const int32 Mode = CVarGaspBuildDemo.GetValueOnGameThread();
	if (Mode == 2 || Mode == 3)
	{
		Put(TEXT("Tank"), -175.0, -175.0, 0);
		for (const FGaspPlacedPiece* Tank : Build->GetPlacedOfKind(EGaspPieceKind::Tank))
		{
			Build->GetSim().FillPiece(Tank->FluidPieces[0], Gasp::Sim::EGasSpecies::H2, 5.0e5, 300.0);
			break; // the first tank only
		}
		Build->GetSim().SetScoopsRunning(Mode == 3);
		ACharacter* Character = Cast<ACharacter>(GetOwner());
		AGaspRig* Rig = GetRig();
		if (Character && Rig)
		{
			const float HalfHeight = Character->GetCapsuleComponent()->GetScaledCapsuleHalfHeight();
			Character->SetActorLocation(Rig->DeckToWorld(FVector(-75.0, -20.0, 0.0)) + FVector(0.0, 0.0, HalfHeight + 2.0), false, nullptr, ETeleportType::TeleportPhysics);
			const FVector LookAt = Rig->DeckToWorld(Mode == 2 ? FVector(-125.0, 75.0, GaspBuild::PortHeight) : FVector(-75.0, -175.0, GaspBuild::PortHeight));
			const AGaspPlayerCharacter* Player = Cast<AGaspPlayerCharacter>(Character);
			const FVector Eye = Player && Player->GetCamera() ? Player->GetCamera()->GetComponentLocation() : Character->GetPawnViewLocation();
			if (AController* Controller = Character->GetController())
			{
				Controller->SetControlRotation((LookAt - Eye).Rotation());
			}
		}
		UE_LOG(LogTemp, Display, TEXT("gasp.Build.Demo %d: %d pieces placed, aiming at the %s"), Mode, Build->GetPieceCount(), Mode == 2 ? TEXT("valve") : TEXT("scoop's pipe"));
		return;
	}

	// Pick the tee on the wheel, aim just off the free pipe end, then hold the wheel open on the tee.
	const int32 Tee = GaspBuild::FindPieceIndex(TEXT("PipeTee"));
	const int32 Count = GaspBuild::GetPieces().Num();
	WheelPressed();
	WheelStick(GaspBuild::WheelStickForSlice(Tee, Count));
	WheelReleased();
	if (AGaspRig* Rig = GetRig())
	{
		AimAtWorld(Rig->DeckToWorld(FVector(-130.0, -15.0, 0.0)));
	}
	WheelPressed();
	WheelStick(GaspBuild::WheelStickForSlice(Tee, Count));
	UpdateAim();
	UE_LOG(LogTemp, Display, TEXT("gasp.Build.Demo: %d pieces placed, ghost %s at %s (%s)"),
		Build->GetPieceCount(), *Ghost.PieceId.ToString(), *Ghost.Centre.ToString(), LexToString(GhostCheck));
}
