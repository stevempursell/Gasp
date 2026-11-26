// Player controls (backlog F5): gamepad only, built in code so there is no input asset to keep in step.
//
//   Left stick    move
//   Right stick   look
//   A (bottom)    jump
//   B (right)     crouch, press to toggle
//   X (left)      use: turn a valve in reach (F7), or take oxygen from a canister in reach (F6)
//   Y (top)       hold for the build wheel (F7); the right stick picks a piece, letting go takes it
//   RT / LT       build: place the ghost piece / remove the piece under the crosshair (F7)
//   LB / RB       build: turn the ghost a quarter turn anticlockwise / clockwise (F7)
//   D-pad down    build: put the tool away (F7)
//   X             also: sit at the helm in reach (F9)
//
// Seated at the helm (F9) a second mapping replaces this one; its buttons are listed in GaspHelmComponent.h.
//
// Steam Deck: the same buttons through Steam Input's gamepad layout. Nothing needs a mouse or a keyboard.

#pragma once

#include "CoreMinimal.h"
#include "UObject/Object.h"

#include "GaspPlayerInput.generated.h"

class UInputAction;
class UInputMappingContext;

/** The player's input actions and the gamepad mapping that drives them. */
UCLASS()
class GASP_API UGaspPlayerInput : public UObject
{
	GENERATED_BODY()

public:
	/** Builds the actions and the gamepad mapping context. */
	static UGaspPlayerInput* Create(UObject* Outer);

	/** Stick dead zone, radial, as a fraction of full travel. */
	static constexpr float StickDeadZone = 0.18f;

	UPROPERTY()
	TObjectPtr<UInputAction> Move;

	UPROPERTY()
	TObjectPtr<UInputAction> Look;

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

	UPROPERTY()
	TObjectPtr<UInputMappingContext> Gamepad;

	/** F9 helm, while seated: see GaspHelmComponent.h. The right stick drives Look (the camera's orbit). */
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

	/** F12: View held shows the controls (at the helm, the control card). Mapped in both contexts. */
	UPROPERTY()
	TObjectPtr<UInputAction> ShowControls;

	/** The seated mapping, used instead of Gamepad while at the helm. */
	UPROPERTY()
	TObjectPtr<UInputMappingContext> Helm;
};

namespace GaspLook
{
	/** Full-deflection turn rates, in degrees per second. */
	inline constexpr float YawRate = 160.f;
	inline constexpr float PitchRate = 110.f;

	/** Response curve: deflection is raised to this power, so small movements aim finely. */
	inline constexpr float CurveExponent = 1.8f;

	/** How far up and down the player can look, in degrees. */
	inline constexpr float PitchLimit = 85.f;

	/** The view rotation after one frame of right-stick input (stick already past its dead zone, -1 to 1). */
	GASP_API FRotator ApplyStick(const FRotator& Current, const FVector2D& Stick, float DeltaSeconds);
}
