// A sense of motion in the sky (backlog F18). See GaspSkyMotion.h.

#include "Play/Sky/GaspSkyMotion.h"

#include "Math/RandomStream.h"
#include "Play/Sky/GaspSkyLayout.h"
#include "Play/Sky/GaspSkyTuning.h"
#include "Sim/GaspAtmosphere.h"
#include "Sim/GaspBuoyancyTuning.h"

void FGaspWispField::Scatter(const FVector& Focus, int32 Seed)
{
	FRandomStream Random(Seed);
	Wisps.Reset();
	const int32 Count = GaspSkyTuning::WispCount;
	for (int32 Index = 0; Index < Count; ++Index)
	{
		FGaspWisp& Wisp = Wisps.AddDefaulted_GetRef();
		// Spread round the rig evenly by bearing, with a little jitter, and evenly by area between the two radii.
		const double Bearing = (Index + Random.FRandRange(-0.35f, 0.35f)) * 2.0 * UE_DOUBLE_PI / Count;
		const double MinR2 = FMath::Square(GaspSkyTuning::WispMinRadiusCm);
		const double MaxR2 = FMath::Square(GaspSkyTuning::WispMaxRadiusCm);
		const double Radius = FMath::Sqrt(MinR2 + Random.FRand() * (MaxR2 - MinR2));
		Wisp.Offset = FVector2D(FMath::Cos(Bearing), FMath::Sin(Bearing)) * Radius;
		// Evenly up the band, shuffled by bearing, so neighbours are at different heights.
		const double Height = ((Index * 7) % Count + Random.FRand()) / Count;
		Wisp.WorldZ = Focus.Z + (Height * 2.0 - 1.0) * GaspSkyTuning::WispHalfSpanCm;
		Wisp.SizeCm = Random.FRandRange(GaspSkyTuning::WispMinSizeCm, GaspSkyTuning::WispMaxSizeCm);
		Wisp.YawDegrees = Random.FRandRange(0.f, 360.f);
	}
}

void FGaspWispField::Follow(const FVector& Focus)
{
	if (!IsScattered())
	{
		Scatter(Focus);
		return;
	}
	for (FGaspWisp& Wisp : Wisps)
	{
		Wisp.WorldZ = Focus.Z + WrapOffset(Wisp.WorldZ - Focus.Z, GaspSkyTuning::WispHalfSpanCm);
	}
}

FVector FGaspWispField::WorldLocation(const FGaspWisp& Wisp, const FVector& Focus)
{
	return FVector(Focus.X + Wisp.Offset.X, Focus.Y + Wisp.Offset.Y, Wisp.WorldZ);
}

double FGaspWispField::WrapOffset(double Offset, double HalfSpan)
{
	if (HalfSpan <= 0.0)
	{
		return 0.0;
	}
	const double Span = 2.0 * HalfSpan;
	const double Shifted = FMath::Fmod(Offset + HalfSpan, Span);
	return (Shifted < 0.0 ? Shifted + Span : Shifted) - HalfSpan;
}

double GaspSkyMotion::DeckDriftSpeed(double DeckGameAltitude, double ViewerGameAltitude)
{
	using Gasp::Sim::FAtmosphereModel;
	const double Scale = Gasp::Sim::BuoyancyTuning::GameToModelAltitudeScale;
	const double ShearMetresPerSecond = FAtmosphereModel::WindSpeedAt(DeckGameAltitude * Scale) - FAtmosphereModel::WindSpeedAt(ViewerGameAltitude * Scale);
	return ShearMetresPerSecond * 100.0;
}

FLinearColor GaspSkyMotion::WispEmissive(double ViewerGameAltitude)
{
	const FGaspSkyLook Look = GaspSky::LookAt(GaspSky::GetSkyLayout(), ViewerGameAltitude);
	const float Direct = Look.SunLux() / UE_PI;
	const float Ambient = GaspSkyTuning::SunLuxAboveClouds / UE_PI * GaspSkyTuning::SliceAmbientFraction * Look.SunTransmission;
	FLinearColor Light = Look.SunColour * Direct + FLinearColor(Ambient, Ambient, Ambient);
	Light.A = 1.f;
	FLinearColor Emissive = GaspSkyTuning::WispAlbedo * Light * GaspSkyTuning::SliceBrightnessGain;
	Emissive.A = 1.f;
	return Emissive;
}
