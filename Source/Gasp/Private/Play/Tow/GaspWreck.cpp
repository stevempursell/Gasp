// A greybox wreck (backlog F10). See GaspWreck.h.

#include "Play/Tow/GaspWreck.h"

#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "UObject/ConstructorHelpers.h"

namespace
{
	// Engine basic shapes: the cube and sphere are 100 cm across, the cylinder 100 cm across and 100 cm tall along Z.
	constexpr float WreckShapeSize = 100.f;

	const FLinearColor WreckFrameColour(0.45f, 0.22f, 0.10f);
	const FLinearColor WreckCanopyColour(0.62f, 0.56f, 0.44f);
	const FLinearColor WreckRopeColour(0.30f, 0.28f, 0.24f);

	const FName WreckColourFrame(TEXT("WreckFrame"));
	const FName WreckColourTank(TEXT("WreckTank"));
	const FName WreckColourCanopy(TEXT("WreckCanopy"));
	const FName WreckColourRope(TEXT("WreckRope"));
}

TArray<FVector> AGaspWreck::GetTankOffsets()
{
	return { FVector(0.f, -70.f, -40.f), FVector(0.f, 70.f, -40.f), FVector(0.f, 0.f, 70.f) };
}

FVector AGaspWreck::GetTankScale()
{
	return FVector(120.f, 120.f, 400.f) / WreckShapeSize;
}

FRotator AGaspWreck::GetTankRotation()
{
	return FRotator(90.f, 0.f, 0.f);
}

FLinearColor AGaspWreck::GetTankColour()
{
	return FLinearColor(0.55f, 0.58f, 0.60f);
}

AGaspWreck::AGaspWreck()
{
	PrimaryActorTick.bCanEverTick = false;

	Root = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));
	Root->SetMobility(EComponentMobility::Movable);
	RootComponent = Root;

	static ConstructorHelpers::FObjectFinder<UStaticMesh> CubeFinder(TEXT("/Engine/BasicShapes/Cube.Cube"));
	static ConstructorHelpers::FObjectFinder<UStaticMesh> CylinderFinder(TEXT("/Engine/BasicShapes/Cylinder.Cylinder"));
	static ConstructorHelpers::FObjectFinder<UStaticMesh> SphereFinder(TEXT("/Engine/BasicShapes/Sphere.Sphere"));
	UStaticMesh* Cube = CubeFinder.Object;
	UStaticMesh* Cylinder = CylinderFinder.Object;
	UStaticMesh* Sphere = SphereFinder.Object;

	// The frame: a 6 x 3 x 3 m box of beams, bent (the far end twisted down), its top beam the hard point at +1.5 m.
	const float HalfL = 300.f;
	const float HalfW = 150.f;
	const float HalfH = 150.f;
	const float Beam = 20.f;
	int32 Index = 0;
	auto FramePart = [&](const FVector& Centre, const FVector& Size, const FRotator& Rotation = FRotator::ZeroRotator)
	{
		AddPart(*FString::Printf(TEXT("Frame%d"), Index++), Cube, Centre, Size / WreckShapeSize, Rotation, WreckColourFrame);
	};
	// Long beams along the four edges (one bent away at the far end).
	FramePart(FVector(0.f, -HalfW, HalfH), FVector(2.f * HalfL, Beam, Beam));
	FramePart(FVector(0.f, HalfW, HalfH), FVector(2.f * HalfL, Beam, Beam));
	FramePart(FVector(0.f, -HalfW, -HalfH), FVector(2.f * HalfL, Beam, Beam));
	FramePart(FVector(-60.f, HalfW, -HalfH - 30.f), FVector(2.f * HalfL - 120.f, Beam, Beam), FRotator(-8.f, 0.f, 0.f));
	// The hard point: a cross beam over the middle.
	FramePart(FVector(0.f, 0.f, HalfH), FVector(Beam * 1.5f, 2.f * HalfW, Beam * 1.5f));
	// End frames and uprights.
	for (const float X : { -HalfL, HalfL })
	{
		FramePart(FVector(X, 0.f, HalfH), FVector(Beam, 2.f * HalfW, Beam));
		FramePart(FVector(X, -HalfW, 0.f), FVector(Beam, Beam, 2.f * HalfH));
	}
	FramePart(FVector(-HalfL, HalfW, 0.f), FVector(Beam, Beam, 2.f * HalfH));

	// The tank cluster, strapped inside.
	int32 TankIndex = 0;
	for (const FVector& Offset : GetTankOffsets())
	{
		AddPart(*FString::Printf(TEXT("Tank%d"), TankIndex++), Cylinder, Offset, GetTankScale(), GetTankRotation(), WreckColourTank);
	}

	// The torn envelope: a slack, flattened dome 14 m across, 7 m above, with a rag hanging off one side, and four
	// shroud lines down to the frame's corners.
	// It hangs off forward and to port, so the grapple line from above comes down past it to the hard point.
	const FVector CanopyCentre(900.f, -900.f, 450.f);
	AddPart(TEXT("Canopy"), Sphere, CanopyCentre, FVector(1400.f, 1200.f, 350.f) / WreckShapeSize, FRotator(0.f, 0.f, 6.f), WreckColourCanopy);
	AddPart(TEXT("CanopyRag"), Cube, CanopyCentre + FVector(450.f, 520.f, -380.f), FVector(500.f, 10.f, 600.f) / WreckShapeSize, FRotator(0.f, 20.f, 12.f), WreckColourCanopy);
	int32 Rope = 0;
	for (const FVector& Corner : { FVector(-HalfL, -HalfW, HalfH), FVector(-HalfL, HalfW, HalfH), FVector(HalfL, -HalfW, HalfH), FVector(HalfL, HalfW, HalfH) })
	{
		const FVector Top = CanopyCentre + FVector(Corner.X * 1.6f, Corner.Y * 2.6f, -150.f);
		const FVector Mid = (Top + Corner) * 0.5f;
		const FVector Along = Top - Corner;
		AddPart(*FString::Printf(TEXT("Shroud%d"), Rope++), Cube, Mid, FVector(Along.Size(), 4.f, 4.f) / WreckShapeSize, Along.Rotation(), WreckColourRope);
	}
}

UStaticMeshComponent* AGaspWreck::AddPart(FName Name, UStaticMesh* Mesh, const FVector& Centre, const FVector& Scale, const FRotator& Rotation, FName Tag)
{
	UStaticMeshComponent* Part = CreateDefaultSubobject<UStaticMeshComponent>(Name);
	Part->SetupAttachment(Root);
	Part->SetMobility(EComponentMobility::Movable);
	Part->SetRelativeLocation(Centre);
	Part->SetRelativeRotation(Rotation);
	Part->SetRelativeScale3D(Scale);
	Part->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Part->SetCanEverAffectNavigation(false);
	Part->SetGenerateOverlapEvents(false);
	Part->ComponentTags.Add(Tag);
	if (Mesh)
	{
		Part->SetStaticMesh(Mesh);
	}
	static ConstructorHelpers::FObjectFinder<UMaterialInterface> MaterialFinder(TEXT("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"));
	if (MaterialFinder.Object)
	{
		Part->SetMaterial(0, MaterialFinder.Object);
	}
	return Part;
}

void AGaspWreck::BeginPlay()
{
	Super::BeginPlay();
	for (UActorComponent* Component : GetComponents())
	{
		UStaticMeshComponent* Mesh = Cast<UStaticMeshComponent>(Component);
		if (!Mesh || !Mesh->GetMaterial(0))
		{
			continue;
		}
		const FLinearColor Colour = Mesh->ComponentHasTag(WreckColourTank) ? GetTankColour()
			: Mesh->ComponentHasTag(WreckColourCanopy) ? WreckCanopyColour
			: Mesh->ComponentHasTag(WreckColourRope) ? WreckRopeColour
			: WreckFrameColour;
		if (UMaterialInstanceDynamic* Instance = Mesh->CreateAndSetMaterialInstanceDynamic(0))
		{
			Instance->SetVectorParameterValue(TEXT("Color"), Colour);
		}
	}
}
