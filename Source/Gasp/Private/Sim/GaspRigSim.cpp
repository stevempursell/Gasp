// The whole simulation of one rig (backlog F8). See GaspRigSim.h.

#include "Sim/GaspRigSim.h"

#include "Sim/GaspAtmosphere.h"
#include "Sim/GaspBuoyancyTuning.h"
#include "Sim/GaspHeatTuning.h"
#include "Sim/GaspMachineTuning.h"

namespace Gasp::Sim
{
	namespace
	{
		FRigFlightState RigSimLerpState(const FRigFlightState& A, const FRigFlightState& B, double Alpha)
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

	FRigSim::FRigSim(const FEnvelopeConfig& Envelope, const FRigHeatConfig& InConfig)
		: Heat(Envelope, InConfig)
		, BaseConfig(InConfig)
		, CondenserTemperature(MachineTuning::CondenserDefaultTemperature)
	{
		Heat.AttachFluids(&Fluids);
	}

	// --- Loads -----------------------------------------------------------------------------------------------------

	FRigSim::FLoad* FRigSim::FindLoad(int32 LoadId)
	{
		return Loads.FindByPredicate([LoadId](const FLoad& Load) { return Load.Id == LoadId; });
	}

	const FRigSim::FLoad* FRigSim::FindLoad(int32 LoadId) const
	{
		return Loads.FindByPredicate([LoadId](const FLoad& Load) { return Load.Id == LoadId; });
	}

	double FRigSim::FluidMassOf(const FLoad& Load) const
	{
		double Kg = 0.0;
		for (const int32 Piece : Load.FluidPieces)
		{
			if (Fluids.GetPiece(Piece))
			{
				Kg += Fluids.GetPieceMass(Piece);
			}
		}
		return Kg;
	}

	int32 FRigSim::AddLoad(double DryKg, const FVector& Position, TConstArrayView<int32> FluidPieces)
	{
		FLoad& Load = Loads.AddDefaulted_GetRef();
		Load.Id = NextLoadId++;
		Load.DryKg = FMath::Max(DryKg, 0.0);
		Load.FluidPieces = TArray<int32>(FluidPieces.GetData(), FluidPieces.Num());
		Load.MassId = GetBuoyancy().AddMass(Load.DryKg + FluidMassOf(Load), Position);
		return Load.Id;
	}

	bool FRigSim::SetLoadDryMass(int32 LoadId, double DryKg)
	{
		FLoad* Load = FindLoad(LoadId);
		if (!Load) { return false; }
		Load->DryKg = FMath::Max(DryKg, 0.0);
		return GetBuoyancy().SetMass(Load->MassId, Load->DryKg + FluidMassOf(*Load));
	}

	bool FRigSim::SetLoadPosition(int32 LoadId, const FVector& Position)
	{
		const FLoad* Load = FindLoad(LoadId);
		return Load && GetBuoyancy().SetMassPosition(Load->MassId, Position);
	}

	bool FRigSim::RemoveLoad(int32 LoadId)
	{
		const int32 Index = Loads.IndexOfByPredicate([LoadId](const FLoad& Load) { return Load.Id == LoadId; });
		if (Index == INDEX_NONE) { return false; }
		GetBuoyancy().RemoveMass(Loads[Index].MassId);
		Loads.RemoveAt(Index);
		return true;
	}

	double FRigSim::GetLoadMass(int32 LoadId) const
	{
		const FLoad* Load = FindLoad(LoadId);
		return Load ? Load->DryKg + FluidMassOf(*Load) : 0.0;
	}

	void FRigSim::SyncLoads()
	{
		for (const FLoad& Load : Loads)
		{
			if (!Load.FluidPieces.IsEmpty())
			{
				GetBuoyancy().SetMass(Load.MassId, Load.DryKg + FluidMassOf(Load));
			}
		}
	}

	// --- Machines --------------------------------------------------------------------------------------------------

	void FRigSim::SetReactorInstalled(bool bInstalled)
	{
		bReactorInstalled = bInstalled;
		FRigHeatConfig Config = BaseConfig;
		if (!bInstalled)
		{
			Config.ReactorThermalPower = 0.0;
			Config.ReactorElectricPower = 0.0;
		}
		Heat.SetConfig(Config);
	}

	void FRigSim::SetBurnerFeeds(int32 FuelPiece, int32 OxygenPiece)
	{
		BurnerFuelPiece = FuelPiece;
		BurnerOxygenPiece = OxygenPiece;
		Heat.SetBurnerFeeds(FuelPiece, OxygenPiece);
	}

	int32 FRigSim::AddCondenser(int32 FluidPiece)
	{
		FCondenser& Condenser = Condensers.AddDefaulted_GetRef();
		Condenser.Id = NextCondenserId++;
		Condenser.Piece = FluidPiece;
		return Condenser.Id;
	}

	bool FRigSim::RemoveCondenser(int32 CondenserId)
	{
		return Condensers.RemoveAll([CondenserId](const FCondenser& Condenser) { return Condenser.Id == CondenserId; }) > 0;
	}

	void FRigSim::SetCondenserTemperature(double Kelvin)
	{
		CondenserTemperature = FMath::Max(Kelvin, MachineTuning::CondenserMinTemperature);
	}

	void FRigSim::AddScoop(int32 ScoopId)
	{
		Scoops.AddUnique(ScoopId);
		Fluids.SetScoopRunning(ScoopId, bScoopsRunning);
	}

	void FRigSim::RemoveScoop(int32 ScoopId)
	{
		Scoops.Remove(ScoopId);
	}

	void FRigSim::SetScoopsRunning(bool bRunning)
	{
		bScoopsRunning = bRunning;
		for (const int32 Scoop : Scoops)
		{
			Fluids.SetScoopRunning(Scoop, bRunning);
		}
	}

	// --- Supply ----------------------------------------------------------------------------------------------------

	double FRigSim::FillPiece(int32 PieceId, EGasSpecies Species, double Pressure, double Kelvin)
	{
		const FFluidVolume* Network = Fluids.GetNetwork(Fluids.GetNetworkOf(PieceId));
		if (!Network || Kelvin <= 0.0)
		{
			return 0.0;
		}
		const double Missing = Pressure - Network->GetPressure();
		if (Missing <= 0.0)
		{
			return 0.0;
		}
		const double Moles = Missing * Network->GetGasVolume() / (GasConstant * Kelvin);
		FFluidContents Added;
		Added.GasMoles[static_cast<int32>(Species)] = Moles;
		Added.InternalEnergy = Moles * FFluidVolume::GasMolarEnergy(Species, Kelvin);
		if (!Fluids.AddToPiece(PieceId, Added))
		{
			return 0.0;
		}
		Supplied.Add(Added);
		return Moles;
	}

	FFluidContents FRigSim::GetAllFluid() const
	{
		FFluidContents All = Fluids.GetTotalContents();
		for (const TPair<FName, FFluidContents>& Sink : Fluids.GetSinks())
		{
			All.Add(Sink.Value);
		}
		return All;
	}

	// --- Flying ----------------------------------------------------------------------------------------------------

	void FRigSim::StartFlightAtHeatedFloat()
	{
		SyncLoads();
		Heat.InitialiseAtHeatedFloat();
		PreviousState = GetState();
		Fluids.SetRigAltitude(GetState().Altitude);
		Accumulator = 0.0;
		bFlying = true;
	}

	void FRigSim::StartFlight(const FRigFlightState& State, double GasTemperature)
	{
		SyncLoads();
		Heat.Initialise(State, GasTemperature);
		PreviousState = State;
		Fluids.SetRigAltitude(State.Altitude);
		Accumulator = 0.0;
		bFlying = true;
	}

	double FRigSim::GetAltitude() const
	{
		return bFlying ? GetState().Altitude : GroundAltitude;
	}

	int32 FRigSim::Advance(double FrameSeconds)
	{
		// The same accumulator as F2's, F3's and F4's, so all of them take the same steps for the same frames.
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

	void FRigSim::Step()
	{
		if (bFlying && Hull.IsLost())
		{
			return; // F13: the rig is gone; nothing moves on.
		}
		++StepCount;
		SyncLoads();
		if (StepHook)
		{
			// F10: a tow line sets its pull for this step (and may add a load when it secures a wreck).
			StepHook->PreRigStep(*this, HeatTuning::FixedStep);
		}
		// F19: the engine burns and sets its thrust for this step's flight, from the air where the rig is now.
		FVector Thrust = FVector::ZeroVector;
		if (bFlying && !DebugDiveSpeed.IsSet() && Engine.IsInstalled())
		{
			const FAtmosphereSample Air = FAtmosphereModel::Get().Sample(FRigBuoyancy::ToModelAltitude(GetState().Altitude));
			Thrust = Engine.Step(Fluids, GetState(), Air.Pressure, Air.Density, Air.Temperature, HeatTuning::FixedStep);
		}
		GetBuoyancy().SetThrust(Thrust, Engine.GetHubPosition());
		if (bFlying && DebugDiveSpeed.IsSet())
		{
			// Debug dive: straight down at a fixed speed instead of by buoyancy, the plumbing at the new altitude.
			PreviousState = GetState();
			FRigFlightState State;
			State.Altitude = PreviousState.Altitude - DebugDiveSpeed.GetValue() * HeatTuning::FixedStep;
			State.VerticalSpeed = -DebugDiveSpeed.GetValue();
			GetBuoyancy().SetState(State);
			Fluids.SetRigAltitude(State.Altitude);
			Fluids.Step();
		}
		else if (bFlying)
		{
			PreviousState = GetState();
			// F9: the autopilot trims the controls first, from the state the last step left.
			AltitudeHold.Update(*this, HeatTuning::FixedStep);
			// Buoyancy, then the plumbing at the new altitude (scoops, valves, phases), then the burner and heat.
			Heat.Step();
		}
		else
		{
			Fluids.SetRigAltitude(GroundAltitude);
			Fluids.Step();
		}
		StepCondensers(HeatTuning::FixedStep);
		if (bFlying)
		{
			// F13: the altitude this step ended at decides whether the hull holds.
			Hull.Update(GetState().Altitude, StepCount, HeatTuning::FixedStep);
		}
	}

	void FRigSim::StartDebugDive(double GameAltitude, double DescentSpeed)
	{
		if (!bFlying)
		{
			return;
		}
		FRigFlightState State;
		State.Altitude = GameAltitude;
		State.VerticalSpeed = -DescentSpeed;
		GetBuoyancy().SetState(State);
		PreviousState = State;
		Fluids.SetRigAltitude(GameAltitude);
		DebugDiveSpeed = DescentSpeed; // F12: a negative speed climbs (the hud-dive capture)
		Hull.Reset();
	}

	void FRigSim::StepCondensers(double Dt)
	{
		CondenserHeat = 0.0;
		if (!bCondensersRunning)
		{
			return;
		}
		const double Cap = MachineTuning::CondenserMaxHeat * Dt;
		double Removed = 0.0;
		for (const FCondenser& Condenser : Condensers)
		{
			const int32 NetworkId = Fluids.GetNetworkOf(Condenser.Piece);
			const FFluidVolume* Network = Fluids.GetNetwork(NetworkId);
			if (!Network || Network->IsEmpty() || Network->GetTemperature() <= CondenserTemperature)
			{
				continue;
			}
			// Bring the network to the set point, then give back whatever is beyond this step's cooling power, so the
			// heat taken is exact (latent heat included) and never more than the coil can pull.
			double Taken = Fluids.SetNetworkTemperature(NetworkId, CondenserTemperature);
			if (Taken > Cap)
			{
				Fluids.AddNetworkHeat(NetworkId, Taken - Cap);
				Taken = Cap;
			}
			else if (Taken < 0.0)
			{
				Fluids.AddNetworkHeat(NetworkId, Taken);
				Taken = 0.0;
			}
			Removed += Taken;
		}
		CondenserHeat = Removed / Dt;
		CondenserHeatTotal += Removed;
		if (bFlying && Removed > 0.0)
		{
			// The radiator sits in the envelope's mouth: the heat warms the lifting gas at the next step.
			Heat.AddGasHeat(Removed);
		}
	}

	FRigFlightState FRigSim::GetInterpolatedState() const
	{
		if (!bFlying)
		{
			return GetState();
		}
		return RigSimLerpState(PreviousState, GetState(), FMath::Clamp(Accumulator / HeatTuning::FixedStep, 0.0, 1.0));
	}
}
