// The end screen (backlog F13), greybox: when the run is over, the HUD dims the view and draws one panel centred on the
// screen saying what happened and how to start again.
//
// Layout rules (team rule for all player text): the panel is centred on the screen's centre line (x = 640 at 1280 x
// 800); every line of text is centred in it, at least 16 px clear of the panel's sides and 10 px of its top and bottom
// (the panel pads more than that), and the panel stays at least 16 px from the screen's sides and 10 px from its top
// and bottom. Lines are measured with the font they are drawn in; Layout() works from those sizes, so the test checks
// the same numbers the HUD draws with.

#pragma once

#include "CoreMinimal.h"
#include "Play/Player/GaspInputDevice.h"

class UCanvas;
class UFont;
enum class EGaspRunEndReason : uint8;

/** One line of the end screen. */
struct FGaspEndScreenLine
{
	enum class EStyle : uint8 { Title, Body, Prompt };

	FString Text;
	EStyle Style = EStyle::Body;
};

/** Where everything goes, in screen pixels. */
struct FGaspEndScreenLayout
{
	FBox2D Panel = FBox2D(ForceInit);
	/** Each line's text box (its measured size), in line order. */
	TArray<FBox2D> Lines;
};

namespace GaspEndScreen
{
	/** Panel padding around the text, px: more than the 16 px side and 10 px top/bottom the rule asks. */
	inline constexpr float SidePadding = 32.f;
	inline constexpr float TopBottomPadding = 24.f;
	/** Gap between lines, px, and the extra gap under the title and above the prompt. */
	inline constexpr float LineGap = 8.f;
	inline constexpr float SectionGap = 16.f;

	/** What the screen says, for a reason the run ended. Plain sentences; the title first, the prompt last, which names
	 *  the key or button to press on the device used last (F16). */
	GASP_API TArray<FGaspEndScreenLine> GetLines(EGaspRunEndReason Reason, EGaspInputDevice Device = EGaspInputDevice::Gamepad);

	/** The font a line is drawn in. */
	GASP_API UFont* GetFont(FGaspEndScreenLine::EStyle Style);

	/** The title is drawn this much larger than its font. */
	inline constexpr float TitleScale = 1.5f;

	/** The scale a line is drawn at. */
	GASP_API float GetScale(FGaspEndScreenLine::EStyle Style);

	/** A line's size in its font at its scale, px. */
	GASP_API FVector2D MeasureLine(const FGaspEndScreenLine& Line);

	/** Lays the lines out on a screen of a given size, from their measured sizes. */
	GASP_API FGaspEndScreenLayout Layout(TConstArrayView<FGaspEndScreenLine> Lines, TConstArrayView<FVector2D> Sizes, const FVector2D& Screen);

	/** Draws the end screen on a canvas. */
	GASP_API void Draw(UCanvas& Canvas, EGaspRunEndReason Reason, EGaspInputDevice Device = EGaspInputDevice::Gamepad);
}
