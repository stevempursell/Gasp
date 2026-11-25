// Game mode for playing on the rig (backlog F5). See GaspPlayGameMode.h.

#include "Play/GaspPlayGameMode.h"

#include "Play/Player/GaspPlayerCharacter.h"
#include "Play/Rig/GaspRig.h"
#include "Play/UI/GaspPlayHUD.h"

AGaspPlayGameMode::AGaspPlayGameMode()
{
	DefaultPawnClass = AGaspPlayerCharacter::StaticClass();
	HUDClass = AGaspPlayHUD::StaticClass();
}

APawn* AGaspPlayGameMode::SpawnDefaultPawnAtTransform_Implementation(AController* NewPlayer, const FTransform& SpawnTransform)
{
	FTransform Spawn = SpawnTransform;
	AGaspRig* Rig = AGaspRig::FindNearestRig(GetWorld(), SpawnTransform.GetLocation());
	if (Rig && Rig->WasPlacedOver(SpawnTransform.GetLocation(), 100.f))
	{
		Spawn = Rig->CarryFromPlaced(SpawnTransform);
	}
	return Super::SpawnDefaultPawnAtTransform_Implementation(NewPlayer, Spawn);
}
