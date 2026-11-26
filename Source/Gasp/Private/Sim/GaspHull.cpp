// The rig's hull under pressure (backlog F13). See GaspHull.h.

#include "Sim/GaspHull.h"

#include "Sim/GaspAtmosphere.h"
#include "Sim/GaspBuoyancyTuning.h"

namespace Gasp::Sim
{
	const TCHAR* LexToString(EHullStress Stress)
	{
		switch (Stress)
		{
		case EHullStress::Sound:    return TEXT("sound");
		case EHullStress::Creaking: return TEXT("creaking");
		case EHullStress::Groaning: return TEXT("groaning");
		case EHullStress::Lost:     return TEXT("lost");
		default:                    return TEXT("?");
		}
	}

	double CrushDepthGameAltitude()
	{
		return FAtmosphereModel::CrushDepth() / BuoyancyTuning::GameToModelAltitudeScale;
	}

	double CrushMargin(double GameAltitude)
	{
		return GameAltitude - CrushDepthGameAltitude();
	}

	EHullStress HullStressAt(double GameAltitude)
	{
		// The model decides "past crush depth", in its own altitude, so the game and F1 never disagree at the line.
		if (FAtmosphereModel::IsPastCrushDepth(GameAltitude * BuoyancyTuning::GameToModelAltitudeScale))
		{
			return EHullStress::Lost;
		}
		const double Margin = CrushMargin(GameAltitude);
		if (Margin <= HullTuning::GroanBand)
		{
			return EHullStress::Groaning;
		}
		if (Margin <= HullTuning::CreakBand)
		{
			return EHullStress::Creaking;
		}
		return EHullStress::Sound;
	}

	double CreakIntervalAt(double Margin)
	{
		const double Alpha = FMath::Clamp(Margin / HullTuning::CreakBand, 0.0, 1.0);
		return FMath::Lerp(HullTuning::CreakIntervalAtCrush, HullTuning::CreakIntervalAtTop, Alpha);
	}

	void FHullWatch::Reset()
	{
		*this = FHullWatch();
	}

	void FHullWatch::Update(double GameAltitude, int64 Step, double Dt)
	{
		if (IsLost())
		{
			return;
		}
		Margin = CrushMargin(GameAltitude);
		const EHullStress Previous = Stress;
		Stress = HullStressAt(GameAltitude);
		if (Stress == EHullStress::Lost)
		{
			LostStep = Step;
			LostAltitude = GameAltitude;
			return;
		}
		if (Stress == EHullStress::Sound)
		{
			SinceCreak = 0.0;
			return;
		}
		if (FirstWarningStep < 0)
		{
			FirstWarningStep = Step;
		}
		// The first sound comes as the rig enters the band; then one every interval, shorter the deeper it is.
		SinceCreak += Dt;
		if (Previous == EHullStress::Sound || SinceCreak >= CreakIntervalAt(Margin))
		{
			++CreakCount;
			SinceCreak = 0.0;
		}
	}
}
