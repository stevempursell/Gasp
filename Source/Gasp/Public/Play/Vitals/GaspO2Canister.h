// A greybox oxygen canister (backlog F6): the player uses it (X on the gamepad) to top up the suit.
//
// It holds GaspVitalsTuning::CanisterOxygen kg. Using it moves as much as the suit's tank has room for; whatever
// does not fit stays in the canister for next time. An empty canister turns grey and can't be used.
// The rig places a few on its deck at play (AGaspRig::O2CanisterSpots).

#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"

#include "GaspO2Canister.generated.h"

class UGaspVitalsComponent;
class UStaticMeshComponent;

UCLASS()
class GASP_API AGaspO2Canister : public AActor
{
	GENERATED_BODY()

public:
	AGaspO2Canister();

	/** Size of the greybox cylinder, cm. */
	static constexpr float Diameter = 25.f;
	static constexpr float Height = 60.f;

	/** Oxygen left, kg. */
	double GetOxygenKg() const { return OxygenKg; }
	bool IsEmpty() const { return OxygenKg <= 0.0; }

	/** Tops up a suit. Returns the kg moved; 0 when empty or the suit is full. */
	double UseOn(UGaspVitalsComponent& Vitals);

	/** The usable canister the crosshair is on (F17): the nearest whose body the view ray meets within reach, with
	 *  GaspVitalsTuning::CanisterAimSlack to spare round it, or nullptr. Being near one is not enough. */
	static AGaspO2Canister* FindInReach(const UWorld* World, const FVector& EyeLocation, const FVector& ViewDirection);

	/** How far along a ray (Start, Direction) it first meets a canister standing at a transform, its body grown by Slack
	 *  cm all round; unset if it misses or the canister is behind Start. */
	static TOptional<double> RayHitDistance(const FTransform& CanisterTransform, const FVector& Start, const FVector& Direction, double Slack = 0.0);

	virtual void BeginPlay() override;

private:
	void UpdateColour();

	UPROPERTY(VisibleAnywhere, Category = "Gasp")
	TObjectPtr<UStaticMeshComponent> Mesh;

	double OxygenKg = 0.0;
};
