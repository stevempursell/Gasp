// The rig's simulation in the world (backlog F8): one FRigSim per rig (one F3 fluid system and one F4 heat model,
// which owns the F2 buoyancy), with every mass on the rig as a load on it.
//
// Lives on AGaspRig. The rig advances it once per frame, before it reads its motion source (AGaspRig::StepRig), so the
// sim-driven source (UGaspSimRigMotion) shows this frame's state. Every placed build piece is a load (the build
// component registers it); this component adds the rest:
// - the deck with its railings, the cabin, and the envelope with its rigging (fixed);
// - the oxygen canisters (dry plus the oxygen left in each) and every player standing on the deck, read each frame.
//
// A flying rig starts at rest at its heated float altitude for the starting load: the deck, cabin and envelope, the
// starter pieces (the reactor), full canisters and one player at the player start. It comes to about 10 t, and with
// the reactor at MachineTuning::StarterReactorThrottle it floats at the working layer's 1 bar level.
//
// A rig that is not flying (a scripted test or capture rig) only steps its plumbing, at the altitude its world Z
// gives (GaspWorldAltitude.h).
//
// Console (every rig in the world): gasp.Rig.Reactor, gasp.Rig.Burner, gasp.Rig.Vent (0-1), gasp.Rig.Scoops,
// gasp.Rig.Condensers (0/1, optional set point in K), gasp.Rig.FillTank <n> <species> <bar>, gasp.Rig.Status. The
// console variable gasp.Rig.Demo 1 builds a small plant for the "rig" capture.
//
// F13: each frame it reads the hull (FRigSim::GetHull): it logs the hull's creaks and groans (placeholder sounds) and
// reports a lost rig to the run (UGaspRunSubsystem::EndRun). Debug: gasp.Rig.Dive <m above crush depth> <m/s> drives
// flying rigs straight down from there.

#pragma once

#include "CoreMinimal.h"
#include "Components/ActorComponent.h"
#include "Play/Build/GaspBuildPieces.h"
#include "Sim/GaspRigSim.h"
#include "Templates/UniquePtr.h"

#include "GaspRigSimComponent.generated.h"

class AGaspRig;

namespace GaspRigLoads
{
	/** Deck structure with its railings and posts, kg: 240 m^2 of aluminium grating on beams at about 15 kg/m^2. */
	inline constexpr double DeckKg = 3600.0;
	/** The pressurised cabin with its fittings and rations, kg. */
	inline constexpr double CabinKg = 1500.0;
	/** The envelope's double skin and its rigging, kg: 10,400 m^2 of skin, two films at 0.15 kg/m^2, plus 400 kg of
	 *  rigging. Hung from the envelope, so it sits at the centre of lift. */
	inline constexpr double EnvelopeKg = 3500.0;
	/** An empty oxygen canister, kg (a small steel bottle). */
	inline constexpr double CanisterDryKg = 8.0;
	/** A player in a suit, kg. */
	inline constexpr double PlayerKg = 100.0;

	/** Where the fixed masses sit, deck-frame cm (the envelope's is its centre of lift). */
	inline const FVector DeckCentre(0.0, 0.0, -20.0);
	inline const FVector CabinCentre(650.0, 0.0, 130.0);
	/** The player start's spot on the deck, cm: where the starting load counts the player. */
	inline const FVector PlayerStartSpot(-400.0, 0.0, 0.0);
}

UCLASS(ClassGroup = (Gasp))
class GASP_API UGaspRigSimComponent : public UActorComponent
{
	GENERATED_BODY()

public:
	UGaspRigSimComponent();

	Gasp::Sim::FRigSim& GetSim() { return *Sim; }
	const Gasp::Sim::FRigSim& GetSim() const { return *Sim; }

	/** The pieces every flying rig starts with: the reactor, at the stern on the centre line. */
	static const TArray<FGaspPlacement>& GetStarterPieces();

	/** Adds the starting load of a rig to a headless simulation, as a flying rig in the world starts: fixed masses,
	 *  full canisters at the given deck spots (cm), one player at the player start, and the starter pieces as dry
	 *  loads (no plumbing; the reactor is installed, at the starter throttle). Returns the canisters', the player's and
	 *  the starter pieces' load ids, in that order. For tests and the starter-rig report. */
	static TArray<int32> AddStartingLoad(Gasp::Sim::FRigSim& InSim, TConstArrayView<FVector> CanisterSpots);

	/** Makes the rig fly: adds the fixed loads and starts at rest at the heated float altitude for the starting load.
	 *  The rig calls this through its sim motion source before anything spawns, so player starts carry with it. */
	void StartFlight();
	bool IsFlying() const { return Sim->IsFlying(); }

	/** Places the starter pieces with the build component (BeginPlay, flying rigs only). */
	void PlaceStarterPieces();

	/** Reads the canisters and players into their loads, then advances the simulation by a frame. */
	void AdvanceSim(float DeltaSeconds);

	/** Builds the gasp.Rig.Demo plant on this rig: a scoop through a condenser into a tank, and a burner between a
	 *  hydrogen tank and an oxygen tank (both filled to 50 bar). Scoops and condensers run. Returns pieces placed. */
	int32 BuildDemo();

	/** F19: builds the gasp.Rig.EngineDemo plant on this rig, along the starboard side aft: a methane separator into a
	 *  methane tank (filled to 10 bar, what a separator delivers), the engine, and an oxygen tank (50 bar). The separator
	 *  runs with the scoops. Returns pieces placed. */
	int32 BuildEngineDemo();

	/** Debug readout lines (F6's readout shows them): altitude, climb, attitude, mass, envelope gas; then the reactor,
	 *  burner, vent, condensers and scoops. */
	TArray<FString> GetReadoutLines() const;

	virtual void TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction) override;

private:
	AGaspRig* GetRig() const;
	void AddFixedLoads();
	void UpdateCrewAndCargo();
	/** F13: logs the hull's sounds and reports the rig lost to the run. */
	void UpdateHull();
	/** F19: swings the engine's head to its heading and spins its propeller. */
	void UpdateEngineLook(float DeltaSeconds);

	Gasp::Sim::EHullStress LastHullStress = Gasp::Sim::EHullStress::Sound;
	int32 LastCreakCount = 0;
	bool bLossReported = false;

	TUniquePtr<Gasp::Sim::FRigSim> Sim;
	bool bFixedLoadsAdded = false;
	TArray<int32> CanisterLoads;
	int32 PlayerLoad = 0;
	bool bDemoDone = false;
	bool bEngineDemoDone = false;
};
