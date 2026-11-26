using UnrealBuildTool;

public class Gasp : ModuleRules
{
	public Gasp(ReadOnlyTargetRules Target) : base(Target)
	{
		PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;

		PublicDependencyModuleNames.AddRange(new string[] { "Core", "CoreUObject", "Engine", "InputCore", "EnhancedInput" });

		// GameMapsSettings: the capture harness (S6) starts the game in the requested state's map.
		PrivateDependencyModuleNames.Add("EngineSettings");

		// RHI: the sky (F11) reads the GPU frame time for its cost log (gasp.Sky.LogCost).
		PrivateDependencyModuleNames.Add("RHI");

		// UnrealEd (editor builds only): the F13 restart test opens L_Deck in play-in-editor and reloads it.
		if (Target.bBuildEditor)
		{
			PrivateDependencyModuleNames.Add("UnrealEd");
		}
	}
}
