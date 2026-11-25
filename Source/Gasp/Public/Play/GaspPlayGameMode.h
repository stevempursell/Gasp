// Game mode for playing on the rig (backlog F5): spawns the first-person player. Maps that use it set it as their
// world settings' game mode override (L_Deck does).
//
// The rig moves to its motion's starting pose when the game starts, so a player start placed on the deck in the map
// is carried along with it: the player spawns on the same spot of the deck, wherever the deck has gone.

#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"

#include "GaspPlayGameMode.generated.h"

UCLASS()
class GASP_API AGaspPlayGameMode : public AGameModeBase
{
	GENERATED_BODY()

public:
	AGaspPlayGameMode();

	virtual APawn* SpawnDefaultPawnAtTransform_Implementation(AController* NewPlayer, const FTransform& SpawnTransform) override;
};
