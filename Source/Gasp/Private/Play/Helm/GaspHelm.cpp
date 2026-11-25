// The helm (backlog F9). See GaspHelm.h.

#include "Play/Helm/GaspHelm.h"

#include "Components/StaticMeshComponent.h"
#include "EngineUtils.h"
#include "Engine/StaticMesh.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "Play/Rig/GaspRig.h"
#include "Play/Vitals/GaspVitalsTuning.h"
#include "UObject/ConstructorHelpers.h"

namespace
{
	// The engine cube is 100 cm on a side with its pivot in the middle.
	constexpr float HelmCubeSize = 100.f;

	const FLinearColor HelmSeatColour(0.10f, 0.22f, 0.45f);
	const FLinearColor HelmConsoleColour(0.30f, 0.32f, 0.35f);
	const FLinearColor HelmPanelColour(0.95f, 0.55f, 0.05f);
}

AGaspHelm::AGaspHelm()
{
	PrimaryActorTick.bCanEverTick = false;

	USceneComponent* Base = CreateDefaultSubobject<USceneComponent>(TEXT("Base"));
	Base->SetMobility(EComponentMobility::Movable);
	RootComponent = Base;

	// Seat, backrest, and a console with a sloped-looking panel on top, all in the helm's frame.
	AddBox(TEXT("Seat"), FVector(0.f, 0.f, SeatHeight * 0.5f), FVector(25.f, 25.f, SeatHeight * 0.5f), HelmSeatColour);
	AddBox(TEXT("Backrest"), FVector(-22.f, 0.f, SeatHeight + 35.f), FVector(4.f, 25.f, 35.f), HelmSeatColour);
	AddBox(TEXT("Console"), FVector(ConsoleAhead, 0.f, 45.f), FVector(15.f, 40.f, 45.f), HelmConsoleColour);
	AddBox(TEXT("Panel"), FVector(ConsoleAhead - 8.f, 0.f, 95.f), FVector(10.f, 38.f, 5.f), HelmPanelColour);
}

UStaticMeshComponent* AGaspHelm::AddBox(FName Name, const FVector& Centre, const FVector& HalfSize, const FLinearColor& Colour)
{
	static ConstructorHelpers::FObjectFinder<UStaticMesh> CubeFinder(TEXT("/Engine/BasicShapes/Cube.Cube"));
	static ConstructorHelpers::FObjectFinder<UMaterialInterface> MaterialFinder(TEXT("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"));
	UStaticMeshComponent* Mesh = CreateDefaultSubobject<UStaticMeshComponent>(Name);
	Mesh->SetupAttachment(RootComponent);
	Mesh->SetMobility(EComponentMobility::Movable);
	Mesh->SetRelativeLocation(Centre);
	Mesh->SetRelativeScale3D(HalfSize * 2.f / HelmCubeSize);
	if (CubeFinder.Succeeded())
	{
		Mesh->SetStaticMesh(CubeFinder.Object);
	}
	if (MaterialFinder.Succeeded())
	{
		Mesh->SetMaterial(0, MaterialFinder.Object);
	}
	// Greybox: nothing to bump into, so it never shoves a player on the moving deck (as the canisters).
	Mesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Mesh->SetGenerateOverlapEvents(false);
	Mesh->SetCanEverAffectNavigation(false);
	Boxes.Add(Mesh);
	BoxColours.Add(Colour);
	return Mesh;
}

void AGaspHelm::BeginPlay()
{
	Super::BeginPlay();
	for (int32 Index = 0; Index < Boxes.Num(); ++Index)
	{
		if (Boxes[Index] && Boxes[Index]->GetMaterial(0))
		{
			if (UMaterialInstanceDynamic* Instance = Boxes[Index]->CreateAndSetMaterialInstanceDynamic(0))
			{
				Instance->SetVectorParameterValue(TEXT("Color"), BoxColours[Index]);
			}
		}
	}
}

FBox AGaspHelm::GetFootprint()
{
	return FBox(FVector(-30.f, -45.f, 0.f), FVector(ConsoleAhead + 20.f, 45.f, 120.f));
}

FVector AGaspHelm::GetSeatedCapsuleOffset(float CapsuleHalfHeight)
{
	// Sitting: hips on the seat, so the capsule's centre is about a third of its height above the seat.
	return FVector(0.f, 0.f, SeatHeight + CapsuleHalfHeight * 0.6f);
}

FVector AGaspHelm::GetAimPoint() const
{
	return GetActorTransform().TransformPosition(FVector(ConsoleAhead, 0.f, 60.f));
}

AGaspRig* AGaspHelm::GetRig() const
{
	return Cast<AGaspRig>(GetOwner());
}

AGaspHelm* AGaspHelm::FindInReach(const UWorld* World, const FVector& EyeLocation, const FVector& ViewDirection)
{
	if (!World)
	{
		return nullptr;
	}
	const FVector Forward = ViewDirection.GetSafeNormal();
	AGaspHelm* Best = nullptr;
	double BestDistance = GaspVitalsTuning::UseReach;
	for (TActorIterator<AGaspHelm> It(const_cast<UWorld*>(World)); It; ++It)
	{
		// The console or the seat, whichever is nearer the line of sight.
		for (const FVector& Point : { It->GetAimPoint(), It->GetActorTransform().TransformPosition(FVector(0.f, 0.f, SeatHeight)) })
		{
			const FVector ToPoint = Point - EyeLocation;
			const double Distance = ToPoint.Size();
			if (Distance > BestDistance || (ToPoint / FMath::Max(Distance, 1.0) | Forward) < GaspVitalsTuning::UseConeCosine)
			{
				continue;
			}
			Best = *It;
			BestDistance = Distance;
		}
	}
	return Best;
}
