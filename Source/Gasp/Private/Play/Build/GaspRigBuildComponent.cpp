// Building on the rig (backlog F7): placed pieces, building rules and the rig's plumbing. See GaspRigBuildComponent.h.

#include "Play/Build/GaspRigBuildComponent.h"

#include "Engine/World.h"
#include "Play/Build/GaspBuildPiece.h"
#include "Play/Rig/GaspRig.h"
#include "Play/Rig/GaspRigSimComponent.h"
#include "Sim/GaspEngineTuning.h"
#include "Sim/GaspFluidTuning.h"

namespace
{
	/** Ends meet when they are within this distance, cm. On the grid they coincide exactly. */
	constexpr double RigBuildPortMatchDistance = 1.0;

	/** Floor sample points of a footprint: its corners pulled in by a centimetre, and its centre. */
	void RigBuildFootprintSamples(const FBox& Bounds, TArray<FVector, TInlineAllocator<5>>& Out)
	{
		constexpr double Inset = 1.0;
		Out.Add(FVector(Bounds.Min.X + Inset, Bounds.Min.Y + Inset, 0.0));
		Out.Add(FVector(Bounds.Max.X - Inset, Bounds.Min.Y + Inset, 0.0));
		Out.Add(FVector(Bounds.Min.X + Inset, Bounds.Max.Y - Inset, 0.0));
		Out.Add(FVector(Bounds.Max.X - Inset, Bounds.Max.Y - Inset, 0.0));
		Out.Add(FVector(Bounds.GetCenter().X, Bounds.GetCenter().Y, 0.0));
	}

	bool RigBuildContainsXY(const FBox& Box, const FVector& Point)
	{
		return Point.X >= Box.Min.X && Point.X <= Box.Max.X && Point.Y >= Box.Min.Y && Point.Y <= Box.Max.Y;
	}

	bool RigBuildOverlapsXY(const FBox& A, const FBox& B)
	{
		constexpr double Hair = 0.5;
		return A.Min.X < B.Max.X - Hair && B.Min.X < A.Max.X - Hair && A.Min.Y < B.Max.Y - Hair && B.Min.Y < A.Max.Y - Hair;
	}

	/** The deck itself as a box, for frames that would overlap it. */
	FBox RigBuildDeckBox()
	{
		return FBox(FVector(-AGaspRig::DeckLength * 0.5, -AGaspRig::DeckWidth * 0.5, -AGaspRig::DeckThickness),
			FVector(AGaspRig::DeckLength * 0.5, AGaspRig::DeckWidth * 0.5, 0.0));
	}
}

UGaspRigBuildComponent::UGaspRigBuildComponent()
{
	PrimaryComponentTick.bCanEverTick = true;
	PrimaryComponentTick.bStartWithTickEnabled = true;
}

AGaspRig* UGaspRigBuildComponent::GetRig() const
{
	return Cast<AGaspRig>(GetOwner());
}

FGaspPlacedPiece* UGaspRigBuildComponent::FindPlacedMutable(int32 Handle)
{
	return Placed.FindByPredicate([Handle](const FGaspPlacedPiece& Piece) { return Piece.Handle == Handle; });
}

const FGaspPlacedPiece* UGaspRigBuildComponent::FindPlacedByHandle(int32 Handle) const
{
	return Placed.FindByPredicate([Handle](const FGaspPlacedPiece& Piece) { return Piece.Handle == Handle; });
}

const FGaspPlacedPiece* UGaspRigBuildComponent::FindPlaced(const AGaspBuildPiece* Piece) const
{
	return Piece ? FindPlacedByHandle(Piece->GetHandle()) : nullptr;
}

TArray<AGaspBuildPiece*> UGaspRigBuildComponent::GetPieces() const
{
	TArray<AGaspBuildPiece*> Out;
	for (const FGaspPlacedPiece& Piece : Placed)
	{
		if (AGaspBuildPiece* Actor = Piece.Actor.Get())
		{
			Out.Add(Actor);
		}
	}
	return Out;
}

bool UGaspRigBuildComponent::IsFloorAt(const FVector& DeckPoint, int32 IgnoreHandle) const
{
	if (AGaspRig::IsOverDeck(DeckPoint))
	{
		return true;
	}
	for (const FGaspPlacedPiece& Piece : Placed)
	{
		const FGaspPieceDef* Def = GaspBuild::FindPiece(Piece.Placement.PieceId);
		if (Piece.Handle != IgnoreHandle && Def && Def->Kind == EGaspPieceKind::Frame
			&& RigBuildContainsXY(GaspBuild::PlacedBounds(*Def, Piece.Placement), DeckPoint))
		{
			return true;
		}
	}
	return false;
}

EGaspBuildCheck UGaspRigBuildComponent::CheckPlacement(const FGaspPlacement& Placement, TConstArrayView<FBox> ExtraBlockers) const
{
	const FGaspPieceDef* Def = GaspBuild::FindPiece(Placement.PieceId);
	if (!Def)
	{
		return EGaspBuildCheck::UnknownPiece;
	}
	const FBox Bounds = GaspBuild::PlacedBounds(*Def, Placement);

	if (Def->bOnePerRig && !GetPlacedOfKind(Def->Kind).IsEmpty())
	{
		return EGaspBuildCheck::OnlyOnePerRig;
	}

	if (Def->Kind == EGaspPieceKind::Frame)
	{
		// Frames extend the floor outboard: never over the deck, and always next to it or to another frame.
		if (GaspBuild::BoxesOverlap(Bounds, RigBuildDeckBox()))
		{
			return EGaspBuildCheck::OverlapsDeck;
		}
		bool bTouches = false;
		const double Step = Def->GridCell;
		for (const FVector& Offset : { FVector(Step, 0, 0), FVector(-Step, 0, 0), FVector(0, Step, 0), FVector(0, -Step, 0) })
		{
			if (IsFloorAt(Placement.Centre + Offset))
			{
				bTouches = true;
				break;
			}
		}
		if (!bTouches)
		{
			return EGaspBuildCheck::NotAdjacent;
		}
	}
	else
	{
		TArray<FVector, TInlineAllocator<5>> Samples;
		RigBuildFootprintSamples(Bounds, Samples);
		for (const FVector& Sample : Samples)
		{
			if (!IsFloorAt(Sample))
			{
				return EGaspBuildCheck::OffRig;
			}
		}
	}

	for (const FGaspPlacedPiece& Piece : Placed)
	{
		const FGaspPieceDef* Other = GaspBuild::FindPiece(Piece.Placement.PieceId);
		if (Other && GaspBuild::BoxesOverlap(Bounds, GaspBuild::PlacedBounds(*Other, Piece.Placement)))
		{
			return EGaspBuildCheck::OverlapsPiece;
		}
	}

	if (const AGaspRig* Rig = GetRig())
	{
		for (const FBox& Obstacle : Rig->GetBuildObstacles())
		{
			if (GaspBuild::BoxesOverlap(Bounds, Obstacle))
			{
				return EGaspBuildCheck::BlocksRig;
			}
		}
	}

	for (const FBox& Blocker : ExtraBlockers)
	{
		if (GaspBuild::BoxesOverlap(Bounds, Blocker))
		{
			return EGaspBuildCheck::BlocksPlayer;
		}
	}
	return EGaspBuildCheck::Ok;
}

void UGaspRigBuildComponent::GetFreePorts(TArray<TPair<FVector, FVector>>& OutPorts) const
{
	for (const FGaspPlacedPiece& Piece : Placed)
	{
		const FGaspPieceDef* Def = GaspBuild::FindPiece(Piece.Placement.PieceId);
		if (!Def)
		{
			continue;
		}
		for (int32 Port = 0; Port < Def->Ports.Num(); ++Port)
		{
			if (Piece.PortLinks.IsValidIndex(Port) && Piece.PortLinks[Port] == 0)
			{
				OutPorts.Emplace(GaspBuild::PlacedPortLocation(*Def, Piece.Placement, Port), GaspBuild::PlacedPortDirection(*Def, Piece.Placement, Port));
			}
		}
	}
}

FGaspPlacement UGaspRigBuildComponent::SnapPlacement(FName PieceId, const FVector& DeckPoint, int32 Turns) const
{
	const FGaspPieceDef* Def = GaspBuild::FindPiece(PieceId);
	if (!Def)
	{
		FGaspPlacement None;
		None.PieceId = PieceId;
		return None;
	}

	// End snap: the nearest free end within reach of the aim point, on the floor, with the aim out past the end (aiming
	// at the piece itself means the grid cell there, not the next one along).
	if (!Def->Ports.IsEmpty())
	{
		TArray<TPair<FVector, FVector>> FreePorts;
		GetFreePorts(FreePorts);
		const TPair<FVector, FVector>* Best = nullptr;
		double BestDistSq = FMath::Square(GaspBuild::EndSnapRadius);
		for (const TPair<FVector, FVector>& Port : FreePorts)
		{
			const FVector Offset(DeckPoint.X - Port.Key.X, DeckPoint.Y - Port.Key.Y, 0.0);
			const double DistSq = Offset.SizeSquared();
			if (FVector::DotProduct(Offset, Port.Value) >= 0.0 && DistSq <= BestDistSq)
			{
				BestDistSq = DistSq;
				Best = &Port;
			}
		}
		if (Best)
		{
			// Keep the player's turn if one of the piece's ends then faces the free end; otherwise turn it until one does.
			for (int32 Extra = 0; Extra < 4; ++Extra)
			{
				FGaspPlacement Candidate;
				Candidate.PieceId = PieceId;
				Candidate.Turns = GaspBuild::NormaliseTurns(Turns + Extra);
				for (int32 Port = 0; Port < Def->Ports.Num(); ++Port)
				{
					const FVector Direction = GaspBuild::RotateQuarter(Def->Ports[Port].Direction, Candidate.Turns);
					if (FVector::DotProduct(Direction, Best->Value) < -0.99)
					{
						Candidate.Centre = Best->Key - GaspBuild::RotateQuarter(Def->Ports[Port].Location, Candidate.Turns);
						Candidate.Centre.Z = 0.0;
						return Candidate;
					}
				}
			}
		}
	}
	return GaspBuild::SnapToGrid(*Def, DeckPoint, Turns);
}

AGaspBuildPiece* UGaspRigBuildComponent::Place(const FGaspPlacement& Placement, TConstArrayView<FBox> ExtraBlockers, EGaspBuildCheck* OutCheck)
{
	const EGaspBuildCheck Check = CheckPlacement(Placement, ExtraBlockers);
	if (OutCheck)
	{
		*OutCheck = Check;
	}
	AGaspRig* Rig = GetRig();
	UWorld* World = GetWorld();
	const FGaspPieceDef* Def = GaspBuild::FindPiece(Placement.PieceId);
	if (Check != EGaspBuildCheck::Ok || !Rig || !World || !Def)
	{
		return nullptr;
	}

	FActorSpawnParameters Params;
	Params.Owner = Rig;
	Params.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
	const FTransform Local(FRotator(0.f, GaspBuild::TurnsToYaw(Placement.Turns), 0.f), Placement.Centre);
	AGaspBuildPiece* Actor = World->SpawnActor<AGaspBuildPiece>(AGaspBuildPiece::StaticClass(), Local * Rig->GetDeckTransform(), Params);
	if (!Actor)
	{
		return nullptr;
	}
	Actor->Build(*Def, false);
	// Ride the deck, at exactly the placement.
	Actor->AttachToComponent(Rig->GetRootComponent(), FAttachmentTransformRules::SnapToTargetNotIncludingScale);
	Actor->SetActorRelativeTransform(Local);

	FGaspPlacedPiece& Piece = Placed.AddDefaulted_GetRef();
	Piece.Handle = NextHandle++;
	Piece.Actor = Actor;
	Piece.Placement = Placement;
	Piece.Placement.Turns = GaspBuild::NormaliseTurns(Placement.Turns);
	Actor->SetHandle(Piece.Handle);
	Actor->SetPlacement(Piece.Placement);

	// Plumbing, and the machines wired to the simulation (F8).
	Gasp::Sim::FRigSim& Sim = GetSim();
	Gasp::Sim::FFluidSystem& Fluids = Sim.GetFluids();
	switch (Def->Kind)
	{
	case EGaspPieceKind::Pipe:
	case EGaspPieceKind::Tank:
	case EGaspPieceKind::Scoop:
	case EGaspPieceKind::Condenser:
	{
		const int32 FluidPiece = Fluids.AddPiece(Def->FluidVolume);
		Piece.FluidPieces.Add(FluidPiece);
		Piece.PortFluidPieces.Init(FluidPiece, Def->Ports.Num());
		if (Def->Kind == EGaspPieceKind::Scoop)
		{
			Piece.ScoopId = Fluids.AddScoop(FluidPiece);
			Sim.AddScoop(Piece.ScoopId);
		}
		else if (Def->Kind == EGaspPieceKind::Condenser)
		{
			Piece.CondenserId = Sim.AddCondenser(FluidPiece);
		}
		break;
	}
	case EGaspPieceKind::Burner:
	{
		// Fuel in at the first end, oxygen at the second: two volumes with nothing between them.
		const int32 Fuel = Fluids.AddPiece(Def->FluidVolume);
		const int32 Oxygen = Fluids.AddPiece(Def->FluidVolume);
		Piece.FluidPieces = { Fuel, Oxygen };
		Piece.PortFluidPieces = { Fuel, Oxygen };
		Sim.SetBurnerFeeds(Fuel, Oxygen);
		break;
	}
	case EGaspPieceKind::Reactor:
		Sim.SetReactorInstalled(true);
		break;
	case EGaspPieceKind::Engine:
	{
		// F19: methane in at the first end, oxygen at the second, as the burner; the thrust acts at the propeller's hub.
		const int32 Methane = Fluids.AddPiece(Def->FluidVolume);
		const int32 Oxygen = Fluids.AddPiece(Def->FluidVolume);
		Piece.FluidPieces = { Methane, Oxygen };
		Piece.PortFluidPieces = { Methane, Oxygen };
		const FVector Hub = Placement.Centre + FVector(0.0, 0.0, Gasp::Sim::EngineTuning::HubHeight * 100.0);
		Sim.GetEngine().Install(Methane, Oxygen, Hub / 100.0);
		break;
	}
	case EGaspPieceKind::Separator:
	{
		// F19: a scoop that keeps only the methane, run and stopped with the others.
		const int32 FluidPiece = Fluids.AddPiece(Def->FluidVolume);
		Piece.FluidPieces.Add(FluidPiece);
		Piece.PortFluidPieces.Init(FluidPiece, Def->Ports.Num());
		Piece.ScoopId = Fluids.AddScoop(FluidPiece, Gasp::Sim::EngineTuning::SeparatorIntakeRate, Gasp::Sim::FluidTuning::DefaultScoopMaxPressure);
		Fluids.SetScoopKeepsOnly(Piece.ScoopId, Gasp::Sim::EGasSpecies::CH4);
		Sim.AddScoop(Piece.ScoopId);
		break;
	}
	case EGaspPieceKind::Valve:
	{
		// One volume per end, the F3 valve between them. Placed open, so a run carries on through it.
		const int32 SideA = Fluids.AddPiece(Def->FluidVolume);
		const int32 SideB = Fluids.AddPiece(Def->FluidVolume);
		Piece.FluidPieces = { SideA, SideB };
		Piece.PortFluidPieces = { SideA, SideB };
		Piece.ValveId = Fluids.AddValve(SideA, SideB);
		Piece.bValveOpen = Fluids.SetValveOpen(Piece.ValveId, true);
		Actor->SetIndicatorOn(Piece.bValveOpen);
		break;
	}
	default:
		break;
	}
	Piece.PortLinks.Init(0, Def->Ports.Num());

	// Join every end that meets a free end facing it.
	const int32 NewIndex = Placed.Num() - 1;
	for (int32 Port = 0; Port < Def->Ports.Num(); ++Port)
	{
		const FVector Location = GaspBuild::PlacedPortLocation(*Def, Placed[NewIndex].Placement, Port);
		const FVector Direction = GaspBuild::PlacedPortDirection(*Def, Placed[NewIndex].Placement, Port);
		for (int32 OtherIndex = 0; OtherIndex < Placed.Num() && Placed[NewIndex].PortLinks[Port] == 0; ++OtherIndex)
		{
			if (OtherIndex == NewIndex)
			{
				continue;
			}
			FGaspPlacedPiece& Other = Placed[OtherIndex];
			const FGaspPieceDef* OtherDef = GaspBuild::FindPiece(Other.Placement.PieceId);
			if (!OtherDef)
			{
				continue;
			}
			for (int32 OtherPort = 0; OtherPort < OtherDef->Ports.Num(); ++OtherPort)
			{
				if (Other.PortLinks[OtherPort] != 0)
				{
					continue;
				}
				const FVector OtherLocation = GaspBuild::PlacedPortLocation(*OtherDef, Other.Placement, OtherPort);
				const FVector OtherDirection = GaspBuild::PlacedPortDirection(*OtherDef, Other.Placement, OtherPort);
				if (FVector::Dist(Location, OtherLocation) <= RigBuildPortMatchDistance && FVector::DotProduct(Direction, OtherDirection) < -0.99)
				{
					Placed[NewIndex].PortLinks[Port] = Other.Handle;
					Other.PortLinks[OtherPort] = Placed[NewIndex].Handle;
					Fluids.Connect(Placed[NewIndex].PortFluidPieces[Port], Other.PortFluidPieces[OtherPort]);
					break;
				}
			}
		}
	}

	// A load on the simulation at the piece's centre (rig-frame metres): dry mass plus its volumes' share of the fluid.
	const FVector Centre = GaspBuild::PlacedBounds(*Def, Placed[NewIndex].Placement).GetCenter();
	Placed[NewIndex].LoadId = Sim.AddLoad(Def->DryMassKg, Centre / 100.0, Placed[NewIndex].FluidPieces);
	Rig->SetPointMass(Placed[NewIndex].Handle, Centre, GetPieceMass(Placed[NewIndex]));
	return Actor;
}

bool UGaspRigBuildComponent::FramesStayConnectedWithout(int32 IgnoreHandle) const
{
	// Flood from the frames next to the deck through frames next to each other.
	TArray<const FGaspPlacedPiece*> Frames;
	for (const FGaspPlacedPiece& Piece : Placed)
	{
		if (Piece.Handle != IgnoreHandle && Piece.Placement.PieceId == FName(TEXT("Frame")))
		{
			Frames.Add(&Piece);
		}
	}
	TSet<int32> Reached;
	TArray<const FGaspPlacedPiece*> Open;
	const double Step = GaspBuild::FrameCell;
	const FVector Offsets[] = { FVector(Step, 0, 0), FVector(-Step, 0, 0), FVector(0, Step, 0), FVector(0, -Step, 0) };
	for (const FGaspPlacedPiece* Frame : Frames)
	{
		for (const FVector& Offset : Offsets)
		{
			if (AGaspRig::IsOverDeck(Frame->Placement.Centre + Offset))
			{
				Reached.Add(Frame->Handle);
				Open.Add(Frame);
				break;
			}
		}
	}
	while (!Open.IsEmpty())
	{
		const FGaspPlacedPiece* Frame = Open.Pop();
		for (const FGaspPlacedPiece* Other : Frames)
		{
			if (!Reached.Contains(Other->Handle) && FVector::Dist(Frame->Placement.Centre, Other->Placement.Centre) < Step + 1.0)
			{
				Reached.Add(Other->Handle);
				Open.Add(Other);
			}
		}
	}
	return Reached.Num() == Frames.Num();
}

bool UGaspRigBuildComponent::CanRemove(const AGaspBuildPiece* Actor) const
{
	const FGaspPlacedPiece* Piece = FindPlaced(Actor);
	const FGaspPieceDef* Def = Piece ? GaspBuild::FindPiece(Piece->Placement.PieceId) : nullptr;
	if (!Def)
	{
		return false;
	}
	if (Def->Kind != EGaspPieceKind::Frame)
	{
		return true;
	}
	// A frame with something standing on it, or holding other frames to the deck, stays.
	const FBox Bounds = GaspBuild::PlacedBounds(*Def, Piece->Placement);
	for (const FGaspPlacedPiece& Other : Placed)
	{
		const FGaspPieceDef* OtherDef = GaspBuild::FindPiece(Other.Placement.PieceId);
		if (Other.Handle != Piece->Handle && OtherDef && OtherDef->Kind != EGaspPieceKind::Frame
			&& RigBuildOverlapsXY(Bounds, GaspBuild::PlacedBounds(*OtherDef, Other.Placement)))
		{
			return false;
		}
	}
	return FramesStayConnectedWithout(Piece->Handle);
}

bool UGaspRigBuildComponent::Remove(AGaspBuildPiece* Actor)
{
	if (!CanRemove(Actor))
	{
		return false;
	}
	const int32 Handle = Actor->GetHandle();
	const int32 Index = Placed.IndexOfByPredicate([Handle](const FGaspPlacedPiece& Piece) { return Piece.Handle == Handle; });
	if (Index == INDEX_NONE)
	{
		return false;
	}

	// Free the ends that met this piece.
	for (FGaspPlacedPiece& Other : Placed)
	{
		for (int32& Link : Other.PortLinks)
		{
			if (Link == Handle)
			{
				Link = 0;
			}
		}
	}

	// Unwire its machine and its load (F8).
	Gasp::Sim::FRigSim& Sim = GetSim();
	const FGaspPlacedPiece& Removed = Placed[Index];
	Sim.RemoveLoad(Removed.LoadId);
	if (Removed.ScoopId != 0)
	{
		Sim.RemoveScoop(Removed.ScoopId);
	}
	if (Removed.CondenserId != 0)
	{
		Sim.RemoveCondenser(Removed.CondenserId);
	}
	if (const FGaspPieceDef* Def = GaspBuild::FindPiece(Removed.Placement.PieceId))
	{
		if (Def->Kind == EGaspPieceKind::Burner)
		{
			Sim.SetBurnerFeeds(0, 0);
		}
		else if (Def->Kind == EGaspPieceKind::Reactor)
		{
			Sim.SetReactorInstalled(false);
		}
		else if (Def->Kind == EGaspPieceKind::Engine)
		{
			Sim.GetEngine().Remove();
		}
	}

	// F3 deconstruct: the piece's share of the fluid goes to the sink; the rest splits where the piece held it.
	for (const int32 FluidPiece : Removed.FluidPieces)
	{
		Sim.GetFluids().DeconstructPiece(FluidPiece, GaspBuild::RemovedSink());
	}

	if (AGaspRig* Rig = GetRig())
	{
		Rig->RemovePointMass(Handle);
	}
	Placed.RemoveAt(Index);
	Actor->Destroy();
	return true;
}

AGaspBuildPiece* UGaspRigBuildComponent::FindPieceAlongRay(const FVector& DeckOrigin, const FVector& DeckDirection, double MaxDistance) const
{
	AGaspBuildPiece* Best = nullptr;
	double BestDistance = MaxDistance;
	const FVector Direction = DeckDirection.GetSafeNormal();
	for (const FGaspPlacedPiece& Piece : Placed)
	{
		const FGaspPieceDef* Def = GaspBuild::FindPiece(Piece.Placement.PieceId);
		if (!Def || !Piece.Actor.IsValid())
		{
			continue;
		}
		const double Distance = GaspBuild::RayBoxDistance(GaspBuild::PlacedBounds(*Def, Piece.Placement), DeckOrigin, Direction);
		if (Distance >= 0.0 && Distance <= BestDistance)
		{
			BestDistance = Distance;
			Best = Piece.Actor.Get();
		}
	}
	return Best;
}

bool UGaspRigBuildComponent::SetValveOpen(AGaspBuildPiece* Actor, bool bOpen)
{
	FGaspPlacedPiece* Piece = Actor ? FindPlacedMutable(Actor->GetHandle()) : nullptr;
	if (!Piece || Piece->ValveId == 0)
	{
		return false;
	}
	if (!GetFluids().SetValveOpen(Piece->ValveId, bOpen))
	{
		return false;
	}
	Piece->bValveOpen = bOpen;
	Actor->SetIndicatorOn(bOpen);
	return true;
}

bool UGaspRigBuildComponent::IsValveOpen(const AGaspBuildPiece* Actor) const
{
	const FGaspPlacedPiece* Piece = FindPlaced(Actor);
	return Piece && Piece->ValveId != 0 && Piece->bValveOpen;
}

double UGaspRigBuildComponent::GetPieceMass(const FGaspPlacedPiece& Piece) const
{
	const FGaspPieceDef* Def = GaspBuild::FindPiece(Piece.Placement.PieceId);
	double Kg = Def ? Def->DryMassKg : 0.0;
	const Gasp::Sim::FFluidSystem& Fluids = GetFluids();
	for (const int32 FluidPiece : Piece.FluidPieces)
	{
		Kg += Fluids.GetPieceMass(FluidPiece);
	}
	return Kg;
}

Gasp::Sim::FRigSim& UGaspRigBuildComponent::GetSim() const
{
	const AGaspRig* Rig = GetRig();
	check(Rig && Rig->GetRigSim());
	return Rig->GetRigSim()->GetSim();
}

Gasp::Sim::FFluidSystem& UGaspRigBuildComponent::GetFluids()
{
	return GetSim().GetFluids();
}

const Gasp::Sim::FFluidSystem& UGaspRigBuildComponent::GetFluids() const
{
	return GetSim().GetFluids();
}

TArray<const FGaspPlacedPiece*> UGaspRigBuildComponent::GetPlacedOfKind(EGaspPieceKind Kind) const
{
	TArray<const FGaspPlacedPiece*> Out;
	for (const FGaspPlacedPiece& Piece : Placed)
	{
		const FGaspPieceDef* Def = GaspBuild::FindPiece(Piece.Placement.PieceId);
		if (Def && Def->Kind == Kind)
		{
			Out.Add(&Piece);
		}
	}
	return Out;
}

void UGaspRigBuildComponent::UpdateMasses()
{
	AGaspRig* Rig = GetRig();
	if (!Rig)
	{
		return;
	}
	for (const FGaspPlacedPiece& Piece : Placed)
	{
		if (const FGaspPieceDef* Def = GaspBuild::FindPiece(Piece.Placement.PieceId))
		{
			Rig->SetPointMass(Piece.Handle, GaspBuild::PlacedBounds(*Def, Piece.Placement).GetCenter(), GetPieceMass(Piece));
		}
	}
}

void UGaspRigBuildComponent::TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction)
{
	Super::TickComponent(DeltaTime, TickType, ThisTickFunction);
	// The rig's simulation steps the plumbing (AGaspRig::StepRig); this only mirrors the masses for the rig's list.
	if (!Placed.IsEmpty())
	{
		UpdateMasses();
	}
}

void UGaspRigBuildComponent::EndPlay(const EEndPlayReason::Type EndPlayReason)
{
	Placed.Reset();
	Super::EndPlay(EndPlayReason);
}
