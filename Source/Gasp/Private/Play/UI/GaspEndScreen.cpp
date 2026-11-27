// The end screen (backlog F13). See GaspEndScreen.h.

#include "Play/UI/GaspEndScreen.h"

#include "CanvasItem.h"
#include "Engine/Canvas.h"
#include "Engine/Engine.h"
#include "Engine/Font.h"
#include "Play/Run/GaspRunSubsystem.h"
#include "Sim/GaspHull.h"

TArray<FGaspEndScreenLine> GaspEndScreen::GetLines(EGaspRunEndReason Reason, EGaspInputDevice Device)
{
	using EStyle = FGaspEndScreenLine::EStyle;
	TArray<FGaspEndScreenLine> Lines;
	if (Reason == EGaspRunEndReason::RigLost)
	{
		const FString Depth = FString::FormatAsNumber(FMath::RoundToInt32(-Gasp::Sim::CrushDepthGameAltitude()));
		Lines.Add({ TEXT("The rig is lost"), EStyle::Title });
		Lines.Add({ FString::Printf(TEXT("It sank below crush depth, %s metres down, and the hull gave way."), *Depth), EStyle::Body });
		Lines.Add({ TEXT("There are no saves yet, so the whole run starts over."), EStyle::Body });
	}
	else
	{
		Lines.Add({ TEXT("The run is over"), EStyle::Title });
	}
	// UGaspRunSubsystem::Tick restarts on A, Enter or Space.
	Lines.Add({ Device == EGaspInputDevice::KeyboardMouse ? TEXT("Press Enter to start again.") : TEXT("Press A to start again."), EStyle::Prompt });
	return Lines;
}

UFont* GaspEndScreen::GetFont(FGaspEndScreenLine::EStyle Style)
{
	if (!GEngine)
	{
		return nullptr;
	}
	return Style == FGaspEndScreenLine::EStyle::Title ? GEngine->GetLargeFont() : GEngine->GetMediumFont();
}

float GaspEndScreen::GetScale(FGaspEndScreenLine::EStyle Style)
{
	// The engine's large and medium fonts are the same size, so the title is drawn half as large again.
	return Style == FGaspEndScreenLine::EStyle::Title ? TitleScale : 1.f;
}

FVector2D GaspEndScreen::MeasureLine(const FGaspEndScreenLine& Line)
{
	const UFont* Font = GetFont(Line.Style);
	if (!Font)
	{
		return FVector2D::ZeroVector;
	}
	int32 Width = 0;
	int32 Height = 0;
	Font->GetStringHeightAndWidth(Line.Text, Height, Width);
	return FVector2D(Width, Height) * GetScale(Line.Style);
}

FGaspEndScreenLayout GaspEndScreen::Layout(TConstArrayView<FGaspEndScreenLine> Lines, TConstArrayView<FVector2D> Sizes, const FVector2D& Screen)
{
	FGaspEndScreenLayout Result;
	const int32 Count = FMath::Min(Lines.Num(), Sizes.Num());
	if (Count == 0)
	{
		return Result;
	}

	// Gaps between lines: a wider one under the title and above the prompt.
	auto GapBefore = [&Lines](int32 Index)
	{
		if (Index == 0)
		{
			return 0.f;
		}
		const bool bSection = Lines[Index - 1].Style == FGaspEndScreenLine::EStyle::Title || Lines[Index].Style == FGaspEndScreenLine::EStyle::Prompt;
		return bSection ? SectionGap : LineGap;
	};

	float TextWidth = 0.f;
	float TextHeight = 0.f;
	for (int32 Index = 0; Index < Count; ++Index)
	{
		TextWidth = FMath::Max(TextWidth, (float)Sizes[Index].X);
		TextHeight += GapBefore(Index) + (float)Sizes[Index].Y;
	}

	// Whole pixels, centred on the screen's centre: the panel's width is even when the screen's is, so its centre
	// lands exactly on the centre line.
	const float CentreX = (float)Screen.X * 0.5f;
	const float CentreY = (float)Screen.Y * 0.5f;
	const float HalfWidth = FMath::CeilToFloat(TextWidth * 0.5f) + SidePadding;
	const float HalfHeight = FMath::CeilToFloat(TextHeight * 0.5f) + TopBottomPadding;
	Result.Panel = FBox2D(FVector2D(CentreX - HalfWidth, CentreY - HalfHeight), FVector2D(CentreX + HalfWidth, CentreY + HalfHeight));

	float Y = (float)Result.Panel.Min.Y + TopBottomPadding;
	for (int32 Index = 0; Index < Count; ++Index)
	{
		Y += GapBefore(Index);
		const float Left = FMath::RoundToFloat(CentreX - (float)Sizes[Index].X * 0.5f);
		Result.Lines.Add(FBox2D(FVector2D(Left, Y), FVector2D(Left + Sizes[Index].X, Y + Sizes[Index].Y)));
		Y += (float)Sizes[Index].Y;
	}
	return Result;
}

void GaspEndScreen::Draw(UCanvas& Canvas, EGaspRunEndReason Reason, EGaspInputDevice Device)
{
	const TArray<FGaspEndScreenLine> Lines = GetLines(Reason, Device);
	TArray<FVector2D> Sizes;
	for (const FGaspEndScreenLine& Line : Lines)
	{
		Sizes.Add(MeasureLine(Line));
	}
	const FVector2D Screen(Canvas.ClipX, Canvas.ClipY);
	const FGaspEndScreenLayout Layout = GaspEndScreen::Layout(Lines, Sizes, Screen);

	// Dim the view, then the panel.
	FCanvasTileItem Dim(FVector2D::ZeroVector, Screen, FLinearColor(0.f, 0.f, 0.f, 0.55f));
	Dim.BlendMode = SE_BLEND_Translucent;
	Canvas.DrawItem(Dim);
	FCanvasTileItem Panel(Layout.Panel.Min, Layout.Panel.GetSize(), FLinearColor(0.06f, 0.07f, 0.09f, 0.92f));
	Panel.BlendMode = SE_BLEND_Translucent;
	Canvas.DrawItem(Panel);

	for (int32 Index = 0; Index < Layout.Lines.Num(); ++Index)
	{
		const FGaspEndScreenLine& Line = Lines[Index];
		const FLinearColor Colour = Line.Style == FGaspEndScreenLine::EStyle::Title ? FLinearColor(1.f, 0.82f, 0.70f)
			: Line.Style == FGaspEndScreenLine::EStyle::Prompt ? FLinearColor(0.95f, 0.85f, 0.35f)
			: FLinearColor(0.88f, 0.90f, 0.92f);
		FCanvasTextItem Text(Layout.Lines[Index].Min, FText::FromString(Line.Text), GetFont(Line.Style), Colour);
		Text.Scale = FVector2D(GetScale(Line.Style));
		Canvas.DrawItem(Text);
	}
}
