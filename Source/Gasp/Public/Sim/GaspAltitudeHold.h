// Altitude hold (backlog F9; Steve, 2026-11-25): the helm's autopilot. It holds a set altitude by trimming the
// reactor, the burner and the crown vent of one rig's simulation.
//
// Plain C++, no UObjects. FRigSim owns one and runs it at the start of every fixed step while flying, so it is as
// frame-rate independent as the rest of the simulation. The helm (UGaspHelmComponent) turns it on and off, moves the
// target and tells it which controls the player is holding: a held control is the player's, and the autopilot leaves
// it alone until it is let go.
//
// It works the way a pilot reasoning from the physics would, in four steps each fixed step:
// 1. A planned climb rate: the altitude error over a time constant, capped both ways. Moving the target therefore
//    climbs or descends at a steady rate and eases in at the end.
// 2. A wanted acceleration towards that climb rate, capped.
// 3. The gas temperature that gives that acceleration now: the lift it needs (weight, drag and damping, plus mass
//    times acceleration) and so the gas density, read from the rig's own forces. Everything it reads is something a
//    real rig could measure (altitude, climb rate, its load cells' mass, air and gas temperature and pressure).
// 4. The heat that brings the gas to that temperature over a time constant, on top of what the gas is losing now
//    (skin, cooling as it expands, cold air coming in at the mouth).
// That heat is shared out in order of cost:
// - The reactor first. Its throttle leads the coolant loop (it is set above the heat wanted while the loop lags
//   behind), so heat arrives sooner than the loop's two-minute lag alone would allow.
// - The burner only when the reactor is at full and the rig still needs lifting, by the mode's burner rule
//   (EHoldMode, FHoldModeSettings). Normal: while it is sinking, or while it is more than 2 m below its target and
//   climbing slower than planned. Economy: only while it is sinking. It makes up what the exchanger isn't
//   delivering, and burns about 40 kg of oxygen a minute at full. The reactor alone, at full, climbs the starter rig
//   at about 0.006 m/s, so in economy a rig knocked 40 m down by a load takes over an hour to get back (F9 report).
// - The vent only to stop an overshoot: above the target, still climbing, with the reactor already off.
//
// Units: game metres of altitude, m/s, K, W, s. Every number: FAltitudeHoldConfig's defaults (AltitudeHoldTuning).

#pragma once

#include "CoreMinimal.h"

namespace Gasp::Sim
{
	class FRigSim;

	/** The controls the autopilot can trim. */
	enum class EHoldControl : uint8
	{
		Reactor,
		Burner,
		Vent,
		Count
	};

	/** When the autopilot may light the burner (always only with the reactor at full). */
	enum class EHoldBurnerRule : uint8
	{
		/** Only while the rig is sinking. It stops a fall, then leaves the slow climb back to the reactor. */
		OnlyWhenSinking,
		/** Also while it is more than its mode's BurnBelow under the target and climbing slower than planned: it
		 *  climbs back on the burner, then trims on the reactor. */
		WhenBelowBand,
		/** Also whenever it is climbing slower than planned: faster climbs and target changes, more oxygen. */
		WhenBehindPlan,
	};

	/** The hold's modes, picked at the helm (Steve, 2026-11-25). Add a mode here and a row in AltitudeHoldTuning. */
	enum class EHoldMode : uint8
	{
		/** Burns to stop a fall and to climb back to the target. The default. */
		Normal,
		/** Burns only to stop a fall, then lets the reactor creep back (slow, about 0.36 m a minute, but cheap). */
		Economy,
		Count
	};
	inline constexpr int32 HoldModeCount = static_cast<int32>(EHoldMode::Count);

	/** What a mode changes. Everything else is shared (FAltitudeHoldConfig). Add a field here for a new knob. */
	struct FHoldModeSettings
	{
		/** Shown at the helm. */
		const TCHAR* Name = TEXT("");
		/** When the burner may run (always only with the reactor at full). */
		EHoldBurnerRule BurnerRule = EHoldBurnerRule::OnlyWhenSinking;
		/** For WhenBelowBand: how far under the target, game m, before the burner may climb the rig back. */
		double BurnBelow = 0.0;
	};

	namespace AltitudeHoldTuning
	{
		/** Time constant of the planned climb rate: 10 m off plans 10 / 120 m/s. */
		inline constexpr double AltitudeTimeConstant = 120.0;
		/** Fastest planned climb and descent, game m/s (6 m a minute; the burner at full climbs the starter rig at
		 *  about 0.12). */
		inline constexpr double MaxClimb = 0.1;
		inline constexpr double MaxDescent = 0.1;
		/** Time constant of the wanted acceleration towards the planned climb rate, s. */
		inline constexpr double SpeedTimeConstant = 10.0;
		/** Largest wanted acceleration, game m/s^2. */
		inline constexpr double MaxAcceleration = 0.05;
		/** Time constant of bringing the gas to its wanted temperature, s. */
		inline constexpr double TemperatureTimeConstant = 10.0;
		/** Highest gas temperature it will ask for, K. */
		inline constexpr double MaxGasTemperature = 600.0;
		/** How far the reactor's throttle leads the coolant loop: throttle = (heat + gain x (heat - delivered)) / full. */
		inline constexpr double ReactorLead = 2.0;
		/** How fast the burner's throttle may rise, per second (it falls as fast as it must). */
		inline constexpr double BurnerRise = 0.5;
		/** Gas temperature above the wanted one that opens the vent fully (up to VentMax), K. */
		inline constexpr double VentBand = 20.0;
		/** The furthest the autopilot opens the vent (a full vent for 10 s drops the rig about 30 m). */
		inline constexpr double VentMax = 0.25;
		/** The band the helm calls "holding", game m either side of the target. */
		inline constexpr double HoldingBand = 2.0;

		/** The modes, in EHoldMode order. Normal: back within the band about 11 minutes after a 380 kg tank, for
		 *  about 170 kg of oxygen. Economy: about 50 kg to stop the fall, then still 17 m low an hour later (F9 report). */
		inline constexpr FHoldModeSettings NormalMode{ TEXT("normal"), EHoldBurnerRule::WhenBelowBand, HoldingBand };
		inline constexpr FHoldModeSettings EconomyMode{ TEXT("economy"), EHoldBurnerRule::OnlyWhenSinking, HoldingBand };
		inline constexpr EHoldMode DefaultMode = EHoldMode::Normal;
	}

	/** The autopilot's tuning. Defaults are AltitudeHoldTuning's; tests may change them. */
	struct FAltitudeHoldConfig
	{
		double AltitudeTimeConstant = AltitudeHoldTuning::AltitudeTimeConstant;
		double MaxClimb = AltitudeHoldTuning::MaxClimb;
		double MaxDescent = AltitudeHoldTuning::MaxDescent;
		double SpeedTimeConstant = AltitudeHoldTuning::SpeedTimeConstant;
		double MaxAcceleration = AltitudeHoldTuning::MaxAcceleration;
		double TemperatureTimeConstant = AltitudeHoldTuning::TemperatureTimeConstant;
		double MaxGasTemperature = AltitudeHoldTuning::MaxGasTemperature;
		double ReactorLead = AltitudeHoldTuning::ReactorLead;
		double BurnerRise = AltitudeHoldTuning::BurnerRise;
		double VentBand = AltitudeHoldTuning::VentBand;
		double VentMax = AltitudeHoldTuning::VentMax;
		/** Each mode's settings, in EHoldMode order. */
		FHoldModeSettings Modes[HoldModeCount] = { AltitudeHoldTuning::NormalMode, AltitudeHoldTuning::EconomyMode };
	};

	/** What the autopilot worked out at its last step, for the helm readout, tests and tuning. */
	struct FAltitudeHoldReadout
	{
		double PlannedClimb = 0.0;          // game m/s
		double WantedAcceleration = 0.0;    // game m/s^2
		double WantedGasTemperature = 0.0;  // K
		double GasLosses = 0.0;             // W the gas is losing now (skin, expansion, intake)
		double HeatWanted = 0.0;            // W
		double Reactor = 0.0;               // throttle it set (or found, if held)
		double Burner = 0.0;
		double Vent = 0.0;
		bool bBurnerAllowed = false;        // the burner rule was met this step
	};

	class GASP_API FAltitudeHold
	{
	public:
		/** Turns it on, holding a target altitude (game m). */
		void Engage(double TargetAltitude);
		/** Turns it off. At its next step it shuts the burner and closes the vent (unless the player holds them); the
		 *  reactor stays where it is. */
		void Disengage();
		bool IsEngaged() const { return bEngaged; }

		void SetTarget(double TargetAltitude) { Target = TargetAltitude; }
		/** Moves the target by a number of game metres. */
		void NudgeTarget(double Metres) { Target += Metres; }
		double GetTarget() const { return Target; }

		/** Whether the player is holding a control. A held control is left alone. */
		void SetHeld(EHoldControl Control, bool bHeld) { Held[static_cast<int32>(Control)] = bHeld; }
		bool IsHeld(EHoldControl Control) const { return Held[static_cast<int32>(Control)]; }

		/** The mode, picked at the helm. It can change while engaged; it takes effect at the next step. */
		void SetMode(EHoldMode InMode) { Mode = InMode; }
		EHoldMode GetMode() const { return Mode; }
		/** The next mode, round to the first. */
		void CycleMode() { Mode = static_cast<EHoldMode>((static_cast<int32>(Mode) + 1) % HoldModeCount); }
		const FHoldModeSettings& GetModeSettings() const { return Config.Modes[static_cast<int32>(Mode)]; }

		const FAltitudeHoldConfig& GetConfig() const { return Config; }
		void SetConfig(const FAltitudeHoldConfig& InConfig) { Config = InConfig; }

		const FAltitudeHoldReadout& GetReadout() const { return Readout; }

		/** One fixed step: trims the rig's controls. FRigSim::Step calls this first while flying. */
		void Update(FRigSim& Sim, double Dt);

	private:
		FAltitudeHoldConfig Config;
		FAltitudeHoldReadout Readout;
		EHoldMode Mode = AltitudeHoldTuning::DefaultMode;
		double Target = 0.0;
		bool bEngaged = false;
		bool bReleasePending = false;
		bool Held[static_cast<int32>(EHoldControl::Count)] = {};
	};
}
