// The rig's engine (backlog F19): a methane-oxygen heat engine turning a propeller on a mast that swings round, so
// the rig can travel sideways.
//
// Plain C++, no UObjects. FRigSim owns one (Sim/GaspRigSim.h) and steps it before the flight each fixed step: it draws
// methane and oxygen from the two F3 pieces it is fed from (CH4 + 2 O2 -> CO2 + 2 H2O), vents the exhaust to a sink,
// and sets its thrust on the rig's buoyancy as a level force at the hub. The propellant leaves the rig with the
// exhaust, so the tanks it came from get lighter.
//
// The propeller's thrust comes from momentum theory for an actuator disc: for a shaft power P, an inflow speed V (the
// rig's speed through the air along the thrust) and air of density rho through a disc of area A,
//     eta P = T (V + w),   w = -V/2 + sqrt(V^2/4 + T / (2 rho A)),
// where w is the speed the disc adds to the air and eta EngineTuning::PropellerEfficiency. Standing still this gives
// T = (2 rho A (eta P)^2)^(1/3); moving, T falls toward eta P / V. Thinner air gives less thrust.
//
// The rig has no yaw in the model: it keeps the heading it was placed at, and the engine swings to push it any way.
// Its thrust's turning effect about the rig's vertical axis is ignored.
//
// Units: N, W, m, m/s, kg/m^3, mol, kg, s. Angles in degrees, 0 toward the bow, positive toward starboard.
// Tunables: GaspEngineTuning.h.

#pragma once

#include "CoreMinimal.h"

namespace Gasp::Sim
{
	class FFluidSystem;
	struct FRigFlightState;

	/** What the engine did at the last step, for the HUD, the helm, tests and tuning. */
	struct FRigEngineReadout
	{
		double Thrust = 0.0;              // N, along the engine's heading
		double ShaftPower = 0.0;          // W
		double Inflow = 0.0;              // m/s: the rig's speed through the air along the thrust (negative: backwards)
		double MethaneBurnRate = 0.0;     // mol/s
		double OxygenBurnRate = 0.0;      // mol/s
		double MethaneKgPerMinute = 0.0;
		double OxygenKgPerMinute = 0.0;
		/** True when the engine wanted to burn but a feed couldn't give it all (empty, or no higher than the air). */
		bool bStarved = false;
	};

	class GASP_API FRigEngine
	{
	public:
		/** Whether the rig has an engine: fed from two F3 pieces (methane first, oxygen second), its hub at a rig-frame
		 *  point (m). Zeros remove it. */
		void Install(int32 MethanePiece, int32 OxygenPiece, const FVector& HubPosition);
		void Remove() { Install(0, 0, FVector::ZeroVector); }
		bool IsInstalled() const { return MethanePiece != 0 || OxygenPiece != 0; }
		int32 GetMethanePiece() const { return MethanePiece; }
		int32 GetOxygenPiece() const { return OxygenPiece; }
		const FVector& GetHubPosition() const { return HubPosition; }

		/** Throttle, 0-1. */
		void SetThrottle(double Throttle);
		double GetThrottle() const { return Throttle; }

		/** The way the engine pushes, degrees from the bow, positive to starboard; kept within -180 to 180. */
		void SetHeading(double Degrees);
		double GetHeading() const { return Heading; }

		/** One fixed step: burns what the throttle asks for (as far as the feeds allow), vents the exhaust and returns
		 *  the thrust, N, in the rig's level frame (X bow, Y starboard, Z up). The flight state gives the rig's drift
		 *  through the air; the ambient pressure (Pa) is what the feeds push against; the density (kg/m^3) feeds the
		 *  propeller; the temperature (K) is the exhaust's as it leaves. */
		FVector Step(FFluidSystem& Fluids, const FRigFlightState& State, double AmbientPressure, double AmbientDensity,
			double AmbientTemperature, double Dt);

		const FRigEngineReadout& GetReadout() const { return Readout; }

		/** Totals since construction, mol. */
		double GetMethaneBurned() const { return MethaneBurned; }
		double GetOxygenBurned() const { return OxygenBurned; }

		// --- Physics, shared with tests --------------------------------------------------------------------------

		/** The propeller's disc area, m^2. */
		static double DiscArea();

		/** Thrust of a propeller of disc area A (m^2) turned with a shaft power (W) in air of a density (kg/m^3) moving
		 *  through it at an inflow speed (m/s; a negative inflow counts as standing still). Momentum theory, times
		 *  EngineTuning::PropellerEfficiency. */
		static double PropellerThrust(double ShaftPower, double Inflow, double AirDensity, double Area);

	private:
		int32 MethanePiece = 0;
		int32 OxygenPiece = 0;
		FVector HubPosition = FVector::ZeroVector;
		double Throttle = 0.0;
		double Heading = 0.0;
		FRigEngineReadout Readout;
		double MethaneBurned = 0.0;
		double OxygenBurned = 0.0;
	};
}
