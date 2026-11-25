// Where the game world sits in the atmosphere (backlog F8): one mapping from Unreal world Z to game altitude to the
// atmosphere model's altitude, used by everything that asks "how high is this?" (the rig's flight, the plumbing's
// scoops, the suit's air, and later the sky).
//
//   world Z (cm)  ->  game altitude (m)  ->  model altitude (real m)
//   game  = world Z / 100 + WorldOriginGameAltitude
//   model = game x BuoyancyTuning::GameToModelAltitudeScale (x100)
//
// The world origin is the bottom of the atmosphere table: game -3,000 m, model -300 km, 500 game m below crush depth.
// So world Z 0 is the deepest air the model knows, where the map's sky atmosphere puts its pale "ground" (the cloud
// tops far below), and everything the rig can reach is above it. The 1 bar level of the working layer (game 0) is
// world Z 300,000 cm (3 km), where F5 placed the rig in L_Deck.

#pragma once

#include "CoreMinimal.h"
#include "Sim/GaspAtmosphereTuning.h"
#include "Sim/GaspBuoyancyTuning.h"

namespace Gasp::Sim::WorldAltitude
{
	/** Unreal centimetres per game metre. */
	inline constexpr double CentimetresPerGameMetre = 100.0;

	/** Game altitude of world Z 0, m: the bottom of the atmosphere table. */
	inline constexpr double WorldOriginGameAltitude = AtmosphereTuning::TableBottom / BuoyancyTuning::GameToModelAltitudeScale;

	/** Game altitude of a world Z, m. */
	inline constexpr double GameAltitudeFromWorldZ(double WorldZ)
	{
		return WorldZ / CentimetresPerGameMetre + WorldOriginGameAltitude;
	}

	/** World Z of a game altitude, cm. */
	inline constexpr double WorldZFromGameAltitude(double GameAltitude)
	{
		return (GameAltitude - WorldOriginGameAltitude) * CentimetresPerGameMetre;
	}

	/** The atmosphere model's altitude at a world Z, real m. */
	inline constexpr double ModelAltitudeFromWorldZ(double WorldZ)
	{
		return GameAltitudeFromWorldZ(WorldZ) * BuoyancyTuning::GameToModelAltitudeScale;
	}
}
