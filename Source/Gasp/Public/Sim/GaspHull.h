// The rig's hull under pressure (backlog F13): how close the rig is to crush depth, how loudly the hull complains about
// it, and when it is lost.
//
// Crush depth is F1's (FAtmosphereModel::CrushDepth(), model -250 km), which is game -2,500 m at the x100 vertical
// scale (world Z 50,000 cm). A rig is lost once it is below it (FAtmosphereModel::IsPastCrushDepth: strictly below; a rig
// exactly at crush depth survives).
//
// The warning band: the hull starts to creak 400 game m above crush depth (game -2,100 m) and groans in the last 150 m
// (from game -2,350 m). Creaks come every 10 s at the top of the band and every 2 s at crush depth, on the simulation's
// fixed clock, so the same dive makes the same sounds at any frame rate.
//
// Plain C++, no UObjects. FRigSim owns one FHullWatch and updates it at the end of every fixed step while flying.

#pragma once

#include "CoreMinimal.h"

namespace Gasp::Sim
{
	namespace HullTuning
	{
		/** Game metres above crush depth where the hull starts to creak. */
		inline constexpr double CreakBand = 400.0;
		/** Game metres above crush depth where the creaks turn to groans. */
		inline constexpr double GroanBand = 150.0;
		/** Seconds between creaks at the top of the band, and at crush depth (linear in between). */
		inline constexpr double CreakIntervalAtTop = 10.0;
		inline constexpr double CreakIntervalAtCrush = 2.0;
	}

	/** How the hull is taking the pressure. */
	enum class EHullStress : uint8
	{
		Sound,     // above the warning band
		Creaking,  // in the band
		Groaning,  // in the last part of the band
		Lost,      // past crush depth: the run is over
	};

	GASP_API const TCHAR* LexToString(EHullStress Stress);

	/** Crush depth in game metres (F1's model value over the vertical scale): -2,500. */
	GASP_API double CrushDepthGameAltitude();

	/** Game metres above crush depth: negative once past it. */
	GASP_API double CrushMargin(double GameAltitude);

	/** The hull's stress at a game altitude. Lost exactly when F1 says the rig is past crush depth. */
	GASP_API EHullStress HullStressAt(double GameAltitude);

	/** Seconds between creaks at a margin inside the band. */
	GASP_API double CreakIntervalAt(double Margin);

	/** Watches one rig's hull, one fixed step at a time. */
	class GASP_API FHullWatch
	{
	public:
		/** Called once per fixed step with the altitude that step ended at. Does nothing once the rig is lost. */
		void Update(double GameAltitude, int64 Step, double Dt);

		EHullStress GetStress() const { return Stress; }
		bool IsLost() const { return Stress == EHullStress::Lost; }
		/** The fixed step the rig was lost on (the first one that ended below crush depth), or -1. */
		int64 GetLostStep() const { return LostStep; }
		/** Altitude the rig was lost at, game m. */
		double GetLostAltitude() const { return LostAltitude; }
		/** The fixed step the hull first made a sound on, or -1. */
		int64 GetFirstWarningStep() const { return FirstWarningStep; }

		/** Creaks and groans so far. Each one is a sound cue for the game. */
		int32 GetCreakCount() const { return CreakCount; }

		/** The game metres above crush depth at the last update. */
		double GetMargin() const { return Margin; }

		/** Back to a sound hull (a rig placed somewhere new). */
		void Reset();

	private:
		EHullStress Stress = EHullStress::Sound;
		double Margin = TNumericLimits<double>::Max();
		double SinceCreak = 0.0;
		int32 CreakCount = 0;
		int64 LostStep = -1;
		int64 FirstWarningStep = -1;
		double LostAltitude = 0.0;
	};
}
