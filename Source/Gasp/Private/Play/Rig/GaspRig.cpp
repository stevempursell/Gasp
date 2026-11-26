// The greybox rig (backlog F5). See GaspRig.h.

#include "Play/Rig/GaspRig.h"

#include "Components/BoxComponent.h"
#include "Components/StaticMeshComponent.h"
#include "EngineUtils.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "Play/Build/GaspRigBuildComponent.h"
#include "Play/Helm/GaspHelm.h"
#include "Play/Rig/GaspRigMotionSource.h"
#include "Play/Rig/GaspRigSimComponent.h"
#include "Play/Tow/GaspTowComponent.h"
#include "Play/Vitals/GaspO2Canister.h"
#include "UObject/ConstructorHelpers.h"

namespace
{
	// The engine cube is 100 cm on a side with its pivot in the middle.
	constexpr float CubeSize = 100.f;

	// Greybox colours, set on the basic shape material's "Color" parameter at play.
	const FLinearColor DeckColour(0.18f, 0.19f, 0.20f);
	const FLinearColor RailColour(0.85f, 0.62f, 0.05f);
	const FLinearColor CabinColour(0.55f, 0.60f, 0.66f);
	const FLinearColor ClipColour(0.90f, 0.25f, 0.05f);
	const FLinearColor EnvelopeColour(0.80f, 0.74f, 0.62f);

	const FName ColourTag(TEXT("GaspColour"));
}

AGaspRig::AGaspRig()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.TickGroup = TG_PrePhysics;

	DeckRoot = CreateDefaultSubobject<USceneComponent>(TEXT("DeckRoot"));
	DeckRoot->SetMobility(EComponentMobility::Movable);
	RootComponent = DeckRoot;

	MotionSource = CreateDefaultSubobject<UGaspScriptedRigMotion>(TEXT("MotionSource"));
	Build = CreateDefaultSubobject<UGaspRigBuildComponent>(TEXT("Build"));
	RigSim = CreateDefaultSubobject<UGaspRigSimComponent>(TEXT("RigSim"));
	Tow = CreateDefaultSubobject<UGaspTowComponent>(TEXT("Tow"));

	static ConstructorHelpers::FObjectFinder<UStaticMesh> CubeFinder(TEXT("/Engine/BasicShapes/Cube.Cube"));
	static ConstructorHelpers::FObjectFinder<UMaterialInterface> MaterialFinder(TEXT("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"));
	UMaterialInterface* Material = MaterialFinder.Object;

	const float HalfL = DeckLength * 0.5f;
	const float HalfW = DeckWidth * 0.5f;

	// Deck: collision and its look.
	AddCollisionBox(TEXT("DeckCollision"), FVector(0.f, 0.f, -DeckThickness * 0.5f), FVector(HalfL, HalfW, DeckThickness * 0.5f));
	AddVisualBox(TEXT("DeckFloor"), FVector(0.f, 0.f, -DeckThickness * 0.5f), FVector(HalfL, HalfW, DeckThickness * 0.5f), Material)
		->ComponentTags.Add(TEXT("Deck"));

	// Railings: a solid collision panel on every edge (so nobody slips between the rails), with a top rail, a mid
	// rail and posts every 2 m to look at. The port side has a 2 m gate near the stern.
	constexpr float PanelHalfThick = 5.f;
	const float PanelZ = RailHeight * 0.5f;
	struct FRailRun { FName Name; FVector From; FVector To; };
	const TArray<FRailRun> Runs = {
		{ TEXT("RailBow"), FVector(HalfL, -HalfW, 0.f), FVector(HalfL, HalfW, 0.f) },
		{ TEXT("RailStern"), FVector(-HalfL, -HalfW, 0.f), FVector(-HalfL, HalfW, 0.f) },
		{ TEXT("RailStarboard"), FVector(-HalfL, HalfW, 0.f), FVector(HalfL, HalfW, 0.f) },
		{ TEXT("RailPortAft"), FVector(-HalfL, -HalfW, 0.f), FVector(GateFromX, -HalfW, 0.f) },
		{ TEXT("RailPortFore"), FVector(GateToX, -HalfW, 0.f), FVector(HalfL, -HalfW, 0.f) },
	};
	for (const FRailRun& Run : Runs)
	{
		const FVector Mid = (Run.From + Run.To) * 0.5f;
		const FVector Span = Run.To - Run.From;
		const bool bAlongX = FMath::Abs(Span.X) > FMath::Abs(Span.Y);
		const float HalfLen = Span.Size() * 0.5f;
		// Keep the panel just inside the deck edge.
		const FVector Inset = bAlongX ? FVector(0.f, -FMath::Sign(Mid.Y) * PanelHalfThick, 0.f) : FVector(-FMath::Sign(Mid.X) * PanelHalfThick, 0.f, 0.f);
		const FVector PanelHalf = bAlongX ? FVector(HalfLen, PanelHalfThick, PanelZ) : FVector(PanelHalfThick, HalfLen, PanelZ);
		AddCollisionBox(*(Run.Name.ToString() + TEXT("Collision")), Mid + Inset + FVector(0.f, 0.f, PanelZ), PanelHalf);

		const FVector RailHalf = bAlongX ? FVector(HalfLen, 3.f, 3.f) : FVector(3.f, HalfLen, 3.f);
		AddVisualBox(*(Run.Name.ToString() + TEXT("Top")), Mid + Inset + FVector(0.f, 0.f, RailHeight - 3.f), RailHalf, Material)->ComponentTags.Add(TEXT("Rail"));
		AddVisualBox(*(Run.Name.ToString() + TEXT("Mid")), Mid + Inset + FVector(0.f, 0.f, RailHeight * 0.5f), RailHalf, Material)->ComponentTags.Add(TEXT("Rail"));

		const int32 Posts = FMath::Max(1, FMath::RoundToInt(HalfLen * 2.f / 200.f));
		for (int32 Index = 0; Index <= Posts; ++Index)
		{
			const FVector At = FMath::Lerp(Run.From, Run.To, (float)Index / Posts) + Inset + FVector(0.f, 0.f, RailHeight * 0.5f);
			AddVisualBox(*FString::Printf(TEXT("%sPost%d"), *Run.Name.ToString(), Index), At, FVector(3.f, 3.f, RailHeight * 0.5f), Material)
				->ComponentTags.Add(TEXT("Rail"));
		}
	}

	// Cabin: a 4 x 3.5 x 2.6 m box towards the bow.
	const FVector CabinCentre(650.f, 0.f, 130.f);
	const FVector CabinHalf(200.f, 175.f, 130.f);
	AddCollisionBox(TEXT("CabinCollision"), CabinCentre, CabinHalf);
	AddVisualBox(TEXT("Cabin"), CabinCentre, CabinHalf, Material)->ComponentTags.Add(TEXT("Cabin"));

	// The tether's clip point: a small plate on the deck. It is placed in BeginPlay, from ClipPointLocal.
	AddVisualBox(TEXT("ClipPoint"), ClipPointLocal + FVector(0.f, 0.f, 2.f), FVector(15.f, 15.f, 2.f), Material)->ComponentTags.Add(TEXT("Clip"));

	if (CubeFinder.Succeeded())
	{
		for (UActorComponent* Component : GetComponents())
		{
			if (UStaticMeshComponent* Mesh = Cast<UStaticMeshComponent>(Component))
			{
				Mesh->SetStaticMesh(CubeFinder.Object);
			}
		}
	}

	// F9: the greybox envelope, where the simulation has it, hidden until the helm's outside camera shows it.
	static ConstructorHelpers::FObjectFinder<UStaticMesh> SphereFinder(TEXT("/Engine/BasicShapes/Sphere.Sphere"));
	const Gasp::Sim::FEnvelopeConfig& EnvelopeConfig = RigSim->GetSim().GetBuoyancy().GetEnvelope();
	const double EnvelopeRadiusCm = FMath::Pow(3.0 * EnvelopeConfig.Volume / (4.0 * UE_DOUBLE_PI), 1.0 / 3.0) * 100.0;
	Envelope = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("Envelope"));
	Envelope->SetupAttachment(DeckRoot);
	Envelope->SetMobility(EComponentMobility::Movable);
	Envelope->SetRelativeLocation(EnvelopeConfig.CentreOfLift * 100.0);
	// The engine sphere is 100 cm across.
	Envelope->SetRelativeScale3D(FVector(2.0 * EnvelopeRadiusCm / CubeSize));
	Envelope->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Envelope->SetCanEverAffectNavigation(false);
	Envelope->SetGenerateOverlapEvents(false);
	Envelope->SetCastShadow(false);
	Envelope->ComponentTags.Add(TEXT("Envelope"));
	if (SphereFinder.Succeeded())
	{
		Envelope->SetStaticMesh(SphereFinder.Object);
	}
	if (Material)
	{
		Envelope->SetMaterial(0, Material);
	}
	Envelope->SetVisibility(false);
}

void AGaspRig::SetEnvelopeShown(bool bShown)
{
	if (Envelope)
	{
		Envelope->SetVisibility(bShown);
	}
}

bool AGaspRig::IsEnvelopeShown() const
{
	return Envelope && Envelope->IsVisible();
}

void AGaspRig::PlaceHelm()
{
	if (!GetWorld() || !GetWorld()->IsGameWorld() || Helm)
	{
		return;
	}
	FActorSpawnParameters Params;
	Params.Owner = this;
	Params.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
	Helm = GetWorld()->SpawnActor<AGaspHelm>(AGaspHelm::StaticClass(), FTransform(GetDeckTransform().GetRotation(), DeckToWorld(HelmSpot)), Params);
	if (Helm)
	{
		// Ride the deck.
		Helm->AttachToComponent(DeckRoot, FAttachmentTransformRules::KeepWorldTransform);
	}
}

UBoxComponent* AGaspRig::AddCollisionBox(FName Name, const FVector& Centre, const FVector& HalfSize)
{
	UBoxComponent* Box = CreateDefaultSubobject<UBoxComponent>(Name);
	Box->SetupAttachment(DeckRoot);
	Box->SetMobility(EComponentMobility::Movable);
	Box->SetRelativeLocation(Centre);
	Box->InitBoxExtent(HalfSize);
	Box->SetCollisionProfileName(UCollisionProfile::BlockAll_ProfileName);
	Box->SetCanEverAffectNavigation(false);
	Box->SetHiddenInGame(true);
	Box->bReturnMaterialOnMove = false;
	return Box;
}

UStaticMeshComponent* AGaspRig::AddVisualBox(FName Name, const FVector& Centre, const FVector& HalfSize, UMaterialInterface* Material)
{
	UStaticMeshComponent* Mesh = CreateDefaultSubobject<UStaticMeshComponent>(Name);
	Mesh->SetupAttachment(DeckRoot);
	Mesh->SetMobility(EComponentMobility::Movable);
	Mesh->SetRelativeLocation(Centre);
	Mesh->SetRelativeScale3D(HalfSize * 2.f / CubeSize);
	Mesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Mesh->SetCanEverAffectNavigation(false);
	Mesh->SetGenerateOverlapEvents(false);
	if (Material)
	{
		Mesh->SetMaterial(0, Material);
	}
	return Mesh;
}

void AGaspRig::BeginPlay()
{
	Super::BeginPlay();

	// Greybox colours, so the deck, rails, cabin and clip read apart.
	for (UActorComponent* Component : GetComponents())
	{
		UStaticMeshComponent* Mesh = Cast<UStaticMeshComponent>(Component);
		if (!Mesh || !Mesh->GetMaterial(0))
		{
			continue;
		}
		if (Mesh->GetFName() == TEXT("ClipPoint"))
		{
			Mesh->SetRelativeLocation(ClipPointLocal + FVector(0.f, 0.f, 2.f));
		}
		const FLinearColor Colour = Mesh->ComponentHasTag(TEXT("Rail")) ? RailColour
			: Mesh->ComponentHasTag(TEXT("Cabin")) ? CabinColour
			: Mesh->ComponentHasTag(TEXT("Clip")) ? ClipColour
			: Mesh->ComponentHasTag(TEXT("Envelope")) ? EnvelopeColour
			: DeckColour;
		if (UMaterialInstanceDynamic* Instance = Mesh->CreateAndSetMaterialInstanceDynamic(0))
		{
			Instance->SetVectorParameterValue(TEXT("Color"), Colour);
		}
	}

	StartMotion();
	PlaceO2Canisters();
	PlaceHelm();
	if (GetWorld() && GetWorld()->IsGameWorld() && RigSim->IsFlying())
	{
		RigSim->PlaceStarterPieces();
	}
}

void AGaspRig::PlaceO2Canisters()
{
	if (!GetWorld() || !GetWorld()->IsGameWorld() || !O2Canisters.IsEmpty())
	{
		return;
	}
	for (const FVector& Spot : O2CanisterSpots)
	{
		FActorSpawnParameters Params;
		Params.Owner = this;
		Params.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
		AGaspO2Canister* Canister = GetWorld()->SpawnActor<AGaspO2Canister>(AGaspO2Canister::StaticClass(), FTransform(GetDeckTransform().GetRotation(), DeckToWorld(Spot)), Params);
		if (Canister)
		{
			// Ride the deck.
			Canister->AttachToComponent(DeckRoot, FAttachmentTransformRules::KeepWorldTransform);
			O2Canisters.Add(Canister);
		}
	}
}

void AGaspRig::PostInitializeComponents()
{
	Super::PostInitializeComponents();
	// Take up the motion's starting pose before any player spawns, so spawn points can be carried to it.
	// Only in a game: in the editor the rig stays where it is placed.
	if (GetWorld() && GetWorld()->IsGameWorld())
	{
		StartMotion();
	}
}

void AGaspRig::StartMotion()
{
	if (bStarted)
	{
		return;
	}
	// F8: a game rig flies on its simulation, unless told not to or held for a capture of the scripted motion.
	if (bUseSimulation && GetWorld() && GetWorld()->IsGameWorld() && UGaspScriptedRigMotion::GetHoldTime() < 0.f)
	{
		MotionSource = NewObject<UGaspSimRigMotion>(this, TEXT("SimMotionSource"));
	}
	if (!MotionSource)
	{
		MotionSource = NewObject<UGaspScriptedRigMotion>(this, TEXT("MotionSource"));
	}
	PlacedTransform = GetDeckTransform();
	MotionSource->Start(PlacedTransform);
	MotionSource->Advance(0.f);
	SetActorTransform(MotionSource->GetDeckTransform(), false, nullptr, ETeleportType::TeleportPhysics);
	bStarted = true;
}

bool AGaspRig::WasPlacedOver(const FVector& WorldPoint, float Margin) const
{
	return IsOverDeck(PlacedTransform.InverseTransformPosition(WorldPoint), Margin);
}

FTransform AGaspRig::CarryFromPlaced(const FTransform& PlacedWorldTransform) const
{
	FTransform Local = PlacedWorldTransform.GetRelativeTransform(PlacedTransform);
	FTransform Now = Local * GetDeckTransform();
	Now.SetRotation(FRotator(0.f, Now.Rotator().Yaw, 0.f).Quaternion());
	Now.SetScale3D(PlacedWorldTransform.GetScale3D());
	return Now;
}

void AGaspRig::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);
	StepRig(DeltaSeconds);
}

void AGaspRig::StepRig(float DeltaSeconds)
{
	if (!MotionSource || !bStarted || DeltaSeconds <= 0.f)
	{
		return;
	}

	// The simulation first (plumbing, and the flight when it flies), so the source reads this frame's state.
	RigSim->AdvanceSim(DeltaSeconds);
	MotionSource->Advance(DeltaSeconds);
	const FTransform Target = MotionSource->GetDeckTransform();

	// Smooth towards the source: exponential, so it never overshoots. The source is only read.
	const FTransform Old = GetDeckTransform();
	const float Alpha = SmoothingTime > 0.f ? 1.f - FMath::Exp(-DeltaSeconds / SmoothingTime) : 1.f;
	const FVector NewLocation = FMath::Lerp(Old.GetLocation(), Target.GetLocation(), (double)Alpha);
	const FQuat NewRotation = FQuat::Slerp(Old.GetRotation(), Target.GetRotation(), Alpha).GetNormalized();

	SetActorLocationAndRotation(NewLocation, NewRotation, false, nullptr, ETeleportType::None);

	LinearVelocity = (NewLocation - Old.GetLocation()) / DeltaSeconds;
	const FQuat Delta = (NewRotation * Old.GetRotation().Inverse()).GetNormalized();
	FVector Axis;
	float Angle;
	Delta.ToAxisAndAngle(Axis, Angle);
	if (Angle > UE_PI)
	{
		Angle -= UE_TWO_PI;
	}
	AngularVelocity = Axis * (Angle / DeltaSeconds);

	// Characters standing on the rig read this when they jump or step off, so they keep the rig's speed.
	DeckRoot->ComponentVelocity = LinearVelocity;
}

FTransform AGaspRig::GetDeckTransform() const
{
	FTransform Transform = GetActorTransform();
	Transform.SetScale3D(FVector::OneVector);
	return Transform;
}

FVector AGaspRig::DeckToWorld(const FVector& LocalPoint) const
{
	return GetDeckTransform().TransformPosition(LocalPoint);
}

FVector AGaspRig::WorldToDeck(const FVector& WorldPoint) const
{
	return GetDeckTransform().InverseTransformPosition(WorldPoint);
}

bool AGaspRig::IsOverDeck(const FVector& LocalPoint, float Margin)
{
	return FMath::Abs(LocalPoint.X) <= DeckLength * 0.5f + Margin && FMath::Abs(LocalPoint.Y) <= DeckWidth * 0.5f + Margin;
}

FVector AGaspRig::GetPointVelocity(const FVector& WorldPoint) const
{
	return LinearVelocity + (AngularVelocity ^ (WorldPoint - GetActorLocation()));
}

TArray<FBox> AGaspRig::GetBuildObstacles() const
{
	TArray<FBox> Boxes;
	for (const UActorComponent* Component : GetComponents())
	{
		const UBoxComponent* Box = Cast<UBoxComponent>(Component);
		if (!Box || Box->GetAttachParent() != DeckRoot || Box->GetFName() == TEXT("DeckCollision"))
		{
			continue;
		}
		const FVector Centre = Box->GetRelativeLocation();
		const FVector Extent = Box->GetUnscaledBoxExtent();
		Boxes.Add(FBox(Centre - Extent, Centre + Extent));
	}
	// Oxygen canisters: a 40 cm square, 70 cm high, around each one's base.
	for (const AGaspO2Canister* Canister : O2Canisters)
	{
		if (Canister)
		{
			const FVector Base = WorldToDeck(Canister->GetActorLocation());
			Boxes.Add(FBox(Base + FVector(-20.f, -20.f, 0.f), Base + FVector(20.f, 20.f, 70.f)));
		}
	}
	// The helm (F9): its seat and console.
	if (Helm)
	{
		const FTransform HelmToDeck = Helm->GetActorTransform().GetRelativeTransform(GetDeckTransform());
		Boxes.Add(AGaspHelm::GetFootprint().TransformBy(HelmToDeck));
	}
	return Boxes;
}

void AGaspRig::SetPointMass(int32 Key, const FVector& DeckLocation, double Kg)
{
	FPointMass& Mass = PointMasses.FindOrAdd(Key);
	Mass.DeckLocation = DeckLocation;
	Mass.Kg = Kg;
}

void AGaspRig::RemovePointMass(int32 Key)
{
	PointMasses.Remove(Key);
}

double AGaspRig::GetAddedMassKg() const
{
	double Kg = 0.0;
	for (const TPair<int32, FPointMass>& Pair : PointMasses)
	{
		Kg += Pair.Value.Kg;
	}
	return Kg;
}

AGaspRig* AGaspRig::FindNearestRig(const UWorld* World, const FVector& Point)
{
	AGaspRig* Best = nullptr;
	double BestDistSq = TNumericLimits<double>::Max();
	if (!World)
	{
		return nullptr;
	}
	for (TActorIterator<AGaspRig> It(const_cast<UWorld*>(World)); It; ++It)
	{
		const double DistSq = FVector::DistSquared(It->GetActorLocation(), Point);
		if (DistSq < BestDistSq)
		{
			BestDistSq = DistSq;
			Best = *It;
		}
	}
	return Best;
}
