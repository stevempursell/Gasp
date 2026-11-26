// The float-test HUD's look (backlog F12, docs/ux/hud-spec.md): colours, fonts, line boxes and the UI scale.
//
// Every size is in design pixels: a 1280 x 800 screen at UI scale 1.0. The HUD multiplies by the UI scale, which comes
// from the project's UI scale curve (Config/DefaultEngine.ini, [/Script/Engine.UserInterfaceSettings]): a short side of
// 800 px is 1.0, scaled by the short side above that (1080 gives 1.35).
//
// Fonts are the engine's own Roboto (Engine/Content/Slate/Fonts, Apache 2.0), through Slate's default font. Slate takes
// a font size in points at 96 DPI, so a font of N pixels is asked for at N x 0.75 (FontPx).
//
// Danger (Steve, 2026-11-25): a red border on the normal dark plate, with danger-coloured text, not a red plate. The
// border is DangerBorderWidth px of DangerEdge; caution keeps its own amber edge (2 px round the instrument, a 4 px
// stripe on a warning's left), so the two never look alike.

#pragma once

#include "CoreMinimal.h"
#include "Fonts/SlateFontInfo.h"

namespace GaspHudStyle
{
	/** The design screen. */
	inline constexpr float DesignWidth = 1280.f;
	inline constexpr float DesignHeight = 800.f;
	inline constexpr float CentreX = 640.f;

	// --- Colours (hud-spec.md "Colours") ------------------------------------------------------------------------

	/** An sRGB colour from a hex value and an opacity (0-1). */
	inline FLinearColor Hex(uint32 Rgb, float Alpha = 1.f)
	{
		FLinearColor C = FLinearColor(FColor((Rgb >> 16) & 0xFF, (Rgb >> 8) & 0xFF, Rgb & 0xFF));
		C.A = Alpha;
		return C;
	}

	inline const FLinearColor Text = Hex(0xF2EEE4);
	inline const FLinearColor Text2 = Hex(0xB9B3A7);
	inline const FLinearColor Plate = Hex(0x0A0C0F, 0.72f);
	inline const FLinearColor Amber = Hex(0xF5B841);
	inline const FLinearColor DangerText = Hex(0xFF8C7F);
	inline const FLinearColor DangerFill = Hex(0xE5483B);
	inline const FLinearColor Cyan = Hex(0x7FD3EA);
	inline const FLinearColor Track = Hex(0xFFFFFF, 0.18f);
	inline const FLinearColor Dark = Hex(0x15120C);
	inline const FLinearColor GlyphFill = Hex(0x2A2D33);
	inline const FLinearColor GlyphEdge = Hex(0xFFFFFF, 0.55f);
	inline const FLinearColor Divider = Hex(0xF2EEE4, 0.25f);
	inline const FLinearColor ComfortBand = Hex(0xF2EEE4, 0.42f);
	inline const FLinearColor WheelGuide = Hex(0xF2EEE4, 0.22f);
	inline const FLinearColor WheelRing = Hex(0xF2EEE4, 0.30f);
	inline const FLinearColor CrosshairOutline = Hex(0x0A0C0F, 0.60f);

	/** Danger's border: the spec's danger bar fill, solid, round the dark plate. The text inside is DangerText. */
	inline const FLinearColor DangerEdge = DangerFill;
	/** 3 px: wider than caution's 2 px border, so the two differ by more than colour. */
	inline constexpr float DangerBorderWidth = 3.f;
	inline constexpr float CautionBorderWidth = 2.f;
	inline constexpr float CautionStripeWidth = 4.f;

	// --- Shapes ---------------------------------------------------------------------------------------------------

	inline constexpr float PlateRadius = 6.f;
	/** Text keeps this far from a plate's sides and its top and bottom; plates from the screen's edges. */
	inline constexpr float PadSide = 16.f;
	inline constexpr float PadTopBottom = 10.f;
	/** Texts keep this far apart; plates this far apart. */
	inline constexpr float TextGap = 12.f;
	inline constexpr float PlateGap = 8.f;

	// --- Fonts ----------------------------------------------------------------------------------------------------

	enum class EWeight : uint8 { Medium, Bold };

	/** Slate's size for a font of Px pixels: points at 96 DPI. */
	inline constexpr float FontPx(float Px) { return Px * 0.75f; }

	/** The line box for a size, px: ceil(size x 1.172), Roboto's ascent plus descent (14 -> 17, 16 -> 19, 18 -> 22,
	 *  20 -> 24, 26 -> 31). */
	inline float LineHeight(float Px) { return FMath::CeilToFloat(Px * 1.172f - 0.0001f); }

	/** Roboto at a pixel size and weight, from the engine's default font, multiplied by a UI scale. */
	GASP_API FSlateFontInfo Font(float Px, EWeight Weight, float UIScale = 1.f);

	/** A string's width in Roboto at a pixel size, at UI scale 1, from Slate's own font measure (as drawn). */
	GASP_API float MeasureWidth(const FString& Str, float Px, EWeight Weight);

	/** The UI scale for a screen size, from the project's UI scale curve. */
	GASP_API float UIScaleFor(const FIntPoint& ScreenSize);
}
