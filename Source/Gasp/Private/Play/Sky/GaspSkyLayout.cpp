// Greybox sky (backlog F11). See GaspSkyLayout.h.

#include "Play/Sky/GaspSkyLayout.h"

#include "Play/Sky/GaspSkyTuning.h"
#include "Sim/GaspAtmosphere.h"
#include "Sim/GaspBuoyancyTuning.h"
#include "Sim/GaspWorldAltitude.h"

namespace GaspSkyLayoutPrivate
{
	double GameFromModel(double ModelAltitude)
	{
		return ModelAltitude / Gasp::Sim::BuoyancyTuning::GameToModelAltitudeScale;
	}

	template <int32 N>
	FGaspSkyLayer MakeLayer(FName Name, double BaseModelAltitude, const GaspSkyTuning::FSlice (&Slices)[N], const FLinearColor& Albedo,
		const FLinearColor& Glow)
	{
		FGaspSkyLayer Layer;
		Layer.Name = Name;
		Layer.BaseGameAltitude = GameFromModel(BaseModelAltitude);
		Layer.BaseWorldZ = Gasp::Sim::WorldAltitude::WorldZFromGameAltitude(Layer.BaseGameAltitude);
		Layer.Albedo = Albedo;
		Layer.Glow = Glow;
		for (const GaspSkyTuning::FSlice& Slice : Slices)
		{
			Layer.Slices.Add({ Gasp::Sim::WorldAltitude::WorldZFromGameAltitude(Layer.BaseGameAltitude + Slice.OffsetGameMetres), Slice.Opacity });
		}
		return Layer;
	}
}

FGaspSkyAnchors FGaspSkyAnchors::FromAtmosphere()
{
	using namespace Gasp::Sim;
	const FAtmosphereModel& Model = FAtmosphereModel::Get();
	FGaspSkyAnchors Anchors;
	Anchors.AmmoniaCloudBase = Model.CloudBaseAltitude(EGasSpecies::NH3);
	Anchors.WaterCloudBase = Model.CloudBaseAltitude(EGasSpecies::H2O);
	Anchors.CrushDepth = FAtmosphereModel::CrushDepth();
	return Anchors;
}

float FGaspSkyLook::SunLux() const
{
	return GaspSkyTuning::SunLuxAboveClouds * SunTransmission;
}

FGaspSkyLayout GaspSky::MakeSkyLayout(const FGaspSkyAnchors& Anchors)
{
	FGaspSkyLayout Layout;
	Layout.Anchors = Anchors;
	Layout.Ammonia = GaspSkyLayoutPrivate::MakeLayer(TEXT("Ammonia"), Anchors.AmmoniaCloudBase, GaspSkyTuning::AmmoniaSlices,
		GaspSkyTuning::AmmoniaAlbedo, FLinearColor::Black);
	Layout.Water = GaspSkyLayoutPrivate::MakeLayer(TEXT("Water"), Anchors.WaterCloudBase, GaspSkyTuning::WaterSlices,
		GaspSkyTuning::WaterAlbedo, FLinearColor::Black);
	Layout.Deep = GaspSkyLayoutPrivate::MakeLayer(TEXT("Deep"), Anchors.CrushDepth, GaspSkyTuning::DeepSlices,
		GaspSkyTuning::DeepAlbedo, GaspSkyTuning::DeepGlow);
	return Layout;
}

const FGaspSkyLayout& GaspSky::GetSkyLayout()
{
	static const FGaspSkyLayout Layout = MakeSkyLayout(FGaspSkyAnchors::FromAtmosphere());
	return Layout;
}

double GaspSky::KeyGameAltitude(const FGaspSkyLayout& Layout, int32 KeyIndex)
{
	const GaspSkyTuning::FLookKey& Key = GaspSkyTuning::LookKeys[KeyIndex];
	double Anchor = 0.0;
	switch (Key.Anchor)
	{
	case GaspSkyTuning::EKeyAnchor::AmmoniaTop:
		Anchor = Gasp::Sim::WorldAltitude::GameAltitudeFromWorldZ(Layout.Ammonia.TopWorldZ());
		break;
	case GaspSkyTuning::EKeyAnchor::AmmoniaBase:
		Anchor = Layout.Ammonia.BaseGameAltitude;
		break;
	case GaspSkyTuning::EKeyAnchor::WaterBase:
		Anchor = Layout.Water.BaseGameAltitude;
		break;
	case GaspSkyTuning::EKeyAnchor::CrushDepth:
	default:
		Anchor = Layout.Deep.BaseGameAltitude;
		break;
	}
	return Anchor + Key.OffsetGameMetres;
}

FGaspSkyLook GaspSky::LookAt(const FGaspSkyLayout& Layout, double GameAltitude)
{
	constexpr int32 KeyCount = UE_ARRAY_COUNT(GaspSkyTuning::LookKeys);
	auto ToLook = [](const GaspSkyTuning::FLookKey& Key)
	{
		FGaspSkyLook Look;
		Look.SunTransmission = Key.SunTransmission;
		Look.SunColour = Key.SunColour;
		Look.FogColour = Key.FogColour;
		Look.FogDensity = Key.FogDensity;
		Look.SkyTint = Key.SkyTint;
		Look.ExposureBias = Key.ExposureBias;
		return Look;
	};

	// Keys run from the top down.
	if (GameAltitude >= KeyGameAltitude(Layout, 0))
	{
		return ToLook(GaspSkyTuning::LookKeys[0]);
	}
	for (int32 Index = 1; Index < KeyCount; ++Index)
	{
		const double Lower = KeyGameAltitude(Layout, Index);
		if (GameAltitude >= Lower)
		{
			const double Upper = KeyGameAltitude(Layout, Index - 1);
			const float Alpha = Upper > Lower ? (float)((Upper - GameAltitude) / (Upper - Lower)) : 1.f;
			const FGaspSkyLook A = ToLook(GaspSkyTuning::LookKeys[Index - 1]);
			const FGaspSkyLook B = ToLook(GaspSkyTuning::LookKeys[Index]);
			FGaspSkyLook Look;
			Look.SunTransmission = FMath::Lerp(A.SunTransmission, B.SunTransmission, Alpha);
			Look.SunColour = FMath::Lerp(A.SunColour, B.SunColour, Alpha);
			Look.FogColour = FMath::Lerp(A.FogColour, B.FogColour, Alpha);
			Look.FogDensity = FMath::Lerp(A.FogDensity, B.FogDensity, Alpha);
			Look.SkyTint = FMath::Lerp(A.SkyTint, B.SkyTint, Alpha);
			Look.ExposureBias = FMath::Lerp(A.ExposureBias, B.ExposureBias, Alpha);
			return Look;
		}
	}
	return ToLook(GaspSkyTuning::LookKeys[KeyCount - 1]);
}

FLinearColor GaspSky::LayerEmissive(const FGaspSkyLayout& Layout, const FGaspSkyLayer& Layer)
{
	const FGaspSkyLook Look = LookAt(Layout, Gasp::Sim::WorldAltitude::GameAltitudeFromWorldZ(Layer.TopWorldZ()));
	const float Direct = Look.SunLux() / UE_PI;
	const float Ambient = GaspSkyTuning::SunLuxAboveClouds / UE_PI * GaspSkyTuning::SliceAmbientFraction * Look.SunTransmission;
	FLinearColor Light = Look.SunColour * Direct + FLinearColor(Ambient, Ambient, Ambient);
	Light.A = 1.f;
	FLinearColor Emissive = Layer.Albedo * Light * GaspSkyTuning::SliceBrightnessGain + Layer.Glow;
	Emissive.A = 1.f;
	return Emissive;
}
