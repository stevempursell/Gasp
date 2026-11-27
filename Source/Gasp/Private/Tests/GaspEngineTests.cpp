// Tests for the engine (backlog F19), on a headless FRigSim. They check rules: the propeller's thrust is momentum
// theory's (static thrust from the closed form, power balance at speed, less thrust moving and in thinner air), the
// sideways drag is the envelope's plus the hull's, the rig reaches the speed where thrust meets drag and pushes the way
// the engine points, the burn is one methane to two oxygen with every atom of the exhaust accounted for, the rig gets
// lighter by exactly the propellant burned, an empty feed stops the engine, two identical runs agree to the bit, and the
// methane separator keeps only methane at the rate the air holds it. ExampleNumbers prints the numbers for the report.

#include "Misc/AutomationTest.h"
#include "Sim/GaspAtmosphere.h"
#include "Sim/GaspBuoyancy.h"
#include "Sim/GaspBuoyancyTuning.h"
#include "Sim/GaspEngine.h"
#include "Sim/GaspEngineTuning.h"
#include "Sim/GaspFluidTuning.h"
#include "Sim/GaspFluids.h"
#include "Sim/GaspHeatTuning.h"
#include "Sim/GaspRigSim.h"

#if WITH_DEV_AUTOMATION_TESTS

namespace GaspEngineTest
{
	using namespace Gasp::Sim;

	constexpr EAutomationTestFlags EngineTestFlags = EAutomationTestFlags::EditorContext | EAutomationTestFlags::EngineFilter;
	constexpr int32 EngineStepsPerSecond = 60;

	/** The working layer's air (game altitude 0, the 1 bar level). */
	FAtmosphereSample EngineWorkingAir()
	{
		return FAtmosphereModel::Get().Sample(FRigBuoyancy::ToModelAltitude(0.0));
	}

	/** A rig like the starter one with an engine plant: 9,925 kg of hardware, a methane tank and an oxygen tank (the
	 *  piece table's 2.5 m^3 and 380 kg, filled as the engine demo fills them), and the engine (450 kg) with its hub
	 *  4.2 m above the deck. Flying at its heated float. */
	struct FEngineRig
	{
		FRigSim Sim;
		int32 Methane = 0;
		int32 Oxygen = 0;
		int32 MethaneTankLoad = 0;
		int32 OxygenTankLoad = 0;

		explicit FEngineRig(double MethaneBar = 10.0, double OxygenBar = 50.0)
		{
			FFluidSystem& Fluids = Sim.GetFluids();
			Methane = Fluids.AddPiece(2.5);
			Oxygen = Fluids.AddPiece(2.5);
			Sim.AddLoad(9925.0, FVector(0.0, 0.0, 1.0));
			MethaneTankLoad = Sim.AddLoad(380.0, FVector(-4.75, 3.75, 1.0), { Methane });
			OxygenTankLoad = Sim.AddLoad(380.0, FVector(-1.75, 3.75, 1.0), { Oxygen });
			Sim.AddLoad(450.0, FVector(-3.25, 3.75, 1.0));
			if (MethaneBar > 0.0) { Sim.FillPiece(Methane, EGasSpecies::CH4, MethaneBar * 1.0e5, 165.0); }
			if (OxygenBar > 0.0) { Sim.FillPiece(Oxygen, EGasSpecies::O2, OxygenBar * 1.0e5, 165.0); }
			Sim.GetEngine().Install(Methane, Oxygen, FVector(-3.25, 3.75, EngineTuning::HubHeight));
			Sim.StartFlightAtHeatedFloat();
		}

		void RunSeconds(double Seconds)
		{
			const int32 Steps = (int32)FMath::RoundToInt(Seconds * EngineStepsPerSecond);
			for (int32 Step = 0; Step < Steps; ++Step)
			{
				Sim.Step();
			}
		}

		double Speed() const
		{
			const FRigFlightState& S = Sim.GetState();
			return FMath::Sqrt(S.DriftSpeedX * S.DriftSpeedX + S.DriftSpeedY * S.DriftSpeedY);
		}

		double Gas(int32 Piece, EGasSpecies Species) const
		{
			const FFluidVolume* Network = Sim.GetFluids().GetNetwork(Sim.GetFluids().GetNetworkOf(Piece));
			return Network ? Network->GetGasMoles(Species) + Network->GetCondensedMoles(Species) : 0.0;
		}
	};

	/** The speed where the propeller's thrust meets the sideways drag, by bisection on (thrust - drag), which falls
	 *  as speed rises: an equilibrium worked out without stepping the rig. */
	double EngineEquilibriumSpeed(double Power, double Density, double EnvelopeVolume)
	{
		const double K = FRigBuoyancy::SideDragFactor(Density, EnvelopeVolume);
		double Low = 0.0, High = 100.0;
		for (int32 I = 0; I < 200; ++I)
		{
			const double V = 0.5 * (Low + High);
			(FRigEngine::PropellerThrust(Power, V, Density, FRigEngine::DiscArea()) > K * V * V ? Low : High) = V;
		}
		return 0.5 * (Low + High);
	}
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspEngineThrustTest, "Gasp.Sim.Engine.PropellerThrust", GaspEngineTest::EngineTestFlags)
bool FGaspEngineThrustTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	const double Rho = GaspEngineTest::EngineWorkingAir().Density;
	const double Area = FRigEngine::DiscArea();
	const double P = EngineTuning::ShaftPower;
	const double Useful = EngineTuning::PropellerEfficiency * P;

	// Standing still: the closed form T^3 = 2 rho A (eta P)^2.
	const double Static = FRigEngine::PropellerThrust(P, 0.0, Rho, Area);
	TestEqual(TEXT("Static thrust is momentum theory's closed form"), Static, FMath::Pow(2.0 * Rho * Area * Useful * Useful, 1.0 / 3.0), Static * 1.0e-8);

	// Moving: thrust times (inflow plus the speed the disc adds) is the useful power, and thrust falls as speed rises.
	double Last = Static;
	for (const double V : { 0.5, 2.0, 5.0, 10.0, 30.0 })
	{
		const double T = FRigEngine::PropellerThrust(P, V, Rho, Area);
		const double Added = -0.5 * V + FMath::Sqrt(0.25 * V * V + T / (2.0 * Rho * Area));
		TestEqual(FString::Printf(TEXT("Power balance at %.1f m/s"), V), T * (V + Added), Useful, Useful * 1.0e-7);
		TestTrue(FString::Printf(TEXT("Less thrust at %.1f m/s than slower"), V), T < Last);
		TestTrue(FString::Printf(TEXT("Thrust at %.1f m/s under eta P / V"), V), T < Useful / V);
		Last = T;
	}
	// Going backwards counts as standing still; no power or no air, no thrust; thinner air, less thrust; more power, more.
	TestEqual(TEXT("Backwards is static"), FRigEngine::PropellerThrust(P, -3.0, Rho, Area), Static);
	TestEqual(TEXT("No power, no thrust"), FRigEngine::PropellerThrust(0.0, 0.0, Rho, Area), 0.0);
	TestEqual(TEXT("No air, no thrust"), FRigEngine::PropellerThrust(P, 0.0, 0.0, Area), 0.0);
	TestTrue(TEXT("Thinner air gives less thrust"), FRigEngine::PropellerThrust(P, 0.0, 0.5 * Rho, Area) < Static);
	TestTrue(TEXT("More power gives more thrust"), FRigEngine::PropellerThrust(2.0 * P, 3.0, Rho, Area) > FRigEngine::PropellerThrust(P, 3.0, Rho, Area));
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspEngineDragTest, "Gasp.Sim.Engine.SideDrag", GaspEngineTest::EngineTestFlags)
bool FGaspEngineDragTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	const double Rho = GaspEngineTest::EngineWorkingAir().Density;
	const double Volume = 100000.0;
	const double Radius = FMath::Pow(3.0 * Volume / (4.0 * UE_DOUBLE_PI), 1.0 / 3.0);
	const double Expected = 0.5 * Rho * (BuoyancyTuning::EnvelopeDragCoefficient * UE_DOUBLE_PI * Radius * Radius + BuoyancyTuning::HullSideDragArea);
	TestEqual(TEXT("Sideways drag factor is the envelope's plus the hull's"), FRigBuoyancy::SideDragFactor(Rho, Volume), Expected, Expected * 1.0e-12);
	TestTrue(TEXT("Drag grows with density"), FRigBuoyancy::SideDragFactor(2.0 * Rho, Volume) > FRigBuoyancy::SideDragFactor(Rho, Volume));

	// A rig coasting with no force slows down, and never turns round.
	FRigBuoyancy Rig;
	Rig.AddMass(10000.0, FVector(0.0, 0.0, 0.0));
	Rig.SetGasTemperature(Rig.RequiredGasTemperature(10000.0, 0.0, 100000.0));
	FRigFlightState State;
	State.DriftSpeedX = 5.0;
	Rig.SetState(State);
	double Last = 5.0;
	bool bSlows = true;
	for (int32 Step = 0; Step < 60 * 60; ++Step)
	{
		Rig.Step(BuoyancyTuning::FixedStep);
		bSlows &= Rig.GetState().DriftSpeedX < Last && Rig.GetState().DriftSpeedX > 0.0;
		Last = Rig.GetState().DriftSpeedX;
	}
	TestTrue(TEXT("A coasting rig slows without turning round"), bSlows);
	TestTrue(TEXT("A minute of coasting loses most of 5 m/s"), Last < 2.5);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspEngineTopSpeedTest, "Gasp.Sim.Engine.TopSpeed", GaspEngineTest::EngineTestFlags)
bool FGaspEngineTopSpeedTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	GaspEngineTest::FEngineRig Rig;
	Rig.Sim.GetEngine().SetThrottle(1.0);
	Rig.Sim.GetEngine().SetHeading(90.0);   // straight to starboard

	// It speeds up steadily and settles. (As propellant burns the rig lightens and climbs a little into thinner air, so
	// its top speed creeps down a hair: allow a millimetre a second of that.)
	double Last = 0.0, Fastest = 0.0;
	bool bRises = true;
	for (int32 Second = 0; Second < 300; ++Second)
	{
		Rig.RunSeconds(1.0);
		bRises &= Rig.Speed() >= Last - 1.0e-3;
		Last = Rig.Speed();
		Fastest = FMath::Max(Fastest, Last);
	}
	TestTrue(TEXT("Speeds up and settles"), bRises);
	TestTrue(FString::Printf(TEXT("Never overshoots (fastest %.4f, now %.4f m/s)"), Fastest, Last), Fastest <= 1.005 * Last);
	const FRigFlightState& S = Rig.Sim.GetState();
	TestTrue(FString::Printf(TEXT("Pushing to starboard moves it to starboard (Y %.1f m)"), S.DriftY), S.DriftY > 1000.0);
	TestTrue(FString::Printf(TEXT("And not along the bow (X %.6f m)"), S.DriftX), FMath::Abs(S.DriftX) < 1.0e-6 * S.DriftY);

	// Its speed is the equilibrium where thrust meets drag in the air it is in now.
	const FAtmosphereSample Air = FAtmosphereModel::Get().Sample(FRigBuoyancy::ToModelAltitude(S.Altitude));
	const double Expected = GaspEngineTest::EngineEquilibriumSpeed(Rig.Sim.GetEngine().GetReadout().ShaftPower, Air.Density, 100000.0);
	TestEqual(FString::Printf(TEXT("Top speed %.3f m/s against the equilibrium %.3f m/s"), Rig.Speed(), Expected), Rig.Speed(), Expected, 0.005 * Expected);
	const double Drag = FRigBuoyancy::SideDragFactor(Air.Density, 100000.0) * Rig.Speed() * Rig.Speed();
	TestEqual(TEXT("Thrust equals drag at top speed"), Rig.Sim.GetEngine().GetReadout().Thrust, Drag, 0.01 * Drag);

	// Two identical runs agree to the bit.
	GaspEngineTest::FEngineRig Again;
	Again.Sim.GetEngine().SetThrottle(1.0);
	Again.Sim.GetEngine().SetHeading(90.0);
	Again.RunSeconds(300.0);
	TestTrue(TEXT("Deterministic: the same drift to the bit"), Again.Sim.GetState().DriftY == S.DriftY && Again.Sim.GetState().DriftSpeedY == S.DriftSpeedY);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspEngineBurnTest, "Gasp.Sim.Engine.BurnRatioAndMass", GaspEngineTest::EngineTestFlags)
bool FGaspEngineBurnTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	GaspEngineTest::FEngineRig Rig;
	Rig.Sim.SyncLoads();
	const double MassBefore = Rig.Sim.GetTotalMass();
	const double MethaneBefore = Rig.Gas(Rig.Methane, EGasSpecies::CH4);
	const double OxygenBefore = Rig.Gas(Rig.Oxygen, EGasSpecies::O2);
	Rig.Sim.GetEngine().SetThrottle(0.5);
	Rig.RunSeconds(60.0);
	Rig.Sim.SyncLoads();
	const FRigEngine& Engine = Rig.Sim.GetEngine();

	// Half throttle burns half the full rate, at one methane to two oxygen.
	TestEqual(TEXT("Methane at half throttle"), Engine.GetReadout().MethaneBurnRate, 0.5 * EngineTuning::MethanePerSecond, 1.0e-9);
	TestEqual(TEXT("Two oxygen per methane"), Engine.GetOxygenBurned(), 2.0 * Engine.GetMethaneBurned(), 1.0e-9 * Engine.GetOxygenBurned());
	TestEqual(TEXT("A minute's methane"), Engine.GetMethaneBurned(), 30.0 * EngineTuning::MethanePerSecond, 1.0e-6);
	TestEqual(TEXT("The methane came from its tank"), MethaneBefore - Rig.Gas(Rig.Methane, EGasSpecies::CH4), Engine.GetMethaneBurned(), 1.0e-6);
	TestEqual(TEXT("The oxygen came from its tank"), OxygenBefore - Rig.Gas(Rig.Oxygen, EGasSpecies::O2), Engine.GetOxygenBurned(), 1.0e-6);

	// The exhaust is one carbon dioxide and two water per methane, in its sink.
	const FFluidContents* Exhaust = Rig.Sim.GetFluids().GetSink(FName(EngineTuning::ExhaustSinkName));
	TestNotNull(TEXT("Exhaust vented"), Exhaust);
	if (Exhaust)
	{
		TestEqual(TEXT("One CO2 per methane"), Exhaust->GetMoles(EGasSpecies::CO2), Engine.GetMethaneBurned(), 1.0e-9);
		TestEqual(TEXT("Two water per methane"), Exhaust->GetMoles(EGasSpecies::H2O), 2.0 * Engine.GetMethaneBurned(), 1.0e-9);
	}

	// Every atom is somewhere: what was supplied is what is in the plumbing and the sinks.
	const FFluidContents All = Rig.Sim.GetAllFluid();
	for (int32 Element = 0; Element < ChemicalElementCount; ++Element)
	{
		const double In = Rig.Sim.GetSupplied().GetElementMoles(static_cast<EElement>(Element));
		const double Now = All.GetElementMoles(static_cast<EElement>(Element));
		TestEqual(FString::Printf(TEXT("Element %d conserved"), Element), Now, In, 1.0e-9 * FMath::Max(In, 1.0));
	}

	// The rig is lighter by exactly the propellant burned: the exhaust left it.
	const double Propellant = Engine.GetMethaneBurned() * MolarMassOf(EGasSpecies::CH4) + Engine.GetOxygenBurned() * MolarMassOf(EGasSpecies::O2);
	TestEqual(FString::Printf(TEXT("Mass lost %.4f kg is the propellant burned %.4f kg"), MassBefore - Rig.Sim.GetTotalMass(), Propellant),
		MassBefore - Rig.Sim.GetTotalMass(), Propellant, 1.0e-6 * Propellant);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspEngineStarvedTest, "Gasp.Sim.Engine.EmptyFeedStops", GaspEngineTest::EngineTestFlags)
bool FGaspEngineStarvedTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	{
		// No methane: no burn, no thrust, and it says it is starved.
		GaspEngineTest::FEngineRig Rig(0.0, 50.0);
		Rig.Sim.GetEngine().SetThrottle(1.0);
		Rig.RunSeconds(5.0);
		TestEqual(TEXT("No methane, no thrust"), Rig.Sim.GetEngine().GetReadout().Thrust, 0.0);
		TestTrue(TEXT("Starved"), Rig.Sim.GetEngine().GetReadout().bStarved);
		TestEqual(TEXT("No drift"), Rig.Speed(), 0.0);
	}
	{
		// A little oxygen: it burns until the oxygen can't push out against the air, then stops.
		GaspEngineTest::FEngineRig Rig(10.0, 2.0);
		Rig.Sim.GetEngine().SetThrottle(1.0);
		Rig.RunSeconds(600.0);
		const FFluidVolume* Oxygen = Rig.Sim.GetFluids().GetNetwork(Rig.Sim.GetFluids().GetNetworkOf(Rig.Oxygen));
		TestTrue(TEXT("Burned some"), Rig.Sim.GetEngine().GetMethaneBurned() > 0.0);
		// Down to a trickle: what is left only seeps out as the tank warms or the rig sinks into denser air.
		const double Full = FRigEngine::PropellerThrust(EngineTuning::ShaftPower, 0.0, GaspEngineTest::EngineWorkingAir().Density, FRigEngine::DiscArea());
		TestTrue(FString::Printf(TEXT("Stopped, but for a trickle (%.2f N)"), Rig.Sim.GetEngine().GetReadout().Thrust), Rig.Sim.GetEngine().GetReadout().Thrust < 0.01 * Full);
		TestTrue(TEXT("Oxygen tank down to the air's pressure"), Oxygen && Oxygen->GetPressure() <= Rig.Sim.GetHeat().GetReadout().AmbientPressure * 1.001);
	}
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspEngineSeparatorTest, "Gasp.Sim.Engine.SeparatorKeepsMethane", GaspEngineTest::EngineTestFlags)
bool FGaspEngineSeparatorTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	FFluidSystem Fluids;
	const int32 Tank = Fluids.AddPiece(2.5);
	const int32 Scoop = Fluids.AddScoop(Tank, EngineTuning::SeparatorIntakeRate, FluidTuning::DefaultScoopMaxPressure);
	TestTrue(TEXT("Filter set"), Fluids.SetScoopKeepsOnly(Scoop, EGasSpecies::CH4));
	Fluids.SetScoopRunning(Scoop, true);
	Fluids.SetRigAltitude(0.0);
	for (int32 Step = 0; Step < 60 * 60; ++Step)
	{
		Fluids.Step();
	}
	const FFluidVolume* Network = Fluids.GetNetwork(Fluids.GetNetworkOf(Tank));
	const FAtmosphereSample Air = GaspEngineTest::EngineWorkingAir();
	const double Expected = Air.Pressure * EngineTuning::SeparatorIntakeRate * 60.0 / (GasConstant * Air.Temperature) * Air.Composition[EGasSpecies::CH4];
	TestNotNull(TEXT("Tank"), Network);
	if (Network)
	{
		TestEqual(TEXT("A minute of separating keeps the air's methane"), Network->GetGasMoles(EGasSpecies::CH4), Expected, 1.0e-6 * Expected);
		double Others = 0.0;
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
		{
			if (Index != static_cast<int32>(EGasSpecies::CH4))
			{
				Others += Network->GetGasMoles(static_cast<EGasSpecies>(Index)) + Network->GetCondensedMoles(static_cast<EGasSpecies>(Index));
			}
		}
		TestEqual(TEXT("Nothing but methane"), Others, 0.0);
	}
	TestEqual(TEXT("Only methane counted as scooped"), Fluids.GetScooped().GetTotalMoles(), Fluids.GetScooped().GetMoles(EGasSpecies::CH4));
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspEngineNumbersTest, "Gasp.Sim.Engine.ExampleNumbers", GaspEngineTest::EngineTestFlags)
bool FGaspEngineNumbersTest::RunTest(const FString& Parameters)
{
	using namespace Gasp::Sim;
	const FAtmosphereSample Air = GaspEngineTest::EngineWorkingAir();
	const double Static = FRigEngine::PropellerThrust(EngineTuning::ShaftPower, 0.0, Air.Density, FRigEngine::DiscArea());
	const double PropellantKgPerSecond = EngineTuning::MethanePerSecond * MolarMassOf(EGasSpecies::CH4) + EngineTuning::OxygenPerSecond * MolarMassOf(EGasSpecies::O2);
	AddInfo(FString::Printf(TEXT("Working layer air: %.4f kg/m^3, %.0f K, %.3f bar, methane %.3f%%"), Air.Density, Air.Temperature, Air.Pressure / 1.0e5,
		100.0 * Air.Composition[EGasSpecies::CH4]));
	AddInfo(FString::Printf(TEXT("Full throttle: shaft %.0f kW; methane %.3f mol/s = %.3f kg/min; oxygen %.3f mol/s = %.3f kg/min; static thrust %.0f N; %.0f N s per kg of propellant"),
		EngineTuning::ShaftPower / 1000.0, EngineTuning::MethanePerSecond, EngineTuning::MethanePerSecond * MolarMassOf(EGasSpecies::CH4) * 60.0,
		EngineTuning::OxygenPerSecond, EngineTuning::OxygenPerSecond * MolarMassOf(EGasSpecies::O2) * 60.0, Static, Static / PropellantKgPerSecond));

	for (const double Throttle : { 0.25, 0.5, 1.0 })
	{
		GaspEngineTest::FEngineRig Rig;
		Rig.Sim.GetEngine().SetThrottle(Throttle);
		double TimeTo90 = -1.0;
		const double Expected = GaspEngineTest::EngineEquilibriumSpeed(Throttle * EngineTuning::ShaftPower, Air.Density, 100000.0);
		for (int32 Second = 1; Second <= 600; ++Second)
		{
			Rig.RunSeconds(1.0);
			if (TimeTo90 < 0.0 && Rig.Speed() >= 0.9 * Expected)
			{
				TimeTo90 = Second;
			}
		}
		const FRigEngineReadout& Out = Rig.Sim.GetEngine().GetReadout();
		const double Ideal = Rig.Speed() / (Rig.Speed() + (-0.5 * Rig.Speed() + FMath::Sqrt(0.25 * Rig.Speed() * Rig.Speed() + Out.Thrust / (2.0 * Air.Density * FRigEngine::DiscArea()))));
		AddInfo(FString::Printf(TEXT("Throttle %3.0f%%: top speed %.2f m/s (%.1f km/h; equilibrium %.2f), 90%% of it in %.0f s, thrust there %.0f N; after 10 min %.0f m travelled, altitude %+.2f m; propeller %.1f%% efficient, engine to push %.1f%%"),
			100.0 * Throttle, Rig.Speed(), 3.6 * Rig.Speed(), Expected, TimeTo90, Out.Thrust, Rig.Sim.GetState().DriftX, Rig.Sim.GetState().Altitude,
			100.0 * EngineTuning::PropellerEfficiency * Ideal, 100.0 * EngineTuning::PropellerEfficiency * Ideal * EngineTuning::ThermalEfficiency));
	}

	// How long a 2.5 m^3 tank lasts at full throttle: filled to 10 bar (a separator's most), the engine draws it down to
	// the air's pressure.
	{
		GaspEngineTest::FEngineRig Rig(10.0, 200.0);
		const double Start = Rig.Gas(Rig.Methane, EGasSpecies::CH4) * MolarMassOf(EGasSpecies::CH4);
		Rig.Sim.GetEngine().SetThrottle(1.0);
		double Seconds = 0.0;
		while (Seconds < 7200.0 && !Rig.Sim.GetEngine().GetReadout().bStarved)
		{
			Rig.RunSeconds(1.0);
			Seconds += 1.0;
		}
		AddInfo(FString::Printf(TEXT("A tank of methane at 10 bar: %.1f kg, lasts %.1f min at full throttle (%.1f kg left, held by the air's pressure), %.0f km travelled"),
			Start, Seconds / 60.0, Rig.Gas(Rig.Methane, EGasSpecies::CH4) * MolarMassOf(EGasSpecies::CH4), Rig.Sim.GetState().DriftX / 1000.0));
	}
	const double SeparatorMolesPerSecond = Air.Pressure * EngineTuning::SeparatorIntakeRate / (GasConstant * Air.Temperature) * Air.Composition[EGasSpecies::CH4];
	AddInfo(FString::Printf(TEXT("Separator at the working layer: %.3f mol/s of methane, %.3f kg/min (%.0f%% of a full-throttle burn)"),
		SeparatorMolesPerSecond, SeparatorMolesPerSecond * MolarMassOf(EGasSpecies::CH4) * 60.0, 100.0 * SeparatorMolesPerSecond / EngineTuning::MethanePerSecond));
	return true;
}

#endif
