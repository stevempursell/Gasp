// The float-test HUD's fonts and UI scale. See GaspHudStyle.h.

#include "Play/UI/GaspHudStyle.h"

#include "Engine/Font.h"
#include "Engine/UserInterfaceSettings.h"
#include "EngineFontServices.h"
#include "Fonts/FontMeasure.h"
#include "Styling/CoreStyle.h"
#include "UObject/Package.h"

namespace GaspHudStyleImpl
{
	/** The engine's Roboto (Slate's default composite font, Engine/Content/Slate/Fonts) wrapped in a runtime-cache UFont:
	 *  the canvas only draws Slate font info that carries a UFont. Same font files, same measurements. */
	UFont* HudFont()
	{
		static TWeakObjectPtr<UFont> Font;
		if (!Font.IsValid())
		{
			UFont* New = NewObject<UFont>(GetTransientPackage(), TEXT("GaspHudRoboto"), RF_Transient);
			New->FontCacheType = EFontCacheType::Runtime;
			const FSlateFontInfo Default = FCoreStyle::GetDefaultFontStyle(TEXT("Regular"), 12.f);
			if (const FCompositeFont* Composite = Default.GetCompositeFont())
			{
				New->CompositeFont = *Composite;
			}
			New->AddToRoot();
			Font = New;
		}
		return Font.Get();
	}
}

FSlateFontInfo GaspHudStyle::Font(float Px, EWeight Weight, float UIScale)
{
	return FSlateFontInfo(GaspHudStyleImpl::HudFont(), FontPx(Px) * UIScale, Weight == EWeight::Bold ? FName(TEXT("Bold")) : FName(TEXT("Medium")));
}

float GaspHudStyle::MeasureWidth(const FString& Str, float Px, EWeight Weight)
{
	if (Str.IsEmpty() || !FEngineFontServices::IsInitialized())
	{
		return 0.f;
	}
	const TSharedPtr<FSlateFontMeasure> Measure = FEngineFontServices::Get().GetFontMeasure();
	return Measure.IsValid() ? (float)Measure->Measure(Str, Font(Px, Weight), 1.f).X : 0.f;
}

float GaspHudStyle::UIScaleFor(const FIntPoint& ScreenSize)
{
	const UUserInterfaceSettings* Settings = GetDefault<UUserInterfaceSettings>();
	return Settings ? Settings->GetDPIScaleBasedOnSize(ScreenSize) : 1.f;
}
