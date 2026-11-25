// The suit vitals model (backlog F6): oxygen, suit temperature, battery, water and health, on a fixed timestep.
//
// Plain C++, no UObjects, so tests can drive it directly. UGaspVitalsComponent owns one per player, feeds it the
// frame time, what the player is doing and the air outside, and acts on what it reports (death, impairment).
// Every rate and threshold is in GaspVitalsTuning.h.
//
// Each fixed step:
// - oxygen and water drain at their resting rate times the activity's multiplier (body time);
// - the body makes heat in proportion to the oxygen it burns; the suit loses heat to the outside air in proportion to
//   the temperature difference; a thermostat runs the heater from the battery to make up the shortfall, or vents
//   excess heat for free; with a flat battery the suit drifts toward the temperature the body alone can hold;
// - past the cold or hot threshold, health falls; inside the band, it recovers;
// - with the tank empty, a grace period counts down, then the player dies of hypoxia.

#pragma once

#include "CoreMinimal.h"

/** What the player is doing, for how hard they breathe. */
enum class EGaspActivity : uint8
{
	Rest,
	Moving,
	Airborne,
};

/** Why the player died. */
enum class EGaspDeathCause : uint8
{
	None,
	Hypoxia,
	Cold,
	Heat,
};

GASP_API const TCHAR* LexToString(EGaspActivity Activity);
GASP_API const TCHAR* LexToString(EGaspDeathCause Cause);

/** The air outside the suit. */
struct FGaspAmbient
{
	double Temperature = 165.0;  // K
	double Pressure = 1.0e5;     // Pa
	double ModelAltitude = 0.0;  // m, the altitude the atmosphere model was asked for
	bool bClamped = false;       // the altitude was outside the atmosphere table
};

struct GASP_API FGaspSuitVitals
{
	double OxygenKg = 0.0;
	double WaterLitres = 0.0;
	double SuitTemperature = 0.0;  // K
	double BatteryJoules = 0.0;
	double Health = 0.0;

	/** Game seconds spent with an empty tank. */
	double HypoxiaSeconds = 0.0;

	/** What the suit did on the last step, W. */
	double HeaterWatts = 0.0;
	double VentWatts = 0.0;

	EGaspDeathCause DeathCause = EGaspDeathCause::None;

	/** Fixed steps run since the last Reset. */
	int64 StepCount = 0;

	FGaspSuitVitals() { Reset(); }

	/** Full tank, full battery, full water, full health, at comfort temperature. */
	void Reset();

	/** Runs as many fixed steps as the frame time covers (carrying the remainder). Returns the steps run. */
	int32 Advance(double DeltaSeconds, EGaspActivity Activity, const FGaspAmbient& Ambient);

	/** Runs one fixed step. Does nothing once dead. */
	void Step(EGaspActivity Activity, const FGaspAmbient& Ambient);

	/** Puts oxygen into the tank, up to its capacity. Returns the kg it took. */
	double AddOxygen(double Kilograms);

	bool IsDead() const { return DeathCause != EGaspDeathCause::None; }
	bool IsHypoxic() const { return OxygenKg <= 0.0 && !IsDead(); }
	bool IsDehydrated() const { return WaterLitres <= 0.0; }

	/** Movement speed as a share of normal: impaired while out of water. */
	double GetSpeedFactor() const;

	/** Oxygen used, kg per game second, for an activity. */
	static double OxygenRate(EGaspActivity Activity);

	/** Water used, litres per game second, for an activity. */
	static double WaterRate(EGaspActivity Activity);

	/** Body heat made, W, for an activity. */
	static double MetabolicHeat(EGaspActivity Activity);

	/** Rate of change of suit temperature with the heater off, K per game second. */
	static double UnheatedTemperatureRate(double SuitTemperature, double AmbientTemperature, EGaspActivity Activity);

	/** Health lost per game second at a suit temperature (0 inside the band). */
	static double HarmRate(double SuitTemperature);

private:
	double Accumulator = 0.0;
};
