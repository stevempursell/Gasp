// What a placed piece says when the player aims at it (backlog F18). See GaspPieceInfo.h.

#include "Play/Build/GaspPieceInfo.h"

#include "Play/Build/GaspBuildPiece.h"
#include "Play/Build/GaspBuildPieces.h"
#include "Play/Build/GaspRigBuildComponent.h"
#include "Sim/GaspAltitudeHold.h"
#include "Sim/GaspFluidTuning.h"
#include "Sim/GaspFluids.h"
#include "Sim/GaspGas.h"
#include "Sim/GaspHeat.h"
#include "Sim/GaspRigSim.h"

namespace GaspPieceInfoImpl
{
	using namespace Gasp::Sim;

	/** Below this a volume counts as empty, Pa. */
	constexpr double PieceInfoEmptyPascals = 100.0;
	/** A gas this much of the mix is named alone. */
	constexpr double PieceInfoPureFraction = 0.9;
	/** Condensed matter below this isn't mentioned, kg. */
	constexpr double PieceInfoCondensedKg = 0.05;
	/** A valve's sides must differ by this share of the higher pressure for gas to be said to move through it. */
	constexpr double PieceInfoValveDifference = 0.01;
	/** Within this share of its top pressure a scoop has filled its line and takes in no more. */
	constexpr double PieceInfoScoopFull = 0.999;

	/** A machine or valve at the end of a pipe run, and the port of it the run reaches. */
	struct FPieceInfoEnd
	{
		const FGaspPlacedPiece* Placed = nullptr;
		int32 Port = INDEX_NONE;
	};

	const FGaspPieceDef* DefOf(const FGaspPlacedPiece& Placed)
	{
		return GaspBuild::FindPiece(Placed.Placement.PieceId);
	}

	EGaspPieceKind KindOf(const FGaspPlacedPiece& Placed)
	{
		const FGaspPieceDef* Def = DefOf(Placed);
		return Def ? Def->Kind : EGaspPieceKind::Frame;
	}

	/** The machines and valves a run of pipe reaches from a piece, through its ports (or one port), passing through
	 *  pipes. The piece itself is never an end. */
	TArray<FPieceInfoEnd> RunEnds(const UGaspRigBuildComponent& Build, const FGaspPlacedPiece& Start, int32 OnlyPort = INDEX_NONE)
	{
		TArray<FPieceInfoEnd> Ends;
		TSet<int32> Seen = { Start.Handle };
		TArray<TPair<const FGaspPlacedPiece*, int32>> Queue; // a piece, and the one port to leave by (or all)
		Queue.Emplace(&Start, OnlyPort);
		while (Queue.Num())
		{
			const TPair<const FGaspPlacedPiece*, int32> Item = Queue.Pop(EAllowShrinking::No);
			const FGaspPlacedPiece& From = *Item.Key;
			for (int32 Port = 0; Port < From.PortLinks.Num(); ++Port)
			{
				if ((Item.Value != INDEX_NONE && Port != Item.Value) || From.PortLinks[Port] == 0 || Seen.Contains(From.PortLinks[Port]))
				{
					continue;
				}
				const FGaspPlacedPiece* Next = Build.FindPlacedByHandle(From.PortLinks[Port]);
				if (!Next)
				{
					continue;
				}
				Seen.Add(Next->Handle);
				if (KindOf(*Next) == EGaspPieceKind::Pipe)
				{
					Queue.Emplace(Next, INDEX_NONE);
					continue;
				}
				FPieceInfoEnd& End = Ends.AddDefaulted_GetRef();
				End.Placed = Next;
				End.Port = Next->PortLinks.IndexOfByKey(From.Handle);
			}
		}
		return Ends;
	}

	FString CountWord(int32 Count)
	{
		static const TCHAR* Words[] = { TEXT("no"), TEXT("one"), TEXT("two"), TEXT("three"), TEXT("four"), TEXT("five"), TEXT("six"), TEXT("seven"), TEXT("eight"), TEXT("nine") };
		return Count >= 0 && Count < (int32)UE_ARRAY_COUNT(Words) ? FString(Words[Count]) : FString::FromInt(Count);
	}

	/** "the tank", "the two scoops". */
	FString GroupName(const FString& Name, int32 Count)
	{
		return Count == 1 ? FString::Printf(TEXT("the %s"), *Name) : FString::Printf(TEXT("the %s %ss"), *CountWord(Count), *Name);
	}

	/** Names a set of pieces by kind: "the tank", "the two tanks", "the scoop and others" (more than one kind). */
	FString NameList(TArrayView<const FPieceInfoEnd* const> Ends)
	{
		TArray<TPair<FString, int32>> Groups;
		for (const FPieceInfoEnd* End : Ends)
		{
			const FGaspPieceDef* Def = DefOf(*End->Placed);
			// F19: the methane separator is "the separator" at a run's end: the run already says it carries methane.
			const FString Name = !Def ? FString(TEXT("machine")) : Def->Kind == EGaspPieceKind::Separator ? FString(TEXT("separator")) : Def->Label.ToLower();
			TPair<FString, int32>* Group = Groups.FindByPredicate([&Name](const TPair<FString, int32>& G) { return G.Key == Name; });
			if (Group)
			{
				++Group->Value;
			}
			else
			{
				Groups.Emplace(Name, 1);
			}
		}
		if (Groups.IsEmpty())
		{
			return FString();
		}
		const FString First = GroupName(Groups[0].Key, Groups[0].Value);
		if (Groups.Num() == 1)
		{
			return First;
		}
		// More than one kind: the first, and the rest as "others" (a pipe's sentence names both ends, so it stays short).
	return First + TEXT(" and others");
	}

	/** What gas a volume holds, as said aloud: "hydrogen at 9.8 bar", "mostly hydrogen with some helium at 9.8 bar". */
	FString GasWords(const FFluidVolume& Volume, bool bWithCondensed)
	{
		const FGasComposition Mix = Volume.GetGasComposition();
		int32 Top = INDEX_NONE, Second = INDEX_NONE;
		for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
		{
			if (Mix.MoleFraction[Index] <= 0.0)
			{
				continue;
			}
			if (Top == INDEX_NONE || Mix.MoleFraction[Index] > Mix.MoleFraction[Top])
			{
				Second = Top;
				Top = Index;
			}
			else if (Second == INDEX_NONE || Mix.MoleFraction[Index] > Mix.MoleFraction[Second])
			{
				Second = Index;
			}
		}
		FString Words;
		if (Top != INDEX_NONE && Volume.GetPressure() >= PieceInfoEmptyPascals)
		{
			Words = Mix.MoleFraction[Top] >= PieceInfoPureFraction || Second == INDEX_NONE
				? GaspPieceInfo::GasName(Top)
				: FString::Printf(TEXT("%s and some %s"), *GaspPieceInfo::GasName(Top), *GaspPieceInfo::GasName(Second));
			Words += TEXT(" at ") + GaspPieceInfo::FormatBar(Volume.GetPressure());
		}
		if (bWithCondensed)
		{
			int32 Most = INDEX_NONE;
			double MostKg = 0.0;
			for (int32 Index = 0; Index < GasSpeciesCount; ++Index)
			{
				const double Kg = Volume.GetCondensedMoles((EGasSpecies)Index) * MolarMassOf((EGasSpecies)Index);
				if (Kg > MostKg)
				{
					MostKg = Kg;
					Most = Index;
				}
			}
			if (Most != INDEX_NONE && MostKg >= PieceInfoCondensedKg)
			{
				const FString Condensed = FString::Printf(TEXT("%.1f kg of %s condensed"), MostKg, *GaspPieceInfo::GasName(Most));
				Words = Words.IsEmpty() ? Condensed : Words + TEXT(", with ") + Condensed;
			}
		}
		return Words;
	}

	const FFluidVolume* VolumeOf(const FFluidSystem& Fluids, int32 FluidPiece)
	{
		return FluidPiece ? Fluids.GetNetwork(Fluids.GetNetworkOf(FluidPiece)) : nullptr;
	}

	double PressureOf(const FFluidSystem& Fluids, int32 FluidPiece)
	{
		const FFluidVolume* Volume = VolumeOf(Fluids, FluidPiece);
		return Volume ? Volume->GetPressure() : 0.0;
	}

	// --- Sentences, from their words (LongestSentences feeds them its longest words) ----------------------------------

	FString ValveSentence(const FString& SideA, const FString& SideB, bool bOpen, bool bFlowsAToB, bool bFlowsBToA)
	{
		const TCHAR* Then = bOpen ? TEXT("Close it.") : TEXT("Open it.");
		const TCHAR* State = bOpen ? TEXT("open") : TEXT("closed");
		if (bOpen && (bFlowsAToB || bFlowsBToA) && !SideA.IsEmpty() && !SideB.IsEmpty())
		{
			return FString::Printf(TEXT("This valve is open, letting gas from %s to %s. %s"), bFlowsAToB ? *SideA : *SideB, bFlowsAToB ? *SideB : *SideA, Then);
		}
		if (!SideA.IsEmpty() && !SideB.IsEmpty())
		{
			return FString::Printf(TEXT("This valve between %s and %s is %s. %s"), *SideA, *SideB, State, Then);
		}
		if (!SideA.IsEmpty() || !SideB.IsEmpty())
		{
			return FString::Printf(TEXT("This valve next to %s is %s. %s"), SideA.IsEmpty() ? *SideB : *SideA, State, Then);
		}
		return FString::Printf(TEXT("This valve is %s. %s"), State, Then);
	}

	FString RunTogetherSentence(const TCHAR* Name, int32 Count, bool bRunning)
	{
		if (Count <= 1)
		{
			return FString::Printf(TEXT("The %s is %s. %s"), Name, bRunning ? TEXT("running") : TEXT("stopped"), bRunning ? TEXT("Stop it.") : TEXT("Start it."));
		}
		return FString::Printf(TEXT("The rig’s %s %ss run together, and they’re %s. %s"), *CountWord(Count), Name,
			bRunning ? TEXT("running") : TEXT("stopped"), bRunning ? TEXT("Stop them all.") : TEXT("Start them all."));
	}

	FString HelmMachineSentence(const TCHAR* Name, double Throttle, bool bByHold)
	{
		const FString Percent = FString::Printf(TEXT("%d%%"), (int32)FMath::RoundToInt(100.0 * FMath::Clamp(Throttle, 0.0, 1.0)));
		const bool bBurner = FCString::Strcmp(Name, TEXT("burner")) == 0;
		if (bBurner && Throttle <= 0.0)
		{
			return bByHold ? TEXT("The burner is off, and the altitude hold at the helm lights it when it needs to.") : TEXT("The burner is off. You light it from the helm.");
		}
		const FString Setting = bBurner ? TEXT("burning at ") + Percent : TEXT("at ") + Percent;
		return bByHold ? FString::Printf(TEXT("The %s is %s, set by the altitude hold at the helm."), Name, *Setting)
			: FString::Printf(TEXT("The %s is %s. You set it from the helm."), Name, *Setting);
	}

	/** F19: the separator runs and stops with the scoops (the simulation runs every scoop at once). */
	FString SeparatorSentence(int32 ScoopCount, bool bRunning)
	{
		if (ScoopCount <= 1)
		{
			return RunTogetherSentence(TEXT("methane separator"), 1, bRunning);
		}
		return FString::Printf(TEXT("The methane separator runs together with the rig’s scoops, and they’re %s. %s"),
			bRunning ? TEXT("running") : TEXT("stopped"), bRunning ? TEXT("Stop them all.") : TEXT("Start them all."));
	}

	/** F19: the engine's setting and the way it pushes. */
	FString EngineSentence(double Throttle, double Heading)
	{
		if (Throttle <= 0.0)
		{
			return TEXT("The engine is off. You run it from the helm.");
		}
		const int32 Degrees = (int32)FMath::RoundToInt(FMath::Abs(FMath::UnwindDegrees(Heading)));
		const FString Way = Degrees == 0 ? FString(TEXT("straight ahead")) : Degrees == 180 ? FString(TEXT("straight astern"))
			: FString::Printf(TEXT("%d° to %s"), Degrees, Heading > 0.0 ? TEXT("starboard") : TEXT("port"));
		return FString::Printf(TEXT("The engine is at %d%%, pushing %s. You set it from the helm."), (int32)FMath::RoundToInt(100.0 * FMath::Clamp(Throttle, 0.0, 1.0)), *Way);
	}

	FString TankSentence(const FString& Gas)
	{
		return Gas.IsEmpty() ? FString(TEXT("This tank is empty.")) : FString::Printf(TEXT("This tank holds %s."), *Gas);
	}

	FString PipeSentence(const FString& Gas, const FString& From, const FString& To)
	{
		if (Gas.IsEmpty())
		{
			return TEXT("This pipe is empty.");
		}
		if (!From.IsEmpty() && !To.IsEmpty())
		{
			return FString::Printf(TEXT("This pipe carries %s from %s to %s."), *Gas, *From, *To);
		}
		if (!From.IsEmpty())
		{
			return FString::Printf(TEXT("This pipe carries %s from %s, filling the line."), *Gas, *From);
		}
		if (!To.IsEmpty())
		{
			return FString::Printf(TEXT("This pipe carries %s to %s."), *Gas, *To);
		}
		return FString::Printf(TEXT("This pipe holds %s. Nothing is moving through it."), *Gas);
	}

	FGaspPieceInfo DescribeValve(const UGaspRigBuildComponent& Build, const FGaspPlacedPiece& Placed)
	{
		const FFluidSystem& Fluids = Build.GetFluids();
		const TArray<FPieceInfoEnd> EndsA = RunEnds(Build, Placed, 0);
		const TArray<FPieceInfoEnd> EndsB = RunEnds(Build, Placed, 1);
		TArray<const FPieceInfoEnd*> A, B;
		for (const FPieceInfoEnd& End : EndsA) { A.Add(&End); }
		for (const FPieceInfoEnd& End : EndsB) { B.Add(&End); }
		bool bAToB = false, bBToA = false;
		const FFluidValve* Valve = Fluids.GetValve(Placed.ValveId);
		if (Placed.bValveOpen && Valve && !Valve->bJoined && Placed.PortFluidPieces.Num() >= 2)
		{
			const double PA = PressureOf(Fluids, Placed.PortFluidPieces[0]);
			const double PB = PressureOf(Fluids, Placed.PortFluidPieces[1]);
			const double Threshold = PieceInfoValveDifference * FMath::Max(PA, PB);
			bAToB = PA - PB > Threshold;
			bBToA = PB - PA > Threshold;
		}
		FGaspPieceInfo Info;
		Info.Sentence = ValveSentence(NameList(A), NameList(B), Placed.bValveOpen, bAToB, bBToA);
		Info.Use = EGaspPieceUse::ToggleValve;
		return Info;
	}

	FGaspPieceInfo DescribePipe(const UGaspRigBuildComponent& Build, const FGaspPlacedPiece& Placed)
	{
		const FRigSim& Sim = Build.GetSim();
		const FFluidSystem& Fluids = Build.GetFluids();
		const FFluidVolume* Volume = Placed.PortFluidPieces.Num() ? VolumeOf(Fluids, Placed.PortFluidPieces[0]) : nullptr;
		const double Pressure = Volume ? Volume->GetPressure() : 0.0;

		// Where the gas comes from and where it goes, at the ends of the run.
		const TArray<FPieceInfoEnd> Ends = RunEnds(Build, Placed);
		TArray<const FPieceInfoEnd*> Sources, Sinks, Stores;
		for (const FPieceInfoEnd& End : Ends)
		{
			switch (KindOf(*End.Placed))
			{
			case EGaspPieceKind::Scoop:
			case EGaspPieceKind::Separator:   // F19: runs with the scoops
				if (Sim.AreScoopsRunning() && Pressure < PieceInfoScoopFull * FluidTuning::DefaultScoopMaxPressure)
				{
					Sources.Add(&End);
				}
				break;
			case EGaspPieceKind::Condenser:
				if (Sim.AreCondensersRunning())
				{
					Sinks.Add(&End);
				}
				break;
			case EGaspPieceKind::Burner:
				if (Sim.GetHeat().GetBurnerThrottle() > 0.0)
				{
					Sinks.Add(&End);
				}
				break;
			case EGaspPieceKind::Engine:   // F19
				if (Sim.GetEngine().GetThrottle() > 0.0)
				{
					Sinks.Add(&End);
				}
				break;
			case EGaspPieceKind::Tank:
				Stores.Add(&End);
				break;
			case EGaspPieceKind::Valve:
			{
				const FFluidValve* Valve = Fluids.GetValve(End.Placed->ValveId);
				if (End.Placed->bValveOpen && Valve && !Valve->bJoined && End.Placed->PortFluidPieces.Num() >= 2 && (End.Port == 0 || End.Port == 1))
				{
					const double Here = PressureOf(Fluids, End.Placed->PortFluidPieces[End.Port]);
					const double There = PressureOf(Fluids, End.Placed->PortFluidPieces[1 - End.Port]);
					const double Threshold = PieceInfoValveDifference * FMath::Max(Here, There);
					if (There - Here > Threshold)
					{
						Sources.Add(&End);
					}
					else if (Here - There > Threshold)
					{
						Sinks.Add(&End);
					}
				}
				break;
			}
			default:
				break;
			}
		}
		FString From = NameList(Sources), To = NameList(Sinks);
		// Tanks on the run take up what nothing draws, or give what is drawn.
		if (!From.IsEmpty() && To.IsEmpty())
		{
			To = NameList(Stores);
		}
		else if (From.IsEmpty() && !To.IsEmpty())
		{
			From = NameList(Stores);
		}
		FGaspPieceInfo Info;
		Info.Sentence = PipeSentence(Volume ? GasWords(*Volume, false) : FString(), From, To);
		return Info;
	}
}

FString GaspPieceInfo::GasName(int32 SpeciesIndex)
{
	static const TCHAR* Names[] = { TEXT("hydrogen"), TEXT("helium"), TEXT("methane"), TEXT("ammonia"), TEXT("water"), TEXT("oxygen"), TEXT("carbon dioxide") };
	static_assert(UE_ARRAY_COUNT(Names) == Gasp::Sim::GasSpeciesCount, "a name for every gas");
	return SpeciesIndex >= 0 && SpeciesIndex < (int32)UE_ARRAY_COUNT(Names) ? FString(Names[SpeciesIndex]) : FString(TEXT("gas"));
}

FString GaspPieceInfo::FormatBar(double Pascals)
{
	const double Bar = FMath::Max(0.0, Pascals) / 1.0e5;
	if (Bar < 1.0)
	{
		return FString::Printf(TEXT("%.2f bar"), Bar);
	}
	if (Bar < 100.0)
	{
		return FString::Printf(TEXT("%.1f bar"), Bar);
	}
	return FString::Printf(TEXT("%.0f bar"), Bar);
}

FGaspPieceInfo GaspPieceInfo::Describe(const UGaspRigBuildComponent& Build, const AGaspBuildPiece* Piece)
{
	using namespace GaspPieceInfoImpl;
	const FGaspPlacedPiece* Placed = Piece ? Build.FindPlaced(Piece) : nullptr;
	const FGaspPieceDef* Def = Placed ? DefOf(*Placed) : nullptr;
	if (!Placed || !Def)
	{
		return FGaspPieceInfo();
	}
	const Gasp::Sim::FRigSim& Sim = Build.GetSim();
	const Gasp::Sim::FAltitudeHold& Hold = Sim.GetAltitudeHold();
	FGaspPieceInfo Info;
	switch (Def->Kind)
	{
	case EGaspPieceKind::Frame:
		break;
	case EGaspPieceKind::Pipe:
		Info = DescribePipe(Build, *Placed);
		break;
	case EGaspPieceKind::Valve:
		Info = DescribeValve(Build, *Placed);
		break;
	case EGaspPieceKind::Tank:
	{
		const Gasp::Sim::FFluidVolume* Volume = Placed->PortFluidPieces.Num() ? VolumeOf(Build.GetFluids(), Placed->PortFluidPieces[0]) : nullptr;
		Info.Sentence = TankSentence(Volume ? GasWords(*Volume, true) : FString());
		break;
	}
	case EGaspPieceKind::Scoop:
		Info.Sentence = RunTogetherSentence(TEXT("scoop"), Sim.GetScoopCount(), Sim.AreScoopsRunning());
		Info.Use = EGaspPieceUse::ToggleScoops;
		break;
	case EGaspPieceKind::Condenser:
		Info.Sentence = RunTogetherSentence(TEXT("condenser"), Sim.GetCondenserCount(), Sim.AreCondensersRunning());
		Info.Use = EGaspPieceUse::ToggleCondensers;
		break;
	case EGaspPieceKind::Reactor:
		Info.Sentence = HelmMachineSentence(TEXT("reactor"), Sim.GetHeat().GetReactorThrottle(), Hold.IsEngaged() && !Hold.IsHeld(Gasp::Sim::EHoldControl::Reactor));
		break;
	case EGaspPieceKind::Burner:
		Info.Sentence = HelmMachineSentence(TEXT("burner"), Sim.GetHeat().GetBurnerThrottle(), Hold.IsEngaged() && !Hold.IsHeld(Gasp::Sim::EHoldControl::Burner));
		break;
	case EGaspPieceKind::Separator:
		Info.Sentence = GaspPieceInfoImpl::SeparatorSentence(Sim.GetScoopCount(), Sim.AreScoopsRunning());
		Info.Use = EGaspPieceUse::ToggleScoops;
		break;
	case EGaspPieceKind::Engine:
		Info.Sentence = GaspPieceInfoImpl::EngineSentence(Sim.GetEngine().GetThrottle(), Sim.GetEngine().GetHeading());
		break;
	default:
		// A piece added since F18 that has no sentence of its own yet: at least say what it is.
		Info.Sentence = FString::Printf(TEXT("This is the %s."), *Def->Label.ToLower());
		break;
	}
	return Info;
}

bool GaspPieceInfo::Use(UGaspRigBuildComponent& Build, AGaspBuildPiece* Piece)
{
	const FGaspPieceInfo Info = Describe(Build, Piece);
	Gasp::Sim::FRigSim& Sim = Build.GetSim();
	switch (Info.Use)
	{
	case EGaspPieceUse::ToggleValve:
		return Build.SetValveOpen(Piece, !Build.IsValveOpen(Piece));
	case EGaspPieceUse::ToggleScoops:
		Sim.SetScoopsRunning(!Sim.AreScoopsRunning());
		return true;
	case EGaspPieceUse::ToggleCondensers:
		Sim.SetCondensersRunning(!Sim.AreCondensersRunning());
		return true;
	default:
		return false;
	}
}

TArray<FString> GaspPieceInfo::LongestSentences()
{
	using namespace GaspPieceInfoImpl;
	// The longest name a run's end can have, and the longest gas description.
	FString LongName;
	for (const FGaspPieceDef& Def : GaspBuild::GetPieces())
	{
		// Only machines and valves end a run.
		if (Def.Kind == EGaspPieceKind::Pipe || Def.Kind == EGaspPieceKind::Frame || Def.Kind == EGaspPieceKind::Reactor)
		{
			continue;
		}
		for (const int32 Count : { 1, 3, 7, 12 })
		{
			const FString Name = GroupName((Def.Kind == EGaspPieceKind::Separator ? FString(TEXT("separator")) : Def.Label.ToLower()), Count);
			if (Name.Len() > LongName.Len())
			{
				LongName = Name;
			}
		}
	}
	const FString LongList = LongName + TEXT(" and others");
	FString LongGas;
	// F19: carbon dioxide is only ever the engines' exhaust, vented at once: no pipe or tank holds it.
	const int32 Exhaust = static_cast<int32>(Gasp::Sim::EGasSpecies::CO2);
	for (int32 Top = 0; Top < Gasp::Sim::GasSpeciesCount; ++Top)
	{
		if (Top == Exhaust) { continue; }
		for (int32 Second = 0; Second < Gasp::Sim::GasSpeciesCount; ++Second)
		{
			if (Top == Second || Second == Exhaust)
			{
				continue;
			}
			const FString Gas = FString::Printf(TEXT("%s and some %s at 99.9 bar"), *GasName(Top), *GasName(Second));
			if (Gas.Len() > LongGas.Len())
			{
				LongGas = Gas;
			}
		}
	}
	FString LongCondensed;
	for (int32 Species = 0; Species < Gasp::Sim::GasSpeciesCount; ++Species)
	{
		const FString Condensed = FString::Printf(TEXT(", with 999.9 kg of %s condensed"), *GasName(Species));
		if (Condensed.Len() > LongCondensed.Len())
		{
			LongCondensed = Condensed;
		}
	}
	TArray<FString> All;
	for (const bool bOpen : { false, true })
	{
		All.Add(ValveSentence(LongList, LongList, bOpen, false, false));
		All.Add(ValveSentence(LongList, FString(), bOpen, false, false));
		All.Add(ValveSentence(FString(), FString(), bOpen, false, false));
	}
	All.Add(ValveSentence(LongList, LongList, true, true, false));
	for (const TCHAR* Name : { TEXT("scoop"), TEXT("condenser") })
	{
		for (const int32 Count : { 1, 7, 12 })
		{
			All.Add(RunTogetherSentence(Name, Count, true));
			All.Add(RunTogetherSentence(Name, Count, false));
		}
	}
	for (const TCHAR* Name : { TEXT("reactor"), TEXT("burner") })
	{
		for (const double Throttle : { 0.0, 1.0 })
		{
			All.Add(HelmMachineSentence(Name, Throttle, true));
			All.Add(HelmMachineSentence(Name, Throttle, false));
		}
	}
	for (const bool bRunning : { false, true })
	{
		All.Add(SeparatorSentence(1, bRunning));
		All.Add(SeparatorSentence(12, bRunning));
	}
	All.Add(EngineSentence(0.0, 0.0));
	All.Add(EngineSentence(1.0, 0.0));
	All.Add(EngineSentence(1.0, 180.0));
	All.Add(EngineSentence(1.0, -179.0));
	All.Add(EngineSentence(1.0, 135.0));
	All.Add(TankSentence(LongGas + LongCondensed));
	All.Add(TankSentence(FString()));
	All.Add(PipeSentence(LongGas, LongList, LongList));
	All.Add(PipeSentence(LongGas, LongList, FString()));
	All.Add(PipeSentence(LongGas, FString(), LongList));
	All.Add(PipeSentence(LongGas, FString(), FString()));
	All.Add(PipeSentence(FString(), FString(), FString()));
	return All;
}
