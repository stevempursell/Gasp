// A greybox oxygen canister (backlog F6). See GaspO2Canister.h.

#include "Play/Vitals/GaspO2Canister.h"

#include "Components/StaticMeshComponent.h"
#include "EngineUtils.h"
#include "Engine/StaticMesh.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "Play/Vitals/GaspVitalsComponent.h"
#include "Play/Vitals/GaspVitalsTuning.h"
#include "UObject/ConstructorHelpers.h"

DEFINE_LOG_CATEGORY_STATIC(LogGaspCanister, Log, All);

namespace
{
	// Medical oxygen green when full; grey when empty.
	const FLinearColor CanisterFullColour(0.05f, 0.55f, 0.15f);
	const FLinearColor CanisterEmptyColour(0.25f, 0.25f, 0.25f);
}

AGaspO2Canister::AGaspO2Canister()
{
	PrimaryActorTick.bCanEverTick = false;

	// The actor's origin is the middle of the canister's base, where it stands on the deck.
	USceneComponent* Base = CreateDefaultSubobject<USceneComponent>(TEXT("Base"));
	Base->SetMobility(EComponentMobility::Movable);
	RootComponent = Base;
	Mesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("Mesh"));
	Mesh->SetupAttachment(Base);
	Mesh->SetMobility(EComponentMobility::Movable);
	// The engine cylinder is 100 cm across and tall with its pivot in the middle.
	Mesh->SetRelativeLocation(FVector(0.f, 0.f, Height * 0.5f));
	static ConstructorHelpers::FObjectFinder<UStaticMesh> CylinderFinder(TEXT("/Engine/BasicShapes/Cylinder.Cylinder"));
	static ConstructorHelpers::FObjectFinder<UMaterialInterface> MaterialFinder(TEXT("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"));
	if (CylinderFinder.Succeeded())
	{
		Mesh->SetStaticMesh(CylinderFinder.Object);
	}
	if (MaterialFinder.Succeeded())
	{
		Mesh->SetMaterial(0, MaterialFinder.Object);
	}
	Mesh->SetRelativeScale3D(FVector(Diameter, Diameter, Height) / 100.f);
	// Greybox: nothing to bump into, so it never shoves a player on the moving deck.
	Mesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Mesh->SetGenerateOverlapEvents(false);
	Mesh->SetCanEverAffectNavigation(false);

	OxygenKg = GaspVitalsTuning::CanisterOxygen;
}

void AGaspO2Canister::BeginPlay()
{
	Super::BeginPlay();
	UpdateColour();
}

double AGaspO2Canister::UseOn(UGaspVitalsComponent& Vitals)
{
	if (IsEmpty())
	{
		return 0.0;
	}
	const double Moved = Vitals.AddOxygen(OxygenKg);
	OxygenKg = FMath::Max(0.0, OxygenKg - Moved);
	if (OxygenKg < 1e-9)
	{
		OxygenKg = 0.0;
	}
	UE_LOG(LogGaspCanister, Log, TEXT("Canister %s: gave %.3f kg of oxygen, %.3f kg left"), *GetName(), Moved, OxygenKg);
	UpdateColour();
	return Moved;
}

void AGaspO2Canister::UpdateColour()
{
	if (!Mesh || !Mesh->GetMaterial(0))
	{
		return;
	}
	UMaterialInstanceDynamic* Instance = Cast<UMaterialInstanceDynamic>(Mesh->GetMaterial(0));
	if (!Instance)
	{
		Instance = Mesh->CreateAndSetMaterialInstanceDynamic(0);
	}
	if (Instance)
	{
		Instance->SetVectorParameterValue(TEXT("Color"), IsEmpty() ? CanisterEmptyColour : CanisterFullColour);
	}
}

AGaspO2Canister* AGaspO2Canister::FindInReach(const UWorld* World, const FVector& EyeLocation, const FVector& ViewDirection)
{
	if (!World)
	{
		return nullptr;
	}
	const FVector Forward = ViewDirection.GetSafeNormal();
	AGaspO2Canister* Best = nullptr;
	double BestDistance = GaspVitalsTuning::UseReach;
	for (TActorIterator<AGaspO2Canister> It(const_cast<UWorld*>(World)); It; ++It)
	{
		if (It->IsEmpty())
		{
			continue;
		}
		// Aim at the canister's middle.
		const FVector Centre = It->GetActorLocation() + It->GetActorUpVector() * (Height * 0.5f);
		const FVector ToCanister = Centre - EyeLocation;
		const double Distance = ToCanister.Size();
		if (Distance > BestDistance || (ToCanister / FMath::Max(Distance, 1.0) | Forward) < GaspVitalsTuning::UseConeCosine)
		{
			continue;
		}
		Best = *It;
		BestDistance = Distance;
	}
	return Best;
}
