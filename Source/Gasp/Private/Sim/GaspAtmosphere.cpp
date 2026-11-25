#include "Sim/GaspAtmosphere.h"

#include "Sim/GaspAtmosphereTuning.h"

namespace Gasp::Sim
{
	namespace Tuning = AtmosphereTuning;

	namespace
	{
		constexpr int32 TableIndexOf(double Altitude)
		{
			return static_cast<int32>((Altitude - Tuning::TableBottom) / Tuning::TableStep + 0.5);
		}

		static_assert(Tuning::TableTop > 0.0 && Tuning::TableBottom < Tuning::CrushDepthAltitude,
			"The table must cover the 1 bar level and crush depth");
		static_assert(Tuning::HighSkyBottom > Tuning::UpperLayerBottom
			&& Tuning::UpperLayerBottom > Tuning::LowerLayerBottom
			&& Tuning::LowerLayerBottom > Tuning::CrushDepthAltitude,
			"Layers must be listed top to bottom");

		/** d(ln P)/dz = -M g / (R T), with M from the composition at this pressure and temperature. */
		double SlopeOfLogPressure(double Altitude, double LogPressure)
		{
			const double Temperature = FAtmosphereModel::TemperatureAt(Altitude);
			const double MolarMass = FAtmosphereModel::CompositionAt(FMath::Exp(LogPressure), Temperature).MeanMolarMass();
			return -MolarMass * Tuning::Gravity / (GasConstant * Temperature);
		}
	}

	const FAtmosphereModel& FAtmosphereModel::Get()
	{
		static const FAtmosphereModel Model;
		return Model;
	}

	FAtmosphereModel::FAtmosphereModel()
	{
		const int32 NodeCount = TableIndexOf(Tuning::TableTop) + 1;
		const int32 ReferenceIndex = TableIndexOf(0.0);
		check(FMath::IsNearlyEqual(Tuning::TableBottom + ReferenceIndex * Tuning::TableStep, 0.0));

		LogPressure.SetNumZeroed(NodeCount);
		LogPressure[ReferenceIndex] = FMath::Loge(Tuning::ReferencePressure);

		// Classic RK4 from the 1 bar level outwards, up then down.
		for (const int32 Direction : { 1, -1 })
		{
			const double Step = Direction * Tuning::TableStep;
			for (int32 Index = ReferenceIndex; Index + Direction >= 0 && Index + Direction < NodeCount; Index += Direction)
			{
				const double Z = Tuning::TableBottom + Index * Tuning::TableStep;
				const double Y = LogPressure[Index];
				const double K1 = SlopeOfLogPressure(Z, Y);
				const double K2 = SlopeOfLogPressure(Z + Step / 2, Y + Step / 2 * K1);
				const double K3 = SlopeOfLogPressure(Z + Step / 2, Y + Step / 2 * K2);
				const double K4 = SlopeOfLogPressure(Z + Step, Y + Step * K3);
				LogPressure[Index + Direction] = Y + Step / 6 * (K1 + 2 * K2 + 2 * K3 + K4);
			}
		}

		LogPressureSlope.SetNumZeroed(NodeCount);
		for (int32 Index = 0; Index < NodeCount; ++Index)
		{
			LogPressureSlope[Index] = SlopeOfLogPressure(Tuning::TableBottom + Index * Tuning::TableStep, LogPressure[Index]);
		}
	}

	double FAtmosphereModel::LogPressureAt(double Altitude) const
	{
		const double Position = (Altitude - Tuning::TableBottom) / Tuning::TableStep;
		const int32 Lower = FMath::Clamp(FMath::FloorToInt32(Position), 0, LogPressure.Num() - 2);
		const double T = Position - Lower;

		// Cubic Hermite between nodes, using the hydrostatic slope at each node, so the pressure gradient stays smooth
		// and matches rho g to well under a part per million.
		const double T2 = T * T;
		const double T3 = T2 * T;
		const double H00 = 2 * T3 - 3 * T2 + 1;
		const double H10 = T3 - 2 * T2 + T;
		const double H01 = -2 * T3 + 3 * T2;
		const double H11 = T3 - T2;
		const double Step = Tuning::TableStep;
		return H00 * LogPressure[Lower] + H10 * Step * LogPressureSlope[Lower]
			+ H01 * LogPressure[Lower + 1] + H11 * Step * LogPressureSlope[Lower + 1];
	}

	FAtmosphereSample FAtmosphereModel::Sample(double Altitude) const
	{
		FAtmosphereSample Result;
		Result.bClamped = Altitude > Tuning::TableTop || Altitude < Tuning::TableBottom;
		Result.Altitude = FMath::Clamp(Altitude, Tuning::TableBottom, Tuning::TableTop);
		Result.Pressure = FMath::Exp(LogPressureAt(Result.Altitude));
		Result.Temperature = TemperatureAt(Result.Altitude);
		Result.Composition = CompositionAt(Result.Pressure, Result.Temperature);
		Result.MeanMolarMass = Result.Composition.MeanMolarMass();
		Result.Density = Result.Pressure * Result.MeanMolarMass / (GasConstant * Result.Temperature);
		Result.WindSpeed = WindSpeedAt(Result.Altitude);
		Result.Layer = LayerAt(Result.Altitude);
		return Result;
	}

	double FAtmosphereModel::TemperatureAt(double Altitude)
	{
		if (Altitude >= Tuning::TropopauseAltitude)
		{
			return Tuning::TropopauseTemperature;
		}
		return Tuning::ReferenceTemperature - Tuning::TroposphereLapseRate * Altitude;
	}

	double FAtmosphereModel::WindSpeedAt(double Altitude)
	{
		const auto& Profile = Tuning::WindProfile;
		constexpr int32 Count = UE_ARRAY_COUNT(Tuning::WindProfile);
		if (Altitude >= Profile[0].Altitude)
		{
			return Profile[0].Speed;
		}
		for (int32 Index = 1; Index < Count; ++Index)
		{
			if (Altitude >= Profile[Index].Altitude)
			{
				const double Alpha = (Altitude - Profile[Index].Altitude) / (Profile[Index - 1].Altitude - Profile[Index].Altitude);
				return FMath::Lerp(Profile[Index].Speed, Profile[Index - 1].Speed, Alpha);
			}
		}
		return Profile[Count - 1].Speed;
	}

	EAtmosphereLayer FAtmosphereModel::LayerAt(double Altitude)
	{
		if (Altitude >= Tuning::HighSkyBottom) { return EAtmosphereLayer::HighSky; }
		if (Altitude >= Tuning::UpperLayerBottom) { return EAtmosphereLayer::Upper; }
		if (Altitude >= Tuning::LowerLayerBottom) { return EAtmosphereLayer::Lower; }
		if (Altitude >= Tuning::CrushDepthAltitude) { return EAtmosphereLayer::Deep; }
		return EAtmosphereLayer::PastCrushDepth;
	}

	double FAtmosphereModel::LayerBottom(EAtmosphereLayer Layer)
	{
		switch (Layer)
		{
		case EAtmosphereLayer::HighSky: return Tuning::HighSkyBottom;
		case EAtmosphereLayer::Upper:   return Tuning::UpperLayerBottom;
		case EAtmosphereLayer::Lower:   return Tuning::LowerLayerBottom;
		case EAtmosphereLayer::Deep:    return Tuning::CrushDepthAltitude;
		default:                        return Tuning::TableBottom;
		}
	}

	double FAtmosphereModel::LayerTop(EAtmosphereLayer Layer)
	{
		switch (Layer)
		{
		case EAtmosphereLayer::HighSky: return Tuning::TableTop;
		case EAtmosphereLayer::Upper:   return Tuning::HighSkyBottom;
		case EAtmosphereLayer::Lower:   return Tuning::UpperLayerBottom;
		case EAtmosphereLayer::Deep:    return Tuning::LowerLayerBottom;
		default:                        return Tuning::CrushDepthAltitude;
		}
	}

	double FAtmosphereModel::CrushDepth()
	{
		return Tuning::CrushDepthAltitude;
	}

	bool FAtmosphereModel::IsPastCrushDepth(double Altitude)
	{
		return Altitude < Tuning::CrushDepthAltitude;
	}

	double FAtmosphereModel::SaturationVapourPressure(EGasSpecies Species, double Temperature)
	{
		switch (Species)
		{
		case EGasSpecies::NH3:
			return Tuning::AmmoniaTriplePointPressure
				* FMath::Exp(-Tuning::AmmoniaLatentHeatOverR * (1.0 / Temperature - 1.0 / Tuning::AmmoniaTriplePointTemperature));
		case EGasSpecies::H2O:
			return Tuning::WaterTriplePointPressure
				* FMath::Exp(-Tuning::WaterLatentHeatOverR * (1.0 / Temperature - 1.0 / Tuning::WaterTriplePointTemperature));
		default:
			return UE_DOUBLE_BIG_NUMBER;
		}
	}

	double FAtmosphereModel::DeepFraction(EGasSpecies Species)
	{
		switch (Species)
		{
		case EGasSpecies::NH3: return Tuning::DeepAmmoniaFraction;
		case EGasSpecies::H2O: return Tuning::DeepWaterFraction;
		default:               return 0.0;
		}
	}

	FGasComposition FAtmosphereModel::CompositionAt(double Pressure, double Temperature)
	{
		FGasComposition Result;
		Result[EGasSpecies::NH3] = FMath::Min(Tuning::DeepAmmoniaFraction, SaturationVapourPressure(EGasSpecies::NH3, Temperature) / Pressure);
		Result[EGasSpecies::H2O] = FMath::Min(Tuning::DeepWaterFraction, SaturationVapourPressure(EGasSpecies::H2O, Temperature) / Pressure);

		// The dry air shares what is left in fixed proportions; hydrogen takes the remainder so the sum is exactly 1.
		const double Dry = 1.0 - Result[EGasSpecies::NH3] - Result[EGasSpecies::H2O];
		Result[EGasSpecies::He] = Tuning::DryHeliumFraction * Dry;
		Result[EGasSpecies::CH4] = Tuning::DryMethaneFraction * Dry;
		Result[EGasSpecies::H2] = Dry - Result[EGasSpecies::He] - Result[EGasSpecies::CH4];
		return Result;
	}

	double FAtmosphereModel::CloudBaseAltitude(EGasSpecies Species) const
	{
		const double Deep = DeepFraction(Species);
		if (Deep <= 0.0)
		{
			return Tuning::TableTop;
		}
		for (int32 Index = LogPressure.Num() - 1; Index >= 0; --Index)
		{
			const double Altitude = Tuning::TableBottom + Index * Tuning::TableStep;
			const FGasComposition Composition = CompositionAt(FMath::Exp(LogPressure[Index]), TemperatureAt(Altitude));
			if (Composition[Species] >= Deep)
			{
				return Altitude;
			}
		}
		return Tuning::TableBottom;
	}

	double FAtmosphereModel::TableTop() const
	{
		return Tuning::TableTop;
	}

	double FAtmosphereModel::TableBottom() const
	{
		return Tuning::TableBottom;
	}
}
