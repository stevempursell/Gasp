// Every tunable number of the heat model (backlog F4), in one place, with its reasoning.
//
// Units: W, J, K, m, m^2, mol, kg, s. The fixed step and the altitude scale are F2's (see GaspBuoyancyTuning.h), so
// heat, buoyancy and fluids advance on one clock and read the air at the same altitude. Gas heat capacities are F3's
// (GaspFluidTuning.h).
//
// Reference rig for the reasoning below: F2's test rig, 10 t under a 100,000 m^3 envelope (a sphere 57.6 m across,
// 10,400 m^2 of skin), floating at altitude 0 (1 bar, 165 K) with its hydrogen at 356 K. That envelope holds
// 3.4 million mol of hydrogen (6.8 t), which takes 97 MJ to warm by 1 K: its temperature moves slowly.

#pragma once

#include "CoreMinimal.h"
#include "Sim/GaspBuoyancyTuning.h"

namespace Gasp::Sim::HeatTuning
{
	// --- Clock (shared with F2 and F3) ----------------------------------------------------------------------------

	/** Fixed simulation step, s: F2's. */
	inline constexpr double FixedStep = BuoyancyTuning::FixedStep;

	/** Most fixed steps one rendered frame may run: F2's. */
	inline constexpr int32 MaxStepsPerFrame = BuoyancyTuning::MaxStepsPerFrame;

	// --- Reactor ----------------------------------------------------------------------------------------------------

	/** Heat the reactor puts into its coolant loop at full throttle, W. The 10 t reference rig needs 2.00 MW delivered
	 *  to its envelope to float unattended at altitude 0 with the skin below (Gasp.Sim.Heat.ExampleNumbers); 2.5 MW
	 *  leaves a quarter of margin for cargo, or lets that rig float about 72 game m higher. That is the low end of
	 *  today's micro-reactor designs (1-20 MW thermal): small enough to call "small". */
	inline constexpr double ReactorThermalPower = 2.5e6;

	/** Electric power at full throttle, W: "a little power". 100 kW is 4% of the heat, what a small thermoelectric or
	 *  Stirling set on the hot leg gives. It is stated apart from the thermal figure, which is the heat left for the
	 *  coolant after conversion. */
	inline constexpr double ReactorElectricPower = 1.0e5;

	// --- Coolant loop and heat exchanger -------------------------------------------------------------------------
	// The reactor heats a pumped helium loop; a finned exchanger in the envelope's mouth passes that heat to the
	// hydrogen. The loop is one lumped temperature. Heat passed = effectiveness x flow heat-capacity rate x (coolant
	// temperature - gas temperature), capped at the exchanger's capacity.

	/** Coolant flow heat-capacity rate (mass flow x specific heat), W/K. 20 kW/K is 3.9 kg/s of helium (5,193 J/kg K).
	 *  At full reactor power the coolant then runs about 156 K above the gas. */
	inline constexpr double CoolantFlowHeatCapacityRate = 2.0e4;

	/** Exchanger effectiveness, 0-1: the share of the largest possible heat transfer it achieves. 0.8 is a good
	 *  finned gas-to-gas exchanger. */
	inline constexpr double ExchangerEffectiveness = 0.8;

	/** Most heat the exchanger can pass, W. Sized above the reactor (4 MW) so the reactor, not the exchanger, sets the
	 *  heat at full throttle; a smaller exchanger makes the loop run hot and the reactor cut back. */
	inline constexpr double ExchangerCapacity = 4.0e6;

	/** Heat capacity of the loop (coolant, pipes, exchanger core), J/K. 2 MJ/K is about 4.4 t of steel. With the
	 *  exchanger's 16 kW/K that is a 2 minute time constant: throttle changes reach the envelope in minutes, not at
	 *  once. */
	inline constexpr double CoolantThermalMass = 2.0e6;

	/** Hottest the loop may run, K: a steel loop's working limit. Above CoolantMaxTemperature - CoolantCutbackBand the
	 *  reactor cuts its own output back, to zero at the limit, as a self-regulating reactor's negative temperature
	 *  coefficient would. */
	inline constexpr double CoolantMaxTemperature = 900.0;
	inline constexpr double CoolantCutbackBand = 50.0;

	// --- Envelope skin --------------------------------------------------------------------------------------------

	/** Heat lost through the envelope's skin per m^2 per K of gas over ambient, W/(m^2 K). 1.0 is an insulated double
	 *  skin: a 15 cm gap of still hydrogen (about 0.15 W/(m K) at 250 K) between two films. A single-skin hot-air
	 *  balloon loses 5-10, which would need a 10-20 MW reactor here. Radiation is folded into this one number. */
	inline constexpr double EnvelopeSkinLossCoefficient = 1.0;

	// --- Burners ----------------------------------------------------------------------------------------------------

	/** Heat a burner puts into the envelope at full throttle, W. 10 MW warms the reference envelope by about 0.1 K/s
	 *  and climbs the 10 t rig at about 0.12 game m/s (12 m/s real) over ten minutes (ExampleNumbers). Oxygen use
	 *  follows from it (see BurnerOxygenPerSecond): about 40 kg a minute. Smaller burners climb proportionally slower
	 *  for proportionally less oxygen. */
	inline constexpr double BurnerHeatPower = 1.0e7;

	/** Heat released per mole of hydrogen burned, J/mol: the lower heating value, 2 H2 + O2 -> 2 H2O with the water
	 *  leaving as vapour. Physics, not a knob; here so the rates below can be read off one file. */
	inline constexpr double HydrogenHeatOfCombustion = 241.8e3;

	/** Burn rates at full throttle, mol/s, from the power and the stoichiometry (2 H2 + O2 -> 2 H2O). */
	inline constexpr double BurnerHydrogenPerSecond = BurnerHeatPower / HydrogenHeatOfCombustion;   // 41.4 mol/s
	inline constexpr double BurnerOxygenPerSecond = 0.5 * BurnerHydrogenPerSecond;                 // 20.7 mol/s
	/** Oxygen at full throttle, kg per minute (39.7): about 3,400 times F6's resting suit use of 11.7 g/min. */
	inline constexpr double BurnerOxygenKgPerMinute = BurnerOxygenPerSecond * 31.9988e-3 * 60.0;

	/** Where the burner's water goes: a named F3 sink (it leaves with the flue gas). F8 may route it to a tank. */
	inline const TCHAR* const BurnerExhaustSinkName = TEXT("BurnerExhaust");

	// --- Vent -------------------------------------------------------------------------------------------------------
	// A crown valve. Hot gas leaves through it pushed by the envelope's buoyant head, (rho_air - rho_gas) g h with h
	// the envelope's height; cold ambient air comes in at the mouth to take its place.

	/** Vent opening at full open, m^2. 2 m^2 lets out 0.57% of the reference envelope's gas in 10 s (VentDropsLift):
	 *  10 s fully open drops the 10 t rig about 30 m, and 60 s about 275 m, before the reactor brings it back over
	 *  hours (ExampleNumbers). Hot-air balloons' crown valves are a few m^2. */
	inline constexpr double VentArea = 2.0;

	/** Discharge coefficient of the vent opening: 0.6 for a sharp-edged orifice. */
	inline constexpr double VentDischargeCoefficient = 0.6;

	// --- Ballast ----------------------------------------------------------------------------------------------------

	/** Water ballast dumped per second with the dump open, kg/s: a 10 cm gravity drain. */
	inline constexpr double BallastDumpRate = 20.0;

	// --- Limits -----------------------------------------------------------------------------------------------------

	/** Lowest temperature the envelope gas or coolant may reach, K. Only guards against nonsense inputs. */
	inline constexpr double MinTemperature = 10.0;

	/** Scan step when searching for the heated float altitude, game metres. As F2's search step. */
	inline constexpr double FloatSearchStep = 10.0;
}
