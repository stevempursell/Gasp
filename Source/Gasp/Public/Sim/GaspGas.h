// Gas species the simulation knows about, and their physical constants (backlog F1; F3 builds on it).
// Plain C++, no UObjects, so the simulation can run and be tested headless.

#pragma once

#include "CoreMinimal.h"

namespace Gasp::Sim
{
	/** Gas species in the planet's air. F3 may add more (oxygen for the burner). Keep Count last. */
	enum class EGasSpecies : uint8
	{
		H2,
		He,
		CH4,
		NH3,
		H2O,
		Count
	};

	inline constexpr int32 GasSpeciesCount = static_cast<int32>(EGasSpecies::Count);

	/** Universal gas constant, J/(mol K) (CODATA 2018, exact). */
	inline constexpr double GasConstant = 8.314462618;

	/** Molar mass of a species, kg/mol (standard atomic weights). These are physics, not tunables. */
	inline constexpr double MolarMassOf(EGasSpecies Species)
	{
		switch (Species)
		{
		case EGasSpecies::H2:  return 2.01588e-3;
		case EGasSpecies::He:  return 4.002602e-3;
		case EGasSpecies::CH4: return 16.0425e-3;
		case EGasSpecies::NH3: return 17.0305e-3;
		case EGasSpecies::H2O: return 18.01528e-3;
		default:               return 0.0;
		}
	}

	/** Mole fractions of each species in a gas mixture. */
	struct FGasComposition
	{
		double MoleFraction[GasSpeciesCount] = {};

		double& operator[](EGasSpecies Species) { return MoleFraction[static_cast<int32>(Species)]; }
		double operator[](EGasSpecies Species) const { return MoleFraction[static_cast<int32>(Species)]; }

		/** Sum of all mole fractions; 1 for a well-formed mixture. */
		double Sum() const
		{
			double Total = 0.0;
			for (double Fraction : MoleFraction) { Total += Fraction; }
			return Total;
		}

		/** Mean molar mass of the mixture, kg/mol. */
		double MeanMolarMass() const
		{
			double Total = 0.0;
			for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
			{
				Total += MoleFraction[Index] * MolarMassOf(static_cast<EGasSpecies>(Index));
			}
			return Total;
		}
	};
}
