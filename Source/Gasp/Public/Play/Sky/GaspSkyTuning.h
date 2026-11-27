// Every tunable number of the greybox sky (backlog F11), in one place.
//
// Where the layers sit is not tuned here: it comes from the atmosphere model (F1's cloud bases and crush depth) through
// the world mapping (GaspWorldAltitude.h), so retuning F1 moves the sky. What is tuned here is how the layers look:
// how thick each deck is drawn, how opaque each slice is, the colours, and how the light changes with depth.
//
// Altitudes and offsets are game metres (one game metre stands for 100 real metres). Colours are linear RGB.

#pragma once

#include "CoreMinimal.h"

namespace GaspSkyTuning
{
	/** One translucent slice of a cloud deck: a horizontal plane at an offset above the deck's base. */
	struct FSlice
	{
		double OffsetGameMetres; // above the deck's base (the crush floor's slices: above crush depth)
		float Opacity;           // 0-1 at its thickest; the material's bands thin it in stripes
	};

	// --- Ammonia ice deck (base from FAtmosphereModel::CloudBaseAltitude(NH3), about game +134 m) ------------------
	// Drawn 30 game m (3 km) thick: the dense lower part of the deck. Seen from below it is a pale ceiling.
	inline constexpr FSlice AmmoniaSlices[] = { { 0.0, 0.50f }, { 10.0, 0.45f }, { 30.0, 0.70f } };
	/** Cream-white ammonia ice, lit by the full sun from above. */
	inline const FLinearColor AmmoniaAlbedo(0.95f, 0.84f, 0.60f);

	// --- Water deck (base from FAtmosphereModel::CloudBaseAltitude(H2O), about game -1,560 m) ----------------------
	// Drawn 50 game m (5 km) thick. Deeper, so lit by what light gets through the ammonia deck: greyer and warmer.
	inline constexpr FSlice WaterSlices[] = { { 0.0, 0.60f }, { 20.0, 0.50f }, { 50.0, 0.75f } };
	inline const FLinearColor WaterAlbedo(0.80f, 0.72f, 0.60f);

	// --- The deep, down to crush depth (FAtmosphereModel::CrushDepth(), game -2,500 m) -------------------------------
	// Not a floor you could stand on: a stack of thickening haze slices with a dull, hot glow at the bottom. The lowest
	// slice, at crush depth itself, is nearly opaque so nothing below it shows.
	inline constexpr FSlice DeepSlices[] = { { 0.0, 0.94f }, { 60.0, 0.55f }, { 160.0, 0.35f }, { 320.0, 0.22f } };
	inline const FLinearColor DeepAlbedo(0.36f, 0.20f, 0.13f);
	/** The hot glow at crush depth, added to the lowest slice, in nits. Dull red: about 380 K air, lit by nothing. */
	inline const FLinearColor DeepGlow(0.030f, 0.008f, 0.003f);

	// --- Cloud planes --------------------------------------------------------------------------------------------
	/** Each slice is a square this wide, cm (600 km; the horizontal scale is not compressed), kept centred under the
	 *  camera so its edge is always far out in the fog. */
	inline constexpr double SliceWidthCm = 6.0e7;
	/** Scale of the material's cloud bands, cm of world space: the broad bands repeat every 2 pi times this (about
	 *  1.3 km) and the fine ones about three times as often. They run along world X, east-west. */
	inline constexpr float NoiseScaleCm = 20000.f;
	/** How much the bands thin and darken a slice, 0-1. */
	inline constexpr float NoiseAmount = 0.7f;

	// --- Sun ---------------------------------------------------------------------------------------------------
	/** At 2-3 times Earth's distance, the sun is about 0.2 degrees across: small and sharp. */
	inline constexpr float SunAngleDegrees = 0.2f;
	/** Sunlight above the clouds, lux in Unreal's units. Earth's would be about 10 in the engine's default scale;
	 *  a tenth to a quarter of that, as the brief asks, is 1-2.5, and the eye's adaptation does the rest. */
	inline constexpr float SunLuxAboveClouds = 2.5f;
	/** The sun's elevation and bearing, degrees: low, off the starboard bow, as L_Deck had it. */
	inline constexpr float SunPitchDegrees = -20.f;
	inline constexpr float SunYawDegrees = 35.f;

	/** A cloud slice's brightness: its albedo times the light reaching it (SunLux x transmission / pi), times this. */
	inline constexpr float SliceBrightnessGain = 1.8f;
	/** Light a slice gets from the sky around it, as a fraction of the direct light above the clouds. */
	inline constexpr float SliceAmbientFraction = 0.15f;

	// --- How the light changes with depth --------------------------------------------------------------------------
	// Four keys, each tied to the layout (so they move with F1's tuning). Between keys everything is linear in game
	// altitude; above the first and below the last it holds.
	enum class EKeyAnchor : uint8 { AmmoniaTop, AmmoniaBase, WaterBase, CrushDepth };

	struct FLookKey
	{
		EKeyAnchor Anchor;
		double OffsetGameMetres;     // above the anchor
		float SunTransmission;       // fraction of the sun that gets this far down, 0-1
		FLinearColor SunColour;
		FLinearColor FogColour;      // fog in-scattering colour
		float FogDensity;            // Unreal's exponential height fog density at the camera: 0.001 thins light by
		                             // about half every 7 km of world space
		FLinearColor SkyTint;        // multiplies the sky atmosphere's Rayleigh scattering
		float ExposureBias;          // added to auto exposure, stops: the eye never fully adapts to the dark
	};

	inline const FLookKey LookKeys[] = {
		// High, thin, cold air above the ammonia deck: a pale, cold blue sky and a white sun.
		{ EKeyAnchor::AmmoniaTop,   80.0, 1.00f, FLinearColor(1.00f, 0.97f, 0.92f), FLinearColor(0.50f, 0.60f, 0.78f), 0.0004f, FLinearColor(0.80f, 0.90f, 1.10f),  0.0f },
		// Just under the ammonia deck, where the rig works: the light comes through a cream ceiling.
		{ EKeyAnchor::AmmoniaBase,   0.0, 0.55f, FLinearColor(1.00f, 0.90f, 0.74f), FLinearColor(0.74f, 0.63f, 0.44f), 0.0007f, FLinearColor(0.95f, 0.85f, 0.70f), -0.3f },
		// At the water deck: dim, warm and brown.
		{ EKeyAnchor::WaterBase,     0.0, 0.16f, FLinearColor(1.00f, 0.72f, 0.46f), FLinearColor(0.44f, 0.30f, 0.18f), 0.0020f, FLinearColor(0.90f, 0.60f, 0.40f), -1.0f },
		// Crush depth: almost no sun, dark rust haze.
		{ EKeyAnchor::CrushDepth,    0.0, 0.03f, FLinearColor(1.00f, 0.42f, 0.18f), FLinearColor(0.16f, 0.05f, 0.02f), 0.0050f, FLinearColor(0.60f, 0.25f, 0.12f), -2.8f },
	};

	// --- Sense of motion (F18) --------------------------------------------------------------------------------------
	// Scraps of cloud hang in the air round the rig: still in the air, so climbing or diving streams them past at the
	// rig's own vertical speed. They ride along sideways with the rig (a floating rig drifts with the air it is in), and
	// wrap from one end of their band to the other, so there are always some above and below. Flat, like the decks.
	inline constexpr int32 WispCount = 36;
	/** Horizontal distance from the rig's centre, cm: clear of the 58 m envelope, near enough to see pass. */
	inline constexpr double WispMinRadiusCm = 4000.0;
	inline constexpr double WispMaxRadiusCm = 13000.0;
	/** Half the height of the band they fill, cm, above and below the rig. */
	inline constexpr double WispHalfSpanCm = 6000.0;
	/** Width of a scrap, cm. */
	inline constexpr float WispMinSizeCm = 1600.f;
	inline constexpr float WispMaxSizeCm = 4200.f;
	inline constexpr float WispOpacity = 0.6f;
	/** Their bands are much finer than a deck's, so a scrap shows streaks. */
	inline constexpr float WispNoiseScaleCm = 500.f;
	inline constexpr float WispNoiseAmount = 0.5f;
	/** Soft round edge (the material's EdgeFade), and the camera distance they fade out within (NearFade, cm). */
	inline constexpr float WispEdgeFade = 0.7f;
	inline constexpr float WispNearFadeCm = 1500.f;
	/** A pale, thin haze: whiter than the ammonia deck, lit as the air at the viewer's altitude. */
	inline const FLinearColor WispAlbedo(1.0f, 0.95f, 0.86f);

	// The cloud decks drift: each deck's bands move east-west by the wind at the deck minus the wind where the viewer is
	// (the wind shear: a floating rig moves with its own air, so only the difference shows). The model's winds are in
	// real m/s, and the horizontal scale is real, so the shear is used as it is.

	/** How fast the height fog thickens downwards (Unreal's FogHeightFalloff; about 1/e per kilometre of world space). */
	inline constexpr float FogHeightFalloff = 0.01f;
	/** Most the fog may hide, 0-1: a little of the far decks always shows through. */
	inline constexpr float FogMaxOpacity = 0.96f;
}
