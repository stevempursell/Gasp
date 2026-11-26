// Player controls (backlog F5). See GaspPlayerInput.h.

#include "Play/Player/GaspPlayerInput.h"

#include "InputAction.h"
#include "InputCoreTypes.h"
#include "InputMappingContext.h"
#include "InputModifiers.h"

namespace
{
	UInputAction* MakeAction(UObject* Outer, const TCHAR* Name, EInputActionValueType Type)
	{
		UInputAction* Action = NewObject<UInputAction>(Outer, Name);
		Action->ValueType = Type;
		return Action;
	}

	void MapStick(UInputMappingContext* Context, UInputAction* Action, const FKey& Key)
	{
		FEnhancedActionKeyMapping& Mapping = Context->MapKey(Action, Key);
		UInputModifierDeadZone* DeadZone = NewObject<UInputModifierDeadZone>(Context);
		DeadZone->LowerThreshold = UGaspPlayerInput::StickDeadZone;
		DeadZone->UpperThreshold = 1.f;
		DeadZone->Type = EDeadZoneType::Radial;
		Mapping.Modifiers.Add(DeadZone);
	}
}

UGaspPlayerInput* UGaspPlayerInput::Create(UObject* Outer)
{
	UGaspPlayerInput* Input = NewObject<UGaspPlayerInput>(Outer, TEXT("GaspPlayerInput"));
	Input->Move = MakeAction(Input, TEXT("IA_Move"), EInputActionValueType::Axis2D);
	Input->Look = MakeAction(Input, TEXT("IA_Look"), EInputActionValueType::Axis2D);
	Input->Jump = MakeAction(Input, TEXT("IA_Jump"), EInputActionValueType::Boolean);
	Input->Crouch = MakeAction(Input, TEXT("IA_Crouch"), EInputActionValueType::Boolean);
	Input->Use = MakeAction(Input, TEXT("IA_Use"), EInputActionValueType::Boolean);
	Input->BuildWheel = MakeAction(Input, TEXT("IA_BuildWheel"), EInputActionValueType::Boolean);
	Input->BuildPlace = MakeAction(Input, TEXT("IA_BuildPlace"), EInputActionValueType::Boolean);
	Input->BuildRemove = MakeAction(Input, TEXT("IA_BuildRemove"), EInputActionValueType::Boolean);
	Input->BuildRotateLeft = MakeAction(Input, TEXT("IA_BuildRotateLeft"), EInputActionValueType::Boolean);
	Input->BuildRotateRight = MakeAction(Input, TEXT("IA_BuildRotateRight"), EInputActionValueType::Boolean);
	Input->BuildPutAway = MakeAction(Input, TEXT("IA_BuildPutAway"), EInputActionValueType::Boolean);
	Input->ShowControls = MakeAction(Input, TEXT("IA_ShowControls"), EInputActionValueType::Boolean);

	UInputMappingContext* Context = NewObject<UInputMappingContext>(Input, TEXT("IMC_Gamepad"));
	MapStick(Context, Input->Move, EKeys::Gamepad_Left2D);
	MapStick(Context, Input->Look, EKeys::Gamepad_Right2D);
	Context->MapKey(Input->Jump, EKeys::Gamepad_FaceButton_Bottom);
	Context->MapKey(Input->Crouch, EKeys::Gamepad_FaceButton_Right);
	Context->MapKey(Input->Use, EKeys::Gamepad_FaceButton_Left);
	Context->MapKey(Input->BuildWheel, EKeys::Gamepad_FaceButton_Top);
	Context->MapKey(Input->BuildPlace, EKeys::Gamepad_RightTrigger);
	Context->MapKey(Input->BuildRemove, EKeys::Gamepad_LeftTrigger);
	Context->MapKey(Input->BuildRotateLeft, EKeys::Gamepad_LeftShoulder);
	Context->MapKey(Input->BuildRotateRight, EKeys::Gamepad_RightShoulder);
	Context->MapKey(Input->BuildPutAway, EKeys::Gamepad_DPad_Down);
	Context->MapKey(Input->ShowControls, EKeys::Gamepad_Special_Left);
	Input->Gamepad = Context;

	// F9: the helm, while seated.
	Input->HelmStand = MakeAction(Input, TEXT("IA_HelmStand"), EInputActionValueType::Boolean);
	Input->HelmHold = MakeAction(Input, TEXT("IA_HelmHold"), EInputActionValueType::Boolean);
	Input->HelmZoom = MakeAction(Input, TEXT("IA_HelmZoom"), EInputActionValueType::Boolean);
	Input->HelmMode = MakeAction(Input, TEXT("IA_HelmMode"), EInputActionValueType::Boolean);
	Input->HelmReactor = MakeAction(Input, TEXT("IA_HelmReactor"), EInputActionValueType::Axis1D);
	Input->HelmBurner = MakeAction(Input, TEXT("IA_HelmBurner"), EInputActionValueType::Axis1D);
	Input->HelmVent = MakeAction(Input, TEXT("IA_HelmVent"), EInputActionValueType::Axis1D);
	Input->HelmBallast = MakeAction(Input, TEXT("IA_HelmBallast"), EInputActionValueType::Boolean);
	Input->HelmTarget = MakeAction(Input, TEXT("IA_HelmTarget"), EInputActionValueType::Axis1D);
	Input->HelmGrapple = MakeAction(Input, TEXT("IA_HelmGrapple"), EInputActionValueType::Boolean);
	Input->HelmReel = MakeAction(Input, TEXT("IA_HelmReel"), EInputActionValueType::Boolean);
	Input->HelmCut = MakeAction(Input, TEXT("IA_HelmCut"), EInputActionValueType::Boolean);

	UInputMappingContext* Helm = NewObject<UInputMappingContext>(Input, TEXT("IMC_Helm"));
	MapStick(Helm, Input->Look, EKeys::Gamepad_Right2D);
	Helm->MapKey(Input->HelmStand, EKeys::Gamepad_FaceButton_Right);
	Helm->MapKey(Input->HelmHold, EKeys::Gamepad_FaceButton_Top);
	Helm->MapKey(Input->HelmZoom, EKeys::Gamepad_RightShoulder);
	Helm->MapKey(Input->HelmMode, EKeys::Gamepad_FaceButton_Left);
	Helm->MapKey(Input->HelmReactor, EKeys::Gamepad_DPad_Up);
	FEnhancedActionKeyMapping& ReactorDown = Helm->MapKey(Input->HelmReactor, EKeys::Gamepad_DPad_Down);
	ReactorDown.Modifiers.Add(NewObject<UInputModifierNegate>(Helm));
	Helm->MapKey(Input->HelmBurner, EKeys::Gamepad_RightTriggerAxis);
	Helm->MapKey(Input->HelmVent, EKeys::Gamepad_LeftTriggerAxis);
	Helm->MapKey(Input->HelmBallast, EKeys::Gamepad_LeftShoulder);
	MapStick(Helm, Input->HelmTarget, EKeys::Gamepad_LeftY);
	Helm->MapKey(Input->HelmGrapple, EKeys::Gamepad_FaceButton_Bottom);
	Helm->MapKey(Input->HelmReel, EKeys::Gamepad_DPad_Right);
	Helm->MapKey(Input->HelmCut, EKeys::Gamepad_DPad_Left);
	Helm->MapKey(Input->ShowControls, EKeys::Gamepad_Special_Left);
	Input->Helm = Helm;
	return Input;
}

FRotator GaspLook::ApplyStick(const FRotator& Current, const FVector2D& Stick, float DeltaSeconds)
{
	const double Size = FMath::Min(1.0, Stick.Size());
	if (Size <= UE_KINDA_SMALL_NUMBER || DeltaSeconds <= 0.f)
	{
		return Current;
	}
	// Curve the deflection but keep the stick's direction.
	const FVector2D Curved = Stick / Stick.Size() * FMath::Pow(Size, (double)CurveExponent);
	FRotator Result = Current;
	Result.Yaw = FRotator::NormalizeAxis(Current.Yaw + Curved.X * YawRate * DeltaSeconds);
	Result.Pitch = FMath::Clamp(FRotator::NormalizeAxis(Current.Pitch) + Curved.Y * PitchRate * DeltaSeconds, -PitchLimit, PitchLimit);
	Result.Roll = 0.0;
	return Result;
}
