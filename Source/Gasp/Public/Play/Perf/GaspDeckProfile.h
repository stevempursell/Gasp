// Deck performance (backlog F14): the two graphics profiles, Normal (the engine's defaults, Lumen on) and Deck
// (Lumen off, tuned scalability for 1280x800, a frame cap), and how the game picks one.
//
// Picking: -deck or -nodeck on the command line wins; otherwise the Deck profile is chosen on a Steam Deck, detected
// by the SteamDeck=1 environment variable Steam sets for every game it starts there (it reaches a Windows build through
// Proton), or failing that by Wine (Proton) with a 1280x800 main screen. In a running game, `gasp.Deck 1` switches to
// the Deck profile, `gasp.Deck 0` back to Normal, and `gasp.Deck` alone prints which is on and why.

#pragma once

#include "CoreMinimal.h"

enum class EGaspGraphicsProfile : uint8
{
	Normal,
	Deck,
};

/** One console variable the Deck profile sets, and its value there. */
struct GASP_API FGaspDeckSetting
{
	const TCHAR* Name;
	const TCHAR* Value;
	/** Why, in a few words, for the log and docs/perf.md. */
	const TCHAR* Reason;
	/** True for a variable scalability also sets: it is set at scalability's priority, so later scalability changes still reach it. */
	bool bScalabilityOwned = false;
};

/** What the detector saw, so the choice can be logged and tested. */
struct GASP_API FGaspDeckDetectInput
{
	/** The command line (for -deck and -nodeck). */
	FString CommandLine;
	/** The SteamDeck environment variable, empty when unset. */
	FString SteamDeckEnv;
	/** True when running under Wine or Proton (ntdll exports wine_get_version). */
	bool bUnderWine = false;
	/** The main screen's size in pixels (0 when unknown). */
	int32 ScreenWidth = 0;
	int32 ScreenHeight = 0;
};

struct GASP_API FGaspDeckChoice
{
	EGaspGraphicsProfile Profile = EGaspGraphicsProfile::Normal;
	/** Plain words, for the log: "-deck on the command line", "SteamDeck=1", ... */
	FString Reason;
};

namespace GaspDeck
{
	/** The Deck's frame cap, frames per second (see docs/perf.md for why). */
	inline constexpr int32 DeckMaxFps = 40;

	/** The Deck's screen. */
	inline constexpr int32 DeckScreenWidth = 1280;
	inline constexpr int32 DeckScreenHeight = 800;

	/** Scalability levels (0 low .. 3 epic) the Deck profile uses, per group. */
	struct FDeckScalability
	{
		int32 ViewDistance = 2;
		int32 AntiAliasing = 1;
		int32 Shadow = 1;
		int32 GlobalIllumination = 0; // turns Lumen's diffuse GI off (BaseScalability GI@0)
		int32 Reflection = 0;         // turns Lumen reflections and SSR off
		int32 PostProcess = 1;
		int32 Texture = 2;
		int32 Effects = 1;
		int32 Foliage = 1;
		int32 Shading = 1;
		int32 Landscape = 1;
	};
	GASP_API const FDeckScalability& GetDeckScalability();

	/**
	 * The console variables the Deck profile sets after its scalability levels, in order. These win over scalability
	 * (they are set by code). Normal puts each back to what it was before the Deck profile went on.
	 */
	GASP_API const TArray<FGaspDeckSetting>& GetDeckSettings();

	/** Picks a profile from what the detector saw. Pure: no engine state. */
	GASP_API FGaspDeckChoice Choose(const FGaspDeckDetectInput& Input);

	/** Reads the real command line, environment, Wine and screen size. */
	GASP_API FGaspDeckDetectInput ReadDetectInput();

	/** True when this process runs under Wine or Proton. */
	GASP_API bool IsUnderWine();

	/**
	 * Applies a profile. Deck: remembers the current scalability levels and the value of every console variable it
	 * sets, then sets the Deck's. Normal: puts back what was remembered (nothing to do if Deck was never on).
	 */
	GASP_API void ApplyProfile(EGaspGraphicsProfile Profile, const FString& Reason = FString());

	/** The profile last applied (Normal until ApplyProfile(Deck)). */
	GASP_API EGaspGraphicsProfile GetActiveProfile();

	/** Why the active profile is on, in plain words. */
	GASP_API FString GetActiveReason();

	/** "deck" or "normal", for file names and the CSV. */
	GASP_API const TCHAR* ProfileName(EGaspGraphicsProfile Profile);

	/** Detects and applies at game start (called once the engine is up; does nothing in the editor). */
	GASP_API void ApplyAtStartup();
}
