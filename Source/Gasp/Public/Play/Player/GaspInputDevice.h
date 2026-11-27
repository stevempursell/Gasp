// Which device the player used last (backlog F16), so prompts and the helm's controls card show that device's keys.
//
// A Slate input preprocessor (registered by UGaspInputDeviceSubsystem) sees every key, button, stick, mouse move and
// wheel turn before the game does and notes the device. Sticks and triggers count only past StickThreshold, beyond the
// stick dead zone, and the mouse only past MouseThreshold pixels in one move, so a resting pad or a bumped desk doesn't
// switch the prompts. The game starts on the gamepad on a Steam Deck (the Deck profile's detection), else on keyboard.
//
// `gasp.Input.Device gamepad|keyboard` pins the device (captures use it); `gasp.Input.Device auto` follows input again;
// `gasp.Input.Device` alone prints the device and why.

#pragma once

#include "CoreMinimal.h"
#include "InputCoreTypes.h"
#include "Subsystems/GameInstanceSubsystem.h"

#include "GaspInputDevice.generated.h"

enum class EGaspInputDevice : uint8
{
	Gamepad,
	KeyboardMouse,
};

namespace GaspInputDevice
{
	/** A stick or trigger must be pushed this far (0-1) to count as using the gamepad. */
	inline constexpr float StickThreshold = 0.3f;
	/** A mouse move must cover this many pixels to count as using the mouse. */
	inline constexpr float MouseThreshold = 3.f;

	/** The device the HUD shows keys for: the pinned one if any, else the last used. */
	GASP_API EGaspInputDevice Get();

	/** The device a key belongs to (gamepad keys to Gamepad; keyboard keys and mouse buttons, axes and wheel to KeyboardMouse). */
	GASP_API EGaspInputDevice DeviceForKey(const FKey& Key);

	/** Notes a key or button press, or an analog value (Magnitude is its size, 0-1 for sticks and triggers). */
	GASP_API void NoteKey(const FKey& Key, float Magnitude = 1.f);
	/** Notes a mouse move by this many pixels. */
	GASP_API void NoteMouseMove(const FVector2D& Delta);

	/** Pins the device, or with an unset value follows input again. */
	GASP_API void SetPinned(TOptional<EGaspInputDevice> Device);
	GASP_API TOptional<EGaspInputDevice> GetPinned();

	/** Sets the last-used device directly (startup and tests). */
	GASP_API void SetLastUsed(EGaspInputDevice Device);
	GASP_API EGaspInputDevice GetLastUsed();

	/** The device the game starts on: the gamepad on a Steam Deck, else the keyboard and mouse. */
	GASP_API EGaspInputDevice StartingDevice();

	/** A keyboard key's name on a keycap glyph: "E", "Space", "Tab", "F1", "1". */
	GASP_API FString KeyCapLabel(const FKey& Key);

	GASP_API const TCHAR* Name(EGaspInputDevice Device);
}

/** Registers the input preprocessor that tracks the last device used, for the game's lifetime. */
UCLASS()
class GASP_API UGaspInputDeviceSubsystem : public UGameInstanceSubsystem
{
	GENERATED_BODY()

public:
	virtual void Initialize(FSubsystemCollectionBase& Collection) override;
	virtual void Deinitialize() override;

private:
	TSharedPtr<class FGaspInputDeviceProcessor> Processor;
};
