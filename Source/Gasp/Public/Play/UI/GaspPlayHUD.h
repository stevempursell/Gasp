// The play HUD. For now (backlog F6) it only draws a debug readout of the suit vitals, off by default:
//
//   gasp.Vitals.Show 1    shows it, 0 hides it
//
// F7 adds the build tool: a crosshair, the piece wheel while Y is held, and a line of build hints at the bottom.
//
// F9 adds the helm: while seated, its readout (altitude, target, climb, hold, reactor, burner, vent) shows top left
// whatever gasp.Vitals.Show says, with the seated controls along the bottom.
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

	/** The build hint line for the current pawn (piece, turn, and why a placement is refused). Empty when not building. */
	FString BuildBuildHint() const;

	/** The helm readout while the pawn is seated at the helm (F9); empty otherwise. */
	TArray<FString> BuildHelmLines() const;

	virtual void DrawHUD() override;

private:
	void DrawVitals();
	void DrawHelmHints();
	void DrawBuildTool();
};
