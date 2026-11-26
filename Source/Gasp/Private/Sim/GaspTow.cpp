// Salvage tow (backlog F10). See GaspTow.h.

#include "Sim/GaspTow.h"

#include "Sim/GaspAtmosphereTuning.h"

namespace Gasp::Sim
{
	FTow::FTow(const FWreckConfig& InWreck, const FTowLineConfig& InLine)
		: WreckConfig(InWreck)
		, LineConfig(InLine)
	{
	}

	// --- Frames ------------------------------------------------------------------------------------------------------

	FVector FTow::RigPointToTow(const FRigFlightState& State, const FVector& RigPoint)
	{
		// The same tilt the deck is drawn with (UGaspSimRigMotion::DeckTransformFor), in the heading's level frame.
		const FQuat Tilt = FRotator(FMath::RadiansToDegrees(State.Pitch), 0.0, FMath::RadiansToDegrees(State.Roll)).Quaternion();
		return FVector(State.DriftX, State.DriftY, State.Altitude) + Tilt.RotateVector(RigPoint);
	}

	FRigFlightState FTow::RigStateOf(const FRigSim& Sim)
	{
		FRigFlightState State = Sim.GetState();
		if (!Sim.IsFlying())
		{
			State = FRigFlightState();
			State.Altitude = Sim.GetAltitude();
		}
		return State;
	}

	FVector FTow::GetWinchPoint(const FRigSim& Sim) const
	{
		return RigPointToTow(RigStateOf(Sim), LineConfig.WinchPoint);
	}

	// --- The wreck ---------------------------------------------------------------------------------------------------

	void FTow::SpawnWreck(const FWreckState& State)
	{
		if (IsAttached())
		{
			Stow();
		}
		Wreck = State;
		bWreck = true;
	}

	void FTow::SpawnWreckNear(const FRigSim& Sim, const FVector& Offset)
	{
		const FRigFlightState Rig = RigStateOf(Sim);
		FWreckState State;
		State.Position = FVector(Rig.DriftX, Rig.DriftY, Rig.Altitude) + Offset;
		State.Velocity = GetFreeVelocity();
		SpawnWreck(State);
	}

	FVector FTow::GetFreeVelocity() const
	{
		return FVector(WreckConfig.WindOffset.X, WreckConfig.WindOffset.Y, -WreckConfig.SinkSpeed);
	}

	double FTow::GetDistanceToWreck(const FRigSim& Sim) const
	{
		return bWreck ? FVector::Dist(GetWinchPoint(Sim), GetHardPoint()) : 0.0;
	}

	bool FTow::IsWreckInRange(const FRigSim& Sim) const
	{
		return bWreck && GetDistanceToWreck(Sim) <= LineConfig.Range;
	}

	// --- The line ----------------------------------------------------------------------------------------------------

	void FTow::Event(ETowEvent InEvent)
	{
		LastEvent = InEvent;
		++EventCount;
	}

	void FTow::Stow()
	{
		Line = ETowLine::Stowed;
		bReeling = false;
		RestLength = 0.0;
		LineLength = 0.0;
		Tension = 0.0;
		bHavePreviousWinch = false;
	}

	EGrappleResult FTow::FireGrapple(const FRigSim& Sim, const FVector& AimDirection)
	{
		if (IsAttached())
		{
			return EGrappleResult::LineOut;
		}
		if (!bWreck)
		{
			Event(ETowEvent::Missed);
			return EGrappleResult::NoWreck;
		}
		const FVector Winch = GetWinchPoint(Sim);
		const FVector ToHardPoint = GetHardPoint() - Winch;
		const double Distance = ToHardPoint.Size();
		if (Distance > LineConfig.Range)
		{
			Event(ETowEvent::Missed);
			return EGrappleResult::OutOfRange;
		}
		const FVector Aim = AimDirection.GetSafeNormal();
		const double CosOff = Distance > UE_DOUBLE_SMALL_NUMBER ? FVector::DotProduct(Aim, ToHardPoint / Distance) : 1.0;
		if (Aim.IsZero() || CosOff < FMath::Cos(FMath::DegreesToRadians(LineConfig.AimConeDegrees)))
		{
			Event(ETowEvent::Missed);
			return EGrappleResult::OffAim;
		}
		// The grapple pays the line out as it flies: fast at the hit, just slack.
		Line = ETowLine::Attached;
		bReeling = false;
		RestLength = FMath::Max(Distance, LineConfig.SecureLength);
		LineLength = Distance;
		Tension = 0.0;
		PeakTension = 0.0;
		bHavePreviousWinch = false;
		Event(ETowEvent::Hit);
		return EGrappleResult::Hit;
	}

	EGrappleResult FTow::FireGrappleAtWreck(const FRigSim& Sim)
	{
		const FVector Aim = bWreck ? GetHardPoint() - GetWinchPoint(Sim) : FVector::ForwardVector;
		return FireGrapple(Sim, Aim);
	}

	void FTow::Cut()
	{
		if (IsAttached())
		{
			Stow();
			Event(ETowEvent::Cut);
		}
	}

	void FTow::Secure(FRigSim& Sim)
	{
		// The tank cluster comes aboard; the frame and torn envelope are cut loose and fall away.
		SecuredLoads.Add(Sim.AddLoad(WreckConfig.AboardKg, LineConfig.SecuredPoint));
		SalvageMetalKg += WreckConfig.MetalKg;
		bWreck = false;
		Stow();
		Event(ETowEvent::Secured);
	}

	// --- Stepping ----------------------------------------------------------------------------------------------------

	void FTow::PreRigStep(FRigSim& Sim, double Dt)
	{
		if (Dt <= 0.0)
		{
			return;
		}
		const double Gravity = AtmosphereTuning::Gravity;
		const double Mass = FMath::Max(WreckConfig.MassKg, 1.0);

		// The line's pull on the wreck, towards the winch.
		FVector Pull = FVector::ZeroVector;
		Tension = 0.0;
		if (IsAttached() && bWreck)
		{
			const FVector Winch = GetWinchPoint(Sim);
			const FVector WinchVelocity = bHavePreviousWinch ? (Winch - PreviousWinch) / Dt : FVector::ZeroVector;
			PreviousWinch = Winch;
			bHavePreviousWinch = true;

			if (bReeling)
			{
				RestLength = FMath::Max(RestLength - LineConfig.ReelSpeed * Dt, LineConfig.SecureLength);
			}
			const FVector Delta = Winch - GetHardPoint();
			LineLength = Delta.Size();
			const FVector Along = LineLength > UE_DOUBLE_SMALL_NUMBER ? Delta / LineLength : FVector::ZeroVector;
			const double Stretch = LineLength - RestLength;
			if (Stretch > 0.0)
			{
				// How fast the line is lengthening: the winch moving away from the wreck along it.
				const double StretchSpeed = FVector::DotProduct(Along, WinchVelocity - Wreck.Velocity);
				Tension = FMath::Max(LineConfig.Stiffness * Stretch + LineConfig.Damping * StretchSpeed, 0.0);
			}
			PeakTension = FMath::Max(PeakTension, Tension);

			if (Tension > LineConfig.BreakStrength)
			{
				Stow();
				Event(ETowEvent::Broke);
			}
			else if (RestLength <= LineConfig.SecureLength && LineLength <= LineConfig.SecureReach)
			{
				Secure(Sim);
			}
			else
			{
				Pull = Along * Tension;
			}
		}

		// The equal and opposite pull on the rig, at the winch.
		if (!Pull.IsZero())
		{
			Sim.GetBuoyancy().SetExternalForce(-Pull, LineConfig.WinchPoint);
			bPulling = true;
		}
		else if (bPulling)
		{
			Sim.GetBuoyancy().ClearExternalForce();
			bPulling = false;
		}

		if (!bWreck)
		{
			return;
		}
		// The wreck: weight, the line, and linear drag through the air towards its free drift, drag solved implicitly
		// (v' = (v + dt (F/m + k v_free)) / (1 + dt k), k = drag / m), so it is stable however strong the drag is.
		const double VerticalDrag = Mass * Gravity / FMath::Max(WreckConfig.SinkSpeed, UE_DOUBLE_KINDA_SMALL_NUMBER);
		const FVector Free = GetFreeVelocity();
		const auto Solve = [Dt, Mass](double Speed, double Force, double Drag, double DragTarget)
		{
			const double K = Drag / Mass;
			return (Speed + Dt * (Force / Mass + K * DragTarget)) / (1.0 + Dt * K);
		};
		// Vertically the drag works against the speed through still air; the weight then makes the free sink speed.
		Wreck.Velocity.X = Solve(Wreck.Velocity.X, Pull.X, WreckConfig.SideDrag, Free.X);
		Wreck.Velocity.Y = Solve(Wreck.Velocity.Y, Pull.Y, WreckConfig.SideDrag, Free.Y);
		Wreck.Velocity.Z = Solve(Wreck.Velocity.Z, Pull.Z - Mass * Gravity, VerticalDrag, 0.0);
		Wreck.Position += Wreck.Velocity * Dt;
	}
}
