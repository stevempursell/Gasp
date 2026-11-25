// Every tunable number of the atmosphere model (backlog F1), in one place.
//
// Altitudes are metres above the 1 bar reference level (positive up, negative below), the usual convention for gas
// giants. They are physical metres, not Unreal centimetres; convert at the call site.
//
// The planet is fictional: Saturn-like air and gravity, but orbiting at 2-3 times Earth's distance, so it is warmer
// than Saturn and its profile looks more like Jupiter's (Galileo probe, Voyager and Cassini radio occultations).
// Changing a number here changes the table; the tests check the rules (cloud decks inside their layers, hydrostatic
// balance, and so on), so they will say if a change breaks the world's layout.

#pragma once

#include "CoreMinimal.h"

namespace Gasp::Sim::AtmosphereTuning
{
	// --- Planet -------------------------------------------------------------------------------------------------

	/** Gravity, m/s^2. "Close to Earth's": Saturn's is 10.44 at its 1 bar level. */
	inline constexpr double Gravity = 10.4;

	/** Pressure at altitude 0, Pa. 1 bar by definition of the reference level. */
	inline constexpr double ReferencePressure = 1.0e5;

	// --- Temperature profile --------------------------------------------------------------------------------------

	/** Temperature at the 1 bar level, K. Jupiter's is 165 K and Saturn's 134 K; at 2-3 AU with bright clouds,
	 *  165 K is plausible. Far below freezing, as the brief wants for the upper clouds. */
	inline constexpr double ReferenceTemperature = 165.0;

	/** Specific heat of the air, J/(kg K). An H2/He mix at about 150-300 K is 11-13 kJ/(kg K). */
	inline constexpr double AirSpecificHeat = 12000.0;

	/** Lapse rate in the troposphere, K/m: the dry adiabat g/cp, about 0.87 K/km. The real moist adiabat is a little
	 *  shallower inside the cloud decks; we ignore that. */
	inline constexpr double TroposphereLapseRate = Gravity / AirSpecificHeat;

	/** Tropopause temperature, K. Jupiter's is about 110 K at 0.1-0.2 bar. Above it the air is isothermal. */
	inline constexpr double TropopauseTemperature = 110.0;

	/** Altitude of the tropopause, m (derived: about +63 km, 0.26 bar). */
	inline constexpr double TropopauseAltitude = (ReferenceTemperature - TropopauseTemperature) / TroposphereLapseRate;

	// --- Composition ----------------------------------------------------------------------------------------------

	/** Helium mole fraction of the dry air. Saturn's is about 0.11 (Cassini), Jupiter's 0.136 (Galileo). */
	inline constexpr double DryHeliumFraction = 0.11;

	/** Methane mole fraction of the dry air. Saturn's is about 0.0045. */
	inline constexpr double DryMethaneFraction = 0.0045;

	// Hydrogen makes up the rest of the dry air (about 0.8855).

	/** Ammonia mole fraction below its cloud deck. Saturn's deep ammonia is about 3-5e-4. Above the cloud base it is
	 *  limited by the vapour pressure of ammonia ice. */
	inline constexpr double DeepAmmoniaFraction = 4.0e-4;

	/** Water mole fraction below its cloud deck: about five times solar, between Jupiter and Saturn's estimates. Above
	 *  the cloud base it is limited by the vapour pressure of water. */
	inline constexpr double DeepWaterFraction = 5.0e-3;

	// Vapour pressure curves (Clausius-Clapeyron, anchored at each triple point).

	/** Ammonia triple point: 195.4 K, 6.06 kPa. Latent heat of sublimation about 31.2 kJ/mol, so L/R = 3753 K. */
	inline constexpr double AmmoniaTriplePointTemperature = 195.4;
	inline constexpr double AmmoniaTriplePointPressure = 6060.0;
	inline constexpr double AmmoniaLatentHeatOverR = 3753.0;

	/** Water triple point: 273.16 K, 611.657 Pa. Latent heat of vaporisation about 45 kJ/mol, so L/R = 5420 K. The
	 *  water cloud base sits near 300 K, so liquid is the right phase there. */
	inline constexpr double WaterTriplePointTemperature = 273.16;
	inline constexpr double WaterTriplePointPressure = 611.657;
	inline constexpr double WaterLatentHeatOverR = 5420.0;

	// --- Layers and crush depth ---------------------------------------------------------------------------------
	// Each layer runs from its bottom altitude (inclusive) up to the next layer's bottom.

	/** Bottom of the high sky: thin, cold air above the working layer. */
	inline constexpr double HighSkyBottom = 40000.0;

	/** Bottom of the upper working layer (the Upper Zephyr Band), 40 km to -40 km: about 0.4 to 1.9 bar, 130-200 K.
	 *  Holds the ammonia ice cloud deck (base near +13 km). */
	inline constexpr double UpperLayerBottom = -40000.0;

	/** Bottom of the lower layer, -40 km to -200 km: about 1.9 to 11 bar, 200-340 K. Faster winds; holds the water
	 *  cloud deck (base near -156 km, 7.4 bar, 300 K). */
	inline constexpr double LowerLayerBottom = -200000.0;

	/** Crush depth, m. Between the lower layer and here is the hot, crushing deep layer. About 16.8 bar and 382 K.
	 *  A rig that sinks below this is lost. */
	inline constexpr double CrushDepthAltitude = -250000.0;

	// --- Wind ---------------------------------------------------------------------------------------------------

	/** Zonal (east-west) wind speed relative to the planet's interior, m/s, at the given altitude; linear between
	 *  points, flat beyond the ends. Jupiter's winds grew from about 100 m/s at the cloud tops to 170 m/s at 4+ bar
	 *  (Galileo probe); these are gentler, and the lower layer is faster, as the brief wants. A floating rig drifts
	 *  with the air, so what matters is the difference between two altitudes (the lowered wind turbine). */
	struct FWindPoint
	{
		double Altitude;
		double Speed;
	};

	inline constexpr FWindPoint WindProfile[] = {
		{  100000.0,  30.0 },
		{   40000.0,  50.0 },
		{       0.0,  60.0 },
		{  -40000.0,  80.0 },
		{ -156000.0, 140.0 },
		{ -200000.0, 150.0 },
	};

	// --- Table ----------------------------------------------------------------------------------------------------

	/** Altitude range the table covers, m. Queries outside it are clamped to the edge. */
	inline constexpr double TableTop = 100000.0;
	inline constexpr double TableBottom = -300000.0;

	/** Integration and table step, m. 50 m keeps interpolation error far below a part per million. */
	inline constexpr double TableStep = 50.0;
}
