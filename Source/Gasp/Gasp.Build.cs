using UnrealBuildTool;

public class Gasp : ModuleRules
{
	public Gasp(ReadOnlyTargetRules Target) : base(Target)
	{
		PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;

		PublicDependencyModuleNames.AddRange(new string[] { "Core", "CoreUObject", "Engine", "InputCore", "EnhancedInput" });

		// SlateCore and Slate: the F12 HUD draws in the engine's Roboto through Slate's font info and measures with its font measure; RenderCore for the white texture its canvas shapes use.
		PrivateDependencyModuleNames.AddRange(new string[] { "SlateCore", "Slate", "RenderCore" });

		// GameMapsSettings: the capture harness (S6) starts the game in the requested state's map.
		PrivateDependencyModuleNames.Add("EngineSettings");

		// RHI: the sky (F11) reads the GPU frame time for its cost log (gasp.Sky.LogCost).
		PrivateDependencyModuleNames.Add("RHI");

		// ApplicationCore: the Deck profile (F14) reads the main screen size to help detect a Steam Deck.
		PrivateDependencyModuleNames.Add("ApplicationCore");

		// UnrealEd (editor builds only): the F13 restart test opens L_Deck in play-in-editor and reloads it.
		if (Target.bBuildEditor)
		{
			PrivateDependencyModuleNames.Add("UnrealEd");
		}
	}
}
