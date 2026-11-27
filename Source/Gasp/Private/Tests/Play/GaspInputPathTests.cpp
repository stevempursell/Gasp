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

#include "EngineUtils.h"
#include "GameFramework/PlayerController.h"
#include "InputCoreTypes.h"
#include "InputKeyEventArgs.h"
#include "Misc/AutomationTest.h"

#include "Play/Helm/GaspHelm.h"
#include "Play/Helm/GaspHelmComponent.h"
#include "Play/Player/GaspPlayerCharacter.h"
#include "Play/Player/GaspPlayerInput.h"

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

#endif // WITH_DEV_AUTOMATION_TESTS && WITH_EDITOR
