// The player's suit vitals (backlog F6): oxygen, suit temperature, battery, water and health.
//
// Sits on the player character. Each frame it works out what the player is doing (resting, moving over the deck, or
// in the air), reads the air outside from the atmosphere model at the rig's altitude, and advances the vitals model
// (FGaspSuitVitals) on its fixed step. Machines (F8) and the HUD (F12) read the numbers from here.
//
// Out of water slows the player down. A death logs its cause and, until F13 brings real failure and restart, puts
// the player back on the rig's clip point with full vitals.
//
// The rig's altitude is its world Z in game metres (cm / 100); the atmosphere model is asked at that times
// BuoyancyTuning::GameToModelAltitudeScale, as the buoyancy core (F2) does.

#pragma once

#include "CoreMinimal.h"
#include "Components/ActorComponent.h"
#include "Play/Vitals/GaspSuitVitals.h"

#include "GaspVitalsComponent.generated.h"

class ACharacter;
class AGaspRig;

UCLASS(ClassGroup = (Gasp), meta = (BlueprintSpawnableComponent))
class GASP_API UGaspVitalsComponent : public UActorComponent
{
	GENERATED_BODY()

public:
	UGaspVitalsComponent();

	/** The model: read anything from here. */
	const FGaspSuitVitals& GetVitals() const { return Vitals; }

	/** For tests and debugging: change the model directly. */
	FGaspSuitVitals& GetMutableVitals() { return Vitals; }

	/** What the player was doing on the last frame. */
	EGaspActivity GetActivity() const { return Activity; }

	/** The air outside on the last frame. */
	const FGaspAmbient& GetAmbient() const { return Ambient; }

	/** Uses a fixed ambient instead of the atmosphere model (tests). */
	void SetAmbientOverride(const FGaspAmbient& InAmbient) { AmbientOverride = InAmbient; }
	void ClearAmbientOverride() { AmbientOverride.Reset(); }

	/** How many times the player has died and been put back. */
	int32 GetDeathCount() const { return DeathCount; }
	EGaspDeathCause GetLastDeathCause() const { return LastDeathCause; }

	/** Puts oxygen into the suit, up to its capacity. Returns the kg taken. */
	double AddOxygen(double Kilograms) { return Vitals.AddOxygen(Kilograms); }

	/** What a character is doing, from its movement: airborne, moving over its base faster than the threshold, or at rest. */
	static EGaspActivity ClassifyActivity(const ACharacter& Character);

	/** The air at an actor's altitude (world Z, cm), from the atmosphere model. */
	static FGaspAmbient SampleAmbientAt(double WorldZ);

	/** Puts the player back on the rig's clip point with full vitals. Called after a death. */
	void Respawn();

	virtual void BeginPlay() override;
	virtual void TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction) override;

private:
	ACharacter* GetCharacter() const;
	AGaspRig* FindRig() const;
	void ApplySpeedFactor();

	FGaspSuitVitals Vitals;
	EGaspActivity Activity = EGaspActivity::Rest;
	FGaspAmbient Ambient;
	TOptional<FGaspAmbient> AmbientOverride;

	int32 DeathCount = 0;
	EGaspDeathCause LastDeathCause = EGaspDeathCause::None;

	/** The character's normal speeds, taken at BeginPlay, so impairment can scale them. */
	float BaseWalkSpeed = 0.f;
	float BaseCrouchSpeed = 0.f;
	double AppliedSpeedFactor = 1.0;
};
