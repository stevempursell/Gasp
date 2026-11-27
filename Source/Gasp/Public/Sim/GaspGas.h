// Gas species the simulation knows about, and their physical constants (backlog F1; F3 builds on it).
// Plain C++, no UObjects, so the simulation can run and be tested headless.

#pragma once

#include "CoreMinimal.h"

namespace Gasp::Sim
{
	/** Gas species the simulation tracks: the planet's air (F1), plus oxygen (F3) for breathing and burners. The air
	 *  itself holds no oxygen. Carbon dioxide (F19) is the engines' exhaust; the air holds none of it either. Keep
	 *  Count last. */
	enum class EGasSpecies : uint8
	{
		H2,
		He,
		CH4,
		NH3,
		H2O,
		O2,
		CO2,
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
		case EGasSpecies::O2:  return 31.9988e-3;
		case EGasSpecies::CO2: return 44.0095e-3;
		default:               return 0.0;
		}
	}

	/** Chemical elements, for conservation checks (and later F4's burner and electrolysis). Keep Count last. */
	enum class EElement : uint8
	{
		H,
		He,
		C,
		N,
		O,
		Count
	};

	inline constexpr int32 ChemicalElementCount = static_cast<int32>(EElement::Count);

	/** Atoms of an element in one molecule of a species. */
	inline constexpr int32 AtomsOf(EGasSpecies Species, EElement Element)
	{
		switch (Species)
		{
		case EGasSpecies::H2:  return Element == EElement::H ? 2 : 0;
		case EGasSpecies::He:  return Element == EElement::He ? 1 : 0;
		case EGasSpecies::CH4: return Element == EElement::C ? 1 : (Element == EElement::H ? 4 : 0);
		case EGasSpecies::NH3: return Element == EElement::N ? 1 : (Element == EElement::H ? 3 : 0);
		case EGasSpecies::H2O: return Element == EElement::O ? 1 : (Element == EElement::H ? 2 : 0);
		case EGasSpecies::O2:  return Element == EElement::O ? 2 : 0;
		case EGasSpecies::CO2: return Element == EElement::C ? 1 : (Element == EElement::O ? 2 : 0);
		default:               return 0;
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
