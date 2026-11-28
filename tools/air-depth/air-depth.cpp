// F20: what the game's own models say at 1, 2, 4 and 7 bar, for docs/air-depth.md. Built by run.ps1 from the real
// Source/Gasp/Private/Sim files. Nothing here is part of the game. Numbers that are not the game's are in "Assumed".
//
// Output order: checks against known game numbers, then the report's sections 1-5.

#include "Sim/GaspAtmosphere.h"
#include "Sim/GaspAtmosphereTuning.h"
#include "Sim/GaspBuoyancyTuning.h"
#include "Sim/GaspEngineTuning.h"
#include "Sim/GaspFluidTuning.h"
#include "Sim/GaspHeatTuning.h"
#include "Sim/GaspMachineTuning.h"
#include "Sim/GaspRigSim.h"
#include "Play/Vitals/GaspVitalsTuning.h"

using namespace Gasp::Sim;

namespace
{
	// Copied from Play code that needs Unreal (it can't be compiled here). If these change, change them here.
	// GaspRigLoads (Play/Rig/GaspRigSimComponent.h):
	constexpr double DeckKg = 3600.0, CabinKg = 1500.0, EnvelopeKg = 3500.0, CanisterDryKg = 8.0, PlayerKg = 100.0;
	// Play/Build/GaspBuildPieces.cpp:
	constexpr double ReactorKg = 1200.0, TankKg = 380.0, BurnerKg = 300.0, EngineKg = 450.0, SeparatorKg = 500.0;
	constexpr double TankVolume = 2.5, FeedVolume = 0.004, SeparatorVolume = 0.05, ScoopVolume = 0.05, CondenserVolume = 0.2;
	const double CanistersKg = 3.0 * (CanisterDryKg + GaspVitalsTuning::CanisterOxygen);
	const double StarterKg = DeckKg + CabinKg + EnvelopeKg + CanistersKg + PlayerKg + ReactorKg;
	constexpr double RigVolume = 100000.0;   // FEnvelopeConfig's default
	constexpr double FillKelvin = 165.0;     // what the engine demo and the autopilot test fill tanks at

	// Everything here is an assumption of this report, not the game's. Each is stated again in docs/air-depth.md.
	namespace Assumed
	{
		constexpr double SkinKgPerM2 = 0.30;         // the rig's own double skin (GaspRigLoads' comment)
		constexpr double RiggingKg = 400.0;          // likewise
		constexpr double PersonKg = PlayerKg;        // the game's player in a suit
		constexpr double HookAndLineKg = 40.0;       // grapple, 60 m of line, a hand winch
		constexpr double FrameKg = 80.0;             // seat, frame, skids, controls
		constexpr double SkiffBurnerKg = 15.0;
		constexpr double EngineBaseKg = 10.0, EngineKgPerKw = 1.25; // engine and propeller
		constexpr double SkiffPropDiameter = 2.0;
		constexpr double SkiffTankBar = 50.0;        // the engine demo's oxygen pressure, at the local air temperature
		constexpr double TankKgPerM3 = TankKg / TankVolume; // the rig's own tank, scaled down
		constexpr double BalloonOxygenKg = 60.0, BalloonShaftW = 10.0e3, BalloonBodyDragArea = 2.0;
		constexpr double BalloonDeltaT = 192.0;      // as hot above the air as the starter rig
		constexpr double WingOxygenKg = 10.0, WingKgPerM2 = 4.0, WingMaxLift = 1.5, WingCd0 = 0.05, WingAspect = 8.0, WingOswald = 0.8;
		constexpr double WingCruiseOverStall = 1.3, WingPowerReserve = 1.5;
		constexpr double LargestWing = 400.0;        // m^2, search limit
	}

	constexpr double Pi = UE_DOUBLE_PI;
	constexpr double G = AtmosphereTuning::Gravity;

	struct FLevel { double Bar; FAtmosphereSample Air; double Game; };

	FLevel LevelAt(double Bar)
	{
		// Pressure falls steadily with height over the whole table (checked in main), so bisection is safe.
		const FAtmosphereModel& Model = FAtmosphereModel::Get();
		double Low = Model.TableBottom(), High = Model.TableTop();
		for (int I = 0; I < 200; ++I)
		{
			const double Middle = 0.5 * (Low + High);
			(Model.Sample(Middle).Pressure > Bar * 1.0e5 ? Low : High) = Middle;
		}
		const double Altitude = 0.5 * (Low + High);
		return { Bar, Model.Sample(Altitude), Altitude / BuoyancyTuning::GameToModelAltitudeScale };
	}

	double RadiusOf(double Volume) { return std::cbrt(3.0 * Volume / (4.0 * Pi)); }
	double SkinOf(double Volume) { const double R = RadiusOf(Volume); return 4.0 * Pi * R * R; }

	/** An estimate, not the game's (its skin loss is a fixed 1.0 W/m^2 K): how much more heat a skin loses in thicker
	 *  air. Heat carried off by natural convection grows with about the 2/3 power of density. */
	double ThickerAirLoss(const FLevel& L) { return std::pow(L.Air.Density / FAtmosphereModel::Get().Sample(0.0).Density, 2.0 / 3.0); }

	/** The heat model's own steady gas temperature for an envelope, K. */
	double SteadyGas(double Volume, double Game, double Throttle)
	{
		FEnvelopeConfig Envelope;
		Envelope.Volume = Volume;
		return FRigHeatModel(Envelope).SteadyGasTemperature(Game, Throttle);
	}

	/** As AGaspPlayHUD::SpareLiftKg. */
	double SpareLiftKg(const FRigSim& Sim)
	{
		const FRigForces F = Sim.GetBuoyancy().ComputeForces();
		return (F.Lift + F.External - F.Weight) / G;
	}

	/** The engine demo's plant: separator, methane tank, engine, oxygen tank, joined and filled as the demo does. */
	void AddEnginePlant(FRigSim& Sim)
	{
		FFluidSystem& Fluids = Sim.GetFluids();
		const int32 Separator = Fluids.AddPiece(SeparatorVolume);
		const int32 Methane = Fluids.AddPiece(TankVolume);
		const int32 FeedA = Fluids.AddPiece(FeedVolume), FeedB = Fluids.AddPiece(FeedVolume);
		const int32 Oxygen = Fluids.AddPiece(TankVolume);
		Fluids.Connect(Separator, Methane);
		Fluids.Connect(Methane, FeedA);
		Fluids.Connect(FeedB, Oxygen);
		const FVector At(-3.25, 3.75, 1.0);
		Sim.AddLoad(SeparatorKg, At, { Separator });
		Sim.AddLoad(TankKg, At, { Methane });
		Sim.AddLoad(EngineKg, At, { FeedA, FeedB });
		Sim.AddLoad(TankKg, At, { Oxygen });
		Sim.FillPiece(Methane, EGasSpecies::CH4, FluidTuning::DefaultScoopMaxPressure, FillKelvin);
		Sim.FillPiece(Oxygen, EGasSpecies::O2, 50.0e5, FillKelvin);
		Sim.GetEngine().Install(FeedA, FeedB, FVector(-3.25, 3.75, EngineTuning::HubHeight));
		Sim.SyncLoads();
	}

	/** Puts a rig at rest at an altitude with exactly the gas and reactor that hold it there. False if it can't. */
	bool StartHeld(FRigSim& Sim, double Game)
	{
		Sim.SyncLoads();
		const double Volume = Sim.GetBuoyancy().GetEnvelope().Volume;
		const double Heat = FRigHeatModel::RequiredHeat(Sim.GetTotalMass(), Game, Volume, HeatTuning::EnvelopeSkinLossCoefficient);
		Sim.GetHeat().SetReactorThrottle(FMath::Min(1.0, Heat / HeatTuning::ReactorThermalPower));
		FRigFlightState State;
		State.Altitude = Game;
		Sim.StartFlight(State, FRigBuoyancy::RequiredGasTemperature(Sim.GetTotalMass(), Game, Volume));
		return Heat <= HeatTuning::ReactorThermalPower;
	}

	/** Where thrust meets sideways drag. Thrust falls and drag rises with speed, so there is one crossing. */
	double EquilibriumSpeed(double ShaftPower, double Density, double Area, double DragFactor)
	{
		double Low = 0.0, High = 300.0;
		for (int I = 0; I < 100; ++I)
		{
			const double V = 0.5 * (Low + High);
			(FRigEngine::PropellerThrust(ShaftPower, V, Density, Area) > DragFactor * V * V ? Low : High) = V;
		}
		return 0.5 * (Low + High);
	}

	/** Shaft power that gives a thrust at a speed (thrust rises with power). */
	double ShaftPowerFor(double Thrust, double Speed, double Density, double Area)
	{
		double Low = 0.0, High = 5.0e6;
		for (int I = 0; I < 60; ++I)
		{
			const double P = 0.5 * (Low + High);
			(FRigEngine::PropellerThrust(P, Speed, Density, Area) < Thrust ? Low : High) = P;
		}
		return 0.5 * (Low + High);
	}

	double EngineMethaneKgPerMin(double ShaftPower)
	{
		return ShaftPower / EngineTuning::ThermalEfficiency / EngineTuning::MethaneHeatOfCombustion * MolarMassOf(EGasSpecies::CH4) * 60.0;
	}
	double EngineOxygenKgPerMin(double ShaftPower)
	{
		return 2.0 * ShaftPower / EngineTuning::ThermalEfficiency / EngineTuning::MethaneHeatOfCombustion * MolarMassOf(EGasSpecies::O2) * 60.0;
	}
	double BurnerOxygenKgPerMin(double Heat)
	{
		return 0.5 * Heat / HeatTuning::HydrogenHeatOfCombustion * MolarMassOf(EGasSpecies::O2) * 60.0;
	}
	/** Kilograms of tank for each kilogram of a gas it holds, ideal gas at SkiffTankBar and the air's temperature. */
	double TankKgPerKg(EGasSpecies Species, double Kelvin)
	{
		return Assumed::TankKgPerM3 * GasConstant * Kelvin / (Assumed::SkiffTankBar * 1.0e5 * MolarMassOf(Species));
	}
	double EngineKgFor(double ShaftPower) { return Assumed::EngineBaseKg + Assumed::EngineKgPerKw * ShaftPower / 1000.0; }

	// --- Skiff (a): a balloon ---------------------------------------------------------------------------------------

	struct FBalloon
	{
		bool bWorks = false;
		double Volume = 0, Mass = 0, SkinKg = 0, TankKgs = 0, Heat = 0, BurnO2 = 0, BurnH2 = 0, EngineO2 = 0, EngineCH4 = 0;
		double MethaneKg = 0, Speed = 0, Minutes = 0, RangeKm = 0, HoverMinutes = 0;
	};

	FBalloon SolveBalloon(const FLevel& L, double SkinLoss, double SkinKgPerM2, double DeltaT, double OxygenKg)
	{
		const double Lift = FRigBuoyancy::LiftPerCubicMetre(L.Game, L.Air.Temperature + DeltaT);
		const double Shaft = Assumed::BalloonShaftW;
		const double Usable = 1.0 - L.Bar / Assumed::SkiffTankBar;   // a feed stops at the air's pressure, as the game's do
		FBalloon B;
		B.EngineO2 = EngineOxygenKgPerMin(Shaft);
		B.EngineCH4 = EngineMethaneKgPerMin(Shaft);
		auto Work = [&](double V)
		{
			B.Volume = V;
			B.SkinKg = SkinKgPerM2 * SkinOf(V);
			B.Heat = SkinLoss * SkinOf(V) * DeltaT;
			B.BurnO2 = BurnerOxygenKgPerMin(B.Heat);
			B.BurnH2 = B.BurnO2 * 2.0 * MolarMassOf(EGasSpecies::H2) / MolarMassOf(EGasSpecies::O2);
			B.Minutes = OxygenKg * Usable / (B.BurnO2 + B.EngineO2);
			B.HoverMinutes = B.BurnO2 > 0.0 ? OxygenKg * Usable / B.BurnO2 : 0.0;   // 0: it needs no burner
			B.MethaneKg = B.EngineCH4 * B.Minutes / Usable;
			B.TankKgs = OxygenKg * TankKgPerKg(EGasSpecies::O2, L.Air.Temperature) + B.MethaneKg * TankKgPerKg(EGasSpecies::CH4, L.Air.Temperature);
			B.Mass = Assumed::PersonKg + Assumed::HookAndLineKg + Assumed::FrameKg + (DeltaT > 0.0 ? Assumed::SkiffBurnerKg : 0.0) + EngineKgFor(Shaft)
				+ OxygenKg + B.MethaneKg + B.TankKgs + B.SkinKg;
			return Lift * V - B.Mass;
		};
		// Lift grows with volume and the skin with its 2/3 power; the methane only shrinks as the burner takes more of
		// the oxygen. So lift less mass crosses zero once, going up.
		double High = 100.0;
		while (Work(High) < 0.0) { High *= 1.5; if (High > 1.0e6) { return B; } }
		double Low = High / 1.5;
		if (Work(Low) >= 0.0) { Low = 1.0; }
		for (int I = 0; I < 100; ++I)
		{
			const double V = 0.5 * (Low + High);
			(Work(V) < 0.0 ? Low : High) = V;
		}
		Work(High);
		const double R = RadiusOf(B.Volume);
		const double Drag = 0.5 * L.Air.Density * (BuoyancyTuning::EnvelopeDragCoefficient * Pi * R * R + Assumed::BalloonBodyDragArea);
		const double Disc = Pi * 0.25 * Assumed::SkiffPropDiameter * Assumed::SkiffPropDiameter;
		B.Speed = EquilibriumSpeed(Shaft, L.Air.Density, Disc, Drag);
		B.RangeKm = B.Speed * B.Minutes * 60.0 / 1000.0;
		B.bWorks = true;
		return B;
	}

	void PrintBalloons(const FLevel (&Levels)[4], bool bThickerLoss, double SkinLoss, double SkinKgPerM2, double DeltaT,
		double OxygenKg = Assumed::BalloonOxygenKg)
	{
		for (const FLevel& L : Levels)
		{
			const FBalloon B = SolveBalloon(L, SkinLoss * (bThickerLoss ? ThickerAirLoss(L) : 1.0), SkinKgPerM2, DeltaT, OxygenKg);
			if (!B.bWorks) { std::printf("  %3.0f  cannot lift itself at any size\n", L.Bar); continue; }
			std::printf("  %3.0f  %7.0f  %5.1f  %6.0f (%5.0f, %4.0f)  %6.0f  | %5.2f  %5.3f | %5.2f  %5.2f | %5.2f  %4.0f  %5.1f | %4.0f\n", L.Bar, B.Volume, 2 * RadiusOf(B.Volume),
				B.Mass, B.SkinKg, B.TankKgs, B.Heat / 1e3, B.BurnO2, B.BurnH2, B.EngineO2, B.EngineCH4, B.Speed, B.Minutes, B.RangeKm, B.HoverMinutes);
		}
	}

	// --- Skiff (b): wings -------------------------------------------------------------------------------------------

	struct FWing
	{
		bool bWorks = false;
		double Area = 0, Mass = 0, Cruise = 0, Glide = 0, Sink = 0, Shaft = 0, O2 = 0, CH4 = 0, MethaneKg = 0, Minutes = 0, RangeKm = 0;
	};

	/** Everything about a winged skiff of an area whose stall speed is VStall. Returns its stall lift less its weight, kg. */
	double WorkWing(const FLevel& L, double VStall, double Area, FWing& W)
	{
		W.Area = Area;
		W.Cruise = Assumed::WingCruiseOverStall * VStall;
		const double Cl = Assumed::WingMaxLift / (Assumed::WingCruiseOverStall * Assumed::WingCruiseOverStall);
		const double Cd = Assumed::WingCd0 + Cl * Cl / (Pi * Assumed::WingOswald * Assumed::WingAspect);
		W.Glide = Cl / Cd;
		W.Sink = W.Cruise / W.Glide;
		const double Usable = 1.0 - L.Bar / Assumed::SkiffTankBar;
		const double Carried = 0.5 * L.Air.Density * VStall * VStall * Assumed::WingMaxLift * Area / G;   // kg held up at the stall
		const double Disc = Pi * 0.25 * Assumed::SkiffPropDiameter * Assumed::SkiffPropDiameter;
		// Size the engine for the weight this wing holds; at the solution that is the skiff's own weight.
		W.Shaft = ShaftPowerFor(Carried * G / W.Glide, W.Cruise, L.Air.Density, Disc);
		W.O2 = EngineOxygenKgPerMin(W.Shaft);
		W.CH4 = EngineMethaneKgPerMin(W.Shaft);
		W.Minutes = Assumed::WingOxygenKg * Usable / W.O2;
		W.MethaneKg = W.CH4 * W.Minutes / Usable;
		W.RangeKm = W.Cruise * W.Minutes * 60.0 / 1000.0;
		W.Mass = Assumed::PersonKg + Assumed::HookAndLineKg + Assumed::FrameKg + EngineKgFor(Assumed::WingPowerReserve * W.Shaft)
			+ Assumed::WingOxygenKg * (1.0 + TankKgPerKg(EGasSpecies::O2, L.Air.Temperature))
			+ W.MethaneKg * (1.0 + TankKgPerKg(EGasSpecies::CH4, L.Air.Temperature)) + Assumed::WingKgPerM2 * Area;
		return Carried - W.Mass;
	}

	FWing SolveWing(const FLevel& L, double VStall)
	{
		// Scan for the first area that works, then bisect inside that step (a bigger wing can stop helping: its own
		// weight and engine grow too).
		FWing W;
		constexpr double Step = 0.5;
		for (double Area = Step; Area <= Assumed::LargestWing; Area += Step)
		{
			if (WorkWing(L, VStall, Area, W) >= 0.0)
			{
				double Low = Area - Step, High = Area;
				for (int I = 0; I < 60; ++I)
				{
					const double M = 0.5 * (Low + High);
					(WorkWing(L, VStall, M, W) < 0.0 ? Low : High) = M;
				}
				WorkWing(L, VStall, High, W);
				W.bWorks = true;
				return W;
			}
		}
		return W;
	}

	/** Envelope volume that floats a weight (everything but the envelope), re-weighing its skin and rigging. */
	double VolumeWithSkin(double KgWithoutEnvelope, double Game, double GasKelvin)
	{
		double V = 1000.0;
		for (int I = 0; I < 500; ++I)
		{
			V = FRigBuoyancy::RequiredVolume(KgWithoutEnvelope + Assumed::RiggingKg + Assumed::SkinKgPerM2 * SkinOf(V), Game, GasKelvin);
		}
		return V;
	}

	// --- The altitude hold ----------------------------------------------------------------------------------------

	/** The autopilot test's burner rig: the starter rig plus a burner between a hydrogen and an oxygen tank. */
	double AddBurnerRig(FRigSim& Sim, double StarterPartKg)
	{
		FFluidSystem& Fluids = Sim.GetFluids();
		Sim.AddLoad(StarterPartKg, FVector(0.0, 0.0, 1.0));
		const int32 Fuel = Fluids.AddPiece(TankVolume), FeedA = Fluids.AddPiece(FeedVolume), FeedB = Fluids.AddPiece(FeedVolume), Oxygen = Fluids.AddPiece(TankVolume);
		Fluids.Connect(Fuel, FeedA);
		Fluids.Connect(FeedB, Oxygen);
		Sim.AddLoad(TankKg, FVector(0.25, 1.75, 1.0), { Fuel });
		Sim.AddLoad(BurnerKg, FVector(1.75, 1.75, 0.95), { FeedA, FeedB });
		Sim.AddLoad(TankKg, FVector(3.25, 1.75, 1.0), { Oxygen });
		Sim.SetBurnerFeeds(FeedA, FeedB);
		Sim.FillPiece(Fuel, EGasSpecies::H2, 200.0e5, FillKelvin);
		Sim.FillPiece(Oxygen, EGasSpecies::O2, 100.0e5, FillKelvin);
		Sim.SyncLoads();
		return Sim.GetTotalMass();
	}

	struct FHoldRun { bool bStarted = true; double Lowest = 0.0, BackMinutes = 0.0, O2 = 0.0, End = 0.0, StartReactor = 0.0; };

	/** A burner rig at rest, given an extra load; the hour after, with the hold on or off. */
	FHoldRun RunHold(double Game, double Volume, double EnvelopeSavedKg, double AddKg, bool bHold, bool bHeatedFloat = false)
	{
		FEnvelopeConfig Envelope;
		Envelope.Volume = Volume;
		FRigSim Sim(Envelope);
		AddBurnerRig(Sim, StarterKg - EnvelopeSavedKg);
		FHoldRun Run;
		if (bHeatedFloat)
		{
			Sim.GetHeat().SetReactorThrottle(MachineTuning::StarterReactorThrottle);
			Sim.StartFlightAtHeatedFloat();
		}
		else
		{
			Run.bStarted = StartHeld(Sim, Game);
		}
		Run.StartReactor = Sim.GetHeat().GetReactorThrottle();
		const double Start = Sim.GetState().Altitude;
		if (bHold) { Sim.GetAltitudeHold().Engage(Start); }
		Sim.AddLoad(AddKg, FVector(0.0, 0.0, 1.0));
		for (int Step = 1; Step <= 3600 * 60 && !Sim.IsLost(); ++Step)
		{
			Sim.Step();
			const double Off = Sim.GetState().Altitude - Start;
			Run.Lowest = FMath::Min(Run.Lowest, Off);
			if (std::fabs(Off) > AltitudeHoldTuning::HoldingBand) { Run.BackMinutes = Step / 3600.0; }
		}
		Run.End = Sim.GetState().Altitude - Start;
		Run.O2 = Sim.GetHeat().GetOxygenBurned() * MolarMassOf(EGasSpecies::O2);
		return Run;
	}

	/** Water and ammonia one fill of scoop + condenser + tank catches in five minutes, kg (the real plumbing). */
	void RunCondenser(double Game, double SetKelvin, double& WaterKg, double& AmmoniaKg)
	{
		FRigSim Sim;
		FFluidSystem& Fluids = Sim.GetFluids();
		const int32 Scoop = Fluids.AddPiece(ScoopVolume), Coil = Fluids.AddPiece(CondenserVolume), Tank = Fluids.AddPiece(TankVolume);
		Fluids.Connect(Scoop, Coil);
		Fluids.Connect(Coil, Tank);
		Sim.AddScoop(Fluids.AddScoop(Scoop));
		Sim.AddCondenser(Coil);
		Sim.SetCondenserTemperature(SetKelvin);
		Sim.SetGroundAltitude(Game);
		Sim.SetScoopsRunning(true);
		Sim.SetCondensersRunning(true);
		for (int Step = 0; Step < 5 * 3600; ++Step) { Sim.Step(); }
		const FFluidVolume* Network = Fluids.GetNetwork(Fluids.GetNetworkOf(Tank));
		WaterKg = Network->GetCondensedMoles(EGasSpecies::H2O) * MolarMassOf(EGasSpecies::H2O);
		AmmoniaKg = Network->GetCondensedMoles(EGasSpecies::NH3) * MolarMassOf(EGasSpecies::NH3);
	}

	int Failures = 0;
	void Check(const char* What, double Got, double Want, double Tolerance)
	{
		const bool bOk = std::fabs(Got - Want) <= Tolerance;
		Failures += bOk ? 0 : 1;
		std::printf("  %s  %-58s %11.4f  (known %.4f, within %.4g)\n", bOk ? "ok  " : "FAIL", What, Got, Want, Tolerance);
	}

	const char* LayerName(EAtmosphereLayer Layer)
	{
		switch (Layer)
		{
		case EAtmosphereLayer::HighSky: return "high sky";
		case EAtmosphereLayer::Upper: return "upper";
		case EAtmosphereLayer::Lower: return "lower";
		case EAtmosphereLayer::Deep: return "deep";
		default: return "past crush";
		}
	}
}

int main()
{
	const FAtmosphereModel& Model = FAtmosphereModel::Get();
	const FLevel Levels[4] = { LevelAt(1.0), LevelAt(2.0), LevelAt(4.0), LevelAt(7.0) };
	const FLevel& One = Levels[0];
	const double Starter = MachineTuning::StarterReactorThrottle;
	const double Skin = HeatTuning::EnvelopeSkinLossCoefficient;

	// ----------------------------------------------------------------------------------------------------------------
	std::printf("0. CHECKS AGAINST NUMBERS THE GAME ALREADY REPORTS\n");
	bool bFalls = true;
	for (double Z = Model.TableBottom(); Z < Model.TableTop(); Z += 50.0) { bFalls &= Model.Sample(Z).Pressure > Model.Sample(Z + 50.0).Pressure; }
	Check("pressure falls with height over the whole table (1 = yes)", bFalls ? 1.0 : 0.0, 1.0, 0.0);
	for (const FLevel& L : Levels) { Check("pressure found, bar", L.Air.Pressure / 1.0e5, L.Bar, 1.0e-9); }
	Check("air at 1 bar, K", One.Air.Temperature, 165.0, 1.0e-6);
	Check("starter rig, kg", StarterKg, 9925.0, 1.0);
	Check("water cloud base, game m", Model.CloudBaseAltitude(EGasSpecies::H2O) / 100.0, -1560.0, 5.0);
	Check("crush depth pressure, bar", Model.Sample(Model.CrushDepth()).Pressure / 1.0e5, 16.8, 0.1);
	double PlantKg = 0.0;
	{
		FRigSim Sim;
		Sim.AddLoad(StarterKg, FVector(0.0, 0.0, 1.0));
		Sim.GetHeat().SetReactorThrottle(Starter);
		Sim.StartFlightAtHeatedFloat();
		Check("starter rig's float, game m", Sim.GetState().Altitude, 7.1, 0.1);
		AddEnginePlant(Sim);
		PlantKg = Sim.GetTotalMass() - StarterKg;
		std::printf("        the engine plant weighs %.1f kg; spare lift with it on, at the float: %+.1f kg at once\n", PlantKg, SpareLiftKg(Sim));
		for (int Second = 1; Second <= 90; ++Second)
		{
			for (int Step = 0; Step < 60; ++Step) { Sim.Step(); }
			if (Second % 15 == 0) { std::printf("        after %d s: %+.1f kg, at game %+.1f m\n", Second, SpareLiftKg(Sim), Sim.GetState().Altitude); }
		}
	}
	Check("engine static thrust at 1 bar, N", FRigEngine::PropellerThrust(EngineTuning::ShaftPower, 0.0, One.Air.Density, FRigEngine::DiscArea()), 4959.0, 1.0);
	Check("top speed at 1 bar, m/s", EquilibriumSpeed(EngineTuning::ShaftPower, One.Air.Density, FRigEngine::DiscArea(), FRigBuoyancy::SideDragFactor(One.Air.Density, RigVolume)), 6.4, 0.06);
	Check("methane at full, kg/min", EngineMethaneKgPerMin(EngineTuning::ShaftPower), 0.80, 0.005);
	Check("oxygen at full, kg/min", EngineOxygenKgPerMin(EngineTuning::ShaftPower), 3.19, 0.005);
	Check("burner oxygen at 10 MW, kg/min", BurnerOxygenKgPerMin(HeatTuning::BurnerHeatPower), HeatTuning::BurnerOxygenKgPerMinute, 1.0e-9);
	{
		const FHoldRun Run = RunHold(0.0, RigVolume, 0.0, 380.0, true, true);
		Check("hold after +380 kg: minutes back to the band", Run.BackMinutes, 11.0, 1.0);
		Check("hold after +380 kg: oxygen, kg", Run.O2, 168.0, 3.0);
	}

	// ----------------------------------------------------------------------------------------------------------------
	std::printf("\n1. THE AIR\n");
	std::printf("  bar  model m    game m   T K    kg/m3   wind m/s  layer   g/mol   NH3 ppm  H2O ppm | game m above water base, above crush, below ammonia base\n");
	const double WaterBase = Model.CloudBaseAltitude(EGasSpecies::H2O) / 100.0;
	const double AmmoniaBase = Model.CloudBaseAltitude(EGasSpecies::NH3) / 100.0;
	const double Crush = CrushDepthGameAltitude();
	for (const FLevel& L : Levels)
	{
		std::printf("  %3.0f  %8.0f  %7.1f  %5.1f  %.4f  %6.1f    %-6s  %.4f  %6.1f  %7.2f | %6.0f  %6.0f  %6.0f\n", L.Bar, L.Air.Altitude, L.Game, L.Air.Temperature,
			L.Air.Density, L.Air.WindSpeed, LayerName(L.Air.Layer), L.Air.MeanMolarMass * 1000.0, 1.0e6 * L.Air.Composition[EGasSpecies::NH3],
			1.0e6 * L.Air.Composition[EGasSpecies::H2O], L.Game - WaterBase, L.Game - Crush, AmmoniaBase - L.Game);
	}
	std::printf("  ammonia base game %+.1f m (%.2f bar), water base %+.1f m (%.2f bar, %.1f K), crush %+.0f m\n", AmmoniaBase, Model.Sample(AmmoniaBase * 100).Pressure / 1e5,
		WaterBase, Model.Sample(WaterBase * 100).Pressure / 1e5, Model.Sample(WaterBase * 100).Temperature, Crush);
	for (const FLevel& L : Levels)
	{
		std::printf("  %.0f bar: the wind 100 game m below is %+.1f m/s faster, 300 m below %+.1f\n", L.Bar, FAtmosphereModel::WindSpeedAt(L.Air.Altitude - 1.0e4) - L.Air.WindSpeed,
			FAtmosphereModel::WindSpeedAt(L.Air.Altitude - 3.0e4) - L.Air.WindSpeed);
	}

	// ----------------------------------------------------------------------------------------------------------------
	const double Warmer = SteadyGas(RigVolume, 0.0, Starter) - One.Air.Temperature;
	std::printf("\n2. THE STARTER RIG (%.1f kg, %.0f m3 envelope, reactor at 80%% keeps its gas %.1f K above the air)\n", StarterKg, RigVolume, Warmer);
	double SpareToday = 0.0;
	std::printf("  a) Same envelope, held at that depth. Spare lift, kg:\n");
	std::printf("  bar | 80%%: gas K  lift/m3  lift kg   spare  with plant | 100%%: gas K   spare  with plant | inertia t  gas MJ/K\n");
	for (const FLevel& L : Levels)
	{
		double Spare[2][2] = {}, Lift = 0.0, Gas[2] = {}, Effective = 0.0, Capacity = 0.0;
		for (int Full = 0; Full < 2; ++Full)
		{
			for (int Plant = 0; Plant < 2; ++Plant)
			{
				FRigSim Sim;
				Sim.AddLoad(StarterKg, FVector(0.0, 0.0, 1.0));
				if (Plant) { AddEnginePlant(Sim); }
				FRigFlightState State;
				State.Altitude = L.Game;
				Gas[Full] = SteadyGas(RigVolume, L.Game, Full ? 1.0 : Starter);
				Sim.StartFlight(State, Gas[Full]);
				Spare[Full][Plant] = SpareLiftKg(Sim);
				if (!Full && !Plant)
				{
					Lift = Sim.GetBuoyancy().ComputeForces().Lift / G;
					Effective = Sim.GetBuoyancy().ComputeForces().EffectiveMass / 1000.0;
					Capacity = Sim.GetHeat().GetGasHeatCapacity() / 1.0e6;
				}
			}
		}
		if (L.Bar == 1.0) { SpareToday = Spare[0][0]; }
		std::printf("  %3.0f |     %5.1f   %.4f  %7.0f  %+7.0f  %+7.0f    |      %5.1f  %+7.0f  %+7.0f   |  %6.1f   %6.1f\n", L.Bar, Gas[0], Lift / RigVolume, Lift,
			Spare[0][0], Spare[0][1], Gas[1], Spare[1][0], Spare[1][1], Effective, Capacity);
	}
	std::printf("     today's spare lift at 1 bar exactly, 80%%: %+.1f kg (the game starts the rig at its float, game +7.1 m, where it is zero)\n", SpareToday);

	std::printf("  b) Same envelope, only the heat that leaves today's spare lift (RequiredHeat; and x the thicker-air loss estimate):\n");
	std::printf("  bar | bare: gas K    MW  reactor  (estimate MW) | with plant: gas K    MW  reactor  (estimate MW)\n");
	for (const FLevel& L : Levels)
	{
		std::printf("  %3.0f", L.Bar);
		for (const double Kg : { StarterKg + SpareToday, StarterKg + PlantKg + SpareToday })
		{
			const double Heat = FRigHeatModel::RequiredHeat(Kg, L.Game, RigVolume, Skin);
			std::printf(" |  %9.1f  %5.2f  %4.0f%%  (%5.2f)", FRigBuoyancy::RequiredGasTemperature(Kg, L.Game, RigVolume), Heat / 1e6,
				100.0 * Heat / HeatTuning::ReactorThermalPower, ThickerAirLoss(L) * Heat / 1e6);
		}
		std::printf("\n");
	}

	std::printf("  c) Envelope resized for today's spare lift, gas still %.1f K above the air:\n", Warmer);
	std::printf("  bar            | rig weight unchanged: m3  across m   MW (estimate) | skin re-weighed: m3  across m   MW (estimate) | loss estimate\n");
	for (const FLevel& L : Levels)
	{
		for (int Plant = 0; Plant < 2; ++Plant)
		{
			const double Kg = StarterKg + SpareToday + (Plant ? PlantKg : 0.0);
			const double Gas = L.Air.Temperature + Warmer;
			const double V = FRigBuoyancy::RequiredVolume(Kg, L.Game, Gas);
			const double VSkin = VolumeWithSkin(Kg - EnvelopeKg, L.Game, Gas);
			const double Heat = FRigHeatModel::RequiredHeat(Kg, L.Game, V, Skin);
			const double HeatSkin = Skin * SkinOf(VSkin) * Warmer;
			const double Thicker = ThickerAirLoss(L);
			std::printf("  %3.0f %-10s |  %16.0f  %5.1f    %4.2f (%4.2f)      |  %12.0f  %5.1f     %4.2f (%4.2f)    | x%.2f\n", L.Bar, Plant ? "with plant" : "bare", V, 2 * RadiusOf(V),
				Heat / 1e6, Heat * Thicker / 1e6, VSkin, 2 * RadiusOf(VSkin), HeatSkin / 1e6, HeatSkin * Thicker / 1e6, Thicker);
		}
	}
	std::printf("     resized with the gas at today's %.0f K instead (weight unchanged, bare):", One.Air.Temperature + Warmer);
	for (const FLevel& L : Levels) { std::printf("  %.0f bar %.0f m3;", L.Bar, FRigBuoyancy::RequiredVolume(StarterKg + SpareToday, L.Game, One.Air.Temperature + Warmer)); }
	std::printf("\n");

	// ----------------------------------------------------------------------------------------------------------------
	std::printf("\n3. THE F19 ENGINE (200 kW)\n");
	std::printf("  bar  static N | top m/s: today's envelope, resized (with plant) | stepped 10 min: m/s, CH4, O2 kg/min, climb | separator kg/min, share of full burn | methane tank (10 bar, air's T): kg, min at full\n");
	for (const FLevel& L : Levels)
	{
		const double Power = EngineTuning::ShaftPower;
		const double Area = FRigEngine::DiscArea();
		const double Resized = FRigBuoyancy::RequiredVolume(StarterKg + PlantKg + SpareToday, L.Game, L.Air.Temperature + Warmer);
		FRigSim Sim;
		Sim.AddLoad(StarterKg, FVector(0.0, 0.0, 1.0));
		AddEnginePlant(Sim);
		const bool bCopes = StartHeld(Sim, L.Game);
		Sim.GetEngine().SetThrottle(1.0);
		double CH4 = 0.0, O2 = 0.0;
		for (int Step = 0; Step < 600 * 60; ++Step)
		{
			Sim.Step();
			if (Step == 60) { CH4 = Sim.GetEngine().GetReadout().MethaneKgPerMinute; O2 = Sim.GetEngine().GetReadout().OxygenKgPerMinute; }
		}
		const double MethaneMoles = L.Air.Pressure * EngineTuning::SeparatorIntakeRate / (GasConstant * L.Air.Temperature) * L.Air.Composition[EGasSpecies::CH4];
		const double TankKgs = FluidTuning::DefaultScoopMaxPressure * TankVolume / (GasConstant * L.Air.Temperature) * MolarMassOf(EGasSpecies::CH4);
		std::printf("  %3.0f  %7.0f  |  %5.2f  %5.2f  |  %5.2f  %.3f  %.3f  %+6.1f m%s%s  |  %.2f  %3.0f%%  |  %5.1f  %4.1f\n", L.Bar,
			FRigEngine::PropellerThrust(Power, 0.0, L.Air.Density, Area),
			EquilibriumSpeed(Power, L.Air.Density, Area, FRigBuoyancy::SideDragFactor(L.Air.Density, RigVolume)),
			EquilibriumSpeed(Power, L.Air.Density, Area, FRigBuoyancy::SideDragFactor(L.Air.Density, Resized)),
			Sim.GetState().DriftSpeedX, CH4, O2, Sim.GetState().Altitude - L.Game, bCopes ? "" : " (reactor too small)",
			Sim.GetEngine().GetReadout().bStarved ? " (starved by the end)" : "",
			MethaneMoles * MolarMassOf(EGasSpecies::CH4) * 60.0, 100.0 * MethaneMoles / EngineTuning::MethanePerSecond,
			TankKgs, TankKgs * (1.0 - L.Air.Pressure / FluidTuning::DefaultScoopMaxPressure) / EngineMethaneKgPerMin(Power));
	}

	// ----------------------------------------------------------------------------------------------------------------
	std::printf("\n4a. SKIFF AS A BALLOON (%.0f kW propeller, %.0f kg oxygen, gas %.0f K above the air, the rig's double skin)\n",
		Assumed::BalloonShaftW / 1000.0, Assumed::BalloonOxygenKg, Assumed::BalloonDeltaT);
	std::printf("  bar       m3  across  total kg (skin, tanks)  heat kW | staying up: O2, H2 kg/min | engine: O2, CH4 | m/s  min  range km | hovering only, min\n");
	PrintBalloons(Levels, false, Skin, Assumed::SkinKgPerM2, Assumed::BalloonDeltaT);
	std::printf("  ... with the thicker-air loss estimate:\n");
	PrintBalloons(Levels, true, Skin, Assumed::SkinKgPerM2, Assumed::BalloonDeltaT);
	std::printf("  ... with a plain single skin (5 W/m2K, the low end of GaspHeatTuning.h's note; 0.15 kg/m2):\n");
	PrintBalloons(Levels, false, 5.0, 0.15, Assumed::BalloonDeltaT);
	std::printf("  ... double skin, gas only 100 K above the air:\n");
	PrintBalloons(Levels, false, Skin, Assumed::SkinKgPerM2, 100.0);
	std::printf("  ... double skin, gas 300 K above the air:\n");
	PrintBalloons(Levels, false, Skin, Assumed::SkinKgPerM2, 300.0);

	std::printf("  ... double skin, gas %.0f K above the air, with only 20 kg of oxygen:\n", Assumed::BalloonDeltaT);
	PrintBalloons(Levels, false, Skin, Assumed::SkinKgPerM2, Assumed::BalloonDeltaT, 20.0);
	std::printf("  ... no burner at all: plain hydrogen at the air's temperature in a single 0.15 kg/m2 skin, 20 kg of oxygen for the engine:\n");
	PrintBalloons(Levels, false, 0.0, 0.15, 0.0, 20.0);

	std::printf("\n4b. SKIFF WITH WINGS (%.0f kg oxygen)\n", Assumed::WingOxygenKg);
	std::printf("  bar  stall m/s  wing m2  span m  total kg  cruise m/s  glide  sink m/s  level kW (installed)  O2, CH4 kg/min  min  range km\n");
	for (const FLevel& L : Levels)
	{
		for (const double Stall : { 12.0, 15.0, 20.0, 25.0 })
		{
			const FWing W = SolveWing(L, Stall);
			if (!W.bWorks) { std::printf("  %3.0f  %4.0f       no wing up to %.0f m2 carries itself and the load\n", L.Bar, Stall, Assumed::LargestWing); continue; }
			std::printf("  %3.0f  %4.0f       %6.1f   %5.1f   %5.0f     %5.1f      %4.1f   %5.2f    %5.1f (%5.1f)     %.2f  %.3f  %4.0f  %5.0f\n", L.Bar, Stall, W.Area,
				std::sqrt(W.Area * Assumed::WingAspect), W.Mass, W.Cruise, W.Glide, W.Sink, W.Shaft / 1e3, Assumed::WingPowerReserve * W.Shaft / 1e3, W.O2, W.CH4, W.Minutes, W.RangeKm);
		}
	}

	// ----------------------------------------------------------------------------------------------------------------
	std::printf("\n5. OTHER THINGS THAT CHANGE\n");
	std::printf("  a) By pressure. Water: what one 0.5 m3/s scoop draws in, if all of it were caught. A resting suit uses %.1f g of oxygen a minute; a resting body makes %.0f W.\n",
		GaspVitalsTuning::RestingOxygenPerSecond * GaspVitalsTuning::BodyTimeScale * 60000.0, GaspVitalsTuning::RestingOxygenPerSecond * GaspVitalsTuning::MetabolicHeatPerKgOxygen);
	std::printf("  bar   game m    K      kg/m3   H2O ppm  water g/min  oxygen in it g/min  suit loses W  lift/m3 at +%.0f K  spare with plant kg, same envelope\n", Warmer);
	for (const double Bar : { 1.0, 1.5, 2.0, 2.5, 3.0, 3.5, 4.0, 5.0, 6.0, 7.0, 7.4 })
	{
		const FLevel L = LevelAt(Bar);
		const double Moles = L.Air.Pressure * FluidTuning::DefaultScoopIntakeRate / (GasConstant * L.Air.Temperature) * L.Air.Composition[EGasSpecies::H2O] * 60.0;
		const double Lift = FRigBuoyancy::LiftPerCubicMetre(L.Game, L.Air.Temperature + Warmer);
		std::printf("  %3.1f  %7.0f  %5.1f  %.4f  %8.2f  %9.3f  %9.3f          %5.0f          %.4f           %+7.0f\n", Bar, L.Game, L.Air.Temperature, L.Air.Density,
			1.0e6 * L.Air.Composition[EGasSpecies::H2O], Moles * MolarMassOf(EGasSpecies::H2O) * 1000.0, 0.5 * Moles * MolarMassOf(EGasSpecies::O2) * 1000.0,
			GaspVitalsTuning::HeatLossPerKelvin * (GaspVitalsTuning::ComfortTemperature - L.Air.Temperature), Lift, Lift * RigVolume - StarterKg - PlantKg);
	}

	std::printf("  b) One fill of scoop + condenser + tank, five minutes of the real plumbing (water g, ammonia g):\n");
	for (const double SetKelvin : { MachineTuning::CondenserDefaultTemperature, 230.0, 165.0 })
	{
		std::printf("    condenser at %.0f K:", SetKelvin);
		for (const double Bar : { 1.0, 2.0, 4.0, 7.0, 7.4 })
		{
			double Water = 0.0, Ammonia = 0.0;
			RunCondenser(LevelAt(Bar).Game, SetKelvin, Water, Ammonia);
			std::printf("  %.1f bar %.2f, %.2f;", Bar, Water * 1000.0, Ammonia * 1000.0);
		}
		std::printf("\n");
	}

	std::printf("  c) The autopilot test's burner rig, given a load, the hour after (that test's limits for 380 kg: lowest -60 m, back by 15 min, hold off below -500 m):\n");
	std::printf("     bar      m3  load kg  start reactor | hold on: lowest m, last outside the 2 m band min, oxygen kg, end m | hold off: end m\n");
	for (const FLevel& L : Levels)
	{
		double BurnerRigKg = 0.0;
		{
			FRigSim Sim;
			BurnerRigKg = AddBurnerRig(Sim, StarterKg);
		}
		// Resized the same way as 2c: gas as far above the air as today, the skin re-weighed, today's spare lift kept.
		const double V = VolumeWithSkin(BurnerRigKg - EnvelopeKg, L.Game, L.Air.Temperature + Warmer);
		for (int Small = 0; Small < 2; ++Small)
		{
			const double Volume = Small ? V : RigVolume;
			const double Saved = Small ? EnvelopeKg - Assumed::RiggingKg - Assumed::SkinKgPerM2 * SkinOf(V) : 0.0;
			for (const double LoadKg : { 380.0, 450.0 })
			{
				const FHoldRun On = RunHold(L.Game, Volume, Saved, LoadKg, true);
				const FHoldRun Off = RunHold(L.Game, Volume, Saved, LoadKg, false);
				std::printf("     %3.0f  %7.0f  %4.0f  %5.0f%%%s | %+7.1f  %5.1f  %6.1f  %+7.1f | %+8.1f\n", L.Bar, Volume, LoadKg, 100.0 * On.StartReactor, On.bStarted ? "" : " (too small)",
					On.Lowest, On.BackMinutes, On.O2, On.End, Off.End);
			}
		}
	}
	std::printf("\n%d check(s) failed.\n", Failures);
	return Failures > 0 ? 1 : 0;
}
