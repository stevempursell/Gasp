// The play HUD: the F6 vitals debug readout. See GaspPlayHUD.h.

#include "Play/UI/GaspPlayHUD.h"

#include "Engine/Canvas.h"
#include "Engine/Engine.h"
#include "Engine/Font.h"
#include "HAL/IConsoleManager.h"
#include "Play/Player/GaspPlayerCharacter.h"
#include "Play/Vitals/GaspO2Canister.h"
#include "Play/Vitals/GaspVitalsComponent.h"
#include "Play/Vitals/GaspVitalsTuning.h"

namespace
{
	TAutoConsoleVariable<int32> CVarShowVitals(
		TEXT("gasp.Vitals.Show"),
		0,
		TEXT("1 shows the suit vitals debug readout (oxygen, suit temperature, battery, water, health); 0 hides it."),
		ECVF_Default);

	// Clear of the screen edge as F12's spec asks of the real HUD: 16 px at the sides, 10 px at the top.
	constexpr float Left = 16.f;
	constexpr float Top = 10.f;
	constexpr float Padding = 8.f;
	constexpr float TextScale = 1.f;
}

bool AGaspPlayHUD::IsVitalsReadoutShown()
{
	return CVarShowVitals.GetValueOnGameThread() != 0;
}

TArray<FString> AGaspPlayHUD::BuildVitalsLines() const
{
	TArray<FString> Lines;
	const APawn* Pawn = GetOwningPawn();
	const UGaspVitalsComponent* Component = Pawn ? Pawn->FindComponentByClass<UGaspVitalsComponent>() : nullptr;
	if (!Component)
	{
		return Lines;
	}
	namespace Tuning = GaspVitalsTuning;
	const FGaspSuitVitals& V = Component->GetVitals();
	const FGaspAmbient& Air = Component->GetAmbient();
	const EGaspActivity Activity = Component->GetActivity();

	Lines.Add(FString::Printf(TEXT("OXYGEN  %.3f kg (%.0f%%)  using %.1f g/min (%s)%s"),
		V.OxygenKg, 100.0 * V.OxygenKg / Tuning::SuitOxygenCapacity,
		FGaspSuitVitals::OxygenRate(Activity) * 1000.0 * 60.0, LexToString(Activity),
		V.IsHypoxic() ? *FString::Printf(TEXT("  EMPTY: %.1f s left"), Tuning::HypoxiaGraceSeconds - V.HypoxiaSeconds) : TEXT("")));
	Lines.Add(FString::Printf(TEXT("SUIT    %.1f K (%.1f C)  heater %.0f W  vent %.0f W"),
		V.SuitTemperature, V.SuitTemperature - 273.15, V.HeaterWatts, V.VentWatts));
	Lines.Add(FString::Printf(TEXT("BATTERY %.2f kWh (%.0f%%)"),
		V.BatteryJoules / 3.6e6, 100.0 * V.BatteryJoules / Tuning::BatteryCapacity));
	Lines.Add(FString::Printf(TEXT("WATER   %.2f L (%.0f%%)%s"),
		V.WaterLitres, 100.0 * V.WaterLitres / Tuning::WaterReserve, V.IsDehydrated() ? TEXT("  DEHYDRATED: slowed") : TEXT("")));
	Lines.Add(FString::Printf(TEXT("HEALTH  %.0f   deaths %d%s"),
		V.Health, Component->GetDeathCount(),
		Component->GetDeathCount() > 0 ? *FString::Printf(TEXT(" (last: %s)"), LexToString(Component->GetLastDeathCause())) : TEXT("")));
	Lines.Add(FString::Printf(TEXT("AIR     %.1f K  %.2f kPa  at model altitude %.1f km%s"),
		Air.Temperature, Air.Pressure / 1000.0, Air.ModelAltitude / 1000.0, Air.bClamped ? TEXT(" (past the table, clamped)") : TEXT("")));

	if (const AGaspPlayerCharacter* Player = Cast<AGaspPlayerCharacter>(Pawn))
	{
		if (const AGaspO2Canister* Canister = Player->FindCanisterInReach())
		{
			Lines.Add(FString::Printf(TEXT("[X] Take oxygen from the canister (%.2f kg in it)"), Canister->GetOxygenKg()));
		}
	}
	return Lines;
}

void AGaspPlayHUD::DrawHUD()
{
	Super::DrawHUD();
	if (!IsVitalsReadoutShown() || !Canvas)
	{
		return;
	}
	const TArray<FString> Lines = BuildVitalsLines();
	if (Lines.IsEmpty())
	{
		return;
	}
	UFont* Font = GEngine->GetMediumFont();
	float Width = 0.f;
	float LineHeight = 0.f;
	for (const FString& Line : Lines)
	{
		float W = 0.f, H = 0.f;
		GetTextSize(Line, W, H, Font, TextScale);
		Width = FMath::Max(Width, W);
		LineHeight = FMath::Max(LineHeight, H);
	}
	DrawRect(FLinearColor(0.f, 0.f, 0.f, 0.6f), Left, Top, Width + 2.f * Padding, LineHeight * Lines.Num() + 2.f * Padding);
	float Y = Top + Padding;
	for (const FString& Line : Lines)
	{
		DrawText(Line, FLinearColor(0.85f, 1.f, 0.85f), Left + Padding, Y, Font, TextScale);
		Y += LineHeight;
	}
}
