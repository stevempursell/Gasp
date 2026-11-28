// The rig's simulation in the world (backlog F8). See GaspRigSimComponent.h.

#include "Play/Rig/GaspRigSimComponent.h"

#include "Components/CapsuleComponent.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "HAL/IConsoleManager.h"
#include "Play/Build/GaspBuildPiece.h"
#include "Play/Build/GaspRigBuildComponent.h"
#include "Play/Player/GaspPlayerCharacter.h"
#include "Play/Rig/GaspRig.h"
#include "Play/Run/GaspRunSubsystem.h"
#include "Play/Vitals/GaspO2Canister.h"
#include "Play/Vitals/GaspVitalsTuning.h"
#include "Sim/GaspAtmosphere.h"
#include "Sim/GaspEngineTuning.h"
#include "Sim/GaspFluidTuning.h"
#include "Sim/GaspMachineTuning.h"
#include "Sim/GaspWorldAltitude.h"

DEFINE_LOG_CATEGORY_STATIC(LogGaspRigSim, Log, All);

namespace
{
	TAutoConsoleVariable<int32> CVarGaspRigDemo(
		TEXT("gasp.Rig.Demo"),
		0,
		TEXT("1 builds a small plant on every flying rig (scoop, condenser and tank; burner between a hydrogen and an oxygen tank) for the rig capture."),
		ECVF_Default);

	TAutoConsoleVariable<int32> CVarGaspRigEngineDemo(
		TEXT("gasp.Rig.EngineDemo"),
		0,
		TEXT("1 builds an engine on every flying rig (F19): methane separator -> methane tank (filled to 10 bar) -> engine <- oxygen tank (50 bar), along the starboard side aft."),
		ECVF_Default);

	/** Half a canister's height, cm: its load sits at its middle. */
	constexpr double RigSimCanisterHalfHeight = 30.0;

	bool RigSimParseSpecies(const FString& Text, Gasp::Sim::EGasSpecies& Out)
	{
		using Gasp::Sim::EGasSpecies;
		static const TPair<const TCHAR*, EGasSpecies> Names[] = {
			{ TEXT("H2"), EGasSpecies::H2 }, { TEXT("He"), EGasSpecies::He }, { TEXT("CH4"), EGasSpecies::CH4 },
			{ TEXT("NH3"), EGasSpecies::NH3 }, { TEXT("H2O"), EGasSpecies::H2O }, { TEXT("O2"), EGasSpecies::O2 },
			{ TEXT("CO2"), EGasSpecies::CO2 },
		};
		for (const TPair<const TCHAR*, EGasSpecies>& Name : Names)
		{
			if (Text.Equals(Name.Key, ESearchCase::IgnoreCase))
			{
				Out = Name.Value;
				return true;
			}
		}
		return false;
	}

	/** Runs a function on every rig's simulation in a world, and logs what it says. */
	void RigSimForEachRig(UWorld* World, TFunctionRef<FString(AGaspRig&, Gasp::Sim::FRigSim&)> Action)
	{
		if (!World)
		{
			UE_LOG(LogGaspRigSim, Display, TEXT("No world: run this in a game."));
			return;
		}
		int32 Count = 0;
		for (TActorIterator<AGaspRig> It(World); It; ++It)
		{
			if (UGaspRigSimComponent* Component = It->GetRigSim())
			{
				UE_LOG(LogGaspRigSim, Display, TEXT("%s: %s"), *It->GetName(), *Action(**It, Component->GetSim()));
				++Count;
			}
		}
		if (Count == 0)
		{
			UE_LOG(LogGaspRigSim, Display, TEXT("No rig in this world."));
		}
	}

	double RigSimArgFraction(const TArray<FString>& Args, double Fallback)
	{
		return Args.IsEmpty() ? Fallback : FMath::Clamp(FCString::Atod(*Args[0]), 0.0, 1.0);
	}

	FAutoConsoleCommandWithWorldAndArgs GaspRigReactorCommand(
		TEXT("gasp.Rig.Reactor"),
		TEXT("Reactor throttle, 0 to 1, on every rig (no argument: 1)."),
		FConsoleCommandWithWorldAndArgsDelegate::CreateLambda([](const TArray<FString>& Args, UWorld* World)
		{
			const double Throttle = RigSimArgFraction(Args, 1.0);
			RigSimForEachRig(World, [Throttle](AGaspRig&, Gasp::Sim::FRigSim& Sim)
			{
				Sim.GetHeat().SetReactorThrottle(Throttle);
				return FString::Printf(TEXT("reactor throttle %.0f%%%s"), 100.0 * Throttle, Sim.IsReactorInstalled() ? TEXT("") : TEXT(" (no reactor on this rig)"));
			});
		}));

	FAutoConsoleCommandWithWorldAndArgs GaspRigBurnerCommand(
		TEXT("gasp.Rig.Burner"),
		TEXT("Burner throttle, 0 to 1, on every rig (no argument: 0)."),
		FConsoleCommandWithWorldAndArgsDelegate::CreateLambda([](const TArray<FString>& Args, UWorld* World)
		{
			const double Throttle = RigSimArgFraction(Args, 0.0);
			RigSimForEachRig(World, [Throttle](AGaspRig&, Gasp::Sim::FRigSim& Sim)
			{
				Sim.GetHeat().SetBurnerThrottle(Throttle);
				return FString::Printf(TEXT("burner throttle %.0f%%%s"), 100.0 * Throttle, Sim.HasBurner() ? TEXT("") : TEXT(" (no burner on this rig)"));
			});
		}));

	FAutoConsoleCommandWithWorldAndArgs GaspRigVentCommand(
		TEXT("gasp.Rig.Vent"),
		TEXT("Crown vent opening, 0 to 1, on every rig (no argument: 0)."),
		FConsoleCommandWithWorldAndArgsDelegate::CreateLambda([](const TArray<FString>& Args, UWorld* World)
		{
			const double Opening = RigSimArgFraction(Args, 0.0);
			RigSimForEachRig(World, [Opening](AGaspRig&, Gasp::Sim::FRigSim& Sim)
			{
				Sim.GetHeat().SetVentOpening(Opening);
				return FString::Printf(TEXT("vent %.0f%% open"), 100.0 * Opening);
			});
		}));

	FAutoConsoleCommandWithWorldAndArgs GaspRigEngineCommand(
		TEXT("gasp.Rig.Engine"),
		TEXT("F19: engine throttle, 0 to 1 (no argument: 0), and optionally its heading, degrees from the bow (positive to starboard), on every rig."),
		FConsoleCommandWithWorldAndArgsDelegate::CreateLambda([](const TArray<FString>& Args, UWorld* World)
		{
			const double Throttle = RigSimArgFraction(Args, 0.0);
			RigSimForEachRig(World, [&Args, Throttle](AGaspRig&, Gasp::Sim::FRigSim& Sim)
			{
				Gasp::Sim::FRigEngine& Engine = Sim.GetEngine();
				Engine.SetThrottle(Throttle);
				if (Args.Num() > 1)
				{
					Engine.SetHeading(FCString::Atod(*Args[1]));
				}
				return FString::Printf(TEXT("engine throttle %.0f%%, heading %+.0f deg%s"), 100.0 * Engine.GetThrottle(), Engine.GetHeading(),
					Engine.IsInstalled() ? TEXT("") : TEXT(" (no engine on this rig)"));
			});
		}));

	FAutoConsoleCommandWithWorldAndArgs GaspRigScoopsCommand(
		TEXT("gasp.Rig.Scoops"),
		TEXT("1 runs every scoop on every rig, 0 stops them (no argument: 1)."),
		FConsoleCommandWithWorldAndArgsDelegate::CreateLambda([](const TArray<FString>& Args, UWorld* World)
		{
			const bool bRun = Args.IsEmpty() || FCString::Atoi(*Args[0]) != 0;
			RigSimForEachRig(World, [bRun](AGaspRig&, Gasp::Sim::FRigSim& Sim)
			{
				Sim.SetScoopsRunning(bRun);
				return FString::Printf(TEXT("%d scoop(s) %s"), Sim.GetScoopCount(), bRun ? TEXT("running") : TEXT("stopped"));
			});
		}));

	FAutoConsoleCommandWithWorldAndArgs GaspRigCondensersCommand(
		TEXT("gasp.Rig.Condensers"),
		TEXT("1 runs every condenser on every rig, 0 stops them (no argument: 1). A second argument sets their temperature, K."),
		FConsoleCommandWithWorldAndArgsDelegate::CreateLambda([](const TArray<FString>& Args, UWorld* World)
		{
			const bool bRun = Args.IsEmpty() || FCString::Atoi(*Args[0]) != 0;
			const double Kelvin = Args.Num() > 1 ? FCString::Atod(*Args[1]) : 0.0;
			RigSimForEachRig(World, [bRun, Kelvin](AGaspRig&, Gasp::Sim::FRigSim& Sim)
			{
				Sim.SetCondensersRunning(bRun);
				if (Kelvin > 0.0)
				{
					Sim.SetCondenserTemperature(Kelvin);
				}
				return FString::Printf(TEXT("%d condenser(s) %s, set to %.1f K"), Sim.GetCondenserCount(), bRun ? TEXT("running") : TEXT("stopped"), Sim.GetCondenserTemperature());
			});
		}));

	FAutoConsoleCommandWithWorldAndArgs GaspRigFillTankCommand(
		TEXT("gasp.Rig.FillTank"),
		TEXT("gasp.Rig.FillTank <n> <H2|He|CH4|NH3|H2O|O2> <bar>: tops up the network of the rig's n-th tank (in build order, from 1) with one gas to a pressure. A debug supply, counted as such."),
		FConsoleCommandWithWorldAndArgsDelegate::CreateLambda([](const TArray<FString>& Args, UWorld* World)
		{
			Gasp::Sim::EGasSpecies Species = Gasp::Sim::EGasSpecies::O2;
			if (Args.Num() < 3 || !RigSimParseSpecies(Args[1], Species))
			{
				UE_LOG(LogGaspRigSim, Display, TEXT("Usage: gasp.Rig.FillTank <n> <H2|He|CH4|NH3|H2O|O2> <bar>"));
				return;
			}
			const int32 Index = FCString::Atoi(*Args[0]) - 1;
			const double Pascals = FCString::Atod(*Args[2]) * 1.0e5;
			RigSimForEachRig(World, [Index, Species, Pascals](AGaspRig& Rig, Gasp::Sim::FRigSim& Sim)
			{
				const TArray<const FGaspPlacedPiece*> Tanks = Rig.GetBuild()->GetPlacedOfKind(EGaspPieceKind::Tank);
				if (!Tanks.IsValidIndex(Index) || Tanks[Index]->FluidPieces.IsEmpty())
				{
					return FString::Printf(TEXT("no tank %d (the rig has %d)"), Index + 1, Tanks.Num());
				}
				const int32 Piece = Tanks[Index]->FluidPieces[0];
				const Gasp::Sim::FFluidVolume* Network = Sim.GetFluids().GetNetwork(Sim.GetFluids().GetNetworkOf(Piece));
				const double Kelvin = Network ? Network->GetTemperature() : 165.0;
				const double Moles = Sim.FillPiece(Piece, Species, Pascals, Kelvin);
				return FString::Printf(TEXT("tank %d: added %.1f mol (%.2f kg)"), Index + 1, Moles, Moles * Gasp::Sim::MolarMassOf(Species));
			});
		}));

	/** A gasp.Rig.Dive typed before any rig was flying (a capture's setup runs before the map loads): the next
	 *  flying rig takes it, once. Margin above crush depth (game m) and descent speed (m/s). */
	TOptional<TPair<double, double>> PendingRigDive;

	void RigSimStartDive(Gasp::Sim::FRigSim& Sim, double Margin, double Speed)
	{
		Sim.StartDebugDive(Gasp::Sim::CrushDepthGameAltitude() + Margin, Speed);
	}

	FAutoConsoleCommandWithWorldAndArgs GaspRigDiveCommand(
		TEXT("gasp.Rig.Dive"),
		TEXT("gasp.Rig.Dive <m above crush depth, default 100> <m/s down, default 2; 0 holds; negative climbs>: debug. Puts every flying rig that far above crush depth "
			 "(game -2,500 m) and drives it straight down, through the hull's warning band and on to the end of the run. Typed before a rig flies "
			 "(a capture's setup), the first flying rig takes it."),
		FConsoleCommandWithWorldAndArgsDelegate::CreateLambda([](const TArray<FString>& Args, UWorld* World)
		{
			const double Margin = Args.Num() > 0 ? FCString::Atod(*Args[0]) : 100.0;
			const double Speed = Args.Num() > 1 ? FCString::Atod(*Args[1]) : 2.0;
			int32 Count = 0;
			if (World)
			{
				for (TActorIterator<AGaspRig> It(World); It; ++It)
				{
					UGaspRigSimComponent* Component = It->GetRigSim();
					if (Component && Component->IsFlying())
					{
						RigSimStartDive(Component->GetSim(), Margin, Speed);
						++Count;
					}
				}
			}
			if (Count == 0)
			{
				PendingRigDive = TPair<double, double>(Margin, Speed);
			}
			UE_LOG(LogGaspRigSim, Display, TEXT("gasp.Rig.Dive: %s %.1f m above crush depth (game %.1f m), down at %.2f m/s."),
				Count > 0 ? *FString::Printf(TEXT("%d rig(s) put"), Count) : TEXT("the next flying rig goes"),
				Margin, Gasp::Sim::CrushDepthGameAltitude() + Margin, Speed);
		}));

	FAutoConsoleCommandWithWorldAndArgs GaspRigStatusCommand(
		TEXT("gasp.Rig.Status"),
		TEXT("Logs every rig's readout: altitude, attitude, mass, envelope gas, reactor, burner, vent, condensers and scoops."),
		FConsoleCommandWithWorldAndArgsDelegate::CreateLambda([](const TArray<FString>&, UWorld* World)
		{
			if (!World)
			{
				return;
			}
			for (TActorIterator<AGaspRig> It(World); It; ++It)
			{
				if (const UGaspRigSimComponent* Component = It->GetRigSim())
				{
					for (const FString& Line : Component->GetReadoutLines())
					{
						UE_LOG(LogGaspRigSim, Display, TEXT("%s: %s"), *It->GetName(), *Line);
					}
				}
			}
		}));
}

UGaspRigSimComponent::UGaspRigSimComponent()
{
	PrimaryComponentTick.bCanEverTick = true;
	PrimaryComponentTick.bStartWithTickEnabled = true;
	Sim = MakeUnique<Gasp::Sim::FRigSim>();
	// No reactor until one is placed.
	Sim->SetReactorInstalled(false);
	Sim->GetHeat().SetReactorThrottle(Gasp::Sim::MachineTuning::StarterReactorThrottle);
}

AGaspRig* UGaspRigSimComponent::GetRig() const
{
	return Cast<AGaspRig>(GetOwner());
}

const TArray<FGaspPlacement>& UGaspRigSimComponent::GetStarterPieces()
{
	static const TArray<FGaspPlacement> Pieces = []
	{
		FGaspPlacement Reactor;
		Reactor.PieceId = TEXT("Reactor");
		// Aft of the player start, on the centre line: its weight about balances the cabin's at the bow.
		Reactor.Centre = FVector(-675.0, 0.0, 0.0);
		Reactor.Turns = 0;
		return TArray<FGaspPlacement>{ Reactor };
	}();
	return Pieces;
}

namespace
{
	/** The loads every rig carries that are not build pieces: deck, cabin, envelope, full canisters at their spots
	 *  and one player at the player start. Ids in that order. */
	void RigSimAddBaseLoads(Gasp::Sim::FRigSim& Sim, TConstArrayView<FVector> CanisterSpots, TArray<int32>& OutCanisters, int32& OutPlayer)
	{
		Sim.AddLoad(GaspRigLoads::DeckKg, GaspRigLoads::DeckCentre / 100.0);
		Sim.AddLoad(GaspRigLoads::CabinKg, GaspRigLoads::CabinCentre / 100.0);
		Sim.AddLoad(GaspRigLoads::EnvelopeKg, Sim.GetBuoyancy().GetEnvelope().CentreOfLift);
		for (const FVector& Spot : CanisterSpots)
		{
			OutCanisters.Add(Sim.AddLoad(GaspRigLoads::CanisterDryKg + GaspVitalsTuning::CanisterOxygen,
				(Spot + FVector(0.0, 0.0, RigSimCanisterHalfHeight)) / 100.0));
		}
		OutPlayer = Sim.AddLoad(GaspRigLoads::PlayerKg, GaspRigLoads::PlayerStartSpot / 100.0);
	}

	/** The starter pieces as dry loads at their centres. */
	void RigSimAddStarterPieceLoads(Gasp::Sim::FRigSim& Sim, TArray<int32>& OutLoads)
	{
		for (const FGaspPlacement& Placement : UGaspRigSimComponent::GetStarterPieces())
		{
			if (const FGaspPieceDef* Def = GaspBuild::FindPiece(Placement.PieceId))
			{
				OutLoads.Add(Sim.AddLoad(Def->DryMassKg, GaspBuild::PlacedBounds(*Def, Placement).GetCenter() / 100.0));
				if (Def->Kind == EGaspPieceKind::Reactor)
				{
					Sim.SetReactorInstalled(true);
				}
			}
		}
	}
}

TArray<int32> UGaspRigSimComponent::AddStartingLoad(Gasp::Sim::FRigSim& InSim, TConstArrayView<FVector> CanisterSpots)
{
	TArray<int32> Ids;
	int32 Player = 0;
	RigSimAddBaseLoads(InSim, CanisterSpots, Ids, Player);
	Ids.Add(Player);
	RigSimAddStarterPieceLoads(InSim, Ids);
	InSim.GetHeat().SetReactorThrottle(Gasp::Sim::MachineTuning::StarterReactorThrottle);
	return Ids;
}

void UGaspRigSimComponent::AddFixedLoads()
{
	if (bFixedLoadsAdded)
	{
		return;
	}
	bFixedLoadsAdded = true;
	const AGaspRig* Rig = GetRig();
	RigSimAddBaseLoads(*Sim, Rig ? TConstArrayView<FVector>(Rig->O2CanisterSpots) : TConstArrayView<FVector>(), CanisterLoads, PlayerLoad);
}

void UGaspRigSimComponent::StartFlight()
{
	AddFixedLoads();
	// The starter pieces are placed at BeginPlay, after this; float the rig for them now, then let their real pieces
	// take over the same mass at the same spots.
	TArray<int32> Provisional;
	RigSimAddStarterPieceLoads(*Sim, Provisional);
	Sim->StartFlightAtHeatedFloat();
	for (const int32 Load : Provisional)
	{
		Sim->RemoveLoad(Load);
	}
	Sim->SetReactorInstalled(false);
	UE_LOG(LogGaspRigSim, Display, TEXT("Rig sim: flying, starting at the heated float altitude %.2f game m (world Z %.0f cm), %.0f kg, gas %.1f K."),
		Sim->GetState().Altitude, Gasp::Sim::WorldAltitude::WorldZFromGameAltitude(Sim->GetState().Altitude),
		Sim->GetTotalMass(), Sim->GetHeat().GetGasTemperature());
}

void UGaspRigSimComponent::PlaceStarterPieces()
{
	AGaspRig* Rig = GetRig();
	UGaspRigBuildComponent* Build = Rig ? Rig->GetBuild() : nullptr;
	if (!Build)
	{
		return;
	}
	for (const FGaspPlacement& Placement : GetStarterPieces())
	{
		EGaspBuildCheck Check = EGaspBuildCheck::Ok;
		if (!Build->Place(Placement, {}, &Check))
		{
			UE_LOG(LogGaspRigSim, Warning, TEXT("Rig sim: could not place the starter %s (%s)."), *Placement.PieceId.ToString(), LexToString(Check));
		}
	}
}

void UGaspRigSimComponent::UpdateCrewAndCargo()
{
	AGaspRig* Rig = GetRig();
	if (!Rig || !bFixedLoadsAdded)
	{
		return;
	}

	const TArray<TObjectPtr<AGaspO2Canister>>& Canisters = Rig->GetO2Canisters();
	for (int32 Index = 0; Index < CanisterLoads.Num() && Index < Canisters.Num(); ++Index)
	{
		if (const AGaspO2Canister* Canister = Canisters[Index])
		{
			Sim->SetLoadDryMass(CanisterLoads[Index], GaspRigLoads::CanisterDryKg + Canister->GetOxygenKg());
			Sim->SetLoadPosition(CanisterLoads[Index], (Rig->WorldToDeck(Canister->GetActorLocation()) + FVector(0.0, 0.0, RigSimCanisterHalfHeight)) / 100.0);
		}
	}

	// Players on the deck (feet over it, near its surface), at their feet.
	double PlayerKg = 0.0;
	FVector Sum = FVector::ZeroVector;
	if (UWorld* World = GetWorld())
	{
		for (TActorIterator<AGaspPlayerCharacter> It(World); It; ++It)
		{
			const float HalfHeight = It->GetCapsuleComponent()->GetScaledCapsuleHalfHeight();
			const FVector Feet = Rig->WorldToDeck(It->GetActorLocation() - FVector(0.0, 0.0, HalfHeight));
			if (AGaspRig::IsOverDeck(Feet) && Feet.Z > -50.0 && Feet.Z < 300.0)
			{
				PlayerKg += GaspRigLoads::PlayerKg;
				Sum += Feet;
			}
		}
	}
	Sim->SetLoadDryMass(PlayerLoad, PlayerKg);
	if (PlayerKg > 0.0)
	{
		Sim->SetLoadPosition(PlayerLoad, Sum / (PlayerKg / GaspRigLoads::PlayerKg) / 100.0);
	}
}

void UGaspRigSimComponent::AdvanceSim(float DeltaSeconds)
{
	UpdateCrewAndCargo();
	if (!Sim->IsFlying())
	{
		if (const AGaspRig* Rig = GetRig())
		{
			Sim->SetGroundAltitude(Gasp::Sim::WorldAltitude::GameAltitudeFromWorldZ(Rig->GetActorLocation().Z));
		}
	}
	Sim->Advance(DeltaSeconds);
	// F13: in the same frame as the step that crossed it, so the run ends on that frame.
	UpdateHull();
}

void UGaspRigSimComponent::TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction)
{
	Super::TickComponent(DeltaTime, TickType, ThisTickFunction);
	if (!bDemoDone && Sim->IsFlying() && CVarGaspRigDemo.GetValueOnGameThread() != 0)
	{
		bDemoDone = true;
		const int32 Placed = BuildDemo();
		UE_LOG(LogGaspRigSim, Display, TEXT("gasp.Rig.Demo: %d pieces placed."), Placed);
	}
	if (!bEngineDemoDone && Sim->IsFlying() && CVarGaspRigEngineDemo.GetValueOnGameThread() != 0)
	{
		bEngineDemoDone = true;
		const int32 Placed = BuildEngineDemo();
		UE_LOG(LogGaspRigSim, Display, TEXT("gasp.Rig.EngineDemo: %d pieces placed."), Placed);
	}
	UpdateEngineLook(DeltaTime);
	if (Sim->IsFlying() && PendingRigDive.IsSet())
	{
		const TPair<double, double> Dive = PendingRigDive.GetValue();
		PendingRigDive.Reset(); // Once only, so a restart starts clean.
		RigSimStartDive(*Sim, Dive.Key, Dive.Value);
		UE_LOG(LogGaspRigSim, Display, TEXT("gasp.Rig.Dive: %s put %.1f m above crush depth, down at %.2f m/s."), *GetOwner()->GetName(), Dive.Key, Dive.Value);
	}
}

void UGaspRigSimComponent::UpdateHull()
{
	if (!Sim->IsFlying())
	{
		return;
	}
	const Gasp::Sim::FHullWatch& Hull = Sim->GetHull();
	// The hull's sounds. Placeholder: a log line per creak or groan until the rig has real sounds.
	if (Hull.GetStress() != LastHullStress && !Hull.IsLost())
	{
		UE_LOG(LogGaspRigSim, Display, TEXT("Hull: %s, %.0f m above crush depth."), Gasp::Sim::LexToString(Hull.GetStress()), Hull.GetMargin());
	}
	LastHullStress = Hull.GetStress();
	if (Hull.GetCreakCount() > LastCreakCount)
	{
		UE_LOG(LogGaspRigSim, Display, TEXT("Hull sound: %s (%.0f m above crush depth)."),
			Hull.GetStress() == Gasp::Sim::EHullStress::Groaning ? TEXT("the hull groans under the pressure") : TEXT("the hull creaks"), Hull.GetMargin());
		LastCreakCount = Hull.GetCreakCount();
	}
	if (Hull.IsLost() && !bLossReported)
	{
		bLossReported = true;
		UE_LOG(LogGaspRigSim, Display, TEXT("Hull: lost at game %.2f m, on fixed step %lld."), Hull.GetLostAltitude(), Hull.GetLostStep());
		if (UGaspRunSubsystem* Run = UGaspRunSubsystem::Get(this))
		{
			Run->EndRun(EGaspRunEndReason::RigLost, GetRig());
		}
	}
}

int32 UGaspRigSimComponent::BuildDemo()
{
	AGaspRig* Rig = GetRig();
	UGaspRigBuildComponent* Build = Rig ? Rig->GetBuild() : nullptr;
	if (!Build)
	{
		return 0;
	}
	int32 Count = 0;
	auto Put = [Build, &Count](const TCHAR* Id, double X, double Y) -> const FGaspPlacedPiece*
	{
		FGaspPlacement Placement;
		Placement.PieceId = Id;
		Placement.Centre = FVector(X, Y, 0.0);
		const AGaspBuildPiece* Actor = Build->Place(Placement);
		Count += Actor ? 1 : 0;
		return Build->FindPlaced(Actor);
	};
	// Port side, in front of the player start: scoop -> condenser -> tank.
	Put(TEXT("Scoop"), 175.0, -225.0);
	Put(TEXT("Condenser"), 25.0, -225.0);
	Put(TEXT("Tank"), -125.0, -225.0);
	// Starboard side: hydrogen tank -> burner <- oxygen tank.
	const FGaspPlacedPiece* Fuel = Put(TEXT("Tank"), 25.0, 175.0);
	Put(TEXT("Burner"), 175.0, 175.0);
	const FGaspPlacedPiece* Oxygen = Put(TEXT("Tank"), 325.0, 175.0);
	if (Fuel && !Fuel->FluidPieces.IsEmpty())
	{
		Sim->FillPiece(Fuel->FluidPieces[0], Gasp::Sim::EGasSpecies::H2, 50.0e5, 165.0);
	}
	if (Oxygen && !Oxygen->FluidPieces.IsEmpty())
	{
		Sim->FillPiece(Oxygen->FluidPieces[0], Gasp::Sim::EGasSpecies::O2, 50.0e5, 165.0);
	}
	Sim->SetScoopsRunning(true);
	Sim->SetCondensersRunning(true);
	return Count;
}

int32 UGaspRigSimComponent::BuildEngineDemo()
{
	AGaspRig* Rig = GetRig();
	UGaspRigBuildComponent* Build = Rig ? Rig->GetBuild() : nullptr;
	if (!Build)
	{
		return 0;
	}
	int32 Count = 0;
	auto Put = [Build, &Count](const TCHAR* Id, double X, double Y, int32 Turns) -> const FGaspPlacedPiece*
	{
		FGaspPlacement Placement;
		Placement.PieceId = Id;
		Placement.Centre = FVector(X, Y, 0.0);
		Placement.Turns = Turns;
		EGaspBuildCheck Check = EGaspBuildCheck::Ok;
		const AGaspBuildPiece* Actor = Build->Place(Placement, {}, &Check);
		if (!Actor)
		{
			UE_LOG(LogGaspRigSim, Display, TEXT("gasp.Rig.EngineDemo: could not place the %s (%s)."), Id, LexToString(Check));
		}
		Count += Actor ? 1 : 0;
		return Build->FindPlaced(Actor);
	};
	// Starboard side aft, stern to bow: separator (turned so its outlet faces forward) -> methane tank -> engine (methane
	// in at its after end) <- oxygen tank. Ends meet on the 50 cm grid, so the run joins by itself.
	Put(TEXT("Separator"), -625.0, 375.0, 2);
	const FGaspPlacedPiece* Methane = Put(TEXT("Tank"), -475.0, 375.0, 0);
	Put(TEXT("Engine"), -325.0, 375.0, 0);
	const FGaspPlacedPiece* Oxygen = Put(TEXT("Tank"), -175.0, 375.0, 0);
	if (Methane && !Methane->FluidPieces.IsEmpty())
	{
		Sim->FillPiece(Methane->FluidPieces[0], Gasp::Sim::EGasSpecies::CH4, Gasp::Sim::FluidTuning::DefaultScoopMaxPressure, 165.0);
	}
	if (Oxygen && !Oxygen->FluidPieces.IsEmpty())
	{
		Sim->FillPiece(Oxygen->FluidPieces[0], Gasp::Sim::EGasSpecies::O2, 50.0e5, 165.0);
	}
	return Count;
}

void UGaspRigSimComponent::UpdateEngineLook(float DeltaSeconds)
{
	const Gasp::Sim::FRigEngine& Engine = Sim->GetEngine();
	const AGaspRig* Rig = GetRig();
	const UGaspRigBuildComponent* Build = Rig ? Rig->GetBuild() : nullptr;
	if (!Engine.IsInstalled() || !Build)
	{
		return;
	}
	for (const FGaspPlacedPiece* Piece : Build->GetPlacedOfKind(EGaspPieceKind::Engine))
	{
		if (AGaspBuildPiece* Actor = Piece->Actor.Get())
		{
			// The head points where the engine pushes; the piece itself may be turned.
			Actor->SetSwivelYaw((float)FRotator::NormalizeAxis(Engine.GetHeading() - GaspBuild::TurnsToYaw(Piece->Placement.Turns)));
			// Render only: the propeller turns at up to 6 turns a second (360 rpm), with the square root of the power.
			const double Power = FMath::Clamp(Engine.GetReadout().ShaftPower / Gasp::Sim::EngineTuning::ShaftPower, 0.0, 1.0);
			Actor->AddSpin((float)(360.0 * 6.0 * FMath::Sqrt(Power) * DeltaSeconds));
		}
	}
}

TArray<FString> UGaspRigSimComponent::GetReadoutLines() const
{
	using namespace Gasp::Sim;
	TArray<FString> Lines;
	const FRigHeatModel& Heat = Sim->GetHeat();
	const FRigHeatReadout& Readout = Heat.GetReadout();
	if (Sim->IsFlying())
	{
		const FRigFlightState& State = Sim->GetState();
		const FAtmosphereSample Air = FAtmosphereModel::Get().Sample(FRigBuoyancy::ToModelAltitude(State.Altitude));
		Lines.Add(FString::Printf(TEXT("RIG     alt %+.1f m (%.2f bar, %.0f K)  climb %+.3f m/s  pitch %+.2f deg  roll %+.2f deg  mass %.0f kg  gas %.1f K"),
			State.Altitude, Air.Pressure / 1.0e5, Air.Temperature, State.VerticalSpeed,
			FMath::RadiansToDegrees(State.Pitch), FMath::RadiansToDegrees(State.Roll), Sim->GetTotalMass(), Heat.GetGasTemperature()));
		// F13: the margin to crush depth, and how the hull is taking it.
		const FHullWatch& Hull = Sim->GetHull();
		const double Margin = Hull.IsLost() ? CrushMargin(Hull.GetLostAltitude()) : CrushMargin(State.Altitude);
		Lines.Add(FString::Printf(TEXT("HULL    %.1f m above crush depth (%.0f m), warnings from %.0f m: %s%s"),
			Margin, CrushDepthGameAltitude(), CrushDepthGameAltitude() + HullTuning::CreakBand, LexToString(Hull.GetStress()),
			Sim->IsDebugDiving() ? TEXT("  (debug dive)") : TEXT("")));
	}
	else
	{
		Lines.Add(FString::Printf(TEXT("RIG     scripted motion at alt %+.1f m (a test or capture rig: not simulated)"), Sim->GetAltitude()));
	}
	const FString Reactor = Sim->IsReactorInstalled()
		? FString::Printf(TEXT("%.0f%% %.2f MW (loop %.0f K)"), 100.0 * Heat.GetReactorThrottle(), Readout.ReactorHeat / 1.0e6, Heat.GetCoolantTemperature())
		: FString(TEXT("none"));
	const FString Burner = Sim->HasBurner()
		? FString::Printf(TEXT("%.0f%% %.2f MW, O2 %.1f kg/min"), 100.0 * Heat.GetBurnerThrottle(), Readout.BurnerHeat / 1.0e6, Readout.OxygenKgPerMinute)
		: FString(TEXT("none"));
	Lines.Add(FString::Printf(TEXT("        reactor %s  burner %s  vent %.0f%%  condensers %d %s %.0f kW  scoops %d %s"),
		*Reactor, *Burner, 100.0 * Heat.GetVentOpening(),
		Sim->GetCondenserCount(), Sim->AreCondensersRunning() ? TEXT("on") : TEXT("off"), Sim->GetCondenserHeat() / 1000.0,
		Sim->GetScoopCount(), Sim->AreScoopsRunning() ? TEXT("on") : TEXT("off")));
	// F19: the engine.
	if (Sim->HasEngine())
	{
		const FRigEngine& Engine = Sim->GetEngine();
		const FRigEngineReadout& Out = Engine.GetReadout();
		const FRigFlightState& State = Sim->GetState();
		Lines.Add(FString::Printf(TEXT("ENGINE  %.0f%% heading %+.0f deg  thrust %.2f kN  shaft %.0f kW  CH4 %.2f kg/min  O2 %.2f kg/min%s  drift %+.1f, %+.1f m (%.2f m/s)"),
			100.0 * Engine.GetThrottle(), Engine.GetHeading(), Out.Thrust / 1000.0, Out.ShaftPower / 1000.0, Out.MethaneKgPerMinute, Out.OxygenKgPerMinute,
			Out.bStarved ? TEXT(" (starved)") : TEXT(""), State.DriftX, State.DriftY, FMath::Sqrt(State.DriftSpeedX * State.DriftSpeedX + State.DriftSpeedY * State.DriftSpeedY)));
	}
	return Lines;
}
