// The float-test HUD's layout (backlog F12, docs/ux/hud-spec.md): what the HUD shows (FGaspHudView) becomes a list of
// plates, texts and shapes in design pixels (FGaspHudFrame), which AGaspPlayHUD draws and the tests check.
//
// Everything here follows the spec's numbers: positions and sizes at 1280 x 800, Roboto at the spec's pixel sizes,
// plates 16 px from the screen's sides and 10 px from its top and bottom, text 16 px from its plate's sides and 10 px
// from its top and bottom, 12 px between texts, centred plates on the screen's centre line. Widths that follow a
// sentence are measured with the font the HUD draws in (GaspHudStyle::MeasureWidth), so the checks see what is drawn.
//
// The design screen is the real screen divided by the UI scale: 1280 x 800 on a Steam Deck, 1422 x 800 at 1920 x 1080.
// Elements anchor to its edges and centre line as the spec says.

#pragma once

#include "CoreMinimal.h"
#include "Play/UI/GaspHudStyle.h"
#include "Play/UI/GaspHudWarnings.h"
#include "Play/Player/GaspInputDevice.h"

enum class EGaspBuildCheck : uint8;

/** What the player is doing, for what the HUD shows. */
enum class EGaspHudMode : uint8
{
	Walking,
	/** The build tool is out. */
	Building,
	/** The build wheel is open (Y held). */
	Wheel,
	/** Seated at the helm. */
	Seated,
};

/** One row of the vitals panel. */
struct FGaspHudVitalRow
{
	FString Label;
	/** Bar fill, 0-1; for warmth, the temperature in C. */
	double Fraction = 0.0;
	bool bTemperature = false;
	double Celsius = 0.0;
	FString Value;
	/** The longest value the slot must hold. */
	FString Longest;
	EGaspHudLevel Level = EGaspHudLevel::Ok;
};

/** One row of the helm's systems panel. */
struct FGaspHudSystemRow
{
	FString Label;
	/** Bar fill, 0-1; unset for no bar (ballast, or a machine the rig doesn't have). */
	TOptional<double> Fraction;
	FString Value;
	FString Longest;
	/** "auto" (altitude hold drives it), "you" (your hand is on it) or empty. */
	FString Owner;
	EGaspHudLevel Level = EGaspHudLevel::Ok;
};

/** F19: the engine's panel at the helm, bottom centre: four readings and a sentence. */
struct FGaspHudEngineView
{
	/** Only with an engine on the rig. */
	bool bShown = false;
	FString Throttle;
	FString Thrust;
	FString Speed;
	FString Methane;
	/** Three short sentences, one a line (the panel must fit between the vitals and the systems at 1280 x 800): which
	 *  way the engine pushes, which feed runs out first and when, and how long the other would last. */
	FString Push;
	FString Supply;
	FString Other;
	/** Caution when the engine is short of methane or oxygen, or either has under five minutes left. */
	EGaspHudLevel Level = EGaspHudLevel::Ok;
};

/** Everything the HUD shows on one frame, already worked out from the game. */
struct FGaspHudView
{
	EGaspHudMode Mode = EGaspHudMode::Walking;

	/** Whose keys the prompts, the build legend and the helm card show: the device used last (F16). */
	EGaspInputDevice Device = EGaspInputDevice::Gamepad;

	/** Whether there is a rig to show the instrument for. */
	bool bHasRig = true;
	double Altitude = 0.0;     // game m
	double Climb = 0.0;        // game m/s, up positive
	double RollDegrees = 0.0;  // right side down positive
	double PitchDegrees = 0.0; // bow up positive
	/** Crush depth: amber border (caution) or red border (danger). */
	EGaspHudLevel InstrumentLevel = EGaspHudLevel::Ok;

	// Seated
	bool bHoldOn = false;
	double HoldTarget = 0.0;
	FString HoldSentence;
	TArray<FGaspHudSystemRow> Systems;
	/** F19: the engine's panel. */
	FGaspHudEngineView Engine;
	/** The controls card: the helm's while seated, the on-foot one otherwise (F17; never over the open wheel). */
	bool bShowControlsCard = false;

	// On foot: the crosshair turns to a ring and the prompt shows when something usable is under it.
	FString Prompt;
	FString PromptLongest;
	/** F18: false when the prompt only says what something is (a pipe, a tank): no button shows before it. */
	bool bPromptUse = true;

	TArray<FGaspHudVitalRow> Vitals;

	TArray<FGaspShownWarning> Warnings;
	/** Danger's border opacity this frame (pulses 1.0 -> 0.7 -> 1.0 once a second). */
	float DangerPulse = 1.f;

	// Building
	FString BuildStatus;
	bool bBuildBlocked = false;
	/** The wheel's lit piece (index into GaspBuild::GetPieces()). */
	int32 WheelLit = 0;
};

/** A plate: the dark backing behind HUD text. */
struct FGaspHudPlate
{
	FString Id;
	FBox2f Rect = FBox2f(ForceInit);
	FLinearColor Fill = GaspHudStyle::Plate;
	float BorderWidth = 0.f;
	FLinearColor Border = FLinearColor::Transparent;
	/** A caution stripe on the left edge. */
	float StripeWidth = 0.f;
	FLinearColor Stripe = FLinearColor::Transparent;
	/** Centred on the screen's centre line. */
	bool bCentred = false;
};

/** A text in its slot. */
struct FGaspHudText
{
	FString Id;
	FString Str;
	/** The longest string this slot must hold in play. */
	FString Longest;
	float Px = 16.f;
	GaspHudStyle::EWeight Weight = GaspHudStyle::EWeight::Medium;
	FLinearColor Colour = GaspHudStyle::Text;
	/** The slot: the space the text may use (top-left, width, line height). */
	FBox2f Slot = FBox2f(ForceInit);
	/** Where the text is drawn (its left edge) and its measured widths. */
	float DrawX = 0.f;
	float Width = 0.f;
	float LongestWidth = 0.f;
	/** Index of its plate in FGaspHudFrame::Plates, or INDEX_NONE. */
	int32 Plate = INDEX_NONE;
	/** A button glyph's letter: checked for gaps, not for plate padding. */
	bool bIcon = false;
};

/** A shape. */
struct FGaspHudShape
{
	enum class EKind : uint8
	{
		/** A filled rectangle with round corners: A top-left, B size, Radius. */
		RoundRect,
		/** A line: A to B, Thickness. */
		Line,
		/** A filled triangle: A, B, C. */
		Triangle,
		/** A filled ring: centre A, Radius inner, Radius2 outer (inner 0 is a disc). */
		Annulus,
		/** An ellipse's outline: centre A, B radii, Thickness. */
		Ellipse,
	};
	FString Id;
	EKind Kind = EKind::RoundRect;
	FLinearColor Colour = FLinearColor::White;
	FVector2f A = FVector2f::ZeroVector;
	FVector2f B = FVector2f::ZeroVector;
	FVector2f C = FVector2f::ZeroVector;
	float Radius = 0.f;
	float Radius2 = 0.f;
	float Thickness = 1.f;
};

/** Everything to draw, in design pixels, in drawing order. */
struct FGaspHudFrame
{
	FVector2f Screen = FVector2f(GaspHudStyle::DesignWidth, GaspHudStyle::DesignHeight);
	TArray<FGaspHudPlate> Plates;
	TArray<FGaspHudText> Texts;
	TArray<FGaspHudShape> Shapes;

	enum class EOp : uint8 { Plate, Text, Shape };
	struct FOp { EOp Kind; int32 Index; };
	TArray<FOp> Order;

	const FGaspHudPlate* FindPlate(const FString& Id) const { return Plates.FindByPredicate([&Id](const FGaspHudPlate& P) { return P.Id == Id; }); }
	const FGaspHudText* FindText(const FString& Id) const { return Texts.FindByPredicate([&Id](const FGaspHudText& T) { return T.Id == Id; }); }
	const FGaspHudShape* FindShape(const FString& Id) const { return Shapes.FindByPredicate([&Id](const FGaspHudShape& S) { return S.Id == Id; }); }
};

namespace GaspHudLayout
{
	// --- Numbers, as the spec writes them (a true minus sign, a sign on altitudes and climb, thousands commas) -------

	GASP_API FString FormatAltitudeWhole(double Metres);
	GASP_API FString FormatAltitudeTenths(double Metres);
	GASP_API FString FormatClimb(double MetresPerSecond);
	GASP_API FString FormatPercent(double Percent);
	GASP_API FString FormatCelsius(double Celsius);
	GASP_API FString FormatKg(double Kilograms);

	// --- F18: the rig's weight and lift at the helm -------------------------------------------------------------------

	/** A rig's mass, up to 99,999 kg ("9,925 kg"). */
	GASP_API FString FormatRigKg(double Kilograms);
	/** Lift less weight, signed ("+6 kg", "0 kg", "−120 kg"). */
	GASP_API FString FormatSpareKg(double Kilograms);
	/** Spare lift at or below minus this shows as a caution: the rig is short of lift and sinks unless held up. */
	inline constexpr double SpareLiftCautionKg = 100.0;
	/** The helm's weight rows: "Weight" (every load on the rig) and "Spare lift" (what the envelope holds up, less the
	 *  weight and any downward pull such as a tow line, in kg). */
	GASP_API TArray<FGaspHudSystemRow> WeightRows(double MassKg, double SpareLiftKg);

	// --- F19: the engine at the helm ---------------------------------------------------------------------------------

	/** Under this many minutes of propellant left the engine panel shows a caution. */
	inline constexpr double EngineLowMinutes = 5.0;
	/** Which way the engine pushes, said aloud: "straight ahead", "30° to starboard", "straight astern". */
	GASP_API FString EngineHeadingWords(double HeadingDegrees);
	/** A time said aloud: "under a minute", "1 minute", "29 minutes", "3 hours". */
	GASP_API FString EngineDuration(double Minutes);
	/** The engine panel's first line: which way it pushes, or points while off. */
	GASP_API FString EnginePushSentence(double Throttle, double HeadingDegrees);
	/** Its second and third lines (Steve, 2026-11-27): while it runs, which feed runs out first and when ("Oxygen runs
	 *  out first, in 6 minutes."), then how long the other would last; while off, what it burns, then which runs out
	 *  first at full. Minutes are how long each feed lasts at the throttle set (at full while off); zero or less is
	 *  empty. */
	GASP_API void EngineSupplySentences(double Throttle, double MethaneMinutes, double OxygenMinutes, bool bStarved, FString& OutFirst, FString& OutSecond);
	/** Every engine sentence (every line) at its longest, for the fit checks. */
	GASP_API TArray<FString> AllEngineSentences();
	/** The engine panel for a reading of the engine: throttle 0-1, heading (degrees), thrust (N), the rig's speed
	 *  through the air (m/s), methane in its tank (kg), and how long each feed lasts (see EngineSupplySentences). */
	GASP_API FGaspHudEngineView EngineView(double Throttle, double HeadingDegrees, double ThrustNewtons, double SpeedMetresPerSecond,
		double MethaneKg, double MethaneMinutes, double OxygenMinutes, bool bStarved);

	// --- Sentences ----------------------------------------------------------------------------------------------------

	/** The hold sentence at the helm. Mode is the hold mode's name ("normal", "economy"); Off is altitude minus target. */
	GASP_API FString HoldSentence(bool bOn, const TCHAR* Mode, double Off);
	/** Every hold sentence the helm can show (for the fit checks). */
	GASP_API TArray<FString> AllHoldSentences();

	/** The build hint's status: "{Piece}, turned {n}°. {Reason}", or the look-at-the-floor sentence without a ghost. */
	GASP_API FString BuildStatus(int32 PieceIndex, int32 Turns, bool bHasGhost, EGaspBuildCheck Check);
	/** The sentence while the wheel is open, for a device. */
	GASP_API FString WheelHint(EGaspInputDevice Device);
	/** Every status the build hint can show, for every piece and turn (for the fit checks and the hint's width). */
	GASP_API const TArray<FString>& AllBuildStatuses();

	/** The use prompts. */
	GASP_API FString ValvePrompt(bool bOpen);
	GASP_API FString CanisterPrompt(double Kilograms);
	GASP_API FString HelmPrompt();

	/** The helm card's title, naming the key that brings it back on a device. */
	GASP_API FString CardTitle(EGaspInputDevice Device);
	/** The on-foot card's title (F17), naming the key that holds it up on a device. */
	GASP_API FString FootCardTitle(EGaspInputDevice Device);

	// --- Layout -------------------------------------------------------------------------------------------------------

	/** The design screen for a real screen size: the real size over the UI scale. */
	GASP_API FVector2f DesignScreenFor(const FIntPoint& ScreenSize);

	/** Where the debug readout (gasp.Vitals.Show 1) goes on a frame, in design pixels. */
	struct FDebugReadoutPlacement
	{
		bool bShown = false;
		/** Its plate, padding included. */
		FBox2f Rect = FBox2f(ForceInit);
		/** The scale its text is drawn at (1, or smaller to fit). */
		float TextScale = 1.f;
	};

	/** Padding round the readout's text, its clearance from every HUD plate, and the smallest text scale it shrinks to. */
	inline constexpr float DebugReadoutPadding = 8.f;
	inline constexpr float DebugReadoutClearance = 12.f;
	inline constexpr float DebugReadoutMinScale = 0.5f;

	/** Places the debug readout, whose text measures TextSize at scale 1, at least 12 px clear of every plate of the frame:
	 *  top left (16, 10) when it fits there; otherwise under the plates stacked from the top (the instruments, the
	 *  helm's card and the warnings, which may run past the middle), on the left, shrunk if it must be to fit above the panels below. Not shown
	 *  while the build wheel is open, or if it would have to shrink below half size. */
	GASP_API FDebugReadoutPlacement PlaceDebugReadout(const FGaspHudFrame& Frame, const FVector2f& TextSize, bool bWheelOpen);

	/** Lays out a frame on a design screen. */
	GASP_API FGaspHudFrame Build(const FGaspHudView& View, const FVector2f& Screen = FVector2f(GaspHudStyle::DesignWidth, GaspHudStyle::DesignHeight));
}
