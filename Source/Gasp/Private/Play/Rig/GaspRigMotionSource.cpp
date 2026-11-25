// Rig motion (backlog F5). See GaspRigMotionSource.h.

#include "Play/Rig/GaspRigMotionSource.h"

#include "HAL/IConsoleManager.h"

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
