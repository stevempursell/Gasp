// Tests that drive the real input path (backlog F17): play-in-editor on L_Deck, input fed to the player controller as
// the viewport feeds it, through Enhanced Input's mappings and every modifier it adds, to the control rotation and the
// player's held state.
//
// - Gasp.Play.Input.MousePath: 1,000 counts of mouse to the right turn the view 70 degrees (0.07 a count) on foot and
//   at the helm, and 500 counts away from you look 35 degrees up on foot. F16's test only checked the constant; the
//   F15 playtest measured 0.0049 degrees a count, because Enhanced Input also applied the project's old axis setting
//   (Sensitivity 0.07 for Mouse2D in DefaultInput.ini) as a hidden scale on every mouse mapping.
// - Gasp.Play.Input.ControlsKeys: Tab, F1 and the gamepad's View button each hold the controls card on foot and at the
//   helm, and letting go hides it.
// - Gasp.Play.Input.EngineControls (F19): the engine's throttle and swing keys and stick at the helm, and the rig
//   moving the way the engine pushes.

#include "Camera/CameraComponent.h"
#include "EngineUtils.h"
#include "GameFramework/PlayerController.h"
#include "HAL/IConsoleManager.h"
#include "InputCoreTypes.h"
#include "InputKeyEventArgs.h"
#include "Misc/AutomationTest.h"

#include "Play/Build/GaspBuildPieces.h"
#include "Play/Build/GaspBuildToolComponent.h"
#include "Play/Helm/GaspHelm.h"
#include "Play/Helm/GaspHelmComponent.h"
#include "Play/Player/GaspPlayerCharacter.h"
#include "Play/Player/GaspPlayerInput.h"
#include "Play/Rig/GaspRig.h"
#include "Play/Rig/GaspRigSimComponent.h"
#include "Play/UI/GaspHudLayout.h"
#include "Sim/GaspRigSim.h"

#if WITH_EDITOR
#include "Tests/AutomationCommon.h"
#include "Tests/AutomationEditorCommon.h"
#endif

#if WITH_DEV_AUTOMATION_TESTS && WITH_EDITOR

namespace GaspInputPathTest
{
	constexpr EAutomationTestFlags PathFlags = EAutomationTestFlags::EditorContext | EAutomationTestFlags::EngineFilter;

	UWorld* FindPlayWorld()
	{
		for (const FWorldContext& Context : GEngine->GetWorldContexts())
		{
			if (Context.WorldType == EWorldType::PIE && Context.World() && Context.World()->HasBegunPlay())
			{
				return Context.World();
			}
		}
		return nullptr;
	}

	APlayerController* FindController()
	{
		UWorld* World = FindPlayWorld();
		return World ? World->GetFirstPlayerController() : nullptr;
	}

	AGaspPlayerCharacter* FindPlayer()
	{
		APlayerController* Controller = FindController();
		return Controller ? Cast<AGaspPlayerCharacter>(Controller->GetPawn()) : nullptr;
	}

	/** A mouse move as the viewport sends it: one axis event of so many counts. */
	void SendMouse(APlayerController& Controller, const FKey& Axis, float Counts)
	{
		Controller.InputKey(FInputKeyEventArgs::CreateSimulated(Axis, IE_Axis, Counts, 1));
	}

	void SendKey(APlayerController& Controller, const FKey& Key, EInputEvent Event)
	{
		Controller.InputKey(FInputKeyEventArgs::CreateSimulated(Key, Event, Event == IE_Released ? 0.f : 1.f));
	}

	/** What a mouse move did to the view. */
	struct FTurn
	{
		FRotator Before = FRotator::ZeroRotator;
		FRotator After = FRotator::ZeroRotator;
		double Yaw() const { return FRotator::NormalizeAxis(After.Yaw - Before.Yaw); }
		double Pitch() const { return FRotator::NormalizeAxis(After.Pitch) - FRotator::NormalizeAxis(Before.Pitch); }
	};

	/** Shared between the test's latent steps. */
	struct FState
	{
		double Deadline = 0.0;
		int32 Frames = 0;
		FTurn Turn;
	};
}

namespace GaspInputPathTest
{
	/** Adds latent steps that wait until Done() is true, for up to two minutes. */
	void AddWait(FAutomationTestBase& Test, TSharedRef<FState> State, const TCHAR* What, TFunction<bool()> Done)
	{
		ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([State]() { State->Deadline = FPlatformTime::Seconds() + 120.0; return true; }));
		ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([&Test, State, What = FString(What), Done]()
		{
			if (Done())
			{
				return true;
			}
			if (FPlatformTime::Seconds() > State->Deadline)
			{
				Test.AddError(FString::Printf(TEXT("timed out waiting: %s"), *What));
				return true;
			}
			return false;
		}));
	}

	/** Adds latent steps that let the world run a few frames. */
	void AddFrames(TSharedRef<FState> State, int32 Count)
	{
		ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([State]() { State->Frames = 0; return true; }));
		ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([State, Count]() { return ++State->Frames > Count; }));
	}

	/** Adds latent steps that move the mouse (counts right, counts away from you) and record the turn it made. */
	void AddMouseMove(FAutomationTestBase& Test, TSharedRef<FState> State, float Right, float Away)
	{
		ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([&Test, State, Right, Away]()
		{
			APlayerController* Controller = FindController();
			if (!Controller)
			{
				Test.AddError(TEXT("no player controller"));
				return true;
			}
			State->Turn.Before = Controller->GetControlRotation();
			if (Right != 0.f)
			{
				SendMouse(*Controller, EKeys::MouseX, Right);
			}
			if (Away != 0.f)
			{
				SendMouse(*Controller, EKeys::MouseY, Away);
			}
			return true;
		}));
		AddFrames(State, 3);
		ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([State]()
		{
			if (APlayerController* Controller = FindController())
			{
				State->Turn.After = Controller->GetControlRotation();
			}
			return true;
		}));
	}

	/** Adds latent steps that start play on L_Deck and wait for the player to stand on the rig. */
	void AddStartPlay(FAutomationTestBase& Test, TSharedRef<FState> State)
	{
		ADD_LATENT_AUTOMATION_COMMAND(FEditorLoadMap(TEXT("/Game/Maps/L_Deck")));
		ADD_LATENT_AUTOMATION_COMMAND(FStartPIECommand(false));
		AddWait(Test, State, TEXT("the player to be in the world"), []() { return FindPlayer() != nullptr; });
		// Let the mapping contexts settle (Enhanced Input rebuilds its mappings on the next tick).
		AddFrames(State, 10);
	}

	/** Adds latent steps that sit the player at the rig's helm. */
	void AddSit(FAutomationTestBase& Test, TSharedRef<FState> State)
	{
		ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([&Test]()
		{
			AGaspPlayerCharacter* Player = FindPlayer();
			UWorld* World = FindPlayWorld();
			AGaspHelm* Helm = nullptr;
			for (TActorIterator<AGaspHelm> It(World); World && It; ++It)
			{
				Helm = *It;
				break;
			}
			Test.TestTrue(TEXT("sat at the helm"), Player && Helm && Player->GetHelm() && Player->GetHelm()->Sit(Helm));
			return true;
		}));
		AddFrames(State, 10);
	}
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspInputMousePathTest, "Gasp.Play.Input.MousePath", GaspInputPathTest::PathFlags)

bool FGaspInputMousePathTest::RunTest(const FString& Parameters)
{
	using namespace GaspInputPathTest;
	TSharedRef<FState> State = MakeShared<FState>();
	const double PerCount = GaspLook::DefaultMouseDegreesPerCount;

	AddStartPlay(*this, State);
	ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this]()
	{
		TestEqual(TEXT("mouse sensitivity is at its default"), GaspLook::GetMouseDegreesPerCount(), GaspLook::DefaultMouseDegreesPerCount, 1e-6f);
		return true;
	}));

	// On foot: right, then away from you.
	AddMouseMove(*this, State, 1000.f, 0.f);
	ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, State, PerCount]()
	{
		const double Yaw = State->Turn.Yaw();
		TestEqual(TEXT("on foot, 1,000 counts right turn the view 70 degrees right"), Yaw, 1000.0 * PerCount, 0.5);
		AddInfo(FString::Printf(TEXT("on foot: 1,000 counts turned %.3f degrees, %.5f a count; a full turn is %.0f counts, %.1f cm at 800 dpi"),
			Yaw, Yaw / 1000.0, 360.0 / FMath::Max(1e-9, Yaw / 1000.0), 360.0 / FMath::Max(1e-9, Yaw / 1000.0) / 800.0 * 2.54));
		return true;
	}));
	AddMouseMove(*this, State, 0.f, 500.f);
	ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, State, PerCount]()
	{
		TestEqual(TEXT("on foot, 500 counts away from you look 35 degrees up"), State->Turn.Pitch(), 500.0 * PerCount, 0.5);
		TestEqual(TEXT("and don't turn the view sideways"), State->Turn.Yaw(), 0.0, 0.5);
		return true;
	}));

	// Seated: the helm's own mapping holds the same mouse look.
	AddSit(*this, State);
	AddMouseMove(*this, State, -1000.f, 0.f);
	ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, State, PerCount]()
	{
		TestEqual(TEXT("at the helm, 1,000 counts left turn the view 70 degrees left"), State->Turn.Yaw(), -1000.0 * PerCount, 0.5);
		AddInfo(FString::Printf(TEXT("at the helm: 1,000 counts left turned %.3f degrees"), State->Turn.Yaw()));
		return true;
	}));
	ADD_LATENT_AUTOMATION_COMMAND(FEndPlayMapCommand());
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspInputControlsKeysTest, "Gasp.Play.Input.ControlsKeys", GaspInputPathTest::PathFlags)

bool FGaspInputControlsKeysTest::RunTest(const FString& Parameters)
{
	using namespace GaspInputPathTest;
	TSharedRef<FState> State = MakeShared<FState>();
	AddStartPlay(*this, State);

	auto AddHoldCheck = [this, State](const FKey& Key, const FString& Where)
	{
		ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([Key]()
		{
			if (APlayerController* Controller = FindController())
			{
				SendKey(*Controller, Key, IE_Pressed);
			}
			return true;
		}));
		AddFrames(State, 3);
		ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, Key, Where]()
		{
			const AGaspPlayerCharacter* Player = FindPlayer();
			TestTrue(FString::Printf(TEXT("%s: holding %s shows the controls"), *Where, *Key.ToString()), Player && Player->IsShowControlsHeld());
			if (APlayerController* Controller = FindController())
			{
				SendKey(*Controller, Key, IE_Released);
			}
			return true;
		}));
		AddFrames(State, 3);
		ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, Key, Where]()
		{
			const AGaspPlayerCharacter* Player = FindPlayer();
			TestTrue(FString::Printf(TEXT("%s: letting go of %s hides them"), *Where, *Key.ToString()), Player && !Player->IsShowControlsHeld());
			return true;
		}));
	};

	for (const FKey& Key : { EKeys::Tab, EKeys::F1, EKeys::Gamepad_Special_Left })
	{
		AddHoldCheck(Key, TEXT("on foot"));
	}
	AddSit(*this, State);
	for (const FKey& Key : { EKeys::Tab, EKeys::F1, EKeys::Gamepad_Special_Left })
	{
		AddHoldCheck(Key, TEXT("at the helm"));
	}
	ADD_LATENT_AUTOMATION_COMMAND(FEndPlayMapCommand());
	return true;
}

// --- F18: the gamepad, axis by axis ----------------------------------------------------------------------------------
//
// Gasp.Play.Input.GamepadPath: each stick held as the engine's gamepad layer sends it (Gamepad_LeftX/LeftY and
// Gamepad_RightX/RightY axis events every frame, up and right positive, as Unreal 5.8's GameInput gamepad processor
// reports them), through the mappings and their dead zones:
// - on foot: right stick right turns right, right stick up looks up (down with gasp.Input.InvertGamepadY 1); left stick
//   up walks the way the view faces, left stick right walks to the right;
// - the build wheel: the right stick pointed up, right, down and left lights the slice drawn at the top, right, bottom
//   and left of the screen, and letting go of Y takes that piece;
// - at the helm: right stick right turns the outside camera's view right, right stick up looks up, and the view stays
//   inside the orbit's pitch limits so pushing back answers at once; left stick up raises the hold target.

namespace GaspInputPathTest
{
	struct FStickRun
	{
		FRotator ControlBefore = FRotator::ZeroRotator;
		FRotator ControlAfter = FRotator::ZeroRotator;
		FRotator CameraBefore = FRotator::ZeroRotator;
		FRotator CameraAfter = FRotator::ZeroRotator;
		/** The walk input the character took on the last held frame (world, unit-free). */
		FVector Walk = FVector::ZeroVector;
		/** The helm's hold-target input on the last held frame. */
		float Target = 0.f;
		/** The wheel's lit slice on the last held frame. */
		int32 Lit = INDEX_NONE;
		int32 Frame = 0;
		double ControlYaw() const { return FRotator::NormalizeAxis(ControlAfter.Yaw - ControlBefore.Yaw); }
		double ControlPitch() const { return FRotator::NormalizeAxis(ControlAfter.Pitch) - FRotator::NormalizeAxis(ControlBefore.Pitch); }
		double CameraYaw() const { return FRotator::NormalizeAxis(CameraAfter.Yaw - CameraBefore.Yaw); }
		double CameraPitch() const { return FRotator::NormalizeAxis(CameraAfter.Pitch) - FRotator::NormalizeAxis(CameraBefore.Pitch); }
	};

	FRotator RigCameraRotation()
	{
		const AGaspPlayerCharacter* Player = FindPlayer();
		const UGaspHelmComponent* Helm = Player ? Player->GetHelm() : nullptr;
		return Helm && Helm->GetRigCamera() ? Helm->GetRigCamera()->GetComponentRotation() : FRotator::ZeroRotator;
	}

	void SendStick(APlayerController& Controller, bool bRight, const FVector2D& Value)
	{
		Controller.InputKey(FInputKeyEventArgs::CreateSimulated(bRight ? EKeys::Gamepad_RightX : EKeys::Gamepad_LeftX, IE_Axis, (float)Value.X, 1));
		Controller.InputKey(FInputKeyEventArgs::CreateSimulated(bRight ? EKeys::Gamepad_RightY : EKeys::Gamepad_LeftY, IE_Axis, (float)Value.Y, 1));
	}

	/** Adds latent steps that hold a stick for some frames, recording what it did, then let it go. */
	void AddStickHold(TSharedRef<FStickRun> Run, bool bRight, FVector2D Value, int32 Frames)
	{
		ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([Run]()
		{
			*Run = FStickRun();
			if (APlayerController* Controller = FindController())
			{
				Run->ControlBefore = Controller->GetControlRotation();
			}
			Run->CameraBefore = RigCameraRotation();
			return true;
		}));
		ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([Run, bRight, Value, Frames]()
		{
			APlayerController* Controller = FindController();
			AGaspPlayerCharacter* Player = FindPlayer();
			if (!Controller || !Player)
			{
				return true;
			}
			if (Run->Frame >= 2)
			{
				// What the last frame's input did (the character takes its walk input during the world's tick).
				Run->Walk = Player->GetLastMovementInputVector();
				Run->Target = Player->GetHelm() ? Player->GetHelm()->GetTargetInput() : 0.f;
				Run->Lit = Player->GetBuildTool() ? Player->GetBuildTool()->GetWheelHighlight() : INDEX_NONE;
				Run->ControlAfter = Controller->GetControlRotation();
				Run->CameraAfter = RigCameraRotation();
			}
			if (Run->Frame >= Frames)
			{
				SendStick(*Controller, bRight, FVector2D::ZeroVector);
				return true;
			}
			SendStick(*Controller, bRight, Value);
			++Run->Frame;
			return false;
		}));
	}

	void AddSetView(const FRotator& View)
	{
		ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([View]()
		{
			if (APlayerController* Controller = FindController())
			{
				Controller->SetControlRotation(View);
			}
			return true;
		}));
	}

	void AddKey(TSharedRef<FState> State, const FKey& Key, EInputEvent Event)
	{
		ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([Key, Event]()
		{
			if (APlayerController* Controller = FindController())
			{
				SendKey(*Controller, Key, Event);
			}
			return true;
		}));
		AddFrames(State, 3);
	}

	void SetInvertGamepadY(bool bInvert)
	{
		if (IConsoleVariable* Var = IConsoleManager::Get().FindConsoleVariable(TEXT("gasp.Input.InvertGamepadY")))
		{
			Var->Set(bInvert ? 1 : 0, ECVF_SetByConsole);
		}
	}
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspInputGamepadPathTest, "Gasp.Play.Input.GamepadPath", GaspInputPathTest::PathFlags)

bool FGaspInputGamepadPathTest::RunTest(const FString& Parameters)
{
	using namespace GaspInputPathTest;
	TSharedRef<FState> State = MakeShared<FState>();
	TSharedRef<FStickRun> Run = MakeShared<FStickRun>();
	constexpr int32 HoldFrames = 12;
	// Degrees a held stick must turn the view at least, and the most it may turn the other axis.
	constexpr double MinTurn = 1.0;
	constexpr double Cross = 0.25;

	AddStartPlay(*this, State);
	ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this]()
	{
		TestFalse(TEXT("gamepad look is not inverted by default"), GaspLook::GetInvertGamepadY());
		return true;
	}));

	// On foot, right stick.
	AddSetView(FRotator(0.f, 30.f, 0.f));
	AddStickHold(Run, true, FVector2D(1.0, 0.0), HoldFrames);
	ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, Run]()
	{
		AddInfo(FString::Printf(TEXT("on foot, right stick right: yaw %+.2f, pitch %+.2f"), Run->ControlYaw(), Run->ControlPitch()));
		TestTrue(TEXT("on foot, right stick right turns the view right"), Run->ControlYaw() > MinTurn);
		TestTrue(TEXT("and doesn't tip it up or down"), FMath::Abs(Run->ControlPitch()) < Cross);
		return true;
	}));
	AddSetView(FRotator(0.f, 30.f, 0.f));
	AddStickHold(Run, true, FVector2D(0.0, 1.0), HoldFrames);
	ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, Run]()
	{
		AddInfo(FString::Printf(TEXT("on foot, right stick up: pitch %+.2f, yaw %+.2f"), Run->ControlPitch(), Run->ControlYaw()));
		TestTrue(TEXT("on foot, right stick up looks up"), Run->ControlPitch() > MinTurn);
		TestTrue(TEXT("and doesn't turn it sideways"), FMath::Abs(Run->ControlYaw()) < Cross);
		SetInvertGamepadY(true);
		return true;
	}));
	AddSetView(FRotator(0.f, 30.f, 0.f));
	AddStickHold(Run, true, FVector2D(0.0, 1.0), HoldFrames);
	ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, Run]()
	{
		AddInfo(FString::Printf(TEXT("on foot, right stick up, inverted: pitch %+.2f"), Run->ControlPitch()));
		TestTrue(TEXT("with gasp.Input.InvertGamepadY 1, right stick up looks down"), Run->ControlPitch() < -MinTurn);
		SetInvertGamepadY(false);
		return true;
	}));

	// On foot, left stick: the walk input against the view's own forward and right.
	AddSetView(FRotator(0.f, 30.f, 0.f));
	AddStickHold(Run, false, FVector2D(0.0, 1.0), HoldFrames);
	ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, Run]()
	{
		const FVector Forward = FRotator(0.f, 30.f, 0.f).Vector();
		const FVector Dir = Run->Walk.GetSafeNormal();
		AddInfo(FString::Printf(TEXT("on foot, left stick up: walk input %s"), *Run->Walk.ToCompactString()));
		TestTrue(TEXT("on foot, left stick up walks the way the view faces"), FVector::DotProduct(Dir, Forward) > 0.99);
		return true;
	}));
	AddStickHold(Run, false, FVector2D(1.0, 0.0), HoldFrames);
	ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, Run]()
	{
		const FVector Right = FRotationMatrix(FRotator(0.f, 30.f, 0.f)).GetUnitAxis(EAxis::Y);
		AddInfo(FString::Printf(TEXT("on foot, left stick right: walk input %s"), *Run->Walk.ToCompactString()));
		TestTrue(TEXT("on foot, left stick right walks to the right"), FVector::DotProduct(Run->Walk.GetSafeNormal(), Right) > 0.99);
		return true;
	}));

	// The build wheel: Y held, the right stick points, the slice drawn there lights, letting go of Y takes it.
	struct FWheelCase { const TCHAR* Name; FVector2D Stick; };
	static const FWheelCase WheelCases[] = {
		{ TEXT("up"), FVector2D(0.0, 1.0) }, { TEXT("right"), FVector2D(1.0, 0.0) },
		{ TEXT("down"), FVector2D(0.0, -1.0) }, { TEXT("left"), FVector2D(-1.0, 0.0) } };
	for (const FWheelCase& Case : WheelCases)
	{
		AddKey(State, EKeys::Gamepad_FaceButton_Top, IE_Pressed);
		AddStickHold(Run, true, Case.Stick, HoldFrames);
		ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, Run, Case]()
		{
			const int32 N = GaspBuild::GetPieces().Num();
			const int32 Expected = GaspBuild::WheelSliceForStick(Case.Stick, N);
			TestEqual(FString::Printf(TEXT("wheel, stick %s lights slice %d"), Case.Name, Expected), Run->Lit, Expected);
			TestTrue(FString::Printf(TEXT("wheel, stick %s: the view doesn't move while the wheel is open"), Case.Name),
				FMath::Abs(Run->ControlYaw()) < Cross && FMath::Abs(Run->ControlPitch()) < Cross);
			// Where the HUD draws the lit slice: the way the stick points, from the screen's centre.
			FGaspHudView View;
			View.Mode = EGaspHudMode::Wheel;
			View.WheelLit = Run->Lit;
			const FGaspHudFrame Frame = GaspHudLayout::Build(View);
			const FGaspHudPlate* Chip = Frame.FindPlate(FString::Printf(TEXT("wheel.chip%d"), Run->Lit));
			TestNotNull(TEXT("the lit chip is drawn"), Chip);
			if (Chip)
			{
				const FVector2f Off = Chip->Rect.GetCenter() - Frame.Screen * 0.5f;
				// Screen y grows downward; the stick's grows upward.
				const FVector2D Drawn = FVector2D(Off.X, -Off.Y).GetSafeNormal();
				AddInfo(FString::Printf(TEXT("wheel, stick %s: slice %d drawn at (%+.0f, %+.0f) from the centre"), Case.Name, Run->Lit, Off.X, Off.Y));
				TestTrue(FString::Printf(TEXT("wheel, stick %s: the lit slice is drawn %s of the centre"), Case.Name, Case.Name),
					FVector2D::DotProduct(Drawn, Case.Stick) > 0.9);
			}
			return true;
		}));
		AddKey(State, EKeys::Gamepad_FaceButton_Top, IE_Released);
		ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, Run, Case]()
		{
			const AGaspPlayerCharacter* Player = FindPlayer();
			const UGaspBuildToolComponent* Tool = Player ? Player->GetBuildTool() : nullptr;
			TestTrue(FString::Printf(TEXT("wheel, stick %s: letting go of Y takes the lit piece"), Case.Name), Tool && !Tool->IsWheelOpen() && Tool->GetSelectedIndex() == Run->Lit);
			return true;
		}));
		AddKey(State, EKeys::Gamepad_DPad_Down, IE_Pressed);
		AddKey(State, EKeys::Gamepad_DPad_Down, IE_Released);
	}

	// At the helm: the outside camera.
	AddSit(*this, State);
	AddStickHold(Run, true, FVector2D(1.0, 0.0), HoldFrames);
	ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, Run]()
	{
		AddInfo(FString::Printf(TEXT("helm, right stick right: view yaw %+.2f, camera yaw %+.2f, camera pitch %+.2f"), Run->ControlYaw(), Run->CameraYaw(), Run->CameraPitch()));
		TestTrue(TEXT("at the helm, right stick right swings the camera's view right"), Run->CameraYaw() > MinTurn);
		TestTrue(TEXT("and doesn't tip it"), FMath::Abs(Run->CameraPitch()) < Cross);
		return true;
	}));
	AddStickHold(Run, true, FVector2D(0.0, 1.0), HoldFrames);
	ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, Run]()
	{
		AddInfo(FString::Printf(TEXT("helm, right stick up: camera pitch %+.2f"), Run->CameraPitch()));
		TestTrue(TEXT("at the helm, right stick up looks up"), Run->CameraPitch() > MinTurn);
		return true;
	}));
	// Up well past the orbit's top: the view stays at the limit, so the first push down moves the camera at once.
	AddStickHold(Run, true, FVector2D(0.0, 1.0), 120);
	ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, Run]()
	{
		TestTrue(TEXT("at the helm the view stops at the orbit's top"), Run->ControlAfter.Pitch <= GaspHelmTuning::OrbitPitchMax + 0.01);
		return true;
	}));
	AddStickHold(Run, true, FVector2D(0.0, -1.0), 4);
	ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, Run]()
	{
		AddInfo(FString::Printf(TEXT("helm, right stick down from the top: camera pitch %+.2f"), Run->CameraPitch()));
		TestTrue(TEXT("at the helm, right stick down from the top looks down at once"), Run->CameraPitch() < -0.1);
		return true;
	}));
	AddStickHold(Run, false, FVector2D(0.0, 1.0), HoldFrames);
	ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, Run]()
	{
		AddInfo(FString::Printf(TEXT("helm, left stick up: hold target input %+.2f"), Run->Target));
		TestTrue(TEXT("at the helm, left stick up raises the hold target"), Run->Target > 0.5f);
		return true;
	}));
	ADD_LATENT_AUTOMATION_COMMAND(FEndPlayMapCommand());
	return true;
}

// --- F19: the engine at the helm, through the real input path ------------------------------------------------------
//
// Gasp.Play.Input.EngineControls: on L_Deck in play, with the engine demo built on the rig and the player at the helm,
// L3 and T step the throttle up a quarter and G steps it down; L3 at full goes back to off; D (held) and the left stick
// pushed right swing the engine to starboard, A and the stick pushed left to port, and the stick's left and right leave
// the hold target alone. Then at full throttle, pushing to starboard, the rig moves that way in the world.

namespace GaspInputPathTest
{
	Gasp::Sim::FRigSim* EngineSim()
	{
		UWorld* World = FindPlayWorld();
		for (TActorIterator<AGaspRig> It(World); World && It; ++It)
		{
			if (UGaspRigSimComponent* RigSim = It->GetRigSim())
			{
				return &RigSim->GetSim();
			}
		}
		return nullptr;
	}

	AGaspRig* EngineRig()
	{
		UWorld* World = FindPlayWorld();
		for (TActorIterator<AGaspRig> It(World); World && It; ++It)
		{
			return *It;
		}
		return nullptr;
	}

	double EngineThrottle()
	{
		const Gasp::Sim::FRigSim* Sim = EngineSim();
		return Sim ? Sim->GetEngine().GetThrottle() : -1.0;
	}

	double EngineHeading()
	{
		const Gasp::Sim::FRigSim* Sim = EngineSim();
		return Sim ? Sim->GetEngine().GetHeading() : 0.0;
	}
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspInputEngineControlsTest, "Gasp.Play.Input.EngineControls", GaspInputPathTest::PathFlags)

bool FGaspInputEngineControlsTest::RunTest(const FString& Parameters)
{
	using namespace GaspInputPathTest;
	TSharedRef<FState> State = MakeShared<FState>();
	TSharedRef<FStickRun> Run = MakeShared<FStickRun>();
	struct FEngineRun { double Heading = 0.0; FVector RigStart = FVector::ZeroVector; FVector Right = FVector::ZeroVector; double Started = 0.0; };
	TSharedRef<FEngineRun> Engine = MakeShared<FEngineRun>();
	AddStartPlay(*this, State);
	ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this]()
	{
		AGaspRig* Rig = EngineRig();
		UGaspRigSimComponent* RigSim = Rig ? Rig->GetRigSim() : nullptr;
		TestEqual(TEXT("the engine demo places its four pieces"), RigSim ? RigSim->BuildEngineDemo() : 0, 4);
		TestTrue(TEXT("the rig has an engine"), EngineSim() && EngineSim()->HasEngine());
		return true;
	}));
	AddSit(*this, State);

	auto AddPress = [this, State](const FKey& Key, double Expected, const TCHAR* What)
	{
		AddKey(State, Key, IE_Pressed);
		AddKey(State, Key, IE_Released);
		ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, Expected, What = FString(What)]()
		{
			TestEqual(What, EngineThrottle(), Expected, 1.0e-9);
			return true;
		}));
	};
	AddPress(EKeys::Gamepad_LeftThumbstick, 0.25, TEXT("L3 steps the throttle up to 25%"));
	AddPress(EKeys::T, 0.5, TEXT("T steps it up to 50%"));
	AddPress(EKeys::G, 0.25, TEXT("G steps it down to 25%"));
	AddPress(EKeys::Gamepad_LeftThumbstick, 0.5, TEXT("L3 to 50%"));
	AddPress(EKeys::Gamepad_LeftThumbstick, 0.75, TEXT("L3 to 75%"));
	AddPress(EKeys::Gamepad_LeftThumbstick, 1.0, TEXT("L3 to full"));
	AddPress(EKeys::Gamepad_LeftThumbstick, 0.0, TEXT("L3 at full goes back to off"));
	AddPress(EKeys::G, 0.0, TEXT("G at off stays off"));

	// Swinging: keys held, then the stick.
	auto AddSwing = [this, State, Engine](TFunction<void()> Hold, const TCHAR* What, double Sign)
	{
		ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([Engine]() { Engine->Heading = EngineHeading(); return true; }));
		Hold();
		ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, Engine, What = FString(What), Sign]()
		{
			const double Turned = FMath::UnwindDegrees(EngineHeading() - Engine->Heading);
			AddInfo(FString::Printf(TEXT("%s: the engine turned %+.1f degrees"), *What, Turned));
			TestTrue(What, Turned * Sign > 5.0);
			return true;
		}));
	};
	AddSwing([State]() { AddKey(State, EKeys::D, IE_Pressed); AddFrames(State, 30); AddKey(State, EKeys::D, IE_Released); }, TEXT("D swings it to starboard"), 1.0);
	AddSwing([State]() { AddKey(State, EKeys::A, IE_Pressed); AddFrames(State, 30); AddKey(State, EKeys::A, IE_Released); }, TEXT("A swings it to port"), -1.0);
	AddSwing([Run]() { AddStickHold(Run, false, FVector2D(1.0, 0.0), 30); }, TEXT("the left stick right swings it to starboard"), 1.0);
	ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, Run]()
	{
		TestTrue(TEXT("the left stick's right leaves the hold target alone"), FMath::Abs(Run->Target) < 0.01f);
		return true;
	}));
	AddSwing([Run]() { AddStickHold(Run, false, FVector2D(-1.0, 0.0), 30); }, TEXT("the left stick left swings it to port"), -1.0);
	AddFrames(State, 5);
	ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this]()
	{
		const AGaspPlayerCharacter* Player = FindPlayer();
		TestTrue(TEXT("letting go of the stick stops the swing"), Player && Player->GetHelm() && Player->GetHelm()->GetEngineTurnInput() == 0.f);
		return true;
	}));

	// Full throttle, pushing straight to starboard: the rig moves that way in the world.
	ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([Engine]()
	{
		AGaspRig* Rig = EngineRig();
		if (Gasp::Sim::FRigSim* Sim = EngineSim())
		{
			Sim->GetEngine().SetHeading(90.0);
		}
		Engine->RigStart = Rig ? Rig->GetActorLocation() : FVector::ZeroVector;
		Engine->Right = Rig ? Rig->GetDeckTransform().GetRotation().GetRightVector() : FVector::RightVector;
		Engine->Started = FPlatformTime::Seconds();
		return true;
	}));
	for (int32 Press = 0; Press < 4; ++Press)
	{
		AddKey(State, EKeys::T, IE_Pressed);
		AddKey(State, EKeys::T, IE_Released);
	}
	AddWait(*this, State, TEXT("ten seconds of thrust"), [Engine]() { return FPlatformTime::Seconds() - Engine->Started > 10.0; });
	ADD_LATENT_AUTOMATION_COMMAND(FFunctionLatentCommand([this, Engine]()
	{
		const AGaspRig* Rig = EngineRig();
		const Gasp::Sim::FRigSim* Sim = EngineSim();
		const FVector Moved = (Rig ? Rig->GetActorLocation() : Engine->RigStart) - Engine->RigStart;
		const FVector Flat(Moved.X, Moved.Y, 0.0);
		const double Sideways = FVector::DotProduct(Flat, Engine->Right) / 100.0;
		AddInfo(FString::Printf(TEXT("full throttle to starboard for 10 s: rig moved %.2f m to starboard, %.2f m along the bow; thrust %.0f N, speed %.2f m/s"),
			Sideways, FVector::DotProduct(Flat, FVector::CrossProduct(Engine->Right, FVector::UpVector)) / 100.0,
			Sim ? Sim->GetEngine().GetReadout().Thrust : 0.0, Sim ? FMath::Sqrt(FMath::Square(Sim->GetState().DriftSpeedX) + FMath::Square(Sim->GetState().DriftSpeedY)) : 0.0));
		TestEqual(TEXT("the throttle is full"), EngineThrottle(), 1.0, 1.0e-9);
		TestTrue(TEXT("the rig moved to starboard"), Sideways > 1.0);
		TestTrue(TEXT("and mostly that way"), Sideways > 5.0 * FMath::Abs(FVector::DotProduct(Flat, FVector::CrossProduct(Engine->Right, FVector::UpVector)) / 100.0));
		return true;
	}));
	ADD_LATENT_AUTOMATION_COMMAND(FEndPlayMapCommand());
	return true;
}

#endif // WITH_DEV_AUTOMATION_TESTS && WITH_EDITOR
