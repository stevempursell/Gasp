// The play HUD. For now (backlog F6) it only draws a debug readout of the suit vitals, off by default:
//
//   gasp.Vitals.Show 1    shows it, 0 hides it
//
// The real HUD (altimeter, attitude, oxygen, temperature, water) is F12, to UX's spec.

#pragma once

#include "CoreMinimal.h"
#include "GameFramework/HUD.h"

#include "GaspPlayHUD.generated.h"

UCLASS()
class GASP_API AGaspPlayHUD : public AHUD
{
	GENERATED_BODY()

public:
	/** True while gasp.Vitals.Show is on. */
	static bool IsVitalsReadoutShown();

	/** The readout's lines for the current pawn, as drawn. Empty without a vitals component. */
	TArray<FString> BuildVitalsLines() const;

	virtual void DrawHUD() override;
};
