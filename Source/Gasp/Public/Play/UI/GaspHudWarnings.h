// The HUD's warnings (backlog F12, docs/ux/hud-spec.md element 5): which conditions hold, which sentences show, and
// which rows of the vitals and helm panels turn amber or red.
//
// Plain C++, no UObjects: the HUD reads the game into an FGaspHudReadings each frame and calls Update; tests do the
// same with readings made from the game's own models (ReadingsFrom* below).
//
// Thresholds (hud-spec.md's warnings table, with the F13 and F10 numbers that replace UX's proposals):
//   oxygen <= 25 % caution, <= 10 % danger, empty danger (counts down the 10 s grace)
//   warmth < 15 C caution, < 10 C danger; > 35 C caution, > 40 C danger
//   battery <= 20 % caution, empty caution (its row goes red)
//   water <= 20 % caution, empty danger
//   crush depth within 400 m caution, within 150 m danger (F13's creak and groan bands, Sim/GaspHull.h)
//   burner oxygen <= 80 kg (2 minutes of full burn) caution, empty danger
//   tow line strain >= 75 % caution, >= 90 % danger (strain is tension over F10's 60 kN break strength)
// A condition ends only once its value is back past its threshold by the clearing margin: 2 points for percentages
// and degrees, 20 m for crush depth, 2 kg for the burner's oxygen. So warnings don't flicker.
//
// Timing: a caution sentence shows for 6 seconds from when its condition starts, then hides (its row stays amber); a
// danger sentence stays while its condition holds. Shown: danger first, then caution, newest first within each, three
// at most. Of the conditions about one thing (the oxygen, say), only the most serious one's sentence shows.

#pragma once

#include "CoreMinimal.h"

struct FGaspSuitVitals;
enum class EGaspActivity : uint8;

namespace Gasp::Sim { class FRigSim; class FTow; }

/** How serious something is. */
enum class EGaspHudLevel : uint8
{
	Ok,
	Caution,
	Danger,
};

/** Every warning the HUD can give. */
enum class EGaspWarning : uint8
{
	OxygenLow,
	OxygenVeryLow,
	OxygenOut,
	Cold,
	TooCold,
	Hot,
	TooHot,
	BatteryLow,
	BatteryFlat,
	Thirsty,
	WaterOut,
	CrushNear,
	CrushClose,
	BurnerOxygenLow,
	BurnerOxygenOut,
	TowStrain,
	TowSnapping,
	Count
};

/** The things a warning can be about; each has a row on the vitals or helm panel (or the instrument). */
enum class EGaspWarningSubject : uint8
{
	Oxygen,
	Warmth,
	Battery,
	Water,
	Crush,
	BurnerOxygen,
	Tow,
	Count
};

/** What the HUD reads from the game each frame. A value that doesn't apply (no rig, no burner) is left unset. */
struct FGaspHudReadings
{
	bool bHasSuit = false;
	/** Suit oxygen, % of the tank. */
	double OxygenPercent = 100.0;
	/** Minutes the oxygen lasts at the current rate. */
	double OxygenMinutesLeft = 0.0;
	/** Seconds of the empty-tank grace left (only while the tank is empty). */
	double HypoxiaSecondsLeft = 0.0;
	/** Suit temperature, C. */
	double SuitCelsius = 22.0;
	/** Battery and water, % of capacity. */
	double BatteryPercent = 100.0;
	double WaterPercent = 100.0;

	/** Game metres above crush depth (unset without a flying rig). */
	TOptional<double> CrushMargin;
	/** Burner oxygen, kg (unset without a burner). */
	TOptional<double> BurnerOxygenKg;
	/** Tow line strain, % of its break strength (unset unless a wreck is on the line). */
	TOptional<double> TowStrainPercent;
};

/** A warning sentence to show. */
struct FGaspShownWarning
{
	EGaspWarning Warning = EGaspWarning::Count;
	EGaspHudLevel Level = EGaspHudLevel::Ok;
	FString Sentence;
};

namespace GaspHudWarningTuning
{
	inline constexpr double CautionShowSeconds = 6.0;
	inline constexpr int32 MaxShown = 3;
	/** Clearing margins: percentage points and degrees; game metres; kg. */
	inline constexpr double PointsMargin = 2.0;
	inline constexpr double CrushMarginMetres = 20.0;
	inline constexpr double BurnerOxygenMarginKg = 2.0;

	inline constexpr double OxygenLowPercent = 25.0;
	inline constexpr double OxygenVeryLowPercent = 10.0;
	inline constexpr double ColdCelsius = 15.0;
	inline constexpr double TooColdCelsius = 10.0;   // GaspVitalsTuning::ColdHarmTemperature, 283 K
	inline constexpr double HotCelsius = 35.0;
	inline constexpr double TooHotCelsius = 40.0;    // GaspVitalsTuning::HotHarmTemperature, 313 K
	inline constexpr double BatteryLowPercent = 20.0;
	inline constexpr double WaterLowPercent = 20.0;
	/** F13: the hull creaks from 400 m above crush depth and groans in the last 150 m (HullTuning). */
	inline constexpr double CrushNearMetres = 400.0;
	inline constexpr double CrushCloseMetres = 150.0;
	/** Two minutes of full burn: F4's burner uses about 40 kg of oxygen a minute. */
	inline constexpr double BurnerOxygenLowKg = 80.0;
	/** Below this the burner's supply counts as empty, kg. */
	inline constexpr double BurnerOxygenEmptyKg = 0.1;
	inline constexpr double TowStrainPercent = 75.0;
	inline constexpr double TowSnappingPercent = 90.0;
}

namespace GaspHudReadings
{
	/** The suit's numbers from the vitals model, as the HUD shows them. */
	GASP_API void FromVitals(FGaspHudReadings& Out, const FGaspSuitVitals& Vitals, EGaspActivity Activity);
	/** Crush depth's margin from the rig's altitude (Sim/GaspHull.h). */
	GASP_API void FromRigAltitude(FGaspHudReadings& Out, double GameAltitude);
	/** The tow line's strain while a wreck is on it. */
	GASP_API void FromTow(FGaspHudReadings& Out, const Gasp::Sim::FTow& Tow);
	/** Kilograms of oxygen in the burner's oxygen supply (the network its oxygen piece is in); unset without a burner. */
	GASP_API TOptional<double> BurnerOxygenKg(const Gasp::Sim::FRigSim& Sim);
}

class GASP_API FGaspHudWarnings
{
public:
	/** Reads a frame's numbers at a time (game seconds). */
	void Update(const FGaspHudReadings& Readings, double NowSeconds);

	/** Forgets every condition (after a respawn). */
	void Reset();

	bool IsActive(EGaspWarning Warning) const { return Active[(int32)Warning]; }

	/** The sentences to show now, in order: danger first, then caution, newest first, three at most. */
	TArray<FGaspShownWarning> GetShown(bool bHoldCautions = false) const;

	/** How a panel row or the instrument should look: the most serious active condition about it. */
	EGaspHudLevel GetLevel(EGaspWarningSubject Subject) const;

	/** A warning's level, subject and sentence for given readings. */
	static EGaspHudLevel LevelOf(EGaspWarning Warning);
	static EGaspWarningSubject SubjectOf(EGaspWarning Warning);
	static FString SentenceFor(EGaspWarning Warning, const FGaspHudReadings& Readings);

	/** Whether a condition starts (or, with bActive, still holds) for some readings: the threshold, and the clearing
	 *  margin while active. */
	static bool Holds(EGaspWarning Warning, const FGaspHudReadings& Readings, bool bActive);

private:
	bool Active[(int32)EGaspWarning::Count] = {};
	double StartedAt[(int32)EGaspWarning::Count] = {};
	/** Order the conditions started in, to sort newest first. */
	int64 StartOrder[(int32)EGaspWarning::Count] = {};
	int64 NextOrder = 0;
	double Now = 0.0;
	FGaspHudReadings Last;
};
