// Every tunable number of the rig's engine and the methane separator (backlog F19), with its reasoning.
//
// The engine burns methane with stored oxygen (CH4 + 2 O2 -> CO2 + 2 H2O, Steve's choice, 2026-11-27) in a heat
// engine that turns a propeller. A propeller, not a rocket: in air this dense a propeller pushes a big mass of air a
// little, which takes far less propellant for the same push. At the starter numbers below the engine gets about 75 kN
// of static thrust-seconds per kg of propellant (methane and oxygen together); a methane-oxygen rocket gets about 3.5.
//
// Units: W, m, m^2, kg, mol, J, s, degrees where named.

#pragma once

#include "CoreMinimal.h"

namespace Gasp::Sim::EngineTuning
{
	// --- The burn -------------------------------------------------------------------------------------------------

	/** Heat released per mole of methane burned, J/mol: the lower heating value (the water leaves as vapour), from
	 *  standard tables. Physics, not a knob; here so the rates below read off one file. */
	inline constexpr double MethaneHeatOfCombustion = 802.3e3;

	/** Shaft power at full throttle, W. 200 kW (about 270 hp) is a light-aircraft engine; it drives the 10 t starter
	 *  rig and its 58 m envelope at about 6.5 m/s (23 km/h) in the working layer's air. Twice the power buys only about
	 *  a quarter more speed: the envelope's drag grows with the square of speed. */
	inline constexpr double ShaftPower = 2.0e5;

	/** Share of the fuel's heat the engine turns into shaft power. 0.30 is a supercharged piston engine; gas-fired
	 *  piston engines on the ground reach 0.35-0.40 and small turboshafts 0.20-0.25 (typical published figures, not
	 *  checked against one engine). Burning pure oxygen runs far too hot, so a real one would cool its flame with
	 *  recycled exhaust; that loses a little, which 0.30 allows for. */
	inline constexpr double ThermalEfficiency = 0.30;

	/** Methane at full throttle, mol/s: the fuel heat the shaft power needs, over the heat per mole. 0.831 mol/s is
	 *  13.3 g/s, or 0.80 kg a minute. */
	inline constexpr double MethanePerSecond = ShaftPower / ThermalEfficiency / MethaneHeatOfCombustion;

	/** Oxygen at full throttle, mol/s: two per methane. 1.66 mol/s is 53 g/s, or 3.2 kg a minute: about 270 times what
	 *  a resting suit breathes (F6, 11.7 g a minute), and a twelfth of what the burner takes (F4, 40 kg a minute). */
	inline constexpr double OxygenPerSecond = 2.0 * MethanePerSecond;

	// --- The propeller ----------------------------------------------------------------------------------------------

	/** Propeller diameter, m. 4 m is a big airship propeller (the Zeppelin NT's are about 2.7 m, the Hindenburg's were
	 *  6 m). A bigger disc pushes more air more slowly, which is more efficient, but it has to clear the deck. */
	inline constexpr double PropellerDiameter = 4.0;

	/** The propeller's thrust follows ideal momentum theory (an actuator disc), times this: the share of the ideal a
	 *  real propeller reaches, which is about 0.8-0.88 for a good one. At the starter rig's top speed the ideal itself
	 *  is only about 18% efficient (the disc is small for the push this envelope needs in thin air). */
	inline constexpr double PropellerEfficiency = 0.85;

	/** Where the propeller's hub is above the floor the engine stands on, m. Its tips clear 2.2 m, above anyone
	 *  standing on the deck. */
	inline constexpr double HubHeight = 4.2;

	// --- Steering ---------------------------------------------------------------------------------------------------

	/** How far the throttle moves for one press, 0-1. */
	inline constexpr double ThrottleStep = 0.25;

	/** How fast the engine swings round on its mast at full stick, degrees per second: a full turn in six seconds. */
	inline constexpr double SwingRate = 60.0;

	// --- Exhaust ------------------------------------------------------------------------------------------------

	/** Where the engine's exhaust (carbon dioxide and water) goes: a named F3 sink. It leaves the rig at once. */
	inline const TCHAR* const ExhaustSinkName = TEXT("EngineExhaust");

	// --- The methane separator ------------------------------------------------------------------------------------
	// Methane is about 0.45% of the air. It can't be condensed out where the rig flies: at the working layer (165 K)
	// methane needs about 25 bar of its own pressure to condense, so the air would have to be squeezed to over 5,000
	// bar; and freezing it out at 1 bar needs a coil below about 75 K, colder than any condenser (CondenserMinTemperature
	// is 100 K). The simplest honest route is what refineries use to pull methane out of hydrogen: a pressure-swing
	// adsorption bed. Activated carbon holds methane, ammonia and water strongly and lets hydrogen and helium through;
	// a cold trap ahead of it drops the ammonia and water. The model keeps only the methane and lets everything else
	// pass straight through. The work the bed's blowers and the swing take is not modelled, like the condenser's.

	/** Air the separator draws through its beds, m^3 a second at the rig's altitude. Twice a scoop's, since its fan
	 *  only pushes air through the beds and compresses just what it keeps. At the working layer that is 0.33 mol/s of
	 *  methane, 5.3 g/s or 0.32 kg a minute: running it keeps an engine going at about 40% throttle. */
	inline constexpr double SeparatorIntakeRate = 1.0;
}
