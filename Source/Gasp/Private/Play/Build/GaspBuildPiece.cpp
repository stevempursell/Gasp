// Building on the rig (backlog F7): a placed piece or a ghost. See GaspBuildPiece.h.

#include "Play/Build/GaspBuildPiece.h"

#include "Components/BoxComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"

const FLinearColor AGaspBuildPiece::GhostValidColour(0.10f, 0.85f, 0.20f);
const FLinearColor AGaspBuildPiece::GhostInvalidColour(0.90f, 0.08f, 0.05f);

namespace
{
	// The engine's basic shapes are 100 cm across with their pivot in the middle.
	constexpr float PieceBasicShapeSize = 100.f;

	const FLinearColor PieceValveOpenColour(0.10f, 0.75f, 0.15f);
	const FLinearColor PieceValveClosedColour(0.85f, 0.10f, 0.05f);

	UStaticMesh* PieceMeshFor(EGaspPieceShape Shape)
	{
		switch (Shape)
		{
		case EGaspPieceShape::Cylinder: return LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cylinder.Cylinder"));
		case EGaspPieceShape::Cone: return LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cone.Cone"));
		default: return LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cube.Cube"));
		}
	}
}

AGaspBuildPiece::AGaspBuildPiece()
{
	PrimaryActorTick.bCanEverTick = false;

	PieceRoot = CreateDefaultSubobject<USceneComponent>(TEXT("PieceRoot"));
	PieceRoot->SetMobility(EComponentMobility::Movable);
	RootComponent = PieceRoot;

	Collision = CreateDefaultSubobject<UBoxComponent>(TEXT("Collision"));
	Collision->SetupAttachment(PieceRoot);
	Collision->SetMobility(EComponentMobility::Movable);
	Collision->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Collision->SetCanEverAffectNavigation(false);
	Collision->SetHiddenInGame(true);
}

void AGaspBuildPiece::Build(const FGaspPieceDef& Def, bool bInGhost)
{
	PieceId = Def.Id;
	bGhost = bInGhost;

	Collision->SetRelativeLocation(Def.Bounds.GetCenter());
	Collision->SetBoxExtent(Def.Bounds.GetExtent());
	if (!bGhost)
	{
		// Placed pieces block like the deck: the player walks on frames and around pipes and machines.
		Collision->SetCollisionProfileName(UCollisionProfile::BlockAll_ProfileName);
	}

	// F19: the engine's head swings about the piece's vertical axis, and its propeller spins about the head's X axis.
	auto MakePivot = [this](const TCHAR* Name, USceneComponent* Parent, const FVector& Location)
	{
		USceneComponent* Pivot = NewObject<USceneComponent>(this, Name);
		Pivot->SetMobility(EComponentMobility::Movable);
		Pivot->SetupAttachment(Parent);
		Pivot->SetRelativeLocation(Location);
		Pivot->RegisterComponent();
		AddInstanceComponent(Pivot);
		return Pivot;
	};
	if (Def.Shapes.ContainsByPredicate([](const FGaspPieceShapeDef& Shape) { return Shape.bSwivel; }))
	{
		Swivel = MakePivot(TEXT("Swivel"), PieceRoot, FVector::ZeroVector);
	}
	if (Swivel && Def.Shapes.ContainsByPredicate([](const FGaspPieceShapeDef& Shape) { return Shape.bSpin; }))
	{
		Spinner = MakePivot(TEXT("Spinner"), Swivel, Def.SpinHub);
	}

	UMaterialInterface* BaseMaterial = LoadObject<UMaterialInterface>(nullptr, TEXT("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"));
	for (int32 Index = 0; Index < Def.Shapes.Num(); ++Index)
	{
		const FGaspPieceShapeDef& Shape = Def.Shapes[Index];
		UStaticMeshComponent* Mesh = NewObject<UStaticMeshComponent>(this, *FString::Printf(TEXT("Shape%d"), Index));
		Mesh->SetMobility(EComponentMobility::Movable);
		const bool bSpins = Shape.bSpin && Spinner;
		Mesh->SetupAttachment(bSpins ? Spinner.Get() : Shape.bSwivel && Swivel ? Swivel.Get() : PieceRoot.Get());
		Mesh->SetStaticMesh(PieceMeshFor(Shape.Shape));
		Mesh->SetRelativeLocation(bSpins ? Shape.Centre - Def.SpinHub : Shape.Centre);
		Mesh->SetRelativeRotation(Shape.Rotation);
		Mesh->SetRelativeScale3D(Shape.Size / PieceBasicShapeSize);
		Mesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		Mesh->SetCanEverAffectNavigation(false);
		Mesh->SetGenerateOverlapEvents(false);
		Mesh->SetCastShadow(!bGhost);
		Mesh->RegisterComponent();
		AddInstanceComponent(Mesh);
		if (BaseMaterial)
		{
			Mesh->SetMaterial(0, BaseMaterial);
			if (UMaterialInstanceDynamic* Instance = Mesh->CreateAndSetMaterialInstanceDynamic(0))
			{
				Instance->SetVectorParameterValue(TEXT("Color"), bGhost ? GhostValidColour : Shape.Colour);
				Materials.Add(Instance);
				if (Shape.bIndicator)
				{
					IndicatorMaterials.Add(Instance);
				}
			}
		}
	}
}

void AGaspBuildPiece::SetGhostValid(bool bValid)
{
	for (UMaterialInstanceDynamic* Instance : Materials)
	{
		Instance->SetVectorParameterValue(TEXT("Color"), bValid ? GhostValidColour : GhostInvalidColour);
	}
}

void AGaspBuildPiece::SetSwivelYaw(float Degrees)
{
	if (Swivel)
	{
		Swivel->SetRelativeRotation(FRotator(0.f, Degrees, 0.f));
	}
}

float AGaspBuildPiece::GetSwivelYaw() const
{
	return Swivel ? Swivel->GetRelativeRotation().Yaw : 0.f;
}

void AGaspBuildPiece::AddSpin(float Degrees)
{
	if (Spinner && Degrees != 0.f)
	{
		Spinner->SetRelativeRotation(FRotator(0.f, 0.f, FRotator::NormalizeAxis(Spinner->GetRelativeRotation().Roll + Degrees)));
	}
}

void AGaspBuildPiece::SetIndicatorOn(bool bOn)
{
	if (bGhost)
	{
		return;
	}
	for (UMaterialInstanceDynamic* Instance : IndicatorMaterials)
	{
		Instance->SetVectorParameterValue(TEXT("Color"), bOn ? PieceValveOpenColour : PieceValveClosedColour);
	}
}
