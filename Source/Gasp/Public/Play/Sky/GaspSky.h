// The greybox sky (backlog F11): the sun, the sky, the fog, two cloud decks and the deep below them.
//
// One per map (L_Deck places it at the origin). It draws the layout GaspSkyLayout.h gives: each cloud deck and the deep
// are a few huge, translucent, unlit planes (M_GaspSkyLayer, made by tools/make-deck-map.py), kept centred under the
// camera so their edges never show. Every frame it reads the camera's altitude and sets the sun, sky tint, fog and
// exposure from GaspSky::LookAt, so going down gets darker, warmer and hazier.
//
// F18: it also draws the motion cues of GaspSkyMotion.h: cloud wisps still in the air round the nearest rig (one
// instanced mesh), and each deck's bands drifting by the wind shear between the deck and the viewer.
//
// Console:
//   gasp.Sky.PlaceRig <game m>  moves every rig held on its scripted motion (gasp.Rig.HoldTime) to that altitude
//                               (the dive capture uses it). Run before the map loads or during play.
//   gasp.Sky.Hide <bits>        hides layers for cost checks: 1 ammonia, 2 water, 4 the deep, 8 the wisps (F18).
//   gasp.Sky.LogCost 1          logs the GPU frame time every 60 frames.
//   gasp.Sky.Motion 0           stops the motion cues (F18) and hides the wisps, for cost checks.

#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Play/Sky/GaspSkyMotion.h"

#include "GaspSky.generated.h"

class UDirectionalLightComponent;
class UExponentialHeightFogComponent;
class UInstancedStaticMeshComponent;
class UMaterialInterface;
class UPostProcessComponent;
class USkyAtmosphereComponent;
class USkyLightComponent;
class UStaticMeshComponent;
struct FGaspSkyLayer;

UCLASS()
class GASP_API AGaspSky : public AActor
{
	GENERATED_BODY()

public:
	AGaspSky();

	/** The cloud material (translucent, unlit; parameters Colour, Opacity, NoiseScale, NoiseAmount). */
	UPROPERTY(EditAnywhere, BlueprintReadOnly, Category = "Sky")
	TSoftObjectPtr<UMaterialInterface> LayerMaterial;

	virtual void OnConstruction(const FTransform& Transform) override;
	virtual void BeginPlay() override;
	virtual void Tick(float DeltaSeconds) override;

	/** Sets the sun, sky, fog and exposure for a viewer at a game altitude, and centres the layers under a point. */
	void UpdateForView(const FVector& ViewLocation);

	/** The planes drawing one layer ("Ammonia", "Water" or "Deep"), bottom to top. */
	TArray<UStaticMeshComponent*> GetSlices(FName LayerName) const;

	UDirectionalLightComponent* GetSun() const { return Sun; }
	UExponentialHeightFogComponent* GetFog() const { return Fog; }

	/** F18: the wisps round the rig, their mesh, and how far each deck's bands have drifted (cm, by layer name). */
	const FGaspWispField& GetWispField() const { return WispField; }
	UInstancedStaticMeshComponent* GetWispMesh() const { return WispMesh; }
	double GetDeckDrift(FName LayerName) const;

	/** F18: moves the motion cues on by a frame for a viewer, round a focus (the nearest rig's centre). */
	void UpdateMotion(const FVector& ViewLocation, const FVector& Focus, float DeltaSeconds);
	USkyAtmosphereComponent* GetAtmosphere() const { return Atmosphere; }

	/** The altitude gasp.Sky.PlaceRig asked for, if any, game m. */
	static TOptional<double> GetRequestedRigAltitude();
	static void SetRequestedRigAltitude(TOptional<double> GameAltitude);

private:
	void PlaceSlices();
	void ApplyMaterials();
	void PlaceRequestedRigs();
	void LogCost();
	void ApplyWispMaterial();

	UPROPERTY(VisibleAnywhere, Category = "Sky")
	TObjectPtr<USceneComponent> Root;

	/** Moves under the camera in X and Y; the cloud planes hang from it at their world heights. */
	UPROPERTY(VisibleAnywhere, Category = "Sky")
	TObjectPtr<USceneComponent> LayersRoot;

	UPROPERTY(VisibleAnywhere, Category = "Sky")
	TObjectPtr<UDirectionalLightComponent> Sun;

	UPROPERTY(VisibleAnywhere, Category = "Sky")
	TObjectPtr<USkyAtmosphereComponent> Atmosphere;

	UPROPERTY(VisibleAnywhere, Category = "Sky")
	TObjectPtr<USkyLightComponent> SkyLight;

	UPROPERTY(VisibleAnywhere, Category = "Sky")
	TObjectPtr<UExponentialHeightFogComponent> Fog;

	UPROPERTY(VisibleAnywhere, Category = "Sky")
	TObjectPtr<UPostProcessComponent> PostProcess;

	UPROPERTY(VisibleAnywhere, Category = "Sky")
	TArray<TObjectPtr<UStaticMeshComponent>> SlicePlanes;

	/** F18: the wisps, one instance each. */
	UPROPERTY(VisibleAnywhere, Category = "Sky")
	TObjectPtr<UInstancedStaticMeshComponent> WispMesh;

	FGaspWispField WispField;
	TMap<FName, double> DeckDrift;

	/** Which layer each slice plane draws, parallel to SlicePlanes. */
	TArray<FName> SliceLayers;

	TSet<TWeakObjectPtr<AActor>> PlacedRigs;
	int32 CostFrames = 0;
	double CostMillisecondsSum = 0.0;
};
