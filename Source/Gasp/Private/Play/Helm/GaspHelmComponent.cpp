// Flying the rig from the helm (backlog F9). See GaspHelmComponent.h.

#include "Play/Helm/GaspHelmComponent.h"

#include "Camera/CameraComponent.h"
#include "HAL/IConsoleManager.h"
#include "Components/CapsuleComponent.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/Controller.h"
#include "Play/Build/GaspBuildToolComponent.h"
#include "Play/Helm/GaspHelm.h"
#include "Play/Player/GaspPlayerCharacter.h"
#include "Play/Rig/GaspRig.h"
#include "Play/Rig/GaspRigSimComponent.h"
#include "Play/Tow/GaspTowComponent.h"
#include "Sim/GaspAltitudeHold.h"
#include "Sim/GaspAtmosphere.h"
#include "Sim/GaspEngineTuning.h"
#include "Sim/GaspRigSim.h"

DEFINE_LOG_CATEGORY_STATIC(LogGaspHelm, Log, All);

namespace
{
	TAutoConsoleVariable<int32> CVarGaspHelmSit(
		TEXT("gasp.Helm.Sit"),
		0,
		TEXT("1 sits the player at the nearest rig's helm as the game starts; 2 also turns altitude hold on (the helm capture)."),
		ECVF_Default);

	TAutoConsoleVariable<FString> CVarGaspHelmView(
		TEXT("gasp.Helm.View"),
		TEXT(""),
		TEXT("<pitch>,<yaw>: the outside camera's view on sitting down, degrees (yaw from the rig's heading). Empty (the default): from behind the stern's port quarter."),
		ECVF_Default);
}

UGaspHelmComponent::UGaspHelmComponent()
{
	PrimaryComponentTick.bCanEverTick = true;
	// After the rig has moved this frame (it ticks before physics), so the seat and camera follow it exactly.
	PrimaryComponentTick.TickGroup = TG_PostPhysics;
}

AGaspRig* UGaspHelmComponent::GetRig() const
{
	return Helm.IsValid() ? Helm->GetRig() : nullptr;
}

Gasp::Sim::FRigSim* UGaspHelmComponent::GetSim() const
{
	const AGaspRig* Rig = GetRig();
	UGaspRigSimComponent* RigSim = Rig ? Rig->GetRigSim() : nullptr;
	return RigSim ? &RigSim->GetSim() : nullptr;
}

bool UGaspHelmComponent::SitAtHelmInReach()
{
	const AGaspPlayerCharacter* Character = Cast<AGaspPlayerCharacter>(GetOwner());
	if (!Character || IsSeated())
	{
		return false;
	}
	const FVector Eye = Character->GetCamera()->GetComponentLocation();
	const FVector Forward = (Character->GetController() ? Character->GetController()->GetControlRotation() : Character->GetActorRotation()).Vector();
	return Sit(AGaspHelm::FindInReach(GetWorld(), Eye, Forward));
}

bool UGaspHelmComponent::Sit(AGaspHelm* InHelm)
{
	AGaspPlayerCharacter* Character = Cast<AGaspPlayerCharacter>(GetOwner());
	if (!Character || !InHelm || IsSeated())
	{
		return false;
	}
	Helm = InHelm;
	if (UGaspBuildToolComponent* Tool = Character->GetBuildTool())
	{
		Tool->PutAway();
	}

	// Seated: no walking, no bumping, placed on the seat every frame (as the tether places a reeling player).
	UCharacterMovementComponent* Movement = Character->GetCharacterMovement();
	Movement->StopMovementImmediately();
	Movement->SetMovementMode(MOVE_None);
	Character->SetActorEnableCollision(false);
	PlaceOnSeat();

	// The outside camera, looking at the rig from behind its stern quarter.
	AController* Controller = Character->GetController();
	SavedControlRotation = Controller ? Controller->GetControlRotation() : Character->GetActorRotation();
	if (Controller)
	{
		const float RigYaw = GetRig() ? GetRig()->GetActorRotation().Yaw : 0.f;
		float OrbitPitch = GaspHelmTuning::StartOrbitPitch;
		float OrbitYaw = GaspHelmTuning::StartOrbitYaw;
		// F10: a capture may ask for another starting view.
		TArray<FString> View;
		CVarGaspHelmView.GetValueOnGameThread().ParseIntoArray(View, TEXT(","));
		if (View.Num() == 2)
		{
			OrbitPitch = FMath::Clamp(FCString::Atof(*View[0]), GaspHelmTuning::OrbitPitchMin, GaspHelmTuning::OrbitPitchMax);
			OrbitYaw = FCString::Atof(*View[1]);
		}
		Controller->SetControlRotation(FRotator(OrbitPitch, RigYaw + OrbitYaw, 0.f));
	}
	ZoomLevel = GaspHelmTuning::DefaultZoom;
	Character->GetCamera()->SetActive(false);
	if (RigCamera)
	{
		RigCamera->SetActive(true);
	}
	UpdateRigCamera();
	if (AGaspRig* Rig = GetRig())
	{
		Rig->SetEnvelopeShown(true);
	}
	Character->SetHelmControls(true);
	UE_LOG(LogGaspHelm, Display, TEXT("Helm: seated at %s."), *InHelm->GetName());
	return true;
}

void UGaspHelmComponent::Stand()
{
	AGaspPlayerCharacter* Character = Cast<AGaspPlayerCharacter>(GetOwner());
	AGaspHelm* Seat = Helm.Get();
	if (!Character || !Seat)
	{
		Helm.Reset();
		return;
	}
	// Let go of everything held: the burner and vent shut, the hold (if on) takes its controls back.
	SetReactorInput(0.f);
	SetBurnerInput(0.f);
	SetVentInput(0.f);
	SetBallastInput(false);
	SetTargetInput(0.f);
	SetReelInput(false);
	SetEngineTurnInput(0.f);
	ApplyControls(0.f);
	if (AGaspRig* Rig = GetRig())
	{
		Rig->SetEnvelopeShown(false);
	}
	Helm.Reset();

	// Set down beside the seat, upright (world up, as F5 places characters), standing on the deck.
	const float HalfHeight = Character->GetCapsuleComponent()->GetScaledCapsuleHalfHeight();
	const FVector Feet = Seat->GetActorTransform().TransformPosition(AGaspHelm::GetStandSpot());
	Character->SetActorLocation(Feet + FVector(0.f, 0.f, HalfHeight + 2.f), false, nullptr, ETeleportType::TeleportPhysics);
	Character->SetActorEnableCollision(true);
	UCharacterMovementComponent* Movement = Character->GetCharacterMovement();
	Movement->Velocity = FVector::ZeroVector;
	Movement->SetMovementMode(MOVE_Walking);
	if (!Movement->IsMovingOnGround())
	{
		Movement->SetMovementMode(MOVE_Falling);
		if (const AGaspRig* Rig = Seat->GetRig())
		{
			Movement->Velocity = Rig->GetPointVelocity(Character->GetActorLocation());
		}
	}

	if (RigCamera)
	{
		RigCamera->SetActive(false);
	}
	Character->GetCamera()->SetActive(true);
	if (AController* Controller = Character->GetController())
	{
		Controller->SetControlRotation(SavedControlRotation);
	}
	Character->SetHelmControls(false);
	UE_LOG(LogGaspHelm, Display, TEXT("Helm: stood up."));
}

void UGaspHelmComponent::PlaceOnSeat()
{
	ACharacter* Character = Cast<ACharacter>(GetOwner());
	const AGaspHelm* Seat = Helm.Get();
	if (!Character || !Seat)
	{
		return;
	}
	const float HalfHeight = Character->GetCapsuleComponent()->GetScaledCapsuleHalfHeight();
	// Upright in the world: the offset is along world up from the seat's point on the deck.
	const FVector SeatBase = Seat->GetActorLocation();
	Character->SetActorLocation(SeatBase + AGaspHelm::GetSeatedCapsuleOffset(HalfHeight), false, nullptr, ETeleportType::TeleportPhysics);
}

void UGaspHelmComponent::CycleZoom()
{
	ZoomLevel = (ZoomLevel + 1) % GaspHelmTuning::ZoomLevelCount;
}

void UGaspHelmComponent::UpdateRigCamera()
{
	const ACharacter* Character = Cast<ACharacter>(GetOwner());
	const AGaspRig* Rig = GetRig();
	if (!RigCamera || !Character || !Rig)
	{
		return;
	}
	FRotator View = Character->GetController() ? Character->GetController()->GetControlRotation() : Character->GetActorRotation();
	View.Pitch = FMath::Clamp(FRotator::NormalizeAxis(View.Pitch), GaspHelmTuning::OrbitPitchMin, GaspHelmTuning::OrbitPitchMax);
	View.Roll = 0.f;
	// Orbit a point that rides the rig, but keep the camera level: it doesn't pitch and roll with the deck, so the
	// deck's tilt reads against the horizon.
	const FVector Focus = Rig->DeckToWorld(GaspHelmTuning::OrbitFocus);
	const float Distance = GaspHelmTuning::ZoomDistances[FMath::Clamp(ZoomLevel, 0, GaspHelmTuning::ZoomLevelCount - 1)];
	RigCamera->SetWorldLocationAndRotation(Focus - View.Vector() * Distance, View);
}

void UGaspHelmComponent::ToggleAltitudeHold()
{
	Gasp::Sim::FRigSim* Sim = GetSim();
	if (!Sim)
	{
		return;
	}
	Gasp::Sim::FAltitudeHold& Hold = Sim->GetAltitudeHold();
	if (Hold.IsEngaged())
	{
		Hold.Disengage();
	}
	else
	{
		Hold.Engage(Sim->GetAltitude());
	}
	UE_LOG(LogGaspHelm, Display, TEXT("Helm: altitude hold %s (target %.1f m)."), Hold.IsEngaged() ? TEXT("on") : TEXT("off"), Hold.GetTarget());
}

void UGaspHelmComponent::CycleHoldMode()
{
	if (Gasp::Sim::FRigSim* Sim = GetSim())
	{
		Gasp::Sim::FAltitudeHold& Hold = Sim->GetAltitudeHold();
		Hold.CycleMode();
		UE_LOG(LogGaspHelm, Display, TEXT("Helm: altitude hold mode %s."), Hold.GetModeSettings().Name);
	}
}

void UGaspHelmComponent::ApplyControls(float DeltaSeconds)
{
	using namespace Gasp::Sim;
	FRigSim* Sim = GetSim();
	if (!Sim)
	{
		return;
	}
	FRigHeatModel& Heat = Sim->GetHeat();
	FAltitudeHold& Hold = Sim->GetAltitudeHold();

	// Reactor: ramps while the D-pad is held.
	const bool bReactorHeld = FMath::Abs(ReactorInput) > 0.f;
	if (bReactorHeld)
	{
		Heat.SetReactorThrottle(FMath::Clamp(Heat.GetReactorThrottle() + FMath::Sign(ReactorInput) * GaspHelmTuning::ReactorRate * DeltaSeconds, 0.0, 1.0));
	}
	Hold.SetHeld(EHoldControl::Reactor, bReactorHeld);

	// Burner and vent: as far as the trigger is pulled; shut when let go.
	const bool bBurnerHeld = BurnerInput > GaspHelmTuning::TriggerDeadZone;
	if (bBurnerHeld || bBurnerWasHeld)
	{
		Heat.SetBurnerThrottle(bBurnerHeld ? FMath::Clamp((double)BurnerInput, 0.0, 1.0) : 0.0);
	}
	bBurnerWasHeld = bBurnerHeld;
	Hold.SetHeld(EHoldControl::Burner, bBurnerHeld);

	const bool bVentHeld = VentInput > GaspHelmTuning::TriggerDeadZone;
	if (bVentHeld || bVentWasHeld)
	{
		Heat.SetVentOpening(bVentHeld ? FMath::Clamp((double)VentInput, 0.0, 1.0) : 0.0);
	}
	bVentWasHeld = bVentHeld;
	Hold.SetHeld(EHoldControl::Vent, bVentHeld);

	// Ballast dump: open while held.
	if (bBallastInput != bBallastWasHeld)
	{
		Heat.SetBallastDumpOpen(bBallastInput);
	}
	bBallastWasHeld = bBallastInput;

	// The hold's target.
	if (Hold.IsEngaged() && FMath::Abs(TargetInput) > 0.f)
	{
		Hold.NudgeTarget(TargetInput * GaspHelmTuning::TargetRate * DeltaSeconds);
	}

	// F19: the engine swings round while the stick is held.
	FRigEngine& Engine = Sim->GetEngine();
	if (Engine.IsInstalled() && FMath::Abs(EngineTurnInput) > 0.f)
	{
		Engine.SetHeading(Engine.GetHeading() + FMath::Clamp((double)EngineTurnInput, -1.0, 1.0) * EngineTuning::SwingRate * DeltaSeconds);
	}
}

void UGaspHelmComponent::StepEngineThrottle(int32 Direction)
{
	using namespace Gasp::Sim;
	FRigSim* Sim = GetSim();
	if (!Sim || !Sim->HasEngine() || Direction == 0)
	{
		return;
	}
	FRigEngine& Engine = Sim->GetEngine();
	const double Steps = FMath::RoundToDouble(Engine.GetThrottle() / EngineTuning::ThrottleStep);
	double Next = (Steps + FMath::Sign((double)Direction)) * EngineTuning::ThrottleStep;
	if (Direction > 0 && Engine.GetThrottle() >= 1.0 - UE_KINDA_SMALL_NUMBER)
	{
		Next = 0.0; // from full back to off: one button does it all on a gamepad
	}
	Engine.SetThrottle(FMath::Clamp(Next, 0.0, 1.0));
	UE_LOG(LogGaspHelm, Display, TEXT("Helm: engine throttle %.0f%%."), 100.0 * Engine.GetThrottle());
}

FString UGaspHelmComponent::GetEngineReadoutLine() const
{
	using namespace Gasp::Sim;
	const FRigSim* Sim = GetSim();
	if (!Sim || !Sim->HasEngine())
	{
		return FString();
	}
	const FRigEngine& Engine = Sim->GetEngine();
	const FRigEngineReadout& Out = Engine.GetReadout();
	const FRigFlightState& State = Sim->GetState();
	return FString::Printf(TEXT("        engine %.0f%% heading %+.0f deg, thrust %.2f kN, speed %.2f m/s, CH4 %.2f kg/min, O2 %.2f kg/min%s"),
		100.0 * Engine.GetThrottle(), Engine.GetHeading(), Out.Thrust / 1000.0,
		FMath::Sqrt(State.DriftSpeedX * State.DriftSpeedX + State.DriftSpeedY * State.DriftSpeedY), Out.MethaneKgPerMinute, Out.OxygenKgPerMinute,
		Out.bStarved ? TEXT(" (starved)") : TEXT(""));
}

void UGaspHelmComponent::TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction)
{
	Super::TickComponent(DeltaTime, TickType, ThisTickFunction);
	const int32 AutoSit = CVarGaspHelmSit.GetValueOnGameThread();
	if (AutoSit > 0 && !bAutoSatDone && GetOwner() && Cast<APawn>(GetOwner())->IsPlayerControlled())
	{
		bAutoSatDone = true;
		const AGaspRig* Rig = AGaspRig::FindNearestRig(GetWorld(), GetOwner()->GetActorLocation());
		if (Rig && Sit(Rig->GetHelm()) && AutoSit > 1)
		{
			ToggleAltitudeHold();
		}
	}
	if (!IsSeated())
	{
		if (Helm.IsStale())
		{
			Helm.Reset();
		}
		return;
	}
	ApplyControls(DeltaTime);
	PlaceOnSeat();
	UpdateRigCamera();
}

TArray<FString> UGaspHelmComponent::GetReadoutLines() const
{
	using namespace Gasp::Sim;
	TArray<FString> Lines;
	const FRigSim* Sim = GetSim();
	if (!Sim)
	{
		return Lines;
	}
	const FRigHeatModel& Heat = Sim->GetHeat();
	const FRigHeatReadout& Readout = Heat.GetReadout();
	const FAltitudeHold& Hold = Sim->GetAltitudeHold();
	const double Altitude = Sim->GetAltitude();
	const double Climb = Sim->IsFlying() ? Sim->GetState().VerticalSpeed : 0.0;

	FString HoldText = FString::Printf(TEXT("ALT HOLD OFF (mode: %s)"), Hold.GetModeSettings().Name);
	if (Hold.IsEngaged())
	{
		const double Off = Altitude - Hold.GetTarget();
		const TCHAR* Doing = FMath::Abs(Off) <= AltitudeHoldTuning::HoldingBand ? TEXT("holding") : Off < 0.0 ? TEXT("climbing to it") : TEXT("descending to it");
		HoldText = FString::Printf(TEXT("ALT HOLD ON (%s), target %+.1f m (%s)"), Hold.GetModeSettings().Name, Hold.GetTarget(), Doing);
	}
	Lines.Add(FString::Printf(TEXT("HELM    alt %+.1f m  climb %+.3f m/s  %s"), Altitude, Climb, *HoldText));

	auto Who = [&Hold](EHoldControl Control) -> const TCHAR*
	{
		return Hold.IsHeld(Control) ? TEXT(" (yours)") : Hold.IsEngaged() ? TEXT(" (hold)") : TEXT("");
	};
	const FString Reactor = Sim->IsReactorInstalled()
		? FString::Printf(TEXT("%.0f%%%s, %.2f MW to the gas"), 100.0 * Heat.GetReactorThrottle(), Who(EHoldControl::Reactor), Readout.ExchangerHeat / 1.0e6)
		: FString(TEXT("none"));
	const FString Burner = Sim->HasBurner()
		? FString::Printf(TEXT("%.0f%%%s, O2 %.1f kg/min"), 100.0 * Heat.GetBurnerThrottle(), Who(EHoldControl::Burner), Readout.OxygenKgPerMinute)
		: FString(TEXT("none"));
	Lines.Add(FString::Printf(TEXT("        reactor %s   burner %s"), *Reactor, *Burner));
	Lines.Add(FString::Printf(TEXT("        vent %.0f%%%s   ballast dump %s   gas %.1f K   mass %.0f kg"),
		100.0 * Heat.GetVentOpening(), Who(EHoldControl::Vent), Heat.IsBallastDumpOpen() ? TEXT("open") : TEXT("shut"),
		Heat.GetGasTemperature(), Sim->GetTotalMass()));
	// F19: the engine.
	const FString EngineLine = GetEngineReadoutLine();
	if (!EngineLine.IsEmpty())
	{
		Lines.Add(EngineLine);
	}
	// F10: the tow.
	if (const UGaspTowComponent* Tow = GetRig() ? GetRig()->GetTow() : nullptr)
	{
		Lines.Append(Tow->GetReadoutLines());
	}
	return Lines;
}

FString UGaspHelmComponent::GetHintLine()
{
	return TEXT("[Up/Down] reactor  [RT] burner  [LT] vent  [LB] ballast  [Y] hold  [X] mode  [L-stick] target  [A] grapple  [Right] reel  [Left] cut  [L3] engine  [L-stick L/R] steer  [RB] zoom  [B] stand");
}

void UGaspHelmComponent::FireGrapple()
{
	AGaspRig* Rig = GetRig();
	if (UGaspTowComponent* Tow = Rig ? Rig->GetTow() : nullptr)
	{
		Tow->FireGrapple();
	}
}

void UGaspHelmComponent::SetReelInput(bool bHeld)
{
	AGaspRig* Rig = GetRig();
	if (UGaspTowComponent* Tow = Rig ? Rig->GetTow() : nullptr)
	{
		Tow->SetReeling(bHeld);
	}
}

void UGaspHelmComponent::CutTowLine()
{
	AGaspRig* Rig = GetRig();
	if (UGaspTowComponent* Tow = Rig ? Rig->GetTow() : nullptr)
	{
		Tow->Cut();
	}
}
