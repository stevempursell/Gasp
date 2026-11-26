// The player's suit vitals (backlog F6). See GaspVitalsComponent.h.

#include "Play/Vitals/GaspVitalsComponent.h"

#include "Components/CapsuleComponent.h"
#include "GameFramework/Character.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "Play/Helm/GaspHelmComponent.h"
#include "Play/Player/GaspTetherComponent.h"
#include "Play/Run/GaspRunSubsystem.h"
#include "Play/Rig/GaspRig.h"
#include "Play/Vitals/GaspVitalsTuning.h"
#include "Sim/GaspAtmosphere.h"
#include "Sim/GaspBuoyancyTuning.h"
#include "Sim/GaspWorldAltitude.h"

DEFINE_LOG_CATEGORY_STATIC(LogGaspVitals, Log, All);

UGaspVitalsComponent::UGaspVitalsComponent()
{
	PrimaryComponentTick.bCanEverTick = true;
	// After the character has moved this frame, so the activity is this frame's.
	PrimaryComponentTick.TickGroup = TG_PostPhysics;
}

void UGaspVitalsComponent::BeginPlay()
{
	Super::BeginPlay();
	Vitals.Reset();
	if (const ACharacter* Character = GetCharacter())
	{
		BaseWalkSpeed = Character->GetCharacterMovement()->MaxWalkSpeed;
		BaseCrouchSpeed = Character->GetCharacterMovement()->MaxWalkSpeedCrouched;
	}
}

ACharacter* UGaspVitalsComponent::GetCharacter() const
{
	return Cast<ACharacter>(GetOwner());
}

AGaspRig* UGaspVitalsComponent::FindRig() const
{
	if (const UGaspTetherComponent* Tether = GetOwner() ? GetOwner()->FindComponentByClass<UGaspTetherComponent>() : nullptr)
	{
		if (AGaspRig* Rig = Tether->GetRig())
		{
			return Rig;
		}
	}
	return GetOwner() ? AGaspRig::FindNearestRig(GetWorld(), GetOwner()->GetActorLocation()) : nullptr;
}

EGaspActivity UGaspVitalsComponent::ClassifyActivity(const ACharacter& Character)
{
	const UCharacterMovementComponent* Movement = Character.GetCharacterMovement();
	if (!Movement)
	{
		return EGaspActivity::Rest;
	}
	// F9: sitting at the helm is resting.
	if (const UGaspHelmComponent* Helm = Character.FindComponentByClass<UGaspHelmComponent>(); Helm && Helm->IsSeated())
	{
		return EGaspActivity::Rest;
	}
	if (!Movement->IsMovingOnGround())
	{
		return EGaspActivity::Airborne;
	}
	// On the ground the movement component's velocity is relative to its base (the deck), not the world.
	return Movement->Velocity.Size2D() > GaspVitalsTuning::MovingSpeedThreshold ? EGaspActivity::Moving : EGaspActivity::Rest;
}

FGaspAmbient UGaspVitalsComponent::SampleAmbientAt(double WorldZ)
{
	// F8's one mapping: world Z -> game altitude -> model altitude.
	const double ModelAltitude = Gasp::Sim::WorldAltitude::ModelAltitudeFromWorldZ(WorldZ);
	const Gasp::Sim::FAtmosphereSample Air = Gasp::Sim::FAtmosphereModel::Get().Sample(ModelAltitude);
	FGaspAmbient Result;
	Result.Temperature = Air.Temperature;
	Result.Pressure = Air.Pressure;
	Result.ModelAltitude = ModelAltitude;
	Result.bClamped = Air.bClamped;
	return Result;
}

void UGaspVitalsComponent::TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction)
{
	Super::TickComponent(DeltaTime, TickType, ThisTickFunction);

	// F13: once the run is over the suit stops; the end screen is up.
	UGaspRunSubsystem* Run = UGaspRunSubsystem::Get(this);
	if (Run && Run->HasEnded())
	{
		return;
	}

	ACharacter* Character = GetCharacter();
	Activity = Character ? ClassifyActivity(*Character) : EGaspActivity::Rest;
	if (AmbientOverride.IsSet())
	{
		Ambient = AmbientOverride.GetValue();
	}
	else
	{
		const AActor* AltitudeSource = FindRig();
		if (!AltitudeSource)
		{
			AltitudeSource = GetOwner();
		}
		Ambient = SampleAmbientAt(AltitudeSource ? AltitudeSource->GetActorLocation().Z : 0.0);
	}

	Vitals.Advance(DeltaTime, Activity, Ambient);

	if (Vitals.IsDead())
	{
		LastDeathCause = Vitals.DeathCause;
		++DeathCount;
		UE_LOG(LogGaspVitals, Display, TEXT("Vitals: the player died of %s (death %d)."), LexToString(LastDeathCause), DeathCount);
		// F13: every death goes through the run, which says what happens next (today: respawn at the clip).
		const EGaspDeathOutcome Outcome = Run ? Run->ReportPlayerDied(Character, LastDeathCause) : EGaspDeathOutcome::RespawnAtClip;
		if (Outcome == EGaspDeathOutcome::RespawnAtClip)
		{
			Respawn();
		}
	}
	ApplySpeedFactor();
}

void UGaspVitalsComponent::ApplySpeedFactor()
{
	ACharacter* Character = GetCharacter();
	const double Factor = Vitals.GetSpeedFactor();
	if (!Character || BaseWalkSpeed <= 0.f || Factor == AppliedSpeedFactor)
	{
		return;
	}
	Character->GetCharacterMovement()->MaxWalkSpeed = BaseWalkSpeed * Factor;
	Character->GetCharacterMovement()->MaxWalkSpeedCrouched = BaseCrouchSpeed * Factor;
	AppliedSpeedFactor = Factor;
}

void UGaspVitalsComponent::Respawn()
{
	Vitals.Reset();
	ACharacter* Character = GetCharacter();
	AGaspRig* Rig = FindRig();
	if (!Character || !Rig)
	{
		return;
	}
	// Stand on the clip point: above it along world up, as the character stays upright on a tilted deck.
	const float HalfHeight = Character->GetCapsuleComponent()->GetScaledCapsuleHalfHeight();
	const FVector Location = Rig->GetClipPointWorld() + FVector::UpVector * (HalfHeight + 2.f);
	Character->SetActorLocation(Location, false, nullptr, ETeleportType::TeleportPhysics);
	UCharacterMovementComponent* Movement = Character->GetCharacterMovement();
	// Fall the last two centimetres onto the deck, moving with it.
	Movement->SetMovementMode(MOVE_Falling);
	Movement->Velocity = Rig->GetPointVelocity(Location);
}
