// The run (backlog F13): the one place that hears "the player died" and "the run is over", and decides what happens.
//
// - A player death (F6: oxygen, cold, heat) comes in through ReportPlayerDied. Today the answer is always "respawn at
//   the tether clip; the run goes on", and the vitals component does the respawn.
// - The end of the run comes in through EndRun. Today the only reason is the rig sinking past crush depth (the rig's
//   simulation finds it on its fixed step; UGaspRigSimComponent reports it). The run stops: player input is ignored,
//   the suit stops draining, the rig's simulation has stopped stepping, and the HUD draws the end screen
//   (GaspEndScreen.h). After a short pause, A on a gamepad (Enter or Space on a keyboard) restarts.
// - Restart reloads the current map, so the rig, the suit, the plumbing, what was built and the sky all come back as
//   the map starts them. There are no saves yet (backlog A2); when there are, Restart is where "load the last save"
//   goes.
//
// F12 (HUD), A2 (saves) and anything else that cares hook in through OnPlayerDied and OnRunEnded.
//
// One per game world (Game and PIE worlds only).

#pragma once

#include "CoreMinimal.h"
#include "Play/Vitals/GaspSuitVitals.h"
#include "Subsystems/WorldSubsystem.h"

#include "GaspRunSubsystem.generated.h"

class ACharacter;
class AGaspRig;

/** Why a run ended. */
enum class EGaspRunEndReason : uint8
{
	None,
	/** The rig sank past crush depth. */
	RigLost,
};

GASP_API const TCHAR* LexToString(EGaspRunEndReason Reason);

/** What happens after a player dies. */
enum class EGaspDeathOutcome : uint8
{
	/** Respawn at the rig's tether clip; the run goes on (F6). */
	RespawnAtClip,
	/** Nothing: the run is already over. */
	None,
};

DECLARE_MULTICAST_DELEGATE_TwoParams(FGaspPlayerDiedEvent, ACharacter* /*Player*/, EGaspDeathCause /*Cause*/);
DECLARE_MULTICAST_DELEGATE_OneParam(FGaspRunEndedEvent, EGaspRunEndReason /*Reason*/);

UCLASS()
class GASP_API UGaspRunSubsystem : public UTickableWorldSubsystem
{
	GENERATED_BODY()

public:
	/** Seconds after the end before Restart listens, so a button already held (a jump) doesn't skip the screen. */
	static constexpr double RestartDelaySeconds = 1.0;

	/** The run subsystem of an object's world, or nullptr. */
	static UGaspRunSubsystem* Get(const UObject* WorldContext);

	/** A player died. Logs it, tells the listeners, and says what happens next. */
	EGaspDeathOutcome ReportPlayerDied(ACharacter* Player, EGaspDeathCause Cause);

	/** Ends the run (once: later calls do nothing). Stops player input, tells the listeners. */
	void EndRun(EGaspRunEndReason Reason, const AGaspRig* Rig = nullptr);

	bool HasEnded() const { return EndReason != EGaspRunEndReason::None; }
	EGaspRunEndReason GetEndReason() const { return EndReason; }
	/** The game altitude the rig was lost at, m (RigLost only). */
	double GetLostAltitude() const { return LostAltitude; }

	/** Player deaths reported this run. */
	int32 GetPlayerDeathCount() const { return PlayerDeaths; }

	/** True once the end screen accepts Restart. */
	bool CanRestart() const;

	/** Starts the run again: reloads the current map (GetRestartMapPath). */
	void Restart();

	/** The map Restart opens: this world's map, without any play-in-editor prefix. */
	FString GetRestartMapPath() const;

	FGaspPlayerDiedEvent OnPlayerDied;
	FGaspRunEndedEvent OnRunEnded;

	// UTickableWorldSubsystem
	virtual bool DoesSupportWorldType(const EWorldType::Type WorldType) const override;
	virtual void Tick(float DeltaTime) override;
	virtual TStatId GetStatId() const override;

private:
	EGaspRunEndReason EndReason = EGaspRunEndReason::None;
	double EndedAtSeconds = 0.0;
	double LostAltitude = 0.0;
	int32 PlayerDeaths = 0;
	bool bRestartRequested = false;
};
