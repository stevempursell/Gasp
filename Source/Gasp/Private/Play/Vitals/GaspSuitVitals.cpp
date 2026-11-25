// The suit vitals model (backlog F6). See GaspSuitVitals.h.

#include "Play/Vitals/GaspSuitVitals.h"

#include "Play/Vitals/GaspVitalsTuning.h"


const TCHAR* LexToString(EGaspActivity Activity)
{
	switch (Activity)
	{
	case EGaspActivity::Moving: return TEXT("moving");
	case EGaspActivity::Airborne: return TEXT("airborne");
	case EGaspActivity::Rest:
	default: return TEXT("rest");
	}
}

const TCHAR* LexToString(EGaspDeathCause Cause)
{
	switch (Cause)
	{
	case EGaspDeathCause::Hypoxia: return TEXT("hypoxia (oxygen ran out)");
	case EGaspDeathCause::Cold: return TEXT("cold");
	case EGaspDeathCause::Heat: return TEXT("heat");
	case EGaspDeathCause::None:
	default: return TEXT("none");
	}
}

void FGaspSuitVitals::Reset()
{
	OxygenKg = GaspVitalsTuning::SuitOxygenCapacity;
	WaterLitres = GaspVitalsTuning::WaterReserve;
	SuitTemperature = GaspVitalsTuning::ComfortTemperature;
	BatteryJoules = GaspVitalsTuning::BatteryCapacity;
	Health = GaspVitalsTuning::MaxHealth;
	HypoxiaSeconds = 0.0;
	HeaterWatts = 0.0;
	VentWatts = 0.0;
	DeathCause = EGaspDeathCause::None;
	StepCount = 0;
	Accumulator = 0.0;
}

int32 FGaspSuitVitals::Advance(double DeltaSeconds, EGaspActivity Activity, const FGaspAmbient& Ambient)
{
	if (DeltaSeconds <= 0.0)
	{
		return 0;
	}
	Accumulator += DeltaSeconds;
	int32 Steps = 0;
	// A tiny tolerance so a frame that should land exactly on a step boundary is not lost to rounding.
	while (Accumulator >= GaspVitalsTuning::FixedStep - 1e-9 && Steps < GaspVitalsTuning::MaxStepsPerFrame)
	{
		Step(Activity, Ambient);
		Accumulator -= GaspVitalsTuning::FixedStep;
		++Steps;
	}
	if (Steps == GaspVitalsTuning::MaxStepsPerFrame && Accumulator >= GaspVitalsTuning::FixedStep)
	{
		Accumulator = 0.0; // A long stall: drop the rest rather than make the next frame slower still.
	}
	return Steps;
}

void FGaspSuitVitals::Step(EGaspActivity Activity, const FGaspAmbient& Ambient)
{
	if (IsDead())
	{
		return;
	}
	const double Dt = GaspVitalsTuning::FixedStep;
	const double BodyDt = Dt * GaspVitalsTuning::BodyTimeScale;
	++StepCount;

	// Oxygen and water.
	OxygenKg = FMath::Max(0.0, OxygenKg - OxygenRate(Activity) * Dt);
	WaterLitres = FMath::Max(0.0, WaterLitres - WaterRate(Activity) * Dt);

	// Heat. A body without oxygen soon stops making heat, but the grace period is too short for that to matter.
	const double Metabolic = MetabolicHeat(Activity);
	const double Loss = GaspVitalsTuning::HeatLossPerKelvin * (SuitTemperature - Ambient.Temperature);
	// The thermostat: what it takes to balance the flows, plus a pull back toward comfort.
	const double Wanted = Loss - Metabolic + GaspVitalsTuning::ThermostatGain * (GaspVitalsTuning::ComfortTemperature - SuitTemperature);
	HeaterWatts = 0.0;
	VentWatts = 0.0;
	if (Wanted > 0.0)
	{
		const double Available = BatteryJoules / BodyDt; // the most the battery can give over this step
		HeaterWatts = FMath::Min3(Wanted, GaspVitalsTuning::HeaterMaxWatts, Available);
		BatteryJoules = FMath::Max(0.0, BatteryJoules - HeaterWatts * BodyDt);
	}
	else
	{
		VentWatts = FMath::Min(-Wanted, GaspVitalsTuning::VentMaxWatts);
	}
	SuitTemperature += (Metabolic + HeaterWatts - VentWatts - Loss) / GaspVitalsTuning::ThermalMass * BodyDt;

	// Health: harm outside the comfort band, recovery inside it while breathing.
	const double Harm = HarmRate(SuitTemperature);
	if (Harm > 0.0)
	{
		Health = FMath::Max(0.0, Health - Harm * Dt);
		if (Health <= 0.0)
		{
			DeathCause = SuitTemperature < GaspVitalsTuning::ColdHarmTemperature ? EGaspDeathCause::Cold : EGaspDeathCause::Heat;
			return;
		}
	}
	else if (OxygenKg > 0.0)
	{
		Health = FMath::Min(GaspVitalsTuning::MaxHealth, Health + GaspVitalsTuning::HealthRecoveryPerSecond * Dt);
	}

	// Hypoxia.
	if (OxygenKg <= 0.0)
	{
		HypoxiaSeconds += Dt;
		if (HypoxiaSeconds >= GaspVitalsTuning::HypoxiaGraceSeconds - 1e-9)
		{
			DeathCause = EGaspDeathCause::Hypoxia;
		}
	}
	else
	{
		HypoxiaSeconds = 0.0;
	}
}

double FGaspSuitVitals::AddOxygen(double Kilograms)
{
	const double Taken = FMath::Clamp(GaspVitalsTuning::SuitOxygenCapacity - OxygenKg, 0.0, FMath::Max(0.0, Kilograms));
	OxygenKg += Taken;
	if (OxygenKg > 0.0)
	{
		HypoxiaSeconds = 0.0;
	}
	return Taken;
}

double FGaspSuitVitals::GetSpeedFactor() const
{
	return IsDehydrated() ? GaspVitalsTuning::DehydratedSpeedFactor : 1.0;
}

namespace
{
	double VitalsMetabolicMultiplier(EGaspActivity Activity)
	{
		switch (Activity)
		{
		case EGaspActivity::Moving: return GaspVitalsTuning::MovingMetabolicMultiplier;
		case EGaspActivity::Airborne: return GaspVitalsTuning::AirborneMetabolicMultiplier;
		case EGaspActivity::Rest:
		default: return 1.0;
		}
	}
}

double FGaspSuitVitals::OxygenRate(EGaspActivity Activity)
{
	return GaspVitalsTuning::RestingOxygenPerSecond * VitalsMetabolicMultiplier(Activity) * GaspVitalsTuning::BodyTimeScale;
}

double FGaspSuitVitals::WaterRate(EGaspActivity Activity)
{
	const double Multiplier = Activity == EGaspActivity::Rest ? 1.0 : GaspVitalsTuning::ActiveWaterMultiplier;
	return GaspVitalsTuning::RestingWaterPerSecond * Multiplier * GaspVitalsTuning::BodyTimeScale;
}

double FGaspSuitVitals::MetabolicHeat(EGaspActivity Activity)
{
	// Per body second: the oxygen burned per body second times the heat per kg.
	return GaspVitalsTuning::RestingOxygenPerSecond * VitalsMetabolicMultiplier(Activity) * GaspVitalsTuning::MetabolicHeatPerKgOxygen;
}

double FGaspSuitVitals::UnheatedTemperatureRate(double InSuitTemperature, double AmbientTemperature, EGaspActivity Activity)
{
	const double Net = MetabolicHeat(Activity) - GaspVitalsTuning::HeatLossPerKelvin * (InSuitTemperature - AmbientTemperature);
	return Net / GaspVitalsTuning::ThermalMass * GaspVitalsTuning::BodyTimeScale;
}

double FGaspSuitVitals::HarmRate(double InSuitTemperature)
{
	if (InSuitTemperature < GaspVitalsTuning::ColdHarmTemperature)
	{
		return GaspVitalsTuning::HarmBase + GaspVitalsTuning::HarmPerKelvin * (GaspVitalsTuning::ColdHarmTemperature - InSuitTemperature);
	}
	if (InSuitTemperature > GaspVitalsTuning::HotHarmTemperature)
	{
		return GaspVitalsTuning::HarmBase + GaspVitalsTuning::HarmPerKelvin * (InSuitTemperature - GaspVitalsTuning::HotHarmTemperature);
	}
	return 0.0;
}
