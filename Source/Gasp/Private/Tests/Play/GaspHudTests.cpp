// Tests for the float-test HUD (backlog F12, docs/ux/hud-spec.md).
//
//   Gasp.Play.Hud.FontSizeRule       Slate's Roboto at px x 0.75 measures as the spec's frames; the UI scale curve
//   Gasp.Play.Hud.WarningThresholds  every warning starts at its threshold and ends only past its clearing margin
//   Gasp.Play.Hud.WarningTiming      caution sentences show 6 s, danger stays; order; three at most; one per subject
//   Gasp.Play.Hud.TextFits           every player sentence and longest value fits its slot with the spec's margins
//   Gasp.Play.Hud.Centred            everything centred sits on the screen's centre line (x = 640 at 1280 x 800)
//   Gasp.Play.Hud.AttitudeInBox      the attitude bar stays inside its glyph box and 2 px inside the plate at any tilt
//   Gasp.Play.Hud.DebugReadoutClear  the debug readout keeps 12 px clear of every HUD plate
//   Gasp.Play.Hud.ControlsCard       the helm card shows 10 s after sitting and while View is held
//   Gasp.Play.Hud.HidesOnRunEnd      the HUD hides when the run ends; a death clears the warnings
//   Gasp.Play.Hud.KeyLabels          prompts and the helm card show the last device's keys and keep their size (F16)
//   Gasp.Play.Hud.FootCard          the on-foot card lists every on-foot action in each device's keys, same size, centred (F17)

#include "Misc/AutomationTest.h"

#include "Play/Build/GaspBuildPieces.h"
#include "Play/Build/GaspPieceInfo.h"
#include "Play/Helm/GaspHelm.h"
#include "Play/Helm/GaspHelmComponent.h"
#include "Play/Player/GaspInputDevice.h"
#include "Play/Player/GaspPlayerCharacter.h"
#include "Play/Rig/GaspRig.h"
#include "Play/Rig/GaspRigSimComponent.h"
#include "Play/Run/GaspRunSubsystem.h"
#include "Play/UI/GaspEndScreen.h"
#include "Play/UI/GaspHudLayout.h"
#include "Play/UI/GaspHudStyle.h"
#include "Play/UI/GaspHudWarnings.h"
#include "Play/UI/GaspPlayHUD.h"
#include "Play/Vitals/GaspSuitVitals.h"
#include "Play/Vitals/GaspVitalsTuning.h"
#include "Sim/GaspHull.h"
#include "Sim/GaspRigSim.h"
#include "Sim/GaspTow.h"
#include "Tests/Play/GaspPlayTestWorld.h"

#if WITH_DEV_AUTOMATION_TESTS

namespace GaspHudTest
{
	using GaspHudStyle::EWeight;

	struct FSpecWidth
	{
		const TCHAR* Str;
		float Px;
		EWeight Weight;
		float SpecWidth;  // measured by the frame script in Chrome (hud-spec.md tables)
	};

	const TCHAR* LevelName(EGaspHudLevel Level)
	{
		return Level == EGaspHudLevel::Danger ? TEXT("danger") : Level == EGaspHudLevel::Caution ? TEXT("caution") : TEXT("ok");
	}

	/** Readings from the game's own models: a suit at given numbers, a rig at a crush margin. */
	FGaspHudReadings SuitReadings(double OxygenPercent, double Celsius, double WaterPercent, double BatteryPercent)
	{
		FGaspSuitVitals V;
		V.OxygenKg = OxygenPercent / 100.0 * GaspVitalsTuning::SuitOxygenCapacity;
		V.SuitTemperature = 273.15 + Celsius;
		V.WaterLitres = WaterPercent / 100.0 * GaspVitalsTuning::WaterReserve;
		V.BatteryJoules = BatteryPercent / 100.0 * GaspVitalsTuning::BatteryCapacity;
		FGaspHudReadings R;
		GaspHudReadings::FromVitals(R, V, EGaspActivity::Rest);
		return R;
	}

	FGaspHudReadings SafeReadings()
	{
		FGaspHudReadings R = SuitReadings(80.0, 22.0, 80.0, 80.0);
		GaspHudReadings::FromRigAltitude(R, 7.0);
		R.BurnerOxygenKg = 200.0;
		R.TowStrainPercent = 30.0;
		return R;
	}

	/** One condition's numbers: which value, its threshold, its margin, and which way is bad. */
	struct FThresholdCase
	{
		EGaspWarning Warning;
		const TCHAR* What;
		double Threshold;
		double Margin;
		bool bBelow;
		TFunction<void(FGaspHudReadings&, double)> Set;
	};

	TArray<FThresholdCase> ThresholdCases()
	{
		namespace T = GaspHudWarningTuning;
		auto Suit = [](int32 Which)
		{
			return [Which](FGaspHudReadings& R, double V)
			{
				double O = 80.0, C = 22.0, W = 80.0, B = 80.0;
				(Which == 0 ? O : Which == 1 ? C : Which == 2 ? W : B) = V;
				const FGaspHudReadings S = SuitReadings(O, C, W, B);
				R.bHasSuit = S.bHasSuit;
				R.OxygenPercent = S.OxygenPercent;
				R.OxygenMinutesLeft = S.OxygenMinutesLeft;
				R.HypoxiaSecondsLeft = S.HypoxiaSecondsLeft;
				R.SuitCelsius = S.SuitCelsius;
				R.WaterPercent = S.WaterPercent;
				R.BatteryPercent = S.BatteryPercent;
			};
		};
		auto Crush = [](FGaspHudReadings& R, double Margin) { GaspHudReadings::FromRigAltitude(R, Gasp::Sim::CrushDepthGameAltitude() + Margin); };
		auto Burner = [](FGaspHudReadings& R, double Kg) { R.BurnerOxygenKg = Kg; };
		auto Tow = [](FGaspHudReadings& R, double Percent) { R.TowStrainPercent = Percent; };
		return {
			{ EGaspWarning::OxygenLow, TEXT("oxygen %"), T::OxygenLowPercent, T::PointsMargin, true, Suit(0) },
			{ EGaspWarning::OxygenVeryLow, TEXT("oxygen %"), T::OxygenVeryLowPercent, T::PointsMargin, true, Suit(0) },
			{ EGaspWarning::OxygenOut, TEXT("oxygen %"), 0.0, T::PointsMargin, true, Suit(0) },
			{ EGaspWarning::Cold, TEXT("warmth C"), T::ColdCelsius, T::PointsMargin, true, Suit(1) },
			{ EGaspWarning::TooCold, TEXT("warmth C"), T::TooColdCelsius, T::PointsMargin, true, Suit(1) },
			{ EGaspWarning::Hot, TEXT("warmth C"), T::HotCelsius, T::PointsMargin, false, Suit(1) },
			{ EGaspWarning::TooHot, TEXT("warmth C"), T::TooHotCelsius, T::PointsMargin, false, Suit(1) },
			{ EGaspWarning::Thirsty, TEXT("water %"), T::WaterLowPercent, T::PointsMargin, true, Suit(2) },
			{ EGaspWarning::WaterOut, TEXT("water %"), 0.0, T::PointsMargin, true, Suit(2) },
			{ EGaspWarning::BatteryLow, TEXT("battery %"), T::BatteryLowPercent, T::PointsMargin, true, Suit(3) },
			{ EGaspWarning::BatteryFlat, TEXT("battery %"), 0.0, T::PointsMargin, true, Suit(3) },
			{ EGaspWarning::CrushNear, TEXT("m above crush depth"), T::CrushNearMetres, T::CrushMarginMetres, true, Crush },
			{ EGaspWarning::CrushClose, TEXT("m above crush depth"), T::CrushCloseMetres, T::CrushMarginMetres, true, Crush },
			{ EGaspWarning::BurnerOxygenLow, TEXT("burner oxygen kg"), T::BurnerOxygenLowKg, T::BurnerOxygenMarginKg, true, Burner },
			{ EGaspWarning::BurnerOxygenOut, TEXT("burner oxygen kg"), T::BurnerOxygenEmptyKg, T::BurnerOxygenMarginKg, true, Burner },
			{ EGaspWarning::TowStrain, TEXT("tow strain %"), T::TowStrainPercent, T::PointsMargin, false, Tow },
			{ EGaspWarning::TowSnapping, TEXT("tow strain %"), T::TowSnappingPercent, T::PointsMargin, false, Tow },
		};
	}

	/** The view the HUD would show for a mode, with every slot at its longest value. */
	FGaspHudView LongestView(EGaspHudMode Mode)
	{
		FGaspHudView V;
		V.Mode = Mode;
		V.Altitude = -2500.0;
		V.Climb = -9.99;
		V.HoldTarget = -2500.0;
		V.bHoldOn = true;
		V.RollDegrees = 10.0;
		V.PitchDegrees = 10.0;
		V.HoldSentence = GaspHudLayout::HoldSentence(true, TEXT("economy"), 10.0);
		for (const TCHAR* Label : { TEXT("Oxygen"), TEXT("Warmth"), TEXT("Water"), TEXT("Battery") })
		{
			FGaspHudVitalRow& R = V.Vitals.AddDefaulted_GetRef();
			R.Label = Label;
			R.bTemperature = FCString::Strcmp(Label, TEXT("Warmth")) == 0;
			R.Celsius = -40.0;
			R.Value = R.bTemperature ? TEXT("−40 °C") : TEXT("100%");
			R.Longest = R.Value;
			R.Fraction = 1.0;
		}
		// F18: the rig's weight and spare lift come first, at their widest.
		V.Systems.Append(GaspHudLayout::WeightRows(99999.0, -99999.0));
		for (const TCHAR* Label : { TEXT("Reactor"), TEXT("Burner"), TEXT("Vent"), TEXT("Ballast"), TEXT("Burner oxygen"), TEXT("Tow line") })
		{
			FGaspHudSystemRow& R = V.Systems.AddDefaulted_GetRef();
			R.Label = Label;
			const bool bBallast = FCString::Strcmp(Label, TEXT("Ballast")) == 0;
			const bool bKg = FCString::Strcmp(Label, TEXT("Burner oxygen")) == 0;
			R.Value = bBallast ? TEXT("Dumping") : bKg ? TEXT("9,999 kg") : TEXT("100%");
			R.Longest = R.Value;
			if (!bBallast)
			{
				R.Fraction = 1.0;
			}
			R.Owner = bBallast || bKg ? FString() : FString(TEXT("auto"));
		}
		// F19: the engine panel at its widest readings (shown only seated).
		V.Engine = GaspHudLayout::EngineView(1.0, -179.0, 99900.0, 99.9, 9999.0, 88.0, 6000.0, false);
		V.Prompt = GaspHudLayout::CanisterPrompt(0.25);
		V.BuildStatus = TEXT("Straight pipe, turned 270°. The railing, cabin or canisters are in the way.");
		V.bBuildBlocked = true;
		return V;
	}

	/** Every warning sentence at its longest numbers. */
	TArray<FString> AllWarningSentences()
	{
		TArray<FString> All;
		FGaspHudReadings R;
		R.OxygenMinutesLeft = 88.0;
		R.HypoxiaSecondsLeft = 10.0;
		R.CrushMargin = GaspHudWarningTuning::CrushNearMetres;
		for (int32 I = 0; I < (int32)EGaspWarning::Count; ++I)
		{
			All.Add(FGaspHudWarnings::SentenceFor((EGaspWarning)I, R));
		}
		return All;
	}

	FGaspShownWarning Shown(EGaspWarning Warning, const FString& Sentence)
	{
		FGaspShownWarning S;
		S.Warning = Warning;
		S.Level = FGaspHudWarnings::LevelOf(Warning);
		S.Sentence = Sentence;
		return S;
	}

	/** Checks a frame against the spec's rules; returns the number of problems. */
	int32 CheckFrame(FAutomationTestBase& Test, const FString& Name, const FGaspHudFrame& Frame)
	{
		int32 Problems = 0;
		auto Fail = [&](const FString& What)
		{
			Test.AddError(FString::Printf(TEXT("%s: %s"), *Name, *What));
			++Problems;
		};
		const float W = Frame.Screen.X, H = Frame.Screen.Y;
		for (const FGaspHudText& T : Frame.Texts)
		{
			const float SlotW = T.Slot.GetSize().X;
			const float Need = FMath::Max(T.Width, T.LongestWidth);
			if (Need > SlotW + 0.01f)
			{
				Fail(FString::Printf(TEXT("'%s' (%s, longest '%s') needs %.1f px but its slot is %.1f"), *T.Id, *T.Str, *T.Longest, Need, SlotW));
			}
			if (T.DrawX < T.Slot.Min.X - 0.01f || T.DrawX + T.Width > T.Slot.Max.X + 0.01f)
			{
				Fail(FString::Printf(TEXT("'%s' is drawn outside its slot"), *T.Id));
			}
			if (!T.bIcon && Frame.Plates.IsValidIndex(T.Plate))
			{
				const FBox2f& P = Frame.Plates[T.Plate].Rect;
				const float L = T.Slot.Min.X - P.Min.X, R = P.Max.X - T.Slot.Max.X, Top = T.Slot.Min.Y - P.Min.Y, Bottom = P.Max.Y - T.Slot.Max.Y;
				if (L < 16.f - 0.01f || R < 16.f - 0.01f || Top < 10.f - 0.01f || Bottom < 10.f - 0.01f)
				{
					Fail(FString::Printf(TEXT("'%s' is %.1f / %.1f / %.1f / %.1f px from its plate's left, right, top and bottom (16, 16, 10, 10 at least)"), *T.Id, L, R, Top, Bottom));
				}
			}
			for (const FGaspHudText& U : Frame.Texts)
			{
				if (&U == &T)
				{
					continue;
				}
				const FBox2f& A = T.Slot;
				const FBox2f& B = U.Slot;
				const bool bV = A.Min.Y < B.Max.Y && B.Min.Y < A.Max.Y, bH = A.Min.X < B.Max.X && B.Min.X < A.Max.X;
				float Gap = TNumericLimits<float>::Max();
				if (bV && bH) { Gap = -1.f; }
				else if (bV) { Gap = FMath::Max(B.Min.X - A.Max.X, A.Min.X - B.Max.X); }
				else if (bH) { Gap = FMath::Max(B.Min.Y - A.Max.Y, A.Min.Y - B.Max.Y); }
				if (Gap < 12.f - 0.01f && &T < &U)
				{
					Fail(FString::Printf(TEXT("'%s' and '%s' are %.1f px apart (12 at least)"), *T.Id, *U.Id, Gap));
				}
			}
		}
		for (const FGaspHudPlate& P : Frame.Plates)
		{
			if (P.Rect.Min.X < 16.f - 0.01f || P.Rect.Max.X > W - 16.f + 0.01f || P.Rect.Min.Y < 10.f - 0.01f || P.Rect.Max.Y > H - 10.f + 0.01f)
			{
				Fail(FString::Printf(TEXT("plate '%s' (%.1f, %.1f to %.1f, %.1f) is closer than 16 px to the screen's sides or 10 px to its top or bottom"),
					*P.Id, P.Rect.Min.X, P.Rect.Min.Y, P.Rect.Max.X, P.Rect.Max.Y));
			}
			for (const FGaspHudPlate& Q : Frame.Plates)
			{
				if (&P >= &Q)
				{
					continue;
				}
				const float HG = FMath::Max(Q.Rect.Min.X - P.Rect.Max.X, P.Rect.Min.X - Q.Rect.Max.X);
				const float VG = FMath::Max(Q.Rect.Min.Y - P.Rect.Max.Y, P.Rect.Min.Y - Q.Rect.Max.Y);
				const float Gap = HG < 0.f && VG < 0.f ? -1.f : FMath::Max(HG, VG);
				if (Gap < 8.f - 0.01f)
				{
					Fail(FString::Printf(TEXT("plates '%s' and '%s' are %.1f px apart (8 at least)"), *P.Id, *Q.Id, Gap));
				}
			}
			if (P.Rect.GetSize().X > 640.f + 0.01f && P.Id.StartsWith(TEXT("warning")))
			{
				Fail(FString::Printf(TEXT("warning plate '%s' is %.1f px wide (640 at most)"), *P.Id, P.Rect.GetSize().X));
			}
		}
		return Problems;
	}

	/** Every frame the tests lay out: each mode at its longest, each sentence in its element. */
	TArray<TPair<FString, FGaspHudView>> AllViews()
	{
		TArray<TPair<FString, FGaspHudView>> Views;
		for (const EGaspHudMode Mode : { EGaspHudMode::Walking, EGaspHudMode::Building, EGaspHudMode::Wheel, EGaspHudMode::Seated })
		{
			for (int32 Card = 0; Card < 2; ++Card)
			{
				FGaspHudView V = LongestView(Mode);
				V.bShowControlsCard = Card == 1;
				for (int32 Level = 0; Level < 3; ++Level)
				{
					V.InstrumentLevel = (EGaspHudLevel)Level;
					Views.Add({ FString::Printf(TEXT("mode %d, card %d, instrument %s"), (int32)Mode, Card, LevelName(V.InstrumentLevel)), V });
				}
			}
		}
		// Each warning sentence alone, on foot and seated with the card; then the three longest stacked.
		const TArray<FString> Sentences = AllWarningSentences();
		for (int32 I = 0; I < Sentences.Num(); ++I)
		{
			for (const EGaspHudMode Mode : { EGaspHudMode::Walking, EGaspHudMode::Building, EGaspHudMode::Seated })
			{
				FGaspHudView V = LongestView(Mode);
				V.bShowControlsCard = true;
				V.Warnings = { Shown((EGaspWarning)I, Sentences[I]) };
				Views.Add({ FString::Printf(TEXT("warning '%s', mode %d"), *Sentences[I], (int32)Mode), V });
			}
		}
		TArray<FString> Longest = Sentences;
		Longest.Sort([](const FString& A, const FString& B) { return GaspHudStyle::MeasureWidth(A, 18.f, EWeight::Medium) > GaspHudStyle::MeasureWidth(B, 18.f, EWeight::Medium); });
		for (const EGaspHudMode Mode : { EGaspHudMode::Walking, EGaspHudMode::Seated })
		{
			FGaspHudView V = LongestView(Mode);
			V.bShowControlsCard = true;
			V.Warnings = { Shown(EGaspWarning::OxygenOut, Longest[0]), Shown(EGaspWarning::BatteryLow, Longest[1]), Shown(EGaspWarning::OxygenLow, Longest[2]) };
			Views.Add({ FString::Printf(TEXT("three longest warnings, mode %d"), (int32)Mode), V });
		}
		// Each use prompt, walking and building; F18: every piece's sentence at its longest, with the button and without.
		TArray<FString> Prompts = { GaspHudLayout::CanisterPrompt(0.25), GaspHudLayout::HelmPrompt() };
		Prompts.Append(GaspPieceInfo::LongestSentences());
		for (const FString& Prompt : Prompts)
		{
			for (const EGaspHudMode Mode : { EGaspHudMode::Walking, EGaspHudMode::Building })
			{
				for (const bool bUse : { true, false })
				{
					FGaspHudView V = LongestView(Mode);
					V.Prompt = Prompt;
					V.bPromptUse = bUse;
					Views.Add({ FString::Printf(TEXT("prompt '%s', mode %d, %s"), *Prompt, (int32)Mode, bUse ? TEXT("with the button") : TEXT("alone")), V });
				}
			}
		}
		// Every build status, and the wheel lit on each piece.
		for (const FString& Status : GaspHudLayout::AllBuildStatuses())
		{
			FGaspHudView V = LongestView(EGaspHudMode::Building);
			V.BuildStatus = Status;
			Views.Add({ FString::Printf(TEXT("status '%s'"), *Status), V });
		}
		for (int32 Piece = 0; Piece < GaspBuild::GetPieces().Num(); ++Piece)
		{
			FGaspHudView V = LongestView(EGaspHudMode::Wheel);
			V.WheelLit = Piece;
			V.Prompt.Reset();
			Views.Add({ FString::Printf(TEXT("wheel on %s"), *GaspBuild::GetPieces()[Piece].Label), V });
		}
		// Every hold sentence, and the systems without the tow line.
		for (const FString& Sentence : GaspHudLayout::AllHoldSentences())
		{
			FGaspHudView V = LongestView(EGaspHudMode::Seated);
			V.HoldSentence = Sentence;
			Views.Add({ FString::Printf(TEXT("hold '%s'"), *Sentence), V });
		}
		FGaspHudView NoTow = LongestView(EGaspHudMode::Seated);
		NoTow.Systems.Pop();
		Views.Add({ TEXT("seated without a tow"), NoTow });
		// F19: every engine sentence on both lines, with the card and its caution border; and no engine at all.
		for (const FString& Sentence : GaspHudLayout::AllEngineSentences())
		{
			FGaspHudView V = LongestView(EGaspHudMode::Seated);
			V.bShowControlsCard = true;
			V.Engine.Push = Sentence;
			V.Engine.Supply = Sentence;
			V.Engine.Other = Sentence;
			V.Engine.Level = EGaspHudLevel::Caution;
			Views.Add({ FString::Printf(TEXT("engine '%s'"), *Sentence), V });
		}
		FGaspHudView NoEngine = LongestView(EGaspHudMode::Seated);
		NoEngine.Engine = FGaspHudEngineView();
		Views.Add({ TEXT("seated without an engine"), NoEngine });
		// F16: every frame with the gamepad's glyphs and with the keyboard's.
		TArray<TPair<FString, FGaspHudView>> Both;
		for (const TPair<FString, FGaspHudView>& Item : Views)
		{
			for (const EGaspInputDevice Device : { EGaspInputDevice::Gamepad, EGaspInputDevice::KeyboardMouse })
			{
				FGaspHudView V = Item.Value;
				V.Device = Device;
				Both.Add({ FString::Printf(TEXT("%s, %s"), *Item.Key, GaspInputDevice::Name(Device)), V });
			}
		}
		return Both;
	}
}

// The font-size rule: a font of N pixels is Slate size N x 0.75. Strings measured in Slate's Roboto at that size come
// out at the spec's measured widths (Chrome, the same font files), within 1.5% or 2.5 px: Slate places each glyph on a
// whole pixel, which moves short strings by a pixel or two.
IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspHudFontRuleTest, "Gasp.Play.Hud.FontSizeRule", GaspPlayTest::PlayTestFlags)

bool FGaspHudFontRuleTest::RunTest(const FString& Parameters)
{
	using namespace GaspHudTest;
	const FSpecWidth Cases[] = {
		{ TEXT("Take oxygen from the canister. It has 0.25 kg in it."), 18.f, EWeight::Medium, 398.5f },
		{ TEXT("−2,500 m"), 26.f, EWeight::Bold, 109.8f },
		{ TEXT("Straight pipe, turned 270°. The railing, cabin or canisters are in the way."), 16.f, EWeight::Medium, 506.8f },
		{ TEXT("Altitude"), 14.f, EWeight::Medium, 49.f },
		{ TEXT("Burner oxygen"), 16.f, EWeight::Medium, 102.9f },
		{ TEXT("Straight pipe"), 20.f, EWeight::Bold, 115.4f },
	};
	for (const FSpecWidth& Case : Cases)
	{
		const float W = GaspHudStyle::MeasureWidth(Case.Str, Case.Px, Case.Weight);
		AddInfo(FString::Printf(TEXT("'%s' at %.0f px (Slate %.2f): %.2f px, spec %.1f px (%+.2f%%)"), Case.Str, Case.Px,
			GaspHudStyle::FontPx(Case.Px), W, Case.SpecWidth, 100.0 * (W - Case.SpecWidth) / Case.SpecWidth));
		TestTrue(FString::Printf(TEXT("'%s' measures within 1.5%% or 2.5 px of the spec's width"), Case.Str),
			FMath::Abs(W - Case.SpecWidth) <= FMath::Max(2.5f, 0.015f * Case.SpecWidth));
	}
	TestEqual(TEXT("1280 x 800 is UI scale 1.0"), GaspHudStyle::UIScaleFor(FIntPoint(1280, 800)), 1.f, 0.001f);
	TestEqual(TEXT("1920 x 1080 is UI scale 1.35"), GaspHudStyle::UIScaleFor(FIntPoint(1920, 1080)), 1.35f, 0.001f);
	TestEqual(TEXT("line boxes: 14 -> 17"), GaspHudStyle::LineHeight(14.f), 17.f);
	TestEqual(TEXT("line boxes: 16 -> 19"), GaspHudStyle::LineHeight(16.f), 19.f);
	TestEqual(TEXT("line boxes: 18 -> 22"), GaspHudStyle::LineHeight(18.f), 22.f);
	TestEqual(TEXT("line boxes: 20 -> 24"), GaspHudStyle::LineHeight(20.f), 24.f);
	TestEqual(TEXT("line boxes: 26 -> 31"), GaspHudStyle::LineHeight(26.f), 31.f);
	return true;
}

// Each warning starts at its threshold and ends only once the value is back past it by the clearing margin.
IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspHudWarningThresholdsTest, "Gasp.Play.Hud.WarningThresholds", GaspPlayTest::PlayTestFlags)

bool FGaspHudWarningThresholdsTest::RunTest(const FString& Parameters)
{
	using namespace GaspHudTest;
	constexpr double Eps = 0.05;
	for (const FThresholdCase& Case : ThresholdCases())
	{
		const double Bad = Case.bBelow ? -1.0 : 1.0;  // the direction that makes it worse
		FGaspHudWarnings Warnings;
		auto At = [&](double Value, double Now)
		{
			FGaspHudReadings R = SafeReadings();
			Case.Set(R, Value);
			Warnings.Update(R, Now);
			return Warnings.IsActive(Case.Warning);
		};
		const FString Name = FString::Printf(TEXT("%s (%s %s %.1f, clears %s %.1f)"), *FGaspHudWarnings::SentenceFor(Case.Warning, SafeReadings()), Case.What,
			Case.bBelow ? TEXT("at or below") : TEXT("at or above"), Case.Threshold, Case.bBelow ? TEXT("at") : TEXT("at"), Case.Threshold - Bad * Case.Margin);
		TestFalse(Name + TEXT(": off just on the safe side"), At(Case.Threshold - Bad * Eps, 0.0));
		TestTrue(Name + TEXT(": on just past the threshold"), At(Case.Threshold + Bad * Eps, 1.0));
		TestTrue(Name + TEXT(": still on back across the threshold, inside the margin"), At(Case.Threshold - Bad * (Case.Margin - Eps), 2.0));
		TestFalse(Name + TEXT(": off once past the margin"), At(Case.Threshold - Bad * (Case.Margin + Eps), 3.0));
		TestFalse(Name + TEXT(": and stays off just on the safe side"), At(Case.Threshold - Bad * Eps, 4.0));
	}

	// The crush-depth bands are F13's (the hull creaks from 400 m, groans in the last 150 m).
	TestEqual(TEXT("crush caution starts where the hull creaks"), GaspHudWarningTuning::CrushNearMetres, Gasp::Sim::HullTuning::CreakBand);
	TestEqual(TEXT("crush danger starts where the hull groans"), GaspHudWarningTuning::CrushCloseMetres, Gasp::Sim::HullTuning::GroanBand);
	// The tow line can break (F10), so "about to snap" stands; strain is tension over its break strength.
	TestTrue(TEXT("F10's line can break"), Gasp::Sim::TowTuning::LineBreakStrength > 0.0);
	{
		Gasp::Sim::FTow Tow;
		FGaspHudReadings R;
		GaspHudReadings::FromTow(R, Tow);
		TestFalse(TEXT("no tow strain with the line stowed"), R.TowStrainPercent.IsSet());
	}
	// Levels the rows and the instrument take.
	{
		FGaspHudWarnings Warnings;
		FGaspHudReadings R = SuitReadings(80.0, 22.0, 80.0, 0.0);
		Warnings.Update(R, 0.0);
		TestTrue(TEXT("a flat battery is a caution sentence"), FGaspHudWarnings::LevelOf(EGaspWarning::BatteryFlat) == EGaspHudLevel::Caution);
		TestTrue(TEXT("but its row goes red"), Warnings.GetLevel(EGaspWarningSubject::Battery) == EGaspHudLevel::Danger);
		GaspHudReadings::FromRigAltitude(R, Gasp::Sim::CrushDepthGameAltitude() + 264.0);
		Warnings.Update(R, 1.0);
		TestTrue(TEXT("264 m above crush depth: the instrument is in caution"), Warnings.GetLevel(EGaspWarningSubject::Crush) == EGaspHudLevel::Caution);
		GaspHudReadings::FromRigAltitude(R, Gasp::Sim::CrushDepthGameAltitude() + 59.0);
		Warnings.Update(R, 2.0);
		TestTrue(TEXT("59 m above: danger"), Warnings.GetLevel(EGaspWarningSubject::Crush) == EGaspHudLevel::Danger);
		TestEqual(TEXT("its sentence"), Warnings.GetShown()[0].Sentence, FString(TEXT("Crush depth is 59 m below you. Climb now.")));
	}
	return true;
}

// Caution sentences show for 6 s from when their condition starts, then hide while the row stays amber; danger stays.
// Danger first, then caution, newest first; three at most; one sentence per subject (the worst).
IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspHudWarningTimingTest, "Gasp.Play.Hud.WarningTiming", GaspPlayTest::PlayTestFlags)

bool FGaspHudWarningTimingTest::RunTest(const FString& Parameters)
{
	using namespace GaspHudTest;
	FGaspHudWarnings Warnings;
	FGaspHudReadings R = SafeReadings();
	R = SuitReadings(80.0, 13.0, 80.0, 80.0);  // cold: caution
	Warnings.Update(R, 10.0);
	TestEqual(TEXT("the cold caution shows"), Warnings.GetShown().Num(), 1);
	Warnings.Update(R, 15.9);
	TestEqual(TEXT("still at 5.9 s"), Warnings.GetShown().Num(), 1);
	Warnings.Update(R, 16.0);
	TestEqual(TEXT("gone at 6 s"), Warnings.GetShown().Num(), 0);
	TestTrue(TEXT("its row stays amber"), Warnings.GetLevel(EGaspWarningSubject::Warmth) == EGaspHudLevel::Caution);
	TestEqual(TEXT("held for a capture, it still shows"), Warnings.GetShown(true).Num(), 1);

	// Danger stays while it holds.
	R = SuitReadings(8.0, 13.0, 80.0, 80.0);
	Warnings.Update(R, 20.0);
	Warnings.Update(R, 100.0);
	TArray<FGaspShownWarning> Shown = Warnings.GetShown();
	TestTrue(TEXT("the oxygen danger stays after 80 s"), Shown.Num() == 1 && Shown[0].Warning == EGaspWarning::OxygenVeryLow);
	TestFalse(TEXT("and the oxygen caution beneath it doesn't speak too"), Shown.ContainsByPredicate([](const FGaspShownWarning& S) { return S.Warning == EGaspWarning::OxygenLow; }));

	// Order: danger first, then caution newest first; three at most.
	FGaspHudWarnings Fresh;
	FGaspHudReadings A = SuitReadings(80.0, 13.0, 80.0, 80.0);
	Fresh.Update(A, 0.0);                       // cold (caution), first
	A = SuitReadings(80.0, 13.0, 15.0, 80.0);
	Fresh.Update(A, 1.0);                       // thirsty (caution), second
	A = SuitReadings(80.0, 13.0, 15.0, 15.0);
	Fresh.Update(A, 2.0);                       // battery low (caution), newest
	A = SuitReadings(8.0, 13.0, 15.0, 15.0);
	Fresh.Update(A, 3.0);                       // oxygen danger (and oxygen low under it)
	Shown = Fresh.GetShown();
	TestEqual(TEXT("three at most"), Shown.Num(), 3);
	if (Shown.Num() == 3)
	{
		TestTrue(TEXT("danger first"), Shown[0].Warning == EGaspWarning::OxygenVeryLow);
		TestTrue(TEXT("then the newest caution"), Shown[1].Warning == EGaspWarning::BatteryLow);
		TestTrue(TEXT("then the next newest"), Shown[2].Warning == EGaspWarning::Thirsty);
	}
	// The countdown and the minutes left.
	FGaspHudReadings Empty = SuitReadings(0.0, 22.0, 80.0, 80.0);
	Empty.HypoxiaSecondsLeft = 7.2;
	TestEqual(TEXT("the black-out countdown rounds up"), FGaspHudWarnings::SentenceFor(EGaspWarning::OxygenOut, Empty),
		FString(TEXT("You’re out of oxygen and will black out in 8 seconds.")));
	const FGaspHudReadings Low = SuitReadings(20.0, 22.0, 80.0, 80.0);
	const double Minutes = 0.2 * GaspVitalsTuning::SuitOxygenCapacity / FGaspSuitVitals::OxygenRate(EGaspActivity::Rest) / 60.0;
	TestEqual(TEXT("minutes left from the resting rate"), FGaspHudWarnings::SentenceFor(EGaspWarning::OxygenLow, Low),
		FString::Printf(TEXT("Your oxygen is low. It will last about %d minutes at this pace."), (int32)FMath::RoundToInt(Minutes)));
	return true;
}

// Every player sentence and the longest value of every slot fit, with 16 px at the sides and 10 px top and bottom of
// its plate and 12 px between texts, at 1280 x 800, from font measurements. Plates keep 16 / 10 px from the screen's
// edges and 8 px from each other.
IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspHudTextFitsTest, "Gasp.Play.Hud.TextFits", GaspPlayTest::PlayTestFlags)

bool FGaspHudTextFitsTest::RunTest(const FString& Parameters)
{
	using namespace GaspHudTest;
	int32 Frames = 0, Texts = 0, Problems = 0;
	for (const TPair<FString, FGaspHudView>& Item : AllViews())
	{
		const FGaspHudFrame Frame = GaspHudLayout::Build(Item.Value);
		Problems += CheckFrame(*this, Item.Key, Frame);
		++Frames;
		Texts += Frame.Texts.Num();
		for (const FGaspHudText& T : Frame.Texts)
		{
			TestTrue(FString::Printf(TEXT("%s: '%s' measures"), *Item.Key, *T.Id), T.Width > 0.f || T.Str.IsEmpty());
		}
	}
	AddInfo(FString::Printf(TEXT("%d frames, %d texts checked, %d problems"), Frames, Texts, Problems));

	// The spec's anchors, measured from the layout.
	const FGaspHudFrame Walk = GaspHudLayout::Build(LongestView(EGaspHudMode::Walking));
	if (const FGaspHudPlate* P = Walk.FindPlate(TEXT("instrument")))
	{
		TestTrue(TEXT("instrument at 507, 10, 266 x 52"), P->Rect == FBox2f(FVector2f(507.f, 10.f), FVector2f(773.f, 62.f)));
	}
	if (const FGaspHudPlate* P = Walk.FindPlate(TEXT("vitals")))
	{
		TestTrue(TEXT("vitals at 16, 658, 296 x 132"), P->Rect == FBox2f(FVector2f(16.f, 658.f), FVector2f(312.f, 790.f)));
	}
	const FGaspHudFrame Helm = GaspHudLayout::Build(LongestView(EGaspHudMode::Seated));
	if (const FGaspHudPlate* P = Helm.FindPlate(TEXT("helm.instrument")))
	{
		TestTrue(TEXT("helm instrument at 350, 10, 580 x 111"), P->Rect == FBox2f(FVector2f(350.f, 10.f), FVector2f(930.f, 121.f)));
	}
	if (const FGaspHudPlate* P = Helm.FindPlate(TEXT("helm.systems")))
	{
		TestTrue(TEXT("eight systems rows (F18: weight and spare lift added) at 868, 534, 396 x 256"), P->Rect == FBox2f(FVector2f(868.f, 534.f), FVector2f(1264.f, 790.f)));
	}
	return true;
}

// Everything centred sits on the screen's centre line: x = 640 at 1280 x 800 (and the middle at 1920 x 1080).
IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspHudCentredTest, "Gasp.Play.Hud.Centred", GaspPlayTest::PlayTestFlags)

bool FGaspHudCentredTest::RunTest(const FString& Parameters)
{
	using namespace GaspHudTest;
	TestEqual(TEXT("1920 x 1080 lays out on a 1422 x 800 design screen"), GaspHudLayout::DesignScreenFor(FIntPoint(1920, 1080)).Y, 800.f, 0.01f);
	int32 Checked = 0;
	for (const FVector2f Screen : { FVector2f(1280.f, 800.f), GaspHudLayout::DesignScreenFor(FIntPoint(1920, 1080)) })
	{
		const float Centre = Screen.X * 0.5f;
		for (const TPair<FString, FGaspHudView>& Item : AllViews())
		{
			const FGaspHudFrame Frame = GaspHudLayout::Build(Item.Value, Screen);
			for (const FGaspHudPlate& P : Frame.Plates)
			{
				if (P.bCentred)
				{
					++Checked;
					if (FMath::Abs(P.Rect.GetCenter().X - Centre) > 0.01f)
					{
						AddError(FString::Printf(TEXT("%.0f wide, %s: '%s' centres on %.2f, not %.2f"), Screen.X, *Item.Key, *P.Id, P.Rect.GetCenter().X, Centre));
					}
				}
			}
			// Text centred in a centred plate, the crosshair and the wheel's guide sit on it too.
			for (const TCHAR* Id : { TEXT("hint.status"), TEXT("helm.card.title"), TEXT("wheel.centre.name"), TEXT("wheel.centre.mass") })
			{
				if (const FGaspHudText* T = Frame.FindText(Id))
				{
					++Checked;
					TestEqual(FString::Printf(TEXT("%.0f wide, %s: '%s' text centres on the line"), Screen.X, *Item.Key, Id), T->DrawX + T->Width * 0.5f, Centre, 0.01f);
				}
			}
			for (const TCHAR* Id : { TEXT("crosshair"), TEXT("wheel.guide"), TEXT("wheel.ring") })
			{
				if (const FGaspHudShape* S = Frame.FindShape(Id))
				{
					++Checked;
					TestEqual(FString::Printf(TEXT("%.0f wide, %s: '%s' centres on the line"), Screen.X, *Item.Key, Id), S->A.X, Centre, 0.01f);
				}
			}
		}
	}
	AddInfo(FString::Printf(TEXT("%d centred things checked"), Checked));
	TestTrue(TEXT("something was checked"), Checked > 100);
	return true;
}

// The attitude glyph's bar and mast stay inside the glyph's 31 px box, and so at least 2 px inside the instrument's plate,
// at every tilt up to and past the 10 degree clamp; pitch still raises the bar where there is room.
IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspHudAttitudeInBoxTest, "Gasp.Play.Hud.AttitudeInBox", GaspPlayTest::PlayTestFlags)

bool FGaspHudAttitudeInBoxTest::RunTest(const FString& Parameters)
{
	using namespace GaspHudTest;
	// The corners of a thick line as the HUD draws it (a quad, no caps).
	auto Corners = [](const FGaspHudShape& S, FBox2f& Into)
	{
		const FVector2f Dir = (S.B - S.A).GetSafeNormal();
		const FVector2f Side(-Dir.Y * S.Thickness * 0.5f, Dir.X * S.Thickness * 0.5f);
		for (const FVector2f& P : { S.A + Side, S.A - Side, S.B + Side, S.B - Side })
		{
			Into += P;
		}
	};
	const double Tilts[] = { 0.0, 8.0, -8.0, 10.0, -10.0, 20.0, -20.0 };
	int32 Checked = 0;
	for (const EGaspHudMode Mode : { EGaspHudMode::Walking, EGaspHudMode::Seated })
	{
		const FString Glyph = Mode == EGaspHudMode::Seated ? TEXT("helm.attitude") : TEXT("instrument.attitude");
		const FString PlateId = Mode == EGaspHudMode::Seated ? TEXT("helm.instrument") : TEXT("instrument");
		for (const double Pitch : Tilts)
		{
			for (const double Roll : Tilts)
			{
				FGaspHudView V = LongestView(Mode);
				V.PitchDegrees = Pitch;
				V.RollDegrees = Roll;
				const FGaspHudFrame F = GaspHudLayout::Build(V);
				const FGaspHudShape* Bar = F.FindShape(Glyph);
				const FGaspHudShape* Mast = F.FindShape(Glyph + TEXT(".mast"));
				const FGaspHudShape* Wing = F.FindShape(Glyph + TEXT(".wingL"));
				const FGaspHudPlate* Plate = F.FindPlate(PlateId);
				if (!Bar || !Mast || !Wing || !Plate)
				{
					AddError(FString::Printf(TEXT("%s missing at pitch %.0f, roll %.0f"), *Glyph, Pitch, Roll));
					continue;
				}
				FBox2f Ink(ForceInit);
				Corners(*Bar, Ink);
				Corners(*Mast, Ink);
				const FBox2f Box(FVector2f(Wing->A.X, Wing->A.Y - 15.5f), FVector2f(Wing->A.X + 64.f, Wing->A.Y + 15.5f));
				const FString At = FString::Printf(TEXT("%s, pitch %.0f, roll %.0f: bar and mast %.2f,%.2f to %.2f,%.2f"), *Glyph, Pitch, Roll, Ink.Min.X, Ink.Min.Y, Ink.Max.X, Ink.Max.Y);
				TestTrue(At + FString::Printf(TEXT(" inside the glyph box %.1f,%.1f to %.1f,%.1f"), Box.Min.X, Box.Min.Y, Box.Max.X, Box.Max.Y),
					Ink.Min.X >= Box.Min.X - 0.01f && Ink.Max.X <= Box.Max.X + 0.01f && Ink.Min.Y >= Box.Min.Y - 0.01f && Ink.Max.Y <= Box.Max.Y + 0.01f);
				const FBox2f& P = Plate->Rect;
				TestTrue(At + TEXT(" at least 2 px inside the plate"),
					Ink.Min.X - P.Min.X >= 2.f && P.Max.X - Ink.Max.X >= 2.f && Ink.Min.Y - P.Min.Y >= 2.f && P.Max.Y - Ink.Max.Y >= 2.f);
				++Checked;
			}
		}
		// Pitch still shows: bow up raises the bar, bow down lowers it.
		auto BarY = [&](double Pitch)
		{
			FGaspHudView V = LongestView(Mode);
			V.PitchDegrees = Pitch;
			V.RollDegrees = 0.0;
			return GaspHudLayout::Build(V).FindShape(Glyph)->A.Y;
		};
		TestTrue(Glyph + TEXT(": 8 degrees bow up raises the bar"), BarY(8.0) < BarY(0.0) - 5.f);
		TestTrue(Glyph + TEXT(": 8 degrees bow down lowers it"), BarY(-8.0) > BarY(0.0) + 5.f);
	}
	AddInfo(FString::Printf(TEXT("%d tilts checked"), Checked));
	return true;
}

// The debug readout (gasp.Vitals.Show 1) keeps at least 12 px clear of every HUD plate, in every mode, and inside the
// screen; at the helm, with the card and three warnings showing, it still shows.
IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspHudDebugReadoutClearTest, "Gasp.Play.Hud.DebugReadoutClear", GaspPlayTest::PlayTestFlags)

bool FGaspHudDebugReadoutClearTest::RunTest(const FString& Parameters)
{
	using namespace GaspHudTest;
	// Text sizes at scale 1: about today's readout on foot (6 suit lines, 3 rig lines), seated (with the helm's 4), and
	// larger than any of them.
	const FVector2f Sizes[] = { FVector2f(400.f, 120.f), FVector2f(700.f, 150.f), FVector2f(760.f, 230.f), FVector2f(1400.f, 600.f) };
	int32 NumShown = 0, NumHidden = 0;
	for (const TPair<FString, FGaspHudView>& Item : AllViews())
	{
		const FGaspHudFrame F = GaspHudLayout::Build(Item.Value);
		for (const FVector2f& Size : Sizes)
		{
			const bool bWheel = Item.Value.Mode == EGaspHudMode::Wheel;
			const GaspHudLayout::FDebugReadoutPlacement Place = GaspHudLayout::PlaceDebugReadout(F, Size, bWheel);
			if (bWheel)
			{
				TestFalse(Item.Key + TEXT(": hidden while the wheel is open"), Place.bShown);
			}
			if (!Place.bShown)
			{
				++NumHidden;
				continue;
			}
			++NumShown;
			const FBox2f& R = Place.Rect;
			const FString On = FString::Printf(TEXT("%s, %.0f x %.0f text: readout %.1f,%.1f to %.1f,%.1f at scale %.2f"), *Item.Key, Size.X, Size.Y, R.Min.X, R.Min.Y, R.Max.X, R.Max.Y, Place.TextScale);
			TestTrue(On + TEXT(" inside the screen (16 / 10 px)"), R.Min.X >= 16.f - 0.01f && R.Min.Y >= 10.f - 0.01f && R.Max.X <= F.Screen.X - 16.f + 0.01f && R.Max.Y <= F.Screen.Y - 10.f + 0.01f);
			TestTrue(On + TEXT(" holds its text"), FMath::IsNearlyEqual(R.GetSize().X, Size.X * Place.TextScale + 16.f, 0.01f) && FMath::IsNearlyEqual(R.GetSize().Y, Size.Y * Place.TextScale + 16.f, 0.01f));
			TestTrue(On + TEXT(" at least half size"), Place.TextScale >= 0.5f);
			for (const FGaspHudPlate& P : F.Plates)
			{
				const float HG = FMath::Max(P.Rect.Min.X - R.Max.X, R.Min.X - P.Rect.Max.X);
				const float VG = FMath::Max(P.Rect.Min.Y - R.Max.Y, R.Min.Y - P.Rect.Max.Y);
				const float Gap = HG < 0.f && VG < 0.f ? -1.f : FMath::Max(HG, VG);
				if (Gap < 12.f - 0.01f)
				{
					AddError(FString::Printf(TEXT("%s is %.1f px from plate '%s' (12 at least)"), *On, Gap, *P.Id));
				}
			}
		}
	}
	AddInfo(FString::Printf(TEXT("%d placements shown and checked, %d hidden"), NumShown, NumHidden));

	// At the helm with the card and three warnings, today's size of readout still shows, below them. F19: on a rig
	// without an engine; with one, the engine panel takes the bottom centre and the readout shrinks or hides (never
	// overlapping anything, checked above).
	FGaspHudView Helm = LongestView(EGaspHudMode::Seated);
	Helm.Engine = FGaspHudEngineView();
	Helm.bShowControlsCard = true;
	Helm.Warnings = { Shown(EGaspWarning::CrushClose, TEXT("Crush depth is 59 m below you. Climb now.")),
		Shown(EGaspWarning::TowStrain, TEXT("The tow line is under heavy strain.")), Shown(EGaspWarning::BurnerOxygenLow, TEXT("The burner’s oxygen is running low.")) };
	const FGaspHudFrame HF = GaspHudLayout::Build(Helm);
	const GaspHudLayout::FDebugReadoutPlacement HP = GaspHudLayout::PlaceDebugReadout(HF, FVector2f(760.f, 230.f), false);
	TestTrue(TEXT("seated with the card and three warnings: the readout shows"), HP.bShown);
	if (const FGaspHudPlate* W3 = HF.FindPlate(TEXT("warning.3")))
	{
		TestTrue(TEXT("below the warnings"), HP.Rect.Min.Y >= W3->Rect.Max.Y + 12.f - 0.01f);
	}
	// A small readout on foot keeps its top-left place.
	FGaspHudView Walk = LongestView(EGaspHudMode::Walking);
	const GaspHudLayout::FDebugReadoutPlacement WP = GaspHudLayout::PlaceDebugReadout(GaspHudLayout::Build(Walk), FVector2f(400.f, 120.f), false);
	TestTrue(TEXT("a small readout on foot stays top left at 16, 10"), WP.bShown && WP.Rect.Min == FVector2f(16.f, 10.f) && WP.TextScale == 1.f);
	return true;
}

// The helm's controls card shows for 10 s after sitting down at a real helm, and while View is held; on foot, the on-foot
// card shows only while View is held (F17).
IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspHudControlsCardTest, "Gasp.Play.Hud.ControlsCard", GaspPlayTest::PlayTestFlags)

bool FGaspHudControlsCardTest::RunTest(const FString& Parameters)
{
	GaspPlayTest::FPlayWorld World;
	AGaspRig* Rig = World.SpawnSimRig();
	AGaspPlayerCharacter* Player = World.SpawnPlayer(Rig, FVector(-400.f, 0.f, 0.f), 0.f);
	World.Tick();
	UGaspHelmComponent* Helm = Player ? Player->GetHelm() : nullptr;
	if (!TestNotNull(TEXT("player with a helm component"), Helm) || !TestNotNull(TEXT("rig with a helm"), Rig->GetHelm()))
	{
		return false;
	}
	FGaspHudControlsCard Card;
	auto Frame = [&](double Now) { return Card.Update(Helm->IsSeated(), Player->IsShowControlsHeld(), Now); };

	TestFalse(TEXT("not shown on foot"), Frame(0.0));
	Player->SetShowControlsHeld(true);
	TestTrue(TEXT("on foot, shown while View is held (F17)"), Frame(0.5));
	TestTrue(TEXT("on foot, still shown 20 s later while held"), Frame(20.5));
	Player->SetShowControlsHeld(false);
	TestFalse(TEXT("on foot, gone when View is let go"), Frame(21.0));

	TestTrue(TEXT("sits at the helm"), Helm->Sit(Rig->GetHelm()));
	TestTrue(TEXT("shown on sitting down"), Frame(1.0));
	TestTrue(TEXT("shown 9.9 s later"), Frame(10.9));
	TestFalse(TEXT("gone 10 s after sitting"), Frame(11.0));
	Player->SetShowControlsHeld(true);
	TestTrue(TEXT("back while View is held"), Frame(30.0));
	TestTrue(TEXT("for as long as it is held"), Frame(60.0));
	Player->SetShowControlsHeld(false);
	TestFalse(TEXT("gone when View is let go"), Frame(60.1));

	Helm->Stand();
	TestFalse(TEXT("gone on standing"), Frame(61.0));
	TestTrue(TEXT("sits again"), Helm->Sit(Rig->GetHelm()));
	TestTrue(TEXT("shown again for 10 s"), Frame(70.0));
	TestTrue(TEXT("at 9.9 s"), Frame(79.9));
	TestFalse(TEXT("gone at 10 s"), Frame(80.0));

	// The layout puts it 8 px under the helm instrument, and the warnings under it.
	FGaspHudView V;
	V.Mode = EGaspHudMode::Seated;
	V.bShowControlsCard = true;
	V.HoldSentence = GaspHudLayout::HoldSentence(false, TEXT("normal"), 0.0);
	FGaspShownWarning Wn;
	Wn.Level = EGaspHudLevel::Danger;
	Wn.Sentence = TEXT("Crush depth is 59 m below you. Climb now.");
	V.Warnings = { Wn };
	const FGaspHudFrame F = GaspHudLayout::Build(V);
	const FGaspHudPlate* Instrument = F.FindPlate(TEXT("helm.instrument"));
	const FGaspHudPlate* CardPlate = F.FindPlate(TEXT("helm.card"));
	const FGaspHudPlate* Warning = F.FindPlate(TEXT("warning.1"));
	if (TestNotNull(TEXT("card laid out"), CardPlate) && Instrument && Warning)
	{
		TestEqual(TEXT("card 8 px under the instrument (y 129)"), CardPlate->Rect.Min.Y, Instrument->Rect.Max.Y + 8.f, 0.01f);
		TestEqual(TEXT("card 191 tall (a title and four rows)"), CardPlate->Rect.GetSize().Y, 191.f, 0.01f);
		TestEqual(TEXT("warnings 8 px under the card"), Warning->Rect.Min.Y, CardPlate->Rect.Max.Y + 8.f, 0.01f);
	}
	V.bShowControlsCard = false;
	TestNull(TEXT("no card when it isn't showing"), GaspHudLayout::Build(V).FindPlate(TEXT("helm.card")));
	Helm->Stand();
	return true;
}

// The HUD hears the end of the run through UGaspRunSubsystem::OnRunEnded and hides; a death (OnPlayerDied) clears the
// warnings, since the player comes back with full vitals.
IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspHudHidesOnRunEndTest, "Gasp.Play.Hud.HidesOnRunEnd", GaspPlayTest::PlayTestFlags)

bool FGaspHudHidesOnRunEndTest::RunTest(const FString& Parameters)
{
	using namespace GaspHudTest;
	GaspPlayTest::FPlayWorld World;
	UGaspRunSubsystem* Run = UGaspRunSubsystem::Get(World.World);
	if (!TestNotNull(TEXT("the run subsystem"), Run))
	{
		return false;
	}
	AGaspPlayHUD* Hud = World.World->SpawnActor<AGaspPlayHUD>();
	if (!TestNotNull(TEXT("a HUD"), Hud))
	{
		return false;
	}
	World.Tick();
	TestFalse(TEXT("shown while the run goes on"), Hud->IsHiddenForRunEnd());

	// A death clears the warnings.
	Hud->GetMutableWarnings().Update(SuitReadings(5.0, 22.0, 80.0, 80.0), 0.0);
	TestTrue(TEXT("an oxygen danger before the death"), Hud->GetWarnings().IsActive(EGaspWarning::OxygenVeryLow));
	Run->ReportPlayerDied(nullptr, EGaspDeathCause::Hypoxia);
	TestFalse(TEXT("cleared by the death"), Hud->GetWarnings().IsActive(EGaspWarning::OxygenVeryLow));
	TestEqual(TEXT("nothing to show after it"), Hud->GetWarnings().GetShown().Num(), 0);

	Run->EndRun(EGaspRunEndReason::RigLost);
	TestTrue(TEXT("hidden once the run ends"), Hud->IsHiddenForRunEnd());
	return true;
}

// F16: the prompts, the build legend and the helm card show the keys of the device used last, and switch with it. The
// card, the prompt and the hint keep their size across the switch (sized for the wider device), the card has the tow
// row, and with the keyboard's labels the helm frame at 1280 x 800 keeps the spec's clearances (16 px sides, 10 px top
// and bottom, 12 px between texts), with the card and three warnings showing.
IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspHudKeyLabelsTest, "Gasp.Play.Hud.KeyLabels", GaspPlayTest::PlayTestFlags)

bool FGaspHudKeyLabelsTest::RunTest(const FString& Parameters)
{
	using namespace GaspHudTest;
	using D = EGaspInputDevice;
	auto Letters = [](const FGaspHudFrame& F, const FString& Prefix)
	{
		TArray<FString> Out;
		for (const FGaspHudText& T : F.Texts)
		{
			if (T.bIcon && T.Id.StartsWith(Prefix))
			{
				Out.Add(T.Str);
			}
		}
		return Out;
	};
	auto Labels = [](const FGaspHudFrame& F, const FString& Prefix)
	{
		TArray<FString> Out;
		for (const FGaspHudText& T : F.Texts)
		{
			if (!T.bIcon && T.Id.StartsWith(Prefix))
			{
				Out.Add(T.Str);
			}
		}
		return Out;
	};

	// The prompt follows the device the game says was used last, through the HUD's own reading of the game.
	const D SavedLast = GaspInputDevice::GetLastUsed();
	const TOptional<D> SavedPin = GaspInputDevice::GetPinned();
	GaspInputDevice::SetPinned(TOptional<D>());
	{
		GaspPlayTest::FPlayWorld World;
		AGaspPlayHUD* Hud = World.World->SpawnActor<AGaspPlayHUD>();
		if (TestNotNull(TEXT("a HUD"), Hud))
		{
			for (const TPair<FKey, D>& Press : { TPair<FKey, D>(EKeys::E, D::KeyboardMouse), TPair<FKey, D>(EKeys::Gamepad_FaceButton_Left, D::Gamepad),
				TPair<FKey, D>(EKeys::LeftMouseButton, D::KeyboardMouse), TPair<FKey, D>(EKeys::Gamepad_LeftY, D::Gamepad) })
			{
				GaspInputDevice::NoteKey(Press.Key, 0.8f);
				FGaspHudView V = Hud->BuildView(0.0);
				TestTrue(FString::Printf(TEXT("after %s the HUD reads %s"), *Press.Key.ToString(), GaspInputDevice::Name(Press.Value)), V.Device == Press.Value);
				V.Mode = EGaspHudMode::Walking;
				V.Prompt = GaspHudLayout::CanisterPrompt(0.25);
				const FGaspHudFrame F = GaspHudLayout::Build(V);
				const TArray<FString> PromptKeys = Letters(F, TEXT("prompt."));
				TestEqual(FString::Printf(TEXT("after %s the prompt shows %s"), *Press.Key.ToString(), Press.Value == D::Gamepad ? TEXT("X") : TEXT("E")),
					PromptKeys.Num() == 1 ? PromptKeys[0] : FString(), FString(Press.Value == D::Gamepad ? TEXT("X") : TEXT("E")));
			}
		}
	}
	GaspInputDevice::SetLastUsed(SavedLast);
	GaspInputDevice::SetPinned(SavedPin);

	// Same sizes either way.
	auto PlateOf = [](const FGaspHudView& V, D Device, const TCHAR* Id)
	{
		FGaspHudView W = V;
		W.Device = Device;
		const FGaspHudPlate* P = GaspHudLayout::Build(W).FindPlate(Id);
		return P ? P->Rect : FBox2f(ForceInit);
	};
	FGaspHudView Seated = LongestView(EGaspHudMode::Seated);
	Seated.bShowControlsCard = true;
	const FGaspHudView Building = LongestView(EGaspHudMode::Building);
	TestTrue(TEXT("the card is the same size on both devices"), PlateOf(Seated, D::Gamepad, TEXT("helm.card")) == PlateOf(Seated, D::KeyboardMouse, TEXT("helm.card")));
	TestTrue(TEXT("the prompt is the same size on both devices"), PlateOf(Building, D::Gamepad, TEXT("prompt")) == PlateOf(Building, D::KeyboardMouse, TEXT("prompt")));
	TestTrue(TEXT("the build hint is the same size on both devices"), PlateOf(Building, D::Gamepad, TEXT("hint")) == PlateOf(Building, D::KeyboardMouse, TEXT("hint")));

	// The card's rows: the tow row on both, the right keys on each.
	for (const D Device : { D::Gamepad, D::KeyboardMouse })
	{
		FGaspHudView V = Seated;
		V.Device = Device;
		const FGaspHudFrame F = GaspHudLayout::Build(V);
		TestEqual(FString::Printf(TEXT("%s: the tow row"), GaspInputDevice::Name(Device)), FString::Join(Labels(F, TEXT("helm.card.row4.")), TEXT(", ")), FString(TEXT("Grapple, Reel in, Cut the line")));
		const FString Keys = FString::Join(Letters(F, TEXT("helm.card.row")), TEXT(" "));
		const FString Want = Device == D::Gamepad ? TEXT("RT LT LB Y X L R RB L3 L B A") : TEXT("R F Space V B H M W S T G A D E X");
		TestEqual(FString::Printf(TEXT("%s: the card's key letters"), GaspInputDevice::Name(Device)), Keys, Want);
		const FGaspHudText* Title = F.FindText(TEXT("helm.card.title"));
		TestTrue(FString::Printf(TEXT("%s: the title names the right key"), GaspInputDevice::Name(Device)),
			Title && Title->Str.Contains(Device == D::Gamepad ? TEXT("Hold View") : TEXT("Hold Tab")));
		const FGaspHudPlate* Card = F.FindPlate(TEXT("helm.card"));
		if (Card)
		{
			// The widest row on each device and how much room it leaves.
			float Widest = 0.f;
			for (int32 Row = 1; Row <= 4; ++Row)
			{
				float L = TNumericLimits<float>::Max(), R = -TNumericLimits<float>::Max();
				for (const FGaspHudText& T : F.Texts)
				{
					if (T.Id.StartsWith(FString::Printf(TEXT("helm.card.row%d."), Row)))
					{
						L = FMath::Min(L, T.Slot.Min.X);
						R = FMath::Max(R, T.Slot.Max.X);
					}
				}
				Widest = FMath::Max(Widest, R - Card->Rect.Min.X);
			}
			AddInfo(FString::Printf(TEXT("%s: card %.0f x %.0f at x %.0f, %.0f px from the screen's sides; its widest row ends %.0f px from the card's right edge"),
				GaspInputDevice::Name(Device), Card->Rect.GetSize().X, Card->Rect.GetSize().Y, Card->Rect.Min.X, Card->Rect.Min.X, Card->Rect.GetSize().X - Widest));
		}
	}

	// At 1280 x 800 with the keyboard's labels, the card and the three longest warnings: the spec's clearances hold.
	TArray<FString> Sentences = AllWarningSentences();
	Sentences.Sort([](const FString& A, const FString& B) { return GaspHudStyle::MeasureWidth(A, 18.f, EWeight::Medium) > GaspHudStyle::MeasureWidth(B, 18.f, EWeight::Medium); });
	FGaspHudView Worst = Seated;
	Worst.Device = D::KeyboardMouse;
	Worst.InstrumentLevel = EGaspHudLevel::Danger;
	Worst.Warnings = { Shown(EGaspWarning::OxygenOut, Sentences[0]), Shown(EGaspWarning::BatteryLow, Sentences[1]), Shown(EGaspWarning::OxygenLow, Sentences[2]) };
	const FGaspHudFrame WF = GaspHudLayout::Build(Worst, FVector2f(1280.f, 800.f));
	TestEqual(TEXT("keyboard labels, card and three warnings at 1280 x 800: no clearance problems"), CheckFrame(*this, TEXT("keyboard worst case"), WF), 0);

	// The end screen names Enter on the keyboard and A on the gamepad.
	TestEqual(TEXT("end screen, keyboard"), GaspEndScreen::GetLines(EGaspRunEndReason::RigLost, D::KeyboardMouse).Last().Text, FString(TEXT("Press Enter to start again.")));
	TestEqual(TEXT("end screen, gamepad"), GaspEndScreen::GetLines(EGaspRunEndReason::RigLost, D::Gamepad).Last().Text, FString(TEXT("Press A to start again.")));
	return true;
}

// F17: holding View (Tab or F1) on foot shows a card of every on-foot action, in the keys of the device used last. It is
// the same size on both devices, centred on the screen's centre line under the instrument, with the warnings under it,
// never over the open wheel, and at 1280 x 800 every frame it can be in keeps the spec's clearances (16 px sides, 10 px
// top and bottom, 12 px between texts) with either device's labels.
IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspHudFootCardTest, "Gasp.Play.Hud.FootCard", GaspPlayTest::PlayTestFlags)

bool FGaspHudFootCardTest::RunTest(const FString& Parameters)
{
	using namespace GaspHudTest;
	using D = EGaspInputDevice;
	const FVector2f Deck(1280.f, 800.f);
	auto Collect = [](const FGaspHudFrame& F, const FString& Prefix, bool bIcons)
	{
		TArray<FString> Out;
		for (const FGaspHudText& T : F.Texts)
		{
			if (T.bIcon == bIcons && T.Id.StartsWith(Prefix))
			{
				Out.Add(T.Str);
			}
		}
		return FString::Join(Out, bIcons ? TEXT(" ") : TEXT(", "));
	};

	FGaspHudView Walk = LongestView(EGaspHudMode::Walking);
	Walk.bShowControlsCard = true;
	TMap<D, FBox2f> CardRects;
	for (const D Device : { D::Gamepad, D::KeyboardMouse })
	{
		const FString Name = GaspInputDevice::Name(Device);
		FGaspHudView V = Walk;
		V.Device = Device;
		const FGaspHudFrame F = GaspHudLayout::Build(V, Deck);
		const FGaspHudPlate* Card = F.FindPlate(TEXT("foot.card"));
		const FGaspHudPlate* Instrument = F.FindPlate(TEXT("instrument"));
		TestNull(FString::Printf(TEXT("%s: no helm card on foot"), *Name), F.FindPlate(TEXT("helm.card")));
		if (!TestNotNull(FString::Printf(TEXT("%s: the on-foot card shows"), *Name), Card) || !Instrument)
		{
			continue;
		}
		CardRects.Add(Device, Card->Rect);

		// Every on-foot action, by row.
		TestEqual(Name + TEXT(": row 1"), Collect(F, TEXT("foot.card.row1."), false), FString(TEXT("Move, Look, Jump, Crouch")));
		TestEqual(Name + TEXT(": row 2"), Collect(F, TEXT("foot.card.row2."), false),
			FString(Device == D::Gamepad ? TEXT("Use, Build wheel") : TEXT("Use, Build wheel, Pick a piece")));
		TestEqual(Name + TEXT(": row 3"), Collect(F, TEXT("foot.card.row3."), false), FString(TEXT("Place, Remove, Turn, Put the tool away")));
		TestEqual(Name + TEXT(": the keys"), Collect(F, TEXT("foot.card.row"), true),
			FString(Device == D::Gamepad ? TEXT("L R A B X Y RT LT LB RB") : TEXT("W A S D Space C E Q 1–0 Z X G")));
		const FGaspHudText* Title = F.FindText(TEXT("foot.card.title"));
		TestTrue(Name + TEXT(": the title names the key that holds it"), Title && Title->Str.Contains(Device == D::Gamepad ? TEXT("hold View.") : TEXT("hold Tab.")));

		// Centred on the screen's middle line, 8 px under the instrument, the warnings 8 px under it.
		TestEqual(Name + TEXT(": centred on x = 640"), (Card->Rect.Min.X + Card->Rect.Max.X) * 0.5f, 640.f, 0.01f);
		TestTrue(Name + TEXT(": marked centred"), Card->bCentred);
		if (Title)
		{
			TestEqual(Name + TEXT(": its title is centred too"), Title->DrawX + Title->Width * 0.5f, 640.f, 0.51f);
		}
		TestEqual(Name + TEXT(": 8 px under the instrument"), Card->Rect.Min.Y, Instrument->Rect.Max.Y + 8.f, 0.01f);
		if (const FGaspHudPlate* Warning = F.FindPlate(TEXT("warning.1")))
		{
			TestEqual(Name + TEXT(": warnings 8 px under the card"), Warning->Rect.Min.Y, Card->Rect.Max.Y + 8.f, 0.01f);
		}

		// The widest row's room, for the report.
		float Widest = 0.f;
		for (const FGaspHudText& T : F.Texts)
		{
			if (T.Id.StartsWith(TEXT("foot.card.row")))
			{
				Widest = FMath::Max(Widest, T.Slot.Max.X);
			}
		}
		AddInfo(FString::Printf(TEXT("%s: on-foot card %.0f x %.0f at (%.0f, %.0f); its widest row ends %.0f px from the card's right edge"),
			*Name, Card->Rect.GetSize().X, Card->Rect.GetSize().Y, Card->Rect.Min.X, Card->Rect.Min.Y, Card->Rect.Max.X - Widest));
	}
	if (CardRects.Num() == 2)
	{
		TestTrue(TEXT("the same size and place on both devices"), CardRects[D::Gamepad] == CardRects[D::KeyboardMouse]);
	}

	// Never over the open wheel.
	FGaspHudView Wheel = LongestView(EGaspHudMode::Wheel);
	Wheel.bShowControlsCard = true;
	TestNull(TEXT("not over the open build wheel"), GaspHudLayout::Build(Wheel, Deck).FindPlate(TEXT("foot.card")));

	// Every frame it can be in, at 1280 x 800, on both devices: walking and building with a prompt, with no rig (no
	// instrument), and with the three longest warnings under it, at every instrument level.
	TArray<FString> Sentences = AllWarningSentences();
	Sentences.Sort([](const FString& A, const FString& B) { return GaspHudStyle::MeasureWidth(A, 18.f, EWeight::Medium) > GaspHudStyle::MeasureWidth(B, 18.f, EWeight::Medium); });
	int32 Frames = 0, Problems = 0;
	for (const D Device : { D::Gamepad, D::KeyboardMouse })
	{
		for (const EGaspHudMode Mode : { EGaspHudMode::Walking, EGaspHudMode::Building })
		{
			for (int32 Case = 0; Case < 3; ++Case)
			{
				for (int32 Level = 0; Level < 3; ++Level)
				{
					FGaspHudView V = LongestView(Mode);
					V.Device = Device;
					V.bShowControlsCard = true;
					V.InstrumentLevel = (EGaspHudLevel)Level;
					V.bHasRig = Case != 1;
					if (Case == 2)
					{
						V.Warnings = { Shown(EGaspWarning::OxygenOut, Sentences[0]), Shown(EGaspWarning::BatteryLow, Sentences[1]), Shown(EGaspWarning::OxygenLow, Sentences[2]) };
					}
					const FGaspHudFrame F = GaspHudLayout::Build(V, Deck);
					const FString What = FString::Printf(TEXT("%s, mode %d, case %d, level %d"), GaspInputDevice::Name(Device), (int32)Mode, Case, Level);
					TestNotNull(What + TEXT(": card shown"), F.FindPlate(TEXT("foot.card")));
					Problems += CheckFrame(*this, What, F);
					++Frames;
				}
			}
		}
	}
	TestEqual(TEXT("no clearance problems in any frame with the on-foot card"), Problems, 0);
	AddInfo(FString::Printf(TEXT("%d frames with the on-foot card checked at 1280 x 800, %d problems"), Frames, Problems));
	return true;
}

// F18: the helm shows the rig's weight and its spare lift, read from the simulation. At the float the spare lift is
// nothing; a 380 kg tank put aboard adds 380 kg of weight and takes 380 kg of spare lift at once (before the rig has
// had time to sink); and the rows fit (Gasp.Play.Hud.TextFits draws them at their widest).
IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspHudWeightRowsTest, "Gasp.Play.Hud.WeightRows", GaspPlayTest::PlayTestFlags)

bool FGaspHudWeightRowsTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	FRigSim Sim;
	UGaspRigSimComponent::AddStartingLoad(Sim, GetDefault<AGaspRig>()->O2CanisterSpots);
	Sim.StartFlightAtHeatedFloat();
	Sim.SyncLoads();

	const double Mass = Sim.GetTotalMass();
	const double Spare = AGaspPlayHUD::SpareLiftKg(Sim);
	AddInfo(FString::Printf(TEXT("starter rig at its float: weight %.1f kg, spare lift %+.3f kg"), Mass, Spare));
	TestTrue(TEXT("the starter rig weighs what its loads add up to (about 9,925 kg)"), Mass > 9000.0 && Mass < 11000.0);
	TestNearlyEqual(TEXT("at its float the spare lift is nothing"), Spare, 0.0, 1.0);
	TArray<FGaspHudSystemRow> Rows = AGaspPlayHUD::WeightRowsFor(Sim);
	if (TestEqual(TEXT("two rows"), Rows.Num(), 2))
	{
		TestEqual(TEXT("the first row is the weight"), Rows[0].Label, FString(TEXT("Weight")));
		TestEqual(TEXT("in whole kilograms"), Rows[0].Value, GaspHudLayout::FormatRigKg(Mass));
		TestEqual(TEXT("the second is the spare lift"), Rows[1].Label, FString(TEXT("Spare lift")));
		TestTrue(TEXT("which is fine at the float"), Rows[1].Level == EGaspHudLevel::Ok);
	}

	const double TankKg = 380.0;
	Sim.AddLoad(TankKg, FVector(0.0, 0.0, 1.0));
	Sim.SyncLoads();
	TestNearlyEqual(TEXT("a 380 kg tank adds 380 kg of weight"), Sim.GetTotalMass() - Mass, TankKg, 1e-6);
	TestNearlyEqual(TEXT("and takes 380 kg of spare lift"), AGaspPlayHUD::SpareLiftKg(Sim) - Spare, -TankKg, 1.0);
	Rows = AGaspPlayHUD::WeightRowsFor(Sim);
	if (Rows.Num() == 2)
	{
		AddInfo(FString::Printf(TEXT("with the tank: '%s' and '%s'"), *Rows[0].Value, *Rows[1].Value));
		TestTrue(TEXT("short of lift by more than 100 kg is a caution"), Rows[1].Level == EGaspHudLevel::Caution);
	}

	// The numbers as written: a true minus sign, a plus sign, thousands commas.
	TestEqual(TEXT("weight"), GaspHudLayout::FormatRigKg(9925.4), FString(TEXT("9,925 kg")));
	TestEqual(TEXT("spare lift above"), GaspHudLayout::FormatSpareKg(6.2), FString(TEXT("+6 kg")));
	TestEqual(TEXT("no spare lift has no sign"), GaspHudLayout::FormatSpareKg(0.3), FString(TEXT("0 kg")));
	TestEqual(TEXT("spare lift short"), GaspHudLayout::FormatSpareKg(-1234.0), FString(TEXT("−1,234 kg")));
	return true;
}

#endif
