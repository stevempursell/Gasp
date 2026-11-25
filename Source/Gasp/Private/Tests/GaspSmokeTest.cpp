// Smoke test for the headless test run (backlog S5).
// It proves the game module is built into the editor, loaded, and seen by the automation framework.

#include "Misc/AutomationTest.h"
#include "Modules/ModuleManager.h"

#if WITH_DEV_AUTOMATION_TESTS

IMPLEMENT_SIMPLE_AUTOMATION_TEST(FGaspSmokeTest, "Gasp.Smoke.ModuleLoaded",
	EAutomationTestFlags::EditorContext | EAutomationTestFlags::EngineFilter)

bool FGaspSmokeTest::RunTest(const FString& Parameters)
{
	TestTrue(TEXT("The Gasp game module is loaded"), FModuleManager::Get().IsModuleLoaded(TEXT("Gasp")));
	return true;
}

#endif // WITH_DEV_AUTOMATION_TESTS
