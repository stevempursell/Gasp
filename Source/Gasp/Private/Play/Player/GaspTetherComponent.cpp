// The tether (backlog F5). See GaspTetherComponent.h.

#include "Play/Player/GaspTetherComponent.h"

#include "Components/CapsuleComponent.h"
#include "GameFramework/Character.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "Play/Rig/GaspRig.h"

DEFINE_LOG_CATEGORY_STATIC(LogGaspTether, Log, All);

UGaspTetherComponent::UGaspTetherComponent()
{
	PrimaryComponentTick.bCanEverTick = true;
	PrimaryComponentTick.TickGroup = TG_PrePhysics;
}

ACharacter* UGaspTetherComponent::GetCharacter() const
{
	return Cast<ACharacter>(GetOwner());
}

void UGaspTetherComponent::SetRig(AGaspRig* InRig)
{
	Rig = InRig;
	ACharacter* Character = GetCharacter();
	if (!InRig || !Character)
	{
		return;
	}
	// Everything about the player runs after the rig has moved this frame, on the deck or off it.
	PrimaryComponentTick.AddPrerequisite(InRig, InRig->PrimaryActorTick);
	Character->AddTickPrerequisiteActor(InRig);
	if (UCharacterMovementComponent* Movement = Character->GetCharacterMovement())
	{
		Movement->PrimaryComponentTick.AddPrerequisite(InRig, InRig->PrimaryActorTick);
	}
}

void UGaspTetherComponent::BeginPlay()
{
	Super::BeginPlay();
	if (!Rig.IsValid() && GetOwner())
	{
		SetRig(AGaspRig::FindNearestRig(GetWorld(), GetOwner()->GetActorLocation()));
	}
}

void UGaspTetherComponent::StartReel()
{
	ACharacter* Character = GetCharacter();
	AGaspRig* RigActor = Rig.Get();
	if (!Character || !RigActor || bReeling)
	{
		return;
	}

	const float HalfHeight = Character->GetCapsuleComponent()->GetScaledCapsuleHalfHeight();
	const FVector Start = RigActor->WorldToDeck(Character->GetActorLocation());

	// Out past the nearest deck edge (or straight up if already outside it), up to the clearance height, across to
	// above the clip point, then down onto the deck.
	const float HalfL = AGaspRig::DeckLength * 0.5f + OutboardMargin;
	const float HalfW = AGaspRig::DeckWidth * 0.5f + OutboardMargin;
	FVector Edge = Start;
	if (FMath::Abs(Start.X) < HalfL && FMath::Abs(Start.Y) < HalfW)
	{
		// Under the deck: push out across whichever edge is closer.
		if (HalfL - FMath::Abs(Start.X) < HalfW - FMath::Abs(Start.Y))
		{
			Edge.X = Start.X >= 0.f ? HalfL : -HalfL;
		}
		else
		{
			Edge.Y = Start.Y >= 0.f ? HalfW : -HalfW;
		}
	}
	const float TravelZ = ClearanceHeight + HalfHeight;
	const FVector Clip = RigActor->ClipPointLocal;

	Waypoints.Reset();
	if (Start.Z < TravelZ)
	{
		Waypoints.Add(FVector(Edge.X, Edge.Y, FMath::Min(Start.Z, TravelZ)));
		Waypoints.Add(FVector(Edge.X, Edge.Y, TravelZ));
	}
	Waypoints.Add(FVector(Clip.X, Clip.Y, TravelZ));
	Waypoints.Add(FVector(Clip.X, Clip.Y, Clip.Z + HalfHeight + 2.f));
	NextWaypoint = 0;
	ReelLocal = Start;
	ReelSeconds = 0.f;
	bReeling = true;
	++ReelCount;

	UCharacterMovementComponent* Movement = Character->GetCharacterMovement();
	Movement->StopMovementImmediately();
	Movement->SetMovementMode(MOVE_None);
	Character->SetActorEnableCollision(false);

	UE_LOG(LogGaspTether, Log, TEXT("Tether: reeling in from deck-local %s"), *Start.ToCompactString());
}

void UGaspTetherComponent::FinishReel()
{
	ACharacter* Character = GetCharacter();
	AGaspRig* RigActor = Rig.Get();
	bReeling = false;
	FallSeconds = 0.f;
	if (!Character)
	{
		return;
	}
	Character->SetActorEnableCollision(true);
	UCharacterMovementComponent* Movement = Character->GetCharacterMovement();
	// Set down standing on the deck, still relative to it: walking finds the floor and takes the deck as its base at
	// once, so the player rides it from this frame with nothing to land or slide.
	Movement->Velocity = FVector::ZeroVector;
	Movement->SetMovementMode(MOVE_Walking);
	if (!Movement->IsMovingOnGround() && RigActor)
	{
		// No floor under the clip point (should not happen): fall onto the deck moving with it.
		Movement->SetMovementMode(MOVE_Falling);
		Movement->Velocity = RigActor->GetPointVelocity(Character->GetActorLocation());
	}
	UE_LOG(LogGaspTether, Log, TEXT("Tether: back on deck after %.2f s of reeling"), ReelSeconds);
}

void UGaspTetherComponent::TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction)
{
	Super::TickComponent(DeltaTime, TickType, ThisTickFunction);

	ACharacter* Character = GetCharacter();
	AGaspRig* RigActor = Rig.Get();
	if (!Character || !RigActor || DeltaTime <= 0.f)
	{
		return;
	}

	if (!bReeling)
	{
		const UCharacterMovementComponent* Movement = Character->GetCharacterMovement();
		if (Movement && Movement->IsFalling())
		{
			FallSeconds += DeltaTime;
			const FVector Local = RigActor->WorldToDeck(Character->GetActorLocation());
			const float FeetZ = Local.Z - Character->GetCapsuleComponent()->GetScaledCapsuleHalfHeight();
			if (FeetZ < -TriggerDepth || FallSeconds > MaxFallSeconds)
			{
				StartReel();
			}
		}
		else
		{
			FallSeconds = 0.f;
		}
		return;
	}

	// Reeling: move along the path in the deck's frame, then place the player in the world where that is now.
	ReelSeconds += DeltaTime;

	// The body stays upright in the world, so the last point is straight above the clip in world terms (not along
	// the tilted deck's up), or the feet would land beside the clip on a tilted deck. It moves as the deck tilts.
	if (Waypoints.Num() > 0)
	{
		const float HalfHeight = Character->GetCapsuleComponent()->GetScaledCapsuleHalfHeight();
		Waypoints.Last() = RigActor->WorldToDeck(RigActor->GetClipPointWorld() + FVector(0.f, 0.f, HalfHeight + 2.f));
	}

	const float Speed = ReelSpeed * (ReelRampSeconds > 0.f ? FMath::Min(1.f, ReelSeconds / ReelRampSeconds) : 1.f);
	float Budget = Speed * DeltaTime;
	while (Budget > 0.f && NextWaypoint < Waypoints.Num())
	{
		const FVector ToNext = Waypoints[NextWaypoint] - ReelLocal;
		const float Dist = ToNext.Size();
		if (Dist <= Budget)
		{
			ReelLocal = Waypoints[NextWaypoint];
			Budget -= Dist;
			++NextWaypoint;
		}
		else
		{
			ReelLocal += ToNext / Dist * Budget;
			Budget = 0.f;
		}
	}
	Character->SetActorLocation(RigActor->DeckToWorld(ReelLocal), false, nullptr, ETeleportType::TeleportPhysics);
	if (NextWaypoint >= Waypoints.Num())
	{
		FinishReel();
	}
}
