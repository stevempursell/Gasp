// Tests for the capture harness (backlog S6): the parts that run without a renderer.

#include "Misc/AutomationTest.h"
#include "Misc/PackageName.h"
#include "Play/Capture/GaspCaptureStates.h"

#if WITH_DEV_AUTOMATION_TESTS

namespace
{
	constexpr EAutomationTestFlags CaptureTestFlags = EAutomationTestFlags::EditorContext | EAutomationTestFlags::EngineFilter;

	// The command line tools/capture.ps1 builds, for a given state name and output path.
	FString CaptureCommandLine(const FString& StateName, const FString& OutPath)
	{
		return FString::Printf(TEXT("\"F:/Dev/Gasp.uproject\" -game -state=%s -CaptureOut=\"%s\" -ResX=1280 -ResY=800 -windowed"),
			*StateName, *OutPath);
	}
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspCaptureParseTest, "Gasp.Play.Capture.ParseCommandLine", CaptureTestFlags)

bool FGaspCaptureParseTest::RunTest(const FString& Parameters)
{
	FString Name;
	FString Out;

	// Every registered state survives the round trip through the command line the script builds.
	for (const FGaspCaptureState& State : GaspCapture::GetStates())
	{
		const FString Line = CaptureCommandLine(State.Name.ToString(), TEXT("F:/Dev/captures/My Shot.png"));
		TestTrue(TEXT("state is parsed"), GaspCapture::ParseStateName(*Line, Name));
		TestEqual(TEXT("state name"), Name, State.Name.ToString());
		TestTrue(TEXT("output path is parsed"), GaspCapture::ParseOutputPath(*Line, Out));
		TestEqual(TEXT("output path keeps its space"), Out, FString(TEXT("F:/Dev/captures/My Shot.png")));
	}

	TestFalse(TEXT("no -state= means no state"), GaspCapture::ParseStateName(TEXT("-game -windowed"), Name));
	TestFalse(TEXT("an empty -state= means no state"), GaspCapture::ParseStateName(TEXT("-game -state= -windowed"), Name));
	TestFalse(TEXT("a null command line means no state"), GaspCapture::ParseStateName(nullptr, Name));
	TestFalse(TEXT("a longer switch ending in state= is not -state="), GaspCapture::ParseStateName(TEXT("-gamestate=foo"), Name));
	TestFalse(TEXT("no -CaptureOut= means no output"), GaspCapture::ParseOutputPath(TEXT("-state=empty"), Out));
	TestFalse(TEXT("an empty -CaptureOut= means no output"), GaspCapture::ParseOutputPath(TEXT("-CaptureOut= -windowed"), Out));
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspCaptureRegistryTest, "Gasp.Play.Capture.Registry", CaptureTestFlags)

bool FGaspCaptureRegistryTest::RunTest(const FString& Parameters)
{
	const TArray<FGaspCaptureState>& States = GaspCapture::GetStates();
	TestTrue(TEXT("the 'empty' state is registered"), GaspCapture::FindState(TEXT("empty")) != nullptr);

	TSet<FName> Seen;
	for (const FGaspCaptureState& State : States)
	{
		const FString Name = State.Name.ToString();
		TestFalse(FString::Printf(TEXT("'%s' is registered once"), *Name), Seen.Contains(State.Name));
		Seen.Add(State.Name);

		TestTrue(FString::Printf(TEXT("'%s' is found by its own name"), *Name), GaspCapture::FindState(Name) == &State);
		TestTrue(FString::Printf(TEXT("'%s' is found in upper case"), *Name), GaspCapture::FindState(Name.ToUpper()) == &State);
		TestTrue(FString::Printf(TEXT("'%s' is listed"), *Name), GaspCapture::ListStateNames().Contains(Name));
		TestTrue(FString::Printf(TEXT("'%s' map %s exists"), *Name, *State.MapPath), FPackageName::DoesPackageExist(State.MapPath));
		TestTrue(FString::Printf(TEXT("'%s' field of view is sensible"), *Name), State.CameraFOV > 10.f && State.CameraFOV < 170.f);
	}

	TestNull(TEXT("an unknown name is not found"), GaspCapture::FindState(TEXT("no_such_state_xyz")));
	TestNull(TEXT("an empty name is not found"), GaspCapture::FindState(TEXT("")));
	return true;
}

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspCaptureBlankTest, "Gasp.Play.Capture.BlankImage", CaptureTestFlags)

bool FGaspCaptureBlankTest::RunTest(const FString& Parameters)
{
	const int32 Count = GaspCapture::Width * GaspCapture::Height;

	TArray<FColor> Black;
	Black.Init(FColor::Black, Count);
	TestTrue(TEXT("an all-black image is blank"), GaspCapture::IsImageBlank(Black));

	TArray<FColor> Grey;
	Grey.Init(FColor(128, 128, 128), Count);
	TestTrue(TEXT("a flat grey image is blank"), GaspCapture::IsImageBlank(Grey));

	TArray<FColor> Gradient;
	Gradient.SetNum(Count);
	for (int32 Y = 0; Y < GaspCapture::Height; ++Y)
	{
		for (int32 X = 0; X < GaspCapture::Width; ++X)
		{
			const uint8 V = (uint8)(40 + (Y * 180) / GaspCapture::Height);
			Gradient[Y * GaspCapture::Width + X] = FColor(V, V, (uint8)FMath::Min(255, V + 30));
		}
	}
	TestFalse(TEXT("a sky-like gradient is not blank"), GaspCapture::IsImageBlank(Gradient));

	TestTrue(TEXT("an empty image is blank"), GaspCapture::IsImageBlank(TArray<FColor>()));
	return true;
}

#endif // WITH_DEV_AUTOMATION_TESTS
