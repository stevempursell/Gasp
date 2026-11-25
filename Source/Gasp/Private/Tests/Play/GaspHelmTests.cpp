// Tests for the helm (backlog F9), in a headless game world with a rig flying on its simulation, as L_Deck's does.
// They check rules: the rig places a helm on its deck; X in front of it sits the player, who then rides the seat
// with the outside camera on and the first-person camera off, orbiting the rig outside its envelope, resting; standing
// puts them back on their feet on the deck in first person; and each seated control moves its F4 input on the rig's
// simulation, with a held control taken from the altitude hold until it is let go.

#include "GaspPlayTestWorld.h"

#include "Camera/CameraComponent.h"
#include "Play/Helm/GaspHelm.h"
#include "Play/Helm/GaspHelmComponent.h"
#include "Play/Rig/GaspRigSimComponent.h"
#include "Play/Vitals/GaspVitalsComponent.h"
#include "Sim/GaspAltitudeHold.h"
#include "Sim/GaspRigSim.h"

#if WITH_DEV_AUTOMATION_TESTS

namespace GaspHelmTest
{
	/** A flying rig and the player standing 1.3 m behind its helm, facing it. */
	struct FHelmScene
	{
		FHelmScene()
		{
			Rig = World.SpawnSimRig();
			const FVector Spot = Rig->HelmSpot - FVector(130.0, 0.0, 0.0);
			Player = World.SpawnPlayer(Rig, Spot, 0.f);
			RunFrames(30);
			Helm = Rig->GetHelm();
			Sim = &Rig->GetRigSim()->GetSim();
		}

		void RunFrames(int32 Frames)
		{
			for (int32 Frame = 0; Frame < Frames; ++Frame)
			{
				World.Tick();
			}
		}

		GaspPlayTest::FPlayWorld World;
		AGaspRig* Rig = nullptr;
		AGaspPlayerCharacter* Player = nullptr;
		AGaspHelm* Helm = nullptr;
		Gasp::Sim::FRigSim* Sim = nullptr;
	};
}

// ---------------------------------------------------------------------------------------------------------------
// Sitting switches to the rig camera; standing returns to first person on the deck.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspHelmSitAndStandTest, "Gasp.Play.Helm.SitAndStand", GaspPlayTest::PlayTestFlags)

bool FGaspHelmSitAndStandTest::RunTest(const FString& Parameters)
{
	using namespace GaspHelmTest;
	FHelmScene Scene;
	UGaspHelmComponent* Helm = Scene.Player->GetHelm();
	if (!TestNotNull(TEXT("the rig placed a helm"), Scene.Helm) || !TestNotNull(TEXT("the player has a helm component"), Helm))
	{
		return false;
	}
	TestTrue(TEXT("the helm rides the rig"), Scene.Helm->GetRig() == Scene.Rig && Scene.Helm->GetAttachParentActor() == Scene.Rig);
	TestTrue(TEXT("the player starts on the deck"), GaspPlayTest::IsOnRig(Scene.Rig, Scene.Player));
	TestTrue(TEXT("first person to start with"), Scene.Player->GetCamera()->IsActive() && !Helm->GetRigCamera()->IsActive());
	TestFalse(TEXT("the envelope is hidden in first person"), Scene.Rig->IsEnvelopeShown());

	// X, as the character's use does it: valve, canister, then the helm.
	TestTrue(TEXT("the helm is in reach from 1.3 m behind it"), Helm->SitAtHelmInReach());
	TestTrue(TEXT("seated"), Helm->IsSeated() && Helm->GetHelm() == Scene.Helm);
	TestTrue(TEXT("the rig camera is on and the first-person camera off"), Helm->GetRigCamera()->IsActive() && !Scene.Player->GetCamera()->IsActive());
	TestTrue(TEXT("the envelope shows from the rig camera"), Scene.Rig->IsEnvelopeShown());

	// Ride the seat for 5 s while the rig flies (and settles from the player's weight moving).
	const double AltitudeBefore = Scene.Sim->GetAltitude();
	double WorstSeatOffset = 0.0;
	for (int32 Frame = 0; Frame < 300; ++Frame)
	{
		Scene.World.Tick();
		const float HalfHeight = Scene.Player->GetCapsuleComponent()->GetScaledCapsuleHalfHeight();
		const FVector Expected = Scene.Helm->GetActorLocation() + AGaspHelm::GetSeatedCapsuleOffset(HalfHeight);
		WorstSeatOffset = FMath::Max(WorstSeatOffset, (Scene.Player->GetActorLocation() - Expected).Size());
	}
	AddInfo(FString::Printf(TEXT("Seated 5 s: furthest from the seat %.3f cm; the rig moved %.3f m"), WorstSeatOffset, Scene.Sim->GetAltitude() - AltitudeBefore));
	TestTrue(TEXT("the player stays on the seat as the rig moves (within 0.1 cm)"), WorstSeatOffset < 0.1);
	TestTrue(TEXT("seated is resting"), Scene.Player->GetVitals()->GetActivity() == EGaspActivity::Rest);

	// The camera orbits the focus at the zoom distance, outside the envelope.
	const FVector Focus = Scene.Rig->DeckToWorld(GaspHelmTuning::OrbitFocus);
	const FVector Camera = Helm->GetRigCamera()->GetComponentLocation();
	const FVector EnvelopeCentre = Scene.Rig->DeckToWorld(Scene.Sim->GetBuoyancy().GetEnvelope().CentreOfLift * 100.0);
	const double EnvelopeRadius = FMath::Pow(3.0 * Scene.Sim->GetBuoyancy().GetEnvelope().Volume / (4.0 * UE_DOUBLE_PI), 1.0 / 3.0) * 100.0;
	TestEqual(TEXT("the camera is the zoom distance from the rig"), (Camera - Focus).Size(), (double)GaspHelmTuning::ZoomDistances[GaspHelmTuning::DefaultZoom], 1.0);
	TestTrue(TEXT("the camera is outside the envelope"), (Camera - EnvelopeCentre).Size() > EnvelopeRadius * 1.2);
	TestTrue(TEXT("and looks at the rig"), (Helm->GetRigCamera()->GetForwardVector() | (Focus - Camera).GetSafeNormal()) > 0.999);
	const int32 Zoom = Helm->GetZoomLevel();
	Helm->CycleZoom();
	Scene.RunFrames(1);
	TestEqual(TEXT("zoom moves the camera to the next distance"), (Helm->GetRigCamera()->GetComponentLocation() - Scene.Rig->DeckToWorld(GaspHelmTuning::OrbitFocus)).Size(),
		(double)GaspHelmTuning::ZoomDistances[(Zoom + 1) % GaspHelmTuning::ZoomLevelCount], 1.0);

	// Stand up: first person, on the deck, beside the seat.
	Helm->Stand();
	TestFalse(TEXT("standing"), Helm->IsSeated());
	TestTrue(TEXT("first-person camera on, rig camera off"), Scene.Player->GetCamera()->IsActive() && !Helm->GetRigCamera()->IsActive());
	TestFalse(TEXT("the envelope is hidden again"), Scene.Rig->IsEnvelopeShown());
	Scene.RunFrames(120);
	TestTrue(TEXT("standing on the deck, riding it"), GaspPlayTest::IsOnRig(Scene.Rig, Scene.Player));
	const FVector Feet = GaspPlayTest::FeetOnDeck(Scene.Rig, Scene.Player);
	const FVector StandSpot = Scene.Rig->HelmSpot + AGaspHelm::GetStandSpot();
	AddInfo(FString::Printf(TEXT("Stood up at deck %s (stand spot %s)"), *Feet.ToCompactString(), *StandSpot.ToCompactString()));
	TestTrue(TEXT("beside the seat (within 15 cm across the deck)"), FVector2D(Feet - StandSpot).Size() < 15.0);
	TestTrue(TEXT("feet on the deck (within 5 cm)"), FMath::Abs(Feet.Z) < 5.0);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// Each seated control moves its F4 input, through the rig's simulation.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspHelmControlsTest, "Gasp.Play.Helm.Controls", GaspPlayTest::PlayTestFlags)

bool FGaspHelmControlsTest::RunTest(const FString& Parameters)
{
	using namespace GaspHelmTest;
	using namespace Gasp::Sim;
	FHelmScene Scene;
	UGaspHelmComponent* Helm = Scene.Player->GetHelm();
	if (!TestTrue(TEXT("seated"), Helm && Helm->Sit(Scene.Helm)))
	{
		return false;
	}
	FRigHeatModel& Heat = Scene.Sim->GetHeat();
	FAltitudeHold& Hold = Scene.Sim->GetAltitudeHold();

	// The starter rig has no burner: give it the demo plant's (a burner between hydrogen and oxygen tanks).
	Scene.Rig->GetRigSim()->BuildDemo();
	Scene.RunFrames(1);
	TestTrue(TEXT("the rig has a burner to fly with"), Scene.Sim->HasBurner());

	// Reactor: D-pad down for 1 s, then up for 2 s.
	const double Reactor0 = Heat.GetReactorThrottle();
	Helm->SetReactorInput(-1.f);
	Scene.RunFrames(60);
	const double Reactor1 = Heat.GetReactorThrottle();
	Helm->SetReactorInput(1.f);
	Scene.RunFrames(120);
	const double Reactor2 = Heat.GetReactorThrottle();
	Helm->SetReactorInput(0.f);
	Scene.RunFrames(60);
	AddInfo(FString::Printf(TEXT("Reactor: %.3f, down 1 s %.3f, up 2 s %.3f, let go %.3f"), Reactor0, Reactor1, Reactor2, Heat.GetReactorThrottle()));
	TestEqual(TEXT("D-pad down lowers the reactor 25% a second"), Reactor1, Reactor0 - GaspHelmTuning::ReactorRate, 0.01);
	TestEqual(TEXT("D-pad up raises it, to full at most"), Reactor2, FMath::Min(1.0, Reactor1 + 2.0 * GaspHelmTuning::ReactorRate), 0.01);
	TestEqual(TEXT("let go, it stays (hold off)"), Heat.GetReactorThrottle(), Reactor2, 1e-9);

	// Burner and vent: as far as the trigger is pulled, shut on release.
	Helm->SetBurnerInput(0.6f);
	Scene.RunFrames(30);
	TestEqual(TEXT("RT sets the burner"), Heat.GetBurnerThrottle(), 0.6, 1e-6);
	TestTrue(TEXT("and it burns oxygen"), Heat.GetReadout().OxygenBurnRate > 0.0);
	Helm->SetBurnerInput(0.f);
	Scene.RunFrames(1);
	TestEqual(TEXT("let go, the burner shuts"), Heat.GetBurnerThrottle(), 0.0, 1e-9);

	Helm->SetVentInput(0.4f);
	Scene.RunFrames(30);
	TestEqual(TEXT("LT opens the vent"), Heat.GetVentOpening(), 0.4, 1e-6);
	TestTrue(TEXT("and gas leaves the crown"), Heat.GetReadout().VentFlow > 0.0);
	Helm->SetVentInput(0.f);
	Scene.RunFrames(1);
	TestEqual(TEXT("let go, the vent shuts"), Heat.GetVentOpening(), 0.0, 1e-9);

	Helm->SetBallastInput(true);
	Scene.RunFrames(2);
	TestTrue(TEXT("LB opens the ballast dump"), Heat.IsBallastDumpOpen());
	Helm->SetBallastInput(false);
	Scene.RunFrames(2);
	TestFalse(TEXT("let go, it shuts"), Heat.IsBallastDumpOpen());

	// Altitude hold: Y holds where the rig is; the left stick moves the target; a held control is the player's.
	// X while seated: the hold's mode, round the list and back to normal.
	TestTrue(TEXT("hold starts in normal mode"), Hold.GetMode() == EHoldMode::Normal);
	TestTrue(TEXT("the readout shows the mode with hold off"), Helm->GetReadoutLines()[0].Contains(TEXT("mode: normal")));
	Helm->CycleHoldMode();
	TestTrue(TEXT("X picks economy"), Hold.GetMode() == EHoldMode::Economy);
	TestTrue(TEXT("and the readout says so"), Helm->GetReadoutLines()[0].Contains(TEXT("economy")));
	Helm->CycleHoldMode();
	TestTrue(TEXT("X again is back to normal"), Hold.GetMode() == EHoldMode::Normal);

	Helm->ToggleAltitudeHold();
	TestTrue(TEXT("Y turns altitude hold on"), Hold.IsEngaged());
	TestEqual(TEXT("holding the altitude the rig is at"), Hold.GetTarget(), Scene.Sim->GetAltitude(), 1e-9);
	const double Target0 = Hold.GetTarget();
	Helm->SetTargetInput(1.f);
	Scene.RunFrames(60);
	Helm->SetTargetInput(0.f);
	TestEqual(TEXT("left stick up for 1 s raises the target 2 m"), Hold.GetTarget() - Target0, GaspHelmTuning::TargetRate, 0.05);
	Helm->SetTargetInput(-0.5f);
	Scene.RunFrames(60);
	Helm->SetTargetInput(0.f);
	TestEqual(TEXT("half down for 1 s lowers it 1 m"), Hold.GetTarget() - Target0, GaspHelmTuning::TargetRate * 0.5, 0.05);

	Helm->SetBurnerInput(1.f);
	Scene.RunFrames(30);
	TestTrue(TEXT("a held burner is the player's"), Hold.IsHeld(EHoldControl::Burner) && Heat.GetBurnerThrottle() == 1.0);
	Helm->SetBurnerInput(0.f);
	Scene.RunFrames(1);
	TestFalse(TEXT("let go, it is the hold's again"), Hold.IsHeld(EHoldControl::Burner));

	const double Before = Heat.GetReactorThrottle();
	Helm->SetReactorInput(-1.f);
	Scene.RunFrames(60);
	TestTrue(TEXT("a held reactor follows the D-pad, not the hold"), Hold.IsHeld(EHoldControl::Reactor) && Heat.GetReactorThrottle() < Before - 0.2);
	Helm->SetReactorInput(0.f);

	const TArray<FString> Lines = Helm->GetReadoutLines();
	for (const FString& Line : Lines)
	{
		AddInfo(Line);
	}
	TestTrue(TEXT("the readout says hold is on and shows the target"), Lines.Num() >= 3 && Lines[0].Contains(TEXT("ALT HOLD ON (normal)")) && Lines[0].Contains(TEXT("target")));

	Helm->ToggleAltitudeHold();
	Scene.RunFrames(1);
	TestFalse(TEXT("Y again turns it off"), Hold.IsEngaged());
	TestTrue(TEXT("and the burner and vent are shut"), Heat.GetBurnerThrottle() == 0.0 && Heat.GetVentOpening() == 0.0);
	Helm->Stand();
	return true;
}

#endif // WITH_DEV_AUTOMATION_TESTS
