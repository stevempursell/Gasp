// Tests for the fluid volumes (backlog F3). They check rules: every element is conserved through every graph
// operation and phase change, no fluid is orphaned, valves equalise without overshoot, cooling condenses water and
// drops the pressure by what the vapour curve says, scoops take in F1's air, and frame rate does not matter. Fluid
// comes from the model's own scoops and the atmosphere model wherever possible, not from hand-made numbers.

#include "Misc/AutomationTest.h"
#include "HAL/PlatformTime.h"
#include "Math/RandomStream.h"
#include "Sim/GaspAtmosphere.h"
#include "Sim/GaspFluids.h"
#include "Sim/GaspFluidTuning.h"

#if WITH_DEV_AUTOMATION_TESTS

using namespace Gasp::Sim;

namespace
{
	constexpr EAutomationTestFlags FluidTestFlags = EAutomationTestFlags::EditorContext | EAutomationTestFlags::EngineFilter;

	/** Relative tolerance for conservation: a few hundred roundings of a double. */
	constexpr double ConservationTolerance = 1.0e-12;

	const TCHAR* ElementName(EElement Element)
	{
		switch (Element)
		{
		case EElement::H:  return TEXT("H");
		case EElement::He: return TEXT("He");
		case EElement::C:  return TEXT("C");
		case EElement::N:  return TEXT("N");
		case EElement::O:  return TEXT("O");
		default:           return TEXT("?");
		}
	}

	/** Game altitude just below the water cloud base, where the air carries its full deep water. */
	double WaterDeckGameAltitude()
	{
		return (FAtmosphereModel::Get().CloudBaseAltitude(EGasSpecies::H2O) - 2000.0) / FluidTuning::GameToModelAltitudeScale;
	}

	/** Gas of one species at a temperature, as a carried amount. */
	FFluidContents GasOf(EGasSpecies Species, double Moles, double Kelvin)
	{
		FFluidContents Result;
		Result.GasMoles[static_cast<int32>(Species)] = Moles;
		Result.InternalEnergy = Moles * FFluidVolume::GasMolarEnergy(Species, Kelvin);
		return Result;
	}

	/** Air of the given composition filling a volume at a pressure and temperature, all as gas. */
	FFluidContents AirOf(const FGasComposition& Composition, double Pressure, double Volume, double Kelvin)
	{
		FFluidContents Result;
		const double Moles = Pressure * Volume / (GasConstant * Kelvin);
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
		{
			Result.Add(GasOf(static_cast<EGasSpecies>(Index), Moles * Composition.MoleFraction[Index], Kelvin));
		}
		return Result;
	}

	void RunSteps(FFluidSystem& System, int32 Steps)
	{
		for (int32 Step = 0; Step < Steps; ++Step) { System.Step(); }
	}

	/** Runs until a valve has joined its networks, at most MaxSeconds. Returns the seconds it took, or -1. */
	double RunUntilJoined(FFluidSystem& System, int32 ValveId, double MaxSeconds)
	{
		const int64 Start = System.GetStepCount();
		const int64 Limit = Start + FMath::RoundToInt64(MaxSeconds / FluidTuning::FixedStep);
		while (!System.GetValve(ValveId)->bJoined)
		{
			if (System.GetStepCount() >= Limit) { return -1.0; }
			System.Step();
		}
		return (System.GetStepCount() - Start) * FluidTuning::FixedStep;
	}

	/** Checks that networks + sinks + carried amounts hold exactly the expected moles of every element. */
	struct FElementLedger
	{
		double Expected[ChemicalElementCount] = {};

		void Add(const FFluidContents& Contents)
		{
			for (int32 Element = 0; Element < ChemicalElementCount; ++Element)
			{
				Expected[Element] += Contents.GetElementMoles(static_cast<EElement>(Element));
			}
		}

		/** Returns the worst relative error, and fails the test for each element out of tolerance. */
		double Check(FAutomationTestBase& Test, const FFluidSystem& System, const TArray<FFluidContents>& Carried, const TCHAR* Stage) const
		{
			FFluidContents Actual = System.GetTotalContents();
			for (const TPair<FName, FFluidContents>& Sink : System.GetSinks()) { Actual.Add(Sink.Value); }
			for (const FFluidContents& Each : Carried) { Actual.Add(Each); }

			double Worst = 0.0;
			for (int32 Element = 0; Element < ChemicalElementCount; ++Element)
			{
				const double Have = Actual.GetElementMoles(static_cast<EElement>(Element));
				const double Want = Expected[Element];
				const double Error = Want > 0.0 ? FMath::Abs(Have - Want) / Want : FMath::Abs(Have);
				Worst = FMath::Max(Worst, Error);
				if (Error > ConservationTolerance)
				{
					Test.AddError(FString::Printf(TEXT("%s: element %s has %.17g mol, expected %.17g (relative error %.2e)"),
						Stage, ElementName(static_cast<EElement>(Element)), Have, Want, Error));
				}
			}
			return Worst;
		}
	};
}

// ---------------------------------------------------------------------------------------------------------------------

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspFluidElementsConservedTest, "Gasp.Sim.Fluids.ElementsConservedThroughEveryOperation", FluidTestFlags)
bool FGaspFluidElementsConservedTest::RunTest(const FString& Parameters)
{
	// A rig at the water deck scoops wet air into tank A; tank B holds oxygen. Between them, pipe pieces and a valve:
	//   A =joint= P1 =joint= P2 -valve1- P3 =joint= B
	FFluidSystem System;
	System.SetRigAltitude(WaterDeckGameAltitude());
	const int32 TankA = System.AddPiece(1.0);
	const int32 Pipe1 = System.AddPiece(0.05);
	const int32 Pipe2 = System.AddPiece(0.05);
	const int32 Pipe3 = System.AddPiece(0.05);
	const FFluidContents Oxygen = GasOf(EGasSpecies::O2, 100.0, 290.0);
	const int32 TankB = System.AddPieceWithContents(0.5, Oxygen);
	System.Connect(TankA, Pipe1);
	System.Connect(Pipe1, Pipe2);
	System.Connect(Pipe3, TankB);
	const int32 Valve1 = System.AddValve(Pipe2, Pipe3);

	const int32 Scoop = System.AddScoop(TankA);
	System.SetScoopRunning(Scoop, true);
	RunSteps(System, 30 * 60);
	System.SetScoopRunning(Scoop, false);

	FElementLedger Ledger;
	Ledger.Add(Oxygen);
	Ledger.Add(System.GetScooped());
	TArray<FFluidContents> Carried;
	double Worst = Ledger.Check(*this, System, Carried, TEXT("Scooped"));

	const FFluidVolume* Wet = System.GetNetwork(System.GetNetworkOf(TankA));
	TestTrue(TEXT("Compressing the water deck's air condenses water in the tank"), Wet->GetCondensedMoles(EGasSpecies::H2O) > 0.0);

	// Join: open the valve and let it equalise and merge.
	System.SetValveOpen(Valve1, true);
	TestTrue(TEXT("The valve joins the two networks"), RunUntilJoined(System, Valve1, 120.0) >= 0.0);
	TestEqual(TEXT("One network after the join"), System.GetNetworkIds().Num(), 1);
	Worst = FMath::Max(Worst, Ledger.Check(*this, System, Carried, TEXT("Join")));

	// Condense: cool the whole network.
	const int32 Network = System.GetNetworkOf(TankA);
	const double WaterBefore = System.GetNetwork(Network)->GetCondensedMoles(EGasSpecies::H2O);
	System.SetNetworkTemperature(Network, 260.0);
	TestTrue(TEXT("Cooling condenses more water"), System.GetNetwork(Network)->GetCondensedMoles(EGasSpecies::H2O) > WaterBefore);
	Worst = FMath::Max(Worst, Ledger.Check(*this, System, Carried, TEXT("Condense")));

	// Flash: open a valve into a big empty tank. The pressure falls, some ice evaporates and takes latent heat.
	const int32 TankC = System.AddPiece(3.0, 260.0);
	const int32 Valve2 = System.AddValve(TankB, TankC);
	const double CondensedBefore = System.GetNetwork(Network)->GetCondensedMoles(EGasSpecies::H2O);
	System.SetValveOpen(Valve2, true);
	TestTrue(TEXT("The flash valve joins"), RunUntilJoined(System, Valve2, 120.0) >= 0.0);
	const FFluidVolume* Flashed = System.GetNetwork(System.GetNetworkOf(TankA));
	TestTrue(TEXT("Dropping the pressure flashes some condensed water"), Flashed->GetCondensedMoles(EGasSpecies::H2O) < CondensedBefore);
	Worst = FMath::Max(Worst, Ledger.Check(*this, System, Carried, TEXT("Flash")));

	// Split: close valve 1. A, P1, P2 on one side; P3, B, C on the other.
	System.SetValveOpen(Valve1, false);
	TestEqual(TEXT("Two networks after closing valve 1"), System.GetNetworkIds().Num(), 2);
	TestNotEqual(TEXT("Valve 1's sides are apart"), System.GetNetworkOf(Pipe2), System.GetNetworkOf(Pipe3));
	Worst = FMath::Max(Worst, Ledger.Check(*this, System, Carried, TEXT("Split")));

	// Detach: carry P2 away with its share.
	const TOptional<FFluidContents> Taken = System.DetachPiece(Pipe2);
	TestTrue(TEXT("Detaching returns the piece's contents"), Taken.IsSet() && Taken->GetTotalMoles() > 0.0);
	if (Taken.IsSet()) { Carried.Add(*Taken); }
	Worst = FMath::Max(Worst, Ledger.Check(*this, System, Carried, TEXT("Detach")));

	// Deconstruct P3 into a sink: B and C stay joined through the open valve 2; P3 was only joined to B.
	System.DeconstructPiece(Pipe3, TEXT("Overboard"));
	Worst = FMath::Max(Worst, Ledger.Check(*this, System, Carried, TEXT("Deconstruct")));

	// Disconnect A from P1, then set the carried pipe down again as a piece of its own.
	System.Disconnect(TankA, Pipe1);
	TestEqual(TEXT("A and P1 apart"), System.GetNetworkIds().Num(), 3);
	if (Taken.IsSet())
	{
		System.AddPieceWithContents(0.05, *Taken);
		Carried.Reset();
	}
	Worst = FMath::Max(Worst, Ledger.Check(*this, System, Carried, TEXT("Disconnect and set down")));

	// Warm everything back up and let it all run: phases settle, nothing leaks.
	for (const int32 Id : System.GetNetworkIds()) { System.SetNetworkTemperature(Id, 320.0); }
	RunSteps(System, 600);
	Worst = FMath::Max(Worst, Ledger.Check(*this, System, Carried, TEXT("Warmed")));

	AddInfo(FString::Printf(TEXT("Worst relative element error over every operation: %.2e (tolerance %.0e)"), Worst, ConservationTolerance));
	return true;
}

// ---------------------------------------------------------------------------------------------------------------------

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspFluidNoOrphansTest, "Gasp.Sim.Fluids.NoOrphanedFluidOnDeconstruct", FluidTestFlags)
bool FGaspFluidNoOrphansTest::RunTest(const FString& Parameters)
{
	// A line of five pieces holding wet air from the water deck, cooled so it holds liquid as well as gas.
	FFluidSystem System;
	System.SetRigAltitude(WaterDeckGameAltitude());
	const double Volumes[] = { 1.0, 0.1, 0.2, 0.1, 0.6 };
	TArray<int32> Line;
	for (const double Volume : Volumes) { Line.Add(System.AddPiece(Volume)); }
	for (int32 Index = 1; Index < Line.Num(); ++Index) { System.Connect(Line[Index - 1], Line[Index]); }
	const int32 Scoop = System.AddScoop(Line[0]);
	System.SetScoopRunning(Scoop, true);
	RunSteps(System, 40 * 60);
	System.SetScoopRunning(Scoop, false);
	System.SetNetworkTemperature(System.GetNetworkOf(Line[0]), 280.0);

	const FFluidContents Before = System.GetTotalContents();
	const double MassBefore = Before.GetMass();
	TestTrue(TEXT("The line holds liquid"), System.GetNetwork(System.GetNetworkOf(Line[0]))->GetCondensedMass() > 0.0);

	// Deconstruct the middle piece: its volume share goes to the sink, and the line falls in two.
	const double MiddleShare = Volumes[2] / (1.0 + 0.1 + 0.2 + 0.1 + 0.6);
	System.DeconstructPiece(Line[2], TEXT("Sky"));
	TestEqual(TEXT("The line splits in two"), System.GetNetworkIds().Num(), 2);
	const FFluidContents* Sky = System.GetSink(TEXT("Sky"));
	TestTrue(TEXT("The sink exists"), Sky != nullptr);
	if (!Sky) { return false; }
	TestEqual(TEXT("The sink holds the middle piece's volume share"), Sky->GetMass(), MassBefore * MiddleShare, MassBefore * 1.0e-12);

	auto CheckEveryGram = [&](const TCHAR* Stage)
	{
		FFluidContents Now = System.GetTotalContents();
		Now.Add(*System.GetSink(TEXT("Sky")));
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
		{
			const EGasSpecies Species = static_cast<EGasSpecies>(Index);
			const double Want = Before.GetSpeciesMass(Species);
			const double Have = Now.GetSpeciesMass(Species);
			if (FMath::Abs(Have - Want) > FMath::Max(Want, 1.0e-30) * ConservationTolerance)
			{
				AddError(FString::Printf(TEXT("%s: species %d has %.17g kg, expected %.17g"), Stage, Index, Have, Want));
			}
		}
	};
	CheckEveryGram(TEXT("Middle deconstructed"));

	// The two halves keep the volume shares of the rest.
	const double LeftShare = (Volumes[0] + Volumes[1]) / (Volumes[0] + Volumes[1] + Volumes[3] + Volumes[4]);
	const double Rest = MassBefore - Sky->GetMass();
	TestEqual(TEXT("The left half keeps its volume share"), System.GetNetworkMass(System.GetNetworkOf(Line[0])), Rest * LeftShare, Rest * 1.0e-12);

	// Deconstruct everything else, one piece at a time, ends with every gram in the sink and no networks left.
	for (const int32 Piece : { Line[4], Line[0], Line[3], Line[1] })
	{
		System.DeconstructPiece(Piece, TEXT("Sky"));
		CheckEveryGram(TEXT("Piece deconstructed"));
	}
	TestEqual(TEXT("No networks left"), System.GetNetworkIds().Num(), 0);
	TestEqual(TEXT("The sink holds every gram"), System.GetSink(TEXT("Sky"))->GetMass(), MassBefore, MassBefore * ConservationTolerance);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------------

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspFluidValveTest, "Gasp.Sim.Fluids.ValveEqualisesWithoutOvershoot", FluidTestFlags)
bool FGaspFluidValveTest::RunTest(const FString& Parameters)
{
	const FAtmosphereSample Air = FAtmosphereModel::Get().Sample(0.0);

	// The default valve, a valve 100 times stiffer, and one 10,000 times stiffer: none may overshoot.
	for (const double ConductanceScale : { 1.0, 100.0, 10000.0 })
	{
		FFluidSystem System;
		const int32 High = System.AddPieceWithContents(1.0, AirOf(Air.Composition, 10.0e5, 1.0, Air.Temperature));
		const int32 Low = System.AddPieceWithContents(2.0, AirOf(Air.Composition, 1.0e5, 2.0, Air.Temperature));
		const int32 Valve = System.AddValve(High, Low, FluidTuning::DefaultValveConductance * ConductanceScale);

		const FFluidContents Start = System.GetTotalContents();
		const double HighStart = System.GetNetwork(System.GetNetworkOf(High))->GetPressure();
		const double LowStart = System.GetNetwork(System.GetNetworkOf(Low))->GetPressure();

		System.SetValveOpen(Valve, true);
		double PreviousGap = HighStart - LowStart;
		double WorstReversal = 0.0;
		bool bMonotonic = true;
		int32 Steps = 0;
		while (!System.GetValve(Valve)->bJoined && Steps < 120 * 60)
		{
			System.Step();
			++Steps;
			if (System.GetValve(Valve)->bJoined) { break; }
			const double Gap = System.GetNetwork(System.GetNetworkOf(High))->GetPressure() - System.GetNetwork(System.GetNetworkOf(Low))->GetPressure();
			WorstReversal = FMath::Max(WorstReversal, -Gap);
			bMonotonic &= Gap <= PreviousGap;
			PreviousGap = Gap;
		}
		const double Seconds = Steps * FluidTuning::FixedStep;
		const FString Label = FString::Printf(TEXT("Conductance x%.0f"), ConductanceScale);
		TestTrue(Label + TEXT(": the valve joins within 2 minutes"), System.GetValve(Valve)->bJoined);
		TestTrue(Label + TEXT(": the high side never drops below the low side"), WorstReversal <= 0.0);
		TestTrue(Label + TEXT(": the gap only ever closes"), bMonotonic);

		const FFluidVolume* Joined = System.GetNetwork(System.GetNetworkOf(High));
		TestTrue(Label + TEXT(": the joined pressure lies between the two starts"), Joined->GetPressure() < HighStart && Joined->GetPressure() > LowStart);
		const FFluidContents End = System.GetTotalContents();
		TestEqual(Label + TEXT(": energy is conserved"), End.InternalEnergy, Start.InternalEnergy, FMath::Abs(Start.InternalEnergy) * ConservationTolerance);
		TestEqual(Label + TEXT(": moles are conserved"), End.GetTotalMoles(), Start.GetTotalMoles(), Start.GetTotalMoles() * ConservationTolerance);
		AddInfo(FString::Printf(TEXT("%s: 10 bar into 1 bar joined after %.2f s at %.0f Pa, %.2f K (worst reversal %.3g Pa)"),
			*Label, Seconds, Joined->GetPressure(), Joined->GetTemperature(), WorstReversal));
	}
	return true;
}

// ---------------------------------------------------------------------------------------------------------------------

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspFluidCondenseTest, "Gasp.Sim.Fluids.CoolingCondensesWater", FluidTestFlags)
bool FGaspFluidCondenseTest::RunTest(const FString& Parameters)
{
	// 1 m^3 of hydrogen at 2 bar and 300 K with water vapour at 3 kPa: below saturation (about 3.6 kPa), all gas.
	constexpr double Volume = 1.0;
	constexpr double Warm = 300.0;
	constexpr double Cold = 273.15;
	const double HydrogenMoles = 2.0e5 * Volume / (GasConstant * Warm);
	const double WaterMoles = 3000.0 * Volume / (GasConstant * Warm);

	FFluidVolume Tank(Volume, Warm);
	Tank.AddGas(EGasSpecies::H2, HydrogenMoles, Warm);
	Tank.AddGas(EGasSpecies::H2O, WaterMoles, Warm);
	Tank.Equilibrate();
	TestEqual(TEXT("Warm: no water condensed"), Tank.GetCondensedMoles(EGasSpecies::H2O), 0.0);
	TestEqual(TEXT("Warm: temperature as filled"), Tank.GetTemperature(), Warm, 1.0e-6);
	const double WarmPressure = Tank.GetPressure();
	TestEqual(TEXT("Warm: ideal gas pressure"), WarmPressure, (HydrogenMoles + WaterMoles) * GasConstant * Warm / Volume, WarmPressure * 1.0e-12);

	// Cool to 0 C.
	const double HeatRemoved = Tank.SetTemperature(Cold);
	const double Saturation = FFluidVolume::SaturationPressure(EGasSpecies::H2O, Cold);
	const double Condensed = Tank.GetCondensedMoles(EGasSpecies::H2O);
	TestTrue(TEXT("Cold: water condenses"), Condensed > 0.0);
	TestEqual(TEXT("Cold: the vapour sits at saturation"), Tank.GetPartialPressure(EGasSpecies::H2O), Saturation, Saturation * 1.0e-9);

	// The expected state, worked out here from the vapour curve: the liquid takes room, the vapour fills the rest
	// at saturation.
	const double LiquidMolarVolume = MolarMassOf(EGasSpecies::H2O) / FluidTuning::CondensedDensity[static_cast<int32>(EGasSpecies::H2O)];
	const double VapourActivity = Saturation / (GasConstant * Cold);
	const double GasVolume = (Volume - WaterMoles * LiquidMolarVolume) / (1.0 - VapourActivity * LiquidMolarVolume);
	const double ExpectedCondensed = WaterMoles - VapourActivity * GasVolume;
	const double ExpectedPressure = HydrogenMoles * GasConstant * Cold / GasVolume + Saturation;
	TestEqual(TEXT("Cold: condensed water as the curve says"), Condensed, ExpectedCondensed, ExpectedCondensed * 1.0e-9);
	TestEqual(TEXT("Cold: gas pressure as the curve says"), Tank.GetPressure(), ExpectedPressure, ExpectedPressure * 1.0e-9);
	TestEqual(TEXT("Cold: the liquid takes its room"), Tank.GetCondensedVolume(), Condensed * LiquidMolarVolume, Condensed * LiquidMolarVolume * 1.0e-6);

	// The pressure drops further than cooling alone would make it: by the condensed water's share.
	const double DryCooling = (HydrogenMoles + WaterMoles) * GasConstant * Cold / Volume;
	TestTrue(TEXT("Cold: pressure below plain cooling"), Tank.GetPressure() < DryCooling);
	TestEqual(TEXT("Cold: the extra drop is the condensed water"), DryCooling - Tank.GetPressure(), Condensed * GasConstant * Cold / Volume,
		Condensed * GasConstant * Cold / Volume * 1.0e-2);   // to 1%: the liquid's room also squeezes the hydrogen a little

	// The heat removed includes the latent heat of what condensed.
	double Sensible = HydrogenMoles * FluidTuning::GasHeatCapacity[static_cast<int32>(EGasSpecies::H2)] * (Warm - Cold)
		+ WaterMoles * FluidTuning::GasHeatCapacity[static_cast<int32>(EGasSpecies::H2O)] * (Warm - Cold);
	TestTrue(TEXT("Cold: latent heat removed as well as sensible"), HeatRemoved > Sensible + 0.8 * Condensed * FluidTuning::LatentHeat[static_cast<int32>(EGasSpecies::H2O)]);

	// Mass is unchanged and the liquid is in it.
	const double ExpectedMass = HydrogenMoles * MolarMassOf(EGasSpecies::H2) + WaterMoles * MolarMassOf(EGasSpecies::H2O);
	TestEqual(TEXT("Mass unchanged"), Tank.GetMass(), ExpectedMass, ExpectedMass * 1.0e-12);
	TestEqual(TEXT("Liquid mass"), Tank.GetCondensedMass(), Condensed * MolarMassOf(EGasSpecies::H2O), 1.0e-15);

	// Warm it back: everything evaporates and the state returns.
	const double HeatAdded = -Tank.SetTemperature(Warm);
	TestEqual(TEXT("Rewarmed: no water condensed"), Tank.GetCondensedMoles(EGasSpecies::H2O), 0.0);
	TestEqual(TEXT("Rewarmed: pressure as before"), Tank.GetPressure(), WarmPressure, WarmPressure * 1.0e-12);
	TestEqual(TEXT("Rewarmed: the heat comes back"), HeatAdded, HeatRemoved, HeatRemoved * 1.0e-9);

	// Remove the same heat with AddHeat instead: the solver lands on the same cold state.
	Tank.AddHeat(-HeatRemoved);
	TestEqual(TEXT("AddHeat: same temperature"), Tank.GetTemperature(), Cold, 1.0e-6);
	TestEqual(TEXT("AddHeat: same condensed water"), Tank.GetCondensedMoles(EGasSpecies::H2O), Condensed, Condensed * 1.0e-6);

	AddInfo(FString::Printf(TEXT("1 m3, H2 2 bar + H2O 3 kPa at 300 K, cooled to 0 C: %.2f g of water condenses, %.0f -> %.0f Pa, %.0f J removed"),
		Condensed * MolarMassOf(EGasSpecies::H2O) * 1000.0, WarmPressure, Tank.GetPressure(), HeatRemoved));
	return true;
}

// ---------------------------------------------------------------------------------------------------------------------

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspFluidScoopTest, "Gasp.Sim.Fluids.ScoopTakesInF1Air", FluidTestFlags)
bool FGaspFluidScoopTest::RunTest(const FString& Parameters)
{
	// At the working layer (game altitude 0) and at the water deck.
	for (const double GameAltitude : { 0.0, WaterDeckGameAltitude() })
	{
		const FAtmosphereSample Air = FAtmosphereModel::Get().Sample(GameAltitude * FluidTuning::GameToModelAltitudeScale);
		FFluidSystem System;
		System.SetRigAltitude(GameAltitude);
		const int32 Tank = System.AddPiece(1.0, Air.Temperature);
		const int32 Scoop = System.AddScoop(Tank);
		System.SetScoopRunning(Scoop, true);

		// One second of intake fills the tank to half the ambient pressure: still all gas, so the gas is F1's air.
		RunSteps(System, 60);
		const FFluidVolume* Network = System.GetNetwork(System.GetNetworkOf(Tank));
		const FString Where = FString::Printf(TEXT("At %.0f game m"), GameAltitude);
		double WorstFraction = 0.0;
		const FGasComposition Gas = Network->GetGasComposition();
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
		{
			WorstFraction = FMath::Max(WorstFraction, FMath::Abs(Gas.MoleFraction[Index] - Air.Composition.MoleFraction[Index]));
		}
		TestTrue(Where + TEXT(": the gas has F1's composition"), WorstFraction < 1.0e-14);
		TestEqual(Where + TEXT(": aftercooled to the air's temperature"), Network->GetTemperature(), Air.Temperature, 1.0e-6);
		const double ExpectedPressure = Air.Pressure * FluidTuning::DefaultScoopIntakeRate * 1.0;
		TestEqual(Where + TEXT(": half a cubic metre of air in"), Network->GetPressure(), ExpectedPressure, ExpectedPressure * 1.0e-9);

		// Fill to the compressor's limit. The tank may condense some of the air as it compresses, but everything in
		// it, gas and condensed together, is still F1's air.
		RunSteps(System, 120 * 60);
		const FFluidContents& Contents = Network->GetContents();
		const double Total = Contents.GetTotalMoles();
		double WorstTotal = 0.0;
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
		{
			WorstTotal = FMath::Max(WorstTotal, FMath::Abs(Contents.GetMoles(static_cast<EGasSpecies>(Index)) / Total - Air.Composition.MoleFraction[Index]));
		}
		TestTrue(Where + TEXT(": full tank's contents have F1's composition"), WorstTotal < 1.0e-14);
		TestTrue(Where + TEXT(": the scoop stops at its maximum pressure"), Network->GetPressure() <= FluidTuning::DefaultScoopMaxPressure * (1.0 + 1.0e-9));
		TestTrue(Where + TEXT(": the scoop gets close to its maximum"), Network->GetPressure() > FluidTuning::DefaultScoopMaxPressure * 0.99);
		TestEqual(Where + TEXT(": the tank's mass is what the scoop took in"), Network->GetMass(), System.GetScooped().GetMass(), Network->GetMass() * 1.0e-12);
	}
	return true;
}

// ---------------------------------------------------------------------------------------------------------------------

namespace
{
	/** A small plant that uses every moving part: a scoop at the water deck, two valves, a cold condenser tank. */
	struct FPlant
	{
		FFluidSystem System;
		int32 Scoop = 0;
		int32 ValveA = 0;
		int32 ValveB = 0;
		int32 Condenser = 0;

		FPlant()
		{
			System.SetRigAltitude(WaterDeckGameAltitude());
			const int32 Intake = System.AddPiece(0.5);
			const int32 Store = System.AddPiece(2.0);
			Condenser = System.AddPiece(1.0, 250.0);
			const int32 Pipe = System.AddPiece(0.05);
			System.Connect(Intake, Pipe);
			Scoop = System.AddScoop(Intake);
			ValveA = System.AddValve(Pipe, Store);
			ValveB = System.AddValve(Store, Condenser, FluidTuning::DefaultValveConductance * 0.3);
		}

		/** Runs the plant's script by step number, so every run does the same things at the same steps. */
		void OnStep(int64 StepNumber)
		{
			if (StepNumber == 0) { System.SetScoopRunning(Scoop, true); System.SetValveOpen(ValveA, true); }
			if (StepNumber == 300) { System.SetValveOpen(ValveB, true); }
			if (StepNumber == 900) { System.SetScoopRunning(Scoop, false); System.SetValveOpen(ValveA, false); }
			if (StepNumber % 60 == 0) { System.SetNetworkTemperature(System.GetNetworkOf(Condenser), 250.0); }
		}
	};

	/** Feeds whole frames to Advance() until the plant has run TargetSteps fixed steps. The script acts every 60
	 *  steps, so the same actions land on the same step in every run: as a frame nears the next scripted step (or
	 *  the target), it is cut to 1 ms, which runs at most one step, the way the F2 test lands on its target. */
	template <typename FrameSource>
	void RunPlant(FPlant& Plant, int64 TargetSteps, FrameSource Next)
	{
		int64 Scripted = -1;
		while (Plant.System.GetStepCount() < TargetSteps)
		{
			const int64 Now = Plant.System.GetStepCount();
			if (Now % 60 == 0 && Scripted < Now)
			{
				Plant.OnStep(Now);
				Scripted = Now;
			}
			const int64 NextStop = FMath::Min((Now / 60 + 1) * 60, TargetSteps);
			double Frame = Next();
			if (Frame >= static_cast<double>(NextStop - Now - 1) * FluidTuning::FixedStep) { Frame = 0.001; }
			Plant.System.Advance(Frame);
		}
	}

	bool SameState(const FFluidSystem& A, const FFluidSystem& B, FString& OutWhy)
	{
		const TArray<int32> IdsA = A.GetNetworkIds();
		if (IdsA != B.GetNetworkIds()) { OutWhy = TEXT("different networks"); return false; }
		for (const int32 Id : IdsA)
		{
			const FFluidVolume& VA = *A.GetNetwork(Id);
			const FFluidVolume& VB = *B.GetNetwork(Id);
			if (VA.GetTemperature() != VB.GetTemperature() || VA.GetPressure() != VB.GetPressure()
				|| VA.GetContents().InternalEnergy != VB.GetContents().InternalEnergy)
			{
				OutWhy = FString::Printf(TEXT("network %d: T %.17g vs %.17g, P %.17g vs %.17g"), Id,
					VA.GetTemperature(), VB.GetTemperature(), VA.GetPressure(), VB.GetPressure());
				return false;
			}
			for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
			{
				if (VA.GetContents().GasMoles[Index] != VB.GetContents().GasMoles[Index]
					|| VA.GetContents().CondensedMoles[Index] != VB.GetContents().CondensedMoles[Index])
				{
					OutWhy = FString::Printf(TEXT("network %d species %d"), Id, Index);
					return false;
				}
			}
		}
		return true;
	}
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspFluidFrameRateTest, "Gasp.Sim.Fluids.FrameRateIndependent", FluidTestFlags)
bool FGaspFluidFrameRateTest::RunTest(const FString& Parameters)
{
	constexpr int64 TargetSteps = 1800;   // 30 s

	FPlant Reference;
	RunPlant(Reference, TargetSteps, [] { return 1.0 / 60.0; });
	TestTrue(TEXT("The plant condensed water"), Reference.System.GetNetwork(Reference.System.GetNetworkOf(Reference.Condenser))->GetCondensedMoles(EGasSpecies::H2O) > 0.0);

	struct FCase { const TCHAR* Name; TFunction<double()> Frames; };
	FRandomStream Random(1234);
	const FCase Cases[] = {
		{ TEXT("30 fps"), [] { return 1.0 / 30.0; } },
		{ TEXT("144 fps"), [] { return 1.0 / 144.0; } },
		{ TEXT("random 5-120 ms"), [&Random] { return Random.FRandRange(0.005, 0.120); } },
	};
	for (const FCase& Case : Cases)
	{
		FPlant Plant;
		RunPlant(Plant, TargetSteps, Case.Frames);
		FString Why;
		TestEqual(FString::Printf(TEXT("%s: same step count"), Case.Name), Plant.System.GetStepCount(), TargetSteps);
		const bool bSame = SameState(Reference.System, Plant.System, Why);
		TestTrue(FString::Printf(TEXT("%s: bit-identical state at step %lld %s"), Case.Name, TargetSteps, *Why), bSame);
	}
	return true;
}

// ---------------------------------------------------------------------------------------------------------------------

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspFluidCostTest, "Gasp.Sim.Fluids.CostPerVolumeStep", FluidTestFlags)
bool FGaspFluidCostTest::RunTest(const FString& Parameters)
{
	// Worst case: every network is wet and changes every step (a scoop on each, and a flowing valve between each
	// pair), so every network runs the phase solver every step. Networks that do not change cost nothing.
	constexpr int32 Pairs = 100;
	constexpr int32 Steps = 600;
	FFluidSystem System;
	System.SetRigAltitude(WaterDeckGameAltitude());
	for (int32 Pair = 0; Pair < Pairs; ++Pair)
	{
		const int32 A = System.AddPiece(1.0);
		const int32 B = System.AddPiece(1.0);
		System.SetScoopRunning(System.AddScoop(A), true);
		// B's compressor stops lower, so the valve always has a gap to work on and never joins the pair.
		System.SetScoopRunning(System.AddScoop(B, FluidTuning::DefaultScoopIntakeRate * 0.5, FluidTuning::DefaultScoopMaxPressure * 0.8), true);
		System.SetValveOpen(System.AddValve(A, B, FluidTuning::DefaultValveConductance * 0.01), true);
	}
	// Fill, then chill everything to 285 K so every volume holds liquid water before timing.
	RunSteps(System, 600);
	for (const int32 Id : System.GetNetworkIds()) { System.SetNetworkTemperature(Id, 285.0); }

	const double Start = FPlatformTime::Seconds();
	RunSteps(System, Steps);
	const double Elapsed = FPlatformTime::Seconds() - Start;
	const int32 Volumes = System.GetNetworkIds().Num();
	const double MicrosecondsPerVolumeStep = Elapsed * 1.0e6 / (static_cast<double>(Volumes) * Steps);
	int32 Wet = 0;
	for (const int32 Id : System.GetNetworkIds()) { Wet += System.GetNetwork(Id)->GetCondensedMoles(EGasSpecies::H2O) > 0.0 ? 1 : 0; }
	AddInfo(FString::Printf(TEXT("%d volumes (%d wet), %d steps: %.3f us per volume per step, worst case, on this PC"),
		Volumes, Wet, Steps, MicrosecondsPerVolumeStep));
	TestEqual(TEXT("Every pair still apart (valves flowing, not joined)"), Volumes, 2 * Pairs);
	TestTrue(TEXT("Every volume is wet"), Wet == Volumes);
	// Generous: a Deck core is perhaps 2-3 times slower than this PC's, and the budget is 100 volumes in well under
	// a millisecond per step.
	TestTrue(TEXT("Under 20 us per volume per step"), MicrosecondsPerVolumeStep < 20.0);
	return true;
}

// ---------------------------------------------------------------------------------------------------------------------

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspFluidExampleTableTest, "Gasp.Sim.Fluids.ExampleTable", FluidTestFlags)
bool FGaspFluidExampleTableTest::RunTest(const FString& Parameters)
{
	// Numbers for the hand-back: a 1 m^3 tank scooped full at the working layer and at the water deck, then cooled
	// to 0 C.
	struct FWhere { const TCHAR* Name; double GameAltitude; };
	for (const FWhere& Where : { FWhere{ TEXT("Working layer"), 0.0 }, FWhere{ TEXT("Water deck"), WaterDeckGameAltitude() } })
	{
		const FAtmosphereSample Air = FAtmosphereModel::Get().Sample(Where.GameAltitude * FluidTuning::GameToModelAltitudeScale);
		FFluidSystem System;
		System.SetRigAltitude(Where.GameAltitude);
		const int32 Tank = System.AddPiece(1.0, Air.Temperature);
		System.SetScoopRunning(System.AddScoop(Tank), true);
		RunSteps(System, 120 * 60);
		const int32 Network = System.GetNetworkOf(Tank);
		const FFluidVolume& Full = *System.GetNetwork(Network);
		AddInfo(FString::Printf(TEXT("%s (game %.0f m, %.3f bar, %.1f K): 1 m3 scooped full: %.4f bar, %.1f K, %.4f kg; condensed water %.3f g, ammonia %.3f g"),
			Where.Name, Where.GameAltitude, Air.Pressure / 1.0e5, Air.Temperature, Full.GetPressure() / 1.0e5, Full.GetTemperature(), Full.GetMass(),
			Full.GetCondensedMoles(EGasSpecies::H2O) * MolarMassOf(EGasSpecies::H2O) * 1000.0,
			Full.GetCondensedMoles(EGasSpecies::NH3) * MolarMassOf(EGasSpecies::NH3) * 1000.0));
		const double Heat = System.SetNetworkTemperature(Network, 273.15);
		const FFluidVolume& Cold = *System.GetNetwork(Network);
		AddInfo(FString::Printf(TEXT("%s: brought to 0 C: %.4f bar, condensed water %.3f g (of %.3f g), ammonia %.3f g (of %.3f g), heat removed %.0f J"),
			Where.Name, Cold.GetPressure() / 1.0e5,
			Cold.GetCondensedMoles(EGasSpecies::H2O) * MolarMassOf(EGasSpecies::H2O) * 1000.0, Cold.GetContents().GetSpeciesMass(EGasSpecies::H2O) * 1000.0,
			Cold.GetCondensedMoles(EGasSpecies::NH3) * MolarMassOf(EGasSpecies::NH3) * 1000.0, Cold.GetContents().GetSpeciesMass(EGasSpecies::NH3) * 1000.0,
			Heat));
		TestTrue(TEXT("The tank holds something"), Cold.GetMass() > 0.0);
	}
	return true;
}

#endif
