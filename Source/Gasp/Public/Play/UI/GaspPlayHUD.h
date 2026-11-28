// The play HUD (backlog F12, docs/ux/hud-spec.md): the float-test HUD, drawn on the canvas from GaspHudLayout.
//
// On by default (gasp.Hud.Show 0 hides it): the instrument (altitude and attitude) top centre, the vitals panel bottom
// left, the warnings under the instrument, the crosshair and use prompt, the build hint and wheel while building, and
// at the helm the helm instrument, the systems panel and the controls card (10 s after sitting, and while View is held).
// F18: the systems panel starts with the rig's weight and its spare lift (lift less weight), so trimming has a number.
// On foot, holding View (Tab or F1) shows the on-foot controls card (F17).
// Sizes are the spec's at 1280 x 800, times the UI scale (GaspHudStyle.h).
//
// The run (F13): the HUD hears the end of the run and player deaths through UGaspRunSubsystem (OnRunEnded,
// OnPlayerDied). Once the run has ended it hides and only the end screen is drawn; a death clears the warnings, since
// the player comes back with full vitals.
//
// The F6 debug readout stays behind gasp.Vitals.Show 1 (with the helm's debug lines while seated): top left when that is
// 12 px clear of every HUD plate, otherwise under the instruments, card and warnings on the left, shrunk to fit if need
// be (GaspHudLayout::PlaceDebugReadout); hidden while the build wheel is open.
//
// Capture aids (console variables, off by default): gasp.Hud.HoldCautions 1 keeps caution sentences showing while
// their condition holds, gasp.Hud.CardSeconds sets how long the helm card shows after sitting (10),
// gasp.Hud.ShowControls 1 holds the controls card up as if View were held (F17), and gasp.Hud.Demo warnings holds the
// suit at frame 02's numbers (oxygen 8 %, 13 C, water 64 %, battery flat).

#pragma once

#include "CoreMinimal.h"
#include "GameFramework/HUD.h"
#include "Play/UI/GaspHudLayout.h"
#include "Play/UI/GaspHudWarnings.h"

#include "GaspPlayHUD.generated.h"

class ACharacter;
enum class EGaspDeathCause : uint8;
enum class EGaspRunEndReason : uint8;
namespace Gasp::Sim { class FRigSim; }

/** The helm's controls card: shown for a while after sitting down, and while View is held. */
struct FGaspHudControlsCard
{
	static constexpr double DefaultShowSeconds = 10.0;

	/** Reads a frame: whether the player is seated and holds View, at a time (game s). Returns whether it shows. */
	bool Update(bool bSeated, bool bViewHeld, double NowSeconds, double ShowSeconds = DefaultShowSeconds)
	{
		if (bSeated && !bWasSeated)
		{
			SatAt = NowSeconds;
		}
		bWasSeated = bSeated;
		bShown = bViewHeld || (bSeated && NowSeconds - SatAt < ShowSeconds);
		return bShown;
	}
	bool IsShown() const { return bShown; }

private:
	bool bWasSeated = false;
	bool bShown = false;
	double SatAt = 0.0;
};

UCLASS()
class GASP_API AGaspPlayHUD : public AHUD
{
	GENERATED_BODY()

public:
	/** True while gasp.Vitals.Show is on (the debug readout). */
	static bool IsVitalsReadoutShown();
	/** True while gasp.Hud.Show is on (the HUD; on by default). */
	static bool IsHudShown();

	/** The debug readout's lines for the current pawn, as drawn. Empty without a vitals component. */
	TArray<FString> BuildVitalsLines() const;

	/** The helm's debug lines while the pawn is seated at the helm (F9); empty otherwise. */
	TArray<FString> BuildHelmLines() const;

	/** Reads the game for a frame at a time (game seconds): updates the warnings and the card, and returns what the
	 *  HUD shows. */
	FGaspHudView BuildView(double NowSeconds);

	/** F18: the rig's spare lift, kg: what its envelope holds up, plus any upward outside force (a tow line pulls down,
	 *  so it counts against), less its weight. Zero means it floats level; above zero it climbs. */
	static double SpareLiftKg(const Gasp::Sim::FRigSim& Sim);

	/** F18: the helm's weight rows for a rig (GaspHudLayout::WeightRows), read from its simulation. */
	static TArray<FGaspHudSystemRow> WeightRowsFor(const Gasp::Sim::FRigSim& Sim);

	/** F19: the engine's panel for a rig (GaspHudLayout::EngineView), read from its simulation; not shown without an
	 *  engine. Methane is what its tank holds; the time left is how long the scarcer feed lasts at this burn. */
	static FGaspHudEngineView EngineViewFor(const Gasp::Sim::FRigSim& Sim);

	/** True once the run has ended: the HUD is hidden and only the end screen draws. */
	bool IsHiddenForRunEnd() const { return bRunEnded; }

	const FGaspHudWarnings& GetWarnings() const { return Warnings; }
	/** For tests. */
	FGaspHudWarnings& GetMutableWarnings() { return Warnings; }
	const FGaspHudControlsCard& GetControlsCard() const { return Card; }

	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type Reason) override;
	virtual void DrawHUD() override;

private:
	void HookRun();
	void OnRunEnded(EGaspRunEndReason Reason);
	void OnPlayerDied(ACharacter* Player, EGaspDeathCause Cause);

	void DrawFrame(const FGaspHudFrame& Frame, float Scale);
	void DrawDebugReadout(const FGaspHudFrame& Frame, float UIScale, bool bWheelOpen);

	FGaspHudWarnings Warnings;
	FGaspHudControlsCard Card;
	bool bRunEnded = false;
	/** The most oxygen the burner's supply has held: its bar's full mark. */
	double BurnerOxygenFullKg = 0.0;
	FDelegateHandle RunEndedHandle;
	FDelegateHandle PlayerDiedHandle;
};
