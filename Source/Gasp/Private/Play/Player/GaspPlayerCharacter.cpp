// The first-person player (backlog F5). See GaspPlayerCharacter.h.

#include "Play/Player/GaspPlayerCharacter.h"

#include "Camera/CameraComponent.h"
#include "Components/CapsuleComponent.h"
#include "EnhancedInputComponent.h"
#include "EnhancedInputSubsystems.h"
#include "Engine/LocalPlayer.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/Controller.h"
#include "GameFramework/PlayerController.h"
#include "InputAction.h"
#include "InputActionValue.h"
#include "Play/Build/GaspBuildToolComponent.h"
#include "Play/Helm/GaspHelmComponent.h"
#include "Play/Player/GaspPlayerInput.h"
#include "Play/Player/GaspTetherComponent.h"
#include "Play/Rig/GaspRig.h"
#include "Play/Vitals/GaspO2Canister.h"
#include "Play/Vitals/GaspVitalsComponent.h"

AGaspPlayerCharacter::AGaspPlayerCharacter()
{
	PrimaryActorTick.bCanEverTick = true;

	// A 1.76 m person; eyes at 1.62 m standing.
	GetCapsuleComponent()->InitCapsuleSize(34.f, 88.f);
	BaseEyeHeight = 74.f;
	CrouchedEyeHeight = 40.f;

	bUseControllerRotationYaw = true;
	bUseControllerRotationPitch = false;
	bUseControllerRotationRoll = false;

	Camera = CreateDefaultSubobject<UCameraComponent>(TEXT("Camera"));
	Camera->SetupAttachment(GetCapsuleComponent());
	Camera->SetRelativeLocation(FVector(0.f, 0.f, BaseEyeHeight));
	Camera->bUsePawnControlRotation = true;
	Camera->SetFieldOfView(90.f);

	Tether = CreateDefaultSubobject<UGaspTetherComponent>(TEXT("Tether"));
	Vitals = CreateDefaultSubobject<UGaspVitalsComponent>(TEXT("Vitals"));
	BuildTool = CreateDefaultSubobject<UGaspBuildToolComponent>(TEXT("BuildTool"));

	// F9: the helm and its outside camera, placed in the world by the helm each frame (not by the capsule).
	Helm = CreateDefaultSubobject<UGaspHelmComponent>(TEXT("Helm"));
	RigCamera = CreateDefaultSubobject<UCameraComponent>(TEXT("RigCamera"));
	RigCamera->SetupAttachment(GetCapsuleComponent());
	RigCamera->SetUsingAbsoluteLocation(true);
	RigCamera->SetUsingAbsoluteRotation(true);
	RigCamera->bUsePawnControlRotation = false;
	RigCamera->SetFieldOfView(GaspHelmTuning::CameraFieldOfView);
	RigCamera->SetAutoActivate(false);
	Helm->SetRigCamera(RigCamera);

	UCharacterMovementComponent* Movement = GetCharacterMovement();
	Movement->MaxWalkSpeed = WalkSpeed;
	Movement->MaxWalkSpeedCrouched = CrouchSpeed;
	Movement->GetNavAgentPropertiesRef().bCanCrouch = true;
	Movement->bCanWalkOffLedgesWhenCrouching = true;
	Movement->JumpZVelocity = 420.f;
	Movement->AirControl = 0.25f;
	Movement->GroundFriction = 8.f;
	Movement->BrakingDecelerationWalking = 2000.f;
	Movement->MaxStepHeight = 40.f;
	Movement->bOrientRotationToMovement = false;
	// Ride the deck: keep its speed when stepping off or jumping, including the swing of its pitch and roll.
	Movement->bImpartBaseVelocityX = true;
	Movement->bImpartBaseVelocityY = true;
	Movement->bImpartBaseVelocityZ = true;
	Movement->bImpartBaseAngularVelocity = true;
	Movement->bIgnoreBaseRotation = false;
	// Lets tests drive the character without a player controller. Harmless in play.
	Movement->bRunPhysicsWithNoController = true;
}

void AGaspPlayerCharacter::NotifyControllerChanged()
{
	Super::NotifyControllerChanged();

	APlayerController* PlayerController = Cast<APlayerController>(Controller);
	if (!PlayerController)
	{
		return;
	}
	if (!Input)
	{
		Input = UGaspPlayerInput::Create(this);
	}
	if (UEnhancedInputLocalPlayerSubsystem* Subsystem = ULocalPlayer::GetSubsystem<UEnhancedInputLocalPlayerSubsystem>(PlayerController->GetLocalPlayer()))
	{
		Subsystem->AddMappingContext(Input->OnFoot, 0);
	}
	if (PlayerController->PlayerCameraManager)
	{
		PlayerController->PlayerCameraManager->ViewPitchMin = -GaspLook::PitchLimit;
		PlayerController->PlayerCameraManager->ViewPitchMax = GaspLook::PitchLimit;
	}
}

void AGaspPlayerCharacter::SetupPlayerInputComponent(UInputComponent* PlayerInputComponent)
{
	Super::SetupPlayerInputComponent(PlayerInputComponent);

	UEnhancedInputComponent* Enhanced = Cast<UEnhancedInputComponent>(PlayerInputComponent);
	if (!Enhanced)
	{
		return;
	}
	if (!Input)
	{
		Input = UGaspPlayerInput::Create(this);
	}
	Enhanced->BindAction(Input->Move, ETriggerEvent::Triggered, this, &AGaspPlayerCharacter::OnMove);
	Enhanced->BindAction(Input->Look, ETriggerEvent::Triggered, this, &AGaspPlayerCharacter::OnLook);
	Enhanced->BindAction(Input->LookMouse, ETriggerEvent::Triggered, this, &AGaspPlayerCharacter::OnLookMouse);
	Enhanced->BindAction(Input->Jump, ETriggerEvent::Started, this, &AGaspPlayerCharacter::OnJumpPressed);
	Enhanced->BindAction(Input->Jump, ETriggerEvent::Completed, this, &AGaspPlayerCharacter::OnJumpReleased);
	Enhanced->BindAction(Input->Crouch, ETriggerEvent::Started, this, &AGaspPlayerCharacter::OnCrouch);
	Enhanced->BindAction(Input->Use, ETriggerEvent::Started, this, &AGaspPlayerCharacter::OnUse);
	// F7 building: the tool takes the actions directly.
	Enhanced->BindAction(Input->BuildWheel, ETriggerEvent::Started, BuildTool.Get(), &UGaspBuildToolComponent::WheelPressed);
	Enhanced->BindAction(Input->BuildWheel, ETriggerEvent::Completed, BuildTool.Get(), &UGaspBuildToolComponent::WheelReleased);
	Enhanced->BindAction(Input->BuildPlace, ETriggerEvent::Started, BuildTool.Get(), &UGaspBuildToolComponent::Place);
	Enhanced->BindAction(Input->BuildRemove, ETriggerEvent::Started, BuildTool.Get(), &UGaspBuildToolComponent::Remove);
	Enhanced->BindAction(Input->BuildRotateLeft, ETriggerEvent::Started, BuildTool.Get(), &UGaspBuildToolComponent::RotateLeft);
	Enhanced->BindAction(Input->BuildRotateRight, ETriggerEvent::Started, BuildTool.Get(), &UGaspBuildToolComponent::RotateRight);
	Enhanced->BindAction(Input->BuildPutAway, ETriggerEvent::Started, BuildTool.Get(), &UGaspBuildToolComponent::PutAway);
	// F16: the mouse wheel and the number keys.
	Enhanced->BindAction(Input->BuildScroll, ETriggerEvent::Started, this, &AGaspPlayerCharacter::OnBuildScroll);
	for (int32 Index = 0; Index < Input->BuildPick.Num(); ++Index)
	{
		Enhanced->BindActionValueLambda(Input->BuildPick[Index], ETriggerEvent::Started, [this, Index](const FInputActionValue&) { if (BuildTool) { BuildTool->PickPiece(Index); } });
	}
	// F9 helm (only mapped while seated). Held controls take their value each frame and drop to zero on release.
	Enhanced->BindAction(Input->HelmStand, ETriggerEvent::Started, this, &AGaspPlayerCharacter::OnHelmStand);
	Enhanced->BindAction(Input->HelmHold, ETriggerEvent::Started, this, &AGaspPlayerCharacter::OnHelmHold);
	Enhanced->BindAction(Input->HelmZoom, ETriggerEvent::Started, this, &AGaspPlayerCharacter::OnHelmZoom);
	Enhanced->BindAction(Input->HelmMode, ETriggerEvent::Started, this, &AGaspPlayerCharacter::OnHelmMode);
	Enhanced->BindAction(Input->HelmReactor, ETriggerEvent::Triggered, this, &AGaspPlayerCharacter::OnHelmReactor);
	Enhanced->BindAction(Input->HelmBurner, ETriggerEvent::Triggered, this, &AGaspPlayerCharacter::OnHelmBurner);
	Enhanced->BindAction(Input->HelmVent, ETriggerEvent::Triggered, this, &AGaspPlayerCharacter::OnHelmVent);
	Enhanced->BindAction(Input->HelmBallast, ETriggerEvent::Triggered, this, &AGaspPlayerCharacter::OnHelmBallast);
	Enhanced->BindAction(Input->HelmTarget, ETriggerEvent::Triggered, this, &AGaspPlayerCharacter::OnHelmTarget);
	Enhanced->BindAction(Input->HelmGrapple, ETriggerEvent::Started, this, &AGaspPlayerCharacter::OnHelmGrapple);
	Enhanced->BindAction(Input->HelmReel, ETriggerEvent::Triggered, this, &AGaspPlayerCharacter::OnHelmReel);
	Enhanced->BindAction(Input->HelmCut, ETriggerEvent::Started, this, &AGaspPlayerCharacter::OnHelmCut);
	// F19: the engine. A press steps the throttle (up for L3 and T, down for G); the stick swings it while held.
	Enhanced->BindActionValueLambda(Input->HelmEngineThrottle, ETriggerEvent::Started,
		[this](const FInputActionValue& Value) { Helm->StepEngineThrottle(Value.Get<float>() < 0.f ? -1 : 1); });
	Enhanced->BindActionValueLambda(Input->HelmEngineTurn, ETriggerEvent::Triggered,
		[this](const FInputActionValue& Value) { Helm->SetEngineTurnInput(Value.Get<float>()); });
	for (const ETriggerEvent Event : { ETriggerEvent::Completed, ETriggerEvent::Canceled })
	{
		Enhanced->BindActionValueLambda(Input->HelmEngineTurn, Event, [this](const FInputActionValue&) { Helm->SetEngineTurnInput(0.f); });
	}
	// F12: View held shows the controls.
	Enhanced->BindActionValueLambda(Input->ShowControls, ETriggerEvent::Started, [this](const FInputActionValue&) { bShowControlsHeld = true; });
	Enhanced->BindActionValueLambda(Input->ShowControls, ETriggerEvent::Completed, [this](const FInputActionValue&) { bShowControlsHeld = false; });
	Enhanced->BindActionValueLambda(Input->ShowControls, ETriggerEvent::Canceled, [this](const FInputActionValue&) { bShowControlsHeld = false; });
	for (const ETriggerEvent Event : { ETriggerEvent::Completed, ETriggerEvent::Canceled })
	{
		for (UInputAction* Action : { Input->HelmReactor.Get(), Input->HelmBurner.Get(), Input->HelmVent.Get(), Input->HelmBallast.Get(), Input->HelmTarget.Get(), Input->HelmReel.Get() })
		{
			Enhanced->BindAction(Action, Event, this, &AGaspPlayerCharacter::OnHelmReleased);
		}
	}
}

void AGaspPlayerCharacter::OnHelmReleased(const FInputActionInstance& Instance)
{
	const UInputAction* Action = Instance.GetSourceAction();
	if (Action == Input->HelmReactor) { Helm->SetReactorInput(0.f); }
	else if (Action == Input->HelmBurner) { Helm->SetBurnerInput(0.f); }
	else if (Action == Input->HelmVent) { Helm->SetVentInput(0.f); }
	else if (Action == Input->HelmBallast) { Helm->SetBallastInput(false); }
	else if (Action == Input->HelmTarget) { Helm->SetTargetInput(0.f); }
	else if (Action == Input->HelmReel) { Helm->SetReelInput(false); }
}

void AGaspPlayerCharacter::SetHelmControls(bool bSeated)
{
	const APlayerController* PlayerController = Cast<APlayerController>(Controller);
	if (!PlayerController || !Input)
	{
		return;
	}
	if (UEnhancedInputLocalPlayerSubsystem* Subsystem = ULocalPlayer::GetSubsystem<UEnhancedInputLocalPlayerSubsystem>(PlayerController->GetLocalPlayer()))
	{
		if (bSeated)
		{
			Subsystem->RemoveMappingContext(Input->OnFoot);
			Subsystem->AddMappingContext(Input->Helm, 0);
		}
		else
		{
			Subsystem->RemoveMappingContext(Input->Helm);
			Subsystem->AddMappingContext(Input->OnFoot, 0);
		}
	}
}

void AGaspPlayerCharacter::OnHelmStand(const FInputActionValue& Value) { Helm->Stand(); }
void AGaspPlayerCharacter::OnHelmHold(const FInputActionValue& Value) { Helm->ToggleAltitudeHold(); }
void AGaspPlayerCharacter::OnHelmZoom(const FInputActionValue& Value) { Helm->CycleZoom(); }
void AGaspPlayerCharacter::OnHelmMode(const FInputActionValue& Value) { Helm->CycleHoldMode(); }
void AGaspPlayerCharacter::OnHelmReactor(const FInputActionValue& Value) { Helm->SetReactorInput(Value.Get<float>()); }
void AGaspPlayerCharacter::OnHelmBurner(const FInputActionValue& Value) { Helm->SetBurnerInput(Value.Get<float>()); }
void AGaspPlayerCharacter::OnHelmVent(const FInputActionValue& Value) { Helm->SetVentInput(Value.Get<float>()); }
void AGaspPlayerCharacter::OnHelmBallast(const FInputActionValue& Value) { Helm->SetBallastInput(Value.Get<bool>()); }
void AGaspPlayerCharacter::OnHelmTarget(const FInputActionValue& Value) { Helm->SetTargetInput(Value.Get<float>()); }
void AGaspPlayerCharacter::OnHelmGrapple(const FInputActionValue& Value) { Helm->FireGrapple(); }
void AGaspPlayerCharacter::OnHelmReel(const FInputActionValue& Value) { Helm->SetReelInput(Value.Get<bool>()); }
void AGaspPlayerCharacter::OnHelmCut(const FInputActionValue& Value) { Helm->CutTowLine(); }

void AGaspPlayerCharacter::OnMove(const FInputActionValue& Value)
{
	ApplyMoveStick(Value.Get<FVector2D>());
}

void AGaspPlayerCharacter::OnLook(const FInputActionValue& Value)
{
	// While the build wheel is open the right stick picks a piece instead of looking.
	if (BuildTool && BuildTool->IsWheelOpen())
	{
		BuildTool->WheelStick(Value.Get<FVector2D>());
		return;
	}
	ApplyLookStick(Value.Get<FVector2D>(), GetWorld() ? GetWorld()->GetDeltaSeconds() : 0.f);
}

void AGaspPlayerCharacter::OnLookMouse(const FInputActionValue& Value)
{
	const FVector2D Delta = Value.Get<FVector2D>();
	// While the build wheel is open the mouse points at a piece instead of looking.
	if (BuildTool && BuildTool->IsWheelOpen())
	{
		BuildTool->WheelMouse(Delta);
		return;
	}
	ApplyLookMouse(Delta);
}

void AGaspPlayerCharacter::ApplyLookMouse(const FVector2D& Delta)
{
	if (!Controller)
	{
		return;
	}
	FRotator View = GaspLook::ApplyMouse(Controller->GetControlRotation(), Delta, GaspLook::GetMouseDegreesPerCount(), GaspLook::GetInvertMouseY());
	// Seated, the orbit camera stops at its own pitch limits; hold the view there too, so moving back answers at once.
	if (Helm && Helm->IsSeated())
	{
		View.Pitch = FMath::Clamp(View.Pitch, GaspHelmTuning::OrbitPitchMin, GaspHelmTuning::OrbitPitchMax);
	}
	Controller->SetControlRotation(View);
}

void AGaspPlayerCharacter::OnBuildScroll(const FInputActionValue& Value)
{
	const float Step = Value.Get<float>();
	if (!BuildTool || Step == 0.f)
	{
		return;
	}
	// The wheel open: step through the pieces. The tool out: turn the ghost (up anticlockwise, as Z).
	if (BuildTool->IsWheelOpen())
	{
		BuildTool->WheelStep(Step > 0.f ? -1 : 1);
	}
	else if (Step > 0.f)
	{
		BuildTool->RotateLeft();
	}
	else
	{
		BuildTool->RotateRight();
	}
}

void AGaspPlayerCharacter::OnJumpPressed(const FInputActionValue& Value)
{
	if (bIsCrouched)
	{
		UnCrouch();
		return;
	}
	Jump();
}

void AGaspPlayerCharacter::OnJumpReleased(const FInputActionValue& Value)
{
	StopJumping();
}

void AGaspPlayerCharacter::OnCrouch(const FInputActionValue& Value)
{
	ToggleCrouch();
}

void AGaspPlayerCharacter::ApplyMoveStick(const FVector2D& Stick)
{
	ApplyMoveStickAtYaw(Stick, Controller ? Controller->GetControlRotation().Yaw : GetActorRotation().Yaw);
}

void AGaspPlayerCharacter::ApplyMoveStickAtYaw(const FVector2D& Stick, float ViewYaw)
{
	if (Tether && Tether->IsReeling())
	{
		return;
	}
	const FRotator Yaw(0.f, ViewYaw, 0.f);
	AddMovementInput(Yaw.RotateVector(FVector::ForwardVector), Stick.Y);
	AddMovementInput(Yaw.RotateVector(FVector::RightVector), Stick.X);
}

void AGaspPlayerCharacter::ApplyLookStick(const FVector2D& Stick, float DeltaSeconds)
{
	if (!Controller)
	{
		return;
	}
	FRotator View = GaspLook::ApplyStick(Controller->GetControlRotation(), Stick, DeltaSeconds, GaspLook::GetInvertGamepadY());
	// F18: seated, hold the view at the orbit camera's pitch limits, as the mouse does, so pushing back answers at once
	// instead of first winding back from the on-foot limit the camera never showed.
	if (Helm && Helm->IsSeated())
	{
		View.Pitch = FMath::Clamp(View.Pitch, GaspHelmTuning::OrbitPitchMin, GaspHelmTuning::OrbitPitchMax);
	}
	Controller->SetControlRotation(View);
}

void AGaspPlayerCharacter::ToggleCrouch()
{
	if (bIsCrouched)
	{
		UnCrouch();
	}
	else
	{
		Crouch();
	}
}

void AGaspPlayerCharacter::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);
	UpdateEyeHeight(DeltaSeconds);
	UpdateViewTilt(DeltaSeconds);
}

void AGaspPlayerCharacter::OnStartCrouch(float HalfHeightAdjust, float ScaledHalfHeightAdjust)
{
	Super::OnStartCrouch(HalfHeightAdjust, ScaledHalfHeightAdjust);
	// The capsule shrank about its bottom; keep the eyes where they were, then ease them down.
	Camera->AddRelativeLocation(FVector(0.f, 0.f, ScaledHalfHeightAdjust));
}

void AGaspPlayerCharacter::OnEndCrouch(float HalfHeightAdjust, float ScaledHalfHeightAdjust)
{
	Super::OnEndCrouch(HalfHeightAdjust, ScaledHalfHeightAdjust);
	Camera->AddRelativeLocation(FVector(0.f, 0.f, -ScaledHalfHeightAdjust));
}

void AGaspPlayerCharacter::UpdateEyeHeight(float DeltaSeconds)
{
	const float Target = bIsCrouched ? CrouchedEyeHeight : BaseEyeHeight;
	FVector Relative = Camera->GetRelativeLocation();
	Relative.Z = FMath::Lerp((float)Relative.Z, Target, 1.f - FMath::Exp(-DeltaSeconds / 0.08f));
	Camera->SetRelativeLocation(Relative);
}

void AGaspPlayerCharacter::UpdateViewTilt(float DeltaSeconds)
{
	if (Helm && Helm->IsSeated())
	{
		// The outside camera stays level; the first-person lean waits until the player stands.
		return;
	}
	// Lean the view by a share of the deck's tilt: the rotation that takes world up to the deck's up.
	FQuat Target = FQuat::Identity;
	if (AGaspRig* Rig = Tether ? Tether->GetRig() : nullptr)
	{
		const FVector DeckUp = Rig->GetDeckTransform().GetRotation().GetUpVector();
		Target = FQuat::Slerp(FQuat::Identity, FQuat::FindBetweenNormals(FVector::UpVector, DeckUp), DeckTiltInView);
	}
	const float Alpha = DeckTiltSmoothing > 0.f ? 1.f - FMath::Exp(-DeltaSeconds / DeckTiltSmoothing) : 1.f;
	ViewTilt = FQuat::Slerp(ViewTilt, Target, Alpha).GetNormalized();

	// The camera's additive offset is in the camera's own frame: offset = view^-1 * tilt * view.
	const FQuat View = (Controller ? Controller->GetControlRotation() : GetActorRotation()).Quaternion();
	Camera->ClearAdditiveOffset();
	Camera->AddAdditiveOffset(FTransform(View.Inverse() * ViewTilt * View), 0.f);
}

void AGaspPlayerCharacter::OnUse(const FInputActionValue& Value)
{
	// A piece under the crosshair that Use works on comes first (F7's valves; F18 adds the scoops and condensers), then a
	// canister in reach (F6).
	if (BuildTool && BuildTool->UsePieceInReach())
	{
		return;
	}
	if (FindCanisterInReach())
	{
		UseCanisterInReach();
		return;
	}
	// F9: the helm in reach.
	if (Helm)
	{
		Helm->SitAtHelmInReach();
	}
}

AGaspO2Canister* AGaspPlayerCharacter::FindCanisterInReach() const
{
	// The crosshair's view, as the valve trace uses it (the control rotation leaned with the deck, as the camera draws it).
	FVector Eye = Camera->GetComponentLocation();
	FVector Forward = (Controller ? Controller->GetControlRotation() : GetActorRotation()).Vector();
	if (BuildTool)
	{
		BuildTool->GetView(Eye, Forward);
	}
	return AGaspO2Canister::FindInReach(GetWorld(), Eye, Forward);
}

double AGaspPlayerCharacter::UseCanisterInReach()
{
	AGaspO2Canister* Canister = FindCanisterInReach();
	return Canister && Vitals ? Canister->UseOn(*Vitals) : 0.0;
}
