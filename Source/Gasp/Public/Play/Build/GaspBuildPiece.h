// Building on the rig (backlog F7): one placed piece in the world, or the ghost that previews a placement.
//
// The actor builds its greybox look from its line in the piece table. A placed piece is attached to the rig's deck,
// so it rides along as the deck pitches and climbs, and blocks like the deck does. A ghost has no collision and is
// tinted green when the placement is allowed and red when it is not.

#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Play/Build/GaspBuildPieces.h"

#include "GaspBuildPiece.generated.h"

class UBoxComponent;
class UMaterialInstanceDynamic;
class UStaticMeshComponent;

UCLASS(NotPlaceable)
class GASP_API AGaspBuildPiece : public AActor
{
	GENERATED_BODY()

public:
	AGaspBuildPiece();

	/** Builds the look (and, unless a ghost, the collision) of a piece. Call once, right after spawning. */
	void Build(const FGaspPieceDef& Def, bool bInGhost);

	FName GetPieceId() const { return PieceId; }
	bool IsGhost() const { return bGhost; }

	/** Where the piece sits on the deck. Kept by the rig's build component. */
	const FGaspPlacement& GetPlacement() const { return Placement; }
	void SetPlacement(const FGaspPlacement& InPlacement) { Placement = InPlacement; }

	/** The rig build component's handle for this piece (0 for a ghost). */
	int32 GetHandle() const { return Handle; }
	void SetHandle(int32 InHandle) { Handle = InHandle; }

	/** Ghost tint: green when the placement is allowed, red when not. */
	void SetGhostValid(bool bValid);

	/** Shows a valve's state on its handwheel. */
	void SetIndicatorOn(bool bOn);

	/** F19: turns the engine's head to a yaw relative to the piece, degrees (nothing for other pieces). */
	void SetSwivelYaw(float Degrees);
	float GetSwivelYaw() const;
	/** F19: turns the propeller on by an angle, degrees. */
	void AddSpin(float Degrees);

	UBoxComponent* GetCollision() const { return Collision; }

	static const FLinearColor GhostValidColour;
	static const FLinearColor GhostInvalidColour;

private:
	UPROPERTY(VisibleAnywhere, Category = "Gasp")
	TObjectPtr<USceneComponent> PieceRoot;

	UPROPERTY(VisibleAnywhere, Category = "Gasp")
	TObjectPtr<UBoxComponent> Collision;

	/** F19: the engine's swivelling head and its propeller, or null. */
	UPROPERTY(Transient)
	TObjectPtr<USceneComponent> Swivel;

	UPROPERTY(Transient)
	TObjectPtr<USceneComponent> Spinner;

	UPROPERTY(Transient)
	TArray<TObjectPtr<UMaterialInstanceDynamic>> Materials;

	UPROPERTY(Transient)
	TArray<TObjectPtr<UMaterialInstanceDynamic>> IndicatorMaterials;

	FName PieceId;
	FGaspPlacement Placement;
	int32 Handle = 0;
	bool bGhost = false;
};
