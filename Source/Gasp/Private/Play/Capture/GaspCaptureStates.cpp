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
