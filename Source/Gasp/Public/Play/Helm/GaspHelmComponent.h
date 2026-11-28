// Flying the rig from the helm (backlog F9), on the player.
//
// X at the helm sits the player down and switches to an outside camera that orbits the whole rig and its envelope
// (in the style of Space Engineers). B stands up again, beside the seat, in first person. The suit's vitals keep
// running while seated (the player rests).
//
// Seated controls (the walking and building buttons are off while seated; keyboard and mouse from F16):
//   Right stick        mouse              orbit the camera round the rig
//   RB                 wheel or Z         zoom: near, middle, far, and round again
//   D-pad up / down    R / F              reactor throttle up / down, while held (25% a second)
//   RT                 Space              burner, as far as the trigger is pulled (a key: fully), while held
//   LT                 V                  crown vent, as far as the trigger is pulled (a key: fully), while held
//   LB                 B                  ballast dump, open while held
//   Y                  H                  altitude hold on / off (on: holds the altitude the rig is at)
//   X                  M                  altitude hold mode: normal, economy, and round again (with hold on or off)
//   Left stick up/down W / S              move the altitude hold's target up / down (up to 2 m a second)
//   A                  left click         fire the tow grapple at the wreck, if it is in range (F10)
//   D-pad right        right click (held) reel the tow line in, while held (F10)
//   D-pad left         X                  cut the tow line (F10)
//   B                  E                  stand up
//   L3                 T / G              F19: engine throttle up (from full back to off) / down, a quarter a press
//   Left stick l/r     A / D              F19: swing the engine round, while held (60 degrees a second)
// The controls work on the rig's simulation through the same calls as the gasp.Rig.* console commands. While a
// control is held it is the player's: the altitude hold leaves it alone until it is let go (Sim/GaspAltitudeHold.h).
// Letting go of the burner or the vent shuts it (the hold may open it again).
//
// Steam Deck: the same buttons through Steam Input's gamepad layout.

#pragma once

#include "CoreMinimal.h"
#include "Components/ActorComponent.h"

#include "GaspHelmComponent.generated.h"

class AGaspHelm;
class AGaspRig;
class UCameraComponent;
class UGaspRigSimComponent;

namespace Gasp::Sim { class FRigSim; }

namespace GaspHelmTuning
{
	/** Reactor throttle change while the D-pad is held, per second. */
	inline constexpr double ReactorRate = 0.25;
	/** Target change at full stick, game m per second. */
	inline constexpr double TargetRate = 2.0;
	/** Trigger travel below which the burner or vent counts as let go. */
	inline constexpr float TriggerDeadZone = 0.05f;
	/** The camera orbits this point, deck-frame cm: on the centre line, between the deck and the envelope. */
	inline const FVector OrbitFocus(0.0, 0.0, 1500.0);
	/** Orbit distances, cm, near to far: the whole rig and its 58 m envelope in view from the middle one. */
	inline constexpr float ZoomDistances[] = { 9000.f, 14000.f, 22000.f };
	inline constexpr int32 ZoomLevelCount = UE_ARRAY_COUNT(ZoomDistances);
	inline constexpr int32 DefaultZoom = 1;
	/** Orbit pitch limits, degrees (the camera may look up at the envelope from a little below the deck). */
	inline constexpr float OrbitPitchMin = -75.f;
	inline constexpr float OrbitPitchMax = 20.f;
	/** The view on sitting down: from behind and above the stern quarter, degrees from the rig's heading. */
	inline constexpr float StartOrbitYaw = 35.f;
	inline constexpr float StartOrbitPitch = -15.f;
	inline constexpr float CameraFieldOfView = 70.f;
}

UCLASS(ClassGroup = (Gasp))
class GASP_API UGaspHelmComponent : public UActorComponent
{
	GENERATED_BODY()

public:
	UGaspHelmComponent();

	// --- Sitting ------------------------------------------------------------------------------------------------

	/** Sits at a helm: the player is placed on its seat and the view switches to the rig camera. */
	bool Sit(AGaspHelm* Helm);
	/** Sits at the helm in reach (X), if any. */
	bool SitAtHelmInReach();
	/** Stands up beside the seat, back in first person. */
	void Stand();
	bool IsSeated() const { return Helm.IsValid(); }
	AGaspHelm* GetHelm() const { return Helm.Get(); }
	AGaspRig* GetRig() const;
	/** The rig's simulation, while seated; else nullptr. */
	Gasp::Sim::FRigSim* GetSim() const;

	/** The outside camera (active only while seated). */
	UCameraComponent* GetRigCamera() const { return RigCamera; }
	int32 GetZoomLevel() const { return ZoomLevel; }
	void CycleZoom();

	// --- Seated controls (bound in AGaspPlayerCharacter; tests call them directly) --------------------------------

	/** D-pad: +1 up, -1 down, 0 let go. */
	void SetReactorInput(float Value) { ReactorInput = Value; }
	/** RT, 0-1. */
	void SetBurnerInput(float Value) { BurnerInput = Value; }
	/** LT, 0-1. */
	void SetVentInput(float Value) { VentInput = Value; }
	/** LB held. */
	void SetBallastInput(bool bHeld) { bBallastInput = bHeld; }
	/** Left stick up/down, -1 to 1. */
	void SetTargetInput(float Value) { TargetInput = Value; }
	float GetTargetInput() const { return TargetInput; }
	/** Y: altitude hold on (at the altitude now) or off. */
	void ToggleAltitudeHold();
	/** X: the altitude hold's next mode (Sim/GaspAltitudeHold.h, EHoldMode). */
	void CycleHoldMode();

	/** A: fires the rig's tow grapple (F10). */
	void FireGrapple();
	/** D-pad right held: reels the tow line in (F10). */
	void SetReelInput(bool bHeld);
	/** D-pad left: cuts the tow line (F10). */
	void CutTowLine();

	// --- F19: the engine ---------------------------------------------------------------------------------------

	/** L3 or T (+1): throttle up a quarter, and from full back to off; G (-1): down a quarter, stopping at off. The
	 *  throttle stays where it is set (standing up leaves the engine running). */
	void StepEngineThrottle(int32 Direction);
	/** Left stick left/right (A, D), -1 to 1: swings the engine round while held (EngineTuning::SwingRate). */
	void SetEngineTurnInput(float Value) { EngineTurnInput = Value; }
	float GetEngineTurnInput() const { return EngineTurnInput; }
	/** The engine's readout line while seated, or empty without an engine. */
	FString GetEngineReadoutLine() const;

	/** Applies the held controls for a frame. Ticking does this; tests may call it. */
	void ApplyControls(float DeltaSeconds);

	/** Readout lines while seated (the HUD shows them): altitude, target, climb, hold, and each control. */
	TArray<FString> GetReadoutLines() const;
	/** The control hints line while seated. */
	static FString GetHintLine();

	virtual void TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction) override;
	/** The character gives the helm its outside camera (made in its constructor). */
	void SetRigCamera(UCameraComponent* Camera) { RigCamera = Camera; }

private:
	void PlaceOnSeat();
	void UpdateRigCamera();

	UPROPERTY(Transient)
	TObjectPtr<UCameraComponent> RigCamera;

	TWeakObjectPtr<AGaspHelm> Helm;
	FRotator SavedControlRotation = FRotator::ZeroRotator;
	int32 ZoomLevel = GaspHelmTuning::DefaultZoom;

	float ReactorInput = 0.f;
	float BurnerInput = 0.f;
	float VentInput = 0.f;
	bool bBallastInput = false;
	float TargetInput = 0.f;
	float EngineTurnInput = 0.f;
	bool bBurnerWasHeld = false;
	bool bVentWasHeld = false;
	bool bBallastWasHeld = false;
	bool bAutoSatDone = false;
};
