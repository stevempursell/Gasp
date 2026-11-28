// Fluid volumes (backlog F3): tanks and pipe networks as lumped volumes, with gas and condensed phases, valves,
// scoops and vent sinks, on F2's fixed timestep.
//
// Plain C++, no UObjects. Two layers:
// - FFluidVolume is one well-mixed volume: a fixed internal volume holding moles of each species as gas or condensed
//   (liquid or ice), and an internal energy. Temperature, pressure and the phase split follow from those by phase
//   equilibrium, using F1's vapour-pressure curves. Liquid has mass and takes up room.
// - FFluidSystem is the rig's plumbing. Pieces (tanks, pipe sections, machines' internal volumes) join into
//   networks; every connected network is one FFluidVolume. Joining merges networks (mass and energy conserved);
//   disconnecting or removing a piece splits them by volume share. Valves flow by pressure difference and join their
//   two networks once the pressures meet. Scoops take in air at the rig's altitude. Vented fluid goes to named
//   sinks, so every gram is always somewhere.
//
// Energy: a volume's temperature changes only by mixing (joining, flow) and by phase change, with latent heat. Heat
// exchange with the outside is F4's; until then SetTemperature (which reports the heat it took) and AddHeat are the
// hooks.
//
// Units: m^3, Pa, K, mol, kg, J, s. Altitudes passed in are game metres, as in F2.

#pragma once

#include "CoreMinimal.h"
#include "Misc/Optional.h"
#include "Sim/GaspGas.h"

namespace Gasp::Sim
{
	/** An amount of fluid: moles of each species as gas and as condensed, and its internal energy. What a sink holds,
	 *  what a detached piece carries away, and what a volume is made of. */
	struct FFluidContents
	{
		double GasMoles[GasSpeciesCount] = {};
		double CondensedMoles[GasSpeciesCount] = {};
		/** J, on the model's energy reference: gas and condensed matter are zero at 0 K, and a condensable gas also
		 *  carries its latent energy (see FFluidVolume::GasEnergyOffset). */
		double InternalEnergy = 0.0;

		double GetMoles(EGasSpecies Species) const;
		double GetTotalMoles() const;
		double GetMass() const;                        // kg
		double GetSpeciesMass(EGasSpecies Species) const;
		double GetElementMoles(EElement Element) const; // mol of atoms

		/** Adds another amount (moles and energy). */
		void Add(const FFluidContents& Other);

		/** Removes the given share of everything (0-1) and returns it. */
		FFluidContents TakeFraction(double Fraction);
	};

	/** One lumped, well-mixed volume in phase equilibrium. */
	class FFluidVolume
	{
	public:
		FFluidVolume() = default;
		FFluidVolume(double InVolume, double InTemperature);

		// --- State ---------------------------------------------------------------------------------------------

		double GetVolume() const { return Volume; }
		double GetTemperature() const { return Temperature; }
		/** Gas pressure, Pa. Zero when empty. */
		double GetPressure() const;
		double GetPartialPressure(EGasSpecies Species) const;
		/** Room the gas has, m^3: the volume minus what the condensed matter takes. */
		double GetGasVolume() const { return GasVolume; }
		double GetCondensedVolume() const { return Volume - GasVolume; }
		/** Mass of everything inside, kg (F8 registers it as a point mass on FRigBuoyancy). */
		double GetMass() const { return Contents.GetMass(); }
		double GetGasMass() const;
		double GetCondensedMass() const;
		double GetGasMoles(EGasSpecies Species) const { return Contents.GasMoles[static_cast<int32>(Species)]; }
		double GetCondensedMoles(EGasSpecies Species) const { return Contents.CondensedMoles[static_cast<int32>(Species)]; }
		/** Mole fractions of the gas phase. All zero when there is no gas. */
		FGasComposition GetGasComposition() const;
		const FFluidContents& GetContents() const { return Contents; }
		/** True when condensed matter fills the volume past FluidTuning::MinGasVolumeFraction of gas room. */
		bool IsOverfull() const { return bOverfull; }
		bool IsEmpty() const;

		// --- Heat (F4's hooks) --------------------------------------------------------------------------------

		/** Brings the contents to a temperature, condensing or evaporating as needed, and returns the heat removed to
		 *  get there, J (negative when heat was added). */
		double SetTemperature(double Kelvin);

		/** Adds heat, J (negative removes it), and settles the new temperature and phases. */
		void AddHeat(double Joules);

		// --- Contents ----------------------------------------------------------------------------------------------
		// These keep moles and energy exact. They leave the temperature and phases stale until Equilibrate();
		// FFluidSystem calls it once per changed volume per step.

		/** Adds fluid with its energy. */
		void AddContents(const FFluidContents& Added);

		/** Adds gas of one species arriving at a temperature, carrying its internal energy at that temperature (no
		 *  flow work). */
		void AddGas(EGasSpecies Species, double Moles, double Kelvin);

		/** Removes a share of everything (gas and condensed alike) and returns it. */
		FFluidContents TakeFraction(double Fraction);

		/** Removes moles of the current gas mixture as a flow would: they leave with their enthalpy (internal energy
		 *  plus flow work, R T per mole), which is what they carry into the volume they enter. */
		FFluidContents TakeGasFlow(double Moles);

		/** Removes up to Moles of one species from the gas phase as a flow would (with its enthalpy), leaving the rest
		 *  of the mixture behind (F4's burner feed). */
		FFluidContents TakeSpeciesGasFlow(EGasSpecies Species, double Moles);

		/** Changes the internal volume (a network gaining or losing pieces). */
		void SetVolume(double InVolume) { Volume = InVolume; }

		/** Settles temperature and the gas/condensed split from the moles and energy. */
		void Equilibrate();

		// --- Physics helpers -----------------------------------------------------------------------------------------

		/** Energy a mole of gas carries above a mole of condensed matter at 0 K, J/mol: chosen so that at the curve's
		 *  anchor temperature the energy of evaporation equals the latent heat less its flow work. Zero for species
		 *  that never condense. */
		static double GasEnergyOffset(EGasSpecies Species);

		/** Internal energy of a mole of gas or condensed matter at a temperature, J/mol, on the model's reference. */
		static double GasMolarEnergy(EGasSpecies Species, double Kelvin);
		static double CondensedMolarEnergy(EGasSpecies Species, double Kelvin);

		/** Saturation vapour pressure, Pa: F1's curve for ammonia and water, huge for the rest. */
		static double SaturationPressure(EGasSpecies Species, double Kelvin);

	private:
		/** Gas moles of each species and the gas room at a temperature, in phase equilibrium with the current total
		 *  moles. Returns the internal energy that state would have. */
		double PhaseSplitAt(double Kelvin, double OutGasMoles[GasSpeciesCount], double& OutGasVolume, bool& bOutOverfull) const;
		void ApplySplit(double Kelvin, const double InGasMoles[GasSpeciesCount], double InGasVolume, bool bInOverfull);

		double Volume = 1.0;
		double Temperature = 293.15;
		double GasVolume = 1.0;
		bool bOverfull = false;
		FFluidContents Contents;
	};

	/** A piece of plumbing. */
	struct FFluidPiece
	{
		int32 Id = 0;
		double Volume = 0.0;   // m^3, internal
		int32 Network = 0;     // id of the network it belongs to
	};

	/** A valve between two pieces. */
	struct FFluidValve
	{
		int32 Id = 0;
		int32 PieceA = 0;
		int32 PieceB = 0;
		double Conductance = 0.0;  // mol/(s Pa)
		bool bOpen = false;
		bool bJoined = false;      // open and equalised: its two sides are one network
	};

	/** A scoop on a piece: a compressor that takes in the air at the rig's altitude. */
	struct FFluidScoop
	{
		int32 Id = 0;
		int32 Piece = 0;
		double IntakeRate = 0.0;   // m^3 of ambient air per second
		double MaxPressure = 0.0;  // Pa
		bool bRunning = false;
		/** F19: the one species it keeps (a separator), or -1 for the whole air. */
		int32 KeepSpecies = -1;
	};

	/** The rig's plumbing: pieces, the networks they form, valves, scoops and vent sinks. */
	class FFluidSystem
	{
	public:
		FFluidSystem();

		// --- Pieces and joints ---------------------------------------------------------------------------------

		/** Adds an empty piece as a network of its own. Returns its id. */
		int32 AddPiece(double InternalVolume, double Kelvin = 165.0);

		/** Adds a piece already holding fluid (a carried tank set down again). Returns its id. */
		int32 AddPieceWithContents(double InternalVolume, const FFluidContents& Contents);

		/** Joins two pieces with a permanent joint. If they were in different networks, those merge at once, with
		 *  mass and energy conserved. False if either id is unknown or they are already joined. */
		bool Connect(int32 PieceA, int32 PieceB);

		/** Removes a permanent joint. If that cuts the network in two, each part keeps its volume share. */
		bool Disconnect(int32 PieceA, int32 PieceB);

		/** Deconstructs a piece: its volume share of the network's contents goes into the named sink, and the rest of
		 *  the network splits by volume share if the piece held it together. False if the id is unknown. */
		bool DeconstructPiece(int32 PieceId, FName Sink);

		/** Takes a piece out of the plumbing with its volume share of the contents, which is returned (a tank carried
		 *  away). The rest splits as for DeconstructPiece. Unset if the id is unknown. */
		TOptional<FFluidContents> DetachPiece(int32 PieceId);

		/** Vents a whole network into the named sink (an emergency dump). */
		bool VentNetwork(int32 NetworkId, FName Sink);

		// --- Valves ----------------------------------------------------------------------------------------------

		/** Adds a closed valve between two pieces. Returns its id, or 0 if a piece id is unknown. */
		int32 AddValve(int32 PieceA, int32 PieceB, double Conductance);
		int32 AddValve(int32 PieceA, int32 PieceB);

		/** Opens or closes a valve. Opening starts flow; the two networks join once their pressures meet. Closing a
		 *  joined valve splits the network by volume share if the valve held it together. */
		bool SetValveOpen(int32 ValveId, bool bOpen);

		const FFluidValve* GetValve(int32 ValveId) const;

		// --- Scoops ----------------------------------------------------------------------------------------------

		/** Adds a scoop on a piece, stopped. Returns its id, or 0 if the piece id is unknown. */
		int32 AddScoop(int32 PieceId, double IntakeRate, double MaxPressure);
		int32 AddScoop(int32 PieceId);
		bool SetScoopRunning(int32 ScoopId, bool bRunning);
		/** F19: makes a scoop a separator that keeps only one species of the air it draws (the methane separator); the
		 *  rest passes through and never enters the rig. False if the id is unknown. */
		bool SetScoopKeepsOnly(int32 ScoopId, EGasSpecies Species);

		/** The rig's altitude, game metres (as in F2). Scoops take in the air there. */
		void SetRigAltitude(double GameAltitude);
		double GetRigAltitude() const { return RigAltitude; }

		// --- Queries ---------------------------------------------------------------------------------------------

		const FFluidPiece* GetPiece(int32 PieceId) const;
		/** Network a piece belongs to, or 0. */
		int32 GetNetworkOf(int32 PieceId) const;
		const FFluidVolume* GetNetwork(int32 NetworkId) const;
		/** Ids of every network, in creation order. */
		TArray<int32> GetNetworkIds() const;
		/** Pieces in a network. */
		TArray<int32> GetPiecesOf(int32 NetworkId) const;

		/** Mass of a network's contents, kg. */
		double GetNetworkMass(int32 NetworkId) const;
		/** A piece's volume share of its network's contents, kg: what F8 registers as a tank's fluid mass. */
		double GetPieceMass(int32 PieceId) const;

		/** What a sink has received. Null if nothing ever went there. */
		const FFluidContents* GetSink(FName Sink) const;
		const TMap<FName, FFluidContents>& GetSinks() const { return Sinks; }

		/** Everything every scoop has taken in, for bookkeeping. */
		const FFluidContents& GetScooped() const { return Scooped; }

		/** Sum of every network's contents (not the sinks). */
		FFluidContents GetTotalContents() const;

		// --- Heat hooks (F4) -----------------------------------------------------------------------------------

		/** Brings a network to a temperature; returns the heat removed, J (see FFluidVolume::SetTemperature). */
		double SetNetworkTemperature(int32 NetworkId, double Kelvin);
		bool AddNetworkHeat(int32 NetworkId, double Joules);

		// --- Feeds and products (F4) ---------------------------------------------------------------------------

		/** Draws up to Moles of one gas species from a piece's network, with its enthalpy, and settles the network.
		 *  Returns what was taken (empty if the piece is unknown). The caller decides where it goes. */
		FFluidContents TakeGas(int32 PieceId, EGasSpecies Species, double Moles);

		/** Puts fluid into a named sink (a burner's exhaust), so it stays counted. */
		void AddToSink(FName Sink, const FFluidContents& Added);

		/** Adds fluid with its energy to a piece's network and settles it (F8: a test or debug fill of a tank). The
		 *  caller keeps count of where it came from. False if the piece is unknown. */
		bool AddToPiece(int32 PieceId, const FFluidContents& Added);

		// --- Stepping --------------------------------------------------------------------------------------------

		/** Runs as many fixed steps as the frame time covers (at most FluidTuning::MaxStepsPerFrame), like
		 *  FRigBuoyancy::Advance. Returns the number of steps run. */
		int32 Advance(double FrameSeconds);

		/** One fixed step: scoops, then valve flow, then phase equilibrium, then valves that have equalised join. */
		void Step();

		int64 GetStepCount() const { return StepCount; }

	private:
		struct FJoint
		{
			int32 PieceA = 0;
			int32 PieceB = 0;
		};

		FFluidPiece* FindPiece(int32 PieceId);
		FFluidValve* FindValve(int32 ValveId);
		FFluidVolume* FindNetwork(int32 NetworkId);
		int32 NewNetwork(double InVolume, double Kelvin);
		/** Merges network B into A (B is removed). Returns A. */
		int32 MergeNetworks(int32 NetworkA, int32 NetworkB);
		/** Re-finds the connected parts of a network and splits it by volume share if it fell apart. */
		void SplitIfDisconnected(int32 NetworkId);
		/** Removes a piece, its joints, valves and scoops, and returns its share of the contents. */
		FFluidContents RemovePiece(int32 PieceId);


		TMap<int32, FFluidPiece> Pieces;
		TArray<FJoint> Joints;
		TArray<FFluidValve> Valves;
		TArray<FFluidScoop> Scoops;
		TMap<int32, FFluidVolume> Networks;
		TMap<FName, FFluidContents> Sinks;
		FFluidContents Scooped;

		int32 NextPieceId = 1;
		int32 NextNetworkId = 1;
		int32 NextValveId = 1;
		int32 NextScoopId = 1;

		double RigAltitude = 0.0;
		double Accumulator = 0.0;
		int64 StepCount = 0;
	};
}
