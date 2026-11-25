// Tests for the heat model (backlog F4). They check rules: the reactor alone holds a light rig and not a heavy one,
// burning climbs, the burn uses hydrogen and oxygen at the stated rate and stoichiometry with every atom accounted for
// through F3, the vent drops lift, a climb cools the gas exactly as adiabatic expansion says, a small exchanger makes
// the reactor cut back, and frame rate does not matter. Float altitudes and gas temperatures come from the model's own
// code. ExampleNumbers prints the numbers table for Steve and the stability report.

#include "Misc/AutomationTest.h"
#include "Play/Vitals/GaspVitalsTuning.h"
#include "Sim/GaspAtmosphere.h"
#include "Sim/GaspBuoyancy.h"
#include "Sim/GaspFluids.h"
#include "Sim/GaspFluidTuning.h"
#include "Sim/GaspHeat.h"
#include "Sim/GaspHeatTuning.h"

#if WITH_DEV_AUTOMATION_TESTS

namespace
{
	constexpr EAutomationTestFlags HeatTestFlags = EAutomationTestFlags::EditorContext | EAutomationTestFlags::EngineFilter;

	/** F2's reference envelope: 100,000 m^3, centre of lift 40 m above the deck. */
	constexpr double HeatTestVolume = 100000.0;

	/** The light rig is F2's 10 t rig; the heavy one carries another tonne. */
	constexpr double HeatLightRigMass = 10000.0;
	constexpr double HeatHeavyRigMass = 11000.0;

	Gasp::Sim::FEnvelopeConfig HeatTestEnvelope()
	{
		Gasp::Sim::FEnvelopeConfig Envelope;
		Envelope.Volume = HeatTestVolume;
		Envelope.CentreOfLift = FVector(0.0, 0.0, 40.0);
		return Envelope;
	}

	/** A rig of the given mass: the envelope's fabric (1 t) at the centre of lift, the rest on the deck centre line. */
	Gasp::Sim::FRigHeatModel MakeHeatRig(double Mass, const Gasp::Sim::FRigHeatConfig& Config = Gasp::Sim::FRigHeatConfig())
	{
		Gasp::Sim::FRigHeatModel Rig(HeatTestEnvelope(), Config);
		Rig.GetBuoyancy().AddMass(Mass - 1000.0, FVector(0.0, 0.0, 0.0));
		Rig.GetBuoyancy().AddMass(1000.0, FVector(0.0, 0.0, 40.0));
		return Rig;
	}

	int64 HeatStepsFor(double Seconds)
	{
		return FMath::RoundToInt64(Seconds / Gasp::Sim::HeatTuning::FixedStep);
	}

	void HeatRunFor(Gasp::Sim::FRigHeatModel& Rig, double Seconds)
	{
		const int64 Steps = HeatStepsFor(Seconds);
		for (int64 Step = 0; Step < Steps; ++Step) { Rig.Step(); }
	}

	/** A tank of one gas at a pressure and temperature, as F3 contents. */
	Gasp::Sim::FFluidContents HeatTankOf(Gasp::Sim::EGasSpecies Species, double Volume, double Pressure, double Kelvin)
	{
		Gasp::Sim::FFluidContents Contents;
		const double Moles = Pressure * Volume / (Gasp::Sim::GasConstant * Kelvin);
		Contents.GasMoles[static_cast<int32>(Species)] = Moles;
		Contents.InternalEnergy = Moles * Gasp::Sim::FFluidVolume::GasMolarEnergy(Species, Kelvin);
		return Contents;
	}

	/** Burner plumbing: a hydrogen tank and an oxygen tank, 200 bar at the working layer's 165 K. */
	struct FHeatBurnerTanks
	{
		Gasp::Sim::FFluidSystem Fluids;
		int32 HydrogenTank = 0;
		int32 OxygenTank = 0;

		FHeatBurnerTanks(double HydrogenVolume, double OxygenVolume)
		{
			HydrogenTank = Fluids.AddPieceWithContents(HydrogenVolume, HeatTankOf(Gasp::Sim::EGasSpecies::H2, HydrogenVolume, 2.0e7, 165.0));
			OxygenTank = Fluids.AddPieceWithContents(OxygenVolume, HeatTankOf(Gasp::Sim::EGasSpecies::O2, OxygenVolume, 2.0e7, 165.0));
		}

		void Connect(Gasp::Sim::FRigHeatModel& Rig)
		{
			Rig.AttachFluids(&Fluids);
			Rig.SetBurnerFeeds(HydrogenTank, OxygenTank);
		}
	};

	/** Everything in the plumbing, networks and sinks, as element moles. */
	double HeatElementTotal(const Gasp::Sim::FFluidSystem& Fluids, Gasp::Sim::EElement Element)
	{
		double Total = Fluids.GetTotalContents().GetElementMoles(Element);
		for (const TPair<FName, Gasp::Sim::FFluidContents>& Sink : Fluids.GetSinks()) { Total += Sink.Value.GetElementMoles(Element); }
		return Total;
	}

	/** F6's resting suit oxygen use in game time, kg per minute. */
	double HeatSuitOxygenKgPerMinute()
	{
		return GaspVitalsTuning::RestingOxygenPerSecond * GaspVitalsTuning::BodyTimeScale * 60.0;
	}

	struct FHeatTrace
	{
		double MinAltitude = TNumericLimits<double>::Max();
		double MaxAltitude = -TNumericLimits<double>::Max();
	};

	/** Runs and logs the altitude every LogSeconds; returns the range it covered. */
	FHeatTrace HeatRunAndTrace(FAutomationTestBase& Test, Gasp::Sim::FRigHeatModel& Rig, double Seconds, double LogSeconds, const TCHAR* Label)
	{
		FHeatTrace Trace;
		const int64 Steps = HeatStepsFor(Seconds);
		const int64 LogEvery = HeatStepsFor(LogSeconds);
		for (int64 Step = 1; Step <= Steps; ++Step)
		{
			Rig.Step();
			const double Altitude = Rig.GetBuoyancy().GetState().Altitude;
			Trace.MinAltitude = FMath::Min(Trace.MinAltitude, Altitude);
			Trace.MaxAltitude = FMath::Max(Trace.MaxAltitude, Altitude);
			if (LogEvery > 0 && Step % LogEvery == 0)
			{
				const Gasp::Sim::FRigHeatReadout& Out = Rig.GetReadout();
				Test.AddInfo(FString::Printf(TEXT("%s t=%5.0f s: altitude %8.2f m, speed %+.3f m/s, gas %.2f K (air %.1f K), coolant %.1f K, non-H2 %.3f"),
					Label, Step * Gasp::Sim::HeatTuning::FixedStep, Altitude, Rig.GetBuoyancy().GetState().VerticalSpeed,
					Out.GasTemperature, Out.AmbientTemperature, Out.CoolantTemperature, Out.AirFraction));
			}
		}
		return Trace;
	}
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspHeatReactorHoldsTest, "Gasp.Sim.Heat.ReactorAloneHoldsLightRig", HeatTestFlags)
bool FGaspHeatReactorHoldsTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;

	// At rest at its heated float altitude, the light rig holds for an hour with nobody at the helm.
	FRigHeatModel Rig = MakeHeatRig(HeatLightRigMass);
	Rig.InitialiseAtHeatedFloat();
	const double Float = Rig.GetBuoyancy().GetState().Altitude;
	const double SteadyGas = Rig.GetGasTemperature();
	TestTrue(TEXT("The light rig floats on the reactor alone, above the working layer"), Float > 0.0 && Float < 500.0);
	HeatRunFor(Rig, 3600.0);
	AddInfo(FString::Printf(TEXT("10 t on %.1f MW: heated float %.2f m, gas %.2f K; after 1 h unattended: %.4f m, %.4f K"),
		Rig.GetConfig().ReactorThermalPower / 1.0e6, Float, SteadyGas, Rig.GetBuoyancy().GetState().Altitude, Rig.GetGasTemperature()));
	TestTrue(TEXT("It holds its altitude for an hour (within 0.05 m)"), FMath::Abs(Rig.GetBuoyancy().GetState().Altitude - Float) < 0.05);
	TestTrue(TEXT("Its gas holds the steady temperature (within 0.05 K)"), FMath::Abs(Rig.GetGasTemperature() - SteadyGas) < 0.05);
	TestTrue(TEXT("The coolant is steady too: the exchanger passes the reactor's heat"),
		FMath::Abs(Rig.GetReadout().ExchangerHeat - Rig.GetReadout().ReactorHeat) < 0.001 * Rig.GetReadout().ReactorHeat);

	// Pushed 10 m down with nobody at the helm, it comes back toward its float altitude without running away.
	FRigHeatModel Pushed = MakeHeatRig(HeatLightRigMass);
	FRigFlightState Start;
	Start.Altitude = Float - 10.0;
	Pushed.Initialise(Start, SteadyGas);
	const FHeatTrace Trace = HeatRunAndTrace(*this, Pushed, 3.0 * 3600.0, 1800.0, TEXT("10 t pushed down 10 m"));
	const double FinalError = Pushed.GetBuoyancy().GetState().Altitude - Float;
	TestTrue(TEXT("Pushed down, it never runs away (stays within 15 m of its float altitude)"),
		Trace.MinAltitude > Float - 15.0 && Trace.MaxAltitude < Float + 15.0);
	TestTrue(TEXT("Pushed down, it is back within 2.5 m after 3 h"), FMath::Abs(FinalError) < 2.5);
	TestTrue(TEXT("Pushed down, it is at rest after 3 h"), FMath::Abs(Pushed.GetBuoyancy().GetState().VerticalSpeed) < 0.01);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspHeatHeavyRigTest, "Gasp.Sim.Heat.HeavyRigNeedsBurn", HeatTestFlags)
bool FGaspHeatHeavyRigTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;

	// The heavy rig starts floating at altitude 0 with its gas as hot as that needs (as if it had been burning).
	const double FloatingGas = FRigBuoyancy::RequiredGasTemperature(HeatHeavyRigMass, 0.0, HeatTestVolume);
	FRigFlightState Start;

	FRigHeatModel Alone = MakeHeatRig(HeatHeavyRigMass);
	TestTrue(TEXT("The reactor alone cannot keep the heavy rig's gas that hot"),
		Alone.SteadyGasTemperature(0.0, 1.0) < FloatingGas);
	TestTrue(TEXT("The heavy rig's heated float altitude is below the working layer"), Alone.FindHeatedFloatAltitude() < 0.0);
	Alone.Initialise(Start, FloatingGas);
	HeatRunFor(Alone, 1800.0);
	const double SankTo = Alone.GetBuoyancy().GetState().Altitude;

	FRigHeatModel Burning = MakeHeatRig(HeatHeavyRigMass);
	FHeatBurnerTanks Tanks(10.0, 10.0);
	Tanks.Connect(Burning);
	Burning.Initialise(Start, FloatingGas);
	Burning.SetBurnerThrottle(1.0);
	double Lowest = 0.0;
	for (int64 Step = 0; Step < HeatStepsFor(1800.0); ++Step)
	{
		Burning.Step();
		Lowest = FMath::Min(Lowest, Burning.GetBuoyancy().GetState().Altitude);
	}
	const double ClimbedTo = Burning.GetBuoyancy().GetState().Altitude;

	AddInfo(FString::Printf(TEXT("11 t from altitude 0, 30 min: reactor alone %.2f m (heated float %.2f m); with full burn %.2f m, climbing at %.3f m/s, lowest %.3f m"),
		SankTo, Alone.FindHeatedFloatAltitude(), ClimbedTo, Burning.GetBuoyancy().GetState().VerticalSpeed, Lowest));
	TestTrue(TEXT("On the reactor alone the heavy rig sinks (over 10 m in 30 min)"), SankTo < -10.0);
	TestTrue(TEXT("With full burn it never drops below its start (holds)"), Lowest > -0.5);
	TestTrue(TEXT("With full burn it climbs (over 50 m in 30 min) and is still climbing"),
		ClimbedTo > 50.0 && Burning.GetBuoyancy().GetState().VerticalSpeed > 0.0);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspHeatBurnRateTest, "Gasp.Sim.Heat.BurnRateAndConservation", HeatTestFlags)
bool FGaspHeatBurnRateTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;

	FRigHeatModel Rig = MakeHeatRig(HeatLightRigMass);
	FHeatBurnerTanks Tanks(2.0, 0.2);
	Tanks.Connect(Rig);
	Rig.InitialiseAtHeatedFloat();

	const double HydrogenBefore = Tanks.Fluids.GetNetwork(Tanks.Fluids.GetNetworkOf(Tanks.HydrogenTank))->GetGasMoles(EGasSpecies::H2);
	const double OxygenBefore = Tanks.Fluids.GetNetwork(Tanks.Fluids.GetNetworkOf(Tanks.OxygenTank))->GetGasMoles(EGasSpecies::O2);
	const double HBefore = HeatElementTotal(Tanks.Fluids, EElement::H);
	const double OBefore = HeatElementTotal(Tanks.Fluids, EElement::O);

	// Half throttle for exactly 10 s.
	constexpr double Throttle = 0.5;
	Rig.SetBurnerThrottle(Throttle);
	HeatRunFor(Rig, 10.0);
	const double Seconds = HeatStepsFor(10.0) * HeatTuning::FixedStep;
	const double ExpectedHydrogen = Throttle * Rig.GetConfig().BurnerHeatPower / HeatTuning::HydrogenHeatOfCombustion * Seconds;
	TestEqual(TEXT("Hydrogen burned at the stated rate (power / heat of combustion)"), Rig.GetHydrogenBurned(), ExpectedHydrogen, 1.0e-9 * ExpectedHydrogen);
	TestEqual(TEXT("Oxygen burned is half the hydrogen (2 H2 + O2 -> 2 H2O)"), Rig.GetOxygenBurned(), 0.5 * ExpectedHydrogen, 1.0e-9 * ExpectedHydrogen);
	TestEqual(TEXT("Water made equals the hydrogen burned"), Rig.GetWaterMade(), ExpectedHydrogen, 1.0e-9 * ExpectedHydrogen);
	TestEqual(TEXT("The tuning's full-throttle oxygen rate matches the model's"), Rig.GetReadout().OxygenKgPerMinute / Throttle, HeatTuning::BurnerOxygenKgPerMinute,
		1.0e-9 * HeatTuning::BurnerOxygenKgPerMinute);

	const double HydrogenAfter = Tanks.Fluids.GetNetwork(Tanks.Fluids.GetNetworkOf(Tanks.HydrogenTank))->GetGasMoles(EGasSpecies::H2);
	const double OxygenAfter = Tanks.Fluids.GetNetwork(Tanks.Fluids.GetNetworkOf(Tanks.OxygenTank))->GetGasMoles(EGasSpecies::O2);
	TestEqual(TEXT("The hydrogen tank lost what was burned"), HydrogenBefore - HydrogenAfter, Rig.GetHydrogenBurned(), 1.0e-9 * HydrogenBefore);
	TestEqual(TEXT("The oxygen tank lost what was burned"), OxygenBefore - OxygenAfter, Rig.GetOxygenBurned(), 1.0e-9 * OxygenBefore);
	const FFluidContents* Exhaust = Tanks.Fluids.GetSink(FName(HeatTuning::BurnerExhaustSinkName));
	TestTrue(TEXT("The water went to the exhaust sink"), Exhaust && FMath::IsNearlyEqual(Exhaust->GetMoles(EGasSpecies::H2O), Rig.GetWaterMade(), 1.0e-9 * Rig.GetWaterMade()));
	TestEqual(TEXT("Hydrogen atoms are conserved through F3"), HeatElementTotal(Tanks.Fluids, EElement::H), HBefore, 1.0e-9 * HBefore);
	TestEqual(TEXT("Oxygen atoms are conserved through F3"), HeatElementTotal(Tanks.Fluids, EElement::O), OBefore, 1.0e-9 * OBefore);

	// Burn until the small oxygen tank can no longer push gas out against the air: the burner flames out, and every
	// atom is still accounted for.
	Rig.SetBurnerThrottle(1.0);
	HeatRunFor(Rig, 600.0);
	TestTrue(TEXT("With the oxygen tank down to ambient pressure, the burner burns (next to) nothing"),
		Rig.GetReadout().HydrogenBurnRate < 1.0e-6 * HeatTuning::BurnerHydrogenPerSecond);
	TestEqual(TEXT("Hydrogen atoms are conserved through a flame-out"), HeatElementTotal(Tanks.Fluids, EElement::H), HBefore, 1.0e-9 * HBefore);
	TestEqual(TEXT("Oxygen atoms are conserved through a flame-out"), HeatElementTotal(Tanks.Fluids, EElement::O), OBefore, 1.0e-9 * OBefore);
	AddInfo(FString::Printf(TEXT("A 0.2 m3 oxygen tank at 200 bar (%.1f kg) fed %.1f s of full burn; full burn uses %.1f kg O2/min, %.0f times the suit's %.1f g/min"),
		OxygenBefore * MolarMassOf(EGasSpecies::O2), Rig.GetOxygenBurned() / HeatTuning::BurnerOxygenPerSecond,
		HeatTuning::BurnerOxygenKgPerMinute, HeatTuning::BurnerOxygenKgPerMinute / HeatSuitOxygenKgPerMinute(), HeatSuitOxygenKgPerMinute() * 1000.0));
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspHeatVentTest, "Gasp.Sim.Heat.VentDropsLift", HeatTestFlags)
bool FGaspHeatVentTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;

	FRigHeatModel Control = MakeHeatRig(HeatLightRigMass);
	Control.InitialiseAtHeatedFloat();
	FRigHeatModel Vented = MakeHeatRig(HeatLightRigMass);
	Vented.InitialiseAtHeatedFloat();
	const double Start = Vented.GetBuoyancy().GetState().Altitude;

	Vented.SetVentOpening(1.0);
	HeatRunFor(Control, 10.0);
	HeatRunFor(Vented, 10.0);
	const double LiftLost = Control.GetBuoyancy().ComputeForces().Lift - Vented.GetBuoyancy().ComputeForces().Lift;
	AddInfo(FString::Printf(TEXT("10 s fully open: %.0f mol vented (%.2f%% of the gas), gas %.2f -> %.2f K, non-H2 %.4f, lift down %.0f N (%.1f kg)"),
		Vented.GetGasVented(), 100.0 * Vented.GetGasVented() / Control.GetGasMoles(), Control.GetGasTemperature(), Vented.GetGasTemperature(),
		Vented.GetReadout().AirFraction, LiftLost, LiftLost / 10.4));
	TestTrue(TEXT("The vent lets gas out"), Vented.GetGasVented() > 0.0);
	TestTrue(TEXT("Cold air replaces it: the gas cools"), Vented.GetGasTemperature() < Control.GetGasTemperature() - 0.1);
	TestTrue(TEXT("Lift drops"), LiftLost > 0.0);

	Vented.SetVentOpening(0.0);
	HeatRunFor(Control, 120.0);
	HeatRunFor(Vented, 120.0);
	const double Dropped = Control.GetBuoyancy().GetState().Altitude - Vented.GetBuoyancy().GetState().Altitude;
	AddInfo(FString::Printf(TEXT("Two minutes after a 10 s vent: %.2f m below the control rig, sinking at %.3f m/s"),
		Dropped, -Vented.GetBuoyancy().GetState().VerticalSpeed));
	TestTrue(TEXT("The vented rig descends (over 5 m below the control in 2 min)"), Dropped > 5.0);
	TestTrue(TEXT("The control rig held"), FMath::Abs(Control.GetBuoyancy().GetState().Altitude - Start) < 0.01);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspHeatExpansionTest, "Gasp.Sim.Heat.ClimbCoolsByExpansion", HeatTestFlags)
bool FGaspHeatExpansionTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;

	// No heat in or out: reactor off, no exchanger, no skin loss. Only the climb changes the gas temperature.
	FRigHeatConfig Config;
	Config.EnvelopeSkinLossCoefficient = 0.0;
	Config.ExchangerEffectiveness = 0.0;
	FRigHeatModel Rig = MakeHeatRig(9000.0, Config);
	Rig.SetReactorThrottle(0.0);
	FRigFlightState Start;
	const double StartGas = FRigBuoyancy::RequiredGasTemperature(HeatLightRigMass, 0.0, HeatTestVolume);
	Rig.Initialise(Start, StartGas);
	const double StartPressure = Rig.GetReadout().AmbientPressure;
	const double StartAir = Rig.GetReadout().AmbientTemperature;

	// The 9 t rig with a 10 t rig's gas climbs. Watch every climbing step, and stop at the first that is not.
	bool bTookInAir = false;
	int64 Steps = 0;
	double EndPressure = StartPressure;
	double EndGas = StartGas;
	double EndAltitude = 0.0;
	double EndAir = StartAir;
	double EndMoles = Rig.GetGasMoles();
	for (int64 Step = 0; Step < HeatStepsFor(3600.0); ++Step)
	{
		const double Before = Rig.GetBuoyancy().GetState().Altitude;
		Rig.Step();
		if (Rig.GetBuoyancy().GetState().Altitude <= Before) { break; }
		++Steps;
		bTookInAir |= Rig.GetReadout().AirIntake > 0.0;
		EndPressure = Rig.GetReadout().AmbientPressure;
		EndGas = Rig.GetGasTemperature();
		EndAltitude = Rig.GetBuoyancy().GetState().Altitude;
		EndAir = Rig.GetReadout().AmbientTemperature;
		EndMoles = Rig.GetGasMoles();
	}
	const double MolarCp = FluidTuning::GasHeatCapacity[static_cast<int32>(EGasSpecies::H2)] + GasConstant;
	const double Adiabatic = StartGas * FMath::Pow(EndPressure / StartPressure, GasConstant / MolarCp);
	AddInfo(FString::Printf(TEXT("Climbed %.2f m in %.0f s: pressure %.0f -> %.0f Pa, gas %.3f -> %.3f K (adiabatic %.3f K), air %.3f -> %.3f K"),
		EndAltitude, Steps * HeatTuning::FixedStep, StartPressure, EndPressure, StartGas, EndGas, Adiabatic, StartAir, EndAir));
	TestTrue(TEXT("The rig climbed"), EndAltitude > 1.0);
	TestFalse(TEXT("A climbing envelope only spills gas; no air comes in"), bTookInAir);
	TestTrue(TEXT("The gas cooled"), EndGas < StartGas - 0.1);
	TestEqual(TEXT("It cooled exactly as adiabatic expansion says: T (P'/P)^(R/Cp)"), EndGas, Adiabatic, 1.0e-9 * StartGas);
	TestEqual(TEXT("Spilling keeps the gas filling the envelope at ambient pressure (P V = N R T)"),
		EndMoles * GasConstant * EndGas, EndPressure * HeatTestVolume, 1.0e-9 * EndPressure * HeatTestVolume);
	TestTrue(TEXT("The gas cooled more than the air it climbed through"), StartGas - EndGas > StartAir - EndAir);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspHeatExchangerTest, "Gasp.Sim.Heat.SmallExchangerCutsReactorBack", HeatTestFlags)
bool FGaspHeatExchangerTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;

	FRigHeatConfig Config;
	Config.ExchangerCapacity = 1.0e6;
	FRigHeatModel Rig = MakeHeatRig(HeatLightRigMass, Config);
	Rig.InitialiseAtHeatedFloat();
	double Hottest = 0.0;
	for (int64 Step = 0; Step < HeatStepsFor(3600.0); ++Step)
	{
		Rig.Step();
		Hottest = FMath::Max(Hottest, Rig.GetCoolantTemperature());
	}
	AddInfo(FString::Printf(TEXT("1 MW exchanger on a 2.5 MW reactor: coolant peaked at %.1f K, reactor cut back to %.3f MW, electric %.1f kW"),
		Hottest, Rig.GetReadout().ReactorHeat / 1.0e6, Rig.GetReadout().ElectricPower / 1.0e3));
	TestTrue(TEXT("The loop never passes its limit"), Hottest <= Config.CoolantMaxTemperature);
	TestEqual(TEXT("The reactor cuts back to what the exchanger can pass"), Rig.GetReadout().ReactorHeat, Config.ExchangerCapacity, 0.01 * Config.ExchangerCapacity);
	TestEqual(TEXT("The exchanger runs at its capacity"), Rig.GetReadout().ExchangerHeat, Config.ExchangerCapacity, 1.0e-6 * Config.ExchangerCapacity);
	TestTrue(TEXT("Electric power falls with the cutback"), Rig.GetReadout().ElectricPower < 0.5 * Config.ReactorElectricPower);
	return true;
}

namespace
{
	/** A scripted run for the frame-rate test: every 300 steps it switches between burning, venting, dumping ballast
	 *  and coasting. Near each switch it shortens the frame to 1 ms so every run switches at the same step. */
	struct FHeatScriptedRun
	{
		Gasp::Sim::FRigHeatModel Rig;
		FHeatBurnerTanks Tanks;
		int32 Ballast = 0;

		FHeatScriptedRun()
			: Rig(MakeHeatRig(HeatLightRigMass))
			, Tanks(5.0, 5.0)
		{
			Ballast = Rig.GetBuoyancy().AddMass(500.0, FVector(0.0, 0.0, 0.0));
			Rig.SetBallastMass(Ballast);
			Tanks.Connect(Rig);
			Rig.InitialiseAtHeatedFloat();
		}

		void Act(int64 Step)
		{
			const int64 Phase = (Step / 300) % 4;
			Rig.SetBurnerThrottle(Phase == 0 ? 1.0 : 0.0);
			Rig.SetVentOpening(Phase == 2 ? 0.5 : 0.0);
			Rig.SetBallastDumpOpen(Phase == 1);
		}

		template <typename FrameSource>
		void RunToStep(int64 Target, FrameSource Next)
		{
			constexpr int64 ActEvery = 300;
			Act(0);
			while (Rig.GetStepCount() < Target)
			{
				const int64 NextAct = FMath::Min((Rig.GetStepCount() / ActEvery + 1) * ActEvery, Target);
				const int64 Remaining = NextAct - Rig.GetStepCount();
				double Frame = Next();
				if (Frame >= static_cast<double>(Remaining - 1) * Gasp::Sim::HeatTuning::FixedStep)
				{
					Frame = 0.001;
				}
				const int64 Before = Rig.GetStepCount();
				Rig.Advance(Frame);
				if (Rig.GetStepCount() != Before && Rig.GetStepCount() % ActEvery == 0)
				{
					Act(Rig.GetStepCount());
				}
			}
		}
	};
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspHeatFrameRateTest, "Gasp.Sim.Heat.FrameRateIndependent", HeatTestFlags)
bool FGaspHeatFrameRateTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;

	constexpr int64 Target = 7200;   // 2 minutes
	FHeatScriptedRun Steady;
	Steady.RunToStep(Target, [] { return 1.0 / 60.0; });

	FHeatScriptedRun Fast;
	Fast.RunToStep(Target, [] { return 1.0 / 144.0; });

	FHeatScriptedRun Ragged;
	FRandomStream Random(1234);
	Ragged.RunToStep(Target, [&Random] { return Random.FRandRange(0.004, 0.120); });

	for (const FHeatScriptedRun* Run : { &Fast, &Ragged })
	{
		TestTrue(TEXT("Same step count"), Run->Rig.GetStepCount() == Steady.Rig.GetStepCount());
		TestTrue(TEXT("Altitude is identical at the same step count"),
			Run->Rig.GetBuoyancy().GetState().Altitude == Steady.Rig.GetBuoyancy().GetState().Altitude);
		TestTrue(TEXT("Vertical speed is identical"),
			Run->Rig.GetBuoyancy().GetState().VerticalSpeed == Steady.Rig.GetBuoyancy().GetState().VerticalSpeed);
		TestTrue(TEXT("Gas temperature is identical"), Run->Rig.GetGasTemperature() == Steady.Rig.GetGasTemperature());
		TestTrue(TEXT("Coolant temperature is identical"), Run->Rig.GetCoolantTemperature() == Steady.Rig.GetCoolantTemperature());
		TestTrue(TEXT("Gas moles are identical"), Run->Rig.GetGasMoles() == Steady.Rig.GetGasMoles());
		TestTrue(TEXT("Hydrogen burned is identical"), Run->Rig.GetHydrogenBurned() == Steady.Rig.GetHydrogenBurned());
		TestTrue(TEXT("Ballast dumped is identical"), Run->Rig.GetBallastDumped() == Steady.Rig.GetBallastDumped());
	}
	AddInfo(FString::Printf(TEXT("After 2 min of scripted burn, ballast, vent, coast: altitude %.4f m, gas %.4f K, %.1f mol H2 burned, %.0f kg ballast dumped"),
		Steady.Rig.GetBuoyancy().GetState().Altitude, Steady.Rig.GetGasTemperature(), Steady.Rig.GetHydrogenBurned(), Steady.Rig.GetBallastDumped()));
	TestTrue(TEXT("The script exercised the burner"), Steady.Rig.GetHydrogenBurned() > 0.0);
	TestTrue(TEXT("The script exercised the ballast dump"), Steady.Rig.GetBallastDumped() > 0.0);
	TestTrue(TEXT("The script exercised the vent"), Steady.Rig.GetGasVented() > 0.0);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspHeatNumbersTest, "Gasp.Sim.Heat.ExampleNumbers", HeatTestFlags)
bool FGaspHeatNumbersTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;

	const FRigHeatConfig Config;
	{
		FRigHeatModel Probe = MakeHeatRig(HeatLightRigMass);
		AddInfo(FString::Printf(TEXT("Envelope %.0f m3: skin %.0f m2, U %.2f W/(m2 K); reactor %.2f MW thermal, %.0f kW electric; burner %.1f MW"),
			HeatTestVolume, Probe.GetSkinArea(), Config.EnvelopeSkinLossCoefficient, Config.ReactorThermalPower / 1.0e6,
			Config.ReactorElectricPower / 1.0e3, Config.BurnerHeatPower / 1.0e6));
	}

	// Reactor needed to float each rig unattended at the working layer (altitude 0).
	for (const double Mass : { 8000.0, 9000.0, 10000.0, 11000.0, 12000.0 })
	{
		FRigHeatModel Rig = MakeHeatRig(Mass);
		AddInfo(FString::Printf(TEXT("%.0f t: floats at altitude 0 with gas at %.1f K, which needs %.3f MW delivered; on the %.1f MW reactor it floats at %.1f m"),
			Mass / 1000.0, FRigBuoyancy::RequiredGasTemperature(Mass, 0.0, HeatTestVolume),
			FRigHeatModel::RequiredHeat(Mass, 0.0, HeatTestVolume, Config.EnvelopeSkinLossCoefficient) / 1.0e6,
			Config.ReactorThermalPower / 1.0e6, Rig.FindHeatedFloatAltitude()));
	}
	const double Needed = FRigHeatModel::RequiredHeat(HeatLightRigMass, 0.0, HeatTestVolume, Config.EnvelopeSkinLossCoefficient);
	TestTrue(TEXT("The stated reactor floats the 10 t rig at the working layer"), Config.ReactorThermalPower >= Needed);

	// The heated float search assumes lift with the gas at its steady margin over ambient falls with height. Check.
	{
		FRigHeatModel Rig = MakeHeatRig(HeatLightRigMass);
		const FAtmosphereModel& Model = FAtmosphereModel::Get();
		const double Top = Model.TableTop() / BuoyancyTuning::GameToModelAltitudeScale;
		const double Bottom = Model.TableBottom() / BuoyancyTuning::GameToModelAltitudeScale;
		bool bFalls = true;
		double Previous = TNumericLimits<double>::Max();
		for (double Altitude = Bottom; Altitude <= Top; Altitude += 1.0)
		{
			const double Lift = FRigBuoyancy::LiftPerCubicMetre(Altitude, Rig.SteadyGasTemperature(Altitude, 1.0));
			bFalls &= Lift <= Previous;
			Previous = Lift;
		}
		TestTrue(TEXT("Heated lift falls with height over the whole table (one float altitude)"), bFalls);
	}

	// Climb rate on full burn, from the 10 t rig at rest at its heated float.
	{
		FRigHeatModel Rig = MakeHeatRig(HeatLightRigMass);
		FHeatBurnerTanks Tanks(20.0, 20.0);
		Tanks.Connect(Rig);
		Rig.InitialiseAtHeatedFloat();
		const double Start = Rig.GetBuoyancy().GetState().Altitude;
		Rig.SetBurnerThrottle(1.0);
		double Fastest = 0.0;
		double AtOneMinute = 0.0;
		for (int64 Step = 1; Step <= HeatStepsFor(600.0); ++Step)
		{
			Rig.Step();
			Fastest = FMath::Max(Fastest, Rig.GetBuoyancy().GetState().VerticalSpeed);
			if (Step == HeatStepsFor(60.0)) { AtOneMinute = Rig.GetBuoyancy().GetState().Altitude; }
		}
		const double Climbed = Rig.GetBuoyancy().GetState().Altitude - AtOneMinute;
		AddInfo(FString::Printf(TEXT("Full burn on the 10 t rig: %.3f game m/s average over minutes 1-10 (%.1f m/min, %.1f m/s real), fastest %.3f m/s; gas +%.1f K in 10 min; %.1f kg O2 used"),
			Climbed / 540.0, Climbed / 9.0, Climbed / 540.0 * BuoyancyTuning::GameToModelAltitudeScale, Fastest,
			Rig.GetGasTemperature() - Rig.SteadyGasTemperature(Start, 1.0), Rig.GetOxygenBurned() * MolarMassOf(EGasSpecies::O2)));
		AddInfo(FString::Printf(TEXT("Oxygen: full burn %.2f kg/min (%.1f mol/s O2, %.1f mol/s H2); suit at rest %.2f g/min (F6, game time); one minute of burn = %.0f minutes of breathing"),
			HeatTuning::BurnerOxygenKgPerMinute, HeatTuning::BurnerOxygenPerSecond, HeatTuning::BurnerHydrogenPerSecond,
			HeatSuitOxygenKgPerMinute() * 1000.0, HeatTuning::BurnerOxygenKgPerMinute / HeatSuitOxygenKgPerMinute()));
		TestTrue(TEXT("Full burn climbs"), Climbed > 0.0);
	}

	// Stability report: the 10 t rig on the reactor alone, disturbed, then left alone.
	{
		FRigHeatModel Rig = MakeHeatRig(HeatLightRigMass);
		FHeatBurnerTanks Tanks(20.0, 20.0);
		Tanks.Connect(Rig);
		Rig.InitialiseAtHeatedFloat();
		const double Float = Rig.GetBuoyancy().GetState().Altitude;
		Rig.SetBurnerThrottle(1.0);
		HeatRunFor(Rig, 60.0);
		Rig.SetBurnerThrottle(0.0);
		const FHeatTrace Trace = HeatRunAndTrace(*this, Rig, 3.0 * 3600.0, 1800.0, TEXT("After a 60 s full burn"));
		AddInfo(FString::Printf(TEXT("After a 60 s full burn from %.2f m: highest %.2f m, lowest %.2f m, %.2f m after 3 h"),
			Float, Trace.MaxAltitude, Trace.MinAltitude, Rig.GetBuoyancy().GetState().Altitude));
	}
	{
		FRigHeatModel Rig = MakeHeatRig(HeatLightRigMass);
		Rig.InitialiseAtHeatedFloat();
		const double Float = Rig.GetBuoyancy().GetState().Altitude;
		Rig.SetVentOpening(1.0);
		HeatRunFor(Rig, 10.0);
		Rig.SetVentOpening(0.0);
		const FHeatTrace Trace = HeatRunAndTrace(*this, Rig, 3.0 * 3600.0, 1800.0, TEXT("After a 10 s full vent"));
		AddInfo(FString::Printf(TEXT("After a 10 s full vent from %.2f m: lowest %.2f m, %.2f m after 3 h, past crush depth: %s"),
			Float, Trace.MinAltitude, Rig.GetBuoyancy().GetState().Altitude, Rig.GetBuoyancy().IsPastCrushDepth() ? TEXT("yes") : TEXT("no")));
	}
	{
		FRigHeatModel Rig = MakeHeatRig(HeatLightRigMass);
		Rig.InitialiseAtHeatedFloat();
		const double Float = Rig.GetBuoyancy().GetState().Altitude;
		Rig.SetVentOpening(1.0);
		HeatRunFor(Rig, 60.0);
		Rig.SetVentOpening(0.0);
		const FHeatTrace Trace = HeatRunAndTrace(*this, Rig, 3600.0, 600.0, TEXT("After a 60 s full vent"));
		AddInfo(FString::Printf(TEXT("After a 60 s full vent from %.2f m: lowest %.2f m, %.2f m after 1 h, past crush depth: %s"),
			Float, Trace.MinAltitude, Rig.GetBuoyancy().GetState().Altitude, Rig.GetBuoyancy().IsPastCrushDepth() ? TEXT("yes") : TEXT("no")));
	}
	return true;
}

#endif
