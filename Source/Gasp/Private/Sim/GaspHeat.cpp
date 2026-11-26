// Heat model of the rig (backlog F4). See GaspHeat.h for the model and GaspHeatTuning.h for every tunable number.

#include "Sim/GaspHeat.h"

#include "Sim/GaspAtmosphere.h"
#include "Sim/GaspAtmosphereTuning.h"
#include "Sim/GaspBuoyancyTuning.h"
#include "Sim/GaspFluidTuning.h"
#include "Sim/GaspFluids.h"
#include "Sim/GaspHeatTuning.h"

namespace Gasp::Sim
{
	namespace
	{
		/** Molar heat capacity at constant pressure of a gas species, J/(mol K): F3's Cv plus R. */
		double HeatSpeciesCp(int32 Index)
		{
			return FluidTuning::GasHeatCapacity[Index] + GasConstant;
		}

		/** Radius of a sphere of the envelope's volume, m. */
		double HeatEnvelopeRadius(double Volume)
		{
			return FMath::Pow(3.0 * FMath::Max(Volume, 0.0) / (4.0 * UE_DOUBLE_PI), 1.0 / 3.0);
		}

		FAtmosphereSample HeatAirAt(double GameAltitude)
		{
			return FAtmosphereModel::Get().Sample(FRigBuoyancy::ToModelAltitude(GameAltitude));
		}

		FRigFlightState HeatLerpFlightState(const FRigFlightState& A, const FRigFlightState& B, double Alpha)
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

	FRigHeatConfig::FRigHeatConfig()
		: ReactorThermalPower(HeatTuning::ReactorThermalPower)
		, ReactorElectricPower(HeatTuning::ReactorElectricPower)
		, CoolantFlowHeatCapacityRate(HeatTuning::CoolantFlowHeatCapacityRate)
		, ExchangerEffectiveness(HeatTuning::ExchangerEffectiveness)
		, ExchangerCapacity(HeatTuning::ExchangerCapacity)
		, CoolantThermalMass(HeatTuning::CoolantThermalMass)
		, CoolantMaxTemperature(HeatTuning::CoolantMaxTemperature)
		, CoolantCutbackBand(HeatTuning::CoolantCutbackBand)
		, EnvelopeSkinLossCoefficient(HeatTuning::EnvelopeSkinLossCoefficient)
		, BurnerHeatPower(HeatTuning::BurnerHeatPower)
		, VentArea(HeatTuning::VentArea)
		, BallastDumpRate(HeatTuning::BallastDumpRate)
	{
	}

	FRigHeatModel::FRigHeatModel(const FEnvelopeConfig& Envelope, const FRigHeatConfig& InConfig)
		: Config(InConfig)
		, Buoyancy(Envelope)
	{
	}

	// --- Start -----------------------------------------------------------------------------------------------------

	void FRigHeatModel::Initialise(const FRigFlightState& State, double InGasTemperature)
	{
		Buoyancy.SetState(State);
		PreviousFlightState = State;
		const FAtmosphereSample Air = HeatAirAt(State.Altitude);
		GasTemperature = FMath::Max(InGasTemperature, HeatTuning::MinTemperature);
		for (double& Moles : GasMoles) { Moles = 0.0; }
		GasMoles[static_cast<int32>(EGasSpecies::H2)] = Air.Pressure * Buoyancy.GetEnvelope().Volume / (GasConstant * GasTemperature);
		LastPressure = Air.Pressure;

		const double Passed = SteadyDeliveredHeat(ReactorThrottle);
		const double Conductance = FMath::Max(Config.ExchangerEffectiveness * Config.CoolantFlowHeatCapacityRate, UE_DOUBLE_SMALL_NUMBER);
		CoolantTemperature = GasTemperature + Passed / Conductance;

		HydrogenBurned = 0.0;
		OxygenBurned = 0.0;
		WaterMade = 0.0;
		GasVented = 0.0;
		BallastDumped = 0.0;
		PendingGasHeat = 0.0;
		OtherHeatTotal = 0.0;
		Accumulator = 0.0;
		StepCount = 0;

		Readout = FRigHeatReadout();
		Readout.AmbientTemperature = Air.Temperature;
		Readout.AmbientPressure = Air.Pressure;
		Readout.GasTemperature = GasTemperature;
		Readout.CoolantTemperature = CoolantTemperature;
		Readout.GasMoles = GetGasMoles();
		Readout.GasMolarMass = GetGasMolarMass();
		PushToBuoyancy();
	}

	void FRigHeatModel::InitialiseAtHeatedFloat()
	{
		FRigFlightState State;
		State.Altitude = FindHeatedFloatAltitude();
		Initialise(State, SteadyGasTemperature(State.Altitude, ReactorThrottle));
	}

	// --- Controls --------------------------------------------------------------------------------------------------

	void FRigHeatModel::SetReactorThrottle(double Throttle) { ReactorThrottle = FMath::Clamp(Throttle, 0.0, 1.0); }
	void FRigHeatModel::SetBurnerThrottle(double Throttle) { BurnerThrottle = FMath::Clamp(Throttle, 0.0, 1.0); }
	void FRigHeatModel::SetVentOpening(double Opening) { VentOpening = FMath::Clamp(Opening, 0.0, 1.0); }

	void FRigHeatModel::SetBurnerFeeds(int32 HydrogenPiece, int32 OxygenPiece)
	{
		BurnerHydrogenPiece = HydrogenPiece;
		BurnerOxygenPiece = OxygenPiece;
	}

	// --- State -----------------------------------------------------------------------------------------------------

	double FRigHeatModel::GetGasMoles() const
	{
		double Total = 0.0;
		for (const double Moles : GasMoles) { Total += Moles; }
		return Total;
	}

	double FRigHeatModel::GetGasMolarMass() const
	{
		const double Total = GetGasMoles();
		if (Total <= 0.0) { return MolarMassOf(EGasSpecies::H2); }
		double Mass = 0.0;
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index) { Mass += GasMoles[Index] * MolarMassOf(static_cast<EGasSpecies>(Index)); }
		return Mass / Total;
	}

	double FRigHeatModel::GasHeatCapacityAtConstantPressure() const
	{
		double Total = 0.0;
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index) { Total += GasMoles[Index] * HeatSpeciesCp(Index); }
		return Total;
	}

	void FRigHeatModel::PushToBuoyancy()
	{
		Buoyancy.SetGasTemperature(GasTemperature);
		Buoyancy.SetGasMolarMass(GetGasMolarMass());
	}

	// --- Steady state and sizing -----------------------------------------------------------------------------------

	double FRigHeatModel::GetSkinArea() const
	{
		const double Radius = HeatEnvelopeRadius(Buoyancy.GetEnvelope().Volume);
		return 4.0 * UE_DOUBLE_PI * Radius * Radius;
	}

	double FRigHeatModel::SteadyDeliveredHeat(double Throttle) const
	{
		return FMath::Min(Config.ReactorThermalPower * FMath::Clamp(Throttle, 0.0, 1.0), Config.ExchangerCapacity);
	}

	double FRigHeatModel::SteadyGasTemperature(double GameAltitude, double Throttle) const
	{
		const double Loss = FMath::Max(Config.EnvelopeSkinLossCoefficient * GetSkinArea(), UE_DOUBLE_SMALL_NUMBER);
		return HeatAirAt(GameAltitude).Temperature + SteadyDeliveredHeat(Throttle) / Loss;
	}

	double FRigHeatModel::FindHeatedFloatAltitude() const
	{
		// As F2's FindFloatAltitude: scan down from the top for the first altitude where lift reaches the weight, then
		// bisect inside that step. With the gas temperature a fixed margin over ambient, lift per cubic metre is
		// P (M_air / T_air - M_H2 / (T_air + dT)) / R, which falls steadily with height over the whole table
		// (checked by Gasp.Sim.Heat.ExampleNumbers), so the first crossing is the only one.
		const FAtmosphereModel& Model = FAtmosphereModel::Get();
		const double Top = Model.TableTop() / BuoyancyTuning::GameToModelAltitudeScale;
		const double Bottom = Model.TableBottom() / BuoyancyTuning::GameToModelAltitudeScale;
		const double Mass = Buoyancy.GetTotalMass();
		const double Volume = Buoyancy.GetEnvelope().Volume;
		auto Floats = [this, Mass, Volume](double Altitude)
		{
			return FRigBuoyancy::LiftPerCubicMetre(Altitude, SteadyGasTemperature(Altitude, ReactorThrottle)) * Volume >= Mass;
		};
		if (Floats(Top)) { return Top; }
		double High = Top;
		double Low = Top;
		bool bFound = false;
		while (Low > Bottom)
		{
			High = Low;
			Low = FMath::Max(Low - HeatTuning::FloatSearchStep, Bottom);
			if (Floats(Low)) { bFound = true; break; }
		}
		if (!bFound) { return Bottom; }
		for (int32 Iteration = 0; Iteration < 100 && High - Low > 1.0e-9; ++Iteration)
		{
			const double Middle = 0.5 * (Low + High);
			(Floats(Middle) ? Low : High) = Middle;
		}
		return 0.5 * (Low + High);
	}

	double FRigHeatModel::RequiredHeat(double Kilograms, double GameAltitude, double EnvelopeVolume, double SkinLossCoefficient)
	{
		const double Needed = FRigBuoyancy::RequiredGasTemperature(Kilograms, GameAltitude, EnvelopeVolume);
		if (Needed >= TNumericLimits<double>::Max()) { return TNumericLimits<double>::Max(); }
		const double Radius = HeatEnvelopeRadius(EnvelopeVolume);
		const double Area = 4.0 * UE_DOUBLE_PI * Radius * Radius;
		return SkinLossCoefficient * Area * (Needed - HeatAirAt(GameAltitude).Temperature);
	}

	// --- Stepping --------------------------------------------------------------------------------------------------

	int32 FRigHeatModel::Advance(double FrameSeconds)
	{
		// Same accumulator as FRigBuoyancy::Advance and FFluidSystem::Advance.
		constexpr double Tolerance = 1.0e-9;
		Accumulator += FMath::Max(FrameSeconds, 0.0);
		int32 Steps = 0;
		while (Accumulator + Tolerance >= HeatTuning::FixedStep && Steps < HeatTuning::MaxStepsPerFrame)
		{
			Step();
			Accumulator = FMath::Max(Accumulator - HeatTuning::FixedStep, 0.0);
			++Steps;
		}
		if (Accumulator + Tolerance >= HeatTuning::FixedStep)
		{
			Accumulator = FMath::Fmod(Accumulator, HeatTuning::FixedStep);
		}
		return Steps;
	}

	FRigFlightState FRigHeatModel::GetInterpolatedState() const
	{
		return HeatLerpFlightState(PreviousFlightState, Buoyancy.GetState(), FMath::Clamp(Accumulator / HeatTuning::FixedStep, 0.0, 1.0));
	}

	void FRigHeatModel::Step()
	{
		PreviousFlightState = Buoyancy.GetState();
		++StepCount;
		Buoyancy.Step(HeatTuning::FixedStep);
		if (Fluids)
		{
			Fluids->SetRigAltitude(Buoyancy.GetState().Altitude);
			Fluids->Step();
		}
		StepHeat(HeatTuning::FixedStep);
	}

	void FRigHeatModel::StepHeat(double Dt)
	{
		const FAtmosphereSample Air = HeatAirAt(Buoyancy.GetState().Altitude);
		Readout = FRigHeatReadout();
		Readout.AmbientTemperature = Air.Temperature;
		Readout.AmbientPressure = Air.Pressure;

		// Ballast: dump water at a fixed rate until the tank is empty.
		if (bBallastDumpOpen && BallastMassId != 0)
		{
			const double Held = Buoyancy.GetMassOf(BallastMassId);
			const double Dumped = FMath::Min(Held, Config.BallastDumpRate * Dt);
			if (Dumped > 0.0)
			{
				Buoyancy.SetMass(BallastMassId, Held - Dumped);
				BallastDumped += Dumped;
			}
		}

		// Reactor and coolant loop. The reactor cuts back over the band below the loop's limit.
		const double Cutback = FMath::Clamp((Config.CoolantMaxTemperature - CoolantTemperature) / FMath::Max(Config.CoolantCutbackBand, UE_DOUBLE_SMALL_NUMBER), 0.0, 1.0);
		const double ReactorHeat = Config.ReactorThermalPower * ReactorThrottle * Cutback;
		Readout.ReactorHeat = ReactorHeat;
		Readout.ElectricPower = Config.ReactorElectricPower * ReactorThrottle * Cutback;
		const double ExchangerHeat = FMath::Clamp(
			Config.ExchangerEffectiveness * Config.CoolantFlowHeatCapacityRate * (CoolantTemperature - GasTemperature), 0.0, Config.ExchangerCapacity);
		Readout.ExchangerHeat = ExchangerHeat;
		CoolantTemperature = FMath::Max(
			CoolantTemperature + (ReactorHeat - ExchangerHeat) * Dt / FMath::Max(Config.CoolantThermalMass, UE_DOUBLE_SMALL_NUMBER), HeatTuning::MinTemperature);

		// Burner: 2 H2 + O2 -> 2 H2O. A feed gives only what its pressure can push out against the ambient air.
		double Burned = 0.0;
		if (BurnerThrottle > 0.0 && Fluids)
		{
			auto Available = [this, &Air](int32 Piece, EGasSpecies Species)
			{
				const FFluidVolume* Network = Fluids->GetNetwork(Fluids->GetNetworkOf(Piece));
				if (!Network) { return 0.0; }
				const double Pressure = Network->GetPressure();
				if (Pressure <= Air.Pressure) { return 0.0; }
				return Network->GetGasMoles(Species) * (1.0 - Air.Pressure / Pressure);
			};
			const double Wanted = BurnerThrottle * Config.BurnerHeatPower / HeatTuning::HydrogenHeatOfCombustion * Dt;
			Burned = FMath::Min3(Wanted, Available(BurnerHydrogenPiece, EGasSpecies::H2), 2.0 * Available(BurnerOxygenPiece, EGasSpecies::O2));
			if (Burned > 0.0)
			{
				const FFluidContents Fuel = Fluids->TakeGas(BurnerHydrogenPiece, EGasSpecies::H2, Burned);
				const FFluidContents Oxidiser = Fluids->TakeGas(BurnerOxygenPiece, EGasSpecies::O2, 0.5 * Burned);
				// Take exactly what came out, in proportion, so every atom is accounted for.
				Burned = FMath::Min(Fuel.GasMoles[static_cast<int32>(EGasSpecies::H2)], 2.0 * Oxidiser.GasMoles[static_cast<int32>(EGasSpecies::O2)]);
				FFluidContents Leftover;
				Leftover.GasMoles[static_cast<int32>(EGasSpecies::H2)] = Fuel.GasMoles[static_cast<int32>(EGasSpecies::H2)] - Burned;
				Leftover.GasMoles[static_cast<int32>(EGasSpecies::O2)] = Oxidiser.GasMoles[static_cast<int32>(EGasSpecies::O2)] - 0.5 * Burned;
				if (Leftover.GetTotalMoles() > 0.0)
				{
					// Unburned feed (only if a tank ran dry mid-step) leaves with the exhaust.
					Fluids->AddToSink(FName(HeatTuning::BurnerExhaustSinkName), Leftover);
				}
				FFluidContents Water;
				Water.GasMoles[static_cast<int32>(EGasSpecies::H2O)] = Burned;
				Water.InternalEnergy = Burned * FFluidVolume::GasMolarEnergy(EGasSpecies::H2O, GasTemperature);
				Fluids->AddToSink(FName(HeatTuning::BurnerExhaustSinkName), Water);
				HydrogenBurned += Burned;
				OxygenBurned += 0.5 * Burned;
				WaterMade += Burned;
			}
		}
		const double BurnerHeat = Burned * HeatTuning::HydrogenHeatOfCombustion / Dt;
		Readout.BurnerHeat = BurnerHeat;
		Readout.HydrogenBurnRate = Burned / Dt;
		Readout.OxygenBurnRate = 0.5 * Burned / Dt;
		Readout.OxygenKgPerMinute = Readout.OxygenBurnRate * MolarMassOf(EGasSpecies::O2) * 60.0;

		// The gas follows ambient pressure: adiabatic expansion on a climb, compression on a descent.
		const double MolesBefore = GetGasMoles();
		if (MolesBefore > 0.0 && LastPressure > 0.0)
		{
			const double MolarCp = GasHeatCapacityAtConstantPressure() / MolesBefore;
			const double Expanded = GasTemperature * FMath::Pow(Air.Pressure / LastPressure, GasConstant / MolarCp);
			Readout.ExpansionCoolingRate = (GasTemperature - Expanded) / Dt;
			GasTemperature = Expanded;
		}
		LastPressure = Air.Pressure;

		// Heat in and out, at constant pressure: the gas that the heat pushes out of the mouth leaves at the gas
		// temperature, so it does not change the temperature of what stays.
		const double SkinLoss = Config.EnvelopeSkinLossCoefficient * GetSkinArea() * (GasTemperature - Air.Temperature);
		Readout.SkinLoss = SkinLoss;
		const double OtherHeat = PendingGasHeat / Dt;
		Readout.OtherHeat = OtherHeat;
		OtherHeatTotal += PendingGasHeat;
		PendingGasHeat = 0.0;
		const double Capacity = GasHeatCapacityAtConstantPressure();
		if (Capacity > 0.0)
		{
			GasTemperature = FMath::Max(GasTemperature + (ExchangerHeat + BurnerHeat + OtherHeat - SkinLoss) * Dt / Capacity, HeatTuning::MinTemperature);
		}

		// Crown vent: hot gas out at the top, driven by the buoyant head over the envelope's height.
		if (VentOpening > 0.0 && MolesBefore > 0.0)
		{
			const double GasDensity = Air.Pressure * GetGasMolarMass() / (GasConstant * GasTemperature);
			const double Height = 2.0 * HeatEnvelopeRadius(Buoyancy.GetEnvelope().Volume);
			const double Head = FMath::Max(Air.Density - GasDensity, 0.0) * AtmosphereTuning::Gravity * Height;
			const double Flow = HeatTuning::VentDischargeCoefficient * Config.VentArea * VentOpening * FMath::Sqrt(2.0 * Head / FMath::Max(GasDensity, UE_DOUBLE_SMALL_NUMBER));
			const double Total = GetGasMoles();
			const double Leaving = FMath::Min(Flow * Air.Pressure / (GasConstant * GasTemperature) * Dt, 0.5 * Total);
			if (Leaving > 0.0)
			{
				const double Keep = 1.0 - Leaving / Total;
				for (double& Moles : GasMoles) { Moles *= Keep; }
				GasVented += Leaving;
				Readout.VentFlow = Leaving / Dt;
			}
		}

		BreatheTo(Air.Pressure, Air.Temperature, Air.Composition, Dt);
		PushToBuoyancy();

		Readout.GasTemperature = GasTemperature;
		Readout.CoolantTemperature = CoolantTemperature;
		Readout.GasMoles = GetGasMoles();
		Readout.GasMolarMass = GetGasMolarMass();
		Readout.AirFraction = Readout.GasMoles > 0.0 ? 1.0 - GasMoles[static_cast<int32>(EGasSpecies::H2)] / Readout.GasMoles : 0.0;
	}

	void FRigHeatModel::BreatheTo(double Pressure, double AmbientTemperature, const FGasComposition& AmbientComposition, double Dt)
	{
		const double Room = Pressure * Buoyancy.GetEnvelope().Volume / GasConstant;   // P V / R: moles x temperature that fit
		const double Moles = GetGasMoles();
		if (Moles <= 0.0) { return; }
		const double Fits = Room / GasTemperature;
		if (Moles >= Fits)
		{
			// Too much gas for the room: the excess spills out of the mouth at the gas temperature.
			const double Keep = Fits / Moles;
			for (double& Each : GasMoles) { Each *= Keep; }
			return;
		}

		// Too little: ambient air comes in at ambient temperature and mixes. Enthalpy is conserved and the mixture must
		// fill the room at ambient pressure:
		//   (H + n c_a T_a) (N + n) = (P V / R) (C + n c_a),  with H = C T the gas's enthalpy and C its heat capacity.
		// That is a quadratic in n with one positive root.
		double AmbientCp = 0.0;
		double CompositionSum = 0.0;
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
		{
			AmbientCp += AmbientComposition.MoleFraction[Index] * HeatSpeciesCp(Index);
			CompositionSum += AmbientComposition.MoleFraction[Index];
		}
		if (CompositionSum <= 0.0) { return; }
		AmbientCp /= CompositionSum;
		const double Capacity = GasHeatCapacityAtConstantPressure();
		const double Enthalpy = Capacity * GasTemperature;
		const double A = AmbientCp * AmbientTemperature;
		const double B = Enthalpy + AmbientCp * AmbientTemperature * Moles - Room * AmbientCp;
		const double C = Capacity * (Moles * GasTemperature - Room);   // negative: the gas does not fill the room
		const double Discriminant = FMath::Max(B * B - 4.0 * A * C, 0.0);
		const double Denominator = B + FMath::Sqrt(Discriminant);
		if (Denominator <= 0.0) { return; }
		const double Intake = -2.0 * C / Denominator;
		if (Intake <= 0.0) { return; }
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
		{
			GasMoles[Index] += Intake * AmbientComposition.MoleFraction[Index] / CompositionSum;
		}
		GasTemperature = (Enthalpy + Intake * AmbientCp * AmbientTemperature) / (Capacity + Intake * AmbientCp);
		Readout.AirIntake = Intake / Dt;
	}
}
