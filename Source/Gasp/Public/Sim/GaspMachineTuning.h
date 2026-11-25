// Every tunable number of the rig's machines as F8 wires them to the simulation, with its reasoning. The reactor,
// exchanger and burner themselves are F4's (GaspHeatTuning.h); scoops are F3's (GaspFluidTuning.h).
//
// Units: W, K, kg, m, s.

#pragma once

#include "CoreMinimal.h"

namespace Gasp::Sim::MachineTuning
{
	// --- Condenser -------------------------------------------------------------------------------------------------
	// A greybox condenser: a finned cold coil on its own small volume, part of whatever network it is piped into. While
	// it runs it pulls that whole network towards a set temperature, as fast as its cooling power allows. What it
	// condenses stays in the network (liquid takes room and has mass, as F3 models it). The heat it pulls out goes to a
	// radiator in the envelope's mouth, beside the reactor's exchanger, so it ends up in the envelope gas. The work a
	// real heat pump would need to lift that heat is not modelled yet.

	/** Most heat the condenser can pull out of its network, W. 50 kW cools a full 2.5 m^3 tank of the water deck's air
	 *  at 10 bar (about 300 kJ to bring 1 m^3 down to 0 C, F3) to its set point in about 15 s: a machine you watch work,
	 *  not one you wait on. It is 2% of the reactor's heat, so its radiator barely changes the envelope's budget. */
	inline constexpr double CondenserMaxHeat = 5.0e4;

	/** Default set temperature, K: 5 C. Cold enough to condense most of the water from the water deck's air (water's
	 *  vapour pressure is 0.87 kPa at 5 C against about 5 kPa in that air at 10 bar), warm enough that it stays liquid. */
	inline constexpr double CondenserDefaultTemperature = 278.15;

	/** Lowest set temperature a console or helm may ask for, K. Ammonia condenses below about 200 K at the working
	 *  layer's pressures; this keeps the coil above the coldest air in the model. */
	inline constexpr double CondenserMinTemperature = 100.0;

	// --- Starter rig ----------------------------------------------------------------------------------------------

	/** Reactor throttle the starter rig begins at. F4's 2.5 MW reactor floats the 10 t starter rig about 72 game m above
	 *  the 1 bar level at full throttle; at 0.8 (2.0 MW delivered) it floats right at the working layer's 1 bar level,
	 *  with a quarter of the reactor in hand for cargo or a climb. */
	inline constexpr double StarterReactorThrottle = 0.8;
}
