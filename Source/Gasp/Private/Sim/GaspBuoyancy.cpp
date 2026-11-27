// Buoyancy core of the rig (backlog F2). See GaspBuoyancy.h for units and conventions, GaspBuoyancyTuning.h for every
// tunable number.

#include "Sim/GaspBuoyancy.h"

#include "Sim/GaspAtmosphere.h"
#include "Sim/GaspAtmosphereTuning.h"
#include "Sim/GaspBuoyancyTuning.h"
#include "Sim/GaspGas.h"

namespace Gasp::Sim
{
	namespace
	{
		constexpr double RigGravity = AtmosphereTuning::Gravity;

		/** Density of pure hydrogen at a pressure and temperature, kg/m^3. */
		double RigHydrogenDensity(double Pressure, double Temperature)
		{
			return Pressure * MolarMassOf(EGasSpecies::H2) / (GasConstant * FMath::Max(Temperature, BuoyancyTuning::MinGasTemperature));
		}

		/** Radius of a sphere of the envelope's volume, m. */
		double RigEnvelopeRadius(double Volume)
		{
			return FMath::Pow(3.0 * FMath::Max(Volume, 0.0) / (4.0 * UE_DOUBLE_PI), 1.0 / 3.0);
		}

		FRigFlightState LerpFlightState(const FRigFlightState& A, const FRigFlightState& B, double Alpha)
		{
			FRigFlightState Result;
			Result.Altitude = FMath::Lerp(A.Altitude, B.Altitude, Alpha);
			Result.VerticalSpeed = FMath::Lerp(A.VerticalSpeed, B.VerticalSpeed, Alpha);
			Result.Pitch = FMath::Lerp(A.Pitch, B.Pitch, Alpha);
			Result.PitchRate = FMath::Lerp(A.PitchRate, B.PitchRate, Alpha);
			Result.Roll = FMath::Lerp(A.Roll, B.Roll, Alpha);
			Result.RollRate = FMath::Lerp(A.RollRate, B.RollRate, Alpha);
			Result.DriftX = FMath::Lerp(A.DriftX, B.DriftX, Alpha);
			Result.DriftY = FMath::Lerp(A.DriftY, B.DriftY, Alpha);
			Result.DriftSpeedX = FMath::Lerp(A.DriftSpeedX, B.DriftSpeedX, Alpha);
			Result.DriftSpeedY = FMath::Lerp(A.DriftSpeedY, B.DriftSpeedY, Alpha);
			return Result;
		}
	}

	FRigBuoyancy::FRigBuoyancy(const FEnvelopeConfig& InEnvelope)
		: Envelope(InEnvelope)
	{
	}

	// --- Mass ----------------------------------------------------------------------------------------------------

	int32 FRigBuoyancy::AddMass(double Kilograms, const FVector& Position)
	{
		FPointMass& Added = Masses.AddDefaulted_GetRef();
		Added.Id = NextMassId++;
		Added.Mass = FMath::Max(Kilograms, 0.0);
		Added.Position = Position;
		return Added.Id;
	}

	FRigBuoyancy::FPointMass* FRigBuoyancy::FindMass(int32 Id)
	{
		return Masses.FindByPredicate([Id](const FPointMass& Mass) { return Mass.Id == Id; });
	}

	bool FRigBuoyancy::SetMass(int32 Id, double Kilograms)
	{
		FPointMass* Found = FindMass(Id);
		if (Found) { Found->Mass = FMath::Max(Kilograms, 0.0); }
		return Found != nullptr;
	}

	bool FRigBuoyancy::SetMassPosition(int32 Id, const FVector& Position)
	{
		FPointMass* Found = FindMass(Id);
		if (Found) { Found->Position = Position; }
		return Found != nullptr;
	}

	bool FRigBuoyancy::RemoveMass(int32 Id)
	{
		return Masses.RemoveAll([Id](const FPointMass& Mass) { return Mass.Id == Id; }) > 0;
	}

	double FRigBuoyancy::GetMassOf(int32 Id) const
	{
		const FPointMass* Found = Masses.FindByPredicate([Id](const FPointMass& Mass) { return Mass.Id == Id; });
		return Found ? Found->Mass : 0.0;
	}

	double FRigBuoyancy::GetTotalMass() const
	{
		double Total = 0.0;
		for (const FPointMass& Mass : Masses) { Total += Mass.Mass; }
		return Total;
	}

	FVector FRigBuoyancy::GetCentreOfMass() const
	{
		const double Total = GetTotalMass();
		if (Total <= 0.0) { return FVector::ZeroVector; }
		FVector Moment = FVector::ZeroVector;
		for (const FPointMass& Mass : Masses) { Moment += Mass.Position * Mass.Mass; }
		return Moment / Total;
	}

	// --- Envelope ------------------------------------------------------------------------------------------------

	void FRigBuoyancy::SetGasTemperature(double Kelvin)
	{
		GasTemperature = FMath::Max(Kelvin, BuoyancyTuning::MinGasTemperature);
	}

	void FRigBuoyancy::SetGasMolarMass(double KilogramsPerMole)
	{
		GasMolarMass = KilogramsPerMole > 0.0 ? KilogramsPerMole : MolarMassOf(EGasSpecies::H2);
	}

	// --- External force (F10) -----------------------------------------------------------------------------------

	void FRigBuoyancy::SetExternalForce(const FVector& ForceNewtons, const FVector& RigPoint)
	{
		ExternalForce = ForceNewtons;
		ExternalPoint = RigPoint;
	}

	void FRigBuoyancy::ClearExternalForce()
	{
		ExternalForce = FVector::ZeroVector;
		ExternalPoint = FVector::ZeroVector;
	}

	void FRigBuoyancy::SetThrust(const FVector& ForceNewtons, const FVector& RigPoint)
	{
		Thrust = ForceNewtons;
		ThrustPoint = RigPoint;
	}

	double FRigBuoyancy::SideDragFactor(double AirDensity, double EnvelopeVolume)
	{
		const double Radius = RigEnvelopeRadius(EnvelopeVolume);
		const double DragArea = BuoyancyTuning::EnvelopeDragCoefficient * UE_DOUBLE_PI * Radius * Radius + BuoyancyTuning::HullSideDragArea;
		return 0.5 * FMath::Max(AirDensity, 0.0) * DragArea;
	}

	// --- Static helpers ------------------------------------------------------------------------------------------

	double FRigBuoyancy::ToModelAltitude(double GameAltitude)
	{
		return GameAltitude * BuoyancyTuning::GameToModelAltitudeScale;
	}

	double FRigBuoyancy::LiftPerCubicMetre(double GameAltitude, double InGasTemperature)
	{
		const FAtmosphereSample Air = FAtmosphereModel::Get().Sample(ToModelAltitude(GameAltitude));
		return Air.Density - RigHydrogenDensity(Air.Pressure, InGasTemperature);
	}

	double FRigBuoyancy::RequiredVolume(double Kilograms, double GameAltitude, double InGasTemperature)
	{
		const double PerCubicMetre = LiftPerCubicMetre(GameAltitude, InGasTemperature);
		return PerCubicMetre > 0.0 ? Kilograms / PerCubicMetre : TNumericLimits<double>::Max();
	}

	double FRigBuoyancy::RequiredGasTemperature(double Kilograms, double GameAltitude, double Volume)
	{
		// Lift per m^3 = rho_air - P M_H2 / (R T_gas) = m / V, solved for T_gas.
		const FAtmosphereSample Air = FAtmosphereModel::Get().Sample(ToModelAltitude(GameAltitude));
		const double GasDensityAllowed = Air.Density - Kilograms / FMath::Max(Volume, UE_DOUBLE_SMALL_NUMBER);
		if (GasDensityAllowed <= 0.0) { return TNumericLimits<double>::Max(); }
		return Air.Pressure * MolarMassOf(EGasSpecies::H2) / (GasConstant * GasDensityAllowed);
	}

	double FRigBuoyancy::LiftAt(double GameAltitude) const
	{
		const FAtmosphereSample Air = FAtmosphereModel::Get().Sample(ToModelAltitude(GameAltitude));
		const double GasDensity = RigHydrogenDensity(Air.Pressure, GasTemperature) * GasMolarMass / MolarMassOf(EGasSpecies::H2);
		return (Air.Density - GasDensity) * Envelope.Volume * RigGravity;
	}

	double FRigBuoyancy::FindFloatAltitude() const
	{
		// Lift is not monotonic: it grows as the rig sinks into denser air, but with a fixed gas temperature it peaks
		// and then falls once the ambient air nears the gas temperature, and turns negative where the air is hotter
		// than the gas by more than M_air / M_H2. So scan down from the top for the first altitude where lift reaches
		// the weight (the stable float altitude, where lift falls as the rig climbs), then bisect inside that step.
		const FAtmosphereModel& Model = FAtmosphereModel::Get();
		const double Top = Model.TableTop() / BuoyancyTuning::GameToModelAltitudeScale;
		const double Bottom = Model.TableBottom() / BuoyancyTuning::GameToModelAltitudeScale;
		const double Weight = GetTotalMass() * RigGravity;
		if (LiftAt(Top) >= Weight) { return Top; }

		double High = Top;
		double Low = Top;
		bool bFound = false;
		while (Low > Bottom)
		{
			High = Low;
			Low = FMath::Max(Low - BuoyancyTuning::FloatSearchStep, Bottom);
			if (LiftAt(Low) >= Weight)
			{
				bFound = true;
				break;
			}
		}
		if (!bFound) { return Bottom; }
		for (int32 Iteration = 0; Iteration < 100 && High - Low > 1.0e-9; ++Iteration)
		{
			const double Middle = 0.5 * (Low + High);
			(LiftAt(Middle) > Weight ? Low : High) = Middle;
		}
		return 0.5 * (Low + High);
	}

	// --- Forces --------------------------------------------------------------------------------------------------

	FRigForces FRigBuoyancy::ComputeForces() const
	{
		FRigForces Forces;
		Forces.ModelAltitude = ToModelAltitude(State.Altitude);
		const FAtmosphereSample Air = FAtmosphereModel::Get().Sample(Forces.ModelAltitude);
		Forces.AmbientPressure = Air.Pressure;
		Forces.AmbientTemperature = Air.Temperature;
		Forces.AmbientDensity = Air.Density;
		Forces.GasDensity = RigHydrogenDensity(Air.Pressure, GasTemperature) * GasMolarMass / MolarMassOf(EGasSpecies::H2);
		Forces.GasMass = Forces.GasDensity * Envelope.Volume;
		Forces.Lift = (Air.Density - Forces.GasDensity) * Envelope.Volume * RigGravity;
		Forces.Weight = GetTotalMass() * RigGravity;

		const double Speed = State.VerticalSpeed;
		const double Radius = RigEnvelopeRadius(Envelope.Volume);
		const double CrossSection = UE_DOUBLE_PI * Radius * Radius;
		Forces.Drag = 0.5 * Air.Density * BuoyancyTuning::EnvelopeDragCoefficient * CrossSection * Speed * FMath::Abs(Speed);

		Forces.EffectiveMass = FMath::Max(
			GetTotalMass() + Forces.GasMass + BuoyancyTuning::EnvelopeAddedMassCoefficient * Air.Density * Envelope.Volume, 1.0);

		const double Probe = BuoyancyTuning::StiffnessProbeAltitude;
		Forces.Stiffness = -(LiftAt(State.Altitude + Probe) - LiftAt(State.Altitude - Probe)) / (2.0 * Probe);
		Forces.Damping = 2.0 * BuoyancyTuning::VerticalDampingRatio * FMath::Sqrt(FMath::Max(Forces.Stiffness, 0.0) * Forces.EffectiveMass)
			* Speed;
		Forces.External = ExternalForce.Z + Thrust.Z;
		return Forces;
	}

	double FRigBuoyancy::AttitudeInertia(int32 Axis, const FVector& CentreOfMass, double EnvelopeMass) const
	{
		auto Lever = [Axis, &CentreOfMass](const FVector& Position)
		{
			const FVector Offset = Position - CentreOfMass;
			const double Horizontal = Axis == 0 ? Offset.X : Offset.Y;
			return Horizontal * Horizontal + Offset.Z * Offset.Z;
		};
		double Inertia = 0.0;
		for (const FPointMass& Mass : Masses) { Inertia += Mass.Mass * Lever(Mass.Position); }
		const double Radius = RigEnvelopeRadius(Envelope.Volume);
		Inertia += EnvelopeMass * (0.4 * Radius * Radius + Lever(Envelope.CentreOfLift));
		return FMath::Max(Inertia, BuoyancyTuning::MinAttitudeInertia);
	}

	bool FRigBuoyancy::IsPastCrushDepth() const
	{
		return FAtmosphereModel::IsPastCrushDepth(ToModelAltitude(State.Altitude));
	}

	// --- Stepping ------------------------------------------------------------------------------------------------

	void FRigBuoyancy::SetState(const FRigFlightState& InState)
	{
		State = InState;
		PreviousState = InState;
		Accumulator = 0.0;
		StepCount = 0;
	}

	int32 FRigBuoyancy::Advance(double FrameSeconds)
	{
		// A tiny tolerance so frame times that sum exactly to whole steps (1/30 s = 2 steps) do not lose one to
		// rounding.
		constexpr double Tolerance = 1.0e-9;
		Accumulator += FMath::Max(FrameSeconds, 0.0);
		int32 Steps = 0;
		while (Accumulator + Tolerance >= BuoyancyTuning::FixedStep && Steps < BuoyancyTuning::MaxStepsPerFrame)
		{
			Step(BuoyancyTuning::FixedStep);
			Accumulator = FMath::Max(Accumulator - BuoyancyTuning::FixedStep, 0.0);
			++Steps;
		}
		if (Accumulator + Tolerance >= BuoyancyTuning::FixedStep)
		{
			// A long stall: drop whole steps rather than fall further behind.
			Accumulator = FMath::Fmod(Accumulator, BuoyancyTuning::FixedStep);
		}
		return Steps;
	}

	FRigFlightState FRigBuoyancy::GetInterpolatedState() const
	{
		return LerpFlightState(PreviousState, State, FMath::Clamp(Accumulator / BuoyancyTuning::FixedStep, 0.0, 1.0));
	}

	void FRigBuoyancy::Step(double Dt)
	{
		PreviousState = State;
		++StepCount;
		if (Dt <= 0.0) { return; }

		const FRigForces Forces = ComputeForces();

		// Vertical: semi-implicit Euler (speed first, then position), which keeps an oscillator's energy bounded.
		const double VerticalAcceleration =
			(Forces.Lift - Forces.Weight - Forces.Drag - Forces.Damping + Forces.External) / Forces.EffectiveMass;
		State.VerticalSpeed += VerticalAcceleration * Dt;
		State.Altitude += State.VerticalSpeed * Dt;

		// F10: sideways drift. Only an external force starts it, so a rig without one skips this (and stays exactly as
		// it was before F10). The envelope's drag is the same law as vertically, on the same cross-section, and acts
		// at the centre of lift; the rig's whole effective mass (hardware, gas and added air) is moved.
		// F19: the engine's thrust pushes the same way; the hull's drag joins the envelope's (SideDragFactor).
		const bool bExternal = !ExternalForce.IsZero() || !Thrust.IsZero() || State.DriftSpeedX != 0.0 || State.DriftSpeedY != 0.0;
		FVector SideDrag = FVector::ZeroVector;
		if (bExternal)
		{
			const double DragFactor = SideDragFactor(Forces.AmbientDensity, Envelope.Volume);
			const double Speed = FMath::Sqrt(State.DriftSpeedX * State.DriftSpeedX + State.DriftSpeedY * State.DriftSpeedY);
			SideDrag = FVector(-DragFactor * Speed * State.DriftSpeedX, -DragFactor * Speed * State.DriftSpeedY, 0.0);
			State.DriftSpeedX += (ExternalForce.X + Thrust.X + SideDrag.X) / Forces.EffectiveMass * Dt;
			State.DriftSpeedY += (ExternalForce.Y + Thrust.Y + SideDrag.Y) / Forces.EffectiveMass * Dt;
			State.DriftX += State.DriftSpeedX * Dt;
			State.DriftY += State.DriftSpeedY * Dt;
		}

		// Attitude: lift pushes up at the centre of lift; the rig turns about its centre of mass. With D the centre of
		// mass relative to the centre of lift in the rig frame, the moments are
		//   pitch (nose up):         M = L (-Dx cos(pitch) + Dz sin(pitch))
		//   roll (right side down):  M = L ( Dy cos(roll)  + Dz sin(roll))
		// They vanish when the centre of mass hangs straight below the centre of lift, so the rig settles at
		// tan(pitch) = Dx / Dz and tan(roll) = -Dy / Dz: leaning toward the load (Dz is negative for a rig hanging
		// below its envelope). Their slopes give the stiffness used for damping.
		const FVector CentreOfMass = GetCentreOfMass();
		const FVector D = CentreOfMass - Envelope.CentreOfLift;
		const double Lift = Forces.Lift;
		const double EnvelopeMass = Forces.EffectiveMass - GetTotalMass();

		// F10: moments of the external force at its point and of the side drag at the centre of lift, about the centre
		// of mass (r = point - centre of mass): pitch (nose up) r.x F.z - r.z F.x, roll (right side down)
		// r.z F.y - r.y F.z. Lift checks the signs: r = -D, F = (0, 0, L) gives -D.x L and D.y L, as below.
		double ExternalPitch = 0.0;
		double ExternalRoll = 0.0;
		if (bExternal)
		{
			const FVector R = ExternalPoint - CentreOfMass;
			const FVector RDrag = Envelope.CentreOfLift - CentreOfMass;
			ExternalPitch = R.X * ExternalForce.Z - R.Z * ExternalForce.X - RDrag.Z * SideDrag.X;
			ExternalRoll = R.Z * ExternalForce.Y - R.Y * ExternalForce.Z + RDrag.Z * SideDrag.Y;
			// F19: the thrust at the engine's hub, the same way.
			const FVector RThrust = ThrustPoint - CentreOfMass;
			ExternalPitch += RThrust.X * Thrust.Z - RThrust.Z * Thrust.X;
			ExternalRoll += RThrust.Z * Thrust.Y - RThrust.Y * Thrust.Z;
		}

		auto Rotate = [Dt](double& Angle, double& Rate, double Moment, double Stiffness, double Inertia)
		{
			const double Damping = 2.0 * BuoyancyTuning::AttitudeDampingRatio * FMath::Sqrt(FMath::Max(Stiffness, 0.0) * Inertia);
			Rate += (Moment - Damping * Rate) / Inertia * Dt;
			Angle += Rate * Dt;
		};

		{
			const double C = FMath::Cos(State.Pitch);
			const double S = FMath::Sin(State.Pitch);
			const double Moment = Lift * (-D.X * C + D.Z * S) + ExternalPitch;
			const double Stiffness = -Lift * (D.X * S + D.Z * C);
			Rotate(State.Pitch, State.PitchRate, Moment, Stiffness, AttitudeInertia(0, CentreOfMass, EnvelopeMass));
		}
		{
			const double C = FMath::Cos(State.Roll);
			const double S = FMath::Sin(State.Roll);
			const double Moment = Lift * (D.Y * C + D.Z * S) + ExternalRoll;
			const double Stiffness = Lift * (D.Y * S - D.Z * C);
			Rotate(State.Roll, State.RollRate, Moment, Stiffness, AttitudeInertia(1, CentreOfMass, EnvelopeMass));
		}
	}
}
