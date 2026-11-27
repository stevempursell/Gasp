// What a placed piece says when the player aims at it (backlog F18): Steve found that switching reactors and valves
// didn't say what was being switched, and that pipes said nothing about what moves through them or where.
//
// Every piece with something to say names itself and its state in a full sentence, shown as the use prompt:
// - A valve: which machines it sits between (following the pipes on each side to the first machine or valve), which
//   way the gas would go when it is open (from the side at higher pressure), and whether it is open. Use turns it.
// - A scoop or a condenser: whether they are running. They run together (the simulation runs all of a kind at once),
//   and the sentence says so; Use starts or stops them all.
// - The reactor and the burner: their setting, and that they are set from the helm (the altitude hold runs them there).
// - A tank, or any pipe: what gas is in it, at what pressure, and anything condensed; a pipe also says which way the gas
//   moves, from what to what, by following the run to its ends: a running scoop or a valve letting gas in is where it
//   comes from; a running condenser, a lit burner or a valve letting gas out is where it goes; tanks on the run fill or
//   empty to match. With nothing running, it says nothing is moving.
// A floor frame says nothing.

#pragma once

#include "CoreMinimal.h"

class AGaspBuildPiece;
class UGaspRigBuildComponent;

/** What Use does to a piece. */
enum class EGaspPieceUse : uint8
{
	/** Nothing: the sentence is information only (no button shows). */
	None,
	/** Opens or closes this valve. */
	ToggleValve,
	/** Starts or stops every scoop on the rig. */
	ToggleScoops,
	/** Starts or stops every condenser on the rig. */
	ToggleCondensers,
};

/** A piece's sentence and what Use does to it. */
struct FGaspPieceInfo
{
	FString Sentence;
	EGaspPieceUse Use = EGaspPieceUse::None;

	bool IsUsable() const { return Use != EGaspPieceUse::None; }
	bool IsEmpty() const { return Sentence.IsEmpty(); }
};

namespace GaspPieceInfo
{
	/** What a placed piece says now. Empty for a frame or a piece the rig doesn't know. */
	GASP_API FGaspPieceInfo Describe(const UGaspRigBuildComponent& Build, const AGaspBuildPiece* Piece);

	/** Does what Use does to a piece (see EGaspPieceUse). False if Use does nothing to it. */
	GASP_API bool Use(UGaspRigBuildComponent& Build, AGaspBuildPiece* Piece);

	/** The everyday name of a gas ("hydrogen"). */
	GASP_API FString GasName(int32 SpeciesIndex);

	/** A gas's pressure as said aloud: "12.5 bar", "0.40 bar". */
	GASP_API FString FormatBar(double Pascals);

	/** The longest sentences a piece can say, for the HUD's fit checks: every kind of sentence at its longest names
	 *  and numbers. */
	GASP_API TArray<FString> LongestSentences();
}
