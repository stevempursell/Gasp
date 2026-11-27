// Capture harness (backlog S6): the state table and its helpers.

#include "Play/Capture/GaspCaptureStates.h"

#include "Misc/Parse.h"

const TArray<FGaspCaptureState>& GaspCapture::GetStates()
{
	// One line per state: name, map, camera location (cm), camera rotation (pitch, yaw, roll), field of view, and
	// optionally whether to look through the player's eyes and a console command to run first.
	static const TArray<FGaspCaptureState> States = {
		{ TEXT("empty"), TEXT("/Game/Maps/Capture/L_Empty"), FVector(-900.f, -700.f, 320.f), FRotator(-12.f, 38.f, 0.f), 90.f },
		// Standing on the rig's deck looking towards the bow (20 degrees to starboard), held 5 s into its motion: bow up 8 degrees, rolled 7.5.
		{ TEXT("deck"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-6.f, 20.f, 0.f), 90.f, true, TEXT("gasp.Rig.HoldTime 5") },
		// The same spot looking down at the first oxygen canister, with the vitals debug readout on (F6).
		{ TEXT("vitals"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-32.f, 22.f, 0.f), 90.f, true, TEXT("gasp.Rig.HoldTime 5; gasp.Vitals.Show 1") },
		// Building (F7): a tank, valve, pipe and scoop laid out across the view, the wheel held open on the tee, and its ghost on the pipe's free end.
		{ TEXT("build"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-30.f, 0.f, 0.f), 90.f, true, TEXT("gasp.Rig.HoldTime 5; gasp.Build.Demo 1") },
		// The rig flying on its simulation (F8), with a small plant built (scoop, condenser and tank to port; hydrogen tank, burner and oxygen tank to starboard) and the debug readout's rig lines.
		{ TEXT("rig"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-14.f, 0.f, 0.f), 90.f, true, TEXT("gasp.Vitals.Show 1; gasp.Rig.Demo 1") },
		// The sky (F11): the rig flying at its float (game +7 m, world Z ~300,700 cm) seen from 15 m above and 60 m off its port quarter, the ammonia deck a ceiling overhead, the water deck and the deep below.
		{ TEXT("sky"), TEXT("/Game/Maps/L_Deck"), FVector(-5000.f, -3500.f, 302200.f), FRotator(-12.f, 35.f, 0.f), 90.f },
		// Diving (F11): the rig held at game -1,500 m (world Z ~150,400 cm with the held motion), 60 m above the water deck, from the same viewpoint.
		{ TEXT("dive"), TEXT("/Game/Maps/L_Deck"), FVector(-4000.f, -3500.f, 151900.f), FRotator(-14.f, 35.f, 0.f), 90.f, false, TEXT("gasp.Rig.HoldTime 5; gasp.Sky.PlaceRig -1500") },
		// Seated at the helm (F9): the outside rig camera from the stern's port quarter, altitude hold on, with the helm readout and seated controls.
		{ TEXT("helm"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-15.f, 35.f, 0.f), 90.f, true, TEXT("gasp.Helm.Sit 2") },
		// Near crush depth (F13): seated at the helm, the rig held 40 m above crush depth (game -2,460 m), deep in the hull's warning band, with the readout's HULL line.
		{ TEXT("crush"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-15.f, 35.f, 0.f), 90.f, true, TEXT("gasp.Helm.Sit 1; gasp.Vitals.Show 1; gasp.Rig.Dive 40 0") },
		// The end of the run (F13): the rig driven down through crush depth from 3 m above it; the end screen over the player's view.
		{ TEXT("ended"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-6.f, 20.f, 0.f), 90.f, true, TEXT("gasp.Rig.Dive 3 2") },
		// Towing (F10): seated at the helm, looking forward from astern and a little below the envelope so the deck shows edge-on; F9's burner and tank pair fitted (as its tests do), a wreck grappled abeam to starboard and towed for 10 minutes with altitude hold on: the line taut and the rig listing to starboard, with the tow readout.
		{ TEXT("tow"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(5.f, 0.f, 0.f), 90.f, true, TEXT("gasp.Helm.View 3,0; gasp.Helm.Sit 1; gasp.Tow.Demo 600") },
		// F12 HUD, matching the spec's frames (docs/ux/frames). Walking (frame 01): the deck view looking down at the first oxygen canister, its use prompt showing.
		{ TEXT("hud-walk"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-32.f, 22.f, 0.f), 90.f, true, TEXT("gasp.Rig.HoldTime 5; gasp.Input.Device gamepad") },
		// F16: the same with keyboard keys (the prompt shows E).
		{ TEXT("hud-walk-keys"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-32.f, 22.f, 0.f), 90.f, true, TEXT("gasp.Rig.HoldTime 5; gasp.Input.Device keyboard") },
		// F17: standing as hud-walk does, looking at the deck just left of the canisters: no prompt (the old 60 degree cone showed one).
		{ TEXT("hud-walk-beside"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-32.f, 8.f, 0.f), 90.f, true, TEXT("gasp.Rig.HoldTime 5; gasp.Input.Device keyboard") },
		// F17: the walking view with the on-foot controls card held up (View, or Tab on the keyboard), gamepad then keys.
		{ TEXT("hud-foot-card"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-32.f, 22.f, 0.f), 90.f, true, TEXT("gasp.Rig.HoldTime 5; gasp.Hud.ShowControls 1; gasp.Input.Device gamepad") },
		{ TEXT("hud-foot-card-keys"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-32.f, 22.f, 0.f), 90.f, true, TEXT("gasp.Rig.HoldTime 5; gasp.Hud.ShowControls 1; gasp.Input.Device keyboard") },
		// Warnings (frame 02): on the deck 264 m above crush depth (crush-depth caution), the suit held at 8% oxygen (danger), 13 C (caution) and a flat battery (its caution sentence, its row red); caution sentences held for the shot.
		{ TEXT("hud-warnings"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-6.f, 20.f, 0.f), 90.f, true, TEXT("gasp.Rig.Dive 264 0; gasp.Hud.Demo warnings; gasp.Hud.HoldCautions 1") },
		// F18: aiming at a valve (a switch: it names what it sits between and its state) and at a pipe a running scoop fills
		// (what is in it, and from what to what). gasp.Build.Demo 2 and 3 stand the player among the pieces and aim.
		{ TEXT("hud-valve"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-30.f, 0.f, 0.f), 90.f, true, TEXT("gasp.Build.Demo 2; gasp.Input.Device gamepad") },
		{ TEXT("hud-pipe"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-30.f, 0.f, 0.f), 90.f, true, TEXT("gasp.Build.Demo 3; gasp.Input.Device gamepad") },
		// F18: the helm without the card, showing the systems panel with the rig's weight and spare lift, and the wisps.
		{ TEXT("hud-helm-weight"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-15.f, 35.f, 0.f), 90.f, true, TEXT("gasp.Helm.View -15,35; gasp.Helm.Sit 2; gasp.Hud.CardSeconds 0; gasp.Input.Device gamepad") },
		// F19: the engine demo (separator, methane tank, engine, oxygen tank along the starboard side aft), seen from the
		// starboard quarter at the helm with hold on; the engine run at full, pushing 30 degrees to starboard, for 60 s,
		// so the engine panel shows thrust, speed and methane. Without the card; then with it, on each device.
		{ TEXT("engine"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-15.f, -45.f, 0.f), 90.f, true, TEXT("gasp.Helm.View -12,-45; gasp.Helm.Sit 2; gasp.Rig.EngineDemo 1; gasp.Hud.CardSeconds 0; gasp.Input.Device gamepad"), TEXT("gasp.Rig.Engine 1 30"), 60.f },
		{ TEXT("hud-helm-engine"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-15.f, -45.f, 0.f), 90.f, true, TEXT("gasp.Helm.View -12,-45; gasp.Helm.Sit 2; gasp.Rig.EngineDemo 1; gasp.Hud.CardSeconds 100000; gasp.Input.Device gamepad"), TEXT("gasp.Rig.Engine 1 30"), 60.f },
		// F19: on the deck at the player start, looking up at the engine (aft on the starboard side) as it runs, its head
		// swung 30 degrees to starboard and its propeller turning; the crosshair on it shows what the engine says.
		{ TEXT("engine-deck"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(24.f, 79.f, 0.f), 90.f, true, TEXT("gasp.Rig.EngineDemo 1; gasp.Input.Device gamepad"), TEXT("gasp.Rig.Engine 1 30"), 10.f },
		{ TEXT("hud-helm-engine-keys"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-15.f, -45.f, 0.f), 90.f, true, TEXT("gasp.Helm.View -12,-45; gasp.Helm.Sit 2; gasp.Rig.EngineDemo 1; gasp.Hud.CardSeconds 100000; gasp.Input.Device keyboard"), TEXT("gasp.Rig.Engine 1 30"), 60.f },
		// The build wheel (frame 03): as "build", the wheel held open on the tee.
		{ TEXT("hud-wheel"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-30.f, 0.f, 0.f), 90.f, true, TEXT("gasp.Rig.HoldTime 5; gasp.Build.Demo 1; gasp.Input.Device gamepad") },
		// F16: the same with keyboard keys (the wheel's hint names the mouse and Q).
		{ TEXT("hud-wheel-keys"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-30.f, 0.f, 0.f), 90.f, true, TEXT("gasp.Rig.HoldTime 5; gasp.Build.Demo 1; gasp.Input.Device keyboard") },
		// The helm (frame 05): seated, altitude hold on and holding, the controls card held on for the shot.
		{ TEXT("hud-helm"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-15.f, 35.f, 0.f), 90.f, true, TEXT("gasp.Helm.View -15,35; gasp.Helm.Sit 2; gasp.Hud.CardSeconds 100000; gasp.Input.Device gamepad") },
		// F16: the same with keyboard and mouse keys on the card.
		{ TEXT("hud-helm-keys"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-15.f, 35.f, 0.f), 90.f, true, TEXT("gasp.Helm.View -15,35; gasp.Helm.Sit 2; gasp.Hud.CardSeconds 100000; gasp.Input.Device keyboard") },
		// The same with the debug readout on (gasp.Vitals.Show 1): it goes under the instrument and card, clear of every HUD plate.
		{ TEXT("hud-helm-debug"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-15.f, 35.f, 0.f), 90.f, true, TEXT("gasp.Helm.View -15,35; gasp.Helm.Sit 2; gasp.Hud.CardSeconds 100000; gasp.Vitals.Show 1; gasp.Input.Device gamepad") },
		// The helm near crush depth (frame 06): the demo plant (a burner and its tanks), the rig held 59 m above crush depth and climbing 0.09 m/s (crush-depth danger), then a wreck spawned alongside and grappled, and 150 s for the line to load up (the wreck swings in under the winch first): dragged up through the air it pulls the line to about 80% of its break strength (tow caution). The card is skipped, caution sentences held.
		{ TEXT("hud-dive"), TEXT("/Game/Maps/L_Deck"), FVector::ZeroVector, FRotator(-15.f, 35.f, 0.f), 90.f, true, TEXT("gasp.Helm.View -15,35; gasp.Helm.Sit 2; gasp.Rig.Demo 1; gasp.Rig.Dive 59 -0.09; gasp.Hud.CardSeconds 0; gasp.Hud.HoldCautions 1"), TEXT("gasp.Tow.Spawn; gasp.Tow.Fire"), 150.f },
	};
	return States;
}

const FGaspCaptureState* GaspCapture::FindState(const FString& Name)
{
	if (Name.IsEmpty())
	{
		return nullptr;
	}
	// Build the table first: FNAME_Find only finds names that already exist, and a state's name may exist nowhere else.
	const TArray<FGaspCaptureState>& States = GetStates();
	const FName Wanted(*Name, FNAME_Find);
	if (Wanted.IsNone())
	{
		return nullptr;
	}
	return States.FindByPredicate([&Wanted](const FGaspCaptureState& State) { return State.Name == Wanted; });
}

FString GaspCapture::ListStateNames()
{
	TArray<FString> Names;
	for (const FGaspCaptureState& State : GetStates())
	{
		Names.Add(State.Name.ToString());
	}
	return FString::Join(Names, TEXT(", "));
}

bool GaspCapture::ParseStateName(const TCHAR* CommandLine, FString& OutName)
{
	OutName.Reset();
	// FParse::Value reads past an empty value into the next switch, so a value starting with "-" counts as empty.
	return CommandLine && FParse::Value(CommandLine, TEXT("-state="), OutName) && !OutName.IsEmpty() && !OutName.StartsWith(TEXT("-"));
}

bool GaspCapture::IsCleanCapture(const TCHAR* CommandLine)
{
	return CommandLine && FParse::Param(CommandLine, TEXT("CaptureClean"));
}

bool GaspCapture::ParseOutputPath(const TCHAR* CommandLine, FString& OutPath)
{
	OutPath.Reset();
	return CommandLine && FParse::Value(CommandLine, TEXT("-CaptureOut="), OutPath) && !OutPath.IsEmpty() && !OutPath.StartsWith(TEXT("-"));
}

bool GaspCapture::IsImageBlank(const TArray<FColor>& Pixels)
{
	if (Pixels.IsEmpty())
	{
		return true;
	}

	// Sample about 4,000 pixels spread across the image.
	const int32 Step = FMath::Max(1, Pixels.Num() / 4000);
	const FColor First = Pixels[0];
	uint64 Sum = 0;
	int32 Count = 0;
	bool bVaries = false;
	for (int32 Index = 0; Index < Pixels.Num(); Index += Step)
	{
		const FColor& Pixel = Pixels[Index];
		Sum += (uint64)Pixel.R + Pixel.G + Pixel.B;
		++Count;
		if (FMath::Abs(Pixel.R - First.R) > 2 || FMath::Abs(Pixel.G - First.G) > 2 || FMath::Abs(Pixel.B - First.B) > 2)
		{
			bVaries = true;
		}
	}
	const double MeanBrightness = (double)Sum / (3.0 * Count);
	return MeanBrightness < 8.0 || !bVaries;
}
