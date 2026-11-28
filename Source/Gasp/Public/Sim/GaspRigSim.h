// The whole simulation of one rig (backlog F8): one F3 fluid system and one F4 heat model (which owns the F2
// buoyancy), on one fixed 60 Hz clock, with the rig's loads and machines wired to them.
//
// Plain C++, no UObjects. The game owns one FRigSim per rig (UGaspRigSimComponent); the tests drive it headless.
//
// - Loads: point masses on the rig, each a dry mass at a rig-frame position plus whatever fluid is in the F3 pieces it
//   owns (its volume share of their networks). Every fixed step re-reads the fluid, so a tank filling, emptying or
//   being burned from changes the rig's weight and balance at once, whatever the frame rate.
// - Machines: the reactor (F4's, present or not), the burner (F4's, fed from the networks two F3 pieces reach),
//   condensers (cool their network to a set temperature through F3's SetNetworkTemperature; the heat goes into the
//   envelope gas), and scoops (F3's, at the rig's altitude, run and stopped together).
// - Flying: while flying, each step runs the heat model (buoyancy, then the plumbing at the new altitude, then heat).
//   A rig that is not flying (a scripted test rig) only runs the plumbing, at an altitude the game sets.
//
// Units: kg, m (rig frame: X bow, Y starboard, Z up, origin at the deck's top centre), game metres of altitude, W, J,
// K, Pa, mol, s. Tunables: GaspMachineTuning.h.

#pragma once

#include "CoreMinimal.h"
#include "Sim/GaspAltitudeHold.h"
#include "Sim/GaspBuoyancy.h"
#include "Sim/GaspEngine.h"
#include "Sim/GaspFluids.h"
#include "Sim/GaspHeat.h"
#include "Sim/GaspHull.h"

namespace Gasp::Sim
{
	class FRigSim;

	/** F10: something that steps with a rig on its fixed clock, such as a tow line (Sim/GaspTow.h). FRigSim::Step calls
	 *  it first, after the loads are read and before the autopilot and the flight, so whatever force it sets on the
	 *  buoyancy acts in that same step. */
	class IRigStepHook
	{
	public:
		virtual ~IRigStepHook() = default;
		virtual void PreRigStep(FRigSim& Sim, double Dt) = 0;
	};

	class GASP_API FRigSim
	{
	public:
		explicit FRigSim(const FEnvelopeConfig& Envelope = FEnvelopeConfig(), const FRigHeatConfig& InConfig = FRigHeatConfig());

		// The heat model keeps a pointer to the fluid system: never copy or move a rig's simulation.
		FRigSim(const FRigSim&) = delete;
		FRigSim& operator=(const FRigSim&) = delete;

		FFluidSystem& GetFluids() { return Fluids; }
		const FFluidSystem& GetFluids() const { return Fluids; }
		FRigHeatModel& GetHeat() { return Heat; }
		const FRigHeatModel& GetHeat() const { return Heat; }
		FRigBuoyancy& GetBuoyancy() { return Heat.GetBuoyancy(); }
		const FRigBuoyancy& GetBuoyancy() const { return Heat.GetBuoyancy(); }

		// --- Loads -------------------------------------------------------------------------------------------------

		/** Adds a load: a dry mass at a rig-frame point, plus the fluid in the given F3 pieces. Returns its id. */
		int32 AddLoad(double DryKg, const FVector& Position, TConstArrayView<int32> FluidPieces = {});
		bool SetLoadDryMass(int32 LoadId, double DryKg);
		bool SetLoadPosition(int32 LoadId, const FVector& Position);
		bool RemoveLoad(int32 LoadId);
		/** A load's mass now: dry plus its pieces' share of their fluid, kg. Zero if the id is unknown. */
		double GetLoadMass(int32 LoadId) const;
		int32 GetLoadCount() const { return Loads.Num(); }
		/** Every load, kg (what FRigBuoyancy carries). */
		double GetTotalMass() const { return Heat.GetBuoyancy().GetTotalMass(); }
		/** Writes every load's mass now to the buoyancy model. Step() does this first; call it after changing loads
		 *  outside a step if you read masses before the next one. */
		void SyncLoads();

		// --- Machines ----------------------------------------------------------------------------------------------

		/** Whether the rig has its reactor (and the exchanger that comes with it). Without one, F4's reactor gives no
		 *  heat, whatever its throttle. */
		void SetReactorInstalled(bool bInstalled);
		bool IsReactorInstalled() const { return bReactorInstalled; }

		/** The burner's feeds: the F3 pieces its hydrogen and oxygen come from (each draws from whatever network that
		 *  piece is in). Zeros mean there is no burner. */
		void SetBurnerFeeds(int32 FuelPiece, int32 OxygenPiece);
		bool HasBurner() const { return BurnerFuelPiece != 0 || BurnerOxygenPiece != 0; }
		/** The F3 piece the burner's oxygen comes from, or 0 (the HUD's burner oxygen row, F12). */
		int32 GetBurnerOxygenPiece() const { return BurnerOxygenPiece; }

		/** F19: the engine (Sim/GaspEngine.h). Install it with its methane and oxygen pieces and its hub's rig-frame
		 *  position (m); its throttle and heading are set on it. It burns while flying, each step before the flight. */
		FRigEngine& GetEngine() { return Engine; }
		const FRigEngine& GetEngine() const { return Engine; }
		bool HasEngine() const { return Engine.IsInstalled(); }

		/** Adds a condenser on an F3 piece. Returns its id. */
		int32 AddCondenser(int32 FluidPiece);
		bool RemoveCondenser(int32 CondenserId);
		int32 GetCondenserCount() const { return Condensers.Num(); }
		/** Runs or stops every condenser. They start stopped. */
		void SetCondensersRunning(bool bRunning) { bCondensersRunning = bRunning; }
		bool AreCondensersRunning() const { return bCondensersRunning; }
		/** Set temperature, K (MachineTuning::CondenserMinTemperature at least). */
		void SetCondenserTemperature(double Kelvin);
		double GetCondenserTemperature() const { return CondenserTemperature; }
		/** Heat every condenser pulled out at the last step, W, and since construction, J. */
		double GetCondenserHeat() const { return CondenserHeat; }
		double GetCondenserHeatTotal() const { return CondenserHeatTotal; }

		/** Registers an F3 scoop (made with FFluidSystem::AddScoop), set running or stopped with the others. */
		void AddScoop(int32 ScoopId);
		void RemoveScoop(int32 ScoopId);
		/** Runs or stops every scoop. They start stopped. */
		void SetScoopsRunning(bool bRunning);
		bool AreScoopsRunning() const { return bScoopsRunning; }
		int32 GetScoopCount() const { return Scoops.Num(); }

		// --- Supply ------------------------------------------------------------------------------------------------

		/** Adds gas of one species to a piece's network, at a temperature, until the network's pressure reaches a
		 *  target (nothing if it is already there). For tests and the debug console: the only way fluid enters the
		 *  rig other than a scoop, so it is counted in GetSupplied(). Returns the moles added. */
		double FillPiece(int32 PieceId, EGasSpecies Species, double Pressure, double Kelvin);
		const FFluidContents& GetSupplied() const { return Supplied; }

		/** Everything in the plumbing and every sink (deconstructed, burner exhaust): with the scooped and supplied
		 *  totals, what an element balance checks. */
		FFluidContents GetAllFluid() const;

		// --- Altitude hold (F9) -------------------------------------------------------------------------------------

		/** The helm's autopilot. It runs at the start of every fixed step while flying (and does nothing unless
		 *  engaged). */
		FAltitudeHold& GetAltitudeHold() { return AltitudeHold; }
		const FAltitudeHold& GetAltitudeHold() const { return AltitudeHold; }

		// --- Flying ------------------------------------------------------------------------------------------------

		/** Starts flying at rest at the heated float altitude for the current loads and reactor throttle. */
		void StartFlightAtHeatedFloat();
		/** Starts flying from a state with the envelope at a gas temperature (F4's Initialise). */
		void StartFlight(const FRigFlightState& State, double GasTemperature);
		bool IsFlying() const { return bFlying; }

		/** Altitude the plumbing uses while not flying, game m (a scripted rig sets it every frame). */
		void SetGroundAltitude(double GameAltitude) { GroundAltitude = GameAltitude; }

		/** The rig's altitude now, game m: the flight state's while flying, else the ground altitude. */
		double GetAltitude() const;

		// --- Crush depth (F13) --------------------------------------------------------------------------------------

		/** The hull: how far above crush depth the rig is, its creaks, and whether it is lost. Updated at the end of
		 *  every fixed step while flying. */
		const FHullWatch& GetHull() const { return Hull; }
		/** True once a flying rig has passed crush depth. From then on nothing steps: the run is over. */
		bool IsLost() const { return Hull.IsLost(); }

		/** Debug (gasp.Rig.Dive): puts a flying rig at a game altitude, level, and from then on drives it straight
		 *  down at a fixed speed (m/s; 0 holds it there; negative climbs) instead of by its buoyancy, so the warning band and the loss
		 *  can be seen on demand. The plumbing keeps running at the new altitude. Clears the hull's history. */
		void StartDebugDive(double GameAltitude, double DescentSpeed);
		bool IsDebugDiving() const { return DebugDiveSpeed.IsSet(); }

		/** F10: one hook stepped with the rig (a tow), or nullptr. The rig does not own it. */
		void SetStepHook(IRigStepHook* Hook) { StepHook = Hook; }
		IRigStepHook* GetStepHook() const { return StepHook; }

		/** Runs as many fixed steps as the frame covers (at most F2's eight), keeping the remainder. Returns steps run. */
		int32 Advance(double FrameSeconds);

		/** One fixed step: loads, then the heat model (or only the plumbing when not flying), then condensers, then the
		 *  hull. Does nothing once the rig is lost. */
		void Step();
		int64 GetStepCount() const { return StepCount; }

		/** The flight state at the last step, and blended by the time left in the accumulator (render only). */
		const FRigFlightState& GetState() const { return Heat.GetBuoyancy().GetState(); }
		FRigFlightState GetInterpolatedState() const;

	private:
		struct FLoad
		{
			int32 Id = 0;
			int32 MassId = 0;
			double DryKg = 0.0;
			TArray<int32> FluidPieces;
		};
		struct FCondenser
		{
			int32 Id = 0;
			int32 Piece = 0;
		};

		FLoad* FindLoad(int32 LoadId);
		const FLoad* FindLoad(int32 LoadId) const;
		double FluidMassOf(const FLoad& Load) const;
		void StepCondensers(double Dt);

		FFluidSystem Fluids;
		FRigHeatModel Heat;
		FRigHeatConfig BaseConfig;

		TArray<FLoad> Loads;
		int32 NextLoadId = 1;

		bool bReactorInstalled = true;
		int32 BurnerFuelPiece = 0;
		int32 BurnerOxygenPiece = 0;
		FRigEngine Engine;

		TArray<FCondenser> Condensers;
		int32 NextCondenserId = 1;
		bool bCondensersRunning = false;
		double CondenserTemperature;
		double CondenserHeat = 0.0;
		double CondenserHeatTotal = 0.0;

		TArray<int32> Scoops;
		bool bScoopsRunning = false;

		FFluidContents Supplied;

		FAltitudeHold AltitudeHold;
		IRigStepHook* StepHook = nullptr;

		FHullWatch Hull;
		TOptional<double> DebugDiveSpeed;

		bool bFlying = false;
		double GroundAltitude = 0.0;
		FRigFlightState PreviousState;
		double Accumulator = 0.0;
		int64 StepCount = 0;
	};
}
