// Tests for the first-person player on the moving rig (backlog F5). They run headless: each builds a small game
// world with no renderer, spawns the rig and the player, and ticks it at 60 Hz.

#include "GaspPlayTestWorld.h"

#include "Components/CapsuleComponent.h"
#include "Engine/Engine.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/WorldSettings.h"
#include "HAL/IConsoleManager.h"
#include "InputAction.h"
#include "InputMappingContext.h"
#include "Misc/AutomationTest.h"
#include "Play/Player/GaspInputDevice.h"
#include "Play/Player/GaspPlayerCharacter.h"
#include "Play/Player/GaspPlayerInput.h"
#include "Play/Player/GaspTetherComponent.h"
#include "Play/Rig/GaspRig.h"
#include "Play/Rig/GaspRigMotionSource.h"

#if WITH_DEV_AUTOMATION_TESTS


// ---------------------------------------------------------------------------------------------------------------
// The scripted rig motion.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspRigScriptedMotionTest, "Gasp.Play.Rig.ScriptedMotion", GaspPlayTest::PlayTestFlags)

bool FGaspRigScriptedMotionTest::RunTest(const FString& Parameters)
{
	UGaspScriptedRigMotion* Motion = NewObject<UGaspScriptedRigMotion>();
	const FTransform Start(FRotator(0.f, 30.f, 0.f), GaspPlayTest::RigStart);
	Motion->Start(Start);

	TestTrue(TEXT("at time 0 the deck is where it was placed"), Motion->Evaluate(0.0).Equals(Start, 0.01));

	// Over ten minutes: tilt stays within its amplitudes and reaches them, and the rig both climbs and sinks.
	double MaxPitch = 0.0, MaxRoll = 0.0, MinVz = 0.0, MaxVz = 0.0;
	const double Step = 0.05;
	for (double T = 0.0; T < 600.0; T += Step)
	{
		const FRotator Tilt = Motion->EvaluateTilt(T);
		MaxPitch = FMath::Max(MaxPitch, FMath::Abs(Tilt.Pitch));
		MaxRoll = FMath::Max(MaxRoll, FMath::Abs(Tilt.Roll));
		const double Vz = (Motion->EvaluateOffset(T + Step).Z - Motion->EvaluateOffset(T).Z) / Step;
		MinVz = FMath::Min(MinVz, Vz);
		MaxVz = FMath::Max(MaxVz, Vz);

		// The world transform pitches about the rig's own axes, so its heading never changes.
		const FRotator World = Motion->Evaluate(T).Rotator();
		if (!FMath::IsNearlyEqual(FRotator::NormalizeAxis(World.Yaw - 30.0), 0.0, 2.0))
		{
			AddError(FString::Printf(TEXT("heading drifted to %.2f at %.1f s"), World.Yaw, T));
			break;
		}
	}
	TestTrue(TEXT("pitch stays within its amplitude"), MaxPitch <= Motion->PitchAmplitude + 1e-3);
	TestTrue(TEXT("pitch reaches its amplitude"), MaxPitch >= Motion->PitchAmplitude - 0.05);
	TestTrue(TEXT("roll stays within its amplitude"), MaxRoll <= Motion->RollAmplitude + 1e-3);
	TestTrue(TEXT("roll reaches its amplitude"), MaxRoll >= Motion->RollAmplitude - 0.05);
	TestTrue(TEXT("the rig climbs at times"), MaxVz > 0.0);
	TestTrue(TEXT("the rig sinks at times"), MinVz < 0.0);

	// Over whole heave periods the net rise is the climb rate.
	const double Periods = 3.0 * Motion->HeavePeriod;
	TestTrue(TEXT("net climb is ClimbRate x time"),
		FMath::IsNearlyEqual(Motion->EvaluateOffset(Periods).Z, Motion->ClimbRate * Periods, 0.5));

	// Pitch and roll follow their periods.
	TestTrue(TEXT("pitch is at its peak a quarter period in"),
		FMath::IsNearlyEqual(Motion->EvaluateTilt(Motion->PitchPeriod * 0.25).Pitch, (double)Motion->PitchAmplitude, 1e-3));
	TestTrue(TEXT("roll is at its peak a quarter period in"),
		FMath::IsNearlyEqual(Motion->EvaluateTilt(Motion->RollPeriod * 0.25).Roll, (double)Motion->RollAmplitude, 1e-3));

	// Advance moves time on; gasp.Rig.HoldTime holds it.
	IConsoleVariable* Hold = IConsoleManager::Get().FindConsoleVariable(TEXT("gasp.Rig.HoldTime"));
	TestNotNull(TEXT("gasp.Rig.HoldTime exists"), Hold);
	if (Hold)
	{
		const float Saved = Hold->GetFloat();
		Hold->Set(-1.f, ECVF_SetByCode);
		Motion->Start(Start);
		for (int32 Frame = 0; Frame < 60; ++Frame)
		{
			Motion->Advance(GaspPlayTest::FrameSeconds);
		}
		TestTrue(TEXT("60 frames advance one second"), FMath::IsNearlyEqual(Motion->GetTime(), 1.0, 1e-4));
		Hold->Set(5.f, ECVF_SetByCode);
		Motion->Advance(GaspPlayTest::FrameSeconds);
		Motion->Advance(GaspPlayTest::FrameSeconds);
		TestTrue(TEXT("a hold pins the time"), FMath::IsNearlyEqual(Motion->GetTime(), 5.0, 1e-6));
		TestTrue(TEXT("held pose is the pose at that time"), Motion->GetDeckTransform().Equals(Motion->Evaluate(5.0), 1e-3));
		Hold->Set(Saved, ECVF_SetByCode);
	}
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// The rig follows its source, smoothed, and never writes back to it.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspRigFollowsSourceTest, "Gasp.Play.Rig.FollowsSource", GaspPlayTest::PlayTestFlags)

bool FGaspRigFollowsSourceTest::RunTest(const FString& Parameters)
{
	GaspPlayTest::FPlayWorld Play;
	AGaspRig* Rig = Play.SpawnRig();
	UGaspScriptedRigMotion* Motion = Cast<UGaspScriptedRigMotion>(Rig->MotionSource);
	if (!TestNotNull(TEXT("the rig has a scripted source by default"), Motion))
	{
		return false;
	}

	double MaxLagCm = 0.0, MaxLagDeg = 0.0;
	for (int32 Frame = 0; Frame < 60 * 30; ++Frame)
	{
		Play.Tick();
		// The source is exactly where its own clock says: the rig's smoothing has not touched it.
		const FTransform Source = Motion->GetDeckTransform();
		if (!Source.Equals(Motion->Evaluate(Motion->GetTime()), 1e-3))
		{
			AddError(TEXT("the source's transform changed other than by its own clock"));
			break;
		}
		const FTransform Deck = Rig->GetDeckTransform();
		MaxLagCm = FMath::Max(MaxLagCm, FVector::Dist(Deck.GetLocation(), Source.GetLocation()));
		MaxLagDeg = FMath::Max(MaxLagDeg, FMath::RadiansToDegrees(Deck.GetRotation().AngularDistance(Source.GetRotation())));
	}
	TestTrue(TEXT("source clock ran with the world"), FMath::IsNearlyEqual(Motion->GetTime(), 30.0, 0.01));

	// Smoothing lag is about speed x time constant: 2 m/s drift x 0.1 s = 20 cm, and well under a degree.
	AddInfo(FString::Printf(TEXT("smoothing lag: at most %.1f cm and %.3f degrees"), MaxLagCm, MaxLagDeg));
	TestTrue(TEXT("the deck stays close to the source"), MaxLagCm < 40.0 && MaxLagDeg < 0.5);

	// The rig reports its own velocity, which characters inherit.
	const FVector Expected = Motion->Evaluate(Motion->GetTime()).GetLocation() - Motion->Evaluate(Motion->GetTime() - 1.0).GetLocation();
	TestTrue(TEXT("rig velocity matches the source's over the last second"), FVector::Dist(Rig->GetLinearVelocity(), Expected) < 25.0);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// Standing still on the pitching deck.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspPlayerStandStillTest, "Gasp.Play.Player.StandsStill", GaspPlayTest::PlayTestFlags)

bool FGaspPlayerStandStillTest::RunTest(const FString& Parameters)
{
	GaspPlayTest::FPlayWorld Play;
	AGaspRig* Rig = Play.SpawnRig();

	// Stand where the pitch and roll move the deck most: near a corner, 8 m aft and 4 m to port.
	const FVector Spot(-800.f, -400.f, 0.f);
	AGaspPlayerCharacter* Player = Play.SpawnPlayer(Rig, Spot);
	if (!TestNotNull(TEXT("player spawned"), Player))
	{
		return false;
	}

	// Settle onto the deck.
	for (int32 Frame = 0; Frame < 30; ++Frame)
	{
		Play.Tick();
	}
	TestTrue(TEXT("player is standing on the rig"), GaspPlayTest::IsOnRig(Rig, Player));
	const FVector Start = GaspPlayTest::FeetOnDeck(Rig, Player);

	// Sixty seconds of pitch, roll, heave, climb and drift.
	double MaxDrift = 0.0, MaxSideStep = 0.0, MaxUpStep = 0.0;
	int32 FramesOff = 0, HeightCorrections = 0;
	FVector Last = Start;
	for (int32 Frame = 0; Frame < 60 * 60; ++Frame)
	{
		Play.Tick();
		const FVector Feet = GaspPlayTest::FeetOnDeck(Rig, Player);
		MaxDrift = FMath::Max(MaxDrift, FVector::Dist2D(Feet, Start));
		MaxSideStep = FMath::Max(MaxSideStep, FVector::Dist2D(Feet, Last));
		const double UpStep = FMath::Abs(Feet.Z - Last.Z);
		MaxUpStep = FMath::Max(MaxUpStep, UpStep);
		HeightCorrections += UpStep > 0.05 ? 1 : 0;
		Last = Feet;
		if (!GaspPlayTest::IsOnRig(Rig, Player))
		{
			++FramesOff;
		}
	}

	// Character movement keeps the capsule 1.9 to 2.4 cm above the floor. As the deck tilts, the gap under the
	// rounded capsule bottom changes by a few millimetres, and the movement nudges it back up or down: a vertical
	// step of up to half that band, now and then. Sideways there is nothing.
	AddInfo(FString::Printf(TEXT("standing 60 s: drift at most %.2f cm; biggest frame-to-frame move %.3f cm sideways and %.3f cm up or down (%d height corrections over 0.5 mm); rig rose %.0f cm"),
		MaxDrift, MaxSideStep, MaxUpStep, HeightCorrections, Rig->GetActorLocation().Z - GaspPlayTest::RigStart.Z));
	TestEqual(TEXT("frames not standing on the rig"), FramesOff, 0);
	TestTrue(TEXT("drift over 60 s is under 5 cm"), MaxDrift < 5.0);
	// A 3 mm vertical correction on a deck tilted 11 degrees shows as about 0.6 mm across the deck's own frame.
	TestTrue(TEXT("no sideways jitter: no frame moves the feet more than 1 mm across the deck"), MaxSideStep < 0.1);
	TestTrue(TEXT("height corrections are at most 3 mm"), MaxUpStep < 0.3);
	TestTrue(TEXT("height corrections are rare: under one a second"), HeightCorrections < 60);
	TestEqual(TEXT("the tether never fired"), Player->GetTether()->GetReelCount(), 0);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// Walking a straight line across the deck while it pitches and rolls.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspPlayerWalkStraightTest, "Gasp.Play.Player.WalksStraight", GaspPlayTest::PlayTestFlags)

bool FGaspPlayerWalkStraightTest::RunTest(const FString& Parameters)
{
	// Two runs that meet the deck at different points of its motion: rising bow, and falling bow with full roll.
	for (const float StartTime : { 0.f, 12.f })
	{
		GaspPlayTest::FPlayWorld Play;
		AGaspRig* Rig = Play.SpawnRig([StartTime](UGaspScriptedRigMotion& Motion) { Motion.StartTime = StartTime; });

		// From 8 m aft to 2 m forward of the middle, 3 m to port: 10 m, clear of the cabin.
		const FVector From(-800.f, -300.f, 0.f);
		const FVector Target(200.f, -300.f, 0.f);
		AGaspPlayerCharacter* Player = Play.SpawnPlayer(Rig, From);
		if (!TestNotNull(TEXT("player spawned"), Player))
		{
			return false;
		}
		for (int32 Frame = 0; Frame < 30; ++Frame)
		{
			Play.Tick();
		}
		// Where the feet settled: on a rolled deck that is a little to the side of the spawn point.
		const double LineY = GaspPlayTest::FeetOnDeck(Rig, Player).Y;

		// Hold the stick straight ahead (towards the bow) until the feet pass the target, then let go.
		int32 Frames = 0;
		int32 FramesOff = 0;
		double MaxSideways = 0.0;
		while (GaspPlayTest::FeetOnDeck(Rig, Player).X < Target.X && Frames < 60 * 10)
		{
			Player->ApplyMoveStickAtYaw(FVector2D(0.f, 1.f), Rig->GetActorRotation().Yaw);
			Play.Tick();
			++Frames;
			MaxSideways = FMath::Max(MaxSideways, FMath::Abs(GaspPlayTest::FeetOnDeck(Rig, Player).Y - LineY));
			FramesOff += GaspPlayTest::IsOnRig(Rig, Player) ? 0 : 1;
		}
		const float WalkSeconds = Frames * GaspPlayTest::FrameSeconds;
		for (int32 Frame = 0; Frame < 60; ++Frame)
		{
			Play.Tick();
			FramesOff += GaspPlayTest::IsOnRig(Rig, Player) ? 0 : 1;
		}
		const FVector End = GaspPlayTest::FeetOnDeck(Rig, Player);

		// 10 m at 4 m/s is 2.5 s, plus about 0.2 s to get up to speed.
		AddInfo(FString::Printf(TEXT("start time %.0f s: walked 10 m in %.2f s, ended %.1f cm past the target and %.1f cm beside the line, widest %.1f cm off the line"),
			StartTime, WalkSeconds, End.X - Target.X, End.Y - LineY, MaxSideways));
		TestEqual(TEXT("frames not standing on the rig"), FramesOff, 0);
		TestTrue(TEXT("walk time is 2.4 to 3.0 s"), WalkSeconds > 2.4f && WalkSeconds < 3.0f);
		TestTrue(TEXT("stays within 5 cm of the line"), MaxSideways < 5.0);
		TestTrue(TEXT("stops within 40 cm past the target"), End.X >= Target.X - 1.0 && End.X - Target.X < 40.0);
		TestEqual(TEXT("the tether never fired"), Player->GetTether()->GetReelCount(), 0);
	}
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// Jumping on the moving deck lands where you took off: the player keeps the deck's motion in the air.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspPlayerJumpTest, "Gasp.Play.Player.JumpsWithDeck", GaspPlayTest::PlayTestFlags)

bool FGaspPlayerJumpTest::RunTest(const FString& Parameters)
{
	GaspPlayTest::FPlayWorld Play;
	AGaspRig* Rig = Play.SpawnRig([](UGaspScriptedRigMotion& Motion) { Motion.StartTime = 3.f; });
	AGaspPlayerCharacter* Player = Play.SpawnPlayer(Rig, FVector(-800.f, 400.f, 0.f));
	for (int32 Frame = 0; Frame < 30; ++Frame)
	{
		Play.Tick();
	}

	double Worst = 0.0;
	for (int32 Jump = 0; Jump < 3; ++Jump)
	{
		const FVector TakeOff = GaspPlayTest::FeetOnDeck(Rig, Player);
		Player->Jump();
		bool bLeft = false;
		int32 Frames = 0;
		while (Frames < 180)
		{
			Play.Tick();
			++Frames;
			if (Player->GetCharacterMovement()->IsFalling())
			{
				bLeft = true;
			}
			else if (bLeft)
			{
				break;
			}
		}
		Player->StopJumping();
		for (int32 Frame = 0; Frame < 30; ++Frame)
		{
			Play.Tick();
		}
		TestTrue(TEXT("the jump left the deck"), bLeft);
		TestTrue(TEXT("landed back on the rig"), GaspPlayTest::IsOnRig(Rig, Player));
		Worst = FMath::Max(Worst, FVector::Dist2D(GaspPlayTest::FeetOnDeck(Rig, Player), TakeOff));
	}
	// A 2 m/s drift alone would leave a player who kept no deck speed 1.7 m behind after a 0.86 s jump.
	AddInfo(FString::Printf(TEXT("three jumps: landed at most %.1f cm from the take-off spot"), Worst));
	TestTrue(TEXT("lands within 15 cm of the take-off spot"), Worst < 15.0);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// Crouching works on the moving deck.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspPlayerCrouchTest, "Gasp.Play.Player.Crouches", GaspPlayTest::PlayTestFlags)

bool FGaspPlayerCrouchTest::RunTest(const FString& Parameters)
{
	GaspPlayTest::FPlayWorld Play;
	AGaspRig* Rig = Play.SpawnRig();
	AGaspPlayerCharacter* Player = Play.SpawnPlayer(Rig, FVector(-500.f, 0.f, 0.f));
	for (int32 Frame = 0; Frame < 30; ++Frame)
	{
		Play.Tick();
	}
	const float Standing = Player->GetCapsuleComponent()->GetScaledCapsuleHalfHeight();

	Player->ToggleCrouch();
	for (int32 Frame = 0; Frame < 30; ++Frame)
	{
		Play.Tick();
	}
	TestTrue(TEXT("crouched"), Player->bIsCrouched);
	TestTrue(TEXT("capsule is shorter"), Player->GetCapsuleComponent()->GetScaledCapsuleHalfHeight() < Standing - 20.f);
	TestTrue(TEXT("still on the rig"), GaspPlayTest::IsOnRig(Rig, Player));
	TestTrue(TEXT("feet still on the deck"), FMath::Abs(GaspPlayTest::FeetOnDeck(Rig, Player).Z) < 3.0);

	// Crouch-walk for a second: slower than walking.
	const FVector Before = GaspPlayTest::FeetOnDeck(Rig, Player);
	for (int32 Frame = 0; Frame < 60; ++Frame)
	{
		Player->ApplyMoveStickAtYaw(FVector2D(0.f, 1.f), Rig->GetActorRotation().Yaw);
		Play.Tick();
	}
	const double Moved = FVector::Dist2D(GaspPlayTest::FeetOnDeck(Rig, Player), Before);
	AddInfo(FString::Printf(TEXT("crouch-walked %.0f cm in 1 s"), Moved));
	TestTrue(TEXT("crouch-walking is no faster than the crouch speed"), Moved <= AGaspPlayerCharacter::CrouchSpeed + 1.0 && Moved > 100.0);

	Player->ToggleCrouch();
	for (int32 Frame = 0; Frame < 60; ++Frame)
	{
		Play.Tick();
	}
	TestFalse(TEXT("stood up again"), Player->bIsCrouched);
	TestTrue(TEXT("capsule back to full height"), FMath::IsNearlyEqual(Player->GetCapsuleComponent()->GetScaledCapsuleHalfHeight(), Standing, 0.5f));
	TestTrue(TEXT("still on the rig after standing"), GaspPlayTest::IsOnRig(Rig, Player));
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// The tether reels a fallen player back to the clip point.

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspTetherReturnTest, "Gasp.Play.Tether.ReturnsToClip", GaspPlayTest::PlayTestFlags)

bool FGaspTetherReturnTest::RunTest(const FString& Parameters)
{
	// The stated limit: back on the deck at the clip point within 6 s of leaving it.
	constexpr float ReturnLimitSeconds = 6.f;

	struct FCase { const TCHAR* Name; FVector Spawn; bool bWalkOff; };
	const FCase Cases[] = {
		// Walks out through the port gate near the stern and drops off the edge.
		{ TEXT("walked off through the gate"), FVector(-700.f, -450.f, 0.f), true },
		// Somehow ends up 10 m under the middle of the deck (the worst place to reel from).
		{ TEXT("10 m under the deck"), FVector(0.f, 0.f, -1000.f), false },
	};

	for (const FCase& Case : Cases)
	{
		GaspPlayTest::FPlayWorld Play;
		AGaspRig* Rig = Play.SpawnRig();
		AGaspPlayerCharacter* Player = Play.SpawnPlayer(Rig, Case.Spawn, -90.f);
		if (!TestNotNull(TEXT("player spawned"), Player))
		{
			return false;
		}
		TestTrue(TEXT("tether found the rig"), Player->GetTether()->GetRig() == Rig);

		int32 Frame = 0;
		if (Case.bWalkOff)
		{
			for (; Frame < 30; ++Frame)
			{
				Play.Tick();
			}
			TestTrue(TEXT("starts on the rig"), GaspPlayTest::IsOnRig(Rig, Player));
			// Walk to port (the player faces port) until falling.
			int32 Guard = 0;
			while (!Player->GetCharacterMovement()->IsFalling() && Guard++ < 60 * 5)
			{
				Player->ApplyMoveStickAtYaw(FVector2D(0.f, 1.f), Rig->GetActorRotation().Yaw - 90.f);
				Play.Tick();
			}
			TestTrue(TEXT("walked off the edge"), Player->GetCharacterMovement()->IsFalling());
		}

		// From leaving the deck until standing on it at the clip point.
		int32 Frames = 0;
		bool bReturned = false;
		while (Frames < 60 * 15)
		{
			Play.Tick();
			++Frames;
			if (Player->GetTether()->GetReelCount() > 0 && !Player->GetTether()->IsReeling() && GaspPlayTest::IsOnRig(Rig, Player))
			{
				bReturned = true;
				break;
			}
		}
		const float Seconds = Frames * GaspPlayTest::FrameSeconds;
		const FVector Feet = GaspPlayTest::FeetOnDeck(Rig, Player);
		const double FromClip = FVector::Dist2D(Feet, Rig->ClipPointLocal);
		AddInfo(FString::Printf(TEXT("%s: back on deck in %.2f s, %.1f cm from the clip point"), Case.Name, Seconds, FromClip));
		TestTrue(FString::Printf(TEXT("%s: returned to the deck"), Case.Name), bReturned);
		TestTrue(FString::Printf(TEXT("%s: within %.0f s"), Case.Name, ReturnLimitSeconds), Seconds <= ReturnLimitSeconds);
		TestTrue(FString::Printf(TEXT("%s: within 5 cm of the clip point"), Case.Name), FromClip < 5.0);
		TestEqual(FString::Printf(TEXT("%s: reeled once"), Case.Name), Player->GetTether()->GetReelCount(), 1);

		// And stays put afterwards.
		for (int32 After = 0; After < 120; ++After)
		{
			Play.Tick();
		}
		TestTrue(FString::Printf(TEXT("%s: still on the rig 2 s later"), Case.Name), GaspPlayTest::IsOnRig(Rig, Player));
		TestTrue(FString::Printf(TEXT("%s: has not slid away"), Case.Name), FVector::Dist2D(GaspPlayTest::FeetOnDeck(Rig, Player), Feet) < 3.0);
	}
	return true;
}

// ---------------------------------------------------------------------------------------------------------------
// Controls (F5, keyboard and mouse F16): the gamepad mappings are exactly F5's, F9's, F10's and F12's; every action the
// gamepad drives also has a keyboard or mouse key in the same mapping; no keyboard key does two things in one mapping;
// and the keys the HUD shows for each control are the keys mapped to it.

namespace GaspInputTest
{
	FString MappingLine(const UInputMappingContext* Context, const FEnhancedActionKeyMapping& Mapping)
	{
		return FString::Printf(TEXT("%s %s %s %d"), *Context->GetName(), *GetNameSafe(Mapping.Action), *Mapping.Key.GetFName().ToString(), Mapping.Modifiers.Num());
	}

	TArray<const UInputAction*> ActionsFor(const UGaspPlayerInput* Input, EGaspControl Control)
	{
		switch (Control)
		{
		case EGaspControl::Move: return { Input->Move };
		case EGaspControl::Jump: return { Input->Jump };
		case EGaspControl::Crouch: return { Input->Crouch };
		case EGaspControl::PickPiece: { TArray<const UInputAction*> Picks; for (const TObjectPtr<UInputAction>& Pick : Input->BuildPick) { Picks.Add(Pick); } return Picks; }
		case EGaspControl::Use: return { Input->Use };
		case EGaspControl::Place: return { Input->BuildPlace };
		case EGaspControl::Remove: return { Input->BuildRemove };
		case EGaspControl::Turn: return { Input->BuildRotateLeft, Input->BuildRotateRight };
		case EGaspControl::Pieces: return { Input->BuildWheel };
		case EGaspControl::PutAway: return { Input->BuildPutAway };
		case EGaspControl::ShowControls: return { Input->ShowControls };
		case EGaspControl::Reactor: return { Input->HelmReactor };
		case EGaspControl::Burner: return { Input->HelmBurner };
		case EGaspControl::Vent: return { Input->HelmVent };
		case EGaspControl::Ballast: return { Input->HelmBallast };
		case EGaspControl::Hold: return { Input->HelmHold };
		case EGaspControl::HoldMode: return { Input->HelmMode };
		case EGaspControl::HoldTarget: return { Input->HelmTarget };
		case EGaspControl::Look: return { Input->LookMouse };
		case EGaspControl::Zoom: return { Input->HelmZoom };
		case EGaspControl::Stand: return { Input->HelmStand };
		case EGaspControl::Grapple: return { Input->HelmGrapple };
		case EGaspControl::Reel: return { Input->HelmReel };
		case EGaspControl::Cut: return { Input->HelmCut };
		case EGaspControl::EngineThrottle: return { Input->HelmEngineThrottle };
		case EGaspControl::EngineTurn: return { Input->HelmEngineTurn };
		default: return {};
		}
	}
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspPlayerInputTest, "Gasp.Play.Input.Bindings", GaspPlayTest::PlayTestFlags)

bool FGaspPlayerInputTest::RunTest(const FString& Parameters)
{
	using namespace GaspInputTest;
	UGaspPlayerInput* Input = UGaspPlayerInput::Create(GetTransientPackage());

	// The gamepad, as it was before F16 (plus F19's engine): context, action, key, and how many modifiers (a stick's dead zone, a negate).
	const TArray<FString> ExpectedGamepad = {
		TEXT("IMC_OnFoot IA_Move Gamepad_Left2D 1"), TEXT("IMC_OnFoot IA_Look Gamepad_Right2D 1"), TEXT("IMC_OnFoot IA_Jump Gamepad_FaceButton_Bottom 0"),
		TEXT("IMC_OnFoot IA_Crouch Gamepad_FaceButton_Right 0"), TEXT("IMC_OnFoot IA_Use Gamepad_FaceButton_Left 0"), TEXT("IMC_OnFoot IA_BuildWheel Gamepad_FaceButton_Top 0"),
		TEXT("IMC_OnFoot IA_BuildPlace Gamepad_RightTrigger 0"), TEXT("IMC_OnFoot IA_BuildRemove Gamepad_LeftTrigger 0"), TEXT("IMC_OnFoot IA_BuildRotateLeft Gamepad_LeftShoulder 0"),
		TEXT("IMC_OnFoot IA_BuildRotateRight Gamepad_RightShoulder 0"), TEXT("IMC_OnFoot IA_BuildPutAway Gamepad_DPad_Down 0"), TEXT("IMC_OnFoot IA_ShowControls Gamepad_Special_Left 0"),
		TEXT("IMC_Helm IA_Look Gamepad_Right2D 1"), TEXT("IMC_Helm IA_HelmStand Gamepad_FaceButton_Right 0"), TEXT("IMC_Helm IA_HelmHold Gamepad_FaceButton_Top 0"),
		TEXT("IMC_Helm IA_HelmZoom Gamepad_RightShoulder 0"), TEXT("IMC_Helm IA_HelmMode Gamepad_FaceButton_Left 0"), TEXT("IMC_Helm IA_HelmReactor Gamepad_DPad_Up 0"),
		TEXT("IMC_Helm IA_HelmReactor Gamepad_DPad_Down 1"), TEXT("IMC_Helm IA_HelmBurner Gamepad_RightTriggerAxis 0"), TEXT("IMC_Helm IA_HelmVent Gamepad_LeftTriggerAxis 0"),
		TEXT("IMC_Helm IA_HelmBallast Gamepad_LeftShoulder 0"), TEXT("IMC_Helm IA_HelmTarget Gamepad_LeftY 1"), TEXT("IMC_Helm IA_HelmGrapple Gamepad_FaceButton_Bottom 0"),
		TEXT("IMC_Helm IA_HelmReel Gamepad_DPad_Right 0"), TEXT("IMC_Helm IA_HelmCut Gamepad_DPad_Left 0"), TEXT("IMC_Helm IA_ShowControls Gamepad_Special_Left 0"),
		// F19: the engine, L3 and the left stick's left and right.
		TEXT("IMC_Helm IA_HelmEngineThrottle Gamepad_LeftThumbstick 0"), TEXT("IMC_Helm IA_HelmEngineTurn Gamepad_LeftX 1"),
	};
	TArray<FString> Gamepad;
	int32 KeyboardMappings = 0;
	for (const UInputMappingContext* Context : { Input->OnFoot.Get(), Input->Helm.Get() })
	{
		TSet<const UInputAction*> ByPad, ByKeyboard;
		TMap<FKey, const UInputAction*> KeyOwner;
		for (const FEnhancedActionKeyMapping& Mapping : Context->GetMappings())
		{
			if (Mapping.Key.IsGamepadKey())
			{
				Gamepad.Add(MappingLine(Context, Mapping));
				ByPad.Add(Mapping.Action);
				continue;
			}
			++KeyboardMappings;
			ByKeyboard.Add(Mapping.Action);
			TestFalse(FString::Printf(TEXT("%s: %s is a keyboard or mouse key"), *Context->GetName(), *Mapping.Key.ToString()), Mapping.Key.IsTouch() || Mapping.Key.IsGesture());
			if (const UInputAction* const* Owner = KeyOwner.Find(Mapping.Key))
			{
				TestTrue(FString::Printf(TEXT("%s: %s drives only one action (%s and %s)"), *Context->GetName(), *Mapping.Key.ToString(), *GetNameSafe(*Owner), *GetNameSafe(Mapping.Action)), *Owner == Mapping.Action);
			}
			KeyOwner.Add(Mapping.Key, Mapping.Action);
		}
		for (const UInputAction* Action : ByPad)
		{
			// The right stick's Look is a rate; the mouse drives its own LookMouse (a distance).
			const UInputAction* Partner = Action == Input->Look ? Input->LookMouse.Get() : Action;
			TestTrue(FString::Printf(TEXT("%s: %s has a keyboard or mouse key"), *Context->GetName(), *GetNameSafe(Action)), ByKeyboard.Contains(Partner));
		}
	}
	Gamepad.Sort();
	TArray<FString> Expected = ExpectedGamepad;
	Expected.Sort();
	TestEqual(TEXT("gamepad mappings count unchanged"), Gamepad.Num(), Expected.Num());
	for (const FString& Line : Expected)
	{
		TestTrue(FString::Printf(TEXT("gamepad mapping kept: %s"), *Line), Gamepad.Contains(Line));
	}
	for (const FString& Line : Gamepad)
	{
		TestTrue(FString::Printf(TEXT("no new gamepad mapping: %s"), *Line), Expected.Contains(Line));
	}

	// The keys the HUD shows are the keys mapped to the control, in the mapping the control lives in.
	for (int32 C = 0; C < (int32)EGaspControl::Count; ++C)
	{
		const EGaspControl Control = (EGaspControl)C;
		const UInputMappingContext* Context = GaspKeyboard::IsSeatedControl(Control) ? Input->Helm.Get() : Input->OnFoot.Get();
		const TArray<const UInputAction*> Actions = ActionsFor(Input, Control);
		const TArray<FKey> Keys = GaspKeyboard::KeysFor(Control);
		TestTrue(FString::Printf(TEXT("control %d shows a key"), C), Keys.Num() > 0);
		for (const FKey& Key : Keys)
		{
			const bool bMapped = Context->GetMappings().ContainsByPredicate([&](const FEnhancedActionKeyMapping& M) { return M.Key == Key && Actions.Contains(M.Action); });
			TestTrue(FString::Printf(TEXT("control %d: the HUD's %s is mapped to it in %s"), C, *Key.ToString(), *Context->GetName()), bMapped);
		}
	}

	// The number keys pick pieces 1 to 9 then 10.
	TestEqual(TEXT("ten number keys"), Input->BuildPick.Num(), UGaspPlayerInput::NumberKeyCount);
	auto KeyOf = [&](const UInputAction* Action)
	{
		const FEnhancedActionKeyMapping* M = Input->OnFoot->GetMappings().FindByPredicate([Action](const FEnhancedActionKeyMapping& Mm) { return Mm.Action == Action; });
		return M ? M->Key : EKeys::Invalid;
	};
	TestTrue(TEXT("1 picks the first piece"), KeyOf(Input->BuildPick[0]) == EKeys::One);
	TestTrue(TEXT("0 picks the tenth"), KeyOf(Input->BuildPick[9]) == EKeys::Zero);
	AddInfo(FString::Printf(TEXT("%d gamepad mappings unchanged, %d keyboard and mouse mappings"), Gamepad.Num(), KeyboardMappings));
	return true;
}

// Mouse look turns with the hand: a set number of degrees per count, not inverted by default, clamped like the stick.
IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspLookMouseTest, "Gasp.Play.Input.LookMouse", GaspPlayTest::PlayTestFlags)

bool FGaspLookMouseTest::RunTest(const FString& Parameters)
{
	TestEqual(TEXT("default sensitivity 0.07 degrees a count"), GaspLook::GetMouseDegreesPerCount(), GaspLook::DefaultMouseDegreesPerCount, 1e-6f);
	TestFalse(TEXT("not inverted by default"), GaspLook::GetInvertMouseY());
	const float Sens = GaspLook::DefaultMouseDegreesPerCount;
	TestEqual(TEXT("100 counts right turns 7 degrees right"), GaspLook::ApplyMouse(FRotator::ZeroRotator, FVector2D(100.0, 0.0), Sens, false).Yaw, 7.0, 1e-4);
	TestEqual(TEXT("moving the mouse away looks up"), GaspLook::ApplyMouse(FRotator::ZeroRotator, FVector2D(0.0, 50.0), Sens, false).Pitch, 3.5, 1e-4);
	TestEqual(TEXT("inverted, it looks down"), GaspLook::ApplyMouse(FRotator::ZeroRotator, FVector2D(0.0, 50.0), Sens, true).Pitch, -3.5, 1e-4);
	// Frame-rate free: two half moves land where one whole move does.
	const FRotator Whole = GaspLook::ApplyMouse(FRotator(5.f, 10.f, 0.f), FVector2D(40.0, -30.0), Sens, false);
	const FRotator Halves = GaspLook::ApplyMouse(GaspLook::ApplyMouse(FRotator(5.f, 10.f, 0.f), FVector2D(20.0, -15.0), Sens, false), FVector2D(20.0, -15.0), Sens, false);
	TestTrue(TEXT("two half moves equal one whole move"), Whole.Equals(Halves, 1e-4));
	TestEqual(TEXT("pitch stops at the limit"), GaspLook::ApplyMouse(FRotator::ZeroRotator, FVector2D(0.0, 1e5), Sens, false).Pitch, (double)GaspLook::PitchLimit, 1e-4);
	TestEqual(TEXT("no roll"), GaspLook::ApplyMouse(FRotator(0.f, 0.f, 10.f), FVector2D(3.0, 3.0), Sens, false).Roll, 0.0);
	// A full turn takes 360 / 0.07 counts: about 16 cm of mouse at 800 counts an inch.
	AddInfo(FString::Printf(TEXT("a full turn is %.0f counts, %.1f cm at 800 dpi"), 360.0 / Sens, 360.0 / Sens / 800.0 * 2.54));
	return true;
}

// The last device used: a press on either switches; sticks and the mouse only past their thresholds; a pin wins.
IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspLastDeviceTest, "Gasp.Play.Input.LastDevice", GaspPlayTest::PlayTestFlags)

bool FGaspLastDeviceTest::RunTest(const FString& Parameters)
{
	const EGaspInputDevice SavedLast = GaspInputDevice::GetLastUsed();
	const TOptional<EGaspInputDevice> SavedPin = GaspInputDevice::GetPinned();
	GaspInputDevice::SetPinned(TOptional<EGaspInputDevice>());
	using D = EGaspInputDevice;

	GaspInputDevice::SetLastUsed(D::Gamepad);
	GaspInputDevice::NoteKey(EKeys::E);
	TestTrue(TEXT("E switches to the keyboard"), GaspInputDevice::Get() == D::KeyboardMouse);
	GaspInputDevice::NoteKey(EKeys::Gamepad_LeftX, 0.1f);
	TestTrue(TEXT("a stick resting at 0.1 doesn't switch"), GaspInputDevice::Get() == D::KeyboardMouse);
	GaspInputDevice::NoteKey(EKeys::Gamepad_LeftX, -0.6f);
	TestTrue(TEXT("a stick pushed to 0.6 switches to the gamepad"), GaspInputDevice::Get() == D::Gamepad);
	GaspInputDevice::NoteMouseMove(FVector2D(1.0, 1.0));
	TestTrue(TEXT("a 1 px mouse jitter doesn't switch"), GaspInputDevice::Get() == D::Gamepad);
	GaspInputDevice::NoteMouseMove(FVector2D(10.0, 0.0));
	TestTrue(TEXT("a 10 px mouse move switches to the keyboard and mouse"), GaspInputDevice::Get() == D::KeyboardMouse);
	GaspInputDevice::NoteKey(EKeys::Gamepad_FaceButton_Left);
	TestTrue(TEXT("X switches to the gamepad"), GaspInputDevice::Get() == D::Gamepad);
	GaspInputDevice::NoteKey(EKeys::LeftMouseButton);
	TestTrue(TEXT("a left click switches to the keyboard and mouse"), GaspInputDevice::Get() == D::KeyboardMouse);
	GaspInputDevice::NoteKey(EKeys::Gamepad_RightTriggerAxis, 1.f);
	TestTrue(TEXT("a trigger pulled all the way switches to the gamepad"), GaspInputDevice::Get() == D::Gamepad);

	GaspInputDevice::SetPinned(D::Gamepad);
	GaspInputDevice::NoteKey(EKeys::E);
	TestTrue(TEXT("pinned to the gamepad, E doesn't switch what's shown"), GaspInputDevice::Get() == D::Gamepad);
	GaspInputDevice::SetPinned(TOptional<EGaspInputDevice>());
	TestTrue(TEXT("unpinned, it shows the last device used (the keyboard)"), GaspInputDevice::Get() == D::KeyboardMouse);

	TestEqual(TEXT("keycap names"), GaspInputDevice::KeyCapLabel(EKeys::SpaceBar) + TEXT(",") + GaspInputDevice::KeyCapLabel(EKeys::E) + TEXT(",") + GaspInputDevice::KeyCapLabel(EKeys::Tab)
		+ TEXT(",") + GaspInputDevice::KeyCapLabel(EKeys::One) + TEXT(",") + GaspInputDevice::KeyCapLabel(EKeys::F1), FString(TEXT("Space,E,Tab,1,F1")));

	GaspInputDevice::SetLastUsed(SavedLast);
	GaspInputDevice::SetPinned(SavedPin);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspLookStickTest, "Gasp.Play.Input.LookStick", GaspPlayTest::PlayTestFlags)

bool FGaspLookStickTest::RunTest(const FString& Parameters)
{
	// One second of full right stick turns the full yaw rate.
	FRotator View = FRotator::ZeroRotator;
	for (int32 Frame = 0; Frame < 60; ++Frame)
	{
		View = GaspLook::ApplyStick(View, FVector2D(1.f, 0.f), GaspPlayTest::FrameSeconds);
	}
	TestTrue(TEXT("full stick turns YawRate in a second"), FMath::IsNearlyEqual(View.Yaw, (double)GaspLook::YawRate, 0.5));

	// Half stick turns less than half as fast (the curve gives fine aim).
	const FRotator Half = GaspLook::ApplyStick(FRotator::ZeroRotator, FVector2D(0.5f, 0.f), 1.f);
	TestTrue(TEXT("half stick turns under half rate"), Half.Yaw > 0.0 && Half.Yaw < GaspLook::YawRate * 0.5);

	// Looking up stops at the limit.
	View = FRotator::ZeroRotator;
	for (int32 Frame = 0; Frame < 600; ++Frame)
	{
		View = GaspLook::ApplyStick(View, FVector2D(0.f, 1.f), GaspPlayTest::FrameSeconds);
	}
	TestTrue(TEXT("pitch stops at the limit"), FMath::IsNearlyEqual(View.Pitch, (double)GaspLook::PitchLimit, 0.01));
	TestEqual(TEXT("no roll from the stick"), View.Roll, 0.0);

	TestTrue(TEXT("no stick, no turn"), GaspLook::ApplyStick(FRotator(10.f, 20.f, 0.f), FVector2D::ZeroVector, GaspPlayTest::FrameSeconds).Equals(FRotator(10.f, 20.f, 0.f)));
	return true;
}

#endif // WITH_DEV_AUTOMATION_TESTS
