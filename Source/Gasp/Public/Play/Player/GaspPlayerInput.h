// Player controls (backlog F5, keyboard and mouse added in F16), built in code so there is no input asset to keep in step.
//
//   Gamepad       Keyboard and mouse
//   Left stick    W A S D            move
//   Right stick   mouse              look
//   A (bottom)    Space              jump
//   B (right)     C or Left Ctrl     crouch, press to toggle
//   X (left)      E                  use: turn a valve (F7), start or stop the scoops or condensers (F18), take oxygen from a canister (F6), sit at the helm (F9)
//   Y (top)       Q                  hold for the build wheel (F7); the right stick or the mouse picks a piece (the
//                                    mouse wheel steps through them), letting go takes it
//   -             1 to 9, 0          pick that piece of the wheel straight away and take the tool out
//   RT / LT       left / right click build: place the ghost piece / remove the piece under the crosshair (F7)
//   LB / RB       Z / X              build: turn the ghost a quarter turn anticlockwise / clockwise (F7); with the tool
//                                    out and the wheel shut the mouse wheel turns it too (up anticlockwise)
//   D-pad down    G                  build: put the tool away (F7)
//   View          Tab or F1          hold to show the controls (F12)
//
// Seated at the helm (F9) a second mapping replaces this one; its buttons are listed in GaspHelmComponent.h, and its
// keys in MapHelmKeyboard (GaspPlayerInput.cpp): E stand up, R / F reactor up / down, Space burner, V vent, B dump
// ballast, H altitude hold, M hold mode, W / S hold target, mouse look, mouse wheel or Z zoom, left click grapple, right
// click (held) reel in, X cut the line, Tab or F1 the controls card; F19: T / G engine throttle up / down, A / D swing
// the engine left / right.
//
// Both mappings carry both devices; which one the HUD shows keys for is GaspInputDevice::Get(). The Steam Deck uses the
// gamepad buttons through Steam Input's gamepad layout; the gamepad mappings are unchanged from F5, F9, F10 and F12.

#pragma once

#include "CoreMinimal.h"
#include "InputCoreTypes.h"
#include "UObject/Object.h"

#include "GaspPlayerInput.generated.h"

class UInputAction;
class UInputMappingContext;

/** The player's input actions and the two mapping contexts (on foot, seated) that drive them. */
UCLASS()
class GASP_API UGaspPlayerInput : public UObject
{
	GENERATED_BODY()

public:
	/** Builds the actions and the mapping contexts. */
	static UGaspPlayerInput* Create(UObject* Outer);

	/** Stick dead zone, radial, as a fraction of full travel. */
	static constexpr float StickDeadZone = 0.18f;

	/** How many pieces the number keys can pick (1 to 9, then 0). */
	static constexpr int32 NumberKeyCount = 10;

	UPROPERTY()
	TObjectPtr<UInputAction> Move;

	/** The right stick: a rate, turned into degrees per second by GaspLook::ApplyStick. */
	UPROPERTY()
	TObjectPtr<UInputAction> Look;

	/** The mouse: a distance, turned into degrees by GaspLook::ApplyMouse. Kept apart from Look so neither scales the other. */
	UPROPERTY()
	TObjectPtr<UInputAction> LookMouse;

	UPROPERTY()
	TObjectPtr<UInputAction> Jump;

	UPROPERTY()
	TObjectPtr<UInputAction> Crouch;

	UPROPERTY()
	TObjectPtr<UInputAction> Use;

	/** F7 building: see GaspBuildToolComponent.h. */
	UPROPERTY()
	TObjectPtr<UInputAction> BuildWheel;

	UPROPERTY()
	TObjectPtr<UInputAction> BuildPlace;

	UPROPERTY()
	TObjectPtr<UInputAction> BuildRemove;

	UPROPERTY()
	TObjectPtr<UInputAction> BuildRotateLeft;

	UPROPERTY()
	TObjectPtr<UInputAction> BuildRotateRight;

	UPROPERTY()
	TObjectPtr<UInputAction> BuildPutAway;

	/** F16: the mouse wheel on foot, +1 up, -1 down: steps the open wheel, or turns the ghost with the tool out. */
	UPROPERTY()
	TObjectPtr<UInputAction> BuildScroll;

	/** F16: the number keys, 1 to 9 then 0, each picking that piece of the wheel. */
	UPROPERTY()
	TArray<TObjectPtr<UInputAction>> BuildPick;

	/** On foot: walking, looking, using and building, gamepad and keyboard and mouse. */
	UPROPERTY()
	TObjectPtr<UInputMappingContext> OnFoot;

	/** F9 helm, while seated: see GaspHelmComponent.h. The right stick and the mouse drive the camera's orbit. */
	UPROPERTY()
	TObjectPtr<UInputAction> HelmStand;

	UPROPERTY()
	TObjectPtr<UInputAction> HelmHold;

	UPROPERTY()
	TObjectPtr<UInputAction> HelmZoom;

	UPROPERTY()
	TObjectPtr<UInputAction> HelmMode;

	UPROPERTY()
	TObjectPtr<UInputAction> HelmReactor;

	UPROPERTY()
	TObjectPtr<UInputAction> HelmBurner;

	UPROPERTY()
	TObjectPtr<UInputAction> HelmVent;

	UPROPERTY()
	TObjectPtr<UInputAction> HelmBallast;

	UPROPERTY()
	TObjectPtr<UInputAction> HelmTarget;

	/** F10 tow, while seated: A fires the grapple, D-pad right reels in while held, D-pad left cuts the line. */
	UPROPERTY()
	TObjectPtr<UInputAction> HelmGrapple;

	UPROPERTY()
	TObjectPtr<UInputAction> HelmReel;

	UPROPERTY()
	TObjectPtr<UInputAction> HelmCut;

	/** F19 engine, while seated: L3 (T) steps the throttle up a quarter, from full back to off; G steps it down. Left
	 *  stick left/right (A, D) swings the engine round while held. */
	UPROPERTY()
	TObjectPtr<UInputAction> HelmEngineThrottle;

	UPROPERTY()
	TObjectPtr<UInputAction> HelmEngineTurn;

	/** F12: View held shows the controls (at the helm, the control card). Mapped in both contexts. */
	UPROPERTY()
	TObjectPtr<UInputAction> ShowControls;

	/** The seated mapping, used instead of OnFoot while at the helm. */
	UPROPERTY()
	TObjectPtr<UInputMappingContext> Helm;
};

/** The controls the HUD shows a key or button for. */
enum class EGaspControl : uint8
{
	// On foot
	Move,
	Jump,
	Crouch,
	Use,
	Place,
	Remove,
	Turn,
	Pieces,
	PutAway,
	/** The number keys (keyboard only: the gamepad picks pieces on the wheel). */
	PickPiece,
	ShowControls,
	// Seated
	Reactor,
	Burner,
	Vent,
	Ballast,
	Hold,
	HoldMode,
	HoldTarget,
	Look,
	Zoom,
	Stand,
	Grapple,
	Reel,
	Cut,
	/** F19: the engine's throttle, a step at a time (L3; T up, G down). */
	EngineThrottle,
	/** F19: swing the engine round (left stick left/right; A and D). */
	EngineTurn,
	Count
};

namespace GaspKeyboard
{
	/** The keyboard and mouse keys the HUD shows for a control, in the order it shows them (the mapping holds them all;
	 *  a test checks each is mapped to the control's action). */
	GASP_API TArray<FKey> KeysFor(EGaspControl Control);

	/** Whether a control belongs to the seated mapping. */
	GASP_API bool IsSeatedControl(EGaspControl Control);
}

namespace GaspLook
{
	/** Full-deflection turn rates, in degrees per second. */
	inline constexpr float YawRate = 160.f;
	inline constexpr float PitchRate = 110.f;

	/** Response curve: deflection is raised to this power, so small movements aim finely. */
	inline constexpr float CurveExponent = 1.8f;

	/** How far up and down the player can look, in degrees. */
	inline constexpr float PitchLimit = 85.f;

	/** Mouse look's default: degrees of turn per count of mouse movement (about 16 cm of mouse per full turn at 800 dpi). */
	inline constexpr float DefaultMouseDegreesPerCount = 0.07f;

	/** The view rotation after one frame of right-stick input (stick already past its dead zone, -1 to 1; up and right
	 *  positive, as the engine reports them). Stick up looks up and stick right turns right, unless bInvertY (F18). */
	GASP_API FRotator ApplyStick(const FRotator& Current, const FVector2D& Stick, float DeltaSeconds, bool bInvertY = false);

	/** The view rotation after a mouse move of Delta counts (up positive). Moving the mouse away from you looks up
	 *  unless bInvertY. */
	GASP_API FRotator ApplyMouse(const FRotator& Current, const FVector2D& Delta, float DegreesPerCount, bool bInvertY);

	/** Mouse look's settings: gasp.Input.MouseSensitivity (degrees per count) and gasp.Input.InvertMouseY (0). */
	GASP_API float GetMouseDegreesPerCount();
	GASP_API bool GetInvertMouseY();

	/** Stick look's setting: gasp.Input.InvertGamepadY (0). 1 makes pushing the right stick up look down (F18). */
	GASP_API bool GetInvertGamepadY();
}
