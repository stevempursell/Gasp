// Greybox sky (backlog F11): where the sky's layers sit in the world, and how the light looks at a given altitude.
//
// Plain functions, no UObjects, so they test headless. AGaspSky (GaspSky.h) draws what they return.
//
// The layers come from the atmosphere model: the ammonia and water cloud bases (FAtmosphereModel::CloudBaseAltitude)
// and crush depth (FAtmosphereModel::CrushDepth), in real metres, converted to world Z by GaspWorldAltitude.h.
// MakeSkyLayout takes those three model altitudes as inputs, so the tests can show that moving them moves the sky.

#pragma once

#include "CoreMinimal.h"

/** The three model altitudes the sky is built from, real metres above the 1 bar level. */
struct GASP_API FGaspSkyAnchors
{
	double AmmoniaCloudBase = 0.0;
	double WaterCloudBase = 0.0;
	double CrushDepth = 0.0;

	/** Read from the atmosphere model (F1). */
	static FGaspSkyAnchors FromAtmosphere();
};

/** One horizontal plane of the sky. */
struct GASP_API FGaspSkySlice
{
	double WorldZ = 0.0;   // cm
	float Opacity = 0.f;
};

/** One drawn layer: a cloud deck or the deep. */
struct GASP_API FGaspSkyLayer
{
	FName Name;
	double BaseWorldZ = 0.0;      // cm: the cloud base, or crush depth for the deep
	double BaseGameAltitude = 0.0; // game m
	TArray<FGaspSkySlice> Slices; // bottom to top
	FLinearColor Albedo = FLinearColor::White;
	FLinearColor Glow = FLinearColor::Black;

	double TopWorldZ() const { return Slices.Num() ? Slices.Last().WorldZ : BaseWorldZ; }
};

/** Every layer of the sky, top to bottom: the ammonia deck, the water deck and the deep. */
struct GASP_API FGaspSkyLayout
{
	FGaspSkyAnchors Anchors;
	FGaspSkyLayer Ammonia;
	FGaspSkyLayer Water;
	FGaspSkyLayer Deep;

	TArray<const FGaspSkyLayer*> Layers() const { return { &Ammonia, &Water, &Deep }; }
};

/** How the sky looks from one altitude. */
struct GASP_API FGaspSkyLook
{
	float SunTransmission = 1.f;
	FLinearColor SunColour = FLinearColor::White;
	FLinearColor FogColour = FLinearColor::White;
	float FogDensity = 0.f;
	FLinearColor SkyTint = FLinearColor::White;
	float ExposureBias = 0.f;

	/** Sun illuminance reaching this altitude, lux. */
	float SunLux() const;
};

namespace GaspSky
{
	/** The layout for a set of model altitudes. */
	GASP_API FGaspSkyLayout MakeSkyLayout(const FGaspSkyAnchors& Anchors);

	/** The layout from the atmosphere model as it is tuned now. Built once. */
	GASP_API const FGaspSkyLayout& GetSkyLayout();

	/** The look at a game altitude, for a layout. */
	GASP_API FGaspSkyLook LookAt(const FGaspSkyLayout& Layout, double GameAltitude);

	/** The game altitude of a look key in a layout. */
	GASP_API double KeyGameAltitude(const FGaspSkyLayout& Layout, int32 KeyIndex);

	/** How bright a layer's slices are drawn (emissive, linear), from the light that reaches the layer's top. */
	GASP_API FLinearColor LayerEmissive(const FGaspSkyLayout& Layout, const FGaspSkyLayer& Layer);
}
