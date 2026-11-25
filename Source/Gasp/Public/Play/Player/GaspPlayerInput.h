// Player controls (backlog F5): gamepad only, built in code so there is no input asset to keep in step.
//
//   Left stick    move
//   Right stick   look
//   A (bottom)    jump
//   B (right)     crouch, press to toggle
//   X (left)      use: take oxygen from a canister in reach (F6)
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

	UPROPERTY()
	TObjectPtr<UInputMappingContext> Gamepad;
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
