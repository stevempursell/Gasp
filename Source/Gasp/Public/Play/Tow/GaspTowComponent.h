// The rig's salvage tow in the world (backlog F10): the winch on the starboard rail, its line, and the wreck in the sky.
//
// Lives on AGaspRig. It owns the rig's FTow (Sim/GaspTow.h) and makes it the rig simulation's step hook, so the line
// and the wreck move on the rig's fixed clock. It draws what the tow simulates, after the rig has moved each frame:
// the wreck (AGaspWreck) where the tow has it, a straight line from the winch to the wreck's hard point while the line
// is out, and the tank cluster slung under the winch once a wreck is secured.
//
// The grapple is fired from the deck winch, worked from the helm (GaspHelmComponent.h: A fires, D-pad right reels in
// while held, D-pad left cuts). Why the winch and not the player: the line's pull has to go into the rig's structure
// at a stated hard point (a 2.5 t wreck is far more than a person can hold), the helm's outside camera is where the
// whole tow can be seen, and the walking and building buttons are all taken. The winch's sight locks on to the
// wreck's hard point, so firing needs no aiming; out of range it misses.
//
// In a game world a flying rig puts one wreck in the sky at start: astern and to starboard, a little below, drifting
// up the starboard side (TowTuning, GaspTowSpawn).
//
// Console: gasp.Tow.Spawn (a new wreck alongside), gasp.Tow.Fire, gasp.Tow.Reel 0|1, gasp.Tow.Cut, gasp.Tow.Status.
// gasp.Tow.Demo <seconds> (console variable, read at start): fires at the wreck and runs the simulation that many
// seconds ahead with altitude hold on, for the tow capture.

#pragma once

#include "CoreMinimal.h"
#include "Components/ActorComponent.h"
#include "Sim/GaspTow.h"
#include "Templates/UniquePtr.h"

#include "GaspTowComponent.generated.h"

class AGaspRig;
class AGaspWreck;
class UStaticMeshComponent;

namespace GaspTowSpawn
{
	/** Where the game's wreck starts, from the deck's origin, tow-frame m: 45 m astern, 30 m out to starboard, 6 m
	 *  down, 52 m from the winch. At its 0.15 m/s it comes up the starboard side while sinking 6 m a minute, and is in
	 *  range (60 m) for about its first 7 minutes. */
	inline const FVector StartOffset(-45.0, 30.0, -6.0);
	/** Where gasp.Tow.Spawn and gasp.Tow.Demo put one: abeam to starboard, 25 m out and 10 m down. */
	inline const FVector NearOffset(0.0, 25.0, -10.0);
}

UCLASS(ClassGroup = (Gasp))
class GASP_API UGaspTowComponent : public UActorComponent
{
	GENERATED_BODY()

public:
	UGaspTowComponent();

	Gasp::Sim::FTow& GetTow() { return *Tow; }
	const Gasp::Sim::FTow& GetTow() const { return *Tow; }

	/** The helm's controls. */
	Gasp::Sim::EGrappleResult FireGrapple();
	void SetReeling(bool bReeling);
	void Cut();

	/** Puts a wreck in the sky at an offset from the deck (tow-frame m), replacing any. */
	void SpawnWreck(const FVector& Offset);

	/** Fires at the wreck and runs the rig's simulation ahead (gasp.Tow.Demo), with altitude hold on. */
	void RunDemo(double Seconds);

	/** Readout lines for the helm: the wreck's distance, the line, its tension, and salvage aboard. */
	TArray<FString> GetReadoutLines() const;

	/** A tow-frame point (m, m, game m) in the world, for a rig placed with this transform (cm). */
	static FVector TowToWorld(const FTransform& Placed, const FVector& TowPoint);

	AGaspWreck* GetWreckActor() const { return WreckActor; }

	virtual void OnRegister() override;
	virtual void OnUnregister() override;
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type Reason) override;
	virtual void TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction) override;

	/** Places the wreck, the line and the secured cargo from the tow's state. Ticking does this; tests may call it. */
	void UpdateVisuals();

private:
	AGaspRig* GetRig() const;
	void Hook();
	void Unhook();
	void MakeVisuals();

	TUniquePtr<Gasp::Sim::FTow> Tow;

	UPROPERTY(Transient)
	TObjectPtr<AGaspWreck> WreckActor;

	UPROPERTY(Transient)
	TObjectPtr<UStaticMeshComponent> WinchMesh;

	UPROPERTY(Transient)
	TObjectPtr<UStaticMeshComponent> LineMesh;

	UPROPERTY(Transient)
	TArray<TObjectPtr<UStaticMeshComponent>> CargoMeshes;

	bool bDemoDone = false;
	int32 LastLoggedEvent = 0;
};
