// Which device the player used last (backlog F16). See GaspInputDevice.h.

#include "Play/Player/GaspInputDevice.h"

#include "Framework/Application/IInputProcessor.h"
#include "Framework/Application/SlateApplication.h"
#include "HAL/IConsoleManager.h"
#include "Input/Events.h"
#include "Play/Perf/GaspDeckProfile.h"

DEFINE_LOG_CATEGORY_STATIC(LogGaspInputDevice, Log, All);

namespace GaspInputDeviceState
{
	EGaspInputDevice LastUsed = EGaspInputDevice::KeyboardMouse;
	TOptional<EGaspInputDevice> Pinned;
}

EGaspInputDevice GaspInputDevice::Get()
{
	return GaspInputDeviceState::Pinned.Get(GaspInputDeviceState::LastUsed);
}

EGaspInputDevice GaspInputDevice::DeviceForKey(const FKey& Key)
{
	return Key.IsGamepadKey() ? EGaspInputDevice::Gamepad : EGaspInputDevice::KeyboardMouse;
}

void GaspInputDevice::NoteKey(const FKey& Key, float Magnitude)
{
	if (!Key.IsValid() || Key.IsTouch() || Key.IsGesture())
	{
		return;
	}
	if (Key.IsAnalog() && FMath::Abs(Magnitude) < StickThreshold)
	{
		return;
	}
	SetLastUsed(DeviceForKey(Key));
}

void GaspInputDevice::NoteMouseMove(const FVector2D& Delta)
{
	if (Delta.Size() >= MouseThreshold)
	{
		SetLastUsed(EGaspInputDevice::KeyboardMouse);
	}
}

void GaspInputDevice::SetPinned(TOptional<EGaspInputDevice> Device)
{
	GaspInputDeviceState::Pinned = Device;
}

TOptional<EGaspInputDevice> GaspInputDevice::GetPinned()
{
	return GaspInputDeviceState::Pinned;
}

void GaspInputDevice::SetLastUsed(EGaspInputDevice Device)
{
	if (GaspInputDeviceState::LastUsed != Device)
	{
		GaspInputDeviceState::LastUsed = Device;
		UE_LOG(LogGaspInputDevice, Verbose, TEXT("Input device: %s"), Name(Device));
	}
}

EGaspInputDevice GaspInputDevice::GetLastUsed()
{
	return GaspInputDeviceState::LastUsed;
}

EGaspInputDevice GaspInputDevice::StartingDevice()
{
	return GaspDeck::Choose(GaspDeck::ReadDetectInput()).Profile == EGaspGraphicsProfile::Deck ? EGaspInputDevice::Gamepad : EGaspInputDevice::KeyboardMouse;
}

FString GaspInputDevice::KeyCapLabel(const FKey& Key)
{
	if (Key == EKeys::SpaceBar) { return TEXT("Space"); }
	if (Key == EKeys::LeftControl || Key == EKeys::RightControl) { return TEXT("Ctrl"); }
	if (Key == EKeys::LeftShift || Key == EKeys::RightShift) { return TEXT("Shift"); }
	if (Key == EKeys::Enter) { return TEXT("Enter"); }
	if (Key == EKeys::Tab) { return TEXT("Tab"); }
	return Key.GetDisplayName(false).ToString();
}

const TCHAR* GaspInputDevice::Name(EGaspInputDevice Device)
{
	return Device == EGaspInputDevice::Gamepad ? TEXT("gamepad") : TEXT("keyboard and mouse");
}

// --- The preprocessor ------------------------------------------------------------------------------------------------

class FGaspInputDeviceProcessor : public IInputProcessor
{
public:
	virtual void Tick(const float DeltaTime, FSlateApplication& SlateApp, TSharedRef<ICursor> Cursor) override {}

	virtual bool HandleKeyDownEvent(FSlateApplication& SlateApp, const FKeyEvent& InKeyEvent) override
	{
		GaspInputDevice::NoteKey(InKeyEvent.GetKey());
		return false;
	}

	virtual bool HandleAnalogInputEvent(FSlateApplication& SlateApp, const FAnalogInputEvent& InAnalogInputEvent) override
	{
		GaspInputDevice::NoteKey(InAnalogInputEvent.GetKey(), InAnalogInputEvent.GetAnalogValue());
		return false;
	}

	virtual bool HandleMouseMoveEvent(FSlateApplication& SlateApp, const FPointerEvent& MouseEvent) override
	{
		GaspInputDevice::NoteMouseMove(MouseEvent.GetCursorDelta());
		return false;
	}

	virtual bool HandleMouseButtonDownEvent(FSlateApplication& SlateApp, const FPointerEvent& MouseEvent) override
	{
		GaspInputDevice::NoteKey(MouseEvent.GetEffectingButton());
		return false;
	}

	virtual bool HandleMouseWheelOrGestureEvent(FSlateApplication& SlateApp, const FPointerEvent& InWheelEvent, const FPointerEvent* InGestureEvent) override
	{
		if (InWheelEvent.GetWheelDelta() != 0.f)
		{
			GaspInputDevice::SetLastUsed(EGaspInputDevice::KeyboardMouse);
		}
		return false;
	}

	virtual const TCHAR* GetDebugName() const override { return TEXT("GaspInputDevice"); }
};

void UGaspInputDeviceSubsystem::Initialize(FSubsystemCollectionBase& Collection)
{
	Super::Initialize(Collection);
	GaspInputDevice::SetLastUsed(GaspInputDevice::StartingDevice());
	if (FSlateApplication::IsInitialized())
	{
		Processor = MakeShared<FGaspInputDeviceProcessor>();
		FSlateApplication::Get().RegisterInputPreProcessor(Processor);
	}
}

void UGaspInputDeviceSubsystem::Deinitialize()
{
	if (Processor.IsValid() && FSlateApplication::IsInitialized())
	{
		FSlateApplication::Get().UnregisterInputPreProcessor(Processor);
	}
	Processor.Reset();
	Super::Deinitialize();
}

// --- Console ---------------------------------------------------------------------------------------------------------

static FAutoConsoleCommand GaspInputDeviceCommand(
	TEXT("gasp.Input.Device"),
	TEXT("gasp.Input.Device gamepad|keyboard pins the keys the HUD shows to that device; gasp.Input.Device auto follows the last device used again. Alone, prints the device."),
	FConsoleCommandWithArgsDelegate::CreateLambda([](const TArray<FString>& Args)
	{
		if (Args.Num() > 0)
		{
			const FString& Arg = Args[0];
			if (Arg.Equals(TEXT("gamepad"), ESearchCase::IgnoreCase) || Arg.Equals(TEXT("pad"), ESearchCase::IgnoreCase))
			{
				GaspInputDevice::SetPinned(EGaspInputDevice::Gamepad);
			}
			else if (Arg.Equals(TEXT("keyboard"), ESearchCase::IgnoreCase) || Arg.Equals(TEXT("mouse"), ESearchCase::IgnoreCase))
			{
				GaspInputDevice::SetPinned(EGaspInputDevice::KeyboardMouse);
			}
			else if (Arg.Equals(TEXT("auto"), ESearchCase::IgnoreCase))
			{
				GaspInputDevice::SetPinned(TOptional<EGaspInputDevice>());
			}
			else
			{
				UE_LOG(LogGaspInputDevice, Display, TEXT("gasp.Input.Device: use gamepad, keyboard or auto."));
				return;
			}
		}
		UE_LOG(LogGaspInputDevice, Display, TEXT("gasp.Input.Device: showing %s keys (%s)."), GaspInputDevice::Name(GaspInputDevice::Get()),
			GaspInputDevice::GetPinned().IsSet() ? TEXT("pinned") : TEXT("the last device used"));
	}));
