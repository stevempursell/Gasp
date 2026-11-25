// Building on the rig (backlog F7): what has been built on a rig, and the rules for building there.
//
// Lives on AGaspRig. It owns the placed pieces and the rig's plumbing, an F3 FFluidSystem:
// - Placing a piece that carries fluid adds its volume(s) to the plumbing, and every end that meets a free end of a
//   piece already placed (same point, facing the other way) is joined, so connected pipes, tanks and scoops form one
//   F3 network. A valve is two volumes with an F3 valve between them; it is placed open.
// - Removing a piece calls F3's DeconstructPiece for each of its volumes: the piece's share of the fluid goes to the
//   sink GaspBuild::RemovedSink(), the rest stays in the pipes on either side (split by volume share, per F3), and
//   nothing is orphaned.
// - Every placed piece registers its mass (dry plus its share of the fluid) with the rig's point-mass list
//   (AGaspRig::SetPointMass). Feeding that list into FRigBuoyancy is F8's.
//
// The plumbing steps with the frame (F3's fixed step) and takes the rig's altitude for its scoops.

#pragma once

#include "CoreMinimal.h"
#include "Components/ActorComponent.h"
#include "Play/Build/GaspBuildPieces.h"
#include "Sim/GaspFluids.h"

#include "GaspRigBuildComponent.generated.h"

class AGaspBuildPiece;
class AGaspRig;

/** One placed piece's link to the plumbing. */
struct FGaspPlacedPiece
{
	int32 Handle = 0;
	TWeakObjectPtr<AGaspBuildPiece> Actor;
	FGaspPlacement Placement;
	/** F3 piece id behind each port (a pipe's ports share one; a valve's two differ). Empty for a frame. */
	TArray<int32> PortFluidPieces;
	/** Handle of the piece each port is joined to, or 0 when the end is free. */
	TArray<int32> PortLinks;
	/** Every F3 piece this piece owns. */
	TArray<int32> FluidPieces;
	int32 ValveId = 0;
	bool bValveOpen = false;
	int32 ScoopId = 0;
};

UCLASS(ClassGroup = (Gasp))
class GASP_API UGaspRigBuildComponent : public UActorComponent
{
	GENERATED_BODY()

public:
	UGaspRigBuildComponent();

	/**
	 * Checks a placement. ExtraBlockers are deck-frame boxes that must stay clear too (the player).
	 */
	EGaspBuildCheck CheckPlacement(const FGaspPlacement& Placement, TConstArrayView<FBox> ExtraBlockers = {}) const;

	/**
	 * Where a piece goes when aimed at a deck-frame point: onto the nearest free end within GaspBuild::EndSnapRadius
	 * (turning it if it must, starting from Turns, so one of its ends faces that end), or else onto the grid.
	 */
	FGaspPlacement SnapPlacement(FName PieceId, const FVector& DeckPoint, int32 Turns) const;

	/** Places a piece if the placement is allowed. Returns the new piece, or nullptr. */
	AGaspBuildPiece* Place(const FGaspPlacement& Placement, TConstArrayView<FBox> ExtraBlockers = {}, EGaspBuildCheck* OutCheck = nullptr);

	/**
	 * Removes a placed piece, deconstructing its fluid volumes into GaspBuild::RemovedSink(). Refuses (false) a frame
	 * that something stands on, or whose removal would cut other frames off from the deck.
	 */
	bool Remove(AGaspBuildPiece* Piece);

	/** True when a piece can be removed now (see Remove). */
	bool CanRemove(const AGaspBuildPiece* Piece) const;

	/** The nearest placed piece a deck-frame ray hits within a distance, or nullptr. */
	AGaspBuildPiece* FindPieceAlongRay(const FVector& DeckOrigin, const FVector& DeckDirection, double MaxDistance) const;

	/** Opens or closes a placed valve. False if the piece is not a valve. */
	bool SetValveOpen(AGaspBuildPiece* Piece, bool bOpen);
	bool IsValveOpen(const AGaspBuildPiece* Piece) const;

	int32 GetPieceCount() const { return Placed.Num(); }
	TArray<AGaspBuildPiece*> GetPieces() const;
	const FGaspPlacedPiece* FindPlaced(const AGaspBuildPiece* Piece) const;
	const FGaspPlacedPiece* FindPlacedByHandle(int32 Handle) const;

	/** Free ends of every placed piece, deck frame: location and outward direction. */
	void GetFreePorts(TArray<TPair<FVector, FVector>>& OutPorts) const;

	/** The rig's plumbing. Mutable so F8 (and the tests) can run scoops, valves and heat through F3's own API. */
	Gasp::Sim::FFluidSystem& GetFluids() { return Fluids; }
	const Gasp::Sim::FFluidSystem& GetFluids() const { return Fluids; }

	/** A piece's mass now: dry plus its share of the fluid, kg. */
	double GetPieceMass(const FGaspPlacedPiece& Piece) const;

	/** Writes every piece's mass to the rig's point-mass list. Runs every tick. */
	void UpdateMasses();

	virtual void TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction) override;
	virtual void EndPlay(const EEndPlayReason::Type EndPlayReason) override;

private:
	AGaspRig* GetRig() const;
	FGaspPlacedPiece* FindPlacedMutable(int32 Handle);
	/** True when a deck-frame floor point is over the deck or a placed frame. */
	bool IsFloorAt(const FVector& DeckPoint, int32 IgnoreHandle = 0) const;
	/** True when every frame still touches the deck through other frames once IgnoreHandle is gone. */
	bool FramesStayConnectedWithout(int32 IgnoreHandle) const;

	TArray<FGaspPlacedPiece> Placed;
	Gasp::Sim::FFluidSystem Fluids;
	int32 NextHandle = 1;
};
