// Atmosphere model of the gas giant (backlog F1): pressure, temperature, density, composition and wind by altitude.
//
// Plain C++, no UObjects. The table is built once, on first use, by integrating hydrostatic balance
// (dP/dz = -rho g, rho from the ideal gas law and the local mean molar mass) from the 1 bar level up and down.
// All tunable numbers live in GaspAtmosphereTuning.h.
//
// Altitudes are metres above the 1 bar level (positive up). Divide Unreal units (cm) by 100 before calling.

#pragma once

#include "CoreMinimal.h"
#include "Sim/GaspGas.h"

namespace Gasp::Sim
{
	/** Atmosphere layers, top to bottom. */
	enum class EAtmosphereLayer : uint8
	{
		HighSky,        // thin, cold air above the working layer
		Upper,          // the upper working layer, with the ammonia cloud deck
		Lower,          // the lower, faster layer, with the water cloud deck
		Deep,           // hot and crushing, down to crush depth
		PastCrushDepth  // a rig here is lost
	};

	/** The state of the air at one altitude. */
	struct FAtmosphereSample
	{
		double Altitude = 0.0;        // m, after clamping to the table
		double Pressure = 0.0;        // Pa
		double Temperature = 0.0;     // K
		double Density = 0.0;         // kg/m^3
		double MeanMolarMass = 0.0;   // kg/mol
		double WindSpeed = 0.0;       // m/s, zonal, relative to the planet's interior
		FGasComposition Composition;  // mole fractions, sum to 1
		EAtmosphereLayer Layer = EAtmosphereLayer::Upper;
		bool bClamped = false;        // the requested altitude was outside the table
	};

	class FAtmosphereModel
	{
	public:
		/** The planet's atmosphere, built on first call. Thread-safe. */
		static const FAtmosphereModel& Get();

		/** The air at an altitude, m above the 1 bar level. */
		FAtmosphereSample Sample(double Altitude) const;

		/** Temperature at an altitude, K (no table lookup needed). */
		static double TemperatureAt(double Altitude);

		/** Wind speed at an altitude, m/s. */
		static double WindSpeedAt(double Altitude);

		/** Which layer an altitude is in. */
		static EAtmosphereLayer LayerAt(double Altitude);

		/** Bottom altitude of a layer, m (inclusive). PastCrushDepth has no bottom and returns the table bottom. */
		static double LayerBottom(EAtmosphereLayer Layer);

		/** Top altitude of a layer, m (exclusive). HighSky has no top and returns the table top. */
		static double LayerTop(EAtmosphereLayer Layer);

		/** Crush depth, m. Below it the rig is lost. */
		static double CrushDepth();

		/** True when an altitude is below crush depth. */
		static bool IsPastCrushDepth(double Altitude);

		/** Air composition at a pressure and temperature: ammonia and water are capped by their vapour pressure. */
		static FGasComposition CompositionAt(double Pressure, double Temperature);

		/** Saturation vapour pressure of ammonia (over ice) or water (over liquid), Pa. Other species never condense
		 *  in this atmosphere and return a huge value. */
		static double SaturationVapourPressure(EGasSpecies Species, double Temperature);

		/** Mole fraction of a condensable species below its cloud deck. */
		static double DeepFraction(EGasSpecies Species);

		/** Altitude of a cloud base, m: the highest altitude where the species is still at its deep fraction. Found
		 *  from the table, accurate to one table step. Returns the table top for species that never condense. */
		double CloudBaseAltitude(EGasSpecies Species) const;

		double TableTop() const;
		double TableBottom() const;

	private:
		FAtmosphereModel();

		double LogPressureAt(double Altitude) const;

		TArray<double> LogPressure;      // ln(Pa) at TableBottom + Index * TableStep
		TArray<double> LogPressureSlope; // d ln(P)/dz at the same nodes, 1/m, for cubic Hermite interpolation
	};
}
