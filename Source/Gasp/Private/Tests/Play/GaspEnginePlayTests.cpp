// Tests for the engine in the game (backlog F19), in a headless game world with a rig flying on its simulation, as
// L_Deck's does. Pieces are placed through the rig's build component (the engine demo), so every volume, load and
// machine comes from the game's own code. They check rules: the engine piece installs the engine at its propeller's hub
// and is fed from the tanks piped to its ends; the separator fills its tank with methane and nothing else; at the
// helm the throttle steps a quarter at a time and the stick swings the engine, whose head turns to match; at full
// throttle the rig moves the way the engine pushes, in the world; standing up leaves the engine running; removing the
// engine stops the thrust; the helm's engine panel reads the engine.

#include "GaspPlayTestWorld.h"

#include "Components/CapsuleComponent.h"
#include "GameFramework/Controller.h"
#include "Play/Build/GaspBuildPiece.h"
#include "Play/Build/GaspBuildToolComponent.h"
#include "Play/Build/GaspBuildPieces.h"
#include "Play/Build/GaspPieceInfo.h"
#include "Play/Build/GaspRigBuildComponent.h"
#include "Play/Helm/GaspHelm.h"
#include "Play/Helm/GaspHelmComponent.h"
#include "Play/Rig/GaspRigSimComponent.h"
#include "Play/UI/GaspPlayHUD.h"
#include "Sim/GaspEngineTuning.h"
#include "Sim/GaspRigSim.h"

#if WITH_DEV_AUTOMATION_TESTS

namespace GaspEnginePlayTest
{
	/** A flying rig with the engine demo built, and the player standing behind its helm. */
	struct FEngineScene
	{
		FEngineScene()
		{
			Rig = World.SpawnSimRig();
			Player = World.SpawnPlayer(Rig, Rig->HelmSpot - FVector(130.0, 0.0, 0.0), 0.f);
			RunFrames(30);
			Sim = &Rig->GetRigSim()->GetSim();
			Placed = Rig->GetRigSim()->BuildEngineDemo();
			RunFrames(2);
		}

		void RunFrames(int32 Frames)
		{
			for (int32 Frame = 0; Frame < Frames; ++Frame)
			{
				World.Tick();
			}
		}

		const FGaspPlacedPiece* Only(EGaspPieceKind Kind) const
		{
			const TArray<const FGaspPlacedPiece*> Pieces = Rig->GetBuild()->GetPlacedOfKind(Kind);
			return Pieces.Num() == 1 ? Pieces[0] : nullptr;
		}

		GaspPlayTest::FPlayWorld World;
		AGaspRig* Rig = nullptr;
		AGaspPlayerCharacter* Player = nullptr;
		Gasp::Sim::FRigSim* Sim = nullptr;
		int32 Placed = 0;
	};
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspEnginePartsTest, "Gasp.Play.Engine.Parts", GaspPlayTest::PlayTestFlags)
bool FGaspEnginePartsTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	GaspEnginePlayTest::FEngineScene Scene;
	TestEqual(TEXT("The engine demo places four pieces"), Scene.Placed, 4);
	const FGaspPlacedPiece* Engine = Scene.Only(EGaspPieceKind::Engine);
	const FGaspPlacedPiece* Separator = Scene.Only(EGaspPieceKind::Separator);
	if (!TestNotNull(TEXT("An engine"), Engine) || !TestNotNull(TEXT("A separator"), Separator))
	{
		return false;
	}
	TestTrue(TEXT("The rig's simulation has its engine"), Scene.Sim->HasEngine());
	const FVector Hub = (Engine->Placement.Centre + FVector(0.0, 0.0, EngineTuning::HubHeight * 100.0)) / 100.0;
	TestTrue(TEXT("Its thrust acts at the propeller's hub"), Scene.Sim->GetEngine().GetHubPosition().Equals(Hub, 1.0e-9));
	TestEqual(TEXT("Fed from its first end"), Scene.Sim->GetEngine().GetMethanePiece(), Engine->PortFluidPieces[0]);
	TestEqual(TEXT("And its second"), Scene.Sim->GetEngine().GetOxygenPiece(), Engine->PortFluidPieces[1]);

	// The feeds are joined to the tanks on each side: methane aft, oxygen forward.
	const FFluidSystem& Fluids = Scene.Sim->GetFluids();
	const FFluidVolume* MethaneFeed = Fluids.GetNetwork(Fluids.GetNetworkOf(Engine->PortFluidPieces[0]));
	const FFluidVolume* OxygenFeed = Fluids.GetNetwork(Fluids.GetNetworkOf(Engine->PortFluidPieces[1]));
	TestTrue(TEXT("Methane at the first end"), MethaneFeed && MethaneFeed->GetGasMoles(EGasSpecies::CH4) > 1000.0 && MethaneFeed->GetGasMoles(EGasSpecies::O2) == 0.0);
	TestTrue(TEXT("Oxygen at the second"), OxygenFeed && OxygenFeed->GetGasMoles(EGasSpecies::O2) > 1000.0 && OxygenFeed->GetGasMoles(EGasSpecies::CH4) == 0.0);
	TestTrue(TEXT("The separator is on the methane tank's run"), Fluids.GetNetworkOf(Separator->PortFluidPieces[0]) == Fluids.GetNetworkOf(Engine->PortFluidPieces[0]));

	// The separator adds methane and nothing else.
	const double MethaneBefore = MethaneFeed ? MethaneFeed->GetGasMoles(EGasSpecies::CH4) : 0.0;
	Scene.Sim->SetScoopsRunning(true);
	// The demo tank is at the separator's top pressure: let a little out so it has room to fill.
	Scene.Sim->GetEngine().SetThrottle(1.0);
	Scene.RunFrames(60 * 5);
	Scene.Sim->GetEngine().SetThrottle(0.0);
	Scene.RunFrames(60 * 10);
	MethaneFeed = Fluids.GetNetwork(Fluids.GetNetworkOf(Engine->PortFluidPieces[0]));
	TestTrue(TEXT("Still nothing but methane on the run"), MethaneFeed && MethaneFeed->GetGasComposition()[EGasSpecies::CH4] == 1.0);
	TestTrue(TEXT("The separator put back methane the engine burned"),
		MethaneFeed && MethaneFeed->GetGasMoles(EGasSpecies::CH4) > MethaneBefore - Scene.Sim->GetEngine().GetMethaneBurned() + 0.01);
	Scene.Sim->SetScoopsRunning(false);

	// Removing the engine takes it off the rig's simulation, and the thrust with it.
	Scene.Sim->GetEngine().SetThrottle(1.0);
	TestTrue(TEXT("The engine comes off"), Scene.Rig->GetBuild()->Remove(Engine->Actor.Get()));
	Scene.RunFrames(2);
	TestFalse(TEXT("No engine now"), Scene.Sim->HasEngine());
	TestEqual(TEXT("No thrust"), Scene.Sim->GetBuoyancy().GetThrust().Size(), 0.0);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspEngineHelmTest, "Gasp.Play.Engine.HelmMovesRig", GaspPlayTest::PlayTestFlags)
bool FGaspEngineHelmTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	GaspEnginePlayTest::FEngineScene Scene;
	UGaspHelmComponent* Helm = Scene.Player->GetHelm();
	if (!TestTrue(TEXT("Sat at the helm"), Helm && Helm->Sit(Scene.Rig->GetHelm())))
	{
		return false;
	}
	FRigEngine& Engine = Scene.Sim->GetEngine();

	// The throttle, a quarter at a time; up from full is off; down from off stays off.
	for (const double Expected : { 0.25, 0.5, 0.75, 1.0, 0.0 })
	{
		Helm->StepEngineThrottle(1);
		TestEqual(FString::Printf(TEXT("Up a step: %.0f%%"), 100.0 * Expected), Engine.GetThrottle(), Expected, 1.0e-9);
	}
	Helm->StepEngineThrottle(-1);
	TestEqual(TEXT("Down from off stays off"), Engine.GetThrottle(), 0.0);

	// The stick swings the engine at its rate, and its head turns to match.
	Helm->SetEngineTurnInput(1.f);
	Scene.RunFrames(90);
	Helm->SetEngineTurnInput(0.f);
	Scene.RunFrames(2);
	TestEqual(FString::Printf(TEXT("A second and a half of full stick swings it 90 degrees (%.2f)"), Engine.GetHeading()), Engine.GetHeading(), 90.0, 1.5);
	const FGaspPlacedPiece* Piece = Scene.Only(EGaspPieceKind::Engine);
	const AGaspBuildPiece* Actor = Piece ? Piece->Actor.Get() : nullptr;
	TestTrue(TEXT("The engine's head points where it pushes"), Actor && FMath::IsNearlyEqual(Actor->GetSwivelYaw(), (float)Engine.GetHeading(), 0.01f));
	Engine.SetHeading(90.0);

	// Full throttle to starboard for a minute: the rig moves to starboard in the world, and gets lighter.
	Scene.Sim->SyncLoads();
	const double MassBefore = Scene.Sim->GetTotalMass();
	const FVector Start = Scene.Rig->GetActorLocation();
	const FVector Right = Scene.Rig->GetDeckTransform().GetRotation().GetRightVector();
	const FVector Forward = Scene.Rig->GetDeckTransform().GetRotation().GetForwardVector();
	for (int32 Step = 0; Step < 4; ++Step)
	{
		Helm->StepEngineThrottle(1);
	}
	Scene.RunFrames(60 * 60);
	const FVector Moved = Scene.Rig->GetActorLocation() - Start;
	const double Sideways = FVector::DotProduct(Moved, Right) / 100.0;
	const double Along = FVector::DotProduct(Moved, Forward) / 100.0;
	const FRigEngineReadout& Out = Engine.GetReadout();
	AddInfo(FString::Printf(TEXT("A minute at full to starboard: %.1f m to starboard, %.2f m along the bow, %.2f m/s, thrust %.0f N, methane %.3f kg/min, oxygen %.3f kg/min"),
		Sideways, Along, FMath::Sqrt(FMath::Square(Scene.Sim->GetState().DriftSpeedX) + FMath::Square(Scene.Sim->GetState().DriftSpeedY)), Out.Thrust,
		Out.MethaneKgPerMinute, Out.OxygenKgPerMinute));
	TestTrue(TEXT("The rig moved well to starboard"), Sideways > 100.0);
	TestTrue(TEXT("And not along the bow"), FMath::Abs(Along) < 0.01 * Sideways);
	Scene.Sim->SyncLoads();
	TestTrue(TEXT("It is lighter by the propellant burned"), MassBefore - Scene.Sim->GetTotalMass() > 3.0);

	// The helm's engine panel reads it.
	const FGaspHudEngineView View = AGaspPlayHUD::EngineViewFor(*Scene.Sim);
	TestTrue(TEXT("The panel shows"), View.bShown);
	TestEqual(TEXT("At full"), View.Throttle, FString(TEXT("100%")));
	TestEqual(TEXT("Pushing to starboard"), View.Push, FString(TEXT("The engine is pushing 90° to starboard.")));
	// The demo's methane tank (10 bar) runs out well before its oxygen tank (50 bar).
	TestTrue(FString::Printf(TEXT("Methane runs out first: '%s'"), *View.Supply), View.Supply.StartsWith(TEXT("Methane runs out first, in ")) && View.Supply.EndsWith(TEXT(" minutes.")));
	TestTrue(FString::Printf(TEXT("And the oxygen's time: '%s'"), *View.Other), View.Other.StartsWith(TEXT("The oxygen would last ")));
	TestFalse(TEXT("The helm's readout has an engine line"), Helm->GetEngineReadoutLine().IsEmpty());
	// And the engine itself says what it is doing when aimed at (F18's sentences).
	TestEqual(TEXT("The engine's sentence"), GaspPieceInfo::Describe(*Scene.Rig->GetBuild(), Actor).Sentence,
		FString(TEXT("The engine is at 100%, pushing 90° to starboard. You set it from the helm.")));
	const FGaspPlacedPiece* SeparatorPiece = Scene.Only(EGaspPieceKind::Separator);
	TestEqual(TEXT("The separator's sentence"), GaspPieceInfo::Describe(*Scene.Rig->GetBuild(), SeparatorPiece ? SeparatorPiece->Actor.Get() : nullptr).Sentence,
		FString(TEXT("The methane separator is stopped. Start it.")));

	// The panel's times are the feeds' own: what each tank can push out, over the burn at this throttle.
	{
		const FFluidSystem& Fluids = Scene.Sim->GetFluids();
		const double Ambient = Scene.Sim->GetHeat().GetReadout().AmbientPressure;
		auto Usable = [&Fluids, Ambient](int32 Piece, EGasSpecies Species)
		{
			const FFluidVolume* Network = Fluids.GetNetwork(Fluids.GetNetworkOf(Piece));
			return Network && Network->GetPressure() > Ambient ? Network->GetGasMoles(Species) * (1.0 - Ambient / Network->GetPressure()) : 0.0;
		};
		const int32 OxygenMinutes = (int32)FMath::FloorToDouble(0.5 * Usable(Engine.GetOxygenPiece(), EGasSpecies::O2) / EngineTuning::MethanePerSecond / 60.0);
		TestEqual(TEXT("The oxygen's time is its tank's"), View.Other, FString::Printf(TEXT("The oxygen would last %d minutes."), OxygenMinutes));
	}

	// Standing up leaves the engine running.
	Helm->Stand();
	Scene.RunFrames(2);
	TestEqual(TEXT("Still at full after standing up"), Engine.GetThrottle(), 1.0);
	TestTrue(TEXT("Still pushing"), Engine.GetReadout().Thrust > 0.0);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspEngineSupplyLinesTest, "Gasp.Play.Engine.PanelSaysWhatRunsOutFirst", GaspPlayTest::PlayTestFlags)
bool FGaspEngineSupplyLinesTest::RunTest(const FString& Parameters)
{
	// Steve (2026-11-27): the panel names whichever feed runs out first, then how long the other would last.
	FGaspHudEngineView V = GaspHudLayout::EngineView(1.0, 30.0, 4000.0, 5.0, 20.0, 29.4, 6.7, false);
	TestEqual(TEXT("Oxygen first"), V.Supply, FString(TEXT("Oxygen runs out first, in 6 minutes.")));
	TestEqual(TEXT("Then the methane"), V.Other, FString(TEXT("The methane would last 29 minutes.")));
	TestTrue(TEXT("Over five minutes: no caution"), V.Level == EGaspHudLevel::Ok);
	V = GaspHudLayout::EngineView(0.5, 30.0, 2000.0, 4.0, 3.0, 12.0, 300.0, false);
	TestEqual(TEXT("Methane first"), V.Supply, FString(TEXT("Methane runs out first, in 12 minutes.")));
	TestEqual(TEXT("Then the oxygen, in hours"), V.Other, FString(TEXT("The oxygen would last 5 hours.")));
	V = GaspHudLayout::EngineView(1.0, 30.0, 4000.0, 5.0, 20.0, 29.4, 0.6, false);
	TestEqual(TEXT("Under a minute"), V.Supply, FString(TEXT("Oxygen runs out first, in under a minute.")));
	TestTrue(TEXT("Under five minutes: caution"), V.Level == EGaspHudLevel::Caution);
	V = GaspHudLayout::EngineView(1.0, 30.0, 0.0, 5.0, 20.0, 29.4, 0.0, true);
	TestEqual(TEXT("Starved of oxygen"), V.Supply, FString(TEXT("It’s short of oxygen, so it can’t run at this setting.")));
	V = GaspHudLayout::EngineView(0.0, 0.0, 0.0, 0.0, 20.0, 29.4, 6.7, false);
	TestEqual(TEXT("Off: what it burns"), V.Supply, FString(TEXT("It burns methane with the rig’s oxygen.")));
	TestEqual(TEXT("Off: which runs out first at full"), V.Other, FString(TEXT("At full, oxygen runs out first, in 6 minutes.")));
	TestTrue(TEXT("Off: no caution"), V.Level == EGaspHudLevel::Ok);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspEngineAimTest, "Gasp.Play.Engine.AimedAt", GaspPlayTest::PlayTestFlags)
bool FGaspEngineAimTest::RunTest(const FString& Parameters)
{
	// Standing beside the engine and looking at its skid, the crosshair finds it (the use prompt's reach is
	// GaspBuild::ValveReach, 3 m: the engine-deck capture stood about 3.3 m off, which is why it showed no prompt).
	GaspEnginePlayTest::FEngineScene Scene;
	const FGaspPlacedPiece* Engine = Scene.Only(EGaspPieceKind::Engine);
	UGaspBuildToolComponent* Tool = Scene.Player->GetBuildTool();
	if (!TestNotNull(TEXT("An engine"), Engine) || !TestNotNull(TEXT("The build tool"), Tool))
	{
		return false;
	}
	const float HalfHeight = Scene.Player->GetCapsuleComponent()->GetScaledCapsuleHalfHeight();
	Scene.Player->SetActorLocation(Scene.Rig->DeckToWorld(Engine->Placement.Centre + FVector(0.0, -150.0, HalfHeight + 2.0)), false, nullptr, ETeleportType::TeleportPhysics);
	Scene.Player->SetActorRotation(FRotator(0.f, Scene.Rig->GetActorRotation().Yaw + 90.f, 0.f));
	if (AController* Controller = Scene.Player->GetController())
	{
		Controller->SetControlRotation(FRotator(0.f, Scene.Rig->GetActorRotation().Yaw + 90.f, 0.f));
	}
	Scene.RunFrames(5);
	TestTrue(TEXT("A metre and a half off, facing it, the crosshair finds the engine"), Tool->FindPieceInReach() == Engine->Actor.Get());
	TestEqual(TEXT("And it says it's off"), GaspPieceInfo::Describe(*Scene.Rig->GetBuild(), Tool->FindPieceInReach()).Sentence,
		FString(TEXT("The engine is off. You run it from the helm.")));
	return true;
}

#endif
