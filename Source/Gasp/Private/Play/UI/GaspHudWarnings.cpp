// The HUD's warnings. See GaspHudWarnings.h.

#include "Play/UI/GaspHudWarnings.h"

#include "Play/Vitals/GaspSuitVitals.h"
#include "Play/Vitals/GaspVitalsTuning.h"
#include "Sim/GaspFluids.h"
#include "Sim/GaspGas.h"
#include "Sim/GaspHull.h"
#include "Sim/GaspRigSim.h"
#include "Sim/GaspTow.h"

namespace GaspHudWarningsImpl
{
	namespace T = GaspHudWarningTuning;

	/** A value below a threshold starts the condition (inclusive or not); it ends at threshold + margin or more. */
	bool HoldsBelow(double Value, double Threshold, double Margin, bool bInclusive, bool bActive)
	{
		if (bActive)
		{
			return Value < Threshold + Margin;
		}
		return bInclusive ? Value <= Threshold : Value < Threshold;
	}

	/** A value above a threshold starts the condition; it ends at threshold - margin or less. */
	bool HoldsAbove(double Value, double Threshold, double Margin, bool bInclusive, bool bActive)
	{
		if (bActive)
		{
			return Value > Threshold - Margin;
		}
		return bInclusive ? Value >= Threshold : Value > Threshold;
	}

	FString WholeNumber(double Value)
	{
		return FString::FormatAsNumber((int32)FMath::RoundToInt(Value));
	}
}

void GaspHudReadings::FromVitals(FGaspHudReadings& Out, const FGaspSuitVitals& Vitals, EGaspActivity Activity)
{
	Out.bHasSuit = true;
	Out.OxygenPercent = 100.0 * Vitals.OxygenKg / GaspVitalsTuning::SuitOxygenCapacity;
	const double Rate = FGaspSuitVitals::OxygenRate(Activity);
	Out.OxygenMinutesLeft = Rate > 0.0 ? Vitals.OxygenKg / Rate / 60.0 : 0.0;
	Out.HypoxiaSecondsLeft = Vitals.OxygenKg <= 0.0 ? FMath::Max(0.0, GaspVitalsTuning::HypoxiaGraceSeconds - Vitals.HypoxiaSeconds) : 0.0;
	Out.SuitCelsius = Vitals.SuitTemperature - 273.15;
	Out.BatteryPercent = 100.0 * Vitals.BatteryJoules / GaspVitalsTuning::BatteryCapacity;
	Out.WaterPercent = 100.0 * Vitals.WaterLitres / GaspVitalsTuning::WaterReserve;
}

void GaspHudReadings::FromRigAltitude(FGaspHudReadings& Out, double GameAltitude)
{
	Out.CrushMargin = Gasp::Sim::CrushMargin(GameAltitude);
}

void GaspHudReadings::FromTow(FGaspHudReadings& Out, const Gasp::Sim::FTow& Tow)
{
	if (Tow.GetLine() == Gasp::Sim::ETowLine::Attached && Tow.GetLineConfig().BreakStrength > 0.0)
	{
		Out.TowStrainPercent = 100.0 * Tow.GetTension() / Tow.GetLineConfig().BreakStrength;
	}
	else
	{
		Out.TowStrainPercent.Reset();
	}
}

TOptional<double> GaspHudReadings::BurnerOxygenKg(const Gasp::Sim::FRigSim& Sim)
{
	using namespace Gasp::Sim;
	if (!Sim.HasBurner() || Sim.GetBurnerOxygenPiece() == 0)
	{
		return TOptional<double>();
	}
	const FFluidSystem& Fluids = Sim.GetFluids();
	const FFluidVolume* Network = Fluids.GetNetwork(Fluids.GetNetworkOf(Sim.GetBurnerOxygenPiece()));
	if (!Network)
	{
		return 0.0;
	}
	const double Moles = Network->GetGasMoles(EGasSpecies::O2) + Network->GetCondensedMoles(EGasSpecies::O2);
	return Moles * MolarMassOf(EGasSpecies::O2);
}

EGaspHudLevel FGaspHudWarnings::LevelOf(EGaspWarning Warning)
{
	switch (Warning)
	{
	case EGaspWarning::OxygenVeryLow:
	case EGaspWarning::OxygenOut:
	case EGaspWarning::TooCold:
	case EGaspWarning::TooHot:
	case EGaspWarning::WaterOut:
	case EGaspWarning::CrushClose:
	case EGaspWarning::BurnerOxygenOut:
	case EGaspWarning::TowSnapping:
		return EGaspHudLevel::Danger;
	default:
		return EGaspHudLevel::Caution;
	}
}

EGaspWarningSubject FGaspHudWarnings::SubjectOf(EGaspWarning Warning)
{
	switch (Warning)
	{
	case EGaspWarning::OxygenLow:
	case EGaspWarning::OxygenVeryLow:
	case EGaspWarning::OxygenOut: return EGaspWarningSubject::Oxygen;
	case EGaspWarning::Cold:
	case EGaspWarning::TooCold:
	case EGaspWarning::Hot:
	case EGaspWarning::TooHot: return EGaspWarningSubject::Warmth;
	case EGaspWarning::BatteryLow:
	case EGaspWarning::BatteryFlat: return EGaspWarningSubject::Battery;
	case EGaspWarning::Thirsty:
	case EGaspWarning::WaterOut: return EGaspWarningSubject::Water;
	case EGaspWarning::CrushNear:
	case EGaspWarning::CrushClose: return EGaspWarningSubject::Crush;
	case EGaspWarning::BurnerOxygenLow:
	case EGaspWarning::BurnerOxygenOut: return EGaspWarningSubject::BurnerOxygen;
	default: return EGaspWarningSubject::Tow;
	}
}

bool FGaspHudWarnings::Holds(EGaspWarning Warning, const FGaspHudReadings& R, bool bActive)
{
	using namespace GaspHudWarningsImpl;
	switch (Warning)
	{
	case EGaspWarning::OxygenLow: return R.bHasSuit && HoldsBelow(R.OxygenPercent, T::OxygenLowPercent, T::PointsMargin, true, bActive);
	case EGaspWarning::OxygenVeryLow: return R.bHasSuit && HoldsBelow(R.OxygenPercent, T::OxygenVeryLowPercent, T::PointsMargin, true, bActive);
	case EGaspWarning::OxygenOut: return R.bHasSuit && HoldsBelow(R.OxygenPercent, 0.0, T::PointsMargin, true, bActive);
	case EGaspWarning::Cold: return R.bHasSuit && HoldsBelow(R.SuitCelsius, T::ColdCelsius, T::PointsMargin, false, bActive);
	case EGaspWarning::TooCold: return R.bHasSuit && HoldsBelow(R.SuitCelsius, T::TooColdCelsius, T::PointsMargin, false, bActive);
	case EGaspWarning::Hot: return R.bHasSuit && HoldsAbove(R.SuitCelsius, T::HotCelsius, T::PointsMargin, false, bActive);
	case EGaspWarning::TooHot: return R.bHasSuit && HoldsAbove(R.SuitCelsius, T::TooHotCelsius, T::PointsMargin, false, bActive);
	case EGaspWarning::BatteryLow: return R.bHasSuit && HoldsBelow(R.BatteryPercent, T::BatteryLowPercent, T::PointsMargin, true, bActive);
	case EGaspWarning::BatteryFlat: return R.bHasSuit && HoldsBelow(R.BatteryPercent, 0.0, T::PointsMargin, true, bActive);
	case EGaspWarning::Thirsty: return R.bHasSuit && HoldsBelow(R.WaterPercent, T::WaterLowPercent, T::PointsMargin, true, bActive);
	case EGaspWarning::WaterOut: return R.bHasSuit && HoldsBelow(R.WaterPercent, 0.0, T::PointsMargin, true, bActive);
	case EGaspWarning::CrushNear: return R.CrushMargin.IsSet() && HoldsBelow(R.CrushMargin.GetValue(), T::CrushNearMetres, T::CrushMarginMetres, true, bActive);
	case EGaspWarning::CrushClose: return R.CrushMargin.IsSet() && HoldsBelow(R.CrushMargin.GetValue(), T::CrushCloseMetres, T::CrushMarginMetres, true, bActive);
	case EGaspWarning::BurnerOxygenLow: return R.BurnerOxygenKg.IsSet() && HoldsBelow(R.BurnerOxygenKg.GetValue(), T::BurnerOxygenLowKg, T::BurnerOxygenMarginKg, true, bActive);
	case EGaspWarning::BurnerOxygenOut: return R.BurnerOxygenKg.IsSet() && HoldsBelow(R.BurnerOxygenKg.GetValue(), T::BurnerOxygenEmptyKg, T::BurnerOxygenMarginKg, false, bActive);
	case EGaspWarning::TowStrain: return R.TowStrainPercent.IsSet() && HoldsAbove(R.TowStrainPercent.GetValue(), T::TowStrainPercent, T::PointsMargin, true, bActive);
	case EGaspWarning::TowSnapping: return R.TowStrainPercent.IsSet() && HoldsAbove(R.TowStrainPercent.GetValue(), T::TowSnappingPercent, T::PointsMargin, true, bActive);
	default: return false;
	}
}

FString FGaspHudWarnings::SentenceFor(EGaspWarning Warning, const FGaspHudReadings& R)
{
	using namespace GaspHudWarningsImpl;
	switch (Warning)
	{
	case EGaspWarning::OxygenLow:
	{
		const int32 Minutes = FMath::Max(1, (int32)FMath::RoundToInt(R.OxygenMinutesLeft));
		return FString::Printf(TEXT("Your oxygen is low. It will last about %d %s at this pace."), Minutes, Minutes == 1 ? TEXT("minute") : TEXT("minutes"));
	}
	case EGaspWarning::OxygenVeryLow: return TEXT("You’re almost out of oxygen. Take a canister now.");
	case EGaspWarning::OxygenOut:
	{
		const int32 Seconds = FMath::Max(0, (int32)FMath::CeilToInt(R.HypoxiaSecondsLeft));
		return FString::Printf(TEXT("You’re out of oxygen and will black out in %d %s."), Seconds, Seconds == 1 ? TEXT("second") : TEXT("seconds"));
	}
	case EGaspWarning::Cold: return TEXT("Your suit is getting cold.");
	case EGaspWarning::TooCold: return TEXT("You’re too cold, and it’s hurting you.");
	case EGaspWarning::Hot: return TEXT("Your suit is getting too hot.");
	case EGaspWarning::TooHot: return TEXT("You’re too hot, and it’s hurting you.");
	case EGaspWarning::BatteryLow: return TEXT("Your suit battery is low. The heater stops when it runs out.");
	case EGaspWarning::BatteryFlat: return TEXT("Your suit battery is flat, so the heater is off.");
	case EGaspWarning::Thirsty: return TEXT("You’re getting thirsty.");
	case EGaspWarning::WaterOut: return TEXT("You’re out of water, so you move slowly.");
	case EGaspWarning::CrushNear:
		return FString::Printf(TEXT("Crush depth is %s m below you."), *WholeNumber(FMath::Max(0.0, R.CrushMargin.Get(0.0))));
	case EGaspWarning::CrushClose:
		return FString::Printf(TEXT("Crush depth is %s m below you. Climb now."), *WholeNumber(FMath::Max(0.0, R.CrushMargin.Get(0.0))));
	case EGaspWarning::BurnerOxygenLow: return TEXT("The burner’s oxygen is running low.");
	case EGaspWarning::BurnerOxygenOut: return TEXT("The burner is out of oxygen.");
	case EGaspWarning::TowStrain: return TEXT("The tow line is under heavy strain.");
	case EGaspWarning::TowSnapping: return TEXT("The tow line is about to snap.");
	default: return FString();
	}
}

void FGaspHudWarnings::Update(const FGaspHudReadings& Readings, double NowSeconds)
{
	Now = NowSeconds;
	Last = Readings;
	for (int32 Index = 0; Index < (int32)EGaspWarning::Count; ++Index)
	{
		const bool bHolds = Holds((EGaspWarning)Index, Readings, Active[Index]);
		if (bHolds && !Active[Index])
		{
			StartedAt[Index] = NowSeconds;
			StartOrder[Index] = NextOrder++;
		}
		Active[Index] = bHolds;
	}
}

void FGaspHudWarnings::Reset()
{
	*this = FGaspHudWarnings();
}

EGaspHudLevel FGaspHudWarnings::GetLevel(EGaspWarningSubject Subject) const
{
	EGaspHudLevel Level = EGaspHudLevel::Ok;
	for (int32 Index = 0; Index < (int32)EGaspWarning::Count; ++Index)
	{
		const EGaspWarning Warning = (EGaspWarning)Index;
		if (!Active[Index] || SubjectOf(Warning) != Subject)
		{
			continue;
		}
		// A flat battery is a caution sentence, but its row goes red: the cold follows.
		const EGaspHudLevel RowLevel = Warning == EGaspWarning::BatteryFlat ? EGaspHudLevel::Danger : LevelOf(Warning);
		Level = FMath::Max(Level, RowLevel);
	}
	return Level;
}

TArray<FGaspShownWarning> FGaspHudWarnings::GetShown(bool bHoldCautions) const
{
	// Of the conditions about one subject, only the most serious one speaks (the later one in EGaspWarning's order
	// for the same subject, which is the order they get worse in).
	TArray<int32> Candidates;
	for (int32 Subject = 0; Subject < (int32)EGaspWarningSubject::Count; ++Subject)
	{
		int32 Speaker = INDEX_NONE;
		for (int32 Index = 0; Index < (int32)EGaspWarning::Count; ++Index)
		{
			if (Active[Index] && (int32)SubjectOf((EGaspWarning)Index) == Subject)
			{
				// Hot and cold never hold together; among the rest the later is the worse.
				Speaker = Index;
			}
		}
		if (Speaker == INDEX_NONE)
		{
			continue;
		}
		const EGaspWarning Warning = (EGaspWarning)Speaker;
		if (!bHoldCautions && LevelOf(Warning) == EGaspHudLevel::Caution && Now - StartedAt[Speaker] >= GaspHudWarningTuning::CautionShowSeconds)
		{
			continue;
		}
		Candidates.Add(Speaker);
	}
	Candidates.Sort([this](int32 A, int32 B)
	{
		const EGaspHudLevel LA = LevelOf((EGaspWarning)A), LB = LevelOf((EGaspWarning)B);
		if (LA != LB)
		{
			return LA > LB;
		}
		return StartOrder[A] > StartOrder[B];
	});
	TArray<FGaspShownWarning> Shown;
	for (int32 Index : Candidates)
	{
		if (Shown.Num() >= GaspHudWarningTuning::MaxShown)
		{
			break;
		}
		FGaspShownWarning& Item = Shown.AddDefaulted_GetRef();
		Item.Warning = (EGaspWarning)Index;
		Item.Level = LevelOf(Item.Warning);
		Item.Sentence = SentenceFor(Item.Warning, Last);
	}
	return Shown;
}
