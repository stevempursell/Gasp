// Player controls (backlog F5; keyboard and mouse, F16). See GaspPlayerInput.h.

#include "Play/Player/GaspPlayerInput.h"

#include "HAL/IConsoleManager.h"
#include "InputAction.h"
#include "InputCoreTypes.h"
#include "InputMappingContext.h"
#include "InputModifiers.h"

namespace GaspPlayerInputImpl
{
	TAutoConsoleVariable<float> CVarMouseSensitivity(
		TEXT("gasp.Input.MouseSensitivity"), GaspLook::DefaultMouseDegreesPerCount,
		TEXT("Mouse look: degrees of turn per count of mouse movement (default 0.07). Applied to raw counts: DefaultInput.ini keeps the mouse axes at Sensitivity 1, since Enhanced Input would otherwise scale every mouse mapping by it too (F17)."));

	TAutoConsoleVariable<bool> CVarInvertMouseY(
		TEXT("gasp.Input.InvertMouseY"), false,
		TEXT("Mouse look: 1 makes moving the mouse away from you look down (default 0)."));

	TAutoConsoleVariable<bool> CVarInvertGamepadY(
		TEXT("gasp.Input.InvertGamepadY"), false,
		TEXT("Stick look: 1 makes pushing the right stick up look down, on foot and at the helm (default 0)."));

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

	/** A key that drives an axis the other way (-1). */
	void MapNegated(UInputMappingContext* Context, UInputAction* Action, const FKey& Key)
	{
		FEnhancedActionKeyMapping& Mapping = Context->MapKey(Action, Key);
		Mapping.Modifiers.Add(NewObject<UInputModifierNegate>(Context));
	}

	/** A key that drives a 2D axis's Y (forward), +1 or -1. */
	void MapForward(UInputMappingContext* Context, UInputAction* Action, const FKey& Key, bool bBack)
	{
		FEnhancedActionKeyMapping& Mapping = Context->MapKey(Action, Key);
		Mapping.Modifiers.Add(NewObject<UInputModifierSwizzleAxis>(Context)); // YXZ: the key's 1 goes to Y
		if (bBack)
		{
			Mapping.Modifiers.Add(NewObject<UInputModifierNegate>(Context));
		}
	}

	const FKey& NumberKey(int32 Index)
	{
		static const FKey* Keys[] = { &EKeys::One, &EKeys::Two, &EKeys::Three, &EKeys::Four, &EKeys::Five, &EKeys::Six, &EKeys::Seven, &EKeys::Eight, &EKeys::Nine, &EKeys::Zero };
		return *Keys[FMath::Clamp(Index, 0, (int32)UE_ARRAY_COUNT(Keys) - 1)];
	}

	/** On foot, keyboard and mouse (F16). The keys the HUD shows come from GaspKeyboard::KeysFor and must match these. */
	void MapOnFootKeyboard(UGaspPlayerInput* Input, UInputMappingContext* Context)
	{
		MapForward(Context, Input->Move, EKeys::W, false);
		MapForward(Context, Input->Move, EKeys::S, true);
		MapNegated(Context, Input->Move, EKeys::A);
		Context->MapKey(Input->Move, EKeys::D);
		Context->MapKey(Input->LookMouse, EKeys::Mouse2D);
		Context->MapKey(Input->Jump, EKeys::SpaceBar);
		Context->MapKey(Input->Crouch, EKeys::C);
		Context->MapKey(Input->Crouch, EKeys::LeftControl);
		Context->MapKey(Input->Use, EKeys::E);
		Context->MapKey(Input->BuildWheel, EKeys::Q);
		Context->MapKey(Input->BuildPlace, EKeys::LeftMouseButton);
		Context->MapKey(Input->BuildRemove, EKeys::RightMouseButton);
		Context->MapKey(Input->BuildRotateLeft, EKeys::Z);
		Context->MapKey(Input->BuildRotateRight, EKeys::X);
		Context->MapKey(Input->BuildPutAway, EKeys::G);
		Context->MapKey(Input->BuildScroll, EKeys::MouseScrollUp);
		MapNegated(Context, Input->BuildScroll, EKeys::MouseScrollDown);
		for (int32 Index = 0; Index < Input->BuildPick.Num(); ++Index)
		{
			Context->MapKey(Input->BuildPick[Index], NumberKey(Index));
		}
		Context->MapKey(Input->ShowControls, EKeys::Tab);
		Context->MapKey(Input->ShowControls, EKeys::F1);
	}

	/** Seated at the helm, keyboard and mouse (F16). */
	void MapHelmKeyboard(UGaspPlayerInput* Input, UInputMappingContext* Helm)
	{
		Helm->MapKey(Input->LookMouse, EKeys::Mouse2D);
		Helm->MapKey(Input->HelmStand, EKeys::E);
		Helm->MapKey(Input->HelmHold, EKeys::H);
		Helm->MapKey(Input->HelmMode, EKeys::M);
		Helm->MapKey(Input->HelmZoom, EKeys::MouseScrollUp);
		Helm->MapKey(Input->HelmZoom, EKeys::MouseScrollDown);
		Helm->MapKey(Input->HelmZoom, EKeys::Z);
		Helm->MapKey(Input->HelmReactor, EKeys::R);
		MapNegated(Helm, Input->HelmReactor, EKeys::F);
		Helm->MapKey(Input->HelmBurner, EKeys::SpaceBar);
		Helm->MapKey(Input->HelmVent, EKeys::V);
		Helm->MapKey(Input->HelmBallast, EKeys::B);
		Helm->MapKey(Input->HelmTarget, EKeys::W);
		MapNegated(Helm, Input->HelmTarget, EKeys::S);
		Helm->MapKey(Input->HelmGrapple, EKeys::LeftMouseButton);
		Helm->MapKey(Input->HelmReel, EKeys::RightMouseButton);
		Helm->MapKey(Input->HelmCut, EKeys::X);
		Helm->MapKey(Input->HelmEngineThrottle, EKeys::T);
		MapNegated(Helm, Input->HelmEngineThrottle, EKeys::G);
		MapNegated(Helm, Input->HelmEngineTurn, EKeys::A);
		Helm->MapKey(Input->HelmEngineTurn, EKeys::D);
		Helm->MapKey(Input->ShowControls, EKeys::Tab);
		Helm->MapKey(Input->ShowControls, EKeys::F1);
	}
}

UGaspPlayerInput* UGaspPlayerInput::Create(UObject* Outer)
{
	using namespace GaspPlayerInputImpl;
	UGaspPlayerInput* Input = NewObject<UGaspPlayerInput>(Outer, TEXT("GaspPlayerInput"));
	Input->Move = MakeAction(Input, TEXT("IA_Move"), EInputActionValueType::Axis2D);
	Input->Look = MakeAction(Input, TEXT("IA_Look"), EInputActionValueType::Axis2D);
	Input->LookMouse = MakeAction(Input, TEXT("IA_LookMouse"), EInputActionValueType::Axis2D);
	Input->Jump = MakeAction(Input, TEXT("IA_Jump"), EInputActionValueType::Boolean);
	Input->Crouch = MakeAction(Input, TEXT("IA_Crouch"), EInputActionValueType::Boolean);
	Input->Use = MakeAction(Input, TEXT("IA_Use"), EInputActionValueType::Boolean);
	Input->BuildWheel = MakeAction(Input, TEXT("IA_BuildWheel"), EInputActionValueType::Boolean);
	Input->BuildPlace = MakeAction(Input, TEXT("IA_BuildPlace"), EInputActionValueType::Boolean);
	Input->BuildRemove = MakeAction(Input, TEXT("IA_BuildRemove"), EInputActionValueType::Boolean);
	Input->BuildRotateLeft = MakeAction(Input, TEXT("IA_BuildRotateLeft"), EInputActionValueType::Boolean);
	Input->BuildRotateRight = MakeAction(Input, TEXT("IA_BuildRotateRight"), EInputActionValueType::Boolean);
	Input->BuildPutAway = MakeAction(Input, TEXT("IA_BuildPutAway"), EInputActionValueType::Boolean);
	Input->BuildScroll = MakeAction(Input, TEXT("IA_BuildScroll"), EInputActionValueType::Axis1D);
	for (int32 Index = 0; Index < NumberKeyCount; ++Index)
	{
		Input->BuildPick.Add(MakeAction(Input, *FString::Printf(TEXT("IA_BuildPick%d"), Index + 1), EInputActionValueType::Boolean));
	}
	Input->ShowControls = MakeAction(Input, TEXT("IA_ShowControls"), EInputActionValueType::Boolean);

	// The gamepad, exactly as F5, F7 and F12 left it.
	UInputMappingContext* Context = NewObject<UInputMappingContext>(Input, TEXT("IMC_OnFoot"));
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
	MapOnFootKeyboard(Input, Context);
	Input->OnFoot = Context;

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
	Input->HelmEngineThrottle = MakeAction(Input, TEXT("IA_HelmEngineThrottle"), EInputActionValueType::Axis1D);
	Input->HelmEngineTurn = MakeAction(Input, TEXT("IA_HelmEngineTurn"), EInputActionValueType::Axis1D);

	UInputMappingContext* Helm = NewObject<UInputMappingContext>(Input, TEXT("IMC_Helm"));
	MapStick(Helm, Input->Look, EKeys::Gamepad_Right2D);
	Helm->MapKey(Input->HelmStand, EKeys::Gamepad_FaceButton_Right);
	Helm->MapKey(Input->HelmHold, EKeys::Gamepad_FaceButton_Top);
	Helm->MapKey(Input->HelmZoom, EKeys::Gamepad_RightShoulder);
	Helm->MapKey(Input->HelmMode, EKeys::Gamepad_FaceButton_Left);
	Helm->MapKey(Input->HelmReactor, EKeys::Gamepad_DPad_Up);
	MapNegated(Helm, Input->HelmReactor, EKeys::Gamepad_DPad_Down);
	Helm->MapKey(Input->HelmBurner, EKeys::Gamepad_RightTriggerAxis);
	Helm->MapKey(Input->HelmVent, EKeys::Gamepad_LeftTriggerAxis);
	Helm->MapKey(Input->HelmBallast, EKeys::Gamepad_LeftShoulder);
	MapStick(Helm, Input->HelmTarget, EKeys::Gamepad_LeftY);
	Helm->MapKey(Input->HelmGrapple, EKeys::Gamepad_FaceButton_Bottom);
	Helm->MapKey(Input->HelmReel, EKeys::Gamepad_DPad_Right);
	Helm->MapKey(Input->HelmCut, EKeys::Gamepad_DPad_Left);
	Helm->MapKey(Input->HelmEngineThrottle, EKeys::Gamepad_LeftThumbstick);
	MapStick(Helm, Input->HelmEngineTurn, EKeys::Gamepad_LeftX);
	Helm->MapKey(Input->ShowControls, EKeys::Gamepad_Special_Left);
	MapHelmKeyboard(Input, Helm);
	Input->Helm = Helm;
	return Input;
}

TArray<FKey> GaspKeyboard::KeysFor(EGaspControl Control)
{
	switch (Control)
	{
	case EGaspControl::Move: return { EKeys::W, EKeys::A, EKeys::S, EKeys::D };
	case EGaspControl::Jump: return { EKeys::SpaceBar };
	case EGaspControl::Crouch: return { EKeys::C };
	case EGaspControl::Use: return { EKeys::E };
	case EGaspControl::Place: return { EKeys::LeftMouseButton };
	case EGaspControl::Remove: return { EKeys::RightMouseButton };
	case EGaspControl::Turn: return { EKeys::Z, EKeys::X };
	case EGaspControl::Pieces: return { EKeys::Q };
	case EGaspControl::PutAway: return { EKeys::G };
	case EGaspControl::PickPiece: return { EKeys::One, EKeys::Zero };
	case EGaspControl::ShowControls: return { EKeys::Tab };
	case EGaspControl::Reactor: return { EKeys::R, EKeys::F };
	case EGaspControl::Burner: return { EKeys::SpaceBar };
	case EGaspControl::Vent: return { EKeys::V };
	case EGaspControl::Ballast: return { EKeys::B };
	case EGaspControl::Hold: return { EKeys::H };
	case EGaspControl::HoldMode: return { EKeys::M };
	case EGaspControl::HoldTarget: return { EKeys::W, EKeys::S };
	case EGaspControl::Look: return { EKeys::Mouse2D };
	case EGaspControl::Zoom: return { EKeys::MouseScrollUp };
	case EGaspControl::Stand: return { EKeys::E };
	case EGaspControl::Grapple: return { EKeys::LeftMouseButton };
	case EGaspControl::Reel: return { EKeys::RightMouseButton };
	case EGaspControl::Cut: return { EKeys::X };
	case EGaspControl::EngineThrottle: return { EKeys::T, EKeys::G };
	case EGaspControl::EngineTurn: return { EKeys::A, EKeys::D };
	default: return {};
	}
}

bool GaspKeyboard::IsSeatedControl(EGaspControl Control)
{
	return Control >= EGaspControl::Reactor && Control != EGaspControl::Count;
}

FRotator GaspLook::ApplyStick(const FRotator& Current, const FVector2D& Stick, float DeltaSeconds, bool bInvertY)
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
	Result.Pitch = FMath::Clamp(FRotator::NormalizeAxis(Current.Pitch) + Curved.Y * (bInvertY ? -1.0 : 1.0) * PitchRate * DeltaSeconds, -PitchLimit, PitchLimit);
	Result.Roll = 0.0;
	return Result;
}

FRotator GaspLook::ApplyMouse(const FRotator& Current, const FVector2D& Delta, float DegreesPerCount, bool bInvertY)
{
	if (Delta.IsZero())
	{
		return Current;
	}
	// No curve and no time: the view turns with the hand, one-to-one.
	FRotator Result = Current;
	Result.Yaw = FRotator::NormalizeAxis(Current.Yaw + Delta.X * DegreesPerCount);
	Result.Pitch = FMath::Clamp(FRotator::NormalizeAxis(Current.Pitch) + Delta.Y * DegreesPerCount * (bInvertY ? -1.0 : 1.0), -PitchLimit, PitchLimit);
	Result.Roll = 0.0;
	return Result;
}

float GaspLook::GetMouseDegreesPerCount()
{
	return FMath::Max(0.f, GaspPlayerInputImpl::CVarMouseSensitivity.GetValueOnGameThread());
}

bool GaspLook::GetInvertMouseY()
{
	return GaspPlayerInputImpl::CVarInvertMouseY.GetValueOnGameThread();
}

bool GaspLook::GetInvertGamepadY()
{
	return GaspPlayerInputImpl::CVarInvertGamepadY.GetValueOnGameThread();
}
