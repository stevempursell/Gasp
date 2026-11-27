// Tests for the greybox sky (backlog F11): the layers sit where the atmosphere model and the world mapping put them,
// they move when the model's altitudes move, the light darkens going down, and the sky actor draws what the layout says.

#include "Components/DirectionalLightComponent.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "Components/StaticMeshComponent.h"
#include "GaspPlayTestWorld.h"
#include "Misc/AutomationTest.h"
#include "Play/Capture/GaspCaptureStates.h"
#include "Play/Sky/GaspSky.h"
#include "Play/Sky/GaspSkyLayout.h"
#include "Play/Sky/GaspSkyMotion.h"
#include "Play/Sky/GaspSkyTuning.h"
#include "Sim/GaspAtmosphere.h"
#include "Sim/GaspWorldAltitude.h"

#if WITH_DEV_AUTOMATION_TESTS

namespace GaspSkyTest
{
	constexpr EAutomationTestFlags SkyTestFlags = EAutomationTestFlags::EditorContext | EAutomationTestFlags::EngineFilter;

	/** World Z of a model altitude, worked out by hand from the mapping's definition (not through its functions):
	 *  model m / 100 = game m; world cm = (game m + 3,000) x 100. */
	double HandWorldZ(double ModelAltitude)
	{
		return (ModelAltitude / 100.0 + 3000.0) * 100.0;
	}

	double Luminance(const FLinearColor& Colour)
	{
		return 0.2126 * Colour.R + 0.7152 * Colour.G + 0.0722 * Colour.B;
	}
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspSkyLayersMatchModelTest, "Gasp.Play.Sky.LayersMatchModel", GaspSkyTest::SkyTestFlags)

bool FGaspSkyLayersMatchModelTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	const FAtmosphereModel& Model = FAtmosphereModel::Get();
	const FGaspSkyLayout& Layout = GaspSky::GetSkyLayout();

	// Each layer's base is the model's altitude through the mapping. Tolerance 1 cm: only rounding.
	const double AmmoniaModel = Model.CloudBaseAltitude(EGasSpecies::NH3);
	const double WaterModel = Model.CloudBaseAltitude(EGasSpecies::H2O);
	const double CrushModel = FAtmosphereModel::CrushDepth();
	TestNearlyEqual(TEXT("ammonia deck base is the model's NH3 cloud base"), Layout.Ammonia.BaseWorldZ, GaspSkyTest::HandWorldZ(AmmoniaModel), 1.0);
	TestNearlyEqual(TEXT("water deck base is the model's H2O cloud base"), Layout.Water.BaseWorldZ, GaspSkyTest::HandWorldZ(WaterModel), 1.0);
	TestNearlyEqual(TEXT("the deep's floor is the model's crush depth"), Layout.Deep.BaseWorldZ, GaspSkyTest::HandWorldZ(CrushModel), 1.0);
	TestNearlyEqual(TEXT("the mapping agrees with the hand sum"), WorldAltitude::WorldZFromGameAltitude(AmmoniaModel / 100.0),
		GaspSkyTest::HandWorldZ(AmmoniaModel), 1.0);

	// And they are where F1 reported them: ammonia +13.4 km, water -156 km, crush -250 km (model), within 5 game m
	// (500 cm): F1 quoted those rounded to a few hundred model metres, and finds cloud bases to one 50 m table step.
	TestNearlyEqual(TEXT("ammonia deck at game +134 m (world Z 313,400 cm)"), Layout.Ammonia.BaseWorldZ, 313400.0, 500.0);
	TestNearlyEqual(TEXT("water deck at game -1,560 m (world Z 144,000 cm)"), Layout.Water.BaseWorldZ, 144000.0, 500.0);
	TestNearlyEqual(TEXT("crush floor at game -2,500 m (world Z 50,000 cm)"), Layout.Deep.BaseWorldZ, 50000.0, 1.0);

	// Each layer's slices start at its base and go up; the layers do not overlap; the deep's floor hides the
	// atmosphere's ground (world Z 0) below it.
	for (const FGaspSkyLayer* Layer : Layout.Layers())
	{
		TestTrue(FString::Printf(TEXT("%s has slices"), *Layer->Name.ToString()), Layer->Slices.Num() >= 2);
		TestNearlyEqual(FString::Printf(TEXT("%s's lowest slice is at its base"), *Layer->Name.ToString()), Layer->Slices[0].WorldZ, Layer->BaseWorldZ, 0.01);
		for (int32 Index = 1; Index < Layer->Slices.Num(); ++Index)
		{
			TestTrue(FString::Printf(TEXT("%s slice %d is above slice %d"), *Layer->Name.ToString(), Index, Index - 1),
				Layer->Slices[Index].WorldZ > Layer->Slices[Index - 1].WorldZ);
		}
		AddInfo(FString::Printf(TEXT("%s: base world Z %.0f cm (game %+.1f m, model %+.0f m), top %.0f cm, %d slices"),
			*Layer->Name.ToString(), Layer->BaseWorldZ, Layer->BaseGameAltitude, Layer->BaseGameAltitude * 100.0, Layer->TopWorldZ(), Layer->Slices.Num()));
	}
	TestTrue(TEXT("the water deck's top is below the ammonia deck's base"), Layout.Water.TopWorldZ() < Layout.Ammonia.BaseWorldZ);
	TestTrue(TEXT("the deep's top is below the water deck's base"), Layout.Deep.TopWorldZ() < Layout.Water.BaseWorldZ);
	TestTrue(TEXT("the crush floor is above the atmosphere's ground"), Layout.Deep.BaseWorldZ > 0.0);
	TestTrue(TEXT("the crush floor is nearly opaque"), Layout.Deep.Slices[0].Opacity >= 0.9f);

	// The decks sit in the layers the model gives them.
	TestTrue(TEXT("ammonia deck is in the upper layer"), FAtmosphereModel::LayerAt(Layout.Anchors.AmmoniaCloudBase) == EAtmosphereLayer::Upper);
	TestTrue(TEXT("water deck is in the lower layer"), FAtmosphereModel::LayerAt(Layout.Anchors.WaterCloudBase) == EAtmosphereLayer::Lower);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspSkyFollowsTuningTest, "Gasp.Play.Sky.LayoutFollowsModel", GaspSkyTest::SkyTestFlags)

bool FGaspSkyFollowsTuningTest::RunTest(const FString& Parameters)
{
	const FGaspSkyAnchors Base = FGaspSkyAnchors::FromAtmosphere();
	const FGaspSkyLayout Original = GaspSky::MakeSkyLayout(Base);

	// Retuning F1 changes these three model altitudes; each layer must move with its own anchor, by exactly the
	// mapped amount (a model metre is a world centimetre), and no other layer may move.
	struct FShift { double Ammonia; double Water; double Crush; };
	const FShift Shifts[] = { { 5000.0, 0.0, 0.0 }, { 0.0, -12000.0, 0.0 }, { 0.0, 0.0, 20000.0 }, { -3000.0, 8000.0, -15000.0 } };
	for (const FShift& Shift : Shifts)
	{
		FGaspSkyAnchors Moved = Base;
		Moved.AmmoniaCloudBase += Shift.Ammonia;
		Moved.WaterCloudBase += Shift.Water;
		Moved.CrushDepth += Shift.Crush;
		const FGaspSkyLayout Layout = GaspSky::MakeSkyLayout(Moved);
		const double Expected[] = { Shift.Ammonia, Shift.Water, Shift.Crush };
		const TArray<const FGaspSkyLayer*> Before = Original.Layers();
		const TArray<const FGaspSkyLayer*> After = Layout.Layers();
		for (int32 LayerIndex = 0; LayerIndex < 3; ++LayerIndex)
		{
			for (int32 Slice = 0; Slice < After[LayerIndex]->Slices.Num(); ++Slice)
			{
				TestNearlyEqual(FString::Printf(TEXT("%s slice %d moves %.0f cm"), *After[LayerIndex]->Name.ToString(), Slice, Expected[LayerIndex]),
					After[LayerIndex]->Slices[Slice].WorldZ - Before[LayerIndex]->Slices[Slice].WorldZ, Expected[LayerIndex], 0.01);
			}
		}

		// The light is tied to the layers too: the look at the moved water deck is the look at the original one.
		const double OldWater = Original.Water.BaseGameAltitude;
		const double NewWater = Layout.Water.BaseGameAltitude;
		TestNearlyEqual(TEXT("the light at the water deck moves with it"),
			GaspSky::LookAt(Layout, NewWater).SunTransmission, GaspSky::LookAt(Original, OldWater).SunTransmission, 1e-5f);
	}
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspSkyLookTest, "Gasp.Play.Sky.DarkensGoingDown", GaspSkyTest::SkyTestFlags)

bool FGaspSkyLookTest::RunTest(const FString& Parameters)
{
	const FGaspSkyLayout& Layout = GaspSky::GetSkyLayout();

	// The look keys run from the top down.
	for (int32 Index = 1; Index < UE_ARRAY_COUNT(GaspSkyTuning::LookKeys); ++Index)
	{
		TestTrue(FString::Printf(TEXT("look key %d is below key %d"), Index, Index - 1),
			GaspSky::KeyGameAltitude(Layout, Index) < GaspSky::KeyGameAltitude(Layout, Index - 1));
	}

	// Going down in 5 m steps from well above the clouds to well below crush depth: the sun only dims, the fog only
	// thickens (and, under the ammonia deck, darkens), the exposure only drops, and nothing jumps.
	FGaspSkyLook Previous = GaspSky::LookAt(Layout, 500.0);
	for (double Altitude = 495.0; Altitude >= -2700.0; Altitude -= 5.0)
	{
		const FGaspSkyLook Look = GaspSky::LookAt(Layout, Altitude);
		const FString At = FString::Printf(TEXT(" at %.0f m"), Altitude);
		TestTrue(TEXT("the sun never brightens going down") + At, Look.SunTransmission <= Previous.SunTransmission + 1e-6f);
		// Above the ammonia deck the clear air is a darker blue than the lit haze under it; from its base down the
		// fog only darkens.
		if (Altitude < Layout.Ammonia.BaseGameAltitude)
		{
			TestTrue(TEXT("the fog never brightens going down") + At, GaspSkyTest::Luminance(Look.FogColour) <= GaspSkyTest::Luminance(Previous.FogColour) + 1e-6);
		}
		TestTrue(TEXT("the fog never thins going down") + At, Look.FogDensity >= Previous.FogDensity - 1e-6f);
		TestTrue(TEXT("exposure never rises going down") + At, Look.ExposureBias <= Previous.ExposureBias + 1e-6f);
		TestTrue(TEXT("the sun never gets bluer going down") + At, Look.SunColour.B / Look.SunColour.R <= Previous.SunColour.B / Previous.SunColour.R + 1e-6f);
		TestTrue(TEXT("no jump in the sun") + At, FMath::Abs(Look.SunTransmission - Previous.SunTransmission) < 0.03f);
		Previous = Look;
	}

	const FGaspSkyLook Top = GaspSky::LookAt(Layout, 1000.0);
	const FGaspSkyLook Rig = GaspSky::LookAt(Layout, 7.0);
	const FGaspSkyLook Water = GaspSky::LookAt(Layout, Layout.Water.BaseGameAltitude);
	const FGaspSkyLook Crush = GaspSky::LookAt(Layout, Layout.Deep.BaseGameAltitude);
	TestTrue(TEXT("above the clouds the sun is whole"), FMath::IsNearlyEqual(Top.SunTransmission, 1.f));
	TestTrue(TEXT("at crush depth under 5% of the sun is left"), Crush.SunTransmission < 0.05f);
	TestTrue(TEXT("the high air is bluer than the deep"), Top.FogColour.B / Top.FogColour.R > Crush.FogColour.B / Crush.FogColour.R);
	AddInfo(FString::Printf(TEXT("Sun: %.2f lux above the clouds, %.2f at the rig (+7 m), %.2f at the water deck, %.3f at crush depth"),
		Top.SunLux(), Rig.SunLux(), Water.SunLux(), Crush.SunLux()));

	// A deck is drawn darker the deeper it is.
	const double AmmoniaLum = GaspSkyTest::Luminance(GaspSky::LayerEmissive(Layout, Layout.Ammonia));
	const double WaterLum = GaspSkyTest::Luminance(GaspSky::LayerEmissive(Layout, Layout.Water));
	const double DeepLum = GaspSkyTest::Luminance(GaspSky::LayerEmissive(Layout, Layout.Deep));
	TestTrue(TEXT("the water deck is darker than the ammonia deck"), WaterLum < AmmoniaLum);
	TestTrue(TEXT("the deep is darker than the water deck"), DeepLum < WaterLum);
	AddInfo(FString::Printf(TEXT("Deck brightness (nits): ammonia %.3f, water %.3f, deep %.4f"), AmmoniaLum, WaterLum, DeepLum));
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspSkyActorTest, "Gasp.Play.Sky.ActorDrawsLayout", GaspSkyTest::SkyTestFlags)

bool FGaspSkyActorTest::RunTest(const FString& Parameters)
{
	GaspPlayTest::FPlayWorld Play;
	AGaspSky* Sky = Play.World->SpawnActor<AGaspSky>(AGaspSky::StaticClass(), FTransform::Identity);
	if (!TestNotNull(TEXT("the sky spawns"), Sky))
	{
		return false;
	}
	const FGaspSkyLayout& Layout = GaspSky::GetSkyLayout();

	// Every slice plane is at its layout height, wherever the viewer is, and centred under the viewer.
	const FVector Views[] = { FVector(0.0, 0.0, 300700.0), FVector(123456.0, -98765.0, 150000.0) };
	for (const FVector& View : Views)
	{
		Sky->UpdateForView(View);
		for (const FGaspSkyLayer* Layer : Layout.Layers())
		{
			const TArray<UStaticMeshComponent*> Planes = Sky->GetSlices(Layer->Name);
			TestEqual(FString::Printf(TEXT("%s has one plane per slice"), *Layer->Name.ToString()), Planes.Num(), Layer->Slices.Num());
			for (int32 Index = 0; Index < Planes.Num() && Index < Layer->Slices.Num(); ++Index)
			{
				const FVector Location = Planes[Index]->GetComponentLocation();
				TestNearlyEqual(FString::Printf(TEXT("%s plane %d at its world Z"), *Layer->Name.ToString(), Index), Location.Z, Layer->Slices[Index].WorldZ, 1.0);
				TestNearlyEqual(TEXT("plane centred under the viewer (X)"), Location.X, View.X, 1.0);
				TestNearlyEqual(TEXT("plane centred under the viewer (Y)"), Location.Y, View.Y, 1.0);
				TestTrue(TEXT("plane is horizontal"), Planes[Index]->GetUpVector().Equals(FVector::UpVector, 1e-4));
				TestTrue(TEXT("plane casts no shadow"), !Planes[Index]->CastShadow);
				TestTrue(TEXT("plane has no collision"), Planes[Index]->GetCollisionEnabled() == ECollisionEnabled::NoCollision);
				TestTrue(TEXT("plane wears the sky material"), Planes[Index]->GetMaterial(0) && Planes[Index]->GetMaterial(0)->GetPathName().Contains(TEXT("M_GaspSkyLayer")));
			}
		}
		const FGaspSkyLook Look = GaspSky::LookAt(Layout, Gasp::Sim::WorldAltitude::GameAltitudeFromWorldZ(View.Z));
		TestNearlyEqual(TEXT("the sun is as bright as the look says"), Sky->GetSun()->Intensity, Look.SunLux(), 1e-4f);
	}

	// gasp.Sky.PlaceRig moves a held rig to the asked altitude (the dive capture's setup).
	IConsoleVariable* Hold = IConsoleManager::Get().FindConsoleVariable(TEXT("gasp.Rig.HoldTime"));
	Hold->Set(5.f, ECVF_SetByCode);
	AGaspSky::SetRequestedRigAltitude(-1500.0);
	AGaspRig* Rig = Play.SpawnRig();
	for (int32 Frame = 0; Frame < 60; ++Frame)
	{
		Play.Tick();
	}
	AGaspSky::SetRequestedRigAltitude({});
	Hold->Set(-1.f, ECVF_SetByCode);
	// The held motion adds its own climb and heave at 5 s (about 3.6 m).
	const double RigGame = Gasp::Sim::WorldAltitude::GameAltitudeFromWorldZ(Rig->GetActorLocation().Z);
	TestNearlyEqual(TEXT("the held rig is at game -1,500 m (within its held heave)"), RigGame, -1500.0, 6.0);
	TestTrue(TEXT("and above the water deck"), Rig->GetActorLocation().Z > Layout.Water.TopWorldZ());
	AddInfo(FString::Printf(TEXT("Placed rig at game %.2f m, world Z %.0f cm"), RigGame, Rig->GetActorLocation().Z));
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspSkyCaptureStatesTest, "Gasp.Play.Sky.CaptureStates", GaspSkyTest::SkyTestFlags)

bool FGaspSkyCaptureStatesTest::RunTest(const FString& Parameters)
{
	const FGaspSkyLayout& Layout = GaspSky::GetSkyLayout();
	const FGaspCaptureState* Sky = GaspCapture::FindState(TEXT("sky"));
	const FGaspCaptureState* Dive = GaspCapture::FindState(TEXT("dive"));
	if (!TestNotNull(TEXT("the sky state is registered"), Sky) || !TestNotNull(TEXT("the dive state is registered"), Dive))
	{
		return false;
	}

	// The sky shot looks down on the floating rig (game +7 m) from under the ammonia deck.
	const double SkyCamera = Gasp::Sim::WorldAltitude::GameAltitudeFromWorldZ(Sky->CameraLocation.Z);
	TestTrue(TEXT("the sky camera is above the rig's float"), SkyCamera > 7.5);
	TestTrue(TEXT("the sky camera is under the ammonia deck"), Sky->CameraLocation.Z < Layout.Ammonia.BaseWorldZ);
	TestTrue(TEXT("the sky camera looks down"), Sky->CameraRotation.Pitch < 0.f);

	// The dive puts the rig within 100 m above the water deck, and its camera above the deck too.
	FString Command(Dive->SetupCommand);
	const int32 At = Command.Find(TEXT("gasp.Sky.PlaceRig"));
	TestTrue(TEXT("the dive places the rig"), At != INDEX_NONE);
	if (At != INDEX_NONE)
	{
		const double Altitude = FCString::Atod(*Command.Mid(At + FCString::Strlen(TEXT("gasp.Sky.PlaceRig"))).TrimStart());
		TestTrue(TEXT("the dive rig is above the water deck"), Altitude > Gasp::Sim::WorldAltitude::GameAltitudeFromWorldZ(Layout.Water.TopWorldZ()));
		TestTrue(TEXT("the dive rig is within 100 m of the water deck"), Altitude - Layout.Water.BaseGameAltitude < 100.0);
	}
	TestTrue(TEXT("the dive holds the rig"), Command.Contains(TEXT("gasp.Rig.HoldTime")));
	TestTrue(TEXT("the dive camera is above the water deck"), Dive->CameraLocation.Z > Layout.Water.TopWorldZ());
	return true;
}

// --- F18: a sense of motion --------------------------------------------------------------------------------------------

namespace GaspSkyTest
{
	/** The model's wind at a real altitude, interpolated from the tuning table by hand (not through the model). */
	double HandWind(double ModelAltitude)
	{
		const auto& Profile = Gasp::Sim::AtmosphereTuning::WindProfile;
		const int32 Count = UE_ARRAY_COUNT(Profile);
		if (ModelAltitude >= Profile[0].Altitude)
		{
			return Profile[0].Speed;
		}
		for (int32 Index = 1; Index < Count; ++Index)
		{
			if (ModelAltitude >= Profile[Index].Altitude)
			{
				const double T = (ModelAltitude - Profile[Index - 1].Altitude) / (Profile[Index].Altitude - Profile[Index - 1].Altitude);
				return Profile[Index - 1].Speed + T * (Profile[Index].Speed - Profile[Index - 1].Speed);
			}
		}
		return Profile[Count - 1].Speed;
	}
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspSkyMotionTest, "Gasp.Play.Sky.Motion", GaspSkyTest::SkyTestFlags)

bool FGaspSkyMotionTest::RunTest(const FString& Parameters)
{
	using namespace GaspSkyTest;
	const double H = GaspSkyTuning::WispHalfSpanCm;

	// Wrapping keeps an offset in the band and moves it by whole spans only.
	for (const double Offset : { 0.0, 100.0, -H, H - 1.0, H, H + 10.0, -H - 10.0, 5.5 * H, -7.25 * H })
	{
		const double Wrapped = FGaspWispField::WrapOffset(Offset, H);
		TestTrue(FString::Printf(TEXT("%.0f wraps into the band"), Offset), Wrapped >= -H && Wrapped < H);
		const double Spans = (Offset - Wrapped) / (2.0 * H);
		TestNearlyEqual(FString::Printf(TEXT("%.0f moves by whole spans"), Offset), Spans, (double)FMath::RoundToInt(Spans), 1e-9);
	}

	// Scattered round the rig: clear of the envelope, within reach, above and below.
	const FVector Rig(1000.0, -2000.0, 300710.0);
	FGaspWispField Field;
	Field.Scatter(Rig);
	TestEqual(TEXT("every wisp is there"), Field.GetWisps().Num(), GaspSkyTuning::WispCount);
	int32 Above = 0;
	for (const FGaspWisp& Wisp : Field.GetWisps())
	{
		const double Radius = Wisp.Offset.Size();
		TestTrue(TEXT("a wisp is clear of the envelope and near enough to see"), Radius >= GaspSkyTuning::WispMinRadiusCm - 1.0 && Radius <= GaspSkyTuning::WispMaxRadiusCm + 1.0);
		TestTrue(TEXT("a wisp is in the band round the rig"), FMath::Abs(Wisp.WorldZ - Rig.Z) <= H);
		Above += Wisp.WorldZ > Rig.Z ? 1 : 0;
	}
	TestTrue(TEXT("about half are above the rig"), Above >= GaspSkyTuning::WispCount / 3 && Above <= 2 * GaspSkyTuning::WispCount / 3);

	// Climbing: the wisps stay where they are in the air (so they pass the rig at its own speed), unless they wrap round.
	const TArray<FGaspWisp> Before = Field.GetWisps();
	const double Climb = 250.0; // 2.5 m: one second of a quick climb
	const FVector Climbed = Rig + FVector(300.0, 0.0, Climb);
	Field.Follow(Climbed);
	int32 Stayed = 0;
	for (int32 Index = 0; Index < Before.Num(); ++Index)
	{
		const FGaspWisp& Now = Field.GetWisps()[Index];
		const double Moved = Now.WorldZ - Before[Index].WorldZ;
		const bool bStill = FMath::IsNearlyEqual(Moved, 0.0, 1e-6);
		const bool bWrapped = FMath::IsNearlyEqual(Moved, 2.0 * H, 1e-6);
		TestTrue(TEXT("a wisp stays still in the air, or wraps from the bottom to the top"), bStill || bWrapped);
		Stayed += bStill ? 1 : 0;
		const FVector Where = FGaspWispField::WorldLocation(Now, Climbed);
		TestNearlyEqual(TEXT("sideways it keeps its place beside the rig (X)"), Where.X - Climbed.X, Before[Index].Offset.X, 1e-6);
		TestTrue(TEXT("and stays in the band"), FMath::Abs(Now.WorldZ - Climbed.Z) <= H);
	}
	TestTrue(TEXT("most wisps stay still for a short climb"), Stayed >= GaspSkyTuning::WispCount - 3);
	AddInfo(FString::Printf(TEXT("a 2.5 m climb: %d of %d wisps stayed still in the air, %d wrapped to the top"), Stayed, GaspSkyTuning::WispCount, GaspSkyTuning::WispCount - Stayed));

	// The decks drift by the wind shear, from the model's own wind table.
	const FGaspSkyLayout& Layout = GaspSky::GetSkyLayout();
	const double RigGame = 7.1;
	for (const FGaspSkyLayer* Layer : Layout.Layers())
	{
		const double Speed = GaspSkyMotion::DeckDriftSpeed(Layer->BaseGameAltitude, RigGame);
		const double Hand = (HandWind(Layer->BaseGameAltitude * 100.0) - HandWind(RigGame * 100.0)) * 100.0;
		TestNearlyEqual(FString::Printf(TEXT("%s drifts at the shear from the wind table"), *Layer->Name.ToString()), Speed, Hand, 1.0);
		TestNearlyEqual(FString::Printf(TEXT("%s doesn't drift past a viewer at its own height"), *Layer->Name.ToString()),
			GaspSkyMotion::DeckDriftSpeed(Layer->BaseGameAltitude, Layer->BaseGameAltitude), 0.0, 1e-9);
		AddInfo(FString::Printf(TEXT("seen from game %+.1f m, the %s deck (game %+.0f m) drifts %+.1f m/s"), RigGame, *Layer->Name.ToString(), Layer->BaseGameAltitude, Speed / 100.0));
	}
	TestTrue(TEXT("seen from the rig, the water deck below visibly drifts (over 20 m/s)"), FMath::Abs(GaspSkyMotion::DeckDriftSpeed(Layout.Water.BaseGameAltitude, RigGame)) > 2000.0);

	// The sky actor draws them: one instance per wisp round the focus, and the decks' drift grows with time.
	GaspPlayTest::FPlayWorld Play;
	AGaspSky* Sky = Play.World->SpawnActor<AGaspSky>(AGaspSky::StaticClass(), FTransform::Identity);
	if (!TestNotNull(TEXT("the sky spawns"), Sky))
	{
		return false;
	}
	const FVector View = Rig + FVector(-9000.0, 0.0, 2000.0);
	Sky->UpdateMotion(View, Rig, 0.5f);
	Sky->UpdateMotion(View, Rig, 0.5f);
	UInstancedStaticMeshComponent* Mesh = Sky->GetWispMesh();
	if (TestNotNull(TEXT("the wisps have a mesh"), Mesh))
	{
		TestEqual(TEXT("one instance per wisp"), Mesh->GetInstanceCount(), GaspSkyTuning::WispCount);
		TestTrue(TEXT("the wisps cast no shadow"), !Mesh->CastShadow);
		TestTrue(TEXT("the wisps have no collision"), Mesh->GetCollisionEnabled() == ECollisionEnabled::NoCollision);
		for (int32 Index = 0; Index < Mesh->GetInstanceCount(); ++Index)
		{
			FTransform Instance;
			Mesh->GetInstanceTransform(Index, Instance, true);
			TestNearlyEqual(TEXT("an instance sits where its wisp is"), Instance.GetLocation().Z, Sky->GetWispField().GetWisps()[Index].WorldZ, 0.01);
		}
	}
	const double ViewGame = Gasp::Sim::WorldAltitude::GameAltitudeFromWorldZ(View.Z);
	TestNearlyEqual(TEXT("after a second the water deck has drifted a second's shear"), Sky->GetDeckDrift(TEXT("Water")),
		GaspSkyMotion::DeckDriftSpeed(Layout.Water.BaseGameAltitude, ViewGame), 1.0);
	return true;
}

#endif // WITH_DEV_AUTOMATION_TESTS
