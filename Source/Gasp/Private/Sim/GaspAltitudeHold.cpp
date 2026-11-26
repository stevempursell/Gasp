// Altitude hold (backlog F9). See GaspAltitudeHold.h.

#include "Sim/GaspAltitudeHold.h"

#include "Sim/GaspHeat.h"
#include "Sim/GaspRigSim.h"

namespace Gasp::Sim
{
	void FAltitudeHold::Engage(double TargetAltitude)
	{
		Target = TargetAltitude;
		bEngaged = true;
		bReleasePending = false;
	}

	void FAltitudeHold::Disengage()
	{
		if (bEngaged)
		{
			bReleasePending = true;
		}
		bEngaged = false;
	}

	void FAltitudeHold::Update(FRigSim& Sim, double Dt)
	{
		FRigHeatModel& Heat = Sim.GetHeat();
		if (bReleasePending)
		{
			bReleasePending = false;
			if (!IsHeld(EHoldControl::Burner))
			{
				Heat.SetBurnerThrottle(0.0);
			}
			if (!IsHeld(EHoldControl::Vent))
			{
				Heat.SetVentOpening(0.0);
			}
			Readout = FAltitudeHoldReadout();
		}
		const FRigHeatReadout& Heats = Heat.GetReadout();
		if (!bEngaged || !Sim.IsFlying() || Dt <= 0.0 || Heats.GasTemperature <= 0.0)
		{
			return;
		}

		const FRigFlightState& State = Sim.GetState();
		const FRigForces Forces = Sim.GetBuoyancy().ComputeForces();
		const double Mass = Sim.GetTotalMass();
		const double Gravity = Mass > 0.0 ? Forces.Weight / Mass : 0.0;
		const double Volume = Sim.GetBuoyancy().GetEnvelope().Volume;
		const double GasTemperature = Heat.GetGasTemperature();

		// 1-2. Planned climb, and the acceleration towards it.
		const double Planned = FMath::Clamp((Target - State.Altitude) / Config.AltitudeTimeConstant, -Config.MaxDescent, Config.MaxClimb);
		const double Acceleration = FMath::Clamp((Planned - State.VerticalSpeed) / Config.SpeedTimeConstant, -Config.MaxAcceleration, Config.MaxAcceleration);

		// 3. The gas temperature that lifts the rig with that acceleration now. Gas density goes as 1/T at the same
		//    pressure and mix.
		//    F10: an outside pull (a tow line, read off the winch's load cell) counts like weight.
		const double LiftWanted = Forces.Weight + Forces.Drag + Forces.Damping - Forces.External + Forces.EffectiveMass * Acceleration;
		const double DensityWanted = Gravity > 0.0 && Volume > 0.0 ? Forces.AmbientDensity - LiftWanted / (Volume * Gravity) : 0.0;
		double TemperatureWanted = DensityWanted > UE_DOUBLE_KINDA_SMALL_NUMBER
			? GasTemperature * Forces.GasDensity / DensityWanted
			: Config.MaxGasTemperature;
		TemperatureWanted = FMath::Clamp(TemperatureWanted, Heats.AmbientTemperature, Config.MaxGasTemperature);

		// 4. The heat that gets it there: what the gas is losing now, plus closing the gap over a time constant.
		const double Capacity = Heat.GetGasHeatCapacity();
		const double MeanCp = Capacity / FMath::Max(Heat.GetGasMoles(), 1.0);
		const double Losses = Heats.SkinLoss
			+ Capacity * Heats.ExpansionCoolingRate
			+ Heats.AirIntake * MeanCp * (GasTemperature - Heats.AmbientTemperature)
			- Heats.OtherHeat;
		const double HeatWanted = Losses + Capacity * (TemperatureWanted - GasTemperature) / Config.TemperatureTimeConstant;

		// The reactor first, leading its coolant loop.
		const double ReactorPower = Heat.GetConfig().ReactorThermalPower;
		const bool bHasReactor = Sim.IsReactorInstalled() && ReactorPower > 0.0;
		if (bHasReactor && !IsHeld(EHoldControl::Reactor))
		{
			double Throttle = (HeatWanted + Config.ReactorLead * (HeatWanted - Heats.ExchangerHeat)) / ReactorPower;
			// While the hold has the burner lit, the reactor stays at full: the burner's own heat would otherwise talk
			// the reactor down, which would put the burner out, which would bring the reactor back (a flicker).
			if (!IsHeld(EHoldControl::Burner) && Heat.GetBurnerThrottle() > 0.0)
			{
				Throttle = 1.0;
			}
			Heat.SetReactorThrottle(FMath::Clamp(Throttle, 0.0, 1.0));
		}
		const double Reactor = Heat.GetReactorThrottle();
		const bool bReactorFull = !bHasReactor || Reactor >= 1.0;

		// The burner: only with the reactor at full and the rig still needing lift, by the mode's rule. It makes up
		// what the exchanger isn't delivering.
		const FHoldModeSettings& ModeSettings = GetModeSettings();
		const bool bSinking = State.VerticalSpeed < 0.0;
		const bool bBehindPlan = State.VerticalSpeed < Planned;
		bool bBehind = bSinking;
		switch (ModeSettings.BurnerRule)
		{
		case EHoldBurnerRule::WhenBelowBand: bBehind = bSinking || (bBehindPlan && State.Altitude < Target - ModeSettings.BurnBelow); break;
		case EHoldBurnerRule::WhenBehindPlan: bBehind = bBehindPlan; break;
		case EHoldBurnerRule::OnlyWhenSinking: default: break;
		}
		const bool bBurnerAllowed = Sim.HasBurner() && bReactorFull && bBehind;
		if (!IsHeld(EHoldControl::Burner))
		{
			const double BurnerPower = Heat.GetConfig().BurnerHeatPower;
			const double Wanted = bBurnerAllowed && BurnerPower > 0.0
				? FMath::Clamp((HeatWanted - Heats.ExchangerHeat) / BurnerPower, 0.0, 1.0)
				: 0.0;
			const double Current = Heat.GetBurnerThrottle();
			Heat.SetBurnerThrottle(Wanted > Current ? FMath::Min(Wanted, Current + Config.BurnerRise * Dt) : Wanted);
		}

		// The vent: only to stop an overshoot.
		if (!IsHeld(EHoldControl::Vent))
		{
			const bool bOvershooting = State.Altitude > Target && State.VerticalSpeed > 0.0 && (!bHasReactor || Reactor <= 0.0)
				&& Heat.GetBurnerThrottle() <= 0.0;
			const double Opening = bOvershooting && Config.VentBand > 0.0
				? FMath::Clamp((GasTemperature - TemperatureWanted) / Config.VentBand, 0.0, Config.VentMax)
				: 0.0;
			Heat.SetVentOpening(Opening);
		}

		Readout.PlannedClimb = Planned;
		Readout.WantedAcceleration = Acceleration;
		Readout.WantedGasTemperature = TemperatureWanted;
		Readout.GasLosses = Losses;
		Readout.HeatWanted = HeatWanted;
		Readout.Reactor = Heat.GetReactorThrottle();
		Readout.Burner = Heat.GetBurnerThrottle();
		Readout.Vent = Heat.GetVentOpening();
		Readout.bBurnerAllowed = bBurnerAllowed;
	}
}
