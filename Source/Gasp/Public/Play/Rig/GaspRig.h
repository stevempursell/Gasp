// The greybox rig (backlog F5): a 20 x 12 m deck with railings and a small cabin, moved through the sky by a rig
// motion source.
//
// The actor's origin is the middle of the deck's top surface; X points to the bow, Y to starboard, Z up. Everything
// on the rig is rigid and moves with the actor, and the player stands on it as a moving base, so the deck is the
// player's reference frame.
//
// The rig reads its motion source and smooths what it gets before moving (the visual bob and tilt). Nothing flows
// back the other way: the rig never writes to its source.

#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"

#include "GaspRig.generated.h"

class UBoxComponent;
class AGaspO2Canister;
class AGaspHelm;
class UGaspRigBuildComponent;
class UGaspRigSimComponent;
class UGaspTowComponent;
class UGaspRigMotionSource;
class UStaticMeshComponent;

UCLASS()
class GASP_API AGaspRig : public AActor
{
	GENERATED_BODY()

public:
	AGaspRig();

	/** Deck size, in cm. */
	static constexpr float DeckLength = 2000.f;
	static constexpr float DeckWidth = 1200.f;
	static constexpr float DeckThickness = 40.f;
	static constexpr float RailHeight = 110.f;

	/** The gap in the port railing (a gate for a future ladder), as deck-local X from and to, in cm. */
	static constexpr float GateFromX = -800.f;
	static constexpr float GateToX = -600.f;

	/** What drives the rig. The scripted F5 test motion unless bUseSimulation swaps in the simulation at play (F8). */
	UPROPERTY(EditAnywhere, Instanced, BlueprintReadOnly, Category = "Rig")
	TObjectPtr<UGaspRigMotionSource> MotionSource;

	/**
	 * F8: in a game, the rig flies on its own simulation (UGaspSimRigMotion), starting at its heated float altitude
	 * with the starter pieces placed. False keeps MotionSource (the scripted motion: tests). Holding the scripted
	 * motion with gasp.Rig.HoldTime also keeps it, so the F5-F7 captures photograph the same poses as before.
	 */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Rig")
	bool bUseSimulation = true;

	/** Time constant of the smoothing between the motion source and the deck, in seconds. 0 follows it exactly. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Rig", meta = (ClampMin = 0))
	float SmoothingTime = 0.1f;

	/** The tether's clip point, in deck-local cm (on the deck surface). */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Rig")
	FVector ClipPointLocal = FVector(300.f, 0.f, 0.f);

	/** Where oxygen canisters stand on the deck at play, deck-local cm (F6 greybox: a row just ahead of the player start). */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Rig")
	TArray<FVector> O2CanisterSpots = { FVector(-250.f, 60.f, 0.f), FVector(-250.f, 120.f, 0.f), FVector(-250.f, 180.f, 0.f) };

	/** The canisters this rig placed, in O2CanisterSpots order. */
	const TArray<TObjectPtr<AGaspO2Canister>>& GetO2Canisters() const { return O2Canisters; }

	/** Where the helm stands at play, deck-local cm, facing the bow (F9 greybox: port of the centre line, just aft
	 *  of the cabin). */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Rig")
	FVector HelmSpot = FVector(330.f, -120.f, 0.f);

	/** The helm this rig placed at play (game worlds only), or nullptr. */
	AGaspHelm* GetHelm() const { return Helm; }

	/**
	 * Shows or hides the greybox envelope (F9). It is drawn where the simulation has it: a sphere of the envelope's
	 * volume about its centre of lift. Hidden in first person for now, since that sphere's bottom would sit 1.2 m
	 * over the deck; the helm's outside camera shows it.
	 */
	void SetEnvelopeShown(bool bShown);
	bool IsEnvelopeShown() const;

	virtual void PostInitializeComponents() override;
	virtual void BeginPlay() override;
	virtual void Tick(float DeltaSeconds) override;

	/** Where the rig was placed in the map, before its motion source took over. */
	FTransform GetPlacedTransform() const { return PlacedTransform; }

	/** True when a world point was over the deck where the rig was placed (within a margin, at any height). */
	bool WasPlacedOver(const FVector& WorldPoint, float Margin = 0.f) const;

	/**
	 * Takes a transform placed relative to the rig in the map (a player start on its deck, say) to where it is now
	 * that the rig has moved. Only the yaw of the rotation is kept, so a character stays upright.
	 */
	FTransform CarryFromPlaced(const FTransform& PlacedWorldTransform) const;

	/** The deck frame in world space (no scale). */
	FTransform GetDeckTransform() const;

	FVector DeckToWorld(const FVector& LocalPoint) const;
	FVector WorldToDeck(const FVector& WorldPoint) const;
	FVector GetClipPointWorld() const { return DeckToWorld(ClipPointLocal); }

	/** True when a deck-local point lies over the deck's floor (inside its outline, at any height). */
	static bool IsOverDeck(const FVector& LocalPoint, float Margin = 0.f);

	/** World velocity of a world point carried by the rig, in cm/s, from the last frame's move. */
	FVector GetPointVelocity(const FVector& WorldPoint) const;

	FVector GetLinearVelocity() const { return LinearVelocity; }
	FVector GetAngularVelocityRadians() const { return AngularVelocity; }

	/** What has been built on the rig, and the rig's plumbing (F7). */
	UGaspRigBuildComponent* GetBuild() const { return Build; }

	/** The rig's simulation (F8): plumbing, heat and buoyancy, with every mass on the rig. */
	UGaspRigSimComponent* GetRigSim() const { return RigSim; }

	/** The salvage tow (F10): the winch, its line and the wreck it is after. */
	UGaspTowComponent* GetTow() const { return Tow; }

	/**
	 * Deck-frame boxes that building must keep clear of: the railing panels, the cabin and the oxygen canisters.
	 * Read from the rig's own collision boxes, so it follows any change to the rig.
	 */
	TArray<FBox> GetBuildObstacles() const;

	/**
	 * Masses added to the rig, by key (F7: one per placed piece, keyed by its build handle), each at a deck-frame
	 * point. A simple list for now; F8 feeds it to FRigBuoyancy.
	 */
	struct FPointMass
	{
		FVector DeckLocation = FVector::ZeroVector;
		double Kg = 0.0;
	};
	void SetPointMass(int32 Key, const FVector& DeckLocation, double Kg);
	void RemovePointMass(int32 Key);
	const TMap<int32, FPointMass>& GetPointMasses() const { return PointMasses; }
	/** Sum of the point masses, kg. */
	double GetAddedMassKg() const;

	/** The rig nearest a point, or nullptr when the world has none. */
	static AGaspRig* FindNearestRig(const UWorld* World, const FVector& Point);

	/** Moves the rig on by one frame. Tick calls this. */
	void StepRig(float DeltaSeconds);

private:
	UBoxComponent* AddCollisionBox(FName Name, const FVector& Centre, const FVector& HalfSize);
	UStaticMeshComponent* AddVisualBox(FName Name, const FVector& Centre, const FVector& HalfSize, UMaterialInterface* Material);

	void StartMotion();
	void PlaceO2Canisters();
	void PlaceHelm();

	UPROPERTY(VisibleAnywhere, Category = "Rig")
	TObjectPtr<UStaticMeshComponent> Envelope;

	UPROPERTY(Transient)
	TObjectPtr<AGaspHelm> Helm;

	UPROPERTY(VisibleAnywhere, Category = "Rig")
	TObjectPtr<USceneComponent> DeckRoot;

	UPROPERTY(VisibleAnywhere, Category = "Rig")
	TObjectPtr<UGaspRigBuildComponent> Build;

	UPROPERTY(VisibleAnywhere, Category = "Rig")
	TObjectPtr<UGaspRigSimComponent> RigSim;

	UPROPERTY(VisibleAnywhere, Category = "Rig")
	TObjectPtr<UGaspTowComponent> Tow;

	UPROPERTY(Transient)
	TArray<TObjectPtr<AGaspO2Canister>> O2Canisters;

	TMap<int32, FPointMass> PointMasses;

	FTransform PlacedTransform = FTransform::Identity;

	FVector LinearVelocity = FVector::ZeroVector;
	FVector AngularVelocity = FVector::ZeroVector;
	bool bStarted = false;
};
