// Capture harness (backlog S6): the named states the game can be launched into with -state=<name>.
// To add a state, add one line to the table in GaspCaptureStates.cpp.

#pragma once

#include "CoreMinimal.h"

/** One named state: which map to load and where the fixed capture camera stands. */
struct GASP_API FGaspCaptureState
{
	/** The name passed as -state=<name>. Matched without regard to case. */
	FName Name;

	/** Long package name of the map, for example /Game/Maps/Capture/L_Empty. */
	FString MapPath;

	/** Fixed camera, in centimetres and degrees. */
	FVector CameraLocation = FVector::ZeroVector;
	FRotator CameraRotation = FRotator::ZeroRotator;
	float CameraFOV = 90.f;

	/**
	 * Shoot through the player's own first-person camera instead of a fixed one. CameraLocation is then unused,
	 * CameraRotation becomes the player's view direction and CameraFOV the player camera's field of view.
	 */
	bool bPlayerView = false;

	/** Console commands run before the map loads, separated by ";", for example "gasp.Rig.HoldTime 5". Empty for none. */
	const TCHAR* SetupCommand = TEXT("");

	/** Console commands run once the map has loaded and the player is in it (30 frames into the warm-up), for things that need the world,
	 *  such as spawning and grappling a wreck after a dive has moved the rig. Separated by ";". Empty for none. */
	const TCHAR* LateCommand = TEXT("");

	/** Extra seconds to let the state settle before the shot, counted from the late commands (0: the usual 3 s warm-up). */
	float SettleSeconds = 0.f;
};

namespace GaspCapture
{
	/** The capture size: the Steam Deck screen. */
	inline constexpr int32 Width = 1280;
	inline constexpr int32 Height = 800;

	/** Every registered state, in table order. */
	GASP_API const TArray<FGaspCaptureState>& GetStates();

	/** The state with this name (case-insensitive), or nullptr. */
	GASP_API const FGaspCaptureState* FindState(const FString& Name);

	/** Comma-separated names of every state, for error messages. */
	GASP_API FString ListStateNames();

	/** Reads -state=<name> from a command line. False when absent or empty. */
	GASP_API bool ParseStateName(const TCHAR* CommandLine, FString& OutName);

	/** Reads -CaptureOut=<path> from a command line. False when absent or empty. */
	GASP_API bool ParseOutputPath(const TCHAR* CommandLine, FString& OutPath);

	/** True when the command line asks for a clean capture (-CaptureClean): the HUD and the debug readout off, for UX backgrounds. */
	GASP_API bool IsCleanCapture(const TCHAR* CommandLine);

	/**
	 * True when an image is too dark or too flat to be a real render: mean brightness under 8/255,
	 * or every sampled pixel within 2/255 of the first.
	 */
	GASP_API bool IsImageBlank(const TArray<FColor>& Pixels);
}
