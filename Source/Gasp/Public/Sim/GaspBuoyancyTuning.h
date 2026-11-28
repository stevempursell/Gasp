// Every tunable number of the buoyancy core (backlog F2), in one place, with its reasoning.
//
// The flight model works in game units: altitude in game metres (Unreal centimetres / 100), speeds in game metres per
// second, rig-frame positions in metres. Only the call into the atmosphere model is scaled (see GameToModelAltitude).
// Forces, masses and gravity are physical.

#pragma once

#include "CoreMinimal.h"

namespace Gasp::Sim::BuoyancyTuning
{
	// --- Vertical scale -------------------------------------------------------------------------------------------

	/** Real (model) metres of altitude per game metre (Steve, 2026-11-25: "about 1:100"). The atmosphere model stays
	 *  physically honest in real metres; the game compresses it so the 170 km dive from the working layer to the
	 *  water clouds is about 1.7 km. Side effect: the air thins 100 times faster per game metre than per real metre,
	 *  so a rig finds its float altitude 100 times closer and settles much faster than a real balloon would. */
	inline constexpr double GameToModelAltitudeScale = 100.0;

	// --- Timestep -------------------------------------------------------------------------------------------------

	/** Fixed simulation step, s. 60 Hz matches the Deck's frame-rate target and is tiny next to the rig's natural
	 *  periods (about 90 s vertically and several seconds in pitch and roll), so the semi-implicit Euler integrator
	 *  is accurate and stable. */
	inline constexpr double FixedStep = 1.0 / 60.0;

	/** Most fixed steps one rendered frame may run. 8 covers a 133 ms hitch in full; a longer stall drops the rest
	 *  instead of making the next frame slower still (the "spiral of death"). */
	inline constexpr int32 MaxStepsPerFrame = 8;

	// --- Envelope aerodynamics ----------------------------------------------------------------------------------

	/** Drag coefficient of the envelope moving vertically, on its sphere-equivalent cross-section. A sphere at high
	 *  Reynolds number is 0.2-0.5; measured hot-air balloons in vertical flight are about 0.4-0.6. */
	inline constexpr double EnvelopeDragCoefficient = 0.5;

	/** Added-mass coefficient: the share of the displaced air that must be accelerated with the envelope. 0.5 is the
	 *  potential-flow value for a sphere. With an envelope of 100,000 m^3 this is about 8 t, as much as the rig's own
	 *  hardware, which is why big balloons feel sluggish. */
	inline constexpr double EnvelopeAddedMassCoefficient = 0.5;

	/** F19: drag area (drag coefficient times frontal area) of everything below the envelope as the rig moves
	 *  sideways, m^2: the 20 x 12 m deck, the cabin, the machines and the rigging, about 50 m^2 of bluff shapes at a
	 *  coefficient of about 1. It adds to the envelope's sideways drag (about 1,300 m^2 of drag area: 0.5 on 2,600 m^2) and is a twenty-sixth
	 *  of it. Vertical motion keeps F2's envelope-only drag. */
	inline constexpr double HullSideDragArea = 50.0;

	// --- Damping --------------------------------------------------------------------------------------------------
	// Quadratic drag alone fades to nothing near the float altitude, so a real balloon creeps up and down for a long
	// time. The brief wants a rig that holds altitude without bouncing, so the model adds linear damping, stated as a
	// fraction of critical damping. It is recomputed every step from the rig's current stiffness and inertia, so the
	// feel is the same for a light rig and a heavy one. It stands in for effects not modelled (the envelope breathing
	// through its mouth, turbulent wake, crew trimming) and is the main knob for how lively the rig feels.

	/** Vertical damping ratio. 1.0 is critical: the fastest return to the float altitude with no overshoot. */
	inline constexpr double VerticalDampingRatio = 1.0;

	/** Pitch and roll damping ratio. 0.7 overshoots a new trim angle by about 5% and then settles: the ship visibly
	 *  leans into a load, which the brief wants ("the ship is the gauge"), without rocking. */
	inline constexpr double AttitudeDampingRatio = 0.7;

	/** Step used to measure the vertical stiffness (the change in lift with altitude), game metres. Lift is smooth
	 *  over a few hundred real metres, and 1 game metre (100 real metres) is two atmosphere table steps. */
	inline constexpr double StiffnessProbeAltitude = 1.0;

	/** Scan step when searching for the float altitude, game metres (1 km real). Lift changes smoothly over many
	 *  kilometres of real air, so one step never hides two crossings; bisection then finds the exact altitude. */
	inline constexpr double FloatSearchStep = 10.0;

	// --- Limits ---------------------------------------------------------------------------------------------------

	/** Lowest gas temperature the model accepts, K. Only guards against a zero or negative input. */
	inline constexpr double MinGasTemperature = 1.0;

	/** Smallest pitch or roll inertia, kg m^2, so a rig with all its mass in one point cannot divide by zero. */
	inline constexpr double MinAttitudeInertia = 1.0;
}
