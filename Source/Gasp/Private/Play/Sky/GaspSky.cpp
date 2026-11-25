// The greybox sky (backlog F11). See GaspSky.h.

#include "Play/Sky/GaspSky.h"

#include "Camera/PlayerCameraManager.h"
#include "Components/DirectionalLightComponent.h"
#include "Components/ExponentialHeightFogComponent.h"
#include "Components/PostProcessComponent.h"
#include "Components/SkyAtmosphereComponent.h"
#include "Components/SkyLightComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "GameFramework/PlayerController.h"
#include "HAL/IConsoleManager.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "Play/Rig/GaspRig.h"
#include "Play/Rig/GaspRigMotionSource.h"
#include "Play/Sky/GaspSkyLayout.h"
#include "Play/Sky/GaspSkyTuning.h"
#include "RHI.h"
#include "Sim/GaspWorldAltitude.h"
#include "UObject/ConstructorHelpers.h"

DEFINE_LOG_CATEGORY_STATIC(LogGaspSky, Log, All);

namespace GaspSkyActorPrivate
{
	TOptional<double> RequestedRigAltitude;

	TAutoConsoleVariable<int32> CVarSkyHide(
		TEXT("gasp.Sky.Hide"),
		0,
		TEXT("Hides sky layers, for cost checks: 1 the ammonia deck, 2 the water deck, 4 the deep. 0 shows all."),
		ECVF_Default);

	TAutoConsoleVariable<int32> CVarSkyLogCost(
		TEXT("gasp.Sky.LogCost"),
		0,
		TEXT("1 logs the average GPU frame time every 60 frames (for comparing gasp.Sky.Hide settings)."),
		ECVF_Default);

	FAutoConsoleCommand PlaceRigCommand(
		TEXT("gasp.Sky.PlaceRig"),
		TEXT("gasp.Sky.PlaceRig <game m>: moves every rig held on its scripted motion (gasp.Rig.HoldTime) to this altitude. "
			 "No argument clears it."),
		FConsoleCommandWithArgsDelegate::CreateLambda([](const TArray<FString>& Args)
		{
			if (Args.IsEmpty())
			{
				AGaspSky::SetRequestedRigAltitude({});
				UE_LOG(LogGaspSky, Display, TEXT("gasp.Sky.PlaceRig: cleared"));
				return;
			}
			const double Altitude = FCString::Atod(*Args[0]);
			AGaspSky::SetRequestedRigAltitude(Altitude);
			UE_LOG(LogGaspSky, Display, TEXT("gasp.Sky.PlaceRig: held rigs go to game %.1f m (world Z %.0f cm)"), Altitude,
				Gasp::Sim::WorldAltitude::WorldZFromGameAltitude(Altitude));
		}));

	/** Unreal's default Rayleigh scattering (an Earth sky), which the sky tint multiplies. */
	const FLinearColor DefaultRayleigh(0.005802f, 0.013558f, 0.0331f);

	int32 HideBit(FName LayerName)
	{
		return LayerName == TEXT("Ammonia") ? 1 : LayerName == TEXT("Water") ? 2 : 4;
	}
}

AGaspSky::AGaspSky()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.TickGroup = TG_PostUpdateWork;

	LayerMaterial = TSoftObjectPtr<UMaterialInterface>(FSoftObjectPath(TEXT("/Game/Sky/M_GaspSkyLayer.M_GaspSkyLayer")));

	Root = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));
	RootComponent = Root;

	LayersRoot = CreateDefaultSubobject<USceneComponent>(TEXT("Layers"));
	LayersRoot->SetupAttachment(Root);
	LayersRoot->SetUsingAbsoluteLocation(true);
	LayersRoot->SetUsingAbsoluteRotation(true);
	LayersRoot->SetUsingAbsoluteScale(true);

	// The sun: small, sharp and low.
	Sun = CreateDefaultSubobject<UDirectionalLightComponent>(TEXT("Sun"));
	Sun->SetupAttachment(Root);
	Sun->SetMobility(EComponentMobility::Movable);
	Sun->SetUsingAbsoluteRotation(true);
	Sun->SetRelativeRotation(FRotator(GaspSkyTuning::SunPitchDegrees, GaspSkyTuning::SunYawDegrees, 0.f));
	Sun->SetAtmosphereSunLight(true);
	Sun->LightSourceAngle = GaspSkyTuning::SunAngleDegrees;
	Sun->Intensity = GaspSkyTuning::SunLuxAboveClouds;

	// The sky. Its ground is at world Z 0, the bottom of the atmosphere table, under the deep's haze where it never
	// shows; dark, in case it does.
	Atmosphere = CreateDefaultSubobject<USkyAtmosphereComponent>(TEXT("Atmosphere"));
	Atmosphere->SetupAttachment(Root);
	Atmosphere->GroundAlbedo = FColor(40, 22, 14);

	SkyLight = CreateDefaultSubobject<USkyLightComponent>(TEXT("SkyLight"));
	SkyLight->SetupAttachment(Root);
	SkyLight->SetMobility(EComponentMobility::Movable);
	SkyLight->bRealTimeCapture = true;
	SkyLight->bLowerHemisphereIsBlack = false;
	SkyLight->LowerHemisphereColor = FLinearColor(0.12f, 0.08f, 0.05f);

	Fog = CreateDefaultSubobject<UExponentialHeightFogComponent>(TEXT("Fog"));
	Fog->SetupAttachment(Root);
	Fog->SetUsingAbsoluteLocation(true);
	Fog->FogHeightFalloff = GaspSkyTuning::FogHeightFalloff;
	Fog->FogMaxOpacity = GaspSkyTuning::FogMaxOpacity;
	Fog->DirectionalInscatteringExponent = 12.f;

	PostProcess = CreateDefaultSubobject<UPostProcessComponent>(TEXT("Exposure"));
	PostProcess->SetupAttachment(Root);
	PostProcess->bUnbound = true;
	PostProcess->Settings.bOverride_AutoExposureBias = true;

	static ConstructorHelpers::FObjectFinder<UStaticMesh> PlaneFinder(TEXT("/Engine/BasicShapes/Plane.Plane"));
	const double PlaneScale = GaspSkyTuning::SliceWidthCm / 100.0; // the engine plane is 1 m across

	auto AddSlices = [&](FName LayerName, int32 Count)
	{
		for (int32 Index = 0; Index < Count; ++Index)
		{
			UStaticMeshComponent* Plane = CreateDefaultSubobject<UStaticMeshComponent>(*FString::Printf(TEXT("%s%d"), *LayerName.ToString(), Index));
			Plane->SetupAttachment(LayersRoot);
			if (PlaneFinder.Succeeded())
			{
				Plane->SetStaticMesh(PlaneFinder.Object);
			}
			Plane->SetRelativeScale3D(FVector(PlaneScale, PlaneScale, 1.0));
			Plane->SetCollisionEnabled(ECollisionEnabled::NoCollision);
			Plane->SetCollisionProfileName(UCollisionProfile::NoCollision_ProfileName);
			Plane->SetCastShadow(false);
			Plane->SetReceivesDecals(false);
			Plane->bAffectDistanceFieldLighting = false;
			Plane->bAffectDynamicIndirectLighting = false;
			Plane->bVisibleInRayTracing = false;
			Plane->bUseAsOccluder = false;
			Plane->SetGenerateOverlapEvents(false);
			Plane->SetCanEverAffectNavigation(false);
			Plane->ComponentTags.Add(LayerName);
			SlicePlanes.Add(Plane);
			SliceLayers.Add(LayerName);
		}
	};
	AddSlices(TEXT("Ammonia"), UE_ARRAY_COUNT(GaspSkyTuning::AmmoniaSlices));
	AddSlices(TEXT("Water"), UE_ARRAY_COUNT(GaspSkyTuning::WaterSlices));
	AddSlices(TEXT("Deep"), UE_ARRAY_COUNT(GaspSkyTuning::DeepSlices));
}

TOptional<double> AGaspSky::GetRequestedRigAltitude()
{
	return GaspSkyActorPrivate::RequestedRigAltitude;
}

void AGaspSky::SetRequestedRigAltitude(TOptional<double> GameAltitude)
{
	GaspSkyActorPrivate::RequestedRigAltitude = GameAltitude;
}

TArray<UStaticMeshComponent*> AGaspSky::GetSlices(FName LayerName) const
{
	TArray<UStaticMeshComponent*> Result;
	for (int32 Index = 0; Index < SlicePlanes.Num(); ++Index)
	{
		if (SliceLayers.IsValidIndex(Index) && SliceLayers[Index] == LayerName)
		{
			Result.Add(SlicePlanes[Index]);
		}
	}
	return Result;
}

void AGaspSky::OnConstruction(const FTransform& Transform)
{
	Super::OnConstruction(Transform);
	PlaceSlices();
	ApplyMaterials();
	UpdateForView(FVector(GetActorLocation().X, GetActorLocation().Y, Gasp::Sim::WorldAltitude::WorldZFromGameAltitude(0.0)));
}

void AGaspSky::BeginPlay()
{
	Super::BeginPlay();
	PlaceSlices();
	ApplyMaterials();
}

void AGaspSky::PlaceSlices()
{
	// SliceLayers is not a UPROPERTY: rebuild it from the tags after a load or duplicate.
	SliceLayers.Reset();
	for (const UStaticMeshComponent* Plane : SlicePlanes)
	{
		SliceLayers.Add(Plane && Plane->ComponentTags.Num() ? Plane->ComponentTags[0] : NAME_None);
	}

	const FGaspSkyLayout& Layout = GaspSky::GetSkyLayout();
	for (const FGaspSkyLayer* Layer : Layout.Layers())
	{
		const TArray<UStaticMeshComponent*> Planes = GetSlices(Layer->Name);
		for (int32 Index = 0; Index < Planes.Num() && Index < Layer->Slices.Num(); ++Index)
		{
			Planes[Index]->SetRelativeLocation(FVector(0.0, 0.0, Layer->Slices[Index].WorldZ));
		}
	}
}

void AGaspSky::ApplyMaterials()
{
	UMaterialInterface* Material = LayerMaterial.LoadSynchronous();
	if (!Material)
	{
		UE_LOG(LogGaspSky, Warning, TEXT("GaspSky: cloud material %s is missing; run tools/make-deck-map.py"), *LayerMaterial.ToString());
		return;
	}

	const FGaspSkyLayout& Layout = GaspSky::GetSkyLayout();
	for (const FGaspSkyLayer* Layer : Layout.Layers())
	{
		const FLinearColor Emissive = GaspSky::LayerEmissive(Layout, *Layer);
		const TArray<UStaticMeshComponent*> Planes = GetSlices(Layer->Name);
		for (int32 Index = 0; Index < Planes.Num() && Index < Layer->Slices.Num(); ++Index)
		{
			UStaticMeshComponent* Plane = Planes[Index];
			UMaterialInstanceDynamic* Instance = Cast<UMaterialInstanceDynamic>(Plane->GetMaterial(0));
			if (!Instance || Instance->Parent != Material)
			{
				Instance = UMaterialInstanceDynamic::Create(Material, Plane);
				Plane->SetMaterial(0, Instance);
			}
			// Only the lowest slice of the deep glows: the hot bottom.
			const bool bGlows = Layer->Name == TEXT("Deep") && Index == 0;
			FLinearColor Colour = bGlows ? Emissive : Emissive - Layer->Glow;
			Colour.A = 1.f;
			Instance->SetVectorParameterValue(TEXT("Colour"), Colour);
			Instance->SetScalarParameterValue(TEXT("Opacity"), Layer->Slices[Index].Opacity);
			Instance->SetScalarParameterValue(TEXT("NoiseScale"), GaspSkyTuning::NoiseScaleCm * (1.f + 0.37f * Index));
			Instance->SetScalarParameterValue(TEXT("NoiseAmount"), GaspSkyTuning::NoiseAmount);
		}
	}
}

void AGaspSky::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);

	PlaceRequestedRigs();

	const APlayerController* Controller = GetWorld() ? GetWorld()->GetFirstPlayerController() : nullptr;
	if (Controller && Controller->PlayerCameraManager)
	{
		UpdateForView(Controller->PlayerCameraManager->GetCameraLocation());
	}

	const int32 Hide = GaspSkyActorPrivate::CVarSkyHide.GetValueOnGameThread();
	for (int32 Index = 0; Index < SlicePlanes.Num(); ++Index)
	{
		const bool bVisible = (Hide & GaspSkyActorPrivate::HideBit(SliceLayers.IsValidIndex(Index) ? SliceLayers[Index] : NAME_None)) == 0;
		if (SlicePlanes[Index] && SlicePlanes[Index]->IsVisible() != bVisible)
		{
			SlicePlanes[Index]->SetVisibility(bVisible);
		}
	}

	if (GaspSkyActorPrivate::CVarSkyLogCost.GetValueOnGameThread() != 0)
	{
		LogCost();
	}
}

void AGaspSky::UpdateForView(const FVector& ViewLocation)
{
	LayersRoot->SetWorldLocation(FVector(ViewLocation.X, ViewLocation.Y, 0.0));

	const double GameAltitude = Gasp::Sim::WorldAltitude::GameAltitudeFromWorldZ(ViewLocation.Z);
	const FGaspSkyLook Look = GaspSky::LookAt(GaspSky::GetSkyLayout(), GameAltitude);

	Sun->SetIntensity(Look.SunLux());
	Sun->SetLightColor(Look.SunColour);

	FLinearColor Rayleigh = GaspSkyActorPrivate::DefaultRayleigh * Look.SkyTint;
	Rayleigh.A = 1.f;
	Atmosphere->SetRayleighScattering(Rayleigh);

	// The fog's height follows the camera, so its density here is the look's, thickening below and thinning above.
	const float NitsPerLux = 1.f / UE_PI;
	Fog->SetWorldLocation(ViewLocation);
	Fog->SetFogDensity(Look.FogDensity);
	FLinearColor FogLight = Look.FogColour * (GaspSkyTuning::SunLuxAboveClouds * NitsPerLux);
	FogLight.A = 1.f;
	Fog->SetFogInscatteringColor(FogLight);
	FLinearColor SunGlow = Look.SunColour * (Look.SunLux() * NitsPerLux * 0.5f);
	SunGlow.A = 1.f;
	Fog->SetDirectionalInscatteringColor(SunGlow);

	PostProcess->Settings.AutoExposureBias = Look.ExposureBias;
}

void AGaspSky::PlaceRequestedRigs()
{
	const TOptional<double> Requested = GetRequestedRigAltitude();
	if (!Requested.IsSet() || !GetWorld())
	{
		return;
	}
	for (TActorIterator<AGaspRig> It(GetWorld()); It; ++It)
	{
		AGaspRig* Rig = *It;
		if (!Rig->HasActorBegunPlay() || PlacedRigs.Contains(Rig))
		{
			continue;
		}
		UGaspScriptedRigMotion* Scripted = Cast<UGaspScriptedRigMotion>(Rig->MotionSource);
		if (!Scripted || UGaspScriptedRigMotion::GetHoldTime() < 0.f)
		{
			continue; // Only rigs held still are moved: a flying rig's height is its simulation's.
		}
		FTransform Placed = Rig->GetPlacedTransform();
		FVector Location = Placed.GetLocation();
		Location.Z = Gasp::Sim::WorldAltitude::WorldZFromGameAltitude(Requested.GetValue());
		Placed.SetLocation(Location);
		Scripted->Start(Placed);
		PlacedRigs.Add(Rig);
		UE_LOG(LogGaspSky, Display, TEXT("GaspSky: moved %s to game %.1f m (world Z %.0f cm)"), *Rig->GetName(), Requested.GetValue(), Location.Z);
	}
}

void AGaspSky::LogCost()
{
	CostMillisecondsSum += FPlatformTime::ToMilliseconds64(RHIGetGPUFrameCycles(0));
	++CostFrames;
	if (CostFrames >= 60)
	{
		UE_LOG(LogGaspSky, Display, TEXT("GaspSky cost: GPU %.3f ms/frame (mean of %d frames), layers hidden %d"),
			CostMillisecondsSum / CostFrames, CostFrames, GaspSkyActorPrivate::CVarSkyHide.GetValueOnGameThread());
		CostFrames = 0;
		CostMillisecondsSum = 0.0;
	}
}
