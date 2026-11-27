// Every rate and threshold of the suit vitals (backlog F6), in one place, with its reasoning.
//
// Two clocks:
// - "Body time" runs BodyTimeScale times faster than game time. Breathing, drinking, body heat, the suit heater and
//   the battery all run on body time, so each of them uses a real figure (per real second) and the game compresses
//   it, the same way Steve's 1:100 altitude scale compresses the sky. Change BodyTimeScale to make survival tighter
//   or looser without touching any real figure.
// - Game time (plain seconds of play) is used for things that are about the player's reaction, not the body's
//   chemistry: the hypoxia grace period and harm from heat and cold.
//
// Units: kg, litres, kelvin, watts, joules, seconds.

#pragma once

#include "CoreMinimal.h"

namespace GaspVitalsTuning
{
	// --- Clocks ---------------------------------------------------------------------------------------------------

	/** Body seconds per game second. 20 makes a full suit last about 46 minutes standing still and about 15 minutes
	 *  of constant walking, long enough to work a shift on the deck in a float test and short enough that canisters
	 *  matter. Real time (1) would make a suit last 15 hours. */
	inline constexpr double BodyTimeScale = 20.0;

	/** Fixed step of the vitals simulation, game seconds. 60 Hz, the same as the buoyancy core, so results do not
	 *  depend on the frame rate. */
	inline constexpr double FixedStep = 1.0 / 60.0;

	/** Most fixed steps one rendered frame may run (a 133 ms hitch in full); a longer stall drops the rest. */
	inline constexpr int32 MaxStepsPerFrame = 8;

	// --- Oxygen ---------------------------------------------------------------------------------------------------

	/** Oxygen a person uses at rest, kg per body second: 0.84 kg a day, NASA's design figure for a crew member. */
	inline constexpr double RestingOxygenPerSecond = 0.84 / 86400.0;

	/** Oxygen use relative to rest while walking on the deck. NASA measured spacewalk work at about 250-300 W of
	 *  metabolism against about 100 W at rest, so about 3 times. */
	inline constexpr double MovingMetabolicMultiplier = 3.0;

	/** Oxygen use relative to rest while airborne (a jump, a fall, being reeled in): a short, hard effort, about
	 *  6 times rest (running is 8-10 times). There is no sprint yet; when one lands it should sit about here. */
	inline constexpr double AirborneMetabolicMultiplier = 6.0;

	/** Speed over the deck, cm/s, above which the player counts as moving rather than resting. A shuffle below
	 *  0.5 m/s costs no more than standing. */
	inline constexpr double MovingSpeedThreshold = 50.0;

	/** The suit's oxygen tank, kg: the primary tank of NASA's EMU spacesuit holds about 0.54 kg (1.2 lb). */
	inline constexpr double SuitOxygenCapacity = 0.54;

	/** Oxygen in one deck canister, kg: a small medical cylinder (size M6, 170 litres of gas), about half a suit. */
	inline constexpr double CanisterOxygen = 0.25;

	/** Seconds of game time between the tank running dry and death. Time of useful consciousness breathing no
	 *  oxygen is about 10-15 s; we use the short end. */
	inline constexpr double HypoxiaGraceSeconds = 10.0;

	// --- Body heat and the suit -----------------------------------------------------------------------------------

	/** Heat a body makes per kg of oxygen burned, J/kg: about 20.1 kJ per litre of oxygen, 700 litres per kg. At rest
	 *  that is about 137 W, the textbook resting metabolism. */
	inline constexpr double MetabolicHeatPerKgOxygen = 20.1e3 * 700.0;

	/** The temperature the suit holds, K: 295 K (22 C), comfortable air next to the skin. */
	inline constexpr double ComfortTemperature = 295.0;

	/** Heat capacity of the body and the suit's inner layers, J/K: 70 kg at 3.5 kJ/(kg K), the body's specific heat.
	 *  The suit temperature is treated as one lump with the body. */
	inline constexpr double ThermalMass = 70.0 * 3500.0;

	/** Heat lost through the suit per kelvin between the suit and the outside air, W/K. About 2 m^2 of suit at
	 *  1 W/(m^2 K), a well insulated garment. In 165 K air that is 260 W, in 110 K air 370 W, so at rest the heater
	 *  makes up 120-230 W and walking keeps you warm on its own. */
	inline constexpr double HeatLossPerKelvin = 2.0;

	/** The heater's most power, W. The coldest air on the planet (110 K) needs about 230 W at rest, so this has room
	 *  to warm a chilled suit back up in a few minutes. */
	inline constexpr double HeaterMaxWatts = 600.0;

	/** How hard the thermostat pulls back towards comfort, W per kelvin off it. Small next to the thermal mass, so it
	 *  settles over minutes without overshoot. */
	inline constexpr double ThermostatGain = 60.0;

	/** Heat the suit can dump without power when the wearer runs hot (vents and a water sublimator), W. */
	inline constexpr double VentMaxWatts = 400.0;

	/** The suit battery, J: 2 kWh, a large pack (about 10 kg of lithium cells). At rest in 110 K air the heater
	 *  drains it in about 26 minutes of game time, in 165 K air about 50 minutes. Nothing recharges it yet. */
	inline constexpr double BatteryCapacity = 2000.0 * 3600.0;

	/** Below this suit temperature the cold does harm, K: 283 K (10 C) next to the skin is where shivering stops
	 *  keeping the core warm. */
	inline constexpr double ColdHarmTemperature = 283.0;

	/** Above this suit temperature the heat does harm, K: 313 K (40 C) of humid air is heat-stroke territory. */
	inline constexpr double HotHarmTemperature = 313.0;

	// --- Health ---------------------------------------------------------------------------------------------------

	/** Health, 0 to 100. Only heat and cold harm it for now; 0 is death. */
	inline constexpr double MaxHealth = 100.0;

	/** Harm past a temperature threshold, health per game second: HarmBase at the threshold plus HarmPerKelvin for
	 *  each kelvin past it. Just past the line you have 100 s to fix it; 10 K past, about 17 s. */
	inline constexpr double HarmBase = 1.0;
	inline constexpr double HarmPerKelvin = 0.5;

	/** Health regained per game second while inside the comfort band and breathing. */
	inline constexpr double HealthRecoveryPerSecond = 0.5;

	// --- Water ----------------------------------------------------------------------------------------------------

	/** Water a person needs at rest, litres per body second: 2.5 litres a day. */
	inline constexpr double RestingWaterPerSecond = 2.5 / 86400.0;

	/** Water use relative to rest while moving or airborne: sweat. */
	inline constexpr double ActiveWaterMultiplier = 1.5;

	/** Water the player can lose before they are impaired, litres. Losing about 3 litres (4% of body weight) brings
	 *  clear loss of strength and coordination. At rest that is about 86 minutes of game time. */
	inline constexpr double WaterReserve = 3.0;

	/** Movement speed while out of water, as a share of normal. Out of water impairs; it does not kill (yet). */
	inline constexpr double DehydratedSpeedFactor = 0.6;

	// --- Using things ---------------------------------------------------------------------------------------------

	/** How far from the eyes a canister can be used, cm, and how far off the view direction (cosine of the angle:
	 *  0.5 is 60 degrees). */
	inline constexpr double UseReach = 250.0;
	inline constexpr double UseConeCosine = 0.5;

	/** A canister is used by aiming at it (F17), as valves are: the view ray must meet its body, or pass within this
	 *  many cm of it. The reach above is then measured to where the ray meets it. */
	inline constexpr double CanisterAimSlack = 3.0;
}
