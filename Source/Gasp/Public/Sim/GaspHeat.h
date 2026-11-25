// Heat model of the rig (backlog F4): reactor, coolant loop and heat exchanger, the envelope's heat budget, burners,
// the crown vent and the ballast dump. It ties F2 and F3 together: the envelope gas temperature it computes is fed
// into FRigBuoyancy in place of the hand-set value, and the burners draw hydrogen and oxygen from F3 tanks.
//
// Plain C++, no UObjects. The game owns one FRigHeatModel per rig. It owns the rig's FRigBuoyancy (reach it through
// GetBuoyancy() to add and move masses) and, if attached, steps the rig's FFluidSystem too, so all three advance on
// one fixed 60 Hz clock: call Advance() on this instead of on the other two.
//
// The envelope's heat budget, per fixed step:
// - The reactor heats a coolant loop (one lumped temperature); the exchanger passes heat from the loop to the gas:
//   effectiveness x coolant flow heat-capacity rate x (loop - gas), capped at its capacity. An over-hot loop makes
//   the reactor cut back.
// - The skin loses U A (gas - ambient), ambient from FAtmosphereModel at the rig's altitude (x100, as F2).
// - Burners add the heat of combustion of what they burn.
// - The envelope is open at the bottom, so its gas follows ambient pressure. A climb expands it adiabatically
//   (T x (P'/P)^(R/Cp)), which cools it, and the extra volume spills out of the mouth; a descent compresses and warms
//   it, and ambient air comes in at the mouth at ambient temperature to fill the room, cooling and diluting it.
// - The crown vent lets hot gas out at the top, pushed by the envelope's buoyant head; ambient air replaces it.
// The gas is tracked as moles of each species (hydrogen, plus whatever air came in), so its mean molar mass is fed to
// FRigBuoyancy as well.
//
// Units: W, J, K, Pa, mol, kg, s; altitudes in game metres as in F2. Every tunable number: GaspHeatTuning.h.

#pragma once

#include "CoreMinimal.h"
#include "Sim/GaspBuoyancy.h"
#include "Sim/GaspGas.h"

namespace Gasp::Sim
{
	class FFluidSystem;

	/** The rig's heat hardware. Defaults are HeatTuning's; tests and F8 may change them per rig. */
	struct FRigHeatConfig
	{
		double ReactorThermalPower;           // W at full throttle
		double ReactorElectricPower;          // W at full throttle
		double CoolantFlowHeatCapacityRate;   // W/K
		double ExchangerEffectiveness;        // 0-1
		double ExchangerCapacity;             // W
		double CoolantThermalMass;            // J/K
		double CoolantMaxTemperature;         // K
		double CoolantCutbackBand;            // K
		double EnvelopeSkinLossCoefficient;   // W/(m^2 K)
		double BurnerHeatPower;               // W at full throttle
		double VentArea;                      // m^2 fully open
		double BallastDumpRate;               // kg/s

		FRigHeatConfig();
	};

	/** Heat flows and burner use at the last step, for the HUD (F12), the helm (F9), tests and tuning. */
	struct FRigHeatReadout
	{
		double AmbientTemperature = 0.0;   // K at the rig
		double AmbientPressure = 0.0;      // Pa at the rig
		double GasTemperature = 0.0;       // K, envelope gas
		double CoolantTemperature = 0.0;   // K
		double ReactorHeat = 0.0;          // W into the loop (after any cutback)
		double ElectricPower = 0.0;        // W
		double ExchangerHeat = 0.0;        // W from the loop to the gas
		double BurnerHeat = 0.0;           // W
		double OtherHeat = 0.0;            // W from outside the model (F8: condensers' rejected heat)
		double SkinLoss = 0.0;             // W, positive when the gas loses heat
		double ExpansionCoolingRate = 0.0; // K/s the gas cooled by expanding this step (negative when compressed)
		double HydrogenBurnRate = 0.0;     // mol/s
		double OxygenBurnRate = 0.0;       // mol/s
		double OxygenKgPerMinute = 0.0;    // the same, kg/min, to set beside the suit's use
		double VentFlow = 0.0;             // mol/s out of the crown
		double AirIntake = 0.0;            // mol/s of ambient air in at the mouth
		double GasMoles = 0.0;             // mol in the envelope
		double AirFraction = 0.0;          // mole fraction of the envelope gas that is not hydrogen
		double GasMolarMass = 0.0;         // kg/mol
	};

	class FRigHeatModel
	{
	public:
		explicit FRigHeatModel(const FEnvelopeConfig& Envelope = FEnvelopeConfig(), const FRigHeatConfig& InConfig = FRigHeatConfig());

		FRigBuoyancy& GetBuoyancy() { return Buoyancy; }
		const FRigBuoyancy& GetBuoyancy() const { return Buoyancy; }

		const FRigHeatConfig& GetConfig() const { return Config; }
		void SetConfig(const FRigHeatConfig& InConfig) { Config = InConfig; }

		/** Attaches the rig's plumbing: burners draw from it, and Advance() steps it too. Null detaches. */
		void AttachFluids(FFluidSystem* InFluids) { Fluids = InFluids; }

		// --- Start ------------------------------------------------------------------------------------------------

		/** Sets the flight state and fills the envelope with pure hydrogen at a gas temperature, at ambient pressure.
		 *  The coolant loop starts at the temperature that passes the reactor's current heat to that gas. Clears the
		 *  step count. */
		void Initialise(const FRigFlightState& State, double GasTemperature);

		/** Initialise() at the heated float altitude for the current reactor throttle, at the steady gas temperature
		 *  there: the rig at rest, unattended, with nothing changing. */
		void InitialiseAtHeatedFloat();

		// --- Controls (F8, F9) ---------------------------------------------------------------------------------

		/** Reactor throttle, 0-1. */
		void SetReactorThrottle(double Throttle);
		double GetReactorThrottle() const { return ReactorThrottle; }

		/** Burner throttle, 0-1, and the pieces of the F3 plumbing its hydrogen and oxygen come from. A burner with no
		 *  fluids attached, or with an empty or depressurised feed, burns nothing. */
		void SetBurnerThrottle(double Throttle);
		double GetBurnerThrottle() const { return BurnerThrottle; }
		void SetBurnerFeeds(int32 HydrogenPiece, int32 OxygenPiece);

		/** Crown vent opening, 0-1. */
		void SetVentOpening(double Opening);
		double GetVentOpening() const { return VentOpening; }

		/** Which FRigBuoyancy mass is water ballast, and whether its dump is open. Dumping stops when it is empty. */
		void SetBallastMass(int32 MassId) { BallastMassId = MassId; }
		void SetBallastDumpOpen(bool bOpen) { bBallastDumpOpen = bOpen; }
		bool IsBallastDumpOpen() const { return bBallastDumpOpen; }
		double GetBallastDumped() const { return BallastDumped; }

		/** Heat from outside the model (F8: a condenser's radiator in the envelope's mouth), J. It reaches the gas at
		 *  the next step, with the exchanger's and the burner's heat. */
		void AddGasHeat(double Joules) { PendingGasHeat += Joules; }
		/** All such heat that has reached the gas since Initialise, J. */
		double GetOtherHeatTotal() const { return OtherHeatTotal; }

		// --- Stepping ----------------------------------------------------------------------------------------------

		/** Runs as many fixed steps as the frame time covers (at most HeatTuning::MaxStepsPerFrame), like
		 *  FRigBuoyancy::Advance. Returns the number of steps run. */
		int32 Advance(double FrameSeconds);

		/** One fixed step: buoyancy, then fluids (if attached), then burner, ballast and the envelope's heat budget at
		 *  the new altitude. */
		void Step();

		int64 GetStepCount() const { return StepCount; }

		/** For rendering only, as FRigBuoyancy's: the flight state blended by the time left in the accumulator. */
		FRigFlightState GetInterpolatedState() const;

		// --- State ---------------------------------------------------------------------------------------------

		double GetGasTemperature() const { return GasTemperature; }
		double GetCoolantTemperature() const { return CoolantTemperature; }
		double GetGasMoles() const;
		double GetGasMoles(EGasSpecies Species) const { return GasMoles[static_cast<int32>(Species)]; }
		double GetGasMolarMass() const;
		/** Heat capacity of the envelope gas at constant pressure, J/K (F9's altitude hold reads it). */
		double GetGasHeatCapacity() const { return GasHeatCapacityAtConstantPressure(); }
		const FRigHeatReadout& GetReadout() const { return Readout; }

		/** Totals since Initialise, mol: what the burner burned and made, and gas that left the envelope. */
		double GetHydrogenBurned() const { return HydrogenBurned; }
		double GetOxygenBurned() const { return OxygenBurned; }
		double GetWaterMade() const { return WaterMade; }
		double GetGasVented() const { return GasVented; }

		// --- Steady state and sizing ----------------------------------------------------------------------------------

		/** Envelope skin area, m^2 (a sphere of the envelope's volume). */
		double GetSkinArea() const;

		/** Heat the reactor delivers to the gas in steady state at a throttle, W: its output, capped by the exchanger. */
		double SteadyDeliveredHeat(double Throttle) const;

		/** Gas temperature the heat budget settles at, unattended, at an altitude: ambient + delivered / (U A), K. */
		double SteadyGasTemperature(double GameAltitude, double Throttle) const;

		/** Game altitude where the rig floats unattended at the reactor's current throttle, with the gas at its
		 *  steady temperature there (pure hydrogen). The highest such altitude; the table bottom if none. */
		double FindHeatedFloatAltitude() const;

		/** Heat that must reach the gas to float a mass at an altitude with an envelope and skin coefficient, W. */
		static double RequiredHeat(double Kilograms, double GameAltitude, double EnvelopeVolume, double SkinLossCoefficient);

	private:
		void StepHeat(double Dt);
		/** Moves the gas to the moles ambient pressure allows: spill if too many, take in ambient air if too few. */
		void BreatheTo(double Pressure, double AmbientTemperature, const FGasComposition& AmbientComposition, double Dt);
		double GasHeatCapacityAtConstantPressure() const;   // J/K for the whole envelope gas
		void PushToBuoyancy();

		FRigHeatConfig Config;
		FRigBuoyancy Buoyancy;
		FFluidSystem* Fluids = nullptr;

		double ReactorThrottle = 1.0;
		double BurnerThrottle = 0.0;
		int32 BurnerHydrogenPiece = 0;
		int32 BurnerOxygenPiece = 0;
		double VentOpening = 0.0;
		int32 BallastMassId = 0;
		bool bBallastDumpOpen = false;

		double GasMoles[GasSpeciesCount] = {};
		double GasTemperature = 330.0;
		double CoolantTemperature = 330.0;
		double LastPressure = 0.0;

		double HydrogenBurned = 0.0;
		double OxygenBurned = 0.0;
		double WaterMade = 0.0;
		double GasVented = 0.0;
		double BallastDumped = 0.0;
		double PendingGasHeat = 0.0;
		double OtherHeatTotal = 0.0;

		FRigHeatReadout Readout;
		FRigFlightState PreviousFlightState;
		double Accumulator = 0.0;
		int64 StepCount = 0;
	};
}
