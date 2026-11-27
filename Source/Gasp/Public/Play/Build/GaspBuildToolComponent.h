// Building on the rig (backlog F7): the player's build tool, driven from the gamepad (and from F16 the keyboard and
// mouse: Q wheel, the mouse or its wheel to pick, 1 to 0 to pick at once, left / right click place / remove, Z / X turn,
// G put away; see GaspPlayerInput.h).
//
//   Y (hold)        open the piece wheel; push the right stick towards a piece; let go of Y to pick it
//   Right trigger   place the ghost piece (green: allowed, red: refused)
//   Left trigger    remove the piece under the crosshair (its fluid goes back per F3)
//   LB / RB         turn the ghost a quarter turn anticlockwise / clockwise, seen from above
//   D-pad down      put the tool away
//   X               turn the valve under the crosshair (and still takes oxygen from a canister, F6)
//
// A, B and the sticks keep their F5 jobs; while the wheel is open the right stick picks instead of looking.
//
// The ghost goes where the crosshair meets the floor (the deck plane), within GaspBuild::Reach, snapped onto the
// nearest free pipe end or else onto the grid. All the rules live in the rig's UGaspRigBuildComponent.

#pragma once

#include "CoreMinimal.h"
#include "Components/ActorComponent.h"
#include "Play/Build/GaspBuildPieces.h"

#include "GaspBuildToolComponent.generated.h"

class AGaspBuildPiece;
class AGaspRig;
class UGaspRigBuildComponent;

UCLASS(ClassGroup = (Gasp))
class GASP_API UGaspBuildToolComponent : public UActorComponent
{
	GENERATED_BODY()

public:
	UGaspBuildToolComponent();

	// --- Gamepad actions (bound in AGaspPlayerCharacter) --------------------------------------------------------

	void WheelPressed();
	void WheelReleased();
	/** The right stick while the wheel is open. */
	void WheelStick(const FVector2D& Stick);
	/** F16: a mouse move while the wheel is open (counts, up positive). It moves a pointer from the wheel's middle; past the
	 *  wheel's dead zone (GaspBuild::WheelDeadZone of WheelMouseRadius), the piece it points at lights, as the stick would. */
	void WheelMouse(const FVector2D& Delta);
	/** F16: the mouse wheel while the wheel is open: lights the next piece clockwise (+1) or anticlockwise (-1). */
	void WheelStep(int32 Direction);
	/** F16: a number key: picks that piece (wheel order) and takes the tool out, closing the wheel if it was open. */
	void PickPiece(int32 Index);
	/** Mouse counts from the wheel's middle to its full reach. */
	static constexpr float WheelMouseRadius = 200.f;
	void RotateLeft();
	void RotateRight();
	void Place();
	void Remove();
	void PutAway();
	/** Toggles the valve under the crosshair, if any within GaspBuild::ValveReach. True if one was turned. */
	bool UseValveInReach();
	/** The valve under the crosshair within GaspBuild::ValveReach, if any, and whether it is open (the F12 use prompt). */
	AGaspBuildPiece* FindValveInReach(bool* bOutOpen = nullptr) const;
	/** F18: the placed piece under the crosshair within GaspBuild::ValveReach, if any (any kind: the prompt says what it
	 *  is, GaspPieceInfo.h). */
	AGaspBuildPiece* FindPieceInReach() const;
	/** F18: uses the piece under the crosshair (GaspPieceInfo::Use: a valve turns, scoops or condensers start or stop).
	 *  True if Use did something; false for a piece that only informs, or none. */
	bool UsePieceInReach();

	// --- State ----------------------------------------------------------------------------------------------------

	bool IsBuilding() const { return bBuilding; }
	bool IsWheelOpen() const { return bWheelOpen; }
	int32 GetSelectedIndex() const { return Selected; }
	const FGaspPieceDef* GetSelectedDef() const;
	/** The slice the stick points at while the wheel is open, or INDEX_NONE. */
	int32 GetWheelHighlight() const { return Highlight; }
	int32 GetTurns() const { return Turns; }

	/** True when the crosshair meets the floor in reach, so there is a ghost. */
	bool HasGhost() const { return bHasGhost; }
	const FGaspPlacement& GetGhostPlacement() const { return Ghost; }
	EGaspBuildCheck GetGhostCheck() const { return GhostCheck; }
	AGaspBuildPiece* GetGhostActor() const { return GhostActor.Get(); }

	/** The placed piece under the crosshair, which the left trigger would remove. */
	AGaspBuildPiece* GetTargetPiece() const { return Target.Get(); }

	/** The last piece placed and whether the last remove worked, for feedback. */
	AGaspBuildPiece* GetLastPlaced() const { return LastPlaced.Get(); }
	bool GetLastRemoveWorked() const { return bLastRemoveWorked; }

	AGaspRig* GetRig() const;
	UGaspRigBuildComponent* GetRigBuild() const;

	// --- Aim ------------------------------------------------------------------------------------------------------

	/** The view the tool aims along: the eye and the crosshair's direction, world space. */
	void GetView(FVector& OutLocation, FVector& OutDirection) const;

	/** Points the tool at a world point (kept in the deck's frame, so it follows the deck). For tests and the demo. */
	void AimAtWorld(const FVector& WorldPoint);
	void ClearAim() { AimDeckPoint.Reset(); }

	/** Recomputes the ghost and the target from the current view. Ticks do this; actions do it first too. */
	void UpdateAim();

	/** Deck-frame boxes the ghost must keep clear of: the player's own body. */
	TArray<FBox> GetPlayerBlockers() const;

	virtual void TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction) override;
	virtual void EndPlay(const EEndPlayReason::Type EndPlayReason) override;

private:
	void UpdateGhostActor();
	void DestroyGhost();
	/** gasp.Build.Demo: lays out a few pieces and holds the wheel open on one (the capture's "build" state). */
	void RunDemo();

	bool bBuilding = false;
	bool bWheelOpen = false;
	/** Wheel order index into GaspBuild::GetPieces(). Starts on the straight pipe. */
	int32 Selected = 1;
	int32 Highlight = INDEX_NONE;
	/** Where the mouse points on the open wheel, as a stick (0 at the middle, 1 at WheelMouseRadius). */
	FVector2D WheelPointer = FVector2D::ZeroVector;
	int32 Turns = 0;

	bool bHasGhost = false;
	FGaspPlacement Ghost;
	EGaspBuildCheck GhostCheck = EGaspBuildCheck::Ok;
	TWeakObjectPtr<AGaspBuildPiece> GhostActor;
	TWeakObjectPtr<AGaspBuildPiece> Target;
	TWeakObjectPtr<AGaspBuildPiece> LastPlaced;
	bool bLastRemoveWorked = false;

	TOptional<FVector> AimDeckPoint;
	bool bDemoDone = false;
};
