// The rig's salvage tow in the world (backlog F10). See GaspTowComponent.h.

#include "Play/Tow/GaspTowComponent.h"

#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "HAL/IConsoleManager.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "Play/Build/GaspRigBuildComponent.h"
#include "Play/Rig/GaspRig.h"
#include "Play/Rig/GaspRigSimComponent.h"
#include "Play/Tow/GaspWreck.h"
#include "Sim/GaspWorldAltitude.h"

DEFINE_LOG_CATEGORY_STATIC(LogGaspTow, Log, All);

namespace
{
	TAutoConsoleVariable<float> CVarGaspTowDemo(
		TEXT("gasp.Tow.Demo"),
		0.f,
		TEXT("Seconds: at start, puts a wreck abeam to starboard, fires the grapple at it and runs the rig's simulation that far ahead with altitude hold on (the tow capture). 0 (the default) does nothing."),
		ECVF_Default);

	/** Runs a function on every rig's tow in a world, and logs what it says. */
	void TowForEachRig(UWorld* World, TFunctionRef<FString(UGaspTowComponent&)> Action)
	{
		if (!World)
		{
			UE_LOG(LogGaspTow, Display, TEXT("No world: run this in a game."));
			return;
		}
		for (TActorIterator<AGaspRig> It(World); It; ++It)
		{
			if (UGaspTowComponent* Tow = It->GetTow())
			{
				UE_LOG(LogGaspTow, Display, TEXT("%s: %s"), *It->GetName(), *Action(*Tow));
			}
		}
	}

	const TCHAR* TowResultText(Gasp::Sim::EGrappleResult Result)
	{
		using Gasp::Sim::EGrappleResult;
		switch (Result)
		{
		case EGrappleResult::Hit: return TEXT("hit");
		case EGrappleResult::OutOfRange: return TEXT("missed: out of range");
		case EGrappleResult::OffAim: return TEXT("missed: off aim");
		case EGrappleResult::NoWreck: return TEXT("nothing to fire at");
		case EGrappleResult::LineOut: return TEXT("the line is already out");
		default: return TEXT("?");
		}
	}

	const TCHAR* TowEventText(Gasp::Sim::ETowEvent Event)
	{
		using Gasp::Sim::ETowEvent;
		switch (Event)
		{
		case ETowEvent::Hit: return TEXT("grapple fast");
		case ETowEvent::Missed: return TEXT("grapple missed");
		case ETowEvent::Broke: return TEXT("LINE SNAPPED");
		case ETowEvent::Cut: return TEXT("line cut");
		case ETowEvent::Secured: return TEXT("wreck secured");
		default: return TEXT("");
		}
	}

	FAutoConsoleCommandWithWorldAndArgs GaspTowSpawnCommand(
		TEXT("gasp.Tow.Spawn"),
		TEXT("Puts a new wreck abeam of every rig to starboard, 25 m out and 10 m down."),
		FConsoleCommandWithWorldAndArgsDelegate::CreateLambda([](const TArray<FString>&, UWorld* World)
		{
			TowForEachRig(World, [](UGaspTowComponent& Tow)
			{
				Tow.SpawnWreck(GaspTowSpawn::NearOffset);
				return FString(TEXT("wreck placed"));
			});
		}));

	FAutoConsoleCommandWithWorldAndArgs GaspTowFireCommand(
		TEXT("gasp.Tow.Fire"),
		TEXT("Fires every rig's grapple at its wreck."),
		FConsoleCommandWithWorldAndArgsDelegate::CreateLambda([](const TArray<FString>&, UWorld* World)
		{
			TowForEachRig(World, [](UGaspTowComponent& Tow) { return FString(TowResultText(Tow.FireGrapple())); });
		}));

	FAutoConsoleCommandWithWorldAndArgs GaspTowReelCommand(
		TEXT("gasp.Tow.Reel"),
		TEXT("1 reels every rig's line in, 0 stops (no argument: 1)."),
		FConsoleCommandWithWorldAndArgsDelegate::CreateLambda([](const TArray<FString>& Args, UWorld* World)
		{
			const bool bReel = Args.IsEmpty() || FCString::Atoi(*Args[0]) != 0;
			TowForEachRig(World, [bReel](UGaspTowComponent& Tow)
			{
				Tow.SetReeling(bReel);
				return FString(bReel ? TEXT("reeling in") : TEXT("reel stopped"));
			});
		}));

	FAutoConsoleCommandWithWorldAndArgs GaspTowCutCommand(
		TEXT("gasp.Tow.Cut"),
		TEXT("Cuts every rig's tow line."),
		FConsoleCommandWithWorldAndArgsDelegate::CreateLambda([](const TArray<FString>&, UWorld* World)
		{
			TowForEachRig(World, [](UGaspTowComponent& Tow)
			{
				Tow.Cut();
				return FString(TEXT("line cut"));
			});
		}));

	FAutoConsoleCommandWithWorldAndArgs GaspTowStatusCommand(
		TEXT("gasp.Tow.Status"),
		TEXT("Logs every rig's tow: the wreck, the line and salvage."),
		FConsoleCommandWithWorldAndArgsDelegate::CreateLambda([](const TArray<FString>&, UWorld* World)
		{
			TowForEachRig(World, [](UGaspTowComponent& Tow) { return FString::Join(Tow.GetReadoutLines(), TEXT(" | ")); });
		}));

	UStaticMeshComponent* TowMakeMesh(AActor* Owner, USceneComponent* Parent, FName Name, UStaticMesh* Mesh, UMaterialInterface* Material, const FLinearColor& Colour)
	{
		UStaticMeshComponent* Part = NewObject<UStaticMeshComponent>(Owner, Name);
		Part->SetMobility(EComponentMobility::Movable);
		Part->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		Part->SetCanEverAffectNavigation(false);
		Part->SetGenerateOverlapEvents(false);
		Part->SetStaticMesh(Mesh);
		if (Parent)
		{
			Part->SetupAttachment(Parent);
		}
		Part->RegisterComponent();
		if (Material)
		{
			Part->SetMaterial(0, Material);
			if (UMaterialInstanceDynamic* Instance = Part->CreateAndSetMaterialInstanceDynamic(0))
			{
				Instance->SetVectorParameterValue(TEXT("Color"), Colour);
			}
		}
		return Part;
	}

	const FLinearColor TowWinchColour(0.20f, 0.45f, 0.75f);
	const FLinearColor TowLineColour(0.95f, 0.80f, 0.10f);
	/** The line drawn 6 cm thick (a 30 mm hose-line would be lost at the helm camera's distance). */
	constexpr float TowLineThickness = 6.f;
}

UGaspTowComponent::UGaspTowComponent()
{
	PrimaryComponentTick.bCanEverTick = true;
	// After the rig has moved and stepped its simulation this frame, so the line meets the drawn deck.
	PrimaryComponentTick.TickGroup = TG_PostPhysics;
	Tow = MakeUnique<Gasp::Sim::FTow>();
}

AGaspRig* UGaspTowComponent::GetRig() const
{
	return Cast<AGaspRig>(GetOwner());
}

void UGaspTowComponent::Hook()
{
	if (AGaspRig* Rig = GetRig())
	{
		if (UGaspRigSimComponent* RigSim = Rig->GetRigSim())
		{
			RigSim->GetSim().SetStepHook(Tow.Get());
		}
	}
}

void UGaspTowComponent::Unhook()
{
	if (AGaspRig* Rig = GetRig())
	{
		if (UGaspRigSimComponent* RigSim = Rig->GetRigSim())
		{
			if (RigSim->GetSim().GetStepHook() == Tow.Get())
			{
				RigSim->GetSim().SetStepHook(nullptr);
			}
		}
	}
}

void UGaspTowComponent::OnRegister()
{
	Super::OnRegister();
	Hook();
}

void UGaspTowComponent::OnUnregister()
{
	Unhook();
	Super::OnUnregister();
}

void UGaspTowComponent::BeginPlay()
{
	Super::BeginPlay();
	Hook();
	AGaspRig* Rig = GetRig();
	if (!Rig || !GetWorld() || !GetWorld()->IsGameWorld())
	{
		return;
	}
	MakeVisuals();
	if (Rig->GetRigSim() && Rig->GetRigSim()->IsFlying())
	{
		SpawnWreck(GaspTowSpawn::StartOffset);
	}
}

void UGaspTowComponent::EndPlay(const EEndPlayReason::Type Reason)
{
	if (WreckActor)
	{
		WreckActor->Destroy();
		WreckActor = nullptr;
	}
	Unhook();
	Super::EndPlay(Reason);
}

void UGaspTowComponent::MakeVisuals()
{
	AGaspRig* Rig = GetRig();
	UStaticMesh* Cube = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cube.Cube"));
	UStaticMesh* Cylinder = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cylinder.Cylinder"));
	UMaterialInterface* Material = LoadObject<UMaterialInterface>(nullptr, TEXT("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"));
	if (!Rig || !Cube)
	{
		return;
	}
	const FVector WinchCm = Tow->GetLineConfig().WinchPoint * 100.0;

	// The winch: a drum on a post at the rail.
	WinchMesh = TowMakeMesh(Rig, Rig->GetRootComponent(), TEXT("TowWinch"), Cylinder ? Cylinder : Cube, Material, TowWinchColour);
	WinchMesh->SetRelativeLocation(WinchCm);
	WinchMesh->SetRelativeRotation(FRotator(0.f, 0.f, 90.f));
	WinchMesh->SetRelativeScale3D(FVector(0.6f, 0.6f, 0.8f));
	UStaticMeshComponent* Post = TowMakeMesh(Rig, Rig->GetRootComponent(), TEXT("TowWinchPost"), Cube, Material, TowWinchColour);
	Post->SetRelativeLocation(FVector(WinchCm.X, WinchCm.Y - 30.0, WinchCm.Z * 0.5));
	Post->SetRelativeScale3D(FVector(0.3f, 0.3f, WinchCm.Z / 100.0));

	// The line: a thin box from the winch to the hard point, in world space.
	LineMesh = TowMakeMesh(Rig, nullptr, TEXT("TowLine"), Cube, Material, TowLineColour);
	LineMesh->SetUsingAbsoluteLocation(true);
	LineMesh->SetUsingAbsoluteRotation(true);
	LineMesh->SetUsingAbsoluteScale(true);
	LineMesh->SetVisibility(false);

	// The secured cargo: the tank cluster, slung under the winch, shown once a wreck is secured.
	const FVector CargoCm = Tow->GetLineConfig().SecuredPoint * 100.0;
	int32 Index = 0;
	for (const FVector& Offset : AGaspWreck::GetTankOffsets())
	{
		UStaticMeshComponent* Tank = TowMakeMesh(Rig, Rig->GetRootComponent(), *FString::Printf(TEXT("TowCargo%d"), Index++), Cylinder ? Cylinder : Cube, Material, AGaspWreck::GetTankColour());
		Tank->SetRelativeLocation(CargoCm + Offset);
		Tank->SetRelativeRotation(AGaspWreck::GetTankRotation());
		Tank->SetRelativeScale3D(AGaspWreck::GetTankScale());
		Tank->SetVisibility(false);
		CargoMeshes.Add(Tank);
	}
}

FVector UGaspTowComponent::TowToWorld(const FTransform& Placed, const FVector& TowPoint)
{
	const FQuat Heading = FRotator(0.0, Placed.Rotator().Yaw, 0.0).Quaternion();
	const FVector Across = Heading.RotateVector(FVector(TowPoint.X, TowPoint.Y, 0.0) * Gasp::Sim::WorldAltitude::CentimetresPerGameMetre);
	return FVector(Placed.GetLocation().X + Across.X, Placed.GetLocation().Y + Across.Y,
		Gasp::Sim::WorldAltitude::WorldZFromGameAltitude(TowPoint.Z));
}

void UGaspTowComponent::SpawnWreck(const FVector& Offset)
{
	AGaspRig* Rig = GetRig();
	UGaspRigSimComponent* RigSim = Rig ? Rig->GetRigSim() : nullptr;
	if (!RigSim)
	{
		return;
	}
	Tow->SpawnWreckNear(RigSim->GetSim(), Offset);
	UWorld* World = GetWorld();
	if (!WreckActor && World && World->IsGameWorld())
	{
		FActorSpawnParameters Params;
		Params.Owner = Rig;
		Params.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
		WreckActor = World->SpawnActor<AGaspWreck>(AGaspWreck::StaticClass(), FTransform::Identity, Params);
	}
	UpdateVisuals();
}

Gasp::Sim::EGrappleResult UGaspTowComponent::FireGrapple()
{
	AGaspRig* Rig = GetRig();
	UGaspRigSimComponent* RigSim = Rig ? Rig->GetRigSim() : nullptr;
	return RigSim ? Tow->FireGrappleAtWreck(RigSim->GetSim()) : Gasp::Sim::EGrappleResult::NoWreck;
}

void UGaspTowComponent::SetReeling(bool bReeling)
{
	Tow->SetReeling(bReeling && Tow->IsAttached());
}

void UGaspTowComponent::Cut()
{
	Tow->Cut();
}

void UGaspTowComponent::RunDemo(double Seconds)
{
	AGaspRig* Rig = GetRig();
	UGaspRigSimComponent* RigSim = Rig ? Rig->GetRigSim() : nullptr;
	if (!RigSim || !RigSim->IsFlying())
	{
		return;
	}
	Gasp::Sim::FRigSim& Sim = RigSim->GetSim();
	if (!Sim.HasBurner())
	{
		// The starter rig's reactor alone can't resist the line (the Gasp.Play.Tow.Report numbers), so fit F9's
		// test kit, to port and aft of the helm: a hydrogen tank (200 bar) -> burner <- an oxygen tank (100 bar).
		// Then start again at rest at the heavier rig's float, as F9's tests do. For the capture only.
		if (UGaspRigBuildComponent* Build = Rig->GetBuild())
		{
			auto Put = [Build](const TCHAR* Id, double X, double Y) -> const FGaspPlacedPiece*
			{
				FGaspPlacement Placement;
				Placement.PieceId = Id;
				Placement.Centre = FVector(X, Y, 0.0);
				return Build->FindPlaced(Build->Place(Placement));
			};
			const FGaspPlacedPiece* Fuel = Put(TEXT("Tank"), -475.0, -300.0);
			Put(TEXT("Burner"), -325.0, -300.0);
			const FGaspPlacedPiece* Oxygen = Put(TEXT("Tank"), -175.0, -300.0);
			if (Fuel && !Fuel->FluidPieces.IsEmpty())
			{
				Sim.FillPiece(Fuel->FluidPieces[0], Gasp::Sim::EGasSpecies::H2, 200.0e5, 165.0);
			}
			if (Oxygen && !Oxygen->FluidPieces.IsEmpty())
			{
				Sim.FillPiece(Oxygen->FluidPieces[0], Gasp::Sim::EGasSpecies::O2, 100.0e5, 165.0);
			}
			Sim.StartFlightAtHeatedFloat();
		}
	}
	SpawnWreck(GaspTowSpawn::NearOffset);
	if (!Sim.GetAltitudeHold().IsEngaged())
	{
		Sim.GetAltitudeHold().Engage(Sim.GetState().Altitude);
	}
	const Gasp::Sim::EGrappleResult Result = Tow->FireGrappleAtWreck(Sim);
	const int64 Steps = (int64)FMath::RoundToInt(Seconds * 60.0);
	for (int64 Step = 0; Step < Steps; ++Step)
	{
		Sim.Step();
	}
	const Gasp::Sim::FRigFlightState& State = Sim.GetState();
	UE_LOG(LogGaspTow, Display, TEXT("Tow demo: grapple %s, %lld steps run; alt %+.2f m, roll %+.2f deg, pitch %+.2f deg, drift (%.1f, %.1f) m, burner %s; %s"),
		TowResultText(Result), Steps, State.Altitude, FMath::RadiansToDegrees(State.Roll), FMath::RadiansToDegrees(State.Pitch), State.DriftX, State.DriftY,
		Sim.HasBurner() ? TEXT("yes") : TEXT("no"), *FString::Join(GetReadoutLines(), TEXT(" | ")));
}

TArray<FString> UGaspTowComponent::GetReadoutLines() const
{
	using namespace Gasp::Sim;
	TArray<FString> Lines;
	const AGaspRig* Rig = GetRig();
	const UGaspRigSimComponent* RigSim = Rig ? Rig->GetRigSim() : nullptr;
	if (!RigSim)
	{
		return Lines;
	}
	const FRigSim& Sim = RigSim->GetSim();
	FString Line;
	if (Tow->IsAttached())
	{
		Line = FString::Printf(TEXT("TOW     line %.1f m (%.1f m out)  tension %.1f kN of %.0f%s"), Tow->GetLineLength(), Tow->GetRestLength(),
			Tow->GetTension() / 1000.0, Tow->GetLineConfig().BreakStrength / 1000.0, Tow->IsReeling() ? TEXT("  reeling in") : TEXT(""));
	}
	else if (Tow->HasWreck())
	{
		const double Distance = Tow->GetDistanceToWreck(Sim);
		Line = FString::Printf(TEXT("TOW     wreck %.0f m  %s"), Distance,
			Distance <= Tow->GetLineConfig().Range ? TEXT("in range") : TEXT("out of range"));
	}
	else
	{
		Line = TEXT("TOW     no wreck in sight");
	}
	if (Tow->GetLastEvent() != ETowEvent::None)
	{
		Line += FString::Printf(TEXT("   (%s)"), TowEventText(Tow->GetLastEvent()));
	}
	Lines.Add(Line);
	if (Tow->GetSalvageMetalKg() > 0.0)
	{
		Lines.Add(FString::Printf(TEXT("        salvage aboard: %.0f kg of metal"), Tow->GetSalvageMetalKg()));
	}
	return Lines;
}

void UGaspTowComponent::TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction)
{
	Super::TickComponent(DeltaTime, TickType, ThisTickFunction);
	const float DemoSeconds = CVarGaspTowDemo.GetValueOnGameThread();
	if (!bDemoDone && DemoSeconds > 0.f && GetWorld() && GetWorld()->IsGameWorld())
	{
		bDemoDone = true;
		RunDemo(DemoSeconds);
	}
	if (Tow->GetEventCount() != LastLoggedEvent)
	{
		LastLoggedEvent = Tow->GetEventCount();
		UE_LOG(LogGaspTow, Display, TEXT("Tow: %s."), TowEventText(Tow->GetLastEvent()));
	}
	UpdateVisuals();
}

void UGaspTowComponent::UpdateVisuals()
{
	const AGaspRig* Rig = GetRig();
	if (!Rig)
	{
		return;
	}
	const FTransform Placed = Rig->GetPlacedTransform();
	const FQuat Heading = FRotator(0.0, Placed.Rotator().Yaw, 0.0).Quaternion();

	if (WreckActor)
	{
		if (Tow->HasWreck())
		{
			WreckActor->SetActorHiddenInGame(false);
			WreckActor->SetActorLocationAndRotation(TowToWorld(Placed, Tow->GetWreck().Position), Heading);
		}
		else
		{
			// Secured (its frame cut loose and fallen away): the wreck is gone from the sky.
			WreckActor->SetActorHiddenInGame(true);
		}
	}

	if (LineMesh)
	{
		const bool bOut = Tow->IsAttached() && Tow->HasWreck();
		LineMesh->SetVisibility(bOut);
		if (bOut)
		{
			const FVector From = Rig->DeckToWorld(Tow->GetLineConfig().WinchPoint * 100.0);
			const FVector To = TowToWorld(Placed, Tow->GetHardPoint());
			const FVector Along = To - From;
			LineMesh->SetWorldLocationAndRotation((From + To) * 0.5, Along.Rotation());
			LineMesh->SetWorldScale3D(FVector(Along.Size() / 100.0, TowLineThickness / 100.0, TowLineThickness / 100.0));
		}
	}

	const bool bCargo = Tow->GetSecuredCount() > 0;
	for (UStaticMeshComponent* Tank : CargoMeshes)
	{
		if (Tank)
		{
			Tank->SetVisibility(bCargo);
		}
	}
}
