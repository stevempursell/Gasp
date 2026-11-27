// A sense of motion in the sky (backlog F18): Steve found the view looked still whatever the rig's altitude did.
//
// Two cues, both honest to the world rather than drawn from the HUD:
// - Cloud wisps (FGaspWispField): scraps of thin cloud hang still in the air round the rig, so a rig climbing at 2 m/s
//   sees them stream down past it at 2 m/s. They keep their place beside the rig sideways (the rig drifts with its
//   air) and wrap from the bottom of their band to the top, and back, so some are always near.
// - Deck drift (GaspSkyMotion::DeckDriftSpeed): each cloud deck's bands slide east-west at the wind shear between the
//   deck and the viewer, from the atmosphere model's wind profile.
//
// AGaspSky draws both (GaspSky.h). Numbers are in GaspSkyTuning.h.

#pragma once

#include "CoreMinimal.h"

/** One wisp: where it sits beside the rig, its height in the air, and its size and turn. */
struct FGaspWisp
{
	/** World X and Y offset from the rig's centre, cm. */
	FVector2D Offset = FVector2D::ZeroVector;
	/** World Z, cm: still in the air, wrapped to stay within the band round the rig. */
	double WorldZ = 0.0;
	float SizeCm = 0.f;
	float YawDegrees = 0.f;
};

/** The wisps round one rig. */
class GASP_API FGaspWispField
{
public:
	/** Scatters the wisps round a focus point (the rig's centre), the same way for the same seed. */
	void Scatter(const FVector& Focus, int32 Seed = 18);

	/** Follows the focus: sideways the wisps move with it; up and down they stay where they are in the air, wrapping
	 *  so each stays within GaspSkyTuning::WispHalfSpanCm of the focus. Scatters first if never scattered. */
	void Follow(const FVector& Focus);

	bool IsScattered() const { return Wisps.Num() > 0; }
	const TArray<FGaspWisp>& GetWisps() const { return Wisps; }

	/** A wisp's world location for a focus. */
	static FVector WorldLocation(const FGaspWisp& Wisp, const FVector& Focus);

	/** Wraps a height offset into [-HalfSpan, HalfSpan). */
	static double WrapOffset(double Offset, double HalfSpan);

private:
	TArray<FGaspWisp> Wisps;
};

namespace GaspSkyMotion
{
	/** How fast a deck at one game altitude drifts east past a viewer at another, cm of world per second: the model's
	 *  wind at the deck minus its wind at the viewer. */
	GASP_API double DeckDriftSpeed(double DeckGameAltitude, double ViewerGameAltitude);

	/** The wisps' glow for a viewer at a game altitude: their albedo lit as the decks are lit (GaspSky::LayerEmissive). */
	GASP_API FLinearColor WispEmissive(double ViewerGameAltitude);
}
