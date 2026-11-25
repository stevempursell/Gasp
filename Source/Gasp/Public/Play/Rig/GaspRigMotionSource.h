// Rig motion (backlog F5): where the rig's deck is, frame by frame.
//
// The rig asks a motion source for the deck's world transform every frame. F5 ships a scripted source (a slow climb,
// a heave, and gentle pitch and roll on sine waves), kept for tests and captures. F8 adds UGaspSimRigMotion, which
// reads the rig's simulation (UGaspRigSimComponent: F4's heat model and the F2 buoyancy it owns).
//
// Units: centimetres, degrees and seconds, like the rest of Unreal.

#pragma once

#include "CoreMinimal.h"
#include "UObject/Object.h"

#include "GaspRigMotionSource.generated.h"

/** Gives the deck's world transform each frame. Subclass it; the base class holds the rig where it started. */
UCLASS(Abstract, EditInlineNew, DefaultToInstanced, BlueprintType)
class GASP_API UGaspRigMotionSource : public UObject
{
	GENERATED_BODY()

public:
	/** Called once when the rig begins play, with the rig's placed transform. */
	virtual void Start(const FTransform& InStartTransform);

	/** Moves the source on by one frame. */
	virtual void Advance(float DeltaSeconds);

	/** The deck's world transform now: the origin is the middle of the deck's top surface, X points to the bow. */
	virtual FTransform GetDeckTransform() const;

protected:
	FTransform StartTransform = FTransform::Identity;
};

/**
 * The F5 test source: a slow climb with a heave on top (so the rig climbs and sinks), a steady drift, and pitch and
 * roll on sine waves. Every amplitude and period is a property.
 *
 * The console variable gasp.Rig.HoldTime holds every scripted rig at one moment of its motion (the capture harness
 * uses it to photograph the deck mid-pitch). A negative value, the default, lets the motion run.
 */
UCLASS(BlueprintType)
class GASP_API UGaspScriptedRigMotion : public UGaspRigMotionSource
{
	GENERATED_BODY()

public:
	/** Steady climb, in cm/s. Negative sinks. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Rig Motion|Height")
	float ClimbRate = 30.f;

	/** Heave on top of the climb, in cm. Larger than ClimbRate * HeavePeriod / (2 pi) means the rig sinks for part of each cycle. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Rig Motion|Height", meta = (ClampMin = 0))
	float HeaveAmplitude = 300.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Rig Motion|Height", meta = (ClampMin = 0.1))
	float HeavePeriod = 40.f;

	/** Nose up and down, in degrees either side of level. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Rig Motion|Attitude", meta = (ClampMin = 0, ClampMax = 30))
	float PitchAmplitude = 8.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Rig Motion|Attitude", meta = (ClampMin = 0.1))
	float PitchPeriod = 20.f;

	/** Side to side, in degrees either side of level. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Rig Motion|Attitude", meta = (ClampMin = 0, ClampMax = 30))
	float RollAmplitude = 8.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Rig Motion|Attitude", meta = (ClampMin = 0.1))
	float RollPeriod = 26.f;

	/** Steady drift with the wind, in cm/s, in the rig's own start frame. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Rig Motion|Drift")
	FVector DriftVelocity = FVector(200.f, 0.f, 0.f);

	/** Where in its motion the rig starts, in seconds. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Rig Motion")
	float StartTime = 0.f;

	virtual void Start(const FTransform& InStartTransform) override;
	virtual void Advance(float DeltaSeconds) override;
	virtual FTransform GetDeckTransform() const override;

	/** The deck transform at any time, without changing the source. */
	FTransform Evaluate(double TimeSeconds) const;

	/** The deck's offset from its start at a time: location in cm (start frame), and the tilt. */
	FVector EvaluateOffset(double TimeSeconds) const;
	FRotator EvaluateTilt(double TimeSeconds) const;

	double GetTime() const { return Time; }

	/** The held time from gasp.Rig.HoldTime, or a negative number when the motion runs. */
	static float GetHoldTime();

private:
	double Time = 0.0;
};

/**
 * The F8 source: the rig's own simulation. The deck stays over the spot and heading where the rig was placed (wind
 * drift comes later); its height is the simulated altitude (GaspWorldAltitude.h maps game metres to world Z), and it
 * pitches and rolls by the simulated attitude about its own axes. It reads the simulation's interpolated state, so
 * the deck moves smoothly between fixed steps; nothing is written back.
 *
 * Its outer must be the rig (AGaspRig makes it). Start() makes the rig's simulation fly.
 */
UCLASS(BlueprintType)
class GASP_API UGaspSimRigMotion : public UGaspRigMotionSource
{
	GENERATED_BODY()

public:
	virtual void Start(const FTransform& InStartTransform) override;
	virtual FTransform GetDeckTransform() const override;

	/** The deck transform for a flight state, from a placed transform (only its X, Y and yaw are kept). */
	static FTransform DeckTransformFor(const FTransform& Placed, double GameAltitude, double PitchRadians, double RollRadians);
};
