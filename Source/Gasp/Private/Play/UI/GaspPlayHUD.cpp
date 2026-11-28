// The play HUD (backlog F12). See GaspPlayHUD.h.

#include "Play/UI/GaspPlayHUD.h"

#include "Camera/CameraComponent.h"
#include "CanvasItem.h"
#include "CanvasTypes.h"
#include "Engine/Canvas.h"
#include "Engine/Engine.h"
#include "Engine/Font.h"
#include "GameFramework/Controller.h"
#include "HAL/IConsoleManager.h"
#include "Play/Build/GaspBuildPieces.h"
#include "Play/Build/GaspBuildToolComponent.h"
#include "Play/Build/GaspPieceInfo.h"
#include "Play/Build/GaspRigBuildComponent.h"
#include "Play/Helm/GaspHelm.h"
#include "Play/Helm/GaspHelmComponent.h"
#include "Play/Player/GaspInputDevice.h"
#include "Play/Player/GaspPlayerCharacter.h"
#include "Play/Rig/GaspRig.h"
#include "Play/Rig/GaspRigSimComponent.h"
#include "Play/Run/GaspRunSubsystem.h"
#include "Play/Tow/GaspTowComponent.h"
#include "Play/UI/GaspEndScreen.h"
#include "Play/Vitals/GaspO2Canister.h"
#include "Play/Vitals/GaspVitalsComponent.h"
#include "Play/Vitals/GaspVitalsTuning.h"
#include "Sim/GaspAltitudeHold.h"
#include "Sim/GaspAtmosphereTuning.h"
#include "Sim/GaspEngineTuning.h"
#include "Sim/GaspHeat.h"
#include "Sim/GaspRigSim.h"
#include "Sim/GaspTow.h"
#include "TextureResource.h"

namespace GaspPlayHudImpl
{
	TAutoConsoleVariable<int32> CVarGaspShowVitals(
		TEXT("gasp.Vitals.Show"),
		0,
		TEXT("1 shows the debug readout top left (suit vitals, the rig's simulation and, while seated, the helm); 0 hides it."),
		ECVF_Default);

	TAutoConsoleVariable<int32> CVarGaspHudShow(
		TEXT("gasp.Hud.Show"),
		1,
		TEXT("1 shows the HUD (F12); 0 hides it and the debug readout (the end screen still shows). Captures pass -Clean for 0."),
		ECVF_Default);

	TAutoConsoleVariable<int32> CVarGaspHudHoldCautions(
		TEXT("gasp.Hud.HoldCautions"),
		0,
		TEXT("Capture aid: 1 keeps caution sentences showing while their condition holds, instead of for 6 s."),
		ECVF_Default);

	TAutoConsoleVariable<float> CVarGaspHudCardSeconds(
		TEXT("gasp.Hud.CardSeconds"),
		(float)FGaspHudControlsCard::DefaultShowSeconds,
		TEXT("Seconds the helm's controls card shows after sitting down (10). Captures set it high to hold the card, or 0 to skip it."),
		ECVF_Default);

	TAutoConsoleVariable<int32> CVarGaspHudShowControls(
		TEXT("gasp.Hud.ShowControls"),
		0,
		TEXT("Capture aid: 1 holds the controls card up, on foot or at the helm, as if View (Tab, F1) were held."),
		ECVF_Default);

	TAutoConsoleVariable<FString> CVarGaspHudDemo(
		TEXT("gasp.Hud.Demo"),
		TEXT(""),
		TEXT("Capture aid: 'warnings' holds the suit at frame 02's numbers each frame (oxygen 8%, 13 C, water 64%, battery flat)."),
		ECVF_Default);

	EGaspHudLevel LevelFor(const FGaspHudWarnings& Warnings, EGaspWarningSubject Subject)
	{
		return Warnings.GetLevel(Subject);
	}

	// --- Canvas shapes ------------------------------------------------------------------------------------------------

	/** Fills a convex polygon (screen px) as a fan from its first point. */
	void FillConvex(FCanvas& Canvas, TConstArrayView<FVector2D> Points, const FLinearColor& Colour)
	{
		if (Points.Num() < 3 || Colour.A <= 0.f)
		{
			return;
		}
		FCanvasTriangleItem Item(Points[0], Points[1], Points[2], GWhiteTexture);
		Item.TriangleList.Reset();
		for (int32 I = 1; I + 1 < Points.Num(); ++I)
		{
			FCanvasUVTri& Tri = Item.TriangleList.AddDefaulted_GetRef();
			Tri.V0_Pos = Points[0];
			Tri.V1_Pos = Points[I];
			Tri.V2_Pos = Points[I + 1];
			Tri.V0_Color = Tri.V1_Color = Tri.V2_Color = Colour;
		}
		Item.BlendMode = SE_BLEND_Translucent;
		Canvas.DrawItem(Item);
	}

	/** Fills the band between two closed outlines with the same number of points. */
	void FillBand(FCanvas& Canvas, TConstArrayView<FVector2D> Outer, TConstArrayView<FVector2D> Inner, const FLinearColor& Colour)
	{
		if (Outer.Num() < 3 || Outer.Num() != Inner.Num() || Colour.A <= 0.f)
		{
			return;
		}
		FCanvasTriangleItem Item(Outer[0], Outer[1], Inner[0], GWhiteTexture);
		Item.TriangleList.Reset();
		const int32 N = Outer.Num();
		for (int32 I = 0; I < N; ++I)
		{
			const int32 J = (I + 1) % N;
			for (int32 Half = 0; Half < 2; ++Half)
			{
				FCanvasUVTri& Tri = Item.TriangleList.AddDefaulted_GetRef();
				Tri.V0_Pos = Outer[I];
				Tri.V1_Pos = Half == 0 ? Outer[J] : Inner[J];
				Tri.V2_Pos = Half == 0 ? Inner[J] : Inner[I];
				Tri.V0_Color = Tri.V1_Color = Tri.V2_Color = Colour;
			}
		}
		Item.BlendMode = SE_BLEND_Translucent;
		Canvas.DrawItem(Item);
	}

	/** A rounded rectangle's outline, clockwise from the top-left arc, 6 points per corner. */
	TArray<FVector2D> RoundRectPoints(const FVector2D& Min, const FVector2D& Size, float Radius)
	{
		TArray<FVector2D> Points;
		const float R = FMath::Clamp(Radius, 0.f, (float)FMath::Min(Size.X, Size.Y) * 0.5f);
		const FVector2D Centres[4] = {
			Min + FVector2D(R, R), Min + FVector2D(Size.X - R, R), Min + FVector2D(Size.X - R, Size.Y - R), Min + FVector2D(R, Size.Y - R) };
		constexpr int32 Steps = 6;
		for (int32 Corner = 0; Corner < 4; ++Corner)
		{
			const float Start = PI + Corner * HALF_PI;
			for (int32 S = 0; S <= Steps; ++S)
			{
				const float A = Start + HALF_PI * S / Steps;
				Points.Add(Centres[Corner] + FVector2D(FMath::Cos(A), FMath::Sin(A)) * R);
			}
		}
		return Points;
	}

	TArray<FVector2D> EllipsePoints(const FVector2D& Centre, const FVector2D& Radii, int32 Steps)
	{
		TArray<FVector2D> Points;
		for (int32 S = 0; S < Steps; ++S)
		{
			const float A = 2.f * PI * S / Steps;
			Points.Add(Centre + FVector2D(FMath::Cos(A) * Radii.X, FMath::Sin(A) * Radii.Y));
		}
		return Points;
	}

	FVector2D ToScreen(const FVector2f& P, float Scale)
	{
		return FVector2D(P.X * Scale, P.Y * Scale);
	}
}

bool AGaspPlayHUD::IsVitalsReadoutShown()
{
	return GaspPlayHudImpl::CVarGaspShowVitals.GetValueOnGameThread() != 0;
}

bool AGaspPlayHUD::IsHudShown()
{
	return GaspPlayHudImpl::CVarGaspHudShow.GetValueOnGameThread() != 0;
}

// --- The run -------------------------------------------------------------------------------------------------------------

void AGaspPlayHUD::BeginPlay()
{
	Super::BeginPlay();
	HookRun();
}

void AGaspPlayHUD::EndPlay(const EEndPlayReason::Type Reason)
{
	if (UGaspRunSubsystem* Run = UGaspRunSubsystem::Get(this))
	{
		Run->OnRunEnded.Remove(RunEndedHandle);
		Run->OnPlayerDied.Remove(PlayerDiedHandle);
	}
	Super::EndPlay(Reason);
}

void AGaspPlayHUD::HookRun()
{
	UGaspRunSubsystem* Run = UGaspRunSubsystem::Get(this);
	if (!Run || RunEndedHandle.IsValid())
	{
		return;
	}
	RunEndedHandle = Run->OnRunEnded.AddUObject(this, &AGaspPlayHUD::OnRunEnded);
	PlayerDiedHandle = Run->OnPlayerDied.AddUObject(this, &AGaspPlayHUD::OnPlayerDied);
	bRunEnded = Run->HasEnded();
}

void AGaspPlayHUD::OnRunEnded(EGaspRunEndReason Reason)
{
	bRunEnded = true;
}

void AGaspPlayHUD::OnPlayerDied(ACharacter* Player, EGaspDeathCause Cause)
{
	// The player comes back with full vitals: the old conditions are over.
	if (!GetOwningPawn() || Player == GetOwningPawn())
	{
		Warnings.Reset();
	}
}

// --- Reading the game ------------------------------------------------------------------------------------------------------

FGaspHudView AGaspPlayHUD::BuildView(double NowSeconds)
{
	using namespace Gasp::Sim;
	FGaspHudView View;
	FGaspHudReadings Readings;

	APawn* Pawn = GetOwningPawn();
	AGaspPlayerCharacter* Player = Cast<AGaspPlayerCharacter>(Pawn);
	UGaspHelmComponent* Helm = Player ? Player->GetHelm() : nullptr;
	const bool bSeated = Helm && Helm->IsSeated();
	const UGaspBuildToolComponent* Tool = Player ? Player->GetBuildTool() : nullptr;
	View.Device = GaspInputDevice::Get();
	View.Mode = bSeated ? EGaspHudMode::Seated
		: Tool && Tool->IsWheelOpen() ? EGaspHudMode::Wheel
		: Tool && Tool->IsBuilding() ? EGaspHudMode::Building
		: EGaspHudMode::Walking;

	// The suit.
	if (UGaspVitalsComponent* Vitals = Player ? Player->GetVitals() : nullptr)
	{
		if (GaspPlayHudImpl::CVarGaspHudDemo.GetValueOnGameThread() == TEXT("warnings"))
		{
			FGaspSuitVitals& V = Vitals->GetMutableVitals();
			V.OxygenKg = 0.08 * GaspVitalsTuning::SuitOxygenCapacity;
			V.SuitTemperature = 273.15 + 13.0;
			V.WaterLitres = 0.64 * GaspVitalsTuning::WaterReserve;
			V.BatteryJoules = 0.0;
		}
		GaspHudReadings::FromVitals(Readings, Vitals->GetVitals(), Vitals->GetActivity());
	}

	// The rig.
	AGaspRig* Rig = bSeated ? Helm->GetRig() : Pawn ? AGaspRig::FindNearestRig(GetWorld(), Pawn->GetActorLocation()) : nullptr;
	const FRigSim* Sim = Rig && Rig->GetRigSim() ? &Rig->GetRigSim()->GetSim() : nullptr;
	View.bHasRig = Rig != nullptr;
	if (Rig)
	{
		const FRotator Deck = Rig->GetDeckTransform().Rotator();
		View.PitchDegrees = Deck.Pitch;
		View.RollDegrees = Deck.Roll;
	}
	if (Sim)
	{
		View.Altitude = Sim->GetAltitude();
		View.Climb = Sim->IsFlying() ? Sim->GetState().VerticalSpeed : 0.0;
		GaspHudReadings::FromRigAltitude(Readings, View.Altitude);
		Readings.BurnerOxygenKg = GaspHudReadings::BurnerOxygenKg(*Sim);
		if (Readings.BurnerOxygenKg.IsSet())
		{
			BurnerOxygenFullKg = FMath::Max(BurnerOxygenFullKg, Readings.BurnerOxygenKg.GetValue());
		}
	}
	if (const UGaspTowComponent* Tow = Rig ? Rig->GetTow() : nullptr)
	{
		GaspHudReadings::FromTow(Readings, Tow->GetTow());
	}

	Warnings.Update(Readings, NowSeconds);
	View.Warnings = Warnings.GetShown(GaspPlayHudImpl::CVarGaspHudHoldCautions.GetValueOnGameThread() != 0);
	View.InstrumentLevel = Warnings.GetLevel(EGaspWarningSubject::Crush);
	View.DangerPulse = 0.85f + 0.15f * FMath::Cos(2.f * PI * (float)FMath::Fmod(NowSeconds, 1.0));

	// Vitals: always, in every mode.
	if (Readings.bHasSuit)
	{
		auto Row = [this](const TCHAR* Label, double Percent, EGaspWarningSubject Subject)
		{
			FGaspHudVitalRow R;
			R.Label = Label;
			R.Fraction = Percent / 100.0;
			R.Value = GaspHudLayout::FormatPercent(Percent);
			R.Longest = TEXT("100%");
			R.Level = Warnings.GetLevel(Subject);
			return R;
		};
		View.Vitals.Add(Row(TEXT("Oxygen"), Readings.OxygenPercent, EGaspWarningSubject::Oxygen));
		FGaspHudVitalRow& Warmth = View.Vitals.AddDefaulted_GetRef();
		Warmth.Label = TEXT("Warmth");
		Warmth.bTemperature = true;
		Warmth.Celsius = Readings.SuitCelsius;
		Warmth.Value = GaspHudLayout::FormatCelsius(Readings.SuitCelsius);
		Warmth.Longest = TEXT("−40 °C");
		Warmth.Level = Warnings.GetLevel(EGaspWarningSubject::Warmth);
		View.Vitals.Add(Row(TEXT("Water"), Readings.WaterPercent, EGaspWarningSubject::Water));
		View.Vitals.Add(Row(TEXT("Battery"), Readings.BatteryPercent, EGaspWarningSubject::Battery));
	}

	// Seated: the helm instrument, the systems and the card.
	const double CardSeconds = FMath::Max(0.0, (double)GaspPlayHudImpl::CVarGaspHudCardSeconds.GetValueOnGameThread());
	const bool bViewHeld = (Player && Player->IsShowControlsHeld()) || GaspPlayHudImpl::CVarGaspHudShowControls.GetValueOnGameThread() != 0;
	View.bShowControlsCard = Card.Update(bSeated, bViewHeld, NowSeconds, CardSeconds);
	if (bSeated && Sim)
	{
		const FAltitudeHold& Hold = Sim->GetAltitudeHold();
		const FRigHeatModel& Heat = Sim->GetHeat();
		View.bHoldOn = Hold.IsEngaged();
		View.HoldTarget = Hold.GetTarget();
		View.HoldSentence = GaspHudLayout::HoldSentence(View.bHoldOn, Hold.GetModeSettings().Name, View.Altitude - Hold.GetTarget());
		auto OwnerOf = [&Hold](EHoldControl Control) -> FString
		{
			return !Hold.IsEngaged() ? FString() : Hold.IsHeld(Control) ? FString(TEXT("you")) : FString(TEXT("auto"));
		};
		auto Control = [&](const TCHAR* Label, bool bPresent, double Fraction, EHoldControl Which)
		{
			FGaspHudSystemRow R;
			R.Label = Label;
			R.Longest = TEXT("100%");
			if (bPresent)
			{
				R.Fraction = Fraction;
				R.Value = GaspHudLayout::FormatPercent(100.0 * Fraction);
				R.Owner = OwnerOf(Which);
			}
			else
			{
				R.Value = TEXT("None");
			}
			return R;
		};
		View.Systems.Append(WeightRowsFor(*Sim));
		View.Engine = EngineViewFor(*Sim); // F19
		View.Systems.Add(Control(TEXT("Reactor"), Sim->IsReactorInstalled(), Heat.GetReactorThrottle(), EHoldControl::Reactor));
		View.Systems.Add(Control(TEXT("Burner"), Sim->HasBurner(), Heat.GetBurnerThrottle(), EHoldControl::Burner));
		View.Systems.Add(Control(TEXT("Vent"), true, Heat.GetVentOpening(), EHoldControl::Vent));
		FGaspHudSystemRow& Ballast = View.Systems.AddDefaulted_GetRef();
		Ballast.Label = TEXT("Ballast");
		Ballast.Value = Heat.IsBallastDumpOpen() ? TEXT("Dumping") : TEXT("Shut");
		Ballast.Longest = TEXT("Dumping");
		FGaspHudSystemRow& Oxygen = View.Systems.AddDefaulted_GetRef();
		Oxygen.Label = TEXT("Burner oxygen");
		Oxygen.Longest = TEXT("9,999 kg");
		Oxygen.Level = Warnings.GetLevel(EGaspWarningSubject::BurnerOxygen);
		if (Readings.BurnerOxygenKg.IsSet())
		{
			Oxygen.Value = GaspHudLayout::FormatKg(Readings.BurnerOxygenKg.GetValue());
			Oxygen.Fraction = BurnerOxygenFullKg > 0.0 ? Readings.BurnerOxygenKg.GetValue() / BurnerOxygenFullKg : 0.0;
		}
		else
		{
			Oxygen.Value = TEXT("None");
		}
		if (Readings.TowStrainPercent.IsSet())
		{
			FGaspHudSystemRow& TowRow = View.Systems.AddDefaulted_GetRef();
			TowRow.Label = TEXT("Tow line");
			TowRow.Fraction = Readings.TowStrainPercent.GetValue() / 100.0;
			TowRow.Value = GaspHudLayout::FormatPercent(Readings.TowStrainPercent.GetValue());
			TowRow.Longest = TEXT("100%");
			TowRow.Level = Warnings.GetLevel(EGaspWarningSubject::Tow);
		}
	}

	// On foot: what X would use (a valve first, then a canister, then the helm, as the code does it).
	if (Player && (View.Mode == EGaspHudMode::Walking || View.Mode == EGaspHudMode::Building))
	{
		// F18: a piece under the crosshair says what it is and its state; one Use works on comes first, one that only
		// informs gives way to a canister in reach (as Use does), and shows no button.
		const UGaspRigBuildComponent* Build = Rig ? Rig->GetBuild() : nullptr;
		const FGaspPieceInfo Piece = Tool && Build ? GaspPieceInfo::Describe(*Build, Tool->FindPieceInReach()) : FGaspPieceInfo();
		const AGaspO2Canister* Canister = Player->FindCanisterInReach();
		if (Piece.IsUsable())
		{
			View.Prompt = Piece.Sentence;
		}
		else if (Canister)
		{
			View.Prompt = GaspHudLayout::CanisterPrompt(Canister->GetOxygenKg());
		}
		else if (!Piece.IsEmpty())
		{
			View.Prompt = Piece.Sentence;
			View.bPromptUse = false;
		}
		else if (Helm && AGaspHelm::FindInReach(GetWorld(), Player->GetCamera()->GetComponentLocation(),
			(Player->GetController() ? Player->GetController()->GetControlRotation() : Player->GetActorRotation()).Vector()))
		{
			View.Prompt = GaspHudLayout::HelmPrompt();
		}
	}

	// Building.
	if (Tool && View.Mode == EGaspHudMode::Building)
	{
		View.BuildStatus = GaspHudLayout::BuildStatus(Tool->GetSelectedIndex(), Tool->GetTurns(), Tool->HasGhost(), Tool->GetGhostCheck());
		View.bBuildBlocked = Tool->HasGhost() && Tool->GetGhostCheck() != EGaspBuildCheck::Ok;
	}
	if (Tool)
	{
		View.WheelLit = Tool->GetWheelHighlight() != INDEX_NONE ? Tool->GetWheelHighlight() : Tool->GetSelectedIndex();
	}
	return View;
}

double AGaspPlayHUD::SpareLiftKg(const Gasp::Sim::FRigSim& Sim)
{
	const Gasp::Sim::FRigForces Forces = Sim.GetBuoyancy().ComputeForces();
	return (Forces.Lift + Forces.External - Forces.Weight) / Gasp::Sim::AtmosphereTuning::Gravity;
}

TArray<FGaspHudSystemRow> AGaspPlayHUD::WeightRowsFor(const Gasp::Sim::FRigSim& Sim)
{
	return GaspHudLayout::WeightRows(Sim.GetTotalMass(), SpareLiftKg(Sim));
}

FGaspHudEngineView AGaspPlayHUD::EngineViewFor(const Gasp::Sim::FRigSim& Sim)
{
	using namespace Gasp::Sim;
	if (!Sim.HasEngine())
	{
		return FGaspHudEngineView();
	}
	const FRigEngine& Engine = Sim.GetEngine();
	const FRigEngineReadout& Out = Engine.GetReadout();
	const FFluidSystem& Fluids = Sim.GetFluids();
	const double AmbientPressure = Sim.GetHeat().GetReadout().AmbientPressure;
	// What each feed's network holds, and how much of it its pressure can push out against the air (as the engine draws).
	auto Feed = [&Fluids, AmbientPressure](int32 Piece, EGasSpecies Species, double& OutKg)
	{
		OutKg = 0.0;
		const FFluidVolume* Network = Fluids.GetNetwork(Fluids.GetNetworkOf(Piece));
		if (!Network)
		{
			return 0.0;
		}
		OutKg = (Network->GetGasMoles(Species) + Network->GetCondensedMoles(Species)) * MolarMassOf(Species);
		const double Pressure = Network->GetPressure();
		return Pressure > AmbientPressure ? Network->GetGasMoles(Species) * (1.0 - AmbientPressure / Pressure) : 0.0;
	};
	double MethaneKg = 0.0, OxygenKg = 0.0;
	const double Methane = Feed(Engine.GetMethanePiece(), EGasSpecies::CH4, MethaneKg);
	const double Oxygen = Feed(Engine.GetOxygenPiece(), EGasSpecies::O2, OxygenKg);
	// How long each lasts at the throttle set (at full while the engine is off): one methane to two oxygen.
	const double MethanePerSecond = (Engine.GetThrottle() > 0.0 ? Engine.GetThrottle() : 1.0) * EngineTuning::MethanePerSecond;
	const double MethaneMinutes = Methane / MethanePerSecond / 60.0;
	const double OxygenMinutes = 0.5 * Oxygen / MethanePerSecond / 60.0;
	const FRigFlightState& State = Sim.GetState();
	const double Speed = FMath::Sqrt(State.DriftSpeedX * State.DriftSpeedX + State.DriftSpeedY * State.DriftSpeedY);
	return GaspHudLayout::EngineView(Engine.GetThrottle(), Engine.GetHeading(), Out.Thrust, Speed, MethaneKg, MethaneMinutes, OxygenMinutes, Out.bStarved);
}

// --- Drawing -------------------------------------------------------------------------------------------------------------

void AGaspPlayHUD::DrawHUD()
{
	Super::DrawHUD();
	if (!Canvas)
	{
		return;
	}
	HookRun();
	// F13: once the run is over, the HUD hides and only the end screen draws.
	const UGaspRunSubsystem* Run = UGaspRunSubsystem::Get(this);
	if (bRunEnded || (Run && Run->HasEnded()))
	{
		bRunEnded = true;
		GaspEndScreen::Draw(*Canvas, Run ? Run->GetEndReason() : EGaspRunEndReason::RigLost, GaspInputDevice::Get());
		return;
	}
	const FGaspHudView View = BuildView(GetWorld() ? GetWorld()->GetTimeSeconds() : 0.0);
	if (!IsHudShown())
	{
		return;
	}
	const FIntPoint Size(FMath::RoundToInt(Canvas->ClipX), FMath::RoundToInt(Canvas->ClipY));
	const float Scale = GaspHudStyle::UIScaleFor(Size);
	const FGaspHudFrame Frame = GaspHudLayout::Build(View, GaspHudLayout::DesignScreenFor(Size));
	DrawFrame(Frame, Scale);
	DrawDebugReadout(Frame, Scale, View.Mode == EGaspHudMode::Wheel);
}

void AGaspPlayHUD::DrawFrame(const FGaspHudFrame& Frame, float Scale)
{
	using namespace GaspPlayHudImpl;
	FCanvas& C = *Canvas->Canvas;
	for (const FGaspHudFrame::FOp& Op : Frame.Order)
	{
		switch (Op.Kind)
		{
		case FGaspHudFrame::EOp::Plate:
		{
			const FGaspHudPlate& P = Frame.Plates[Op.Index];
			const FVector2D Min = ToScreen(P.Rect.Min, Scale);
			const FVector2D Size = ToScreen(P.Rect.Max, Scale) - Min;
			const float R = GaspHudStyle::PlateRadius * Scale;
			const TArray<FVector2D> Outline = RoundRectPoints(Min, Size, R);
			FillConvex(C, Outline, P.Fill);
			if (P.BorderWidth > 0.f)
			{
				const float B = P.BorderWidth * Scale;
				FillBand(C, Outline, RoundRectPoints(Min + FVector2D(B, B), Size - FVector2D(2.f * B, 2.f * B), FMath::Max(0.f, R - B)), P.Border);
			}
			if (P.StripeWidth > 0.f)
			{
				// The plate's left edge, out to the stripe's width: the outline with every point clamped to it.
				const float Right = Min.X + P.StripeWidth * Scale;
				TArray<FVector2D> Stripe;
				for (const FVector2D& Point : Outline)
				{
					Stripe.Add(FVector2D(FMath::Min(Point.X, (double)Right), Point.Y));
				}
				FillConvex(C, Stripe, P.Stripe);
			}
			break;
		}
		case FGaspHudFrame::EOp::Shape:
		{
			const FGaspHudShape& S = Frame.Shapes[Op.Index];
			switch (S.Kind)
			{
			case FGaspHudShape::EKind::RoundRect:
				FillConvex(C, RoundRectPoints(ToScreen(S.A, Scale), ToScreen(S.B, Scale), S.Radius * Scale), S.Colour);
				break;
			case FGaspHudShape::EKind::Line:
			{
				const FVector2D A = ToScreen(S.A, Scale), B = ToScreen(S.B, Scale);
				const FVector2D Dir = (B - A).GetSafeNormal();
				const FVector2D Side(-Dir.Y * S.Thickness * Scale * 0.5f, Dir.X * S.Thickness * Scale * 0.5f);
				const FVector2D Quad[4] = { A + Side, B + Side, B - Side, A - Side };
				FillConvex(C, Quad, S.Colour);
				break;
			}
			case FGaspHudShape::EKind::Triangle:
			{
				const FVector2D Tri[3] = { ToScreen(S.A, Scale), ToScreen(S.B, Scale), ToScreen(S.C, Scale) };
				FillConvex(C, Tri, S.Colour);
				break;
			}
			case FGaspHudShape::EKind::Annulus:
			{
				const FVector2D Centre = ToScreen(S.A, Scale);
				const int32 Steps = FMath::Clamp(FMath::RoundToInt(S.Radius2 * Scale * 2.f), 16, 96);
				const TArray<FVector2D> Outer = EllipsePoints(Centre, FVector2D(S.Radius2 * Scale), Steps);
				if (S.Radius <= 0.f)
				{
					FillConvex(C, Outer, S.Colour);
				}
				else
				{
					FillBand(C, Outer, EllipsePoints(Centre, FVector2D(S.Radius * Scale), Steps), S.Colour);
				}
				break;
			}
			case FGaspHudShape::EKind::Ellipse:
			{
				const FVector2D Centre = ToScreen(S.A, Scale);
				const FVector2D Half(S.Thickness * Scale * 0.5f);
				const FVector2D Radii = ToScreen(S.B, Scale);
				FillBand(C, EllipsePoints(Centre, Radii + Half, 128), EllipsePoints(Centre, Radii - Half, 128), S.Colour);
				break;
			}
			}
			break;
		}
		case FGaspHudFrame::EOp::Text:
		{
			const FGaspHudText& T = Frame.Texts[Op.Index];
			FCanvasTextItem Item(FVector2D(T.DrawX * Scale, T.Slot.Min.Y * Scale), FText::FromString(T.Str), GaspHudStyle::Font(T.Px, T.Weight, Scale), T.Colour);
			// The text item picks its own blend mode: Slate's font atlas is alpha only.
			C.DrawItem(Item);
			break;
		}
		}
	}
}

// --- The debug readout (gasp.Vitals.Show 1) ---------------------------------------------------------------------------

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
	return Lines;
}

TArray<FString> AGaspPlayHUD::BuildHelmLines() const
{
	const APawn* Pawn = GetOwningPawn();
	const UGaspHelmComponent* Helm = Pawn ? Pawn->FindComponentByClass<UGaspHelmComponent>() : nullptr;
	return Helm && Helm->IsSeated() ? Helm->GetReadoutLines() : TArray<FString>();
}

void AGaspPlayHUD::DrawDebugReadout(const FGaspHudFrame& Frame, float UIScale, bool bWheelOpen)
{
	using namespace GaspPlayHudImpl;
	if (!IsVitalsReadoutShown())
	{
		return;
	}
	TArray<FString> Lines = BuildHelmLines();
	Lines.Append(BuildVitalsLines());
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
		GetTextSize(Line, W, H, Font, 1.f);
		Width = FMath::Max(Width, W);
		LineHeight = FMath::Max(LineHeight, H);
	}
	// Clear of every HUD plate by 12 px: top left when it fits there, else under the top of the HUD (GaspHudLayout).
	const GaspHudLayout::FDebugReadoutPlacement Place = GaspHudLayout::PlaceDebugReadout(Frame, FVector2f(Width, LineHeight * Lines.Num()), bWheelOpen);
	if (!Place.bShown)
	{
		return;
	}
	const FBox2f& R = Place.Rect;
	DrawRect(FLinearColor(0.f, 0.f, 0.f, 0.6f), R.Min.X * UIScale, R.Min.Y * UIScale, R.GetSize().X * UIScale, R.GetSize().Y * UIScale);
	const float TextScale = Place.TextScale * UIScale;
	float Y = (R.Min.Y + GaspHudLayout::DebugReadoutPadding) * UIScale;
	for (const FString& Line : Lines)
	{
		DrawText(Line, FLinearColor(0.85f, 1.f, 0.85f), (R.Min.X + GaspHudLayout::DebugReadoutPadding) * UIScale, Y, Font, TextScale);
		Y += LineHeight * TextScale;
	}
}
