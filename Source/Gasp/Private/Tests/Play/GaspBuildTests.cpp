// Tests for building on the rig (backlog F7). They build a headless game world with the rig and the player
// (GaspPlayTestWorld.h) and drive the player's build tool through the same functions the gamepad actions call, aiming
// it at deck points. Fluid is put into the plumbing with F3's own scoop, so every amount comes from the game's code.

#include "GaspPlayTestWorld.h"

#include "Play/Build/GaspBuildPiece.h"
#include "Play/Build/GaspBuildPieces.h"
#include "Play/Build/GaspPieceInfo.h"
#include "Play/Build/GaspBuildToolComponent.h"
#include "Play/Build/GaspRigBuildComponent.h"
#include "Sim/GaspFluids.h"
#include "Sim/GaspRigSim.h"

#if WITH_DEV_AUTOMATION_TESTS

namespace
{
	/** Picks a piece on the wheel as a player would: hold Y, push the stick at its slice, let go. */
	bool BuildTestPick(UGaspBuildToolComponent* Tool, FName PieceId)
	{
		const int32 Index = GaspBuild::FindPieceIndex(PieceId);
		const int32 Count = GaspBuild::GetPieces().Num();
		Tool->WheelPressed();
		Tool->WheelStick(GaspBuild::WheelStickForSlice(Index, Count));
		Tool->WheelReleased();
		return Tool->IsBuilding() && Tool->GetSelectedDef() && Tool->GetSelectedDef()->Id == PieceId;
	}

	/** Aims at a deck point and pulls the right trigger. Returns the placed piece or nullptr. */
	AGaspBuildPiece* BuildTestPlaceAt(UGaspBuildToolComponent* Tool, const AGaspRig* Rig, const FVector& DeckPoint)
	{
		Tool->AimAtWorld(Rig->DeckToWorld(DeckPoint));
		Tool->Place();
		return Tool->GetLastPlaced();
	}

	/** Aims at the middle of a placed piece's top and pulls the left trigger (from above, so neighbours don't get in the way). */
	bool BuildTestRemove(UGaspBuildToolComponent* Tool, const AGaspRig* Rig, const AGaspBuildPiece* Piece)
	{
		const FGaspPieceDef* Def = GaspBuild::FindPiece(Piece->GetPieceId());
		const FBox Bounds = GaspBuild::PlacedBounds(*Def, Piece->GetPlacement());
		Tool->AimAtWorld(Rig->DeckToWorld(FVector(Bounds.GetCenter().X, Bounds.GetCenter().Y, Bounds.Max.Z - 1.0)));
		Tool->Remove();
		return Tool->GetLastRemoveWorked();
	}

	/** Every element's moles in the plumbing and in every sink. */
	TArray<double> BuildTestElementTotals(const Gasp::Sim::FFluidSystem& Fluids)
	{
		TArray<double> Totals;
		const Gasp::Sim::FFluidContents InPipes = Fluids.GetTotalContents();
		for (int32 Element = 0; Element < Gasp::Sim::ChemicalElementCount; ++Element)
		{
			double Moles = InPipes.GetElementMoles(static_cast<Gasp::Sim::EElement>(Element));
			for (const TPair<FName, Gasp::Sim::FFluidContents>& Sink : Fluids.GetSinks())
			{
				Moles += Sink.Value.GetElementMoles(static_cast<Gasp::Sim::EElement>(Element));
			}
			Totals.Add(Moles);
		}
		return Totals;
	}

	int32 BuildTestNetworkOf(const UGaspRigBuildComponent* Build, const AGaspBuildPiece* Piece, int32 PortIndex = 0)
	{
		const FGaspPlacedPiece* Placed = Build->FindPlaced(Piece);
		return Placed && Placed->PortFluidPieces.IsValidIndex(PortIndex) ? Build->GetFluids().GetNetworkOf(Placed->PortFluidPieces[PortIndex]) : 0;
	}

	/** A world with the rig and the player standing at a deck point, settled for a few frames. */
	struct FBuildTestScene
	{
		explicit FBuildTestScene(const FVector& PlayerFeet)
		{
			Rig = World.SpawnRig();
			Player = World.SpawnPlayer(Rig, PlayerFeet);
			for (int32 Frame = 0; Frame < 10; ++Frame)
			{
				World.Tick();
			}
			Tool = Player->GetBuildTool();
			Build = Rig->GetBuild();
		}

		GaspPlayTest::FPlayWorld World;
		AGaspRig* Rig = nullptr;
		AGaspPlayerCharacter* Player = nullptr;
		UGaspBuildToolComponent* Tool = nullptr;
		UGaspRigBuildComponent* Build = nullptr;
	};
}

// ---------------------------------------------------------------------------------------------------------------
// The wheel picks every slice from its stick direction, and quarter turns match the actor's yaw.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspBuildWheelAndTurnsTest, "Gasp.Play.Build.WheelAndTurns", GaspPlayTest::PlayTestFlags)

bool FGaspBuildWheelAndTurnsTest::RunTest(const FString& Parameters)
{
	const int32 Count = GaspBuild::GetPieces().Num();
	TestTrue(TEXT("the wheel has a frame, four pipe pieces, a tank, a scoop, F8's condenser, burner and reactor, and F19's engine and methane separator"), Count == 12);
	for (int32 Slice = 0; Slice < Count; ++Slice)
	{
		const FVector2D Stick = GaspBuild::WheelStickForSlice(Slice, Count);
		TestEqual(FString::Printf(TEXT("stick at slice %d picks it"), Slice), GaspBuild::WheelSliceForStick(Stick, Count), Slice);
		TestEqual(FString::Printf(TEXT("a light push at slice %d picks nothing"), Slice), GaspBuild::WheelSliceForStick(Stick * 0.3f, Count), (int32)INDEX_NONE);
	}
	for (int32 Turns = 0; Turns < 4; ++Turns)
	{
		const FQuat Yaw = FRotator(0.f, GaspBuild::TurnsToYaw(Turns), 0.f).Quaternion();
		for (const FVector& V : { FVector(25.f, 0.f, 50.f), FVector(0.f, 25.f, 50.f), FVector(75.f, -10.f, 3.f) })
		{
			TestTrue(FString::Printf(TEXT("%d quarter turns of %s match the yaw"), Turns, *V.ToString()),
				GaspBuild::RotateQuarter(V, Turns).Equals(Yaw.RotateVector(V), 1e-3));
		}
	}
	for (const FGaspPieceDef& Def : GaspBuild::GetPieces())
	{
		TestTrue(FString::Printf(TEXT("%s has an odd footprint"), *Def.Label), Def.FootprintCells % 2 == 1);
		TestTrue(FString::Printf(TEXT("%s has mass"), *Def.Label), Def.DryMassKg > 0.0);
		TestTrue(FString::Printf(TEXT("%s carries fluid if and only if it has ends"), *Def.Label), Def.CarriesFluid() == !Def.Ports.IsEmpty() && (Def.FluidVolume > 0.0) == Def.CarriesFluid());
	}
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// Every piece in the table can be picked on the wheel, placed with the right trigger and removed with the left.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspBuildPlaceAndRemoveTest, "Gasp.Play.Build.PlaceAndRemoveEveryPiece", GaspPlayTest::PlayTestFlags)

bool FGaspBuildPlaceAndRemoveTest::RunTest(const FString& Parameters)
{
	// The player stands by the port gate, so a frame can go outboard and the rest on the deck.
	FBuildTestScene Scene(FVector(-700.f, -450.f, 0.f));
	for (const FGaspPieceDef& Def : GaspBuild::GetPieces())
	{
		const bool bFrame = Def.Kind == EGaspPieceKind::Frame;
		const FVector Spot = bFrame ? FVector(-700.f, -700.f, 0.f) : FVector(-475.f, -225.f, 0.f);
		TestTrue(FString::Printf(TEXT("%s: picked on the wheel"), *Def.Label), BuildTestPick(Scene.Tool, Def.Id));

		AGaspBuildPiece* Piece = BuildTestPlaceAt(Scene.Tool, Scene.Rig, Spot);
		if (!TestNotNull(FString::Printf(TEXT("%s: placed (check: %s)"), *Def.Label, LexToString(Scene.Tool->GetGhostCheck())), Piece))
		{
			continue;
		}
		TestEqual(FString::Printf(TEXT("%s: one piece on the rig"), *Def.Label), Scene.Build->GetPieceCount(), 1);
		TestTrue(FString::Printf(TEXT("%s: the right piece"), *Def.Label), Piece->GetPieceId() == Def.Id);
		TestTrue(FString::Printf(TEXT("%s: attached to the rig"), *Def.Label), Piece->GetAttachParentActor() == Scene.Rig);
		TestTrue(FString::Printf(TEXT("%s: placed exactly on the aimed cell"), *Def.Label), Piece->GetPlacement().Centre == Spot);
		const FVector Relative = Piece->GetRootComponent()->GetRelativeLocation();
		TestTrue(FString::Printf(TEXT("%s: the actor sits there on the deck (off by %g cm)"), *Def.Label, FVector::Dist(Relative, Spot)), Relative.Equals(Spot, 1e-4));
		TestEqual(FString::Printf(TEXT("%s: one fluid volume per side, none for a frame"), *Def.Label),
			Scene.Build->GetFluids().GetNetworkIds().Num(), Def.FluidVolumeCount());
		TestEqual(FString::Printf(TEXT("%s: its dry mass is on the rig's list"), *Def.Label), Scene.Rig->GetAddedMassKg(), Def.DryMassKg, 1e-9);

		TestTrue(FString::Printf(TEXT("%s: removed"), *Def.Label), BuildTestRemove(Scene.Tool, Scene.Rig, Piece));
		TestEqual(FString::Printf(TEXT("%s: nothing left on the rig"), *Def.Label), Scene.Build->GetPieceCount(), 0);
		TestTrue(FString::Printf(TEXT("%s: the actor is gone"), *Def.Label), !IsValid(Piece));
		TestEqual(FString::Printf(TEXT("%s: no fluid volume left"), *Def.Label), Scene.Build->GetFluids().GetNetworkIds().Num(), 0);
		TestTrue(FString::Printf(TEXT("%s: its mass is off the rig's list"), *Def.Label), Scene.Rig->GetPointMasses().IsEmpty());
	}

	// Putting the tool away hides the ghost and stops the triggers.
	Scene.Tool->PutAway();
	TestFalse(TEXT("put away: not building"), Scene.Tool->IsBuilding());
	TestTrue(TEXT("put away: no ghost"), Scene.Tool->GetGhostActor() == nullptr);
	Scene.Tool->AimAtWorld(Scene.Rig->DeckToWorld(FVector(-475.f, -225.f, 0.f)));
	Scene.Tool->Place();
	TestEqual(TEXT("put away: the trigger places nothing"), Scene.Build->GetPieceCount(), 0);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// Pieces snap exactly onto the grid, and onto free pipe ends and machine ports.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspBuildSnappingTest, "Gasp.Play.Build.SnapsToGridAndEnds", GaspPlayTest::PlayTestFlags)

bool FGaspBuildSnappingTest::RunTest(const FString& Parameters)
{
	FBuildTestScene Scene(FVector(-700.f, -450.f, 0.f));
	const FGaspPieceDef* Straight = GaspBuild::FindPiece(TEXT("PipeStraight"));
	const FGaspPieceDef* Elbow = GaspBuild::FindPiece(TEXT("PipeElbow"));
	const FGaspPieceDef* Tank = GaspBuild::FindPiece(TEXT("Tank"));

	// Grid: an untidy aim point lands on the cell's centre, exactly.
	BuildTestPick(Scene.Tool, Straight->Id);
	AGaspBuildPiece* Pipe = BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(-463.7f, -212.2f, 0.f));
	if (!TestNotNull(TEXT("straight pipe placed"), Pipe))
	{
		return false;
	}
	TestTrue(TEXT("pipe centre is the cell centre, exactly"), Pipe->GetPlacement().Centre == FVector(-475.f, -225.f, 0.f));
	TestTrue(TEXT("pipe sits there on the deck too"), Scene.Rig->WorldToDeck(Pipe->GetActorLocation()).Equals(FVector(-475.f, -225.f, 0.f), 0.01));
	const FVector FreeEnd = GaspBuild::PlacedPortLocation(*Straight, Pipe->GetPlacement(), 0);
	TestTrue(TEXT("its ends are on cell faces, 50 cm up"), FreeEnd == FVector(-450.f, -225.f, GaspBuild::PortHeight));

	// End: aim 20 cm off the free end with an elbow, unturned. Unturned, no end of it faces the pipe, so it turns.
	BuildTestPick(Scene.Tool, Elbow->Id);
	AGaspBuildPiece* Bend = BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(-432.f, -217.f, 0.f));
	if (!TestNotNull(TEXT("elbow placed"), Bend))
	{
		return false;
	}
	TestEqual(TEXT("the tool's own turn is untouched"), Scene.Tool->GetTurns(), 0);
	bool bMeets = false;
	for (int32 Port = 0; Port < Elbow->Ports.Num(); ++Port)
	{
		if (GaspBuild::PlacedPortLocation(*Elbow, Bend->GetPlacement(), Port) == FreeEnd
			&& GaspBuild::PlacedPortDirection(*Elbow, Bend->GetPlacement(), Port) == FVector(-1.f, 0.f, 0.f))
		{
			bMeets = true;
		}
	}
	TestTrue(TEXT("an end of the elbow meets the pipe's end exactly, facing it"), bMeets);
	TestTrue(TEXT("the elbow's centre is on the grid"), Bend->GetPlacement().Centre == FVector(-425.f, -225.f, 0.f));
	TestTrue(TEXT("the pipe's end is joined"), Scene.Build->FindPlaced(Pipe)->PortLinks[0] == Bend->GetHandle());
	TestTrue(TEXT("pipe and elbow are one F3 network"), BuildTestNetworkOf(Scene.Build, Pipe) == BuildTestNetworkOf(Scene.Build, Bend));

	// Machine port: a tank aimed near the pipe's other end turns so its nozzle meets it.
	BuildTestPick(Scene.Tool, Tank->Id);
	AGaspBuildPiece* Vessel = BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(-510.f, -230.f, 0.f));
	if (!TestNotNull(TEXT("tank placed"), Vessel))
	{
		return false;
	}
	TestTrue(TEXT("tank centre puts its nozzle on the pipe's end"), Vessel->GetPlacement().Centre == FVector(-575.f, -225.f, 0.f));
	TestTrue(TEXT("tank, pipe and elbow are one F3 network"), BuildTestNetworkOf(Scene.Build, Vessel) == BuildTestNetworkOf(Scene.Build, Pipe)
		&& Scene.Build->GetFluids().GetNetworkIds().Num() == 1);

	// Frame grid: 2 m tiles lined up with the deck's edge.
	BuildTestPick(Scene.Tool, TEXT("Frame"));
	AGaspBuildPiece* Tile = BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(-640.f, -655.f, 0.f));
	if (TestNotNull(TEXT("frame placed"), Tile))
	{
		TestTrue(TEXT("frame centre on the 2 m grid against the deck's edge"), Tile->GetPlacement().Centre == FVector(-700.f, -700.f, 0.f));
		const FBox Bounds = GaspBuild::PlacedBounds(*GaspBuild::FindPiece(TEXT("Frame")), Tile->GetPlacement());
		TestEqual(TEXT("frame's inner edge is the deck's edge"), Bounds.Max.Y, -AGaspRig::DeckWidth * 0.5);
		TestEqual(TEXT("frame's top is flush with the deck"), Bounds.Max.Z, 0.0);
	}
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// Overlaps, the sky, the rig's own parts and the player are all refused; the trigger then places nothing.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspBuildRefusalsTest, "Gasp.Play.Build.RefusesBadPlacements", GaspPlayTest::PlayTestFlags)

bool FGaspBuildRefusalsTest::RunTest(const FString& Parameters)
{
	FBuildTestScene Scene(FVector(-700.f, -450.f, 0.f));

	auto ExpectRefused = [&](FName PieceId, const FVector& Aim, EGaspBuildCheck Expected, const TCHAR* What)
	{
		BuildTestPick(Scene.Tool, PieceId);
		const int32 Before = Scene.Build->GetPieceCount();
		AGaspBuildPiece* Piece = BuildTestPlaceAt(Scene.Tool, Scene.Rig, Aim);
		TestTrue(FString::Printf(TEXT("%s: refused as '%s' (got '%s')"), What, LexToString(Expected), LexToString(Scene.Tool->GetGhostCheck())),
			Scene.Tool->GetGhostCheck() == Expected);
		TestTrue(FString::Printf(TEXT("%s: nothing placed"), What), Piece == nullptr && Scene.Build->GetPieceCount() == Before);
		TestTrue(FString::Printf(TEXT("%s: the ghost shows red"), What), Scene.Tool->GetGhostActor() && !Scene.Tool->GetGhostActor()->IsHidden());
	};

	BuildTestPick(Scene.Tool, TEXT("PipeStraight"));
	TestNotNull(TEXT("a pipe to overlap"), BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(-475.f, -225.f, 0.f)));

	ExpectRefused(TEXT("PipeStraight"), FVector(-475.f, -225.f, 0.f), EGaspBuildCheck::OverlapsPiece, TEXT("a pipe on a pipe"));
	ExpectRefused(TEXT("Tank"), FVector(-470.f, -180.f, 0.f), EGaspBuildCheck::OverlapsPiece, TEXT("a tank over a pipe"));
	ExpectRefused(TEXT("PipeStraight"), FVector(-700.f, -650.f, 0.f), EGaspBuildCheck::OffRig, TEXT("a pipe over the sky"));
	ExpectRefused(TEXT("Frame"), FVector(-500.f, -300.f, 0.f), EGaspBuildCheck::OverlapsDeck, TEXT("a frame on the deck"));
	ExpectRefused(TEXT("Frame"), FVector(-1100.f, -700.f, 0.f), EGaspBuildCheck::NotAdjacent, TEXT("a frame off the deck's corner"));
	ExpectRefused(TEXT("PipeStraight"), FVector(-475.f, -590.f, 0.f), EGaspBuildCheck::BlocksRig, TEXT("a pipe through the railing"));
	ExpectRefused(TEXT("PipeStraight"), FVector(-700.f, -450.f, 0.f), EGaspBuildCheck::BlocksPlayer, TEXT("a pipe at the player's feet"));

	// A frame outboard makes floor where there was sky: the pipe that was refused there now fits.
	BuildTestPick(Scene.Tool, TEXT("Frame"));
	AGaspBuildPiece* Tile = BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(-700.f, -700.f, 0.f));
	TestNotNull(TEXT("frame outboard"), Tile);
	BuildTestPick(Scene.Tool, TEXT("PipeStraight"));
	Scene.Tool->AimAtWorld(Scene.Rig->DeckToWorld(FVector(-700.f, -650.f, 0.f)));
	Scene.Tool->UpdateAim();
	TestTrue(TEXT("the pipe refused over the sky now fits on the frame"), Scene.Tool->HasGhost() && Scene.Tool->GetGhostCheck() == EGaspBuildCheck::Ok);
	// Put one at the frame's far corner, out of the line of sight to the frame's middle.
	AGaspBuildPiece* OnTile = BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(-760.f, -760.f, 0.f));
	TestNotNull(TEXT("a pipe on the frame"), OnTile);

	// A frame something stands on stays put.
	if (Tile && OnTile)
	{
		TestFalse(TEXT("the frame under a pipe can't be removed"), BuildTestRemove(Scene.Tool, Scene.Rig, Tile));
		TestTrue(TEXT("the pipe on it can"), BuildTestRemove(Scene.Tool, Scene.Rig, OnTile));
		TestTrue(TEXT("then the frame can"), BuildTestRemove(Scene.Tool, Scene.Rig, Tile));
	}
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// Pipes joined end to end are one F3 network; removing a middle piece or closing a middle valve splits it.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspBuildNetworksTest, "Gasp.Play.Build.PipesFormNetworks", GaspPlayTest::PlayTestFlags)

bool FGaspBuildNetworksTest::RunTest(const FString& Parameters)
{
	FBuildTestScene Scene(FVector(-600.f, -300.f, 0.f));
	const Gasp::Sim::FFluidSystem& Fluids = Scene.Build->GetFluids();

	// Three straights in a row.
	BuildTestPick(Scene.Tool, TEXT("PipeStraight"));
	AGaspBuildPiece* A = BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(-475.f, -225.f, 0.f));
	AGaspBuildPiece* B = BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(-425.f, -225.f, 0.f));
	AGaspBuildPiece* C = BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(-375.f, -225.f, 0.f));
	if (!TestTrue(TEXT("three pipes placed"), A && B && C))
	{
		return false;
	}
	TestTrue(TEXT("three pipes end to end are one network"), BuildTestNetworkOf(Scene.Build, A) == BuildTestNetworkOf(Scene.Build, B)
		&& BuildTestNetworkOf(Scene.Build, B) == BuildTestNetworkOf(Scene.Build, C) && Fluids.GetNetworkIds().Num() == 1);
	TestEqual(TEXT("its volume is the three pipes'"), Fluids.GetNetwork(BuildTestNetworkOf(Scene.Build, A))->GetVolume(), 3.0 * GaspBuild::FindPiece(TEXT("PipeStraight"))->FluidVolume, 1e-12);

	TestTrue(TEXT("middle pipe removed"), BuildTestRemove(Scene.Tool, Scene.Rig, B));
	TestTrue(TEXT("removing the middle splits the run in two"), BuildTestNetworkOf(Scene.Build, A) != BuildTestNetworkOf(Scene.Build, C)
		&& Fluids.GetNetworkIds().Num() == 2);
	TestTrue(TEXT("the ends that met it are free again"), Scene.Build->FindPlaced(A)->PortLinks[0] == 0 && Scene.Build->FindPlaced(C)->PortLinks[1] == 0);

	// Put a pipe back in the gap: one network again.
	TestNotNull(TEXT("gap filled"), BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(-425.f, -225.f, 0.f)));
	TestTrue(TEXT("filling the gap joins them again"), BuildTestNetworkOf(Scene.Build, A) == BuildTestNetworkOf(Scene.Build, C));

	// Pipe, valve, pipe: the valve is placed open, so the run is one network once F3 has stepped.
	AGaspBuildPiece* D = BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(-475.f, -125.f, 0.f));
	BuildTestPick(Scene.Tool, TEXT("Valve"));
	AGaspBuildPiece* V = BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(-425.f, -125.f, 0.f));
	BuildTestPick(Scene.Tool, TEXT("PipeStraight"));
	AGaspBuildPiece* E = BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(-375.f, -125.f, 0.f));
	if (!TestTrue(TEXT("pipe, valve, pipe placed"), D && V && E))
	{
		return false;
	}
	Scene.Build->GetFluids().Step();
	TestTrue(TEXT("the valve is open"), Scene.Build->IsValveOpen(V));
	TestTrue(TEXT("through an open valve the run is one network"), BuildTestNetworkOf(Scene.Build, D) == BuildTestNetworkOf(Scene.Build, E));

	// X with the crosshair on the valve closes it.
	Scene.Tool->AimAtWorld(Scene.Rig->DeckToWorld(FVector(-425.f, -125.f, 85.f)));
	TestTrue(TEXT("X turns the valve"), Scene.Tool->UseValveInReach());
	TestFalse(TEXT("the valve is closed"), Scene.Build->IsValveOpen(V));
	TestTrue(TEXT("closing the middle valve splits the run"), BuildTestNetworkOf(Scene.Build, D) != BuildTestNetworkOf(Scene.Build, E));

	TestTrue(TEXT("X opens it again"), Scene.Tool->UseValveInReach());
	Scene.Build->GetFluids().Step();
	TestTrue(TEXT("open again, one network again"), BuildTestNetworkOf(Scene.Build, D) == BuildTestNetworkOf(Scene.Build, E));
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// Removing pieces that hold fluid conserves every element: what leaves the pipes is in F3's sink. The rig's mass list
// carries each piece's dry mass plus its share of the fluid.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspBuildConservationTest, "Gasp.Play.Build.RemovalConservesFluid", GaspPlayTest::PlayTestFlags)

bool FGaspBuildConservationTest::RunTest(const FString& Parameters)
{
	// The player stands to port of the run, so the 2 m tank never blocks the view of the pipes.
	FBuildTestScene Scene(FVector(75.f, 150.f, 0.f));
	Gasp::Sim::FFluidSystem& Fluids = Scene.Build->GetFluids();

	// Tank - pipe - pipe - scoop along the deck.
	BuildTestPick(Scene.Tool, TEXT("Tank"));
	AGaspBuildPiece* Tank = BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(-75.f, 375.f, 0.f));
	BuildTestPick(Scene.Tool, TEXT("PipeStraight"));
	AGaspBuildPiece* PipeA = BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(25.f, 375.f, 0.f));
	AGaspBuildPiece* PipeB = BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(75.f, 375.f, 0.f));
	BuildTestPick(Scene.Tool, TEXT("Scoop"));
	AGaspBuildPiece* Scoop = BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(175.f, 375.f, 0.f));
	if (!TestTrue(TEXT("tank, two pipes and a scoop placed"), Tank && PipeA && PipeB && Scoop))
	{
		return false;
	}
	TestEqual(TEXT("one network"), Fluids.GetNetworkIds().Num(), 1);

	// Run the scoop for 30 s in the working layer (game altitude 0), then stop it.
	const int32 ScoopId = Scene.Build->FindPlaced(Scoop)->ScoopId;
	Fluids.SetRigAltitude(0.0);
	TestTrue(TEXT("scoop starts"), Fluids.SetScoopRunning(ScoopId, true));
	for (int32 Step = 0; Step < 30 * 60; ++Step)
	{
		Fluids.Step();
	}
	Fluids.SetScoopRunning(ScoopId, false);
	const double Held = Fluids.GetNetworkMass(BuildTestNetworkOf(Scene.Build, Tank));
	TestTrue(TEXT("the plumbing holds air"), Held > 0.01);
	AddInfo(FString::Printf(TEXT("30 s of scooping: %.3f kg in the tank run"), Held));

	// The rig's mass list: dry masses plus the fluid, each piece its share.
	Scene.Build->UpdateMasses();
	double Dry = 0.0;
	for (const AGaspBuildPiece* Piece : { Tank, PipeA, PipeB, Scoop })
	{
		Dry += GaspBuild::FindPiece(Piece->GetPieceId())->DryMassKg;
	}
	TestEqual(TEXT("rig carries the dry mass and all the fluid"), Scene.Rig->GetAddedMassKg(), Dry + Held, 1e-9);
	const FGaspPlacedPiece* TankPlaced = Scene.Build->FindPlaced(Tank);
	TestEqual(TEXT("the tank's entry is its dry mass and its share of the fluid"),
		Scene.Rig->GetPointMasses()[TankPlaced->Handle].Kg, 380.0 + Fluids.GetPieceMass(TankPlaced->FluidPieces[0]), 1e-9);
	TestTrue(TEXT("the tank holds most of it (volume share)"), Fluids.GetPieceMass(TankPlaced->FluidPieces[0]) > 0.9 * Held);

	const TArray<double> Before = BuildTestElementTotals(Fluids);

	// Remove a pipe in the middle of the full run, then the tank.
	for (AGaspBuildPiece* Piece : { PipeB, Tank })
	{
		const FString Name = Piece->GetPieceId().ToString();
		TestTrue(FString::Printf(TEXT("%s removed"), *Name), BuildTestRemove(Scene.Tool, Scene.Rig, Piece));
		const TArray<double> After = BuildTestElementTotals(Fluids);
		for (int32 Element = 0; Element < Before.Num(); ++Element)
		{
			TestEqual(FString::Printf(TEXT("after removing the %s, element %d is conserved"), *Name, Element),
				After[Element], Before[Element], FMath::Max(1e-12, 1e-12 * Before[Element]));
		}
	}
	const Gasp::Sim::FFluidContents* Sink = Fluids.GetSink(GaspBuild::RemovedSink());
	TestTrue(TEXT("the removed pieces' fluid is in the sink"), Sink && Sink->GetMass() > 0.9 * Held * (2.5 / (2.5 + 0.05 + 2.0 * 0.0077)));
	TestTrue(TEXT("the scoop and the pipe left keep their share"), Fluids.GetTotalContents().GetMass() > 0.0);
	TestEqual(TEXT("two pieces left on the mass list"), Scene.Rig->GetPointMasses().Num(), 2);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// Placed pieces stay fixed to the deck while it climbs, heaves, pitches and rolls.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspBuildRidesDeckTest, "Gasp.Play.Build.PiecesRideTheDeck", GaspPlayTest::PlayTestFlags)

bool FGaspBuildRidesDeckTest::RunTest(const FString& Parameters)
{
	FBuildTestScene Scene(FVector(-600.f, -300.f, 0.f));
	TArray<AGaspBuildPiece*> Pieces;
	BuildTestPick(Scene.Tool, TEXT("Frame"));
	Pieces.Add(BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(-700.f, -700.f, 0.f)));
	BuildTestPick(Scene.Tool, TEXT("PipeTee"));
	Scene.Tool->RotateRight();
	Pieces.Add(BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(-475.f, -175.f, 0.f)));
	BuildTestPick(Scene.Tool, TEXT("Tank"));
	Pieces.Add(BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(-325.f, -125.f, 0.f)));
	for (const AGaspBuildPiece* Piece : Pieces)
	{
		if (!TestNotNull(TEXT("piece placed"), Piece))
		{
			return false;
		}
	}
	TestEqual(TEXT("the tee took the tool's quarter turn"), Pieces[1]->GetPlacement().Turns, 1);

	const FTransform StartDeck = Scene.Rig->GetDeckTransform();
	double WorstOffset = 0.0;
	double WorstAngle = 0.0;
	for (int32 Frame = 0; Frame < 600; ++Frame)
	{
		Scene.World.Tick();
		const FTransform Deck = Scene.Rig->GetDeckTransform();
		for (const AGaspBuildPiece* Piece : Pieces)
		{
			const FGaspPlacement& Placement = Piece->GetPlacement();
			const FVector Expected = Deck.TransformPosition(Placement.Centre);
			WorstOffset = FMath::Max(WorstOffset, FVector::Dist(Piece->GetActorLocation(), Expected));
			const FQuat ExpectedRotation = Deck.GetRotation() * FRotator(0.f, GaspBuild::TurnsToYaw(Placement.Turns), 0.f).Quaternion();
			WorstAngle = FMath::Max(WorstAngle, (double)Piece->GetActorQuat().AngularDistance(ExpectedRotation));
		}
	}
	const FTransform EndDeck = Scene.Rig->GetDeckTransform();
	const double Moved = FVector::Dist(StartDeck.GetLocation(), EndDeck.GetLocation());
	const double Turned = FMath::RadiansToDegrees(StartDeck.GetRotation().AngularDistance(EndDeck.GetRotation()));
	AddInfo(FString::Printf(TEXT("Over 10 s the deck moved %.0f cm and turned %.1f deg; worst piece offset %.4f cm, %.5f deg"),
		Moved, Turned, WorstOffset, FMath::RadiansToDegrees(WorstAngle)));
	TestTrue(TEXT("the deck really moved"), Moved > 100.0 && Turned > 1.0);
	TestTrue(TEXT("every piece stayed on its spot on the deck (within 0.01 cm)"), WorstOffset < 0.01);
	TestTrue(TEXT("and kept its turn (within 0.001 deg)"), FMath::RadiansToDegrees(WorstAngle) < 1e-3);
	TestEqual(TEXT("three masses on the rig's list"), Scene.Rig->GetPointMasses().Num(), 3);
	return true;
}

// F16: the wheel with a mouse and the number keys. Moving the mouse toward a piece lights it as the stick does; a small
// move lights nothing; the mouse wheel steps round; a number key picks a piece and takes the tool out at once.
IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspBuildWheelMouseTest, "Gasp.Play.Build.WheelMouseAndKeys", GaspPlayTest::PlayTestFlags)

bool FGaspBuildWheelMouseTest::RunTest(const FString& Parameters)
{
	GaspPlayTest::FPlayWorld Play;
	AGaspRig* Rig = Play.SpawnRig();
	AGaspPlayerCharacter* Player = Play.SpawnPlayer(Rig, FVector(-400.f, 0.f, 0.f));
	Play.Tick();
	UGaspBuildToolComponent* Tool = Player ? Player->GetBuildTool() : nullptr;
	if (!TestNotNull(TEXT("player with a build tool"), Tool))
	{
		return false;
	}
	const int32 Count = GaspBuild::GetPieces().Num();
	const float R = UGaspBuildToolComponent::WheelMouseRadius;
	for (int32 Slice = 0; Slice < Count; ++Slice)
	{
		Tool->WheelPressed();
		Tool->WheelMouse(GaspBuild::WheelStickForSlice(Slice, Count) * R * 0.3);
		TestEqual(FString::Printf(TEXT("a small move toward slice %d lights nothing"), Slice), Tool->GetWheelHighlight(), (int32)INDEX_NONE);
		Tool->WheelMouse(GaspBuild::WheelStickForSlice(Slice, Count) * R * 0.4);
		TestEqual(FString::Printf(TEXT("moving on toward slice %d lights it"), Slice), Tool->GetWheelHighlight(), Slice);
		// Far past the rim, then back toward the next piece: the pointer stays on the rim, so it answers at once.
		Tool->WheelMouse(GaspBuild::WheelStickForSlice(Slice, Count) * R * 10.0);
		const int32 Next = (Slice + 1) % Count;
		Tool->WheelMouse((GaspBuild::WheelStickForSlice(Next, Count) - GaspBuild::WheelStickForSlice(Slice, Count)) * R);
		TestEqual(FString::Printf(TEXT("from slice %d, moving toward %d lights it"), Slice, Next), Tool->GetWheelHighlight(), Next);
		Tool->WheelReleased();
		TestTrue(FString::Printf(TEXT("letting go takes piece %d"), Next), Tool->IsBuilding() && Tool->GetSelectedIndex() == Next);
	}

	// The mouse wheel steps from the piece in hand, both ways, round the end.
	Tool->PickPiece(0);
	Tool->WheelPressed();
	Tool->WheelStep(-1);
	TestEqual(TEXT("one step anticlockwise from the first piece lights the last"), Tool->GetWheelHighlight(), Count - 1);
	Tool->WheelStep(1);
	Tool->WheelStep(1);
	TestEqual(TEXT("two steps clockwise light the second"), Tool->GetWheelHighlight(), 1);
	Tool->WheelReleased();
	TestEqual(TEXT("letting go takes it"), Tool->GetSelectedIndex(), 1);

	// A number key: straight to the piece, the tool out, the wheel shut even if it was open.
	Tool->PutAway();
	Tool->PickPiece(5);
	TestTrue(TEXT("a number key takes the tool out on that piece"), Tool->IsBuilding() && Tool->GetSelectedIndex() == 5);
	Tool->WheelPressed();
	Tool->PickPiece(9);
	TestTrue(TEXT("with the wheel open, it shuts it and takes the piece"), !Tool->IsWheelOpen() && Tool->GetSelectedIndex() == 9);
	Tool->WheelReleased();
	TestEqual(TEXT("letting go of Q afterwards changes nothing"), Tool->GetSelectedIndex(), 9);
	Tool->PickPiece(Count);
	TestEqual(TEXT("a number past the last piece does nothing"), Tool->GetSelectedIndex(), 9);
	Tool->PutAway();
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// F18: aiming at a piece says what it is and its state; a pipe says what's in it and which way it moves. Built from the
// game's own pieces, filled and run through the rig's own simulation:
//   tank - pipe A - valve - pipe B - scoop

namespace GaspBuildTest
{
	/** What the crosshair on a piece's top shows. */
	FGaspPieceInfo PieceInfoTestAim(FBuildTestScene& Scene, const AGaspBuildPiece* Piece)
	{
		const FBox Bounds = GaspBuild::PlacedBounds(*GaspBuild::FindPiece(Piece->GetPieceId()), Piece->GetPlacement());
		Scene.Tool->AimAtWorld(Scene.Rig->DeckToWorld(FVector(Bounds.GetCenter().X, Bounds.GetCenter().Y, Bounds.Max.Z - 1.0)));
		const AGaspBuildPiece* Aimed = Scene.Tool->FindPieceInReach();
		return Aimed == Piece ? GaspPieceInfo::Describe(*Scene.Build, Aimed) : FGaspPieceInfo();
	}
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspBuildPieceSentencesTest, "Gasp.Play.Build.PieceSentences", GaspPlayTest::PlayTestFlags)

bool FGaspBuildPieceSentencesTest::RunTest(const FString& Parameters)
{
	using namespace GaspBuildTest;
	FBuildTestScene Scene(FVector(75.f, 150.f, 0.f));
	Gasp::Sim::FRigSim& Sim = Scene.Build->GetSim();
	Gasp::Sim::FFluidSystem& Fluids = Scene.Build->GetFluids();
	Fluids.SetRigAltitude(0.0);

	BuildTestPick(Scene.Tool, TEXT("Tank"));
	AGaspBuildPiece* Tank = BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(-75.f, 375.f, 0.f));
	BuildTestPick(Scene.Tool, TEXT("PipeStraight"));
	AGaspBuildPiece* PipeA = BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(25.f, 375.f, 0.f));
	BuildTestPick(Scene.Tool, TEXT("Valve"));
	AGaspBuildPiece* Valve = BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(75.f, 375.f, 0.f));
	BuildTestPick(Scene.Tool, TEXT("PipeStraight"));
	AGaspBuildPiece* PipeB = BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(125.f, 375.f, 0.f));
	BuildTestPick(Scene.Tool, TEXT("Scoop"));
	AGaspBuildPiece* Scoop = BuildTestPlaceAt(Scene.Tool, Scene.Rig, FVector(225.f, 375.f, 0.f));
	if (!TestTrue(TEXT("tank, pipe, valve, pipe and scoop placed"), Tank && PipeA && Valve && PipeB && Scoop))
	{
		return false;
	}
	Scene.Tool->PutAway();
	auto Say = [this](const TCHAR* What, const FGaspPieceInfo& Info) { AddInfo(FString::Printf(TEXT("%s: \"%s\""), What, *Info.Sentence)); };

	// Empty plumbing.
	FGaspPieceInfo Info = PieceInfoTestAim(Scene, PipeA);
	Say(TEXT("an empty pipe"), Info);
	TestEqual(TEXT("an empty pipe says so"), Info.Sentence, FString(TEXT("This pipe is empty.")));
	TestFalse(TEXT("and Use does nothing to it (no button)"), Info.IsUsable());
	Info = PieceInfoTestAim(Scene, Tank);
	TestEqual(TEXT("so does an empty tank"), Info.Sentence, FString(TEXT("This tank is empty.")));

	// The valve names what it sits between (following the pipes to the machines), and its state; Use turns it.
	Info = PieceInfoTestAim(Scene, Valve);
	Say(TEXT("the open valve"), Info);
	TestEqual(TEXT("the open valve"), Info.Sentence, FString(TEXT("This valve between the scoop and the tank is open. Close it.")));
	TestTrue(TEXT("Use works on a valve"), Info.Use == EGaspPieceUse::ToggleValve);
	TestTrue(TEXT("Use closes it"), Scene.Tool->UsePieceInReach() && !Scene.Build->IsValveOpen(Valve));
	Info = PieceInfoTestAim(Scene, Valve);
	Say(TEXT("the closed valve"), Info);
	TestEqual(TEXT("the closed valve"), Info.Sentence, FString(TEXT("This valve between the scoop and the tank is closed. Open it.")));

	// Hydrogen in the tank, the valve closed: the tank's run is still.
	const int32 TankFluid = Scene.Build->FindPlaced(Tank)->FluidPieces[0];
	Sim.FillPiece(TankFluid, Gasp::Sim::EGasSpecies::H2, 5.0e5, 300.0);
	for (int32 Step = 0; Step < 120; ++Step)
	{
		Fluids.Step();
	}
	Info = PieceInfoTestAim(Scene, PipeA);
	Say(TEXT("a still pipe of hydrogen"), Info);
	TestTrue(TEXT("a pipe says what gas is in it and its pressure"), Info.Sentence.StartsWith(TEXT("This pipe holds hydrogen at ")) && Info.Sentence.Contains(TEXT(" bar")));
	TestTrue(TEXT("and that nothing moves"), Info.Sentence.EndsWith(TEXT("Nothing is moving through it.")));
	Info = PieceInfoTestAim(Scene, Tank);
	Say(TEXT("a tank of hydrogen"), Info);
	TestTrue(TEXT("a tank says what it holds"), Info.Sentence.StartsWith(TEXT("This tank holds hydrogen at ")));

	// The scoop: Use runs every scoop, and the sentence says so.
	Info = PieceInfoTestAim(Scene, Scoop);
	TestEqual(TEXT("the stopped scoop"), Info.Sentence, FString(TEXT("The scoop is stopped. Start it.")));
	TestTrue(TEXT("Use starts the scoops"), Scene.Tool->UsePieceInReach() && Sim.AreScoopsRunning());
	Info = PieceInfoTestAim(Scene, Scoop);
	TestEqual(TEXT("the running scoop"), Info.Sentence, FString(TEXT("The scoop is running. Stop it.")));
	for (int32 Step = 0; Step < 10; ++Step) // a sixth of a second: the line is not yet near its 10 bar top
	{
		Fluids.Step();
	}
	Info = PieceInfoTestAim(Scene, PipeB);
	Say(TEXT("a pipe from a running scoop to a closed valve"), Info);
	TestTrue(TEXT("a pipe from a running scoop says where the gas comes from"), Info.Sentence.StartsWith(TEXT("This pipe carries hydrogen and some helium at ")) && Info.Sentence.EndsWith(TEXT("from the scoop, filling the line.")));

	// Stop the scoop and open the valve: the tank's 5 bar runs toward the scoop's side, and both say so.
	Sim.SetScoopsRunning(false);
	TestTrue(TEXT("the scoop's side is below the tank's"), Fluids.GetNetwork(Fluids.GetNetworkOf(Scene.Build->FindPlaced(PipeB)->FluidPieces[0]))->GetPressure() < 4.0e5);
	Scene.Build->SetValveOpen(Valve, true);
	Info = PieceInfoTestAim(Scene, Valve);
	Say(TEXT("the valve letting gas through"), Info);
	TestEqual(TEXT("an open valve with gas moving says which way"), Info.Sentence, FString(TEXT("This valve is open, letting gas from the tank to the scoop. Close it.")));
	Info = PieceInfoTestAim(Scene, PipeA);
	Say(TEXT("the tank's pipe while the valve lets gas through"), Info);
	TestTrue(TEXT("the tank's pipe says the gas goes from the tank to the valve"), Info.Sentence.EndsWith(TEXT("from the tank to the valve.")));

	// A scoop whose line is full takes nothing more in, so the pipe says nothing moves, though the scoop runs.
	Scene.Build->SetValveOpen(Valve, false);
	Sim.SetScoopsRunning(true);
	for (int32 Step = 0; Step < 60 * 60; ++Step)
	{
		Fluids.Step();
	}
	Info = PieceInfoTestAim(Scene, PipeB);
	Say(TEXT("a pipe from a scoop whose line is full"), Info);
	TestTrue(TEXT("a full line from a running scoop is still"), Info.Sentence.EndsWith(TEXT("Nothing is moving through it.")));
	return true;
}

#endif // WITH_DEV_AUTOMATION_TESTS
