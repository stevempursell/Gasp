// Fluid volumes (backlog F3). See GaspFluids.h for the model and GaspFluidTuning.h for every tunable number.

#include "Sim/GaspFluids.h"

#include "Sim/GaspAtmosphere.h"
#include "Sim/GaspFluidTuning.h"

namespace Gasp::Sim
{

	namespace
	{
		constexpr int32 FluidSpeciesIndex(EGasSpecies Species) { return static_cast<int32>(Species); }
		constexpr EGasSpecies FluidSpeciesAt(int32 Index) { return static_cast<EGasSpecies>(Index); }

		/** Room one mole of a condensed species takes, m^3/mol. */
		double FluidCondensedMolarVolume(int32 Index)
		{
			return FluidTuning::CondensedDensity[Index] > 0.0 ? MolarMassOf(FluidSpeciesAt(Index)) / FluidTuning::CondensedDensity[Index] : 0.0;
		}
	}

	// --- FFluidContents -----------------------------------------------------------------------------------------------

	double FFluidContents::GetMoles(EGasSpecies Species) const
	{
		return GasMoles[FluidSpeciesIndex(Species)] + CondensedMoles[FluidSpeciesIndex(Species)];
	}

	double FFluidContents::GetTotalMoles() const
	{
		double Total = 0.0;
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
		{
			Total += GasMoles[Index] + CondensedMoles[Index];
		}
		return Total;
	}

	double FFluidContents::GetSpeciesMass(EGasSpecies Species) const
	{
		return GetMoles(Species) * MolarMassOf(Species);
	}

	double FFluidContents::GetMass() const
	{
		double Total = 0.0;
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
		{
			Total += GetSpeciesMass(FluidSpeciesAt(Index));
		}
		return Total;
	}

	double FFluidContents::GetElementMoles(EElement Element) const
	{
		double Total = 0.0;
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
		{
			Total += GetMoles(FluidSpeciesAt(Index)) * AtomsOf(FluidSpeciesAt(Index), Element);
		}
		return Total;
	}

	void FFluidContents::Add(const FFluidContents& Other)
	{
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
		{
			GasMoles[Index] += Other.GasMoles[Index];
			CondensedMoles[Index] += Other.CondensedMoles[Index];
		}
		InternalEnergy += Other.InternalEnergy;
	}

	FFluidContents FFluidContents::TakeFraction(double Fraction)
	{
		Fraction = FMath::Clamp(Fraction, 0.0, 1.0);
		FFluidContents Taken;
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
		{
			Taken.GasMoles[Index] = GasMoles[Index] * Fraction;
			Taken.CondensedMoles[Index] = CondensedMoles[Index] * Fraction;
			GasMoles[Index] -= Taken.GasMoles[Index];
			CondensedMoles[Index] -= Taken.CondensedMoles[Index];
		}
		Taken.InternalEnergy = InternalEnergy * Fraction;
		InternalEnergy -= Taken.InternalEnergy;
		return Taken;
	}

	// --- FFluidVolume: physics helpers ----------------------------------------------------------------------------------

	double FFluidVolume::GasEnergyOffset(EGasSpecies Species)
	{
		const int32 Index = FluidSpeciesIndex(Species);
		if (!FluidTuning::CanCondense(Species))
		{
			return 0.0;
		}
		// Energy of evaporation at temperature T: (Cv T + Offset) - Cc T. At the anchor temperature it must equal the
		// latent heat (an enthalpy) less the flow work of the vapour, R T.
		const double Anchor = FluidTuning::LatentHeatReferenceTemperature[Index];
		return FluidTuning::LatentHeat[Index] - GasConstant * Anchor
			+ (FluidTuning::CondensedHeatCapacity[Index] - FluidTuning::GasHeatCapacity[Index]) * Anchor;
	}

	double FFluidVolume::GasMolarEnergy(EGasSpecies Species, double Kelvin)
	{
		return FluidTuning::GasHeatCapacity[FluidSpeciesIndex(Species)] * Kelvin + GasEnergyOffset(Species);
	}

	double FFluidVolume::CondensedMolarEnergy(EGasSpecies Species, double Kelvin)
	{
		return FluidTuning::CondensedHeatCapacity[FluidSpeciesIndex(Species)] * Kelvin;
	}

	double FFluidVolume::SaturationPressure(EGasSpecies Species, double Kelvin)
	{
		return FAtmosphereModel::SaturationVapourPressure(Species, Kelvin);
	}

	// --- FFluidVolume: state ----------------------------------------------------------------------------------------

	FFluidVolume::FFluidVolume(double InVolume, double InTemperature)
		: Volume(InVolume)
		, Temperature(InTemperature)
		, GasVolume(InVolume)
	{
	}

	bool FFluidVolume::IsEmpty() const
	{
		return Contents.GetTotalMoles() < FluidTuning::EmptyMoles;
	}

	double FFluidVolume::GetPressure() const
	{
		double GasTotal = 0.0;
		for (const double Moles : Contents.GasMoles) { GasTotal += Moles; }
		return GasVolume > 0.0 ? GasTotal * GasConstant * Temperature / GasVolume : 0.0;
	}

	double FFluidVolume::GetPartialPressure(EGasSpecies Species) const
	{
		return GasVolume > 0.0 ? GetGasMoles(Species) * GasConstant * Temperature / GasVolume : 0.0;
	}

	double FFluidVolume::GetGasMass() const
	{
		double Total = 0.0;
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
		{
			Total += Contents.GasMoles[Index] * MolarMassOf(FluidSpeciesAt(Index));
		}
		return Total;
	}

	double FFluidVolume::GetCondensedMass() const
	{
		double Total = 0.0;
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
		{
			Total += Contents.CondensedMoles[Index] * MolarMassOf(FluidSpeciesAt(Index));
		}
		return Total;
	}

	FGasComposition FFluidVolume::GetGasComposition() const
	{
		FGasComposition Result;
		double GasTotal = 0.0;
		for (const double Moles : Contents.GasMoles) { GasTotal += Moles; }
		if (GasTotal > 0.0)
		{
			for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
			{
				Result.MoleFraction[Index] = Contents.GasMoles[Index] / GasTotal;
			}
		}
		return Result;
	}

	// --- FFluidVolume: contents -----------------------------------------------------------------------------------

	void FFluidVolume::AddContents(const FFluidContents& Added)
	{
		Contents.Add(Added);
	}

	void FFluidVolume::AddGas(EGasSpecies Species, double Moles, double Kelvin)
	{
		Contents.GasMoles[FluidSpeciesIndex(Species)] += Moles;
		Contents.InternalEnergy += Moles * GasMolarEnergy(Species, Kelvin);
	}

	FFluidContents FFluidVolume::TakeFraction(double Fraction)
	{
		return Contents.TakeFraction(Fraction);
	}

	FFluidContents FFluidVolume::TakeGasFlow(double Moles)
	{
		FFluidContents Taken;
		double GasTotal = 0.0;
		for (const double Gas : Contents.GasMoles) { GasTotal += Gas; }
		if (GasTotal <= 0.0 || Moles <= 0.0)
		{
			return Taken;
		}
		const double Fraction = FMath::Min(Moles / GasTotal, 1.0);
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
		{
			const double Leaving = Contents.GasMoles[Index] * Fraction;
			Taken.GasMoles[Index] = Leaving;
			Contents.GasMoles[Index] -= Leaving;
			// Enthalpy: internal energy plus the flow work R T that pushes it out.
			Taken.InternalEnergy += Leaving * (GasMolarEnergy(FluidSpeciesAt(Index), Temperature) + GasConstant * Temperature);
		}
		Contents.InternalEnergy -= Taken.InternalEnergy;
		return Taken;
	}

	FFluidContents FFluidVolume::TakeSpeciesGasFlow(EGasSpecies Species, double Moles)
	{
		FFluidContents Taken;
		const int32 Index = FluidSpeciesIndex(Species);
		const double Leaving = FMath::Clamp(Moles, 0.0, Contents.GasMoles[Index]);
		if (Leaving <= 0.0)
		{
			return Taken;
		}
		Taken.GasMoles[Index] = Leaving;
		Contents.GasMoles[Index] -= Leaving;
		Taken.InternalEnergy = Leaving * (GasMolarEnergy(Species, Temperature) + GasConstant * Temperature);
		Contents.InternalEnergy -= Taken.InternalEnergy;
		return Taken;
	}

	// --- FFluidVolume: phase equilibrium --------------------------------------------------------------------------

	double FFluidVolume::PhaseSplitAt(double Kelvin, double OutGasMoles[GasSpeciesCount], double& OutGasVolume, bool& bOutOverfull) const
	{
		// Every condensable that is present starts out assumed saturated (some of it condensed). Saturated species
		// hold n = a V_gas moles of gas, with a = P_sat / (R T), and their condensed rest takes room:
		//   V_gas = V - sum (N - a V_gas) v   =>   V_gas = (V - sum N v) / (1 - sum a v).
		// Any species whose gas would then hold all of it is not saturated after all: it is all gas. Dropping it only
		// makes room, so the loop only ever drops species, and ends after at most one pass per condensable.
		bool bSaturated[GasSpeciesCount] = {};
		double Activity[GasSpeciesCount] = {};
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
		{
			const double Total = Contents.GasMoles[Index] + Contents.CondensedMoles[Index];
			OutGasMoles[Index] = Total;
			if (FluidTuning::CanCondense(FluidSpeciesAt(Index)) && Total > 0.0)
			{
				bSaturated[Index] = true;
				Activity[Index] = SaturationPressure(FluidSpeciesAt(Index), Kelvin) / (GasConstant * Kelvin);
			}
		}

		const double MinGasVolume = FluidTuning::MinGasVolumeFraction * Volume;
		OutGasVolume = Volume;
		bOutOverfull = false;
		for (int32 Pass = 0; Pass <= GasSpeciesCount; ++Pass)
		{
			double Numerator = Volume;
			double Denominator = 1.0;
			for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
			{
				if (bSaturated[Index])
				{
					const double MolarVolume = FluidCondensedMolarVolume(Index);
					Numerator -= (Contents.GasMoles[Index] + Contents.CondensedMoles[Index]) * MolarVolume;
					Denominator -= Activity[Index] * MolarVolume;
				}
			}
			OutGasVolume = Numerator / Denominator;
			bOutOverfull = OutGasVolume < MinGasVolume;
			if (bOutOverfull)
			{
				OutGasVolume = MinGasVolume;
			}

			bool bDropped = false;
			for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
			{
				if (bSaturated[Index] && Activity[Index] * OutGasVolume >= Contents.GasMoles[Index] + Contents.CondensedMoles[Index])
				{
					bSaturated[Index] = false;
					bDropped = true;
				}
			}
			if (!bDropped)
			{
				break;
			}
		}

		double Energy = 0.0;
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
		{
			const double Total = OutGasMoles[Index];
			if (bSaturated[Index])
			{
				OutGasMoles[Index] = Activity[Index] * OutGasVolume;
			}
			Energy += OutGasMoles[Index] * GasMolarEnergy(FluidSpeciesAt(Index), Kelvin)
				+ (Total - OutGasMoles[Index]) * CondensedMolarEnergy(FluidSpeciesAt(Index), Kelvin);
		}
		return Energy;
	}

	void FFluidVolume::ApplySplit(double Kelvin, const double InGasMoles[GasSpeciesCount], double InGasVolume, bool bInOverfull)
	{
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
		{
			const double Total = Contents.GasMoles[Index] + Contents.CondensedMoles[Index];
			Contents.GasMoles[Index] = InGasMoles[Index];
			Contents.CondensedMoles[Index] = Total - InGasMoles[Index];
		}
		Temperature = Kelvin;
		GasVolume = InGasVolume;
		bOverfull = bInOverfull;
	}

	void FFluidVolume::Equilibrate()
	{
		if (IsEmpty())
		{
			GasVolume = Volume;
			bOverfull = false;
			return;
		}

		double Totals[GasSpeciesCount];
		bool bHasCondensable = false;
		double HeatCapacity = 0.0;
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
		{
			Totals[Index] = Contents.GasMoles[Index] + Contents.CondensedMoles[Index];
			bHasCondensable |= FluidTuning::CanCondense(FluidSpeciesAt(Index)) && Totals[Index] > 0.0;
			HeatCapacity += Totals[Index] * FluidTuning::GasHeatCapacity[Index];
		}

		double GasMoles[GasSpeciesCount];
		double NewGasVolume = Volume;
		bool bNewOverfull = false;

		if (!bHasCondensable)
		{
			// All gas, no offsets: U = T * sum N Cv.
			const double Kelvin = FMath::Clamp(Contents.InternalEnergy / HeatCapacity, FluidTuning::MinTemperature, FluidTuning::MaxTemperature);
			PhaseSplitAt(Kelvin, GasMoles, NewGasVolume, bNewOverfull);
			ApplySplit(Kelvin, GasMoles, NewGasVolume, bNewOverfull);
			return;
		}

		// Solve U(T) = U for T. U(T) rises with T (heat capacity, plus evaporation absorbing latent heat), so the
		// root is bracketed by the solver's range. Newton's method from the last temperature, falling back to
		// bisection whenever a step would leave the bracket.
		const double Target = Contents.InternalEnergy;
		double Low = FluidTuning::MinTemperature;
		double High = FluidTuning::MaxTemperature;
		double Kelvin = FMath::Clamp(Temperature, Low, High);
		for (int32 Iteration = 0; Iteration < FluidTuning::MaxSolverIterations; ++Iteration)
		{
			const double Error = PhaseSplitAt(Kelvin, GasMoles, NewGasVolume, bNewOverfull) - Target;
			if (Error > 0.0) { High = Kelvin; } else { Low = Kelvin; }

			// dU/dT: sensible heat of both phases, plus the latent energy of the vapour that the warming adds
			// (d ln n_gas / dT = (L/R) / T^2 - 1/T for a saturated species, gas room held fixed).
			double Slope = 0.0;
			for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
			{
				const EGasSpecies Species = FluidSpeciesAt(Index);
				const double Condensed = Totals[Index] - GasMoles[Index];
				Slope += GasMoles[Index] * FluidTuning::GasHeatCapacity[Index] + Condensed * FluidTuning::CondensedHeatCapacity[Index];
				if (Condensed > 0.0)
				{
					const double LatentOverR = FluidTuning::LatentHeat[Index] / GasConstant;
					const double Evaporation = GasMolarEnergy(Species, Kelvin) - CondensedMolarEnergy(Species, Kelvin);
					Slope += Evaporation * GasMoles[Index] * (LatentOverR / (Kelvin * Kelvin) - 1.0 / Kelvin);
				}
			}

			double Next = Slope > 0.0 ? Kelvin - Error / Slope : 0.5 * (Low + High);
			if (!(Next > Low && Next < High))
			{
				Next = 0.5 * (Low + High);
			}
			const bool bConverged = FMath::Abs(Next - Kelvin) < FluidTuning::TemperatureTolerance;
			Kelvin = Next;
			if (bConverged)
			{
				break;
			}
		}

		// Settle the phases at the final temperature. The energy stays exactly as it was (conserved); the state
		// matches it to within the solver's temperature tolerance.
		PhaseSplitAt(Kelvin, GasMoles, NewGasVolume, bNewOverfull);
		ApplySplit(Kelvin, GasMoles, NewGasVolume, bNewOverfull);
	}

	double FFluidVolume::SetTemperature(double Kelvin)
	{
		Kelvin = FMath::Clamp(Kelvin, FluidTuning::MinTemperature, FluidTuning::MaxTemperature);
		if (IsEmpty())
		{
			Temperature = Kelvin;
			return 0.0;
		}
		double GasMoles[GasSpeciesCount];
		double NewGasVolume = Volume;
		bool bNewOverfull = false;
		const double NewEnergy = PhaseSplitAt(Kelvin, GasMoles, NewGasVolume, bNewOverfull);
		const double Removed = Contents.InternalEnergy - NewEnergy;
		Contents.InternalEnergy = NewEnergy;
		ApplySplit(Kelvin, GasMoles, NewGasVolume, bNewOverfull);
		return Removed;
	}

	void FFluidVolume::AddHeat(double Joules)
	{
		if (IsEmpty())
		{
			return;
		}
		Contents.InternalEnergy += Joules;
		Equilibrate();
	}

	// --- FFluidSystem ---------------------------------------------------------------------------------------------

	FFluidSystem::FFluidSystem() = default;

	FFluidPiece* FFluidSystem::FindPiece(int32 PieceId)
	{
		return Pieces.Find(PieceId);
	}

	const FFluidPiece* FFluidSystem::GetPiece(int32 PieceId) const
	{
		return Pieces.Find(PieceId);
	}

	FFluidValve* FFluidSystem::FindValve(int32 ValveId)
	{
		return Valves.FindByPredicate([ValveId](const FFluidValve& Valve) { return Valve.Id == ValveId; });
	}

	const FFluidValve* FFluidSystem::GetValve(int32 ValveId) const
	{
		return Valves.FindByPredicate([ValveId](const FFluidValve& Valve) { return Valve.Id == ValveId; });
	}

	FFluidVolume* FFluidSystem::FindNetwork(int32 NetworkId)
	{
		return Networks.Find(NetworkId);
	}

	const FFluidVolume* FFluidSystem::GetNetwork(int32 NetworkId) const
	{
		return Networks.Find(NetworkId);
	}

	int32 FFluidSystem::GetNetworkOf(int32 PieceId) const
	{
		const FFluidPiece* Piece = GetPiece(PieceId);
		return Piece ? Piece->Network : 0;
	}

	TArray<int32> FFluidSystem::GetNetworkIds() const
	{
		TArray<int32> Ids;
		Networks.GetKeys(Ids);
		Ids.Sort();
		return Ids;
	}

	TArray<int32> FFluidSystem::GetPiecesOf(int32 NetworkId) const
	{
		TArray<int32> Result;
		for (const TPair<int32, FFluidPiece>& Pair : Pieces)
		{
			if (Pair.Value.Network == NetworkId) { Result.Add(Pair.Key); }
		}
		return Result;
	}

	double FFluidSystem::GetNetworkMass(int32 NetworkId) const
	{
		const FFluidVolume* Network = GetNetwork(NetworkId);
		return Network ? Network->GetMass() : 0.0;
	}

	double FFluidSystem::GetPieceMass(int32 PieceId) const
	{
		const FFluidPiece* Piece = GetPiece(PieceId);
		const FFluidVolume* Network = Piece ? GetNetwork(Piece->Network) : nullptr;
		return Network && Network->GetVolume() > 0.0 ? Network->GetMass() * Piece->Volume / Network->GetVolume() : 0.0;
	}

	const FFluidContents* FFluidSystem::GetSink(FName Sink) const
	{
		return Sinks.Find(Sink);
	}

	FFluidContents FFluidSystem::GetTotalContents() const
	{
		FFluidContents Total;
		for (const int32 Id : GetNetworkIds())
		{
			Total.Add(Networks[Id].GetContents());
		}
		return Total;
	}

	int32 FFluidSystem::NewNetwork(double InVolume, double Kelvin)
	{
		const int32 Id = NextNetworkId++;
		Networks.Add(Id, FFluidVolume(InVolume, Kelvin));
		return Id;
	}

	int32 FFluidSystem::AddPiece(double InternalVolume, double Kelvin)
	{
		FFluidPiece Piece;
		Piece.Id = NextPieceId++;
		Piece.Volume = FMath::Max(InternalVolume, UE_DOUBLE_KINDA_SMALL_NUMBER);
		Piece.Network = NewNetwork(Piece.Volume, Kelvin);
		Pieces.Add(Piece.Id, Piece);
		return Piece.Id;
	}

	int32 FFluidSystem::AddPieceWithContents(double InternalVolume, const FFluidContents& Contents)
	{
		const int32 Id = AddPiece(InternalVolume);
		FFluidVolume& Network = Networks[FindPiece(Id)->Network];
		Network.AddContents(Contents);
		Network.Equilibrate();
		return Id;
	}

	int32 FFluidSystem::MergeNetworks(int32 NetworkA, int32 NetworkB)
	{
		if (NetworkA == NetworkB) { return NetworkA; }
		const FFluidVolume Absorbed = Networks.FindAndRemoveChecked(NetworkB);
		FFluidVolume& Survivor = Networks[NetworkA];
		// Start the solver from the fuller side's temperature (an empty side's is only a leftover).
		if (Survivor.IsEmpty() && !Absorbed.IsEmpty())
		{
			Survivor.SetTemperature(Absorbed.GetTemperature());
		}
		Survivor.AddContents(Absorbed.GetContents());
		Survivor.SetVolume(Survivor.GetVolume() + Absorbed.GetVolume());
		Survivor.Equilibrate();
		for (TPair<int32, FFluidPiece>& Pair : Pieces)
		{
			if (Pair.Value.Network == NetworkB) { Pair.Value.Network = NetworkA; }
		}
		return NetworkA;
	}

	void FFluidSystem::SplitIfDisconnected(int32 NetworkId)
	{
		if (!Networks.Contains(NetworkId)) { return; }

		const TArray<int32> Members = GetPiecesOf(NetworkId);
		if (Members.Num() <= 1) { return; }

		// Links inside this network: joints and joined valves, built once (linear in the number of links).
		TMap<int32, int32> PartOf;
		for (const int32 Member : Members) { PartOf.Add(Member, INDEX_NONE); }
		TMultiMap<int32, int32> Links;
		auto AddLink = [&PartOf, &Links](int32 A, int32 B)
		{
			if (PartOf.Contains(A) && PartOf.Contains(B)) { Links.Add(A, B); Links.Add(B, A); }
		};
		for (const FJoint& Joint : Joints) { AddLink(Joint.PieceA, Joint.PieceB); }
		for (const FFluidValve& Valve : Valves)
		{
			if (Valve.bJoined) { AddLink(Valve.PieceA, Valve.PieceB); }
		}

		// Connected parts, by breadth-first search.
		TArray<double> PartVolumes;
		TArray<int32> Queue;
		TArray<int32> Neighbours;
		for (const int32 Seed : Members)
		{
			if (PartOf[Seed] != INDEX_NONE) { continue; }
			const int32 Part = PartVolumes.Add(0.0);
			PartOf[Seed] = Part;
			Queue.Reset();
			Queue.Add(Seed);
			for (int32 Head = 0; Head < Queue.Num(); ++Head)
			{
				PartVolumes[Part] += Pieces[Queue[Head]].Volume;
				Neighbours.Reset();
				Links.MultiFind(Queue[Head], Neighbours, true);
				for (const int32 Next : Neighbours)
				{
					if (PartOf[Next] == INDEX_NONE)
					{
						PartOf[Next] = Part;
						Queue.Add(Next);
					}
				}
			}
		}
		if (PartVolumes.Num() <= 1) { return; }

		// Every part but the last leaves with its volume share; the last keeps the original network and whatever is
		// left, so nothing is lost to rounding. Taking each share of what remains keeps the shares exact.
		for (int32 Part = 0; Part < PartVolumes.Num() - 1; ++Part)
		{
			FFluidVolume& Original = Networks[NetworkId];
			const double Remaining = Original.GetVolume();
			const double Kelvin = Original.GetTemperature();
			const FFluidContents Share = Original.TakeFraction(PartVolumes[Part] / Remaining);
			Original.SetVolume(Remaining - PartVolumes[Part]);

			const int32 NewId = NewNetwork(PartVolumes[Part], Kelvin);
			FFluidVolume& Split = Networks[NewId];
			Split.AddContents(Share);
			Split.Equilibrate();
			for (const int32 Member : Members)
			{
				if (PartOf[Member] == Part) { Pieces[Member].Network = NewId; }
			}
		}
		Networks[NetworkId].Equilibrate();
	}

	bool FFluidSystem::Connect(int32 PieceA, int32 PieceB)
	{
		FFluidPiece* A = FindPiece(PieceA);
		FFluidPiece* B = FindPiece(PieceB);
		if (!A || !B || PieceA == PieceB) { return false; }
		for (const FJoint& Joint : Joints)
		{
			if ((Joint.PieceA == PieceA && Joint.PieceB == PieceB) || (Joint.PieceA == PieceB && Joint.PieceB == PieceA)) { return false; }
		}
		Joints.Add({ PieceA, PieceB });
		MergeNetworks(A->Network, B->Network);
		return true;
	}

	bool FFluidSystem::Disconnect(int32 PieceA, int32 PieceB)
	{
		const int32 Removed = Joints.RemoveAll([PieceA, PieceB](const FJoint& Joint)
		{
			return (Joint.PieceA == PieceA && Joint.PieceB == PieceB) || (Joint.PieceA == PieceB && Joint.PieceB == PieceA);
		});
		if (Removed == 0) { return false; }
		SplitIfDisconnected(GetNetworkOf(PieceA));
		return true;
	}

	FFluidContents FFluidSystem::RemovePiece(int32 PieceId)
	{
		FFluidContents Taken;
		const FFluidPiece* Found = GetPiece(PieceId);
		if (!Found) { return Taken; }
		const FFluidPiece Piece = *Found;

		FFluidVolume& Network = Networks[Piece.Network];
		const bool bLastPiece = GetPiecesOf(Piece.Network).Num() == 1;
		Taken = Network.TakeFraction(bLastPiece ? 1.0 : Piece.Volume / Network.GetVolume());

		Pieces.Remove(PieceId);
		Joints.RemoveAll([PieceId](const FJoint& Joint) { return Joint.PieceA == PieceId || Joint.PieceB == PieceId; });
		Valves.RemoveAll([PieceId](const FFluidValve& Valve) { return Valve.PieceA == PieceId || Valve.PieceB == PieceId; });
		Scoops.RemoveAll([PieceId](const FFluidScoop& Scoop) { return Scoop.Piece == PieceId; });

		if (bLastPiece)
		{
			// TakeFraction(1) leaves exact zeros; anything else would be orphaned, so move it too.
			Taken.Add(Network.GetContents());
			Networks.Remove(Piece.Network);
		}
		else
		{
			Network.SetVolume(Network.GetVolume() - Piece.Volume);
			Network.Equilibrate();
			SplitIfDisconnected(Piece.Network);
		}
		return Taken;
	}

	bool FFluidSystem::DeconstructPiece(int32 PieceId, FName Sink)
	{
		if (!GetPiece(PieceId)) { return false; }
		Sinks.FindOrAdd(Sink).Add(RemovePiece(PieceId));
		return true;
	}

	TOptional<FFluidContents> FFluidSystem::DetachPiece(int32 PieceId)
	{
		if (!GetPiece(PieceId)) { return {}; }
		return RemovePiece(PieceId);
	}

	bool FFluidSystem::VentNetwork(int32 NetworkId, FName Sink)
	{
		FFluidVolume* Network = FindNetwork(NetworkId);
		if (!Network) { return false; }
		Sinks.FindOrAdd(Sink).Add(Network->TakeFraction(1.0));
		Network->Equilibrate();
		return true;
	}

	int32 FFluidSystem::AddValve(int32 PieceA, int32 PieceB, double Conductance)
	{
		if (!GetPiece(PieceA) || !GetPiece(PieceB) || PieceA == PieceB) { return 0; }
		FFluidValve Valve;
		Valve.Id = NextValveId++;
		Valve.PieceA = PieceA;
		Valve.PieceB = PieceB;
		Valve.Conductance = FMath::Max(Conductance, 0.0);
		Valves.Add(Valve);
		return Valve.Id;
	}

	int32 FFluidSystem::AddValve(int32 PieceA, int32 PieceB)
	{
		return AddValve(PieceA, PieceB, FluidTuning::DefaultValveConductance);
	}

	bool FFluidSystem::SetValveOpen(int32 ValveId, bool bOpen)
	{
		FFluidValve* Valve = FindValve(ValveId);
		if (!Valve) { return false; }
		if (bOpen)
		{
			Valve->bOpen = true;
			return true;
		}
		const bool bWasJoined = Valve->bJoined;
		const int32 PieceA = Valve->PieceA;
		Valve->bOpen = false;
		Valve->bJoined = false;
		if (bWasJoined)
		{
			SplitIfDisconnected(GetNetworkOf(PieceA));
		}
		return true;
	}

	int32 FFluidSystem::AddScoop(int32 PieceId, double IntakeRate, double MaxPressure)
	{
		if (!GetPiece(PieceId)) { return 0; }
		FFluidScoop Scoop;
		Scoop.Id = NextScoopId++;
		Scoop.Piece = PieceId;
		Scoop.IntakeRate = FMath::Max(IntakeRate, 0.0);
		Scoop.MaxPressure = FMath::Max(MaxPressure, 0.0);
		Scoops.Add(Scoop);
		return Scoop.Id;
	}

	int32 FFluidSystem::AddScoop(int32 PieceId)
	{
		return AddScoop(PieceId, FluidTuning::DefaultScoopIntakeRate, FluidTuning::DefaultScoopMaxPressure);
	}

	bool FFluidSystem::SetScoopRunning(int32 ScoopId, bool bRunning)
	{
		FFluidScoop* Scoop = Scoops.FindByPredicate([ScoopId](const FFluidScoop& Each) { return Each.Id == ScoopId; });
		if (!Scoop) { return false; }
		Scoop->bRunning = bRunning;
		return true;
	}

	bool FFluidSystem::SetScoopKeepsOnly(int32 ScoopId, EGasSpecies Species)
	{
		FFluidScoop* Scoop = Scoops.FindByPredicate([ScoopId](const FFluidScoop& Each) { return Each.Id == ScoopId; });
		if (!Scoop) { return false; }
		Scoop->KeepSpecies = static_cast<int32>(Species);
		return true;
	}

	void FFluidSystem::SetRigAltitude(double GameAltitude)
	{
		RigAltitude = GameAltitude;
	}

	double FFluidSystem::SetNetworkTemperature(int32 NetworkId, double Kelvin)
	{
		FFluidVolume* Network = FindNetwork(NetworkId);
		return Network ? Network->SetTemperature(Kelvin) : 0.0;
	}

	bool FFluidSystem::AddNetworkHeat(int32 NetworkId, double Joules)
	{
		FFluidVolume* Network = FindNetwork(NetworkId);
		if (!Network) { return false; }
		Network->AddHeat(Joules);
		return true;
	}

	FFluidContents FFluidSystem::TakeGas(int32 PieceId, EGasSpecies Species, double Moles)
	{
		FFluidVolume* Network = FindNetwork(GetNetworkOf(PieceId));
		if (!Network) { return {}; }
		FFluidContents Taken = Network->TakeSpeciesGasFlow(Species, Moles);
		Network->Equilibrate();
		return Taken;
	}

	void FFluidSystem::AddToSink(FName Sink, const FFluidContents& Added)
	{
		Sinks.FindOrAdd(Sink).Add(Added);
	}

	bool FFluidSystem::AddToPiece(int32 PieceId, const FFluidContents& Added)
	{
		FFluidVolume* Network = FindNetwork(GetNetworkOf(PieceId));
		if (!Network) { return false; }
		Network->AddContents(Added);
		Network->Equilibrate();
		return true;
	}

	int32 FFluidSystem::Advance(double FrameSeconds)
	{
		// Same accumulator as FRigBuoyancy::Advance, so both models take the same steps for the same frames.
		constexpr double Tolerance = 1.0e-9;
		Accumulator += FMath::Max(FrameSeconds, 0.0);
		int32 Steps = 0;
		while (Accumulator + Tolerance >= FluidTuning::FixedStep && Steps < FluidTuning::MaxStepsPerFrame)
		{
			Step();
			Accumulator = FMath::Max(Accumulator - FluidTuning::FixedStep, 0.0);
			++Steps;
		}
		if (Accumulator + Tolerance >= FluidTuning::FixedStep)
		{
			Accumulator = FMath::Fmod(Accumulator, FluidTuning::FixedStep);
		}
		return Steps;
	}

	void FFluidSystem::Step()
	{
		++StepCount;
		const double Dt = FluidTuning::FixedStep;
		TArray<int32, TInlineAllocator<16>> Changed;

		// 1. Scoops: air at the rig's altitude, throttled to nothing over the top band of the maximum pressure.
		bool bAnyScoop = false;
		for (const FFluidScoop& Scoop : Scoops) { bAnyScoop |= Scoop.bRunning; }
		if (bAnyScoop)
		{
			const FAtmosphereSample Air = FAtmosphereModel::Get().Sample(RigAltitude * FluidTuning::GameToModelAltitudeScale);
			for (const FFluidScoop& Scoop : Scoops)
			{
				if (!Scoop.bRunning) { continue; }
				const int32 NetworkId = GetNetworkOf(Scoop.Piece);
				FFluidVolume& Network = Networks[NetworkId];
				const double Band = FMath::Max(FluidTuning::ScoopThrottleBand * Scoop.MaxPressure, UE_DOUBLE_KINDA_SMALL_NUMBER);
				const double Throttle = FMath::Clamp((Scoop.MaxPressure - Network.GetPressure()) / Band, 0.0, 1.0);
				if (Throttle <= 0.0) { continue; }

				const double Moles = Air.Pressure * Scoop.IntakeRate * Throttle * Dt / (GasConstant * Air.Temperature);
				FFluidContents Intake;
				for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
				{
					if (Scoop.KeepSpecies >= 0 && Scoop.KeepSpecies != Index) { continue; }   // F19: a separator keeps one
					const EGasSpecies Species = FluidSpeciesAt(Index);
					const double SpeciesMoles = Moles * Air.Composition[Species];
					Intake.GasMoles[Index] = SpeciesMoles;
					Intake.InternalEnergy += SpeciesMoles * FFluidVolume::GasMolarEnergy(Species, Air.Temperature);
				}
				if (!FluidTuning::bScoopAftercooled)
				{
					Intake.InternalEnergy += Intake.GetTotalMoles() * GasConstant * Air.Temperature;   // flow work of the incoming air
				}
				Network.AddContents(Intake);
				Scooped.Add(Intake);
				Changed.AddUnique(NetworkId);
			}
		}

		// 2. Valves: every flow is sized from the state at the start of the step, then applied. A linear valve
		// (flow = conductance x pressure difference) closes the gap exponentially; stepping the exponential exactly,
		// toward the transfer that would equalise the two sides if pressure responded as hard as it possibly can
		// (FlowStiffnessSafety), means a step never carries the pressures past each other.
		struct FTransfer { int32 From; int32 To; double Moles; };
		TArray<FTransfer, TInlineAllocator<16>> Transfers;
		for (FFluidValve& Valve : Valves)
		{
			if (!Valve.bOpen || Valve.bJoined) { continue; }
			const int32 NetworkA = GetNetworkOf(Valve.PieceA);
			const int32 NetworkB = GetNetworkOf(Valve.PieceB);
			if (NetworkA == NetworkB) { Valve.bJoined = true; continue; }
			const FFluidVolume& A = Networks[NetworkA];
			const FFluidVolume& B = Networks[NetworkB];
			const double Difference = A.GetPressure() - B.GetPressure();
			if (Difference == 0.0) { continue; }
			const bool bAToB = Difference > 0.0;
			const FFluidVolume& Upstream = bAToB ? A : B;
			const double HotterKelvin = FMath::Max(Upstream.GetTemperature(), (bAToB ? B : A).IsEmpty() ? 0.0 : (bAToB ? B : A).GetTemperature());
			const double Stiffness = FluidTuning::FlowStiffnessSafety * GasConstant * HotterKelvin
				* (1.0 / A.GetGasVolume() + 1.0 / B.GetGasVolume());   // Pa per mol moved
			const double Equalising = FMath::Abs(Difference) / Stiffness;
			const double Moles = Equalising * (1.0 - FMath::Exp(-Valve.Conductance * Stiffness * Dt));
			Transfers.Add({ bAToB ? NetworkA : NetworkB, bAToB ? NetworkB : NetworkA, Moles });
		}
		for (const FTransfer& Transfer : Transfers)
		{
			const FFluidContents Moved = Networks[Transfer.From].TakeGasFlow(Transfer.Moles);
			Networks[Transfer.To].AddContents(Moved);
			Changed.AddUnique(Transfer.From);
			Changed.AddUnique(Transfer.To);
		}

		// 3. Phase equilibrium for every volume that changed: condensing and flashing, with latent heat.
		for (const int32 NetworkId : Changed)
		{
			Networks[NetworkId].Equilibrate();
		}

		// 4. Open valves whose two sides have met join them into one network.
		for (FFluidValve& Valve : Valves)
		{
			if (!Valve.bOpen || Valve.bJoined) { continue; }
			const int32 NetworkA = GetNetworkOf(Valve.PieceA);
			const int32 NetworkB = GetNetworkOf(Valve.PieceB);
			if (NetworkA != NetworkB)
			{
				const double PressureA = Networks[NetworkA].GetPressure();
				const double PressureB = Networks[NetworkB].GetPressure();
				const double Tolerance = FMath::Max(FluidTuning::ValveJoinPressureTolerance,
					FluidTuning::ValveJoinRelativeTolerance * FMath::Max(PressureA, PressureB));
				if (FMath::Abs(PressureA - PressureB) > Tolerance) { continue; }
				MergeNetworks(NetworkA, NetworkB);
			}
			Valve.bJoined = true;
		}
	}
}
