// The rig's engine (backlog F19). See GaspEngine.h for the physics and conventions, GaspEngineTuning.h for every
// tunable number.

#include "Sim/GaspEngine.h"

#include "Sim/GaspBuoyancy.h"
#include "Sim/GaspEngineTuning.h"
#include "Sim/GaspFluids.h"
#include "Sim/GaspGas.h"

namespace Gasp::Sim
{
	namespace
	{
		constexpr int32 EngineIndexOf(EGasSpecies Species) { return static_cast<int32>(Species); }
	}

	void FRigEngine::Install(int32 InMethanePiece, int32 InOxygenPiece, const FVector& InHubPosition)
	{
		MethanePiece = InMethanePiece;
		OxygenPiece = InOxygenPiece;
		HubPosition = InHubPosition;
		if (!IsInstalled())
		{
			Throttle = 0.0;
			Readout = FRigEngineReadout();
		}
	}

	void FRigEngine::SetThrottle(double InThrottle)
	{
		Throttle = FMath::Clamp(InThrottle, 0.0, 1.0);
	}

	void FRigEngine::SetHeading(double Degrees)
	{
		Heading = FMath::UnwindDegrees(Degrees);
	}

	double FRigEngine::DiscArea()
	{
		const double Radius = 0.5 * EngineTuning::PropellerDiameter;
		return UE_DOUBLE_PI * Radius * Radius;
	}

	double FRigEngine::PropellerThrust(double Power, double Inflow, double AirDensity, double Area)
	{
		const double Useful = EngineTuning::PropellerEfficiency * FMath::Max(Power, 0.0);
		const double RhoA2 = 2.0 * FMath::Max(AirDensity, 0.0) * FMath::Max(Area, 0.0);
		if (Useful <= 0.0 || RhoA2 <= 0.0)
		{
			return 0.0;
		}
		// Going backwards through the air the disc works in a messier state (the vortex ring); count it as standing.
		const double V = FMath::Max(Inflow, 0.0);
		// Power absorbed at a thrust T: T (V + w(T)), rising with T. Bracket the root between nothing and the smaller of
		// the static thrust and Useful / V (the thrust if the disc added no speed at all), then bisect.
		auto PowerAt = [V, RhoA2](double T) { return T * (0.5 * V + FMath::Sqrt(0.25 * V * V + T / RhoA2)); };
		double High = FMath::Pow(RhoA2 * Useful * Useful, 1.0 / 3.0);
		if (V > 0.0)
		{
			High = FMath::Min(High, Useful / V);
		}
		double Low = 0.0;
		for (int32 Iteration = 0; Iteration < 80 && High - Low > 1.0e-9 * High; ++Iteration)
		{
			const double Middle = 0.5 * (Low + High);
			(PowerAt(Middle) < Useful ? Low : High) = Middle;
		}
		return 0.5 * (Low + High);
	}

	FVector FRigEngine::Step(FFluidSystem& Fluids, const FRigFlightState& State, double AmbientPressure, double AmbientDensity,
		double AmbientTemperature, double Dt)
	{
		Readout = FRigEngineReadout();
		const double HeadingRadians = FMath::DegreesToRadians(Heading);
		const FVector Direction(FMath::Cos(HeadingRadians), FMath::Sin(HeadingRadians), 0.0);
		Readout.Inflow = State.DriftSpeedX * Direction.X + State.DriftSpeedY * Direction.Y;
		if (!IsInstalled() || Throttle <= 0.0 || Dt <= 0.0)
		{
			return FVector::ZeroVector;
		}

		// A feed gives only what its pressure can push out against the air (as F4's burner).
		auto Available = [&Fluids, AmbientPressure](int32 Piece, EGasSpecies Species)
		{
			const FFluidVolume* Network = Fluids.GetNetwork(Fluids.GetNetworkOf(Piece));
			if (!Network) { return 0.0; }
			const double Pressure = Network->GetPressure();
			if (Pressure <= AmbientPressure) { return 0.0; }
			return Network->GetGasMoles(Species) * (1.0 - AmbientPressure / Pressure);
		};
		const double Wanted = Throttle * EngineTuning::MethanePerSecond * Dt;
		double Burned = FMath::Min3(Wanted, Available(MethanePiece, EGasSpecies::CH4), 0.5 * Available(OxygenPiece, EGasSpecies::O2));
		Readout.bStarved = Burned < Wanted * (1.0 - 1.0e-9);
		if (Burned <= 0.0)
		{
			return FVector::ZeroVector;
		}

		// CH4 + 2 O2 -> CO2 + 2 H2O. Take exactly what came out, so every atom is accounted for.
		const FFluidContents Fuel = Fluids.TakeGas(MethanePiece, EGasSpecies::CH4, Burned);
		const FFluidContents Oxidiser = Fluids.TakeGas(OxygenPiece, EGasSpecies::O2, 2.0 * Burned);
		const double FuelMoles = Fuel.GasMoles[EngineIndexOf(EGasSpecies::CH4)];
		const double OxygenMoles = Oxidiser.GasMoles[EngineIndexOf(EGasSpecies::O2)];
		Burned = FMath::Min(FuelMoles, 0.5 * OxygenMoles);
		const FName Sink(EngineTuning::ExhaustSinkName);
		FFluidContents Leftover;
		Leftover.GasMoles[EngineIndexOf(EGasSpecies::CH4)] = FuelMoles - Burned;
		Leftover.GasMoles[EngineIndexOf(EGasSpecies::O2)] = OxygenMoles - 2.0 * Burned;
		if (Leftover.GetTotalMoles() > 0.0)
		{
			// Unburned feed (only if a tank ran dry mid-step) leaves with the exhaust.
			Fluids.AddToSink(Sink, Leftover);
		}
		FFluidContents Exhaust;
		Exhaust.GasMoles[EngineIndexOf(EGasSpecies::CO2)] = Burned;
		Exhaust.GasMoles[EngineIndexOf(EGasSpecies::H2O)] = 2.0 * Burned;
		Exhaust.InternalEnergy = Burned * FFluidVolume::GasMolarEnergy(EGasSpecies::CO2, AmbientTemperature)
			+ 2.0 * Burned * FFluidVolume::GasMolarEnergy(EGasSpecies::H2O, AmbientTemperature);
		Fluids.AddToSink(Sink, Exhaust);
		MethaneBurned += Burned;
		OxygenBurned += 2.0 * Burned;

		Readout.MethaneBurnRate = Burned / Dt;
		Readout.OxygenBurnRate = 2.0 * Burned / Dt;
		Readout.MethaneKgPerMinute = Readout.MethaneBurnRate * MolarMassOf(EGasSpecies::CH4) * 60.0;
		Readout.OxygenKgPerMinute = Readout.OxygenBurnRate * MolarMassOf(EGasSpecies::O2) * 60.0;
		Readout.ShaftPower = Readout.MethaneBurnRate * EngineTuning::MethaneHeatOfCombustion * EngineTuning::ThermalEfficiency;
		Readout.Thrust = PropellerThrust(Readout.ShaftPower, Readout.Inflow, AmbientDensity, DiscArea());
		return Direction * Readout.Thrust;
	}
}
