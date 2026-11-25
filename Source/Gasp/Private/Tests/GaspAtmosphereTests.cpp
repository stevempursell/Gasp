// Tests for the atmosphere model (backlog F1). They check the physical rules, and take every altitude and boundary
// from the model itself, so retuning GaspAtmosphereTuning.h needs no test edits unless it breaks a rule.

#include "Misc/AutomationTest.h"
#include "Sim/GaspAtmosphere.h"

#if WITH_DEV_AUTOMATION_TESTS

using namespace Gasp::Sim;

namespace
{
	constexpr EAutomationTestFlags AtmosphereTestFlags = EAutomationTestFlags::EditorContext | EAutomationTestFlags::EngineFilter;

	/** Scan step for the whole-table sweeps, m. */
	constexpr double ScanStep = 100.0;

	const TCHAR* LayerName(EAtmosphereLayer Layer)
	{
		switch (Layer)
		{
		case EAtmosphereLayer::HighSky:        return TEXT("HighSky");
		case EAtmosphereLayer::Upper:          return TEXT("Upper");
		case EAtmosphereLayer::Lower:          return TEXT("Lower");
		case EAtmosphereLayer::Deep:           return TEXT("Deep");
		case EAtmosphereLayer::PastCrushDepth: return TEXT("PastCrushDepth");
		default:                               return TEXT("?");
		}
	}

	/** Layer check that names the layers in the failure message. */
	void TestLayer(FAutomationTestBase& Test, const FString& What, EAtmosphereLayer Actual, EAtmosphereLayer Expected)
	{
		if (Actual != Expected)
		{
			Test.AddError(FString::Printf(TEXT("%s: got %s, expected %s"), *What, LayerName(Actual), LayerName(Expected)));
		}
	}

	const EAtmosphereLayer LayersTopDown[] = {
		EAtmosphereLayer::HighSky, EAtmosphereLayer::Upper, EAtmosphereLayer::Lower, EAtmosphereLayer::Deep,
		EAtmosphereLayer::PastCrushDepth
	};
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspAtmosphereDensityFallsTest, "Gasp.Sim.Atmosphere.DensityFallsWithHeight", AtmosphereTestFlags)
bool FGaspAtmosphereDensityFallsTest::RunTest(const FString& Parameters)
{
	const FAtmosphereModel& Model = FAtmosphereModel::Get();
	double Previous = Model.Sample(Model.TableBottom()).Density;
	int32 Failures = 0;
	for (double Altitude = Model.TableBottom() + ScanStep; Altitude <= Model.TableTop(); Altitude += ScanStep)
	{
		const double Density = Model.Sample(Altitude).Density;
		if (!(Density < Previous) && Failures++ < 5)
		{
			AddError(FString::Printf(TEXT("Density does not fall at %.0f m: %g >= %g kg/m^3"), Altitude, Density, Previous));
		}
		Previous = Density;
	}
	TestEqual(TEXT("Altitudes where density did not fall"), Failures, 0);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspAtmospherePressureTest, "Gasp.Sim.Atmosphere.PressureMonotonic", AtmosphereTestFlags)
bool FGaspAtmospherePressureTest::RunTest(const FString& Parameters)
{
	const FAtmosphereModel& Model = FAtmosphereModel::Get();
	TestEqual(TEXT("Pressure at altitude 0 is 1 bar"), Model.Sample(0.0).Pressure, 1.0e5, 1.0e-6);

	double Previous = Model.Sample(Model.TableBottom()).Pressure;
	int32 Failures = 0;
	for (double Altitude = Model.TableBottom() + ScanStep; Altitude <= Model.TableTop(); Altitude += ScanStep)
	{
		const double Pressure = Model.Sample(Altitude).Pressure;
		if (!(Pressure < Previous && Pressure > 0.0) && Failures++ < 5)
		{
			AddError(FString::Printf(TEXT("Pressure does not fall at %.0f m: %g >= %g Pa"), Altitude, Pressure, Previous));
		}
		Previous = Pressure;
	}
	TestEqual(TEXT("Altitudes where pressure did not fall"), Failures, 0);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspAtmosphereHydrostaticTest, "Gasp.Sim.Atmosphere.HydrostaticBalance", AtmosphereTestFlags)
bool FGaspAtmosphereHydrostaticTest::RunTest(const FString& Parameters)
{
	// The pressure gradient must hold up the air above: -dP/dz = rho g. Gravity is recovered from the reference
	// level so the test does not hard-code it.
	const FAtmosphereModel& Model = FAtmosphereModel::Get();
	constexpr double Delta = 10.0;
	auto Gradient = [&Model](double Altitude)
	{
		return -(Model.Sample(Altitude + Delta).Pressure - Model.Sample(Altitude - Delta).Pressure) / (2.0 * Delta);
	};
	const double Gravity = Gradient(0.0) / Model.Sample(0.0).Density;
	TestTrue(FString::Printf(TEXT("Gravity is close to Earth's (%.3f m/s^2)"), Gravity), Gravity > 8.0 && Gravity < 12.0);

	double WorstError = 0.0;
	double WorstAltitude = 0.0;
	for (double Altitude = Model.TableBottom() + 1000.0; Altitude < Model.TableTop() - 1000.0; Altitude += 1000.0 + 37.0)
	{
		const double Expected = Model.Sample(Altitude).Density * Gravity;
		const double Error = FMath::Abs(Gradient(Altitude) - Expected) / Expected;
		if (Error > WorstError)
		{
			WorstError = Error;
			WorstAltitude = Altitude;
		}
	}
	TestTrue(FString::Printf(TEXT("Hydrostatic balance holds within 1e-4 everywhere (worst %.2e at %.0f m)"), WorstError, WorstAltitude),
		WorstError < 1.0e-4);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspAtmosphereLayersTest, "Gasp.Sim.Atmosphere.LayerBoundaries", AtmosphereTestFlags)
bool FGaspAtmosphereLayersTest::RunTest(const FString& Parameters)
{
	const FAtmosphereModel& Model = FAtmosphereModel::Get();
	constexpr double Nudge = 0.01;

	for (int32 Index = 0; Index + 1 < UE_ARRAY_COUNT(LayersTopDown); ++Index)
	{
		const EAtmosphereLayer Layer = LayersTopDown[Index];
		const EAtmosphereLayer Below = LayersTopDown[Index + 1];
		const double Bottom = FAtmosphereModel::LayerBottom(Layer);

		TestTrue(FString::Printf(TEXT("%s is thicker than zero"), LayerName(Layer)), FAtmosphereModel::LayerTop(Layer) > Bottom);
		TestEqual(FString::Printf(TEXT("%s top meets %s bottom"), LayerName(Below), LayerName(Layer)), FAtmosphereModel::LayerTop(Below), Bottom);
		TestLayer(*this, FString::Printf(TEXT("%s bottom is in %s"), LayerName(Layer), LayerName(Layer)), Model.Sample(Bottom).Layer, Layer);
		TestLayer(*this, FString::Printf(TEXT("Just above %s bottom is in %s"), LayerName(Layer), LayerName(Layer)), Model.Sample(Bottom + Nudge).Layer, Layer);
		TestLayer(*this, FString::Printf(TEXT("Just below %s bottom is in %s"), LayerName(Layer), LayerName(Below)), Model.Sample(Bottom - Nudge).Layer, Below);
	}

	const double Crush = FAtmosphereModel::CrushDepth();
	TestEqual(TEXT("Crush depth is the bottom of the deep layer"), Crush, FAtmosphereModel::LayerBottom(EAtmosphereLayer::Deep));
	TestFalse(TEXT("At crush depth the rig survives"), FAtmosphereModel::IsPastCrushDepth(Crush));
	TestTrue(TEXT("Just below crush depth the rig is lost"), FAtmosphereModel::IsPastCrushDepth(Crush - Nudge));
	TestLayer(*this, TEXT("Just below crush depth is the PastCrushDepth layer"), Model.Sample(Crush - Nudge).Layer, EAtmosphereLayer::PastCrushDepth);
	TestTrue(TEXT("The table reaches below crush depth"), Model.TableBottom() < Crush);
	TestTrue(TEXT("The 1 bar level is in the upper working layer"), Model.Sample(0.0).Layer == EAtmosphereLayer::Upper);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspAtmosphereCloudDecksTest, "Gasp.Sim.Atmosphere.CloudDecksInTheirLayers", AtmosphereTestFlags)
bool FGaspAtmosphereCloudDecksTest::RunTest(const FString& Parameters)
{
	// The brief puts ammonia ice clouds in the upper working layer and the water clouds in the lower layer.
	const FAtmosphereModel& Model = FAtmosphereModel::Get();
	const double AmmoniaBase = Model.CloudBaseAltitude(EGasSpecies::NH3);
	const double WaterBase = Model.CloudBaseAltitude(EGasSpecies::H2O);
	TestLayer(*this, FString::Printf(TEXT("Ammonia cloud base (%.0f m) is in the upper layer"), AmmoniaBase), FAtmosphereModel::LayerAt(AmmoniaBase), EAtmosphereLayer::Upper);
	TestLayer(*this, FString::Printf(TEXT("Water cloud base (%.0f m) is in the lower layer"), WaterBase), FAtmosphereModel::LayerAt(WaterBase), EAtmosphereLayer::Lower);

	// Water at its cloud base should be liquid-forming: warmer than freezing.
	TestTrue(TEXT("Water cloud base is above 273 K"), Model.Sample(WaterBase).Temperature > 273.15);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspAtmosphereCompositionTest, "Gasp.Sim.Atmosphere.CompositionSumsToOne", AtmosphereTestFlags)
bool FGaspAtmosphereCompositionTest::RunTest(const FString& Parameters)
{
	const FAtmosphereModel& Model = FAtmosphereModel::Get();
	int32 Failures = 0;
	auto Fail = [this, &Failures](const FString& Message)
	{
		if (Failures++ < 5) { AddError(Message); }
	};

	for (double Altitude = Model.TableBottom(); Altitude <= Model.TableTop(); Altitude += ScanStep)
	{
		const FAtmosphereSample Air = Model.Sample(Altitude);
		if (!FMath::IsNearlyEqual(Air.Composition.Sum(), 1.0, 1.0e-12))
		{
			Fail(FString::Printf(TEXT("Fractions sum to %.15f at %.0f m"), Air.Composition.Sum(), Altitude));
		}
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
		{
			const EGasSpecies Species = static_cast<EGasSpecies>(Index);
			if (Air.Composition[Species] < 0.0)
			{
				Fail(FString::Printf(TEXT("Species %d is negative at %.0f m"), Index, Altitude));
			}
		}
		for (const EGasSpecies Species : { EGasSpecies::NH3, EGasSpecies::H2O })
		{
			const double Fraction = Air.Composition[Species];
			const double Saturated = FAtmosphereModel::SaturationVapourPressure(Species, Air.Temperature) / Air.Pressure;
			if (Fraction > FAtmosphereModel::DeepFraction(Species) || Fraction > Saturated * (1.0 + 1.0e-12))
			{
				Fail(FString::Printf(TEXT("Condensable %d is supersaturated at %.0f m"), static_cast<int32>(Species), Altitude));
			}
		}
	}

	// The air is mostly hydrogen with helium second, everywhere.
	for (const double Altitude : { Model.TableTop(), 0.0, Model.TableBottom() })
	{
		const FGasComposition Air = Model.Sample(Altitude).Composition;
		TestTrue(FString::Printf(TEXT("Hydrogen dominates at %.0f m"), Altitude), Air[EGasSpecies::H2] > 0.8);
		TestTrue(FString::Printf(TEXT("Helium is second at %.0f m"), Altitude), Air[EGasSpecies::He] > Air[EGasSpecies::CH4]);
	}
	// Below each cloud deck the condensable sits at its deep fraction; well above, it is frozen out.
	for (const EGasSpecies Species : { EGasSpecies::NH3, EGasSpecies::H2O })
	{
		const double Base = Model.CloudBaseAltitude(Species);
		TestEqual(TEXT("Deep fraction below the cloud base"), Model.Sample(Base - 1000.0).Composition[Species], FAtmosphereModel::DeepFraction(Species), 1.0e-15);
		TestTrue(TEXT("Depleted 10 km above the cloud base"), Model.Sample(Base + 10000.0).Composition[Species] < FAtmosphereModel::DeepFraction(Species));
	}

	TestEqual(TEXT("Composition failures"), Failures, 0);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspAtmosphereIdealGasTest, "Gasp.Sim.Atmosphere.DensityMatchesIdealGas", AtmosphereTestFlags)
bool FGaspAtmosphereIdealGasTest::RunTest(const FString& Parameters)
{
	// rho = P M / (R T), with M summed here from the sample's own composition and the species' molar masses.
	const FAtmosphereModel& Model = FAtmosphereModel::Get();
	double WorstError = 0.0;
	for (double Altitude = Model.TableBottom(); Altitude <= Model.TableTop(); Altitude += 1000.0 + 13.0)
	{
		const FAtmosphereSample Air = Model.Sample(Altitude);
		double MolarMass = 0.0;
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
		{
			const EGasSpecies Species = static_cast<EGasSpecies>(Index);
			MolarMass += Air.Composition[Species] * MolarMassOf(Species);
		}
		const double Expected = Air.Pressure * MolarMass / (GasConstant * Air.Temperature);
		WorstError = FMath::Max(WorstError, FMath::Abs(Air.Density - Expected) / Expected);
		WorstError = FMath::Max(WorstError, FMath::Abs(Air.MeanMolarMass - MolarMass) / MolarMass);
	}
	TestTrue(FString::Printf(TEXT("Density matches the ideal gas law (worst relative error %.2e)"), WorstError), WorstError < 1.0e-12);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspAtmosphereWindTest, "Gasp.Sim.Atmosphere.WindFasterBelow", AtmosphereTestFlags)
bool FGaspAtmosphereWindTest::RunTest(const FString& Parameters)
{
	// The brief's lower layer is faster: a turbine lowered from the upper layer into it sees a real wind.
	auto MeanWind = [](EAtmosphereLayer Layer)
	{
		const double Bottom = FAtmosphereModel::LayerBottom(Layer);
		const double Top = FAtmosphereModel::LayerTop(Layer);
		double Total = 0.0;
		constexpr int32 Steps = 200;
		for (int32 Index = 0; Index < Steps; ++Index)
		{
			Total += FAtmosphereModel::WindSpeedAt(Bottom + (Top - Bottom) * (Index + 0.5) / Steps);
		}
		return Total / Steps;
	};
	const double Upper = MeanWind(EAtmosphereLayer::Upper);
	const double Lower = MeanWind(EAtmosphereLayer::Lower);
	TestTrue(FString::Printf(TEXT("Lower layer (%.1f m/s) is faster than upper (%.1f m/s)"), Lower, Upper), Lower > Upper);

	// Wind is continuous: no jump of more than 0.1 m/s across any 10 m step.
	const FAtmosphereModel& Model = FAtmosphereModel::Get();
	double WorstJump = 0.0;
	for (double Altitude = Model.TableBottom(); Altitude < Model.TableTop(); Altitude += 10.0)
	{
		WorstJump = FMath::Max(WorstJump, FMath::Abs(FAtmosphereModel::WindSpeedAt(Altitude + 10.0) - FAtmosphereModel::WindSpeedAt(Altitude)));
	}
	TestTrue(FString::Printf(TEXT("Wind is continuous (worst 10 m jump %.4f m/s)"), WorstJump), WorstJump < 0.1);
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspAtmosphereClampTest, "Gasp.Sim.Atmosphere.ClampsOutsideTable", AtmosphereTestFlags)
bool FGaspAtmosphereClampTest::RunTest(const FString& Parameters)
{
	const FAtmosphereModel& Model = FAtmosphereModel::Get();
	const FAtmosphereSample Above = Model.Sample(Model.TableTop() + 5000.0);
	const FAtmosphereSample Below = Model.Sample(Model.TableBottom() - 5000.0);
	TestTrue(TEXT("Above the table is flagged"), Above.bClamped);
	TestTrue(TEXT("Below the table is flagged"), Below.bClamped);
	TestFalse(TEXT("Inside the table is not flagged"), Model.Sample(0.0).bClamped);
	TestEqual(TEXT("Above the table reads the top"), Above.Pressure, Model.Sample(Model.TableTop()).Pressure);
	TestEqual(TEXT("Below the table reads the bottom"), Below.Pressure, Model.Sample(Model.TableBottom()).Pressure);
	TestTrue(TEXT("Below the table is past crush depth"), FAtmosphereModel::IsPastCrushDepth(Model.TableBottom() - 5000.0));
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspAtmosphereReportTest, "Gasp.Sim.Atmosphere.ReportKeyLevels", AtmosphereTestFlags)
bool FGaspAtmosphereReportTest::RunTest(const FString& Parameters)
{
	// Writes the key levels into the test report, so the numbers handed to the PM come from the model itself.
	const FAtmosphereModel& Model = FAtmosphereModel::Get();
	struct FLevel { const TCHAR* Name; double Altitude; };
	const FLevel Levels[] = {
		{ TEXT("Table top"), Model.TableTop() },
		{ TEXT("High sky bottom"), FAtmosphereModel::LayerBottom(EAtmosphereLayer::HighSky) },
		{ TEXT("Ammonia cloud base"), Model.CloudBaseAltitude(EGasSpecies::NH3) },
		{ TEXT("1 bar level"), 0.0 },
		{ TEXT("Upper layer bottom"), FAtmosphereModel::LayerBottom(EAtmosphereLayer::Upper) },
		{ TEXT("Water cloud base"), Model.CloudBaseAltitude(EGasSpecies::H2O) },
		{ TEXT("Lower layer bottom"), FAtmosphereModel::LayerBottom(EAtmosphereLayer::Lower) },
		{ TEXT("Crush depth"), FAtmosphereModel::CrushDepth() },
		{ TEXT("Table bottom"), Model.TableBottom() },
	};
	for (const FLevel& Level : Levels)
	{
		const FAtmosphereSample Air = Model.Sample(Level.Altitude);
		AddInfo(FString::Printf(TEXT("%s: z=%.1f km P=%.4f bar T=%.1f K rho=%.4f kg/m3 M=%.3f g/mol wind=%.0f m/s H2=%.4f He=%.4f CH4=%.5f NH3=%.2e H2O=%.2e layer=%s"),
			Level.Name, Air.Altitude / 1000.0, Air.Pressure / 1.0e5, Air.Temperature, Air.Density, Air.MeanMolarMass * 1000.0, Air.WindSpeed,
			Air.Composition[EGasSpecies::H2], Air.Composition[EGasSpecies::He], Air.Composition[EGasSpecies::CH4],
			Air.Composition[EGasSpecies::NH3], Air.Composition[EGasSpecies::H2O], LayerName(Air.Layer)));
	}
	return true;
}

#endif // WITH_DEV_AUTOMATION_TESTS
