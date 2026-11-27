// Every tunable number of the fluid volumes (backlog F3), in one place, with its reasoning.
//
// Units: m^3, Pa, K, mol, J, s. The fixed step and the altitude scale are F2's (see GaspBuoyancyTuning.h); they are
// re-exported here so the two models always run on the same clock and the same altitude.
//
// The heat capacities and densities below are physical properties, but they vary with temperature and the model uses
// one value each, so they are tunables: each says where it holds best.

#pragma once

#include "CoreMinimal.h"
#include "Sim/GaspAtmosphereTuning.h"
#include "Sim/GaspBuoyancyTuning.h"
#include "Sim/GaspGas.h"

namespace Gasp::Sim::FluidTuning
{
	// --- Clock and altitude (shared with F2) ----------------------------------------------------------------------

	/** Fixed simulation step, s: F2's, so fluids and buoyancy advance together. */
	inline constexpr double FixedStep = BuoyancyTuning::FixedStep;

	/** Most fixed steps one rendered frame may run: F2's, for the same reason (no spiral of death). */
	inline constexpr int32 MaxStepsPerFrame = BuoyancyTuning::MaxStepsPerFrame;

	/** Real metres of altitude per game metre: F2's. Scoops sample the atmosphere at game altitude times this. */
	inline constexpr double GameToModelAltitudeScale = BuoyancyTuning::GameToModelAltitudeScale;

	// --- Gas heat capacities --------------------------------------------------------------------------------------

	/** Molar heat capacity at constant volume of each species as a gas, J/(mol K), in EGasSpecies order.
	 *  - H2 20.5: about 5/2 R, right for normal hydrogen from about 200 K up. Colder, its rotation freezes out and the
	 *    true value falls toward 3/2 R (12.5) at 80 K; at the working layer's 165 K it is about 19.
	 *  - He 12.47: 3/2 R, exact for a monatomic gas.
	 *  - CH4 27.4, NH3 27.8, H2O 25.3, O2 21.0, CO2 28.8 (F19): Cp - R from standard tables at 298 K. */
	inline constexpr double GasHeatCapacity[GasSpeciesCount] = { 20.5, 12.47, 27.4, 27.8, 25.3, 21.0, 28.8 };

	// --- Condensed phase (liquid or ice) ----------------------------------------------------------------------------
	// Only ammonia and water condense: F1 gives the others no vapour-pressure curve, and in a tank they stay gas over
	// the rig's whole range (oxygen is above its critical temperature, 155 K, everywhere the rig can go; methane
	// would need about 25 bar at 165 K, and the model gives it no curve, so a methane tank is ideal gas at any pressure).
	// Carbon dioxide (F19, the engines' exhaust) would freeze out below about 195 K at 1 bar, but it never stays on
	// the rig: the exhaust is vented as soon as it is made. Below its triple point the condensed phase is ice; the model calls it
	// "condensed" and uses one heat capacity and one density for both.

	/** True for species that can condense in a tank: those with a vapour-pressure curve in F1. */
	inline constexpr bool CanCondense(EGasSpecies Species)
	{
		return Species == EGasSpecies::NH3 || Species == EGasSpecies::H2O;
	}

	/** Molar heat capacity of each species when condensed, J/(mol K). Ammonia 80: liquid ammonia near 240 K
	 *  (solid is about 50 near 180 K). Water 75.3: liquid water at 298 K (ice is about 38). Zero for species that never
	 *  condense. */
	inline constexpr double CondensedHeatCapacity[GasSpeciesCount] = { 0.0, 0.0, 0.0, 80.0, 75.3, 0.0, 0.0 };

	/** Density of each species when condensed, kg/m^3. Ammonia 682: liquid at its 240 K boiling point (ice is 817).
	 *  Water 1000. Only used for the room the liquid takes up. Zero for species that never condense. */
	inline constexpr double CondensedDensity[GasSpeciesCount] = { 0.0, 0.0, 0.0, 682.0, 1000.0, 0.0, 0.0 };

	/** Latent heat of each condensable, J/mol: the same values F1's vapour-pressure curves use (L = (L/R) * R), so
	 *  the energy a phase change moves agrees with the curve that decides it. Ammonia's 31.2 kJ/mol is the
	 *  sublimation value; liquid ammonia's vaporisation heat is lower (23.3 kJ/mol), so warm ammonia in a tank
	 *  condenses a little too readily. F1's curve and this number change together. */
	inline constexpr double LatentHeat[GasSpeciesCount] = {
		0.0, 0.0, 0.0,
		AtmosphereTuning::AmmoniaLatentHeatOverR * GasConstant,
		AtmosphereTuning::WaterLatentHeatOverR * GasConstant,
		0.0, 0.0 };

	/** Temperature at which the latent heat above is exact, K: each curve's anchor (triple point). */
	inline constexpr double LatentHeatReferenceTemperature[GasSpeciesCount] = {
		0.0, 0.0, 0.0,
		AtmosphereTuning::AmmoniaTriplePointTemperature,
		AtmosphereTuning::WaterTriplePointTemperature,
		0.0, 0.0 };

	// --- Valves -----------------------------------------------------------------------------------------------------

	/** Default valve conductance, mol/(s Pa): molar flow per pascal of pressure difference. Between two 1 m^3 tanks
	 *  of the working layer's air at 165 K this closes a pressure gap with a time constant of about 0.9 s. Measured
	 *  (Gasp.Sim.Fluids.ValveEqualisesWithoutOvershoot): a 1 m^3 tank at 10 bar opened into a 2 m^3 tank at 1 bar
	 *  joins it in about 15 s, which reads as a valve, not a door. */
	inline constexpr double DefaultValveConductance = 4.0e-4;

	/** How much harder pressure responds to flow than the isothermal estimate, at most. Gas pushed into a rigid tank
	 *  heats it (flow work) and the tank it leaves cools, so each side's pressure moves up to gamma = Cp/Cv times the
	 *  isothermal amount. 5/3 is the largest gamma of any gas (a monatomic one), so a step sized with it can never
	 *  push the pressures past each other. Condensation and flashing only soften the response further. */
	inline constexpr double FlowStiffnessSafety = 5.0 / 3.0;

	/** An open valve joins its two networks into one once their pressures are this close, Pa. 1 Pa is a hundred
	 *  thousandth of the working layer's pressure: far below what a gauge or the player could see. */
	inline constexpr double ValveJoinPressureTolerance = 1.0;

	/** The same, relative to the higher of the two pressures, for high-pressure networks where 1 Pa takes long to
	 *  reach. The larger of the two tolerances applies. */
	inline constexpr double ValveJoinRelativeTolerance = 1.0e-6;

	// --- Scoops -------------------------------------------------------------------------------------------------

	/** Default scoop intake, m^3 of ambient air per second. At the working layer (1 bar, 165 K) that is 36 mol/s, or
	 *  about 84 g/s: a 1 m^3 tank fills to 10 bar in about 25 s. */
	inline constexpr double DefaultScoopIntakeRate = 0.5;

	/** Default highest pressure a scoop's compressor delivers, Pa. 10 bar is a modest industrial compressor and keeps
	 *  tanks light: a 1 m^3 tank of the working layer's air at 10 bar holds about 1.7 kg. */
	inline constexpr double DefaultScoopMaxPressure = 1.0e6;

	/** Share of the maximum pressure over which the scoop throttles down to zero, so a network approaches the
	 *  maximum smoothly instead of overshooting it. */
	inline constexpr double ScoopThrottleBand = 0.05;

	/** The scoop has an aftercooler: air reaches the network at the ambient temperature, its heat of compression
	 *  given back to the sky. Without one, filling an empty tank heats it by gamma (about 1.4 here, so to about 230 K
	 *  at the working layer), and only F4's heat exchange would cool it again. */
	inline constexpr bool bScoopAftercooled = true;

	// --- Solver and limits ------------------------------------------------------------------------------------------

	/** Smallest share of a volume left for gas when liquid nearly fills it. Liquid is incompressible, so a truly full
	 *  tank would need infinite pressure; past this point the model keeps the mass but reports the volume overfull
	 *  (tanks bursting is later work). */
	inline constexpr double MinGasVolumeFraction = 1.0e-3;

	/** Temperature range the phase solver searches, K. Far outside anything the rig sees (the air runs 110-390 K). */
	inline constexpr double MinTemperature = 10.0;
	inline constexpr double MaxTemperature = 3000.0;

	/** The phase solver stops when the temperature moves less than this, K. */
	inline constexpr double TemperatureTolerance = 1.0e-9;

	/** Most iterations of the phase solver. Newton's method converges in 2-5; the rest is bisection's safety net. */
	inline constexpr int32 MaxSolverIterations = 60;

	/** Below this many moles a volume counts as empty: its pressure is zero and its temperature stays as it was. */
	inline constexpr double EmptyMoles = 1.0e-12;
}
