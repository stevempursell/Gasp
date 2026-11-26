// The play HUD: the F6 vitals debug readout and the F7 build tool. See GaspPlayHUD.h.

#include "Play/UI/GaspPlayHUD.h"

#include "Engine/Canvas.h"
#include "Engine/Engine.h"
#include "Engine/Font.h"
#include "HAL/IConsoleManager.h"
#include "Play/Build/GaspBuildPiece.h"
#include "Play/Build/GaspBuildPieces.h"
#include "Play/Build/GaspBuildToolComponent.h"
#include "Camera/CameraComponent.h"
#include "GameFramework/Controller.h"
#include "Play/Helm/GaspHelm.h"
#include "Play/Helm/GaspHelmComponent.h"
#include "Play/Player/GaspPlayerCharacter.h"
#include "Play/Rig/GaspRig.h"
#include "Play/Rig/GaspRigSimComponent.h"
#include "Play/Run/GaspRunSubsystem.h"
#include "Play/UI/GaspEndScreen.h"
#include "Play/Vitals/GaspO2Canister.h"
#include "Play/Vitals/GaspVitalsComponent.h"
#include "Play/Vitals/GaspVitalsTuning.h"

namespace
{
	TAutoConsoleVariable<int32> CVarGaspShowVitals(
		TEXT("gasp.Vitals.Show"),
		0,
		TEXT("1 shows the suit vitals debug readout (oxygen, suit temperature, battery, water, health); 0 hides it."),
		ECVF_Default);

	// Clear of the screen edge as F12's spec asks of the real HUD: 16 px at the sides, 10 px at the top.
	constexpr float ReadoutLeft = 16.f;
	constexpr float ReadoutTop = 10.f;
	constexpr float ReadoutPadding = 8.f;
	constexpr float ReadoutTextScale = 1.f;
}

bool AGaspPlayHUD::IsVitalsReadoutShown()
{
	return CVarGaspShowVitals.GetValueOnGameThread() != 0;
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
	const FGaspSuitVitals& V = Component->GetVitals();
	const FGaspAmbient& Air = Component->GetAmbient();
	const EGaspActivity Activity = Component->GetActivity();

	Lines.Add(FString::Printf(TEXT("OXYGEN  %.3f kg (%.0f%%)  using %.1f g/min (%s)%s"),
		V.OxygenKg, 100.0 * V.OxygenKg / GaspVitalsTuning::SuitOxygenCapacity,
		FGaspSuitVitals::OxygenRate(Activity) * 1000.0 * 60.0, LexToString(Activity),
		V.IsHypoxic() ? *FString::Printf(TEXT("  EMPTY: %.1f s left"), GaspVitalsTuning::HypoxiaGraceSeconds - V.HypoxiaSeconds) : TEXT("")));
	Lines.Add(FString::Printf(TEXT("SUIT    %.1f K (%.1f C)  heater %.0f W  vent %.0f W"),
		V.SuitTemperature, V.SuitTemperature - 273.15, V.HeaterWatts, V.VentWatts));
	Lines.Add(FString::Printf(TEXT("BATTERY %.2f kWh (%.0f%%)"),
		V.BatteryJoules / 3.6e6, 100.0 * V.BatteryJoules / GaspVitalsTuning::BatteryCapacity));
	Lines.Add(FString::Printf(TEXT("WATER   %.2f L (%.0f%%)%s"),
		V.WaterLitres, 100.0 * V.WaterLitres / GaspVitalsTuning::WaterReserve, V.IsDehydrated() ? TEXT("  DEHYDRATED: slowed") : TEXT("")));
	Lines.Add(FString::Printf(TEXT("HEALTH  %.0f   deaths %d%s"),
		V.Health, Component->GetDeathCount(),
		Component->GetDeathCount() > 0 ? *FString::Printf(TEXT(" (last: %s)"), LexToString(Component->GetLastDeathCause())) : TEXT("")));
	Lines.Add(FString::Printf(TEXT("AIR     %.1f K  %.2f kPa  at model altitude %.1f km%s"),
		Air.Temperature, Air.Pressure / 1000.0, Air.ModelAltitude / 1000.0, Air.bClamped ? TEXT(" (past the table, clamped)") : TEXT("")));

	// F8: the rig the player is on, from its simulation.
	if (const AGaspRig* Rig = AGaspRig::FindNearestRig(GetWorld(), Pawn->GetActorLocation()))
	{
		if (const UGaspRigSimComponent* RigSim = Rig->GetRigSim())
		{
			Lines.Append(RigSim->GetReadoutLines());
		}
	}

	if (const AGaspPlayerCharacter* Player = Cast<AGaspPlayerCharacter>(Pawn))
	{
		if (const AGaspO2Canister* Canister = Player->FindCanisterInReach())
		{
			Lines.Add(FString::Printf(TEXT("[X] Take oxygen from the canister (%.2f kg in it)"), Canister->GetOxygenKg()));
		}
		else if (Player->GetHelm() && !Player->GetHelm()->IsSeated() && AGaspHelm::FindInReach(GetWorld(), Player->GetCamera()->GetComponentLocation(),
			(Player->GetController() ? Player->GetController()->GetControlRotation() : Player->GetActorRotation()).Vector()))
		{
			Lines.Add(TEXT("[X] Sit at the helm"));
		}
	}
	return Lines;
}

FString AGaspPlayHUD::BuildBuildHint() const
{
	const APawn* Pawn = GetOwningPawn();
	const UGaspBuildToolComponent* Tool = Pawn ? Pawn->FindComponentByClass<UGaspBuildToolComponent>() : nullptr;
	if (!Tool || !Tool->IsBuilding())
	{
		return FString();
	}
	const FGaspPieceDef* Def = Tool->GetSelectedDef();
	FString Hint = FString::Printf(TEXT("%s, turned %d deg.   "), Def ? *Def->Label : TEXT("?"), (int32)GaspBuild::TurnsToYaw(Tool->GetTurns()));
	if (!Tool->HasGhost())
	{
		Hint += TEXT("Look at the floor within reach.");
	}
	else if (Tool->GetGhostCheck() != EGaspBuildCheck::Ok)
	{
		Hint += FString::Printf(TEXT("Can't place: %s."), LexToString(Tool->GetGhostCheck()));
	}
	else
	{
		Hint += TEXT("[RT] place");
	}
	if (const AGaspBuildPiece* Target = Tool->GetTargetPiece())
	{
		const FGaspPieceDef* TargetDef = GaspBuild::FindPiece(Target->GetPieceId());
		Hint += FString::Printf(TEXT("   [LT] remove %s"), TargetDef ? *TargetDef->Label : TEXT("piece"));
	}
	Hint += TEXT("   [LB/RB] turn   [Y] wheel   [D-pad down] put away");
	return Hint;
}

void AGaspPlayHUD::DrawBuildTool()
{
	const APawn* Pawn = GetOwningPawn();
	const UGaspBuildToolComponent* Tool = Pawn ? Pawn->FindComponentByClass<UGaspBuildToolComponent>() : nullptr;
	if (!Tool || (!Tool->IsBuilding() && !Tool->IsWheelOpen()))
	{
		return;
	}
	UFont* Font = GEngine->GetMediumFont();
	const float CentreX = Canvas->ClipX * 0.5f;
	const float CentreY = Canvas->ClipY * 0.5f;

	// Crosshair: a small cross at the screen's centre.
	const FLinearColor Cross(1.f, 1.f, 1.f, 0.9f);
	DrawRect(Cross, CentreX - 6.f, CentreY - 1.f, 12.f, 2.f);
	DrawRect(Cross, CentreX - 1.f, CentreY - 6.f, 2.f, 12.f);

	// Hints along the bottom, 10 px clear of the edge, centred.
	const FString Hint = BuildBuildHint();
	if (!Hint.IsEmpty())
	{
		float W = 0.f, H = 0.f;
		GetTextSize(Hint, W, H, Font, 1.f);
		const float Top = Canvas->ClipY - 10.f - H - 8.f;
		DrawRect(FLinearColor(0.f, 0.f, 0.f, 0.6f), CentreX - W * 0.5f - 8.f, Top, W + 16.f, H + 8.f);
		DrawText(Hint, FLinearColor(0.85f, 1.f, 0.85f), CentreX - W * 0.5f, Top + 4.f, Font, 1.f);
	}

	if (!Tool->IsWheelOpen())
	{
		return;
	}

	// The wheel: one label per piece, clockwise from the top, round the screen's centre. The slice the stick
	// points at is yellow; with the stick at rest, the current piece is.
	const TArray<FGaspPieceDef>& Pieces = GaspBuild::GetPieces();
	const int32 Lit = Tool->GetWheelHighlight() != INDEX_NONE ? Tool->GetWheelHighlight() : Tool->GetSelectedIndex();
	constexpr float Radius = 200.f;
	constexpr float Pad = 8.f;
	for (int32 Index = 0; Index < Pieces.Num(); ++Index)
	{
		const FVector2D Direction = GaspBuild::WheelStickForSlice(Index, Pieces.Num());
		// Screen Y grows downwards; the stick's up is the screen's up.
		const float X = CentreX + Direction.X * Radius;
		const float Y = CentreY - Direction.Y * Radius;
		float W = 0.f, H = 0.f;
		GetTextSize(Pieces[Index].Label, W, H, Font, 1.f);
		const bool bLit = Index == Lit;
		DrawRect(bLit ? FLinearColor(0.95f, 0.75f, 0.05f, 0.95f) : FLinearColor(0.15f, 0.17f, 0.20f, 0.9f), X - W * 0.5f - Pad, Y - H * 0.5f - Pad, W + 2.f * Pad, H + 2.f * Pad);
		DrawText(Pieces[Index].Label, bLit ? FLinearColor::Black : FLinearColor::White, X - W * 0.5f, Y - H * 0.5f, Font, 1.f);
	}
	if (Pieces.IsValidIndex(Lit))
	{
		const FString Centre = FString::Printf(TEXT("%s\n%.0f kg"), *Pieces[Lit].Label, Pieces[Lit].DryMassKg);
		float W = 0.f, H = 0.f;
		GetTextSize(Centre, W, H, Font, 1.f);
		DrawText(Centre, FLinearColor::White, CentreX - W * 0.5f, CentreY + 18.f, Font, 1.f);
	}
}

void AGaspPlayHUD::DrawHUD()
{
	Super::DrawHUD();
	if (!Canvas)
	{
		return;
	}
	// F13: once the run is over, only the end screen.
	if (const UGaspRunSubsystem* Run = UGaspRunSubsystem::Get(this); Run && Run->HasEnded())
	{
		GaspEndScreen::Draw(*Canvas, Run->GetEndReason());
		return;
	}
	DrawBuildTool();
	DrawVitals();
	DrawHelmHints();
}

TArray<FString> AGaspPlayHUD::BuildHelmLines() const
{
	const APawn* Pawn = GetOwningPawn();
	const UGaspHelmComponent* Helm = Pawn ? Pawn->FindComponentByClass<UGaspHelmComponent>() : nullptr;
	return Helm && Helm->IsSeated() ? Helm->GetReadoutLines() : TArray<FString>();
}

void AGaspPlayHUD::DrawHelmHints()
{
	const APawn* Pawn = GetOwningPawn();
	const UGaspHelmComponent* Helm = Pawn ? Pawn->FindComponentByClass<UGaspHelmComponent>() : nullptr;
	if (!Helm || !Helm->IsSeated())
	{
		return;
	}
	// Along the bottom, 10 px clear of the edge, centred, as the build hints.
	UFont* Font = GEngine->GetMediumFont();
	const FString Hint = UGaspHelmComponent::GetHintLine();
	float W = 0.f, H = 0.f;
	GetTextSize(Hint, W, H, Font, 1.f);
	const float CentreX = Canvas->ClipX * 0.5f;
	const float Top = Canvas->ClipY - 10.f - H - 8.f;
	DrawRect(FLinearColor(0.f, 0.f, 0.f, 0.6f), CentreX - W * 0.5f - 8.f, Top, W + 16.f, H + 8.f);
	DrawText(Hint, FLinearColor(0.85f, 1.f, 0.85f), CentreX - W * 0.5f, Top + 4.f, Font, 1.f);
}

void AGaspPlayHUD::DrawVitals()
{
	// Seated at the helm (F9), its readout comes first and always shows; the vitals follow when shown.
	TArray<FString> Lines = BuildHelmLines();
	if (IsVitalsReadoutShown())
	{
		Lines.Append(BuildVitalsLines());
	}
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
		GetTextSize(Line, W, H, Font, ReadoutTextScale);
		Width = FMath::Max(Width, W);
		LineHeight = FMath::Max(LineHeight, H);
	}
	DrawRect(FLinearColor(0.f, 0.f, 0.f, 0.6f), ReadoutLeft, ReadoutTop, Width + 2.f * ReadoutPadding, LineHeight * Lines.Num() + 2.f * ReadoutPadding);
	float Y = ReadoutTop + ReadoutPadding;
	for (const FString& Line : Lines)
	{
		DrawText(Line, FLinearColor(0.85f, 1.f, 0.85f), ReadoutLeft + ReadoutPadding, Y, Font, ReadoutTextScale);
		Y += LineHeight;
	}
}
