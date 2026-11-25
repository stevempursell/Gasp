// The suit vitals model (backlog F6). See GaspSuitVitals.h.

#include "Play/Vitals/GaspSuitVitals.h"

#include "Play/Vitals/GaspVitalsTuning.h"

namespace Tuning = GaspVitalsTuning;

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
	OxygenKg = Tuning::SuitOxygenCapacity;
	WaterLitres = Tuning::WaterReserve;
	SuitTemperature = Tuning::ComfortTemperature;
	BatteryJoules = Tuning::BatteryCapacity;
	Health = Tuning::MaxHealth;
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
	while (Accumulator >= Tuning::FixedStep - 1e-9 && Steps < Tuning::MaxStepsPerFrame)
	{
		Step(Activity, Ambient);
		Accumulator -= Tuning::FixedStep;
		++Steps;
	}
	if (Steps == Tuning::MaxStepsPerFrame && Accumulator >= Tuning::FixedStep)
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
	const double Dt = Tuning::FixedStep;
	const double BodyDt = Dt * Tuning::BodyTimeScale;
	++StepCount;

	// Oxygen and water.
	OxygenKg = FMath::Max(0.0, OxygenKg - OxygenRate(Activity) * Dt);
	WaterLitres = FMath::Max(0.0, WaterLitres - WaterRate(Activity) * Dt);

	// Heat. A body without oxygen soon stops making heat, but the grace period is too short for that to matter.
	const double Metabolic = MetabolicHeat(Activity);
	const double Loss = Tuning::HeatLossPerKelvin * (SuitTemperature - Ambient.Temperature);
	// The thermostat: what it takes to balance the flows, plus a pull back toward comfort.
	const double Wanted = Loss - Metabolic + Tuning::ThermostatGain * (Tuning::ComfortTemperature - SuitTemperature);
	HeaterWatts = 0.0;
	VentWatts = 0.0;
	if (Wanted > 0.0)
	{
		const double Available = BatteryJoules / BodyDt; // the most the battery can give over this step
		HeaterWatts = FMath::Min3(Wanted, Tuning::HeaterMaxWatts, Available);
		BatteryJoules = FMath::Max(0.0, BatteryJoules - HeaterWatts * BodyDt);
	}
	else
	{
		VentWatts = FMath::Min(-Wanted, Tuning::VentMaxWatts);
	}
	SuitTemperature += (Metabolic + HeaterWatts - VentWatts - Loss) / Tuning::ThermalMass * BodyDt;

	// Health: harm outside the comfort band, recovery inside it while breathing.
	const double Harm = HarmRate(SuitTemperature);
	if (Harm > 0.0)
	{
		Health = FMath::Max(0.0, Health - Harm * Dt);
		if (Health <= 0.0)
		{
			DeathCause = SuitTemperature < Tuning::ColdHarmTemperature ? EGaspDeathCause::Cold : EGaspDeathCause::Heat;
			return;
		}
	}
	else if (OxygenKg > 0.0)
	{
		Health = FMath::Min(Tuning::MaxHealth, Health + Tuning::HealthRecoveryPerSecond * Dt);
	}

	// Hypoxia.
	if (OxygenKg <= 0.0)
	{
		HypoxiaSeconds += Dt;
		if (HypoxiaSeconds >= Tuning::HypoxiaGraceSeconds - 1e-9)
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
	const double Taken = FMath::Clamp(Tuning::SuitOxygenCapacity - OxygenKg, 0.0, FMath::Max(0.0, Kilograms));
	OxygenKg += Taken;
	if (OxygenKg > 0.0)
	{
		HypoxiaSeconds = 0.0;
	}
	return Taken;
}

double FGaspSuitVitals::GetSpeedFactor() const
{
	return IsDehydrated() ? Tuning::DehydratedSpeedFactor : 1.0;
}

namespace
{
	double MetabolicMultiplier(EGaspActivity Activity)
	{
		switch (Activity)
		{
		case EGaspActivity::Moving: return Tuning::MovingMetabolicMultiplier;
		case EGaspActivity::Airborne: return Tuning::AirborneMetabolicMultiplier;
		case EGaspActivity::Rest:
		default: return 1.0;
		}
	}
}

double FGaspSuitVitals::OxygenRate(EGaspActivity Activity)
{
	return Tuning::RestingOxygenPerSecond * MetabolicMultiplier(Activity) * Tuning::BodyTimeScale;
}

double FGaspSuitVitals::WaterRate(EGaspActivity Activity)
{
	const double Multiplier = Activity == EGaspActivity::Rest ? 1.0 : Tuning::ActiveWaterMultiplier;
	return Tuning::RestingWaterPerSecond * Multiplier * Tuning::BodyTimeScale;
}

double FGaspSuitVitals::MetabolicHeat(EGaspActivity Activity)
{
	// Per body second: the oxygen burned per body second times the heat per kg.
	return Tuning::RestingOxygenPerSecond * MetabolicMultiplier(Activity) * Tuning::MetabolicHeatPerKgOxygen;
}

double FGaspSuitVitals::UnheatedTemperatureRate(double InSuitTemperature, double AmbientTemperature, EGaspActivity Activity)
{
	const double Net = MetabolicHeat(Activity) - Tuning::HeatLossPerKelvin * (InSuitTemperature - AmbientTemperature);
	return Net / Tuning::ThermalMass * Tuning::BodyTimeScale;
}

double FGaspSuitVitals::HarmRate(double InSuitTemperature)
{
	if (InSuitTemperature < Tuning::ColdHarmTemperature)
	{
		return Tuning::HarmBase + Tuning::HarmPerKelvin * (Tuning::ColdHarmTemperature - InSuitTemperature);
	}
	if (InSuitTemperature > Tuning::HotHarmTemperature)
	{
		return Tuning::HarmBase + Tuning::HarmPerKelvin * (InSuitTemperature - Tuning::HotHarmTemperature);
	}
	return 0.0;
}
