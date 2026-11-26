// A greybox wreck (backlog F10): a broken frame with a cluster of three gas tanks, hanging under the torn remains of
// its envelope. Only a picture: the rig's UGaspTowComponent moves it to where its FTow has the wreck. The actor's
// origin is the wreck's centre (the tow's wreck position); the grapple's hard point is the frame's top beam,
// TowTuning::WreckHardPoint above it.

#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"

#include "GaspWreck.generated.h"

class UStaticMeshComponent;

UCLASS()
class GASP_API AGaspWreck : public AActor
{
	GENERATED_BODY()

public:
	AGaspWreck();

	virtual void BeginPlay() override;

	/** The tank cluster's three tanks: each one's centre about the cluster's (cm). They lie along X, 4 m long and 1.2 m
	 *  across (engine cylinders turned on their side). */
	static TArray<FVector> GetTankOffsets();
	static FVector GetTankScale();
	static FRotator GetTankRotation();

	/** The tanks' colour, for the secured cargo too. */
	static FLinearColor GetTankColour();

private:
	UStaticMeshComponent* AddPart(FName Name, UStaticMesh* Mesh, const FVector& Centre, const FVector& Scale, const FRotator& Rotation, FName Tag);

	UPROPERTY(VisibleAnywhere, Category = "Wreck")
	TObjectPtr<USceneComponent> Root;
};
