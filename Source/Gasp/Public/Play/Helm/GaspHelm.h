// The helm (backlog F9): a greybox seat with a control console in front of it, on the deck. The player sits in it
// with X (as with an oxygen canister) to fly the rig from an outside camera; see GaspHelmComponent.h.
//
// The rig places one at play (AGaspRig::HelmSpot), riding the deck as the canisters do. The actor's origin is the
// middle of the seat's footprint on the deck; it faces its local +X, towards the console.

#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"

#include "GaspHelm.generated.h"

class AGaspRig;
class UStaticMeshComponent;

UCLASS()
class GASP_API AGaspHelm : public AActor
{
	GENERATED_BODY()

public:
	AGaspHelm();

	/** Seat height above the deck, cm. */
	static constexpr float SeatHeight = 45.f;
	/** Where the console's middle sits, ahead of the seat, cm (actor frame). */
	static constexpr float ConsoleAhead = 70.f;
	/** Footprint the helm keeps clear of building, actor-frame cm: seat and console. */
	static FBox GetFootprint();

	/** Where a seated player's capsule centre goes, in the helm's frame, cm. */
	static FVector GetSeatedCapsuleOffset(float CapsuleHalfHeight);

	/** Where a player who stands up is set down, in the helm's frame, cm: beside the seat, on the deck. */
	static FVector GetStandSpot() { return FVector(0.f, -90.f, 0.f); }

	/** The point the player looks at to use the helm: the console's middle, world space. */
	FVector GetAimPoint() const;

	/** The rig this helm rides (its owner). */
	AGaspRig* GetRig() const;

	/** The helm nearest the eyes within reach and inside the view cone (as for canisters), or nullptr. */
	static AGaspHelm* FindInReach(const UWorld* World, const FVector& EyeLocation, const FVector& ViewDirection);

	virtual void BeginPlay() override;

private:
	UStaticMeshComponent* AddBox(FName Name, const FVector& Centre, const FVector& HalfSize, const FLinearColor& Colour);

	UPROPERTY(VisibleAnywhere, Category = "Gasp")
	TArray<TObjectPtr<UStaticMeshComponent>> Boxes;

	TArray<FLinearColor> BoxColours;
};
