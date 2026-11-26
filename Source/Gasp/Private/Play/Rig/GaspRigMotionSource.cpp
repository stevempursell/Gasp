// Rig motion (backlog F5). See GaspRigMotionSource.h.

#include "Play/Rig/GaspRigMotionSource.h"

#include "HAL/IConsoleManager.h"
#include "Play/Rig/GaspRig.h"
#include "Play/Rig/GaspRigSimComponent.h"
#include "Sim/GaspWorldAltitude.h"

namespace
{
	TAutoConsoleVariable<float> CVarRigHoldTime(
		TEXT("gasp.Rig.HoldTime"),
		-1.f,
		TEXT("Holds every scripted rig at this moment of its motion, in seconds. Negative (the default) lets it run."),
		ECVF_Default);
}

void UGaspRigMotionSource::Start(const FTransform& InStartTransform)
{
	StartTransform = InStartTransform;
	StartTransform.SetScale3D(FVector::OneVector);
}

void UGaspRigMotionSource::Advance(float DeltaSeconds)
{
}

FTransform UGaspRigMotionSource::GetDeckTransform() const
{
	return StartTransform;
}

void UGaspScriptedRigMotion::Start(const FTransform& InStartTransform)
{
	Super::Start(InStartTransform);
	const float Hold = GetHoldTime();
	Time = Hold >= 0.f ? Hold : StartTime;
}

void UGaspScriptedRigMotion::Advance(float DeltaSeconds)
{
	const float Hold = GetHoldTime();
	Time = Hold >= 0.f ? (double)Hold : Time + FMath::Max(0.f, DeltaSeconds);
}

FTransform UGaspScriptedRigMotion::GetDeckTransform() const
{
	return Evaluate(Time);
}

FVector UGaspScriptedRigMotion::EvaluateOffset(double T) const
{
	const double Heave = HeaveAmplitude * FMath::Sin(UE_DOUBLE_TWO_PI * T / FMath::Max(0.1, (double)HeavePeriod));
	return FVector(DriftVelocity) * T + FVector(0.0, 0.0, ClimbRate * T + Heave);
}

FRotator UGaspScriptedRigMotion::EvaluateTilt(double T) const
{
	const double Pitch = PitchAmplitude * FMath::Sin(UE_DOUBLE_TWO_PI * T / FMath::Max(0.1, (double)PitchPeriod));
	const double Roll = RollAmplitude * FMath::Sin(UE_DOUBLE_TWO_PI * T / FMath::Max(0.1, (double)RollPeriod));
	return FRotator(Pitch, 0.0, Roll);
}

FTransform UGaspScriptedRigMotion::Evaluate(double T) const
{
	const FQuat StartQuat = StartTransform.GetRotation();
	const FVector Location = StartTransform.GetLocation() + StartQuat.RotateVector(EvaluateOffset(T));
	// The tilt is about the rig's own axes, so pitch is always bow up and down whatever way the rig faces.
	const FQuat Rotation = StartQuat * EvaluateTilt(T).Quaternion();
	return FTransform(Rotation, Location);
}

float UGaspScriptedRigMotion::GetHoldTime()
{
	return CVarRigHoldTime.GetValueOnGameThread();
}

void UGaspSimRigMotion::Start(const FTransform& InStartTransform)
{
	Super::Start(InStartTransform);
	if (AGaspRig* Rig = GetTypedOuter<AGaspRig>())
	{
		if (UGaspRigSimComponent* Sim = Rig->GetRigSim())
		{
			Sim->StartFlight();
		}
	}
}

FTransform UGaspSimRigMotion::DeckTransformFor(const FTransform& Placed, double GameAltitude, double PitchRadians, double RollRadians)
{
	const FVector Location(Placed.GetLocation().X, Placed.GetLocation().Y, Gasp::Sim::WorldAltitude::WorldZFromGameAltitude(GameAltitude));
	// F2's pitch is nose up positive and its roll right side down positive, as FRotator's are; both about the rig's own
	// axes, after its heading.
	const FQuat Heading = FRotator(0.0, Placed.Rotator().Yaw, 0.0).Quaternion();
	const FQuat Tilt = FRotator(FMath::RadiansToDegrees(PitchRadians), 0.0, FMath::RadiansToDegrees(RollRadians)).Quaternion();
	return FTransform(Heading * Tilt, Location);
}

FTransform UGaspSimRigMotion::GetDeckTransform() const
{
	const AGaspRig* Rig = GetTypedOuter<AGaspRig>();
	const UGaspRigSimComponent* Sim = Rig ? Rig->GetRigSim() : nullptr;
	if (!Sim || !Sim->IsFlying())
	{
		return StartTransform;
	}
	const Gasp::Sim::FRigFlightState State = Sim->GetSim().GetInterpolatedState();
	FTransform Deck = DeckTransformFor(StartTransform, State.Altitude, State.Pitch, State.Roll);
	// F10: a tow line drags the rig sideways through the air (zero without one), along its placed heading.
	if (State.DriftX != 0.0 || State.DriftY != 0.0)
	{
		const FQuat Heading = FRotator(0.0, StartTransform.Rotator().Yaw, 0.0).Quaternion();
		Deck.AddToTranslation(Heading.RotateVector(FVector(State.DriftX, State.DriftY, 0.0) * 100.0));
	}
	return Deck;
}
