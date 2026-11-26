// Salvage tow (backlog F10): one drifting wreck, a grapple fired from a winch on the rig, and the tow line between.
//
// Plain C++, no UObjects. A tow belongs to one rig: it is the rig simulation's step hook (FRigSim::SetStepHook), so it
// runs on the same fixed 60 Hz clock, first in every step. Each step it works out the line's tension from where the
// winch and the wreck's hard point are, puts that pull on the rig (FRigBuoyancy::SetExternalForce) and moves the wreck.
//
// The wreck: a broken frame carrying a tank cluster, hanging under the torn remains of its own envelope. In a hydrogen
// and helium sky nothing cold floats, so the torn envelope works as a drogue: free, the wreck sinks slowly at a steady
// rate and drifts at its own wind offset past the rig. Its drag is linear in its speed through the air (a stand-in,
// solved implicitly so it is stable at any step): vertically it holds up the whole weight at the free sink speed;
// sideways it pulls towards the wind offset. Held still on the line, its whole weight hangs from the winch.
//
// The line: a flexible hose-line (the brief allows hoses for tow lines) on a winch with a spring in it, modelled as a
// spring-damper that only pulls: tension = stiffness x stretch + damping x stretching speed, when stretched past its
// rest length. It snaps above its break strength. The grapple pays it out to the hit, so it starts just slack; the
// winch reels it in. When the wreck's hard point reaches the winch the crew secure it: the tank cluster comes aboard
// as a load at the secured point (its metal is recorded as salvage), and the frame and torn envelope are cut loose
// and fall away. Cutting the line at any time releases everything.
//
// Frames: the tow frame is the air the rig floats in, level and turned to the rig's placed heading (X bow, Y
// starboard), metres, with Z the game altitude. The rig's deck origin sits at (drift X, drift Y, altitude) in it
// (FRigFlightState). Rig-frame points (the winch) are turned by the rig's pitch and roll as the deck is drawn.
//
// Units: kg, N, m, game m, s. Every number: TowTuning, with its reasoning.

#pragma once

#include "CoreMinimal.h"
#include "Sim/GaspBuoyancy.h"
#include "Sim/GaspRigSim.h"

namespace Gasp::Sim
{
	namespace TowTuning
	{
		// --- The wreck -----------------------------------------------------------------------------------------------

		/** Whole wreck under tow, kg: a 1.4 t aluminium frame, a 450 kg cluster of three gas tanks, and 650 kg of torn
		 *  envelope and rigging. */
		inline constexpr double WreckMass = 2500.0;
		/** What comes aboard when secured, kg: the tank cluster. The frame and the torn envelope are cut loose (Steve,
		 *  2026-11-25: the hold can't recover a few tonnes more, F9 report, so only the cluster comes aboard). */
		inline constexpr double WreckAboardMass = 450.0;
		/** Metal recorded as salvage when secured, kg (the tank cluster is all metal). */
		inline constexpr double WreckMetalMass = 450.0;
		/** Free sink speed under the torn envelope, game m/s: 6 m a minute. */
		inline constexpr double WreckSinkSpeed = 0.1;
		/** The wreck's own drift through the rig's air, m/s, tow frame: it overtakes the rig slowly from astern. */
		inline const FVector WreckWindOffset(0.15, 0.0, 0.0);
		/** Sideways drag, N per m/s of speed through the air: the torn envelope side-on. */
		inline constexpr double WreckSideDrag = 5000.0;
		/** The hard point the grapple bites on: the frame's top beam, m above the wreck's centre. */
		inline const FVector WreckHardPoint(0.0, 0.0, 1.5);

		// --- The line and winch ----------------------------------------------------------------------------------

		/** The winch, rig frame m: on the starboard rail, amidships, at the rail's height. */
		inline const FVector WinchPoint(0.0, 5.9, 1.1);
		/** Where the tank cluster's mass sits once secured, rig frame m: slung under the winch, outboard of the rail. */
		inline const FVector SecuredPoint(0.0, 6.4, -1.2);
		/** Grapple range, m: the drum holds 60 m of line. */
		inline constexpr double GrappleRange = 60.0;
		/** How far off the wreck's hard point an aim may be and still hit, degrees. */
		inline constexpr double GrappleAimCone = 10.0;
		/** Line stiffness, N/m: the winch's shock spring (the hose-line itself is far stiffer). 2.5 t hanging still
		 *  stretches it 1.3 m. */
		inline constexpr double LineStiffness = 20000.0;
		/** Line damping, N per m/s of stretching: about 0.7 of critical for the wreck's mass on the spring. */
		inline constexpr double LineDamping = 10000.0;
		/** Break strength, N: about 2.3 times the wreck's weight. */
		inline constexpr double LineBreakStrength = 60000.0;
		/** Reel-in speed, m/s. */
		inline constexpr double ReelSpeed = 0.5;
		/** Line length at which the wreck is at the winch, m. */
		inline constexpr double SecureLength = 2.0;
		/** How close the hard point must be to the winch to secure it, m, with the line reeled to SecureLength. */
		inline constexpr double SecureReach = 2.5;
	}

	struct FWreckConfig
	{
		double MassKg = TowTuning::WreckMass;
		double AboardKg = TowTuning::WreckAboardMass;
		double MetalKg = TowTuning::WreckMetalMass;
		double SinkSpeed = TowTuning::WreckSinkSpeed;
		FVector WindOffset = TowTuning::WreckWindOffset;
		double SideDrag = TowTuning::WreckSideDrag;
		FVector HardPoint = TowTuning::WreckHardPoint;
	};

	struct FTowLineConfig
	{
		FVector WinchPoint = TowTuning::WinchPoint;
		FVector SecuredPoint = TowTuning::SecuredPoint;
		double Range = TowTuning::GrappleRange;
		double AimConeDegrees = TowTuning::GrappleAimCone;
		double Stiffness = TowTuning::LineStiffness;
		double Damping = TowTuning::LineDamping;
		double BreakStrength = TowTuning::LineBreakStrength;
		double ReelSpeed = TowTuning::ReelSpeed;
		double SecureLength = TowTuning::SecureLength;
		double SecureReach = TowTuning::SecureReach;
	};

	/** Where the line is. */
	enum class ETowLine : uint8
	{
		/** On the drum, a grapple loaded: ready to fire. */
		Stowed,
		/** Fast to a wreck. */
		Attached,
	};

	/** What a grapple shot did. */
	enum class EGrappleResult : uint8
	{
		Hit,
		/** The hard point is beyond the line's range. */
		OutOfRange,
		/** Aimed too far off the hard point. */
		OffAim,
		/** No wreck to fire at. */
		NoWreck,
		/** The line is already out. */
		LineOut,
	};

	/** The last thing that happened to the line, for the helm readout and tests. */
	enum class ETowEvent : uint8
	{
		None,
		Hit,
		Missed,
		Broke,
		Cut,
		Secured,
	};

	/** The wreck, tow frame. */
	struct FWreckState
	{
		FVector Position = FVector::ZeroVector;  // its centre: m, m, game m
		FVector Velocity = FVector::ZeroVector;  // m/s through the rig's air
	};

	class GASP_API FTow : public IRigStepHook
	{
	public:
		explicit FTow(const FWreckConfig& InWreck = FWreckConfig(), const FTowLineConfig& InLine = FTowLineConfig());

		const FWreckConfig& GetWreckConfig() const { return WreckConfig; }
		const FTowLineConfig& GetLineConfig() const { return LineConfig; }

		// --- Frames ---------------------------------------------------------------------------------------------------

		/** A rig-frame point (m) in the tow frame for a flight state: turned by pitch and roll as the deck is drawn
		 *  (UGaspSimRigMotion), then moved to the rig's drift and altitude. */
		static FVector RigPointToTow(const FRigFlightState& State, const FVector& RigPoint);
		/** The rig's state as the tow sees it: the flight state, at the ground altitude when not flying. */
		static FRigFlightState RigStateOf(const FRigSim& Sim);
		/** The winch now, tow frame. */
		FVector GetWinchPoint(const FRigSim& Sim) const;

		// --- The wreck ------------------------------------------------------------------------------------------------

		/** Puts a wreck in the sky (replacing any, and stowing the line if it was fast to the old one). */
		void SpawnWreck(const FWreckState& State);
		/** Puts a wreck at an offset from the rig's deck origin (tow-frame axes, m), moving at its free drift. */
		void SpawnWreckNear(const FRigSim& Sim, const FVector& Offset);
		bool HasWreck() const { return bWreck; }
		const FWreckState& GetWreck() const { return Wreck; }
		/** The hard point, tow frame. */
		FVector GetHardPoint() const { return Wreck.Position + WreckConfig.HardPoint; }
		/** Its free drift: the wind offset sideways, sinking at its sink speed. */
		FVector GetFreeVelocity() const;
		/** Distance from the winch to the hard point, m (0 with no wreck). */
		double GetDistanceToWreck(const FRigSim& Sim) const;
		bool IsWreckInRange(const FRigSim& Sim) const;

		// --- The line ---------------------------------------------------------------------------------------------

		/** Fires the grapple from the winch along a tow-frame direction. It hits when the hard point is within range
		 *  and within the aim cone; the line is then paid out to the hit. */
		EGrappleResult FireGrapple(const FRigSim& Sim, const FVector& AimDirection);
		/** Fires straight at the hard point (the winch's sight locks on to it: the helm's A button). */
		EGrappleResult FireGrappleAtWreck(const FRigSim& Sim);
		/** Reels in while true. */
		void SetReeling(bool bInReeling) { bReeling = bInReeling; }
		bool IsReeling() const { return bReeling; }
		/** Cuts the line: the wreck is free and the rig carries nothing from it, from the next step. */
		void Cut();

		ETowLine GetLine() const { return Line; }
		bool IsAttached() const { return Line == ETowLine::Attached; }
		/** Tension at the last step, N. */
		double GetTension() const { return Tension; }
		/** The highest tension since the line was last fired, N. */
		double GetPeakTension() const { return PeakTension; }
		double GetRestLength() const { return RestLength; }
		/** Winch to hard point at the last step, m. */
		double GetLineLength() const { return LineLength; }

		ETowEvent GetLastEvent() const { return LastEvent; }
		/** Goes up by one at every event, so a reader can tell a new one from an old one. */
		int32 GetEventCount() const { return EventCount; }

		// --- Salvage ----------------------------------------------------------------------------------------------

		/** Metal recorded as salvage, kg, over every wreck secured. */
		double GetSalvageMetalKg() const { return SalvageMetalKg; }
		int32 GetSecuredCount() const { return SecuredLoads.Num(); }
		/** The rig loads of the secured tank clusters. */
		const TArray<int32>& GetSecuredLoads() const { return SecuredLoads; }

		// --- Stepping ---------------------------------------------------------------------------------------------

		/** One fixed step, first in FRigSim::Step: tension, the pull on the rig, securing, then the wreck's motion. */
		virtual void PreRigStep(FRigSim& Sim, double Dt) override;

	private:
		void Event(ETowEvent InEvent);
		void Stow();
		void Secure(FRigSim& Sim);

		FWreckConfig WreckConfig;
		FTowLineConfig LineConfig;

		bool bWreck = false;
		FWreckState Wreck;

		ETowLine Line = ETowLine::Stowed;
		bool bReeling = false;
		double RestLength = 0.0;
		double LineLength = 0.0;
		double Tension = 0.0;
		double PeakTension = 0.0;
		/** The winch at the last step, for its speed. */
		FVector PreviousWinch = FVector::ZeroVector;
		bool bHavePreviousWinch = false;
		/** True while this tow has a force set on the rig. */
		bool bPulling = false;

		ETowEvent LastEvent = ETowEvent::None;
		int32 EventCount = 0;

		double SalvageMetalKg = 0.0;
		TArray<int32> SecuredLoads;
	};
}
