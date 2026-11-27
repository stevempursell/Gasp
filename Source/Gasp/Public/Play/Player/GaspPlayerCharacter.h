// The first-person player (backlog F5).
//
// Unreal's character movement does the walking. The rig is a moving base, so a player on the deck is carried with
// it, position and heading, and walks relative to it: the deck is the reference frame. The body stays upright in the
// world while the deck pitches and rolls under it, as a person's would.
//
// The view leans a little with the deck (DeckTiltInView), smoothed, so the tilt reads without making anyone sick.
// That lean is camera only; it never touches movement or the rig.

#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Character.h"

#include "GaspPlayerCharacter.generated.h"

class UCameraComponent;
class UGaspPlayerInput;
class UGaspTetherComponent;
class UGaspVitalsComponent;
class UGaspBuildToolComponent;
class UGaspHelmComponent;
class AGaspO2Canister;
struct FInputActionValue;
struct FInputActionInstance;

UCLASS()
class GASP_API AGaspPlayerCharacter : public ACharacter
{
	GENERATED_BODY()

public:
	AGaspPlayerCharacter();

	/** Walking and crouching speeds, in cm/s. */
	static constexpr float WalkSpeed = 400.f;
	static constexpr float CrouchSpeed = 180.f;

	/** How much of the deck's tilt the view takes on, 0 to 1. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Gasp|View", meta = (ClampMin = 0, ClampMax = 1))
	float DeckTiltInView = 0.3f;

	/** Time constant of the view's lean, in seconds. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Gasp|View", meta = (ClampMin = 0))
	float DeckTiltSmoothing = 0.4f;

	UCameraComponent* GetCamera() const { return Camera; }
	UGaspTetherComponent* GetTether() const { return Tether; }
	UGaspVitalsComponent* GetVitals() const { return Vitals; }
	UGaspBuildToolComponent* GetBuildTool() const { return BuildTool; }
	UGaspHelmComponent* GetHelm() const { return Helm; }

	/** Swaps the gamepad mapping between walking and seated at the helm (F9). The helm component calls this. */
	void SetHelmControls(bool bSeated);

	/** The oxygen canister the crosshair is on, in reach (F17: along the same view as the valve trace), or nullptr. */
	AGaspO2Canister* FindCanisterInReach() const;

	/** Uses the canister in reach, if any (the X button). Returns the kg of oxygen taken. */
	double UseCanisterInReach();

	/** Moves by a left-stick value (already past the dead zone), relative to where the view faces. */
	void ApplyMoveStick(const FVector2D& Stick);

	/** Moves by a left-stick value relative to a given view yaw, in degrees. Used without a controller (tests). */
	void ApplyMoveStickAtYaw(const FVector2D& Stick, float ViewYaw);

	/** Turns the view by a right-stick value over one frame. */
	void ApplyLookStick(const FVector2D& Stick, float DeltaSeconds);

	/** Turns the view by a mouse move, in counts (F16): gasp.Input.MouseSensitivity degrees a count, not inverted by default. */
	void ApplyLookMouse(const FVector2D& Delta);

	void ToggleCrouch();

	/** The current lean of the view, as a world rotation. */
	FQuat GetViewTilt() const { return ViewTilt; }

	/** F12: View is held (the HUD shows the controls). Tests may set it. */
	bool IsShowControlsHeld() const { return bShowControlsHeld; }
	void SetShowControlsHeld(bool bHeld) { bShowControlsHeld = bHeld; }

	virtual void Tick(float DeltaSeconds) override;
	virtual void OnStartCrouch(float HalfHeightAdjust, float ScaledHalfHeightAdjust) override;
	virtual void OnEndCrouch(float HalfHeightAdjust, float ScaledHalfHeightAdjust) override;
	virtual void NotifyControllerChanged() override;
	virtual void SetupPlayerInputComponent(UInputComponent* PlayerInputComponent) override;

private:
	void OnMove(const FInputActionValue& Value);
	void OnLook(const FInputActionValue& Value);
	void OnLookMouse(const FInputActionValue& Value);
	void OnBuildScroll(const FInputActionValue& Value);
	void OnJumpPressed(const FInputActionValue& Value);
	void OnJumpReleased(const FInputActionValue& Value);
	void OnCrouch(const FInputActionValue& Value);
	void OnUse(const FInputActionValue& Value);
	// F9 helm, while seated.
	void OnHelmStand(const FInputActionValue& Value);
	void OnHelmHold(const FInputActionValue& Value);
	void OnHelmZoom(const FInputActionValue& Value);
	void OnHelmMode(const FInputActionValue& Value);
	void OnHelmReactor(const FInputActionValue& Value);
	void OnHelmBurner(const FInputActionValue& Value);
	void OnHelmVent(const FInputActionValue& Value);
	void OnHelmBallast(const FInputActionValue& Value);
	void OnHelmTarget(const FInputActionValue& Value);
	void OnHelmGrapple(const FInputActionValue& Value);
	void OnHelmReel(const FInputActionValue& Value);
	void OnHelmCut(const FInputActionValue& Value);
	/** A held helm control let go: it counts as zero. */
	void OnHelmReleased(const FInputActionInstance& Instance);

	void UpdateViewTilt(float DeltaSeconds);
	void UpdateEyeHeight(float DeltaSeconds);

	UPROPERTY(VisibleAnywhere, Category = "Gasp")
	TObjectPtr<UCameraComponent> Camera;

	UPROPERTY(VisibleAnywhere, Category = "Gasp")
	TObjectPtr<UGaspTetherComponent> Tether;

	UPROPERTY(VisibleAnywhere, Category = "Gasp")
	TObjectPtr<UGaspVitalsComponent> Vitals;

	UPROPERTY(VisibleAnywhere, Category = "Gasp")
	TObjectPtr<UGaspBuildToolComponent> BuildTool;

	UPROPERTY(VisibleAnywhere, Category = "Gasp")
	TObjectPtr<UGaspHelmComponent> Helm;

	/** The helm's outside camera (F9): inactive until the player sits at the helm. */
	UPROPERTY(VisibleAnywhere, Category = "Gasp")
	TObjectPtr<UCameraComponent> RigCamera;

	UPROPERTY(Transient)
	TObjectPtr<UGaspPlayerInput> Input;

	FQuat ViewTilt = FQuat::Identity;
	bool bShowControlsHeld = false;
};
