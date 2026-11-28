// Buoyancy core of the rig (backlog F2): mass and centre of mass, lift from a hot-hydrogen envelope, vertical drag,
// pitch and roll toward an off-centre load, all on a fixed timestep.
//
// Plain C++, no UObjects. The game owns one FRigBuoyancy per rig, feeds it frame times through Advance() (or calls
// Step() at its own fixed rate), and drives the rig actor from GetInterpolatedState(). Visual bob and tilt are
// smoothed from that state and never fed back in.
//
// Units and conventions:
// - Altitude is game metres (Unreal cm / 100), up positive; 0 is the 1 bar level. The atmosphere model is called at
//   altitude * BuoyancyTuning::GameToModelAltitudeScale. Vertical speed is game metres per second.
// - Rig-frame positions are metres, Unreal axes: X forward, Y right, Z up, origin anywhere (usually the deck).
// - Pitch is positive nose up; roll is positive right side down. Both in radians, rates in rad/s.
// - Mass in kg, forces in N, temperatures in K.
// - The envelope is open at the bottom like a hot-air balloon: its hydrogen is at ambient pressure and at the gas
//   temperature you set, and it breathes in and out as the rig climbs and sinks. Its gas is not in the rig's mass;
//   lift is the displaced air's weight minus the gas's weight.
// - Pitch and roll are treated as independent (small-angle coupling ignored). Lift acts at the centre of lift; the
//   rig turns about its centre of mass.

#pragma once

#include "CoreMinimal.h"

namespace Gasp::Sim
{
	/** The flight state the simulation integrates. */
	struct FRigFlightState
	{
		double Altitude = 0.0;       // game m above the 1 bar level
		double VerticalSpeed = 0.0;  // game m/s, up positive
		double Pitch = 0.0;          // rad, nose up positive
		double PitchRate = 0.0;      // rad/s
		double Roll = 0.0;           // rad, right side down positive
		double RollRate = 0.0;       // rad/s
		// F10: sideways drift through the air, from an external force (a tow line) or F19's engine. Metres and m/s along the rig's
		// placed heading (X bow, Y starboard), from where the rig would be riding the wind. Zero without one.
		double DriftX = 0.0;
		double DriftY = 0.0;
		double DriftSpeedX = 0.0;
		double DriftSpeedY = 0.0;
	};

	/** The envelope: how big it is and where its centre of lift sits in the rig frame. */
	struct FEnvelopeConfig
	{
		double Volume = 100000.0;                         // m^3
		FVector CentreOfLift = FVector(0.0, 0.0, 30.0);   // m, rig frame
	};

	/** Forces and air at the rig's current state, for HUDs, tests and tuning. */
	struct FRigForces
	{
		double ModelAltitude = 0.0;     // real m, what the atmosphere model was asked for
		double AmbientPressure = 0.0;   // Pa
		double AmbientTemperature = 0.0;// K
		double AmbientDensity = 0.0;    // kg/m^3
		double GasDensity = 0.0;        // kg/m^3, hydrogen in the envelope
		double GasMass = 0.0;           // kg in the envelope
		double Lift = 0.0;              // N, net buoyancy (displaced air minus gas), up
		double Weight = 0.0;            // N, the rig's point masses, down
		double Drag = 0.0;              // N, quadratic envelope drag, opposing the vertical speed
		double Damping = 0.0;           // N, linear damping, opposing the vertical speed
		double EffectiveMass = 0.0;     // kg: rig + gas + added air mass
		double Stiffness = 0.0;         // N per game m: how fast lift falls as the rig climbs
		double External = 0.0;          // N, up: the vertical part of the external force (F10's tow line pulls down)
	};

	class FRigBuoyancy
	{
	public:
		explicit FRigBuoyancy(const FEnvelopeConfig& InEnvelope = FEnvelopeConfig());

		// --- Mass ------------------------------------------------------------------------------------------------

		/** Adds a point mass (machine, tank, cargo, towed wreck) and returns its id for later changes. */
		int32 AddMass(double Kilograms, const FVector& Position);

		/** Changes a point mass, e.g. as a tank fills. False if the id is unknown. */
		bool SetMass(int32 Id, double Kilograms);

		/** Moves a point mass in the rig frame. False if the id is unknown. */
		bool SetMassPosition(int32 Id, const FVector& Position);

		/** Removes a point mass. False if the id is unknown. */
		bool RemoveMass(int32 Id);

		/** One point mass, kg (F4's ballast dump reads it). Zero if the id is unknown. */
		double GetMassOf(int32 Id) const;

		/** Sum of the point masses, kg. */
		double GetTotalMass() const;

		/** Centre of mass of the point masses in the rig frame, m. The origin when there is no mass. */
		FVector GetCentreOfMass() const;

		// --- Envelope --------------------------------------------------------------------------------------------

		/** Gas temperature, K. F4's FRigHeatModel sets it every step from the envelope's heat budget; set it directly
		 *  only for a rig without one. */
		void SetGasTemperature(double Kelvin);
		double GetGasTemperature() const { return GasTemperature; }

		/** Mean molar mass of the envelope gas, kg/mol (F4). Pure hydrogen by default; F4 raises it as the open mouth
		 *  takes in ambient air. The static helpers below always assume pure hydrogen. */
		void SetGasMolarMass(double KilogramsPerMole);
		double GetGasMolarMass() const { return GasMolarMass; }

		void SetEnvelope(const FEnvelopeConfig& InEnvelope) { Envelope = InEnvelope; }
		const FEnvelopeConfig& GetEnvelope() const { return Envelope; }

		// --- External force (F10) ---------------------------------------------------------------------------------

		/**
		 * One outside force on the rig, N, applied at a rig-frame point (m) until changed or cleared: a tow line's
		 * pull. The force is in the level frame of the rig's heading (X bow, Y starboard, Z up). Its vertical part is a
		 * load at that point (it sinks and tilts the rig); its horizontal part drifts the rig through the air against
		 * the envelope's drag, which acts at the centre of lift. Moments are taken about the centre of mass with the
		 * point's untilted rig-frame offset (small angles, like the rest of the attitude model).
		 */
		void SetExternalForce(const FVector& ForceNewtons, const FVector& RigPoint);
		void ClearExternalForce();
		const FVector& GetExternalForce() const { return ExternalForce; }
		const FVector& GetExternalForcePoint() const { return ExternalPoint; }

		/** F19: the engine's thrust, N, at a rig-frame point (m), in the same level frame as the external force and
		 *  acting alongside it until changed. Zero clears it. */
		void SetThrust(const FVector& ForceNewtons, const FVector& RigPoint);
		const FVector& GetThrust() const { return Thrust; }

		/** F19: sideways drag per (m/s)^2 in air of a density, N s^2/m^2: the envelope's (F2's coefficient on its
		 *  sphere-equivalent cross-section) plus the hull's (BuoyancyTuning::HullSideDragArea). Drag is this times the
		 *  speed squared, against the motion. */
		static double SideDragFactor(double AirDensity, double EnvelopeVolume);

		// --- State and stepping ----------------------------------------------------------------------------------

		/** Sets the state and clears the frame accumulator (teleport, load, restart). */
		void SetState(const FRigFlightState& InState);
		const FRigFlightState& GetState() const { return State; }

		/** Runs as many fixed steps as the frame time covers (at most MaxStepsPerFrame) and keeps the remainder for
		 *  the next frame. Returns the number of steps run. */
		int32 Advance(double FrameSeconds);

		/** Runs one step of Dt seconds. Advance() calls this with BuoyancyTuning::FixedStep. */
		void Step(double Dt);

		/** The state blended between the last two fixed steps by the time left in the accumulator. Use it for
		 *  rendering only. */
		FRigFlightState GetInterpolatedState() const;

		/** Fixed steps run since construction or the last SetState. */
		int64 GetStepCount() const { return StepCount; }

		/** Forces at the current state. */
		FRigForces ComputeForces() const;

		/** True once the rig is below crush depth (F13 ends the run). */
		bool IsPastCrushDepth() const;

		// --- Static helpers --------------------------------------------------------------------------------------

		/** Converts game altitude to the atmosphere model's altitude (real metres). */
		static double ToModelAltitude(double GameAltitude);

		/** Net lift per cubic metre of envelope, kg of mass it can hold up, at a game altitude and gas temperature. */
		static double LiftPerCubicMetre(double GameAltitude, double GasTemperature);

		/** Envelope volume needed to float a mass at a game altitude, m^3. Infinity if the gas gives no lift. */
		static double RequiredVolume(double Kilograms, double GameAltitude, double GasTemperature);

		/** Gas temperature needed to float a mass with an envelope at a game altitude, K. Infinity if even an
		 *  infinitely hot gas cannot do it (the envelope is too small). */
		static double RequiredGasTemperature(double Kilograms, double GameAltitude, double Volume);

		/** Game altitude where lift equals weight for the current mass, envelope and gas temperature: the highest such
		 *  altitude, which is the stable one (lift falls as the rig climbs). The table top if the rig floats above
		 *  it; the table bottom if lift never reaches the weight (the rig sinks past crush depth). Note that with a
		 *  fixed gas temperature, air hotter than the gas deep down gives less lift, even none. */
		double FindFloatAltitude() const;

	private:
		struct FPointMass
		{
			int32 Id = 0;
			double Mass = 0.0;
			FVector Position = FVector::ZeroVector;
		};

		FPointMass* FindMass(int32 Id);
		double LiftAt(double GameAltitude) const;
		/** Moment of inertia about the centre of mass, kg m^2. Axis 0 is pitch (XZ plane), 1 is roll (YZ plane).
		 *  The envelope's gas and added air count as a solid sphere at the centre of lift. */
		double AttitudeInertia(int32 Axis, const FVector& CentreOfMass, double EnvelopeMass) const;

		FEnvelopeConfig Envelope;
		TArray<FPointMass> Masses;
		int32 NextMassId = 1;
		double GasTemperature = 330.0;
		double GasMolarMass = 2.01588e-3;   // pure hydrogen, MolarMassOf(EGasSpecies::H2)

		FVector ExternalForce = FVector::ZeroVector;
		FVector ExternalPoint = FVector::ZeroVector;
		FVector Thrust = FVector::ZeroVector;
		FVector ThrustPoint = FVector::ZeroVector;

		FRigFlightState State;
		FRigFlightState PreviousState;
		double Accumulator = 0.0;
		int64 StepCount = 0;
	};
}
