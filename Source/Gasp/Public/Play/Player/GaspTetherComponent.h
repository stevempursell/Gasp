// The tether (backlog F5): if the player falls off the rig, it reels them back to the rig's clip point.
//
// It starts reeling when the player is falling and either drops TriggerDepth below the deck surface or has been
// falling for MaxFallSeconds. The reel runs in the deck's frame, so the player rides along with the rig while being
// pulled in: out past the deck edge, up to ClearanceHeight above the deck (over the rails and the cabin), across to
// above the clip point, then down onto the deck. Collision is off while reeling, then the player is set down on the
// deck moving with it.
//
// Worst case from the farthest edge: about 3.0 m up, 13 m across and 2 m down at ReelSpeed 8 m/s, so the reel takes
// under 3 s and the whole fall-and-return under 6 s. Gasp.Play.Tether.ReturnsToClip measures it.

#pragma once

#include "CoreMinimal.h"
#include "Components/ActorComponent.h"

#include "GaspTetherComponent.generated.h"

class AGaspRig;
class ACharacter;

UCLASS(ClassGroup = (Gasp), meta = (BlueprintSpawnableComponent))
class GASP_API UGaspTetherComponent : public UActorComponent
{
	GENERATED_BODY()

public:
	UGaspTetherComponent();

	/** Distance below the deck surface, in cm, past which a falling player is reeled in. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Tether", meta = (ClampMin = 0))
	float TriggerDepth = 200.f;

	/** A player falling this long, in seconds, is reeled in wherever they are. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Tether", meta = (ClampMin = 0.1))
	float MaxFallSeconds = 2.5f;

	/** Reel speed, in cm/s, and the time it takes to get up to speed. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Tether", meta = (ClampMin = 10))
	float ReelSpeed = 800.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Tether", meta = (ClampMin = 0))
	float ReelRampSeconds = 0.3f;

	/** Height above the deck the reel carries the player at, in cm: over the rails and the cabin. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Tether", meta = (ClampMin = 0))
	float ClearanceHeight = 300.f;

	/** How far outside the deck edge the reel brings the player up, in cm. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Tether", meta = (ClampMin = 0))
	float OutboardMargin = 80.f;

	/** The rig the player is clipped to. Found at BeginPlay (the nearest rig) unless set first. */
	UFUNCTION(BlueprintCallable, Category = "Tether")
	void SetRig(AGaspRig* InRig);

	AGaspRig* GetRig() const { return Rig.Get(); }

	UFUNCTION(BlueprintPure, Category = "Tether")
	bool IsReeling() const { return bReeling; }

	/** How many times the tether has reeled the player in. */
	int32 GetReelCount() const { return ReelCount; }

	/** Starts reeling now, if there is a rig. */
	void StartReel();

	virtual void BeginPlay() override;
	virtual void TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction) override;

private:
	void FinishReel();
	ACharacter* GetCharacter() const;

	TWeakObjectPtr<AGaspRig> Rig;

	bool bReeling = false;
	int32 ReelCount = 0;
	float FallSeconds = 0.f;
	float ReelSeconds = 0.f;

	/** The reel's path in deck-local cm, for the capsule's centre, and the point reached so far. */
	TArray<FVector> Waypoints;
	int32 NextWaypoint = 0;
	FVector ReelLocal = FVector::ZeroVector;
};
