// Deck performance (backlog F14). See GaspDeckProfile.h.

#include "Play/Perf/GaspDeckProfile.h"

#include "GenericPlatform/GenericApplication.h"
#include "HAL/IConsoleManager.h"
#include "HAL/PlatformMisc.h"
#include "Misc/CommandLine.h"
#include "Misc/CoreDelegates.h"
#include "Misc/DelayedAutoRegister.h"
#include "Misc/Parse.h"
#include "Scalability.h"

#if PLATFORM_WINDOWS
#include "Windows/AllowWindowsPlatformTypes.h"
#include <windows.h>
#include "Windows/HideWindowsPlatformTypes.h"
#endif

DEFINE_LOG_CATEGORY_STATIC(LogGaspDeck, Log, All);

namespace GaspDeckProfilePrivate
{
	EGaspGraphicsProfile ActiveProfile = EGaspGraphicsProfile::Normal;
	FString ActiveReason = TEXT("the default");

	/** What Normal puts back: the scalability levels and console variable values from before the Deck profile. */
	bool bHaveSaved = false;
	Scalability::FQualityLevels SavedLevels;
	TArray<TPair<FString, FString>> SavedValues;

	FAutoConsoleCommand DeckCommand(
		TEXT("gasp.Deck"),
		TEXT("gasp.Deck 1 switches to the Steam Deck graphics profile (Lumen off, tuned scalability, 40 fps cap); "
			 "gasp.Deck 0 back to the normal one. No argument prints which is on and why."),
		FConsoleCommandWithArgsDelegate::CreateLambda([](const TArray<FString>& Args)
		{
			if (Args.IsEmpty())
			{
				UE_LOG(LogGaspDeck, Display, TEXT("gasp.Deck: %s profile (%s)"), GaspDeck::ProfileName(ActiveProfile), *ActiveReason);
				return;
			}
			const bool bDeck = FCString::Atoi(*Args[0]) != 0;
			GaspDeck::ApplyProfile(bDeck ? EGaspGraphicsProfile::Deck : EGaspGraphicsProfile::Normal, TEXT("gasp.Deck typed in the console"));
		}));

	// Once the engine is up (after the user's saved settings are applied) and before the first map loads, pick and
	// apply the profile. Applied later, the sun keeps the virtual shadow maps it was registered with and casts no
	// shadow at all at the Deck's settings until the map reloads.
	FDelayedAutoRegisterHelper StartupHook(EDelayedRegisterRunPhase::ObjectSystemReady, []()
	{
		FCoreDelegates::OnPostEngineInit.AddStatic(&GaspDeck::ApplyAtStartup);
	});
}

const GaspDeck::FDeckScalability& GaspDeck::GetDeckScalability()
{
	static const FDeckScalability Levels;
	return Levels;
}

const TArray<FGaspDeckSetting>& GaspDeck::GetDeckSettings()
{
	static const FString MaxFps = FString::FromInt(DeckMaxFps);
	static const TArray<FGaspDeckSetting> Settings = {
		{ TEXT("r.DynamicGlobalIlluminationMethod"), TEXT("0"), TEXT("Lumen global illumination off; the sky light gives the ambient light") },
		{ TEXT("r.ReflectionMethod"), TEXT("0"), TEXT("Lumen reflections off (nothing in the float test is shiny)") },
		{ TEXT("r.Shadow.Virtual.Enable"), TEXT("0"), TEXT("plain shadow maps instead of virtual shadow maps") },
		{ TEXT("r.Shadow.CSM.MaxCascades"), TEXT("3"), TEXT("three shadow cascades: medium shadows have one, which leaves the deck with no sun shadows"), true },
		{ TEXT("r.AntiAliasingMethod"), TEXT("2"), TEXT("TAA instead of TSR: cheaper at native 1280x800") },
		{ TEXT("r.SkylightIntensityMultiplier"), TEXT("1.0"), TEXT("keep the sky light at full strength (GI low drops it to 0.8), so the deck still reads"), true },
		{ TEXT("r.SkyLight.RealTimeReflectionCapture.TimeSlice"), TEXT("1"), TEXT("spread the sky light's live capture over several frames") },
		{ TEXT("t.MaxFPS"), *MaxFps, TEXT("the frame cap, GaspDeck::DeckMaxFps (docs/perf.md)") },
	};
	return Settings;
}

FGaspDeckChoice GaspDeck::Choose(const FGaspDeckDetectInput& Input)
{
	FGaspDeckChoice Choice;
	const TCHAR* Line = *Input.CommandLine;
	if (FParse::Param(Line, TEXT("nodeck")))
	{
		Choice.Profile = EGaspGraphicsProfile::Normal;
		Choice.Reason = TEXT("-nodeck on the command line");
	}
	else if (FParse::Param(Line, TEXT("deck")))
	{
		Choice.Profile = EGaspGraphicsProfile::Deck;
		Choice.Reason = TEXT("-deck on the command line");
	}
	else if (Input.SteamDeckEnv.TrimStartAndEnd() == TEXT("1"))
	{
		Choice.Profile = EGaspGraphicsProfile::Deck;
		Choice.Reason = TEXT("SteamDeck=1 in the environment (Steam sets it on a Steam Deck)");
	}
	else if (Input.bUnderWine && Input.ScreenWidth == DeckScreenWidth && Input.ScreenHeight == DeckScreenHeight)
	{
		Choice.Profile = EGaspGraphicsProfile::Deck;
		Choice.Reason = TEXT("running under Proton with a 1280x800 screen");
	}
	else
	{
		Choice.Profile = EGaspGraphicsProfile::Normal;
		Choice.Reason = FString::Printf(TEXT("not a Steam Deck (no SteamDeck=1; %s; screen %dx%d)"),
			Input.bUnderWine ? TEXT("under Proton") : TEXT("not under Proton"), Input.ScreenWidth, Input.ScreenHeight);
	}
	return Choice;
}

bool GaspDeck::IsUnderWine()
{
#if PLATFORM_WINDOWS
	HMODULE Ntdll = ::GetModuleHandleW(L"ntdll.dll");
	return Ntdll && ::GetProcAddress(Ntdll, "wine_get_version") != nullptr;
#else
	return false;
#endif
}

FGaspDeckDetectInput GaspDeck::ReadDetectInput()
{
	FGaspDeckDetectInput Input;
	Input.CommandLine = FCommandLine::Get();
	Input.SteamDeckEnv = FPlatformMisc::GetEnvironmentVariable(TEXT("SteamDeck"));
	Input.bUnderWine = IsUnderWine();
	FDisplayMetrics Metrics;
	FDisplayMetrics::RebuildDisplayMetrics(Metrics);
	Input.ScreenWidth = Metrics.PrimaryDisplayWidth;
	Input.ScreenHeight = Metrics.PrimaryDisplayHeight;
	return Input;
}

void GaspDeck::ApplyProfile(EGaspGraphicsProfile Profile, const FString& Reason)
{
	using namespace GaspDeckProfilePrivate;
	IConsoleManager& Console = IConsoleManager::Get();

	if (Profile == EGaspGraphicsProfile::Deck)
	{
		if (!bHaveSaved)
		{
			SavedLevels = Scalability::GetQualityLevels();
			SavedValues.Reset();
			for (const FGaspDeckSetting& Setting : GetDeckSettings())
			{
				if (IConsoleVariable* Variable = Console.FindConsoleVariable(Setting.Name))
				{
					SavedValues.Emplace(Setting.Name, Variable->GetString());
				}
			}
			bHaveSaved = true;
		}

		const FDeckScalability& Deck = GetDeckScalability();
		Scalability::FQualityLevels Levels = Scalability::GetQualityLevels();
		Levels.ResolutionQuality = 100.f;
		Levels.SetViewDistanceQuality(Deck.ViewDistance);
		Levels.SetAntiAliasingQuality(Deck.AntiAliasing);
		Levels.SetShadowQuality(Deck.Shadow);
		Levels.SetGlobalIlluminationQuality(Deck.GlobalIllumination);
		Levels.SetReflectionQuality(Deck.Reflection);
		Levels.SetPostProcessQuality(Deck.PostProcess);
		Levels.SetTextureQuality(Deck.Texture);
		Levels.SetEffectsQuality(Deck.Effects);
		Levels.SetFoliageQuality(Deck.Foliage);
		Levels.SetShadingQuality(Deck.Shading);
		Levels.SetLandscapeQuality(Deck.Landscape);
		Scalability::SetQualityLevels(Levels, /*bForce*/ true);

		for (const FGaspDeckSetting& Setting : GetDeckSettings())
		{
			if (IConsoleVariable* Variable = Console.FindConsoleVariable(Setting.Name))
			{
				Variable->Set(Setting.Value, Setting.bScalabilityOwned ? ECVF_SetByScalability : ECVF_SetByCode);
			}
			else
			{
				UE_LOG(LogGaspDeck, Warning, TEXT("GaspDeck: %s does not exist in this build; skipped"), Setting.Name);
			}
		}
	}
	else if (bHaveSaved)
	{
		for (const TPair<FString, FString>& Saved : SavedValues)
		{
			if (IConsoleVariable* Variable = Console.FindConsoleVariable(*Saved.Key))
			{
				const FGaspDeckSetting* Setting = GetDeckSettings().FindByPredicate([&Saved](const FGaspDeckSetting& S) { return Saved.Key == S.Name; });
				Variable->Set(*Saved.Value, Setting && Setting->bScalabilityOwned ? ECVF_SetByScalability : ECVF_SetByCode);
			}
		}
		// Scalability last, so the variables it owns come back at its own priority.
		Scalability::SetQualityLevels(SavedLevels, /*bForce*/ true);
		bHaveSaved = false;
	}

	ActiveProfile = Profile;
	ActiveReason = Reason.IsEmpty() ? FString(TEXT("set by code")) : Reason;
	UE_LOG(LogGaspDeck, Display, TEXT("GaspDeck: %s profile (%s)"), ProfileName(Profile), *ActiveReason);
}

EGaspGraphicsProfile GaspDeck::GetActiveProfile()
{
	return GaspDeckProfilePrivate::ActiveProfile;
}

FString GaspDeck::GetActiveReason()
{
	return GaspDeckProfilePrivate::ActiveReason;
}

const TCHAR* GaspDeck::ProfileName(EGaspGraphicsProfile Profile)
{
	return Profile == EGaspGraphicsProfile::Deck ? TEXT("deck") : TEXT("normal");
}

void GaspDeck::ApplyAtStartup()
{
	if (GIsEditor || IsRunningCommandlet())
	{
		return; // The editor and the headless tests keep the normal settings; tests apply profiles themselves.
	}
	const FGaspDeckDetectInput Input = ReadDetectInput();
	const FGaspDeckChoice Choice = Choose(Input);
	UE_LOG(LogGaspDeck, Display, TEXT("GaspDeck: SteamDeck='%s', under Proton %s, screen %dx%d"),
		*Input.SteamDeckEnv, Input.bUnderWine ? TEXT("yes") : TEXT("no"), Input.ScreenWidth, Input.ScreenHeight);
	if (Choice.Profile == EGaspGraphicsProfile::Deck)
	{
		ApplyProfile(EGaspGraphicsProfile::Deck, Choice.Reason);
	}
	else
	{
		GaspDeckProfilePrivate::ActiveReason = Choice.Reason;
		UE_LOG(LogGaspDeck, Display, TEXT("GaspDeck: normal profile (%s)"), *Choice.Reason);
	}
}
