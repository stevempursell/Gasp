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
	if (Forward.IsZero())
	{
		return nullptr;
	}
	// The canister the view ray meets first (F17): an empty one in front hides a full one behind it, as it would the
	// crosshair.
	AGaspO2Canister* Nearest = nullptr;
	double NearestDistance = GaspVitalsTuning::UseReach;
	for (TActorIterator<AGaspO2Canister> It(const_cast<UWorld*>(World)); It; ++It)
	{
		const TOptional<double> Hit = RayHitDistance(It->GetActorTransform(), EyeLocation, Forward, GaspVitalsTuning::CanisterAimSlack);
		if (Hit.IsSet() && Hit.GetValue() <= NearestDistance)
		{
			Nearest = *It;
			NearestDistance = Hit.GetValue();
		}
	}
	return Nearest && !Nearest->IsEmpty() ? Nearest : nullptr;
}

TOptional<double> AGaspO2Canister::RayHitDistance(const FTransform& CanisterTransform, const FVector& Start, const FVector& Direction, double Slack)
{
	// In the canister's own frame it is an upright cylinder: radius Diameter / 2 about its up axis, from its base (z 0)
	// to Height, grown by Slack all round.
	const FVector O = CanisterTransform.InverseTransformPositionNoScale(Start);
	const FVector D = CanisterTransform.InverseTransformVectorNoScale(Direction.GetSafeNormal());
	const double R = Diameter * 0.5 + Slack;
	const double Bottom = -Slack, Top = Height + Slack;
	double Enter = 0.0, Exit = TNumericLimits<double>::Max();

	// The round side: |O.xy + t D.xy| <= R.
	const double A = D.X * D.X + D.Y * D.Y;
	const double B = 2.0 * (O.X * D.X + O.Y * D.Y);
	const double C = O.X * O.X + O.Y * O.Y - R * R;
	if (A < 1e-12)
	{
		if (C > 0.0)
		{
			return {};
		}
	}
	else
	{
		const double Disc = B * B - 4.0 * A * C;
		if (Disc < 0.0)
		{
			return {};
		}
		const double Root = FMath::Sqrt(Disc);
		Enter = FMath::Max(Enter, (-B - Root) / (2.0 * A));
		Exit = FMath::Min(Exit, (-B + Root) / (2.0 * A));
	}

	// The ends: Bottom <= O.z + t D.z <= Top.
	if (FMath::Abs(D.Z) < 1e-12)
	{
		if (O.Z < Bottom || O.Z > Top)
		{
			return {};
		}
	}
	else
	{
		const double T0 = (Bottom - O.Z) / D.Z, T1 = (Top - O.Z) / D.Z;
		Enter = FMath::Max(Enter, FMath::Min(T0, T1));
		Exit = FMath::Min(Exit, FMath::Max(T0, T1));
	}
	if (Enter > Exit)
	{
		return {};
	}
	return Enter;
}
