// The float-test HUD's layout. See GaspHudLayout.h; every number is from docs/ux/hud-spec.md.

#include "Play/UI/GaspHudLayout.h"

#include "Play/Build/GaspBuildPieces.h"
#include "Play/Player/GaspInputDevice.h"
#include "Play/Player/GaspPlayerInput.h"

namespace GaspHudLayoutImpl
{
	using namespace GaspHudStyle;
	using namespace GaspHudLayout;

	const TCHAR* const Minus = TEXT("−");

	FString SignedWhole(int64 Value)
	{
		return FString::Printf(TEXT("%s%s"), Value < 0 ? Minus : TEXT("+"), *FString::FormatAsNumber((int32)FMath::Abs(Value)));
	}

	/** A value to a number of decimals, signed (no minus on a value that rounds to zero), with a thousands comma. */
	FString SignedDecimals(double Value, int32 Decimals)
	{
		const double Scale = FMath::Pow(10.0, (double)Decimals);
		int64 Units = (int64)FMath::RoundToDouble(FMath::Abs(Value) * Scale);
		const bool bNegative = Value < 0.0 && Units != 0;
		const int64 Whole = Units / (int64)Scale;
		const int64 Frac = Units % (int64)Scale;
		FString FracStr = FString::Printf(TEXT("%lld"), Frac);
		while (FracStr.Len() < Decimals)
		{
			FracStr = TEXT("0") + FracStr;
		}
		return FString::Printf(TEXT("%s%s.%s"), bNegative ? Minus : TEXT("+"), *FString::FormatAsNumber((int32)Whole), *FracStr);
	}

	FLinearColor StateColour(EGaspHudLevel Level)
	{
		return Level == EGaspHudLevel::Danger ? DangerText : Level == EGaspHudLevel::Caution ? Amber : Text;
	}

	FLinearColor BarColour(EGaspHudLevel Level)
	{
		return Level == EGaspHudLevel::Danger ? DangerFill : Level == EGaspHudLevel::Caution ? Amber : Text;
	}

	FLinearColor LabelColour(EGaspHudLevel Level)
	{
		return Level == EGaspHudLevel::Ok ? Text2 : StateColour(Level);
	}

	/** Round a width up to an even number, so a centred plate's edges land on whole pixels. */
	float Even(float W)
	{
		float R = FMath::CeilToFloat(W - 0.001f);
		if (FMath::Fmod(R, 2.f) != 0.f)
		{
			R += 1.f;
		}
		return R;
	}

	enum class EGlyph : uint8 { Face, Stick, Shoulder, Dpad, Key, Mouse };
	/** D-pad arms to light. */
	enum EArm : uint8 { ArmNone = 0, ArmUp = 1, ArmDown = 2, ArmLeft = 4, ArmRight = 8 };
	/** The part of a mouse glyph to light (F16). */
	enum class EMousePart : uint8 { None, Left, Right, Wheel };

	/** One item in a row of glyphs and texts, laid out left to right. */
	struct FRunItem
	{
		enum class EKind : uint8 { Gap, Glyph, Text } Kind = EKind::Gap;
		float Gap = 0.f;
		EGlyph Glyph = EGlyph::Face;
		/** The letter on a button, or the name on a keycap. */
		FString Letter;
		uint8 Arms = ArmNone;
		EMousePart MousePart = EMousePart::None;
		FString Str;
		float Px = 16.f;
		FLinearColor Colour = Text;

		static FRunItem MakeGap(float G) { FRunItem I; I.Kind = EKind::Gap; I.Gap = G; return I; }
		static FRunItem MakeGlyph(EGlyph G, const FString& L, uint8 InArms = ArmNone) { FRunItem I; I.Kind = EKind::Glyph; I.Glyph = G; I.Letter = L; I.Arms = InArms; return I; }
		static FRunItem MakeMouse(EMousePart Part) { FRunItem I; I.Kind = EKind::Glyph; I.Glyph = EGlyph::Mouse; I.MousePart = Part; return I; }
		static FRunItem MakeText(const FString& S, float InPx = 16.f) { FRunItem I; I.Kind = EKind::Text; I.Str = S; I.Px = InPx; return I; }
	};

	/** A keycap is as wide as its name needs (14 px bold, 8 px each side), and never narrower than a face button. */
	float KeyCapWidth(const FString& Label)
	{
		return FMath::Max(26.f, FMath::CeilToFloat(MeasureWidth(Label, 14.f, EWeight::Bold) - 0.001f) + 16.f);
	}

	float GlyphWidth(const FRunItem& It)
	{
		switch (It.Glyph)
		{
		case EGlyph::Shoulder: return 38.f;
		case EGlyph::Key: return KeyCapWidth(It.Letter);
		case EGlyph::Mouse: return 20.f;
		default: return 26.f;
		}
	}

	/** Between two glyphs for one control (LB and RB, R and F): the spec's 12 px, so their letters keep it too. */
	inline constexpr float GlyphPairGap = 12.f;

	/** The glyph for one keyboard or mouse key (F16). */
	FRunItem KeyGlyph(const FKey& Key)
	{
		if (Key == EKeys::LeftMouseButton) { return FRunItem::MakeMouse(EMousePart::Left); }
		if (Key == EKeys::RightMouseButton) { return FRunItem::MakeMouse(EMousePart::Right); }
		if (Key == EKeys::MouseScrollUp || Key == EKeys::MouseScrollDown || Key == EKeys::MouseWheelAxis) { return FRunItem::MakeMouse(EMousePart::Wheel); }
		if (Key.IsMouseButton() || Key == EKeys::Mouse2D || Key == EKeys::MouseX || Key == EKeys::MouseY) { return FRunItem::MakeMouse(EMousePart::None); }
		return FRunItem::MakeGlyph(EGlyph::Key, GaspInputDevice::KeyCapLabel(Key));
	}

	/** The glyphs the HUD shows for a control on a device. The gamepad's are F12's, unchanged. */
	TArray<FRunItem> ControlGlyphs(EGaspControl Control, EGaspInputDevice Device)
	{
		if (Device == EGaspInputDevice::KeyboardMouse)
		{
			// The ten number keys as one keycap, "1â0", rather than ten.
			if (Control == EGaspControl::PickPiece)
			{
				return { FRunItem::MakeGlyph(EGlyph::Key, TEXT("1–0")) };
			}
			TArray<FRunItem> Items;
			for (const FKey& Key : GaspKeyboard::KeysFor(Control))
			{
				if (Items.Num() > 0)
				{
					Items.Add(FRunItem::MakeGap(GlyphPairGap));
				}
				Items.Add(KeyGlyph(Key));
			}
			return Items;
		}
		switch (Control)
		{
		case EGaspControl::Move: return { FRunItem::MakeGlyph(EGlyph::Stick, TEXT("L")) };
		case EGaspControl::Jump: return { FRunItem::MakeGlyph(EGlyph::Face, TEXT("A")) };
		case EGaspControl::Crouch: return { FRunItem::MakeGlyph(EGlyph::Face, TEXT("B")) };
		case EGaspControl::Use: return { FRunItem::MakeGlyph(EGlyph::Face, TEXT("X")) };
		case EGaspControl::Place: return { FRunItem::MakeGlyph(EGlyph::Shoulder, TEXT("RT")) };
		case EGaspControl::Remove: return { FRunItem::MakeGlyph(EGlyph::Shoulder, TEXT("LT")) };
		case EGaspControl::Turn: return { FRunItem::MakeGlyph(EGlyph::Shoulder, TEXT("LB")), FRunItem::MakeGap(GlyphPairGap), FRunItem::MakeGlyph(EGlyph::Shoulder, TEXT("RB")) };
		case EGaspControl::Pieces: return { FRunItem::MakeGlyph(EGlyph::Face, TEXT("Y")) };
		case EGaspControl::PutAway: return { FRunItem::MakeGlyph(EGlyph::Dpad, FString(), ArmDown) };
		case EGaspControl::Reactor: return { FRunItem::MakeGlyph(EGlyph::Dpad, FString(), ArmUp | ArmDown) };
		case EGaspControl::Burner: return { FRunItem::MakeGlyph(EGlyph::Shoulder, TEXT("RT")) };
		case EGaspControl::Vent: return { FRunItem::MakeGlyph(EGlyph::Shoulder, TEXT("LT")) };
		case EGaspControl::Ballast: return { FRunItem::MakeGlyph(EGlyph::Shoulder, TEXT("LB")) };
		case EGaspControl::Hold: return { FRunItem::MakeGlyph(EGlyph::Face, TEXT("Y")) };
		case EGaspControl::HoldMode: return { FRunItem::MakeGlyph(EGlyph::Face, TEXT("X")) };
		case EGaspControl::HoldTarget: return { FRunItem::MakeGlyph(EGlyph::Stick, TEXT("L")) };
		case EGaspControl::Look: return { FRunItem::MakeGlyph(EGlyph::Stick, TEXT("R")) };
		case EGaspControl::Zoom: return { FRunItem::MakeGlyph(EGlyph::Shoulder, TEXT("RB")) };
		case EGaspControl::Stand: return { FRunItem::MakeGlyph(EGlyph::Face, TEXT("B")) };
		case EGaspControl::Grapple: return { FRunItem::MakeGlyph(EGlyph::Face, TEXT("A")) };
		case EGaspControl::Reel: return { FRunItem::MakeGlyph(EGlyph::Dpad, FString(), ArmRight) };
		case EGaspControl::Cut: return { FRunItem::MakeGlyph(EGlyph::Dpad, FString(), ArmLeft) };
		// F19: the left stick clicked, and the left stick pushed left or right (its sides lit).
		case EGaspControl::EngineThrottle: return { FRunItem::MakeGlyph(EGlyph::Stick, TEXT("L3")) };
		case EGaspControl::EngineTurn: return { FRunItem::MakeGlyph(EGlyph::Stick, TEXT("L"), ArmLeft | ArmRight) };
		default: return {};
		}
	}

	/** A row of controls with their labels: glyphs, 12 px, label, and Spacing between entries. */
	struct FControlEntry { EGaspControl Control; const TCHAR* Label; };
	TArray<FRunItem> ControlRow(TConstArrayView<FControlEntry> Entries, EGaspInputDevice Device, float Spacing)
	{
		TArray<FRunItem> Items;
		for (int32 I = 0; I < Entries.Num(); ++I)
		{
			// A control the device has no key for (the number keys on a gamepad) is left out.
			const TArray<FRunItem> Glyphs = ControlGlyphs(Entries[I].Control, Device);
			if (Glyphs.IsEmpty())
			{
				continue;
			}
			if (!Items.IsEmpty())
			{
				Items.Add(FRunItem::MakeGap(Spacing));
			}
			Items.Append(Glyphs);
			Items.Add(FRunItem::MakeGap(12.f));
			Items.Add(FRunItem::MakeText(Entries[I].Label));
		}
		return Items;
	}

	/** The helm card's rows (F12, with F10's tow row added in F16). */
	const TArray<TArray<FControlEntry>>& CardRows()
	{
		static const TArray<TArray<FControlEntry>> Rows = {
			{ { EGaspControl::Reactor, TEXT("Reactor") }, { EGaspControl::Burner, TEXT("Burner") }, { EGaspControl::Vent, TEXT("Vent") }, { EGaspControl::Ballast, TEXT("Dump ballast") } },
			{ { EGaspControl::Hold, TEXT("Altitude hold") }, { EGaspControl::HoldMode, TEXT("Hold mode") }, { EGaspControl::HoldTarget, TEXT("Hold target") } },
			// F19: the engine's throttle and steering share the camera's row, so the card keeps its four rows.
			{ { EGaspControl::Look, TEXT("Look") }, { EGaspControl::Zoom, TEXT("Zoom") }, { EGaspControl::EngineThrottle, TEXT("Engine") },
				{ EGaspControl::EngineTurn, TEXT("Steer") }, { EGaspControl::Stand, TEXT("Stand up") } },
			{ { EGaspControl::Grapple, TEXT("Grapple") }, { EGaspControl::Reel, TEXT("Reel in") }, { EGaspControl::Cut, TEXT("Cut the line") } },
		};
		return Rows;
	}

	/** The on-foot card's rows (F17): every on-foot action. */
	const TArray<TArray<FControlEntry>>& FootCardRows()
	{
		static const TArray<TArray<FControlEntry>> Rows = {
			{ { EGaspControl::Move, TEXT("Move") }, { EGaspControl::Look, TEXT("Look") }, { EGaspControl::Jump, TEXT("Jump") }, { EGaspControl::Crouch, TEXT("Crouch") } },
			{ { EGaspControl::Use, TEXT("Use") }, { EGaspControl::Pieces, TEXT("Build wheel") }, { EGaspControl::PickPiece, TEXT("Pick a piece") } },
			{ { EGaspControl::Place, TEXT("Place") }, { EGaspControl::Remove, TEXT("Remove") }, { EGaspControl::Turn, TEXT("Turn") }, { EGaspControl::PutAway, TEXT("Put the tool away") } },
		};
		return Rows;
	}

	/** The build hint's legend (F12). */
	TConstArrayView<FControlEntry> LegendEntries()
	{
		static const FControlEntry Entries[] = {
			{ EGaspControl::Place, TEXT("Place") }, { EGaspControl::Remove, TEXT("Remove") }, { EGaspControl::Turn, TEXT("Turn") },
			{ EGaspControl::Pieces, TEXT("Pieces") }, { EGaspControl::PutAway, TEXT("Put away") },
		};
		return Entries;
	}

	const EGaspInputDevice BothDevices[] = { EGaspInputDevice::Gamepad, EGaspInputDevice::KeyboardMouse };

	class FBuilder
	{
	public:
		FGaspHudFrame Frame;
		float W = DesignWidth;
		float H = DesignHeight;
		float CX = CentreX;
		float CY = DesignHeight * 0.5f;
		/** Whose keys the glyphs show (F16). */
		EGaspInputDevice Device = EGaspInputDevice::Gamepad;

		explicit FBuilder(const FVector2f& Screen)
		{
			Frame.Screen = Screen;
			W = Screen.X;
			H = Screen.Y;
			CX = W * 0.5f;
			CY = H * 0.5f;
		}

		int32 Plate(const FString& Id, float X, float Y, float PW, float PH, const FLinearColor& Fill = GaspHudStyle::Plate, bool bCentred = false)
		{
			FGaspHudPlate& P = Frame.Plates.AddDefaulted_GetRef();
			P.Id = Id;
			P.Rect = FBox2f(FVector2f(X, Y), FVector2f(X + PW, Y + PH));
			P.Fill = Fill;
			P.bCentred = bCentred;
			Frame.Order.Add({ FGaspHudFrame::EOp::Plate, Frame.Plates.Num() - 1 });
			return Frame.Plates.Num() - 1;
		}

		/** A state's border: caution 2 px amber; danger 3 px red. */
		void StateBorder(int32 PlateIndex, EGaspHudLevel Level, float Pulse)
		{
			FGaspHudPlate& P = Frame.Plates[PlateIndex];
			if (Level == EGaspHudLevel::Caution)
			{
				P.BorderWidth = CautionBorderWidth;
				P.Border = Amber;
			}
			else if (Level == EGaspHudLevel::Danger)
			{
				P.BorderWidth = DangerBorderWidth;
				P.Border = DangerEdge;
				P.Border.A *= Pulse;
			}
		}

		/** A text in a slot. Align: -1 left, 0 centre, 1 right. SlotW <= 0 sizes the slot to the longer of the text and
		 *  Longest (rounded up). */
		int32 TextAt(const FString& Id, const FString& Str, float X, float Y, float Px, EWeight Weight, const FLinearColor& Colour,
			float SlotW = 0.f, int32 Align = -1, int32 PlateIndex = INDEX_NONE, const FString& Longest = FString(), bool bIcon = false)
		{
			FGaspHudText& T = Frame.Texts.AddDefaulted_GetRef();
			T.Id = Id;
			T.Str = Str;
			T.Longest = Longest.IsEmpty() ? Str : Longest;
			T.Px = Px;
			T.Weight = Weight;
			T.Colour = Colour;
			T.Width = MeasureWidth(Str, Px, Weight);
			T.LongestWidth = T.Longest == Str ? T.Width : MeasureWidth(T.Longest, Px, Weight);
			const float Slot = SlotW > 0.f ? SlotW : FMath::CeilToFloat(FMath::Max(T.Width, T.LongestWidth) - 0.001f);
			T.Slot = FBox2f(FVector2f(X, Y), FVector2f(X + Slot, Y + LineHeight(Px)));
			T.DrawX = Align < 0 ? X : Align == 0 ? X + (Slot - T.Width) * 0.5f : X + Slot - T.Width;
			T.Plate = PlateIndex;
			T.bIcon = bIcon;
			Frame.Order.Add({ FGaspHudFrame::EOp::Text, Frame.Texts.Num() - 1 });
			return Frame.Texts.Num() - 1;
		}

		FGaspHudShape& Shape(const FString& Id, FGaspHudShape::EKind Kind, const FLinearColor& Colour)
		{
			FGaspHudShape& S = Frame.Shapes.AddDefaulted_GetRef();
			S.Id = Id;
			S.Kind = Kind;
			S.Colour = Colour;
			Frame.Order.Add({ FGaspHudFrame::EOp::Shape, Frame.Shapes.Num() - 1 });
			return S;
		}

		void Rect(const FString& Id, float X, float Y, float RW, float RH, float Radius, const FLinearColor& Colour)
		{
			if (RW <= 0.f || RH <= 0.f)
			{
				return;
			}
			FGaspHudShape& S = Shape(Id, FGaspHudShape::EKind::RoundRect, Colour);
			S.A = FVector2f(X, Y);
			S.B = FVector2f(RW, RH);
			S.Radius = FMath::Min(Radius, FMath::Min(RW, RH) * 0.5f);
		}

		void Line(const FString& Id, const FVector2f& A, const FVector2f& B, float Thickness, const FLinearColor& Colour)
		{
			FGaspHudShape& S = Shape(Id, FGaspHudShape::EKind::Line, Colour);
			S.A = A;
			S.B = B;
			S.Thickness = Thickness;
		}

		void Triangle(const FString& Id, const FVector2f& A, const FVector2f& B, const FVector2f& C, const FLinearColor& Colour)
		{
			FGaspHudShape& S = Shape(Id, FGaspHudShape::EKind::Triangle, Colour);
			S.A = A;
			S.B = B;
			S.C = C;
		}

		void Annulus(const FString& Id, const FVector2f& Centre, float Inner, float Outer, const FLinearColor& Colour)
		{
			FGaspHudShape& S = Shape(Id, FGaspHudShape::EKind::Annulus, Colour);
			S.A = Centre;
			S.Radius = Inner;
			S.Radius2 = Outer;
		}

		void Ellipse(const FString& Id, const FVector2f& Centre, const FVector2f& Radii, float Thickness, const FLinearColor& Colour)
		{
			FGaspHudShape& S = Shape(Id, FGaspHudShape::EKind::Ellipse, Colour);
			S.A = Centre;
			S.B = Radii;
			S.Thickness = Thickness;
		}

		/** A bar: the track, then the fill from the left. */
		void Bar(const FString& Id, float X, float Y, double Fraction, const FLinearColor& Fill)
		{
			Rect(Id + TEXT(".track"), X, Y, 112.f, 6.f, 3.f, Track);
			const float FillW = FMath::RoundToFloat(112.f * (float)FMath::Clamp(Fraction, 0.0, 1.0));
			Rect(Id, X, Y, FillW, 6.f, 3.f, Fill);
		}

		/** Suit temperature: a 0-50 C scale, the 10-40 C band lighter, a 2 x 12 tick at the temperature. */
		void TemperatureBar(const FString& Id, float X, float Y, double Celsius, EGaspHudLevel Level)
		{
			auto ToX = [X](double C) { return X + FMath::RoundToFloat(112.f * (float)FMath::Clamp(C, 0.0, 50.0) / 50.f); };
			Rect(Id + TEXT(".track"), X, Y, 112.f, 6.f, 3.f, Track);
			Rect(Id + TEXT(".band"), ToX(10.0), Y, ToX(40.0) - ToX(10.0), 6.f, 0.f, ComfortBand);
			Rect(Id, ToX(Celsius) - 1.f, Y - 3.f, 2.f, 12.f, 1.f, BarColour(Level));
		}

		/** A button glyph at a top-left corner; its letter is an icon text. Returns its width. */
		float Glyph(const FString& Id, const FRunItem& It, float X, float Y)
		{
			const EGlyph Kind = It.Glyph;
			const uint8 Arms = It.Arms;
			const float GW = GlyphWidth(It);
			const FVector2f Centre(X + 13.f, Y + 13.f);
			switch (Kind)
			{
			case EGlyph::Face:
			case EGlyph::Stick:
				Annulus(Id + TEXT(".fill"), Centre, 0.f, 11.5f, GlyphFill);
				Annulus(Id + TEXT(".edge"), Centre, 11.5f, 13.f, GlyphEdge);
				if (Kind == EGlyph::Stick)
				{
					Annulus(Id + TEXT(".stick"), Centre, 8.f, 9.f, Hex(0xFFFFFF, 0.28f));
					// F19: a stick pushed one way lights a tick on that side, outside the letter.
					if (Arms & ArmLeft) { Rect(Id + TEXT(".left"), X + 2.5f, Y + 10.f, 3.f, 6.f, 1.f, Text); }
					if (Arms & ArmRight) { Rect(Id + TEXT(".right"), X + 20.5f, Y + 10.f, 3.f, 6.f, 1.f, Text); }
				}
				break;
			case EGlyph::Shoulder:
				Rect(Id + TEXT(".edge"), X, Y, GW, 26.f, 7.75f, GlyphEdge);
				Rect(Id + TEXT(".fill"), X + 1.5f, Y + 1.5f, GW - 3.f, 23.f, 6.25f, GlyphFill);
				break;
			case EGlyph::Key:
				// A keycap (F16): squarer than a shoulder button, as wide as its name.
				Rect(Id + TEXT(".edge"), X, Y, GW, 26.f, 4.f, GlyphEdge);
				Rect(Id + TEXT(".fill"), X + 1.5f, Y + 1.5f, GW - 3.f, 23.f, 2.5f, GlyphFill);
				break;
			case EGlyph::Mouse:
				// A mouse seen from above (F16): the body, the line between the buttons, and the part used lit.
				Rect(Id + TEXT(".edge"), X, Y, GW, 26.f, 10.f, GlyphEdge);
				Rect(Id + TEXT(".fill"), X + 1.5f, Y + 1.5f, GW - 3.f, 23.f, 8.5f, GlyphFill);
				Rect(Id + TEXT(".split"), X + 1.5f, Y + 11.f, GW - 3.f, 1.5f, 0.f, GlyphEdge);
				Rect(Id + TEXT(".gap"), X + 9.25f, Y + 1.5f, 1.5f, 9.5f, 0.f, GlyphEdge);
				if (It.MousePart == EMousePart::Left) { Rect(Id + TEXT(".left"), X + 3.5f, Y + 3.5f, 4.5f, 6.f, 1.f, Text); }
				if (It.MousePart == EMousePart::Right) { Rect(Id + TEXT(".right"), X + 12.f, Y + 3.5f, 4.5f, 6.f, 1.f, Text); }
				if (It.MousePart == EMousePart::Wheel) { Rect(Id + TEXT(".wheel"), X + 8.5f, Y + 3.f, 3.f, 7.f, 1.5f, Text); }
				break;
			case EGlyph::Dpad:
				// A plus: the vertical bar, then the two side arms, so no part is drawn twice.
				Rect(Id + TEXT(".edge.v"), X + 8.25f, Y + 0.25f, 9.5f, 25.5f, 1.f, GlyphEdge);
				Rect(Id + TEXT(".edge.l"), X + 0.25f, Y + 8.25f, 8.f, 9.5f, 1.f, GlyphEdge);
				Rect(Id + TEXT(".edge.r"), X + 17.75f, Y + 8.25f, 8.f, 9.5f, 1.f, GlyphEdge);
				Rect(Id + TEXT(".fill.v"), X + 9.75f, Y + 1.75f, 6.5f, 22.5f, 0.f, GlyphFill);
				Rect(Id + TEXT(".fill.h"), X + 1.75f, Y + 9.75f, 22.5f, 6.5f, 0.f, GlyphFill);
				if (Arms & ArmUp) { Rect(Id + TEXT(".up"), X + 10.f, Y + 2.f, 6.f, 7.f, 1.f, Text); }
				if (Arms & ArmDown) { Rect(Id + TEXT(".down"), X + 10.f, Y + 17.f, 6.f, 7.f, 1.f, Text); }
				if (Arms & ArmLeft) { Rect(Id + TEXT(".left"), X + 2.f, Y + 10.f, 7.f, 6.f, 1.f, Text); }
				if (Arms & ArmRight) { Rect(Id + TEXT(".right"), X + 17.f, Y + 10.f, 7.f, 6.f, 1.f, Text); }
				break;
			}
			if (!It.Letter.IsEmpty())
			{
				TextAt(Id + TEXT(".letter"), It.Letter, X, Y + (26.f - LineHeight(14.f)) * 0.5f, 14.f, EWeight::Bold, Text, GW, 0, INDEX_NONE, FString(), true);
			}
			return GW;
		}

		float RunWidth(const TArray<FRunItem>& Items) const
		{
			float Sum = 0.f;
			for (const FRunItem& It : Items)
			{
				switch (It.Kind)
				{
				case FRunItem::EKind::Gap: Sum += It.Gap; break;
				case FRunItem::EKind::Glyph: Sum += GlyphWidth(It); break;
				case FRunItem::EKind::Text: Sum += FMath::CeilToFloat(MeasureWidth(It.Str, It.Px, EWeight::Medium) - 0.001f); break;
				}
			}
			return Sum;
		}

		/** Lays a run out from (X, Y), Y the top of its text line; glyphs centre on the line. */
		void Run(const FString& IdBase, const TArray<FRunItem>& Items, float X, float Y, int32 PlateIndex)
		{
			float At = X;
			int32 N = 0;
			for (const FRunItem& It : Items)
			{
				if (It.Kind == FRunItem::EKind::Gap)
				{
					At += It.Gap;
					continue;
				}
				const FString Id = FString::Printf(TEXT("%s.%d"), *IdBase, N++);
				if (It.Kind == FRunItem::EKind::Glyph)
				{
					At += Glyph(Id, It, At, Y + (LineHeight(It.Px) - 26.f) * 0.5f);
				}
				else
				{
					const int32 T = TextAt(Id, It.Str, At, Y, It.Px, EWeight::Medium, It.Colour, 0.f, -1, PlateIndex);
					At += Frame.Texts[T].Slot.GetSize().X;
				}
			}
		}

		/** A centred plate holding one run: 16 px sides, 10 px top and bottom, width rounded up to even. */
		int32 SentencePlate(const FString& Id, const TArray<FRunItem>& Items, float Y, float Px, const FLinearColor& Fill = GaspHudStyle::Plate)
		{
			const float Inner = RunWidth(Items);
			const float PW = Even(Inner + 2.f * PadSide);
			const float PH = LineHeight(Px) + 2.f * PadTopBottom;
			const float X = CX - PW * 0.5f;
			const int32 P = Plate(Id, X, Y, PW, PH, Fill, true);
			Run(Id, Items, X + PadSide + (PW - 2.f * PadSide - Inner) * 0.5f, Y + PadTopBottom, P);
			return P;
		}

		// --- Elements ----------------------------------------------------------------------------------------------

		/** The attitude glyph, 64 x 31 at its top-left: grey wings fixed to the screen, a white bar for the deck turned
		 *  by roll x3 (right side down turns it clockwise) and raised 2 px per degree of bow-up pitch, both clamped at
		 *  10 degrees, with a 6 px mast. The raise is also held to the room left in the glyph's 31 px box at that roll,
		 *  so the bar and mast never leave the box, and so never the plate (Steve, 2026-11-26). */
		void Attitude(const FString& Id, float X, float Y, double Roll, double Pitch)
		{
			const float GY = Y + 15.5f;
			const FVector2f Mid(X + 32.f, GY);
			Line(Id + TEXT(".wingL"), FVector2f(X, GY), FVector2f(X + 14.f, GY), 2.f, Text2);
			Line(Id + TEXT(".wingR"), FVector2f(X + 50.f, GY), FVector2f(X + 64.f, GY), 2.f, Text2);
			Annulus(Id + TEXT(".dot"), Mid, 0.f, 2.f, Text2);
			const float Angle = FMath::DegreesToRadians(3.f * (float)FMath::Clamp(Roll, -10.0, 10.0));
			// How far the turned bar (3 px thick, 44 long) and the mast (2 px thick, 6 long) reach above and below the
			// bar's centre; the raise keeps both inside the box (half its height, 15.5 px, each way).
			const float S = FMath::Abs(FMath::Sin(Angle)), C = FMath::Abs(FMath::Cos(Angle));
			const float BarReach = 22.f * S + 1.5f * C;
			const float UpReach = FMath::Max(BarReach, 6.f * C + 1.f * S);
			const float Raise = FMath::Clamp(2.f * (float)FMath::Clamp(Pitch, -10.0, 10.0), -(15.5f - BarReach), 15.5f - UpReach);
			const FVector2f Centre(Mid.X, Mid.Y - Raise);
			const FVector2f Along(FMath::Cos(Angle), FMath::Sin(Angle));
			const FVector2f Up(Along.Y, -Along.X);
			Line(Id, Centre - Along * 22.f, Centre + Along * 22.f, 3.f, Text);
			Line(Id + TEXT(".mast"), Centre, Centre + Up * 6.f, 2.f, Text);
		}

		/** Element 1: the instrument on foot. */
		float Instrument(const FGaspHudView& V)
		{
			const float PW = 266.f, PH = 52.f, X = CX - PW * 0.5f, Y = PadTopBottom;
			const int32 P = Plate(TEXT("instrument"), X, Y, PW, PH, GaspHudStyle::Plate, true);
			StateBorder(P, V.InstrumentLevel, V.DangerPulse);
			const FLinearColor Col = StateColour(V.InstrumentLevel);
			if (FMath::Abs(V.Climb) > 0.05)
			{
				const float AX = X + 16.f, AY = Y + 21.f;
				if (V.Climb > 0.0)
				{
					Triangle(TEXT("instrument.arrow"), FVector2f(AX + 6.f, AY), FVector2f(AX + 12.f, AY + 10.f), FVector2f(AX, AY + 10.f), Col);
				}
				else
				{
					Triangle(TEXT("instrument.arrow"), FVector2f(AX, AY), FVector2f(AX + 12.f, AY), FVector2f(AX + 6.f, AY + 10.f), Col);
				}
			}
			TextAt(TEXT("instrument.altitude"), FormatAltitudeWhole(V.Altitude), X + 36.f, Y + 10.f, 26.f, EWeight::Bold, Col, 117.f, 1, P,
				FString::Printf(TEXT("%s2,500 m"), Minus));
			const float DX = X + 36.f + 117.f + 16.f;
			Rect(TEXT("instrument.divider"), DX, Y + 12.f, 1.f, PH - 24.f, 0.f, Divider);
			Attitude(TEXT("instrument.attitude"), DX + 17.f, Y + 10.f, V.RollDegrees, V.PitchDegrees);
			return Y + PH;
		}

		/** Element 8: the helm instrument. */
		float HelmInstrument(const FGaspHudView& V)
		{
			const float PW = 16.f + 140.f + 24.f + 132.f + 24.f + 140.f + 24.f + 64.f + 16.f;
			const float X = CX - PW * 0.5f, Y = PadTopBottom;
			const float CapY = Y + 10.f, ValY = CapY + LineHeight(14.f) + 12.f, SenY = ValY + LineHeight(26.f) + 12.f;
			const float PH = SenY + LineHeight(16.f) + 10.f - Y;
			const int32 P = Plate(TEXT("helm.instrument"), X, Y, PW, PH, GaspHudStyle::Plate, true);
			StateBorder(P, V.InstrumentLevel, V.DangerPulse);
			const bool bDanger = V.InstrumentLevel == EGaspHudLevel::Danger;
			const FLinearColor Caption = bDanger ? DangerText : Text2;
			const FString LongAlt = FString::Printf(TEXT("%s2,500.0 m"), Minus);
			struct FColumn { const TCHAR* Key; const TCHAR* Caption; FString Value; float SlotW; FString Longest; FLinearColor Colour; };
			const FColumn Columns[] = {
				{ TEXT("altitude"), TEXT("Altitude"), FormatAltitudeTenths(V.Altitude), 140.f, LongAlt, StateColour(V.InstrumentLevel) },
				{ TEXT("climb"), TEXT("Climb"), FormatClimb(V.Climb), 132.f, FString::Printf(TEXT("%s9.99 m/s"), Minus), bDanger ? DangerText : Text },
				{ TEXT("target"), TEXT("Hold target"), FormatAltitudeTenths(V.HoldTarget), 140.f, LongAlt, bDanger ? DangerText : V.bHoldOn ? Text : Text2 },
			};
			float At = X + 16.f;
			for (const FColumn& C : Columns)
			{
				TextAt(FString::Printf(TEXT("helm.%s.caption"), C.Key), C.Caption, At, CapY, 14.f, EWeight::Medium, Caption, C.SlotW, -1, P);
				TextAt(FString::Printf(TEXT("helm.%s.value"), C.Key), C.Value, At, ValY, 26.f, EWeight::Bold, C.Colour, C.SlotW, -1, P, C.Longest);
				At += C.SlotW + 24.f;
			}
			TextAt(TEXT("helm.attitude.caption"), TEXT("Attitude"), At, CapY, 14.f, EWeight::Medium, Caption, 64.f, -1, P);
			Attitude(TEXT("helm.attitude"), At, ValY, V.RollDegrees, V.PitchDegrees);
			const FLinearColor SentenceColour = bDanger ? DangerText : V.bHoldOn ? Cyan : Text;
			TextAt(TEXT("helm.hold.sentence"), V.HoldSentence, X + 16.f, SenY, 16.f, EWeight::Medium, SentenceColour, PW - 32.f, -1, P,
				HoldSentence(true, TEXT("economy"), 10.0));
			return Y + PH;
		}

		/** Element 10: a controls card, the helm's (seated) or the on-foot one (F17), under the top instrument. Sized for
		 *  the wider of the two devices' rows and titles, so it keeps its size when the player swaps between the gamepad
		 *  and the keyboard. */
		float ControlsCard(float Top, bool bSeatedCard)
		{
			const TArray<TArray<FControlEntry>>& Rows = bSeatedCard ? CardRows() : FootCardRows();
			auto TitleFor = [bSeatedCard](EGaspInputDevice Each) { return bSeatedCard ? CardTitle(Each) : FootCardTitle(Each); };
			const FString IdBase = bSeatedCard ? TEXT("helm.card") : TEXT("foot.card");
			TArray<TArray<FRunItem>> Runs;
			float Inner = 0.f;
			for (const EGaspInputDevice Each : BothDevices)
			{
				for (const TArray<FControlEntry>& Row : Rows)
				{
					const TArray<FRunItem> Items = ControlRow(Row, Each, 24.f);
					Inner = FMath::Max(Inner, RunWidth(Items));
					if (Each == Device)
					{
						Runs.Add(Items);
					}
				}
				Inner = FMath::Max(Inner, FMath::CeilToFloat(MeasureWidth(TitleFor(Each), 16.f, EWeight::Medium) - 0.001f));
			}
			const FString Title = TitleFor(Device);
			const float TitleW = FMath::CeilToFloat(MeasureWidth(Title, 16.f, EWeight::Medium) - 0.001f);
			const float PW = Even(Inner + 32.f);
			const float RowH = 26.f;
			const float PH = 10.f + LineHeight(16.f) + Runs.Num() * (12.f + RowH) + 10.f;
			const float X = CX - PW * 0.5f;
			const int32 P = Plate(IdBase, X, Top, PW, PH, GaspHudStyle::Plate, true);
			TextAt(IdBase + TEXT(".title"), Title, CX - TitleW * 0.5f, Top + 10.f, 16.f, EWeight::Medium, Text2, TitleW, 0, P);
			for (int32 I = 0; I < Runs.Num(); ++I)
			{
				Run(FString::Printf(TEXT("%s.row%d"), *IdBase, I + 1), Runs[I], X + 16.f,
					Top + 10.f + LineHeight(16.f) + 12.f + I * (RowH + 12.f) + (RowH - LineHeight(16.f)) * 0.5f, P);
			}
			return Top + PH;
		}

		/** Element 5: warnings stacked from a top, 8 px apart. */
		void Warnings(const FGaspHudView& V, float Top)
		{
			float Y = Top;
			for (int32 I = 0; I < V.Warnings.Num(); ++I)
			{
				const FGaspShownWarning& Wn = V.Warnings[I];
				const bool bDanger = Wn.Level == EGaspHudLevel::Danger;
				FRunItem Item = FRunItem::MakeText(Wn.Sentence, 18.f);
				Item.Colour = bDanger ? DangerText : Amber;
				const FString Id = FString::Printf(TEXT("warning.%d"), I + 1);
				const int32 P = SentencePlate(Id, { Item }, Y, 18.f);
				FGaspHudPlate& Pl = Frame.Plates[P];
				if (bDanger)
				{
					StateBorder(P, EGaspHudLevel::Danger, V.DangerPulse);
				}
				else
				{
					Pl.StripeWidth = CautionStripeWidth;
					Pl.Stripe = Amber;
				}
				Y = Pl.Rect.Max.Y + PlateGap;
			}
		}

		/** Element 2: the crosshair, a dot or (on something usable) a ring. */
		void Crosshair(bool bUsable)
		{
			const FVector2f C(CX, CY);
			if (bUsable)
			{
				Annulus(TEXT("crosshair.outline"), C, 4.f, 5.f, CrosshairOutline);
				Annulus(TEXT("crosshair"), C, 2.f, 4.f, Text);
			}
			else
			{
				Annulus(TEXT("crosshair.outline"), C, 0.f, 3.f, CrosshairOutline);
				Annulus(TEXT("crosshair"), C, 0.f, 2.f, Text);
			}
		}

		/** Element 3: the use prompt, its bottom at Bottom. Without bUse (F18: a pipe or tank that only says what is in
		 *  it) the sentence shows alone, with no button before it. */
		void Prompt(const FString& Str, float Bottom, bool bUse = true)
		{
			const float PH = LineHeight(18.f) + 20.f;
			TArray<FRunItem> Items;
			if (bUse)
			{
				Items = ControlGlyphs(EGaspControl::Use, Device);
				Items.Add(FRunItem::MakeGap(12.f));
			}
			Items.Add(FRunItem::MakeText(Str, 18.f));
			// F18: a sentence too wide for the room beside the vitals panel goes up above it instead.
			if (const FGaspHudPlate* VitalsPlate = Frame.FindPlate(TEXT("vitals")))
			{
				const float PW = Even(RunWidth(Items) + 2.f * PadSide);
				if (CX - PW * 0.5f < VitalsPlate->Rect.Max.X + PlateGap)
				{
					Bottom = FMath::Min(Bottom, VitalsPlate->Rect.Min.Y - PlateGap);
				}
			}
			SentencePlate(TEXT("prompt"), Items, Bottom - PH, 18.f);
		}

		/** Element 4: the vitals panel, bottom left. */
		void Vitals(const FGaspHudView& V)
		{
			const int32 N = V.Vitals.Num();
			if (N == 0)
			{
				return;
			}
			const float RowH = LineHeight(16.f);
			const float PW = 296.f, PH = 20.f + N * RowH + (N - 1) * 12.f;
			const float X = PadSide, Y = H - PadTopBottom - PH;
			const int32 P = Plate(TEXT("vitals"), X, Y, PW, PH);
			for (int32 I = 0; I < N; ++I)
			{
				const FGaspHudVitalRow& R = V.Vitals[I];
				const FString Key = R.Label.ToLower();
				const float RY = Y + 10.f + I * (RowH + 12.f);
				TextAt(FString::Printf(TEXT("vitals.%s.label"), *Key), R.Label, X + 16.f, RY, 16.f, EWeight::Medium, LabelColour(R.Level), 64.f, -1, P, TEXT("Battery"));
				const float BX = X + 16.f + 64.f + 12.f;
				if (R.bTemperature)
				{
					TemperatureBar(FString::Printf(TEXT("vitals.%s.bar"), *Key), BX, RY + 7.f, R.Celsius, R.Level);
				}
				else
				{
					Bar(FString::Printf(TEXT("vitals.%s.bar"), *Key), BX, RY + 7.f, R.Fraction, BarColour(R.Level));
				}
				TextAt(FString::Printf(TEXT("vitals.%s.value"), *Key), R.Value, BX + 112.f + 12.f, RY, 16.f, EWeight::Bold, StateColour(R.Level), 60.f, 1, P, R.Longest);
			}
		}

		/** Element 9: the helm's systems panel, bottom right. */
		void Systems(const FGaspHudView& V)
		{
			const int32 N = V.Systems.Num();
			if (N == 0)
			{
				return;
			}
			const float RowH = LineHeight(16.f);
			const float PW = 396.f, PH = 20.f + N * RowH + (N - 1) * 12.f;
			const float X = W - PadSide - PW, Y = H - PadTopBottom - PH;
			const int32 P = Plate(TEXT("helm.systems"), X, Y, PW, PH);
			for (int32 I = 0; I < N; ++I)
			{
				const FGaspHudSystemRow& R = V.Systems[I];
				const FString Key = R.Label.Replace(TEXT(" "), TEXT("")).ToLower();
				const float RY = Y + 10.f + I * (RowH + 12.f);
				TextAt(FString::Printf(TEXT("helm.%s.label"), *Key), R.Label, X + 16.f, RY, 16.f, EWeight::Medium, LabelColour(R.Level), 112.f, -1, P, TEXT("Burner oxygen"));
				const bool bAuto = R.Owner == TEXT("auto");
				if (R.Fraction.IsSet())
				{
					Bar(FString::Printf(TEXT("helm.%s.bar"), *Key), X + 140.f, RY + 7.f, R.Fraction.GetValue(), bAuto && R.Level == EGaspHudLevel::Ok ? Cyan : BarColour(R.Level));
				}
				// A row without a bar (ballast, the rig's weight) may use the bar's room too; either way it ends at x 336.
				const float ValueX = R.Fraction.IsSet() ? X + 264.f : X + 140.f;
				TextAt(FString::Printf(TEXT("helm.%s.value"), *Key), R.Value, ValueX, RY, 16.f, EWeight::Bold, StateColour(R.Level), X + 336.f - ValueX, 1, P, R.Longest);
				if (!R.Owner.IsEmpty())
				{
					TextAt(FString::Printf(TEXT("helm.%s.owner"), *Key), R.Owner, X + 348.f, RY + 1.f, 14.f, EWeight::Medium, bAuto ? Cyan : Text2, 32.f, -1, P, TEXT("auto"));
				}
			}
		}

		/** F19: the engine's panel, bottom centre while seated: four readings (caption over value) and a sentence under
		 *  them. Sized for the longest value and sentence it can show, so it never changes size. */
		void EnginePanel(const FGaspHudEngineView& V)
		{
			struct FColumn { const TCHAR* Key; const TCHAR* Caption; const FString& Value; FString Longest; };
			const FColumn Columns[] = {
				{ TEXT("throttle"), TEXT("Engine"), V.Throttle, TEXT("100%") },
				{ TEXT("thrust"), TEXT("Thrust"), V.Thrust, TEXT("99.9 kN") },
				{ TEXT("speed"), TEXT("Speed"), V.Speed, TEXT("99.9 m/s") },
				{ TEXT("methane"), TEXT("Methane"), V.Methane, TEXT("9,999 kg") },
			};
			constexpr float ValuePx = 20.f;
			float Slots[UE_ARRAY_COUNT(Columns)];
			float Inner = 0.f;
			for (int32 I = 0; I < (int32)UE_ARRAY_COUNT(Columns); ++I)
			{
				Slots[I] = FMath::CeilToFloat(FMath::Max(MeasureWidth(Columns[I].Caption, 14.f, EWeight::Medium),
					MeasureWidth(Columns[I].Longest, ValuePx, EWeight::Bold)) - 0.001f);
				Inner += Slots[I] + (I > 0 ? 24.f : 0.f);
			}
			float SentenceW = 0.f;
			for (const FString& Each : GaspHudLayout::AllEngineSentences())
			{
				SentenceW = FMath::Max(SentenceW, FMath::CeilToFloat(MeasureWidth(Each, 16.f, EWeight::Medium) - 0.001f));
			}
			Inner = FMath::Max(Inner, SentenceW);
			const float PW = Even(Inner + 2.f * PadSide);
			const float CapY = 10.f, ValY = CapY + LineHeight(14.f) + 12.f, SenY = ValY + LineHeight(ValuePx) + 12.f;
			const float Sen2Y = SenY + LineHeight(16.f) + 12.f;
			const float Sen3Y = Sen2Y + LineHeight(16.f) + 12.f;
			const float PH = Sen3Y + LineHeight(16.f) + 10.f;
			const float X = CX - PW * 0.5f, Y = H - PadTopBottom - PH;
			const int32 P = Plate(TEXT("helm.engine"), X, Y, PW, PH, GaspHudStyle::Plate, true);
			StateBorder(P, V.Level, 1.f);
			float At = X + PadSide;
			for (int32 I = 0; I < (int32)UE_ARRAY_COUNT(Columns); ++I)
			{
				const FColumn& C = Columns[I];
				TextAt(FString::Printf(TEXT("helm.engine.%s.caption"), C.Key), C.Caption, At, Y + CapY, 14.f, EWeight::Medium, Text2, Slots[I], -1, P);
				TextAt(FString::Printf(TEXT("helm.engine.%s.value"), C.Key), C.Value, At, Y + ValY, ValuePx, EWeight::Bold, Text, Slots[I], -1, P, C.Longest);
				At += Slots[I] + 24.f;
			}
			TextAt(TEXT("helm.engine.push"), V.Push, X + PadSide, Y + SenY, 16.f, EWeight::Medium, Text, PW - 2.f * PadSide, -1, P);
			TextAt(TEXT("helm.engine.supply"), V.Supply, X + PadSide, Y + Sen2Y, 16.f, EWeight::Medium, V.Level == EGaspHudLevel::Ok ? Text : Amber,
				PW - 2.f * PadSide, -1, P);
			TextAt(TEXT("helm.engine.other"), V.Other, X + PadSide, Y + Sen3Y, 16.f, EWeight::Medium, Text2, PW - 2.f * PadSide, -1, P);
		}

		/** Element 6: the build wheel round the screen's centre. */
		void Wheel(const FGaspHudView& V)
		{
			// F19: 310 wide (the spec's 260 until the wheel held 12 pieces): the top chip and "Methane separator" next to
			// it keep 8 px apart.
			const float RX = 310.f, RY = 210.f;
			Ellipse(TEXT("wheel.guide"), FVector2f(CX, CY), FVector2f(RX - 1.f, RY - 1.f), 2.f, WheelGuide);
			const TArray<FGaspPieceDef>& Pieces = GaspBuild::GetPieces();
			const int32 N = Pieces.Num();
			const int32 Lit = Pieces.IsValidIndex(V.WheelLit) ? V.WheelLit : 0;
			for (int32 I = 0; I < N; ++I)
			{
				// Clockwise from the top, as the stick picks them (GaspBuild::WheelStickForSlice).
				const FVector2D Dir = GaspBuild::WheelStickForSlice(I, N);
				const float PX = FMath::RoundToFloat(CX + RX * (float)Dir.X);
				const float PY = FMath::RoundToFloat(CY - RY * (float)Dir.Y);
				const FString& Name = Pieces[I].Label;
				// Sized for the wider of its lit (bold) and unlit (medium) label: in Slate's Roboto some medium labels are wider.
				const float LabelW = FMath::Max(MeasureWidth(Name, 16.f, EWeight::Bold), MeasureWidth(Name, 16.f, EWeight::Medium));
				const float CW = Even(FMath::CeilToFloat(LabelW - 0.001f) + 32.f);
				const bool bOn = I == Lit;
				const int32 P = Plate(FString::Printf(TEXT("wheel.chip%d"), I), PX - CW * 0.5f, PY - 20.f, CW, LineHeight(16.f) + 20.f, bOn ? Amber : GaspHudStyle::Plate);
				TextAt(FString::Printf(TEXT("wheel.chip%d.label"), I), Name, PX - CW * 0.5f + 16.f, PY - 10.f, 16.f, bOn ? EWeight::Bold : EWeight::Medium,
					bOn ? Dark : Text, CW - 32.f, 0, P);
			}
			// Centre: the lit piece's name and dry mass, sized for the longest name and mass.
			const FGaspPieceDef* Longest = nullptr;
			double MaxMass = 0.0;
			for (const FGaspPieceDef& Def : Pieces)
			{
				if (!Longest || MeasureWidth(Def.Label, 20.f, EWeight::Bold) > MeasureWidth(Longest->Label, 20.f, EWeight::Bold))
				{
					Longest = &Def;
				}
				MaxMass = FMath::Max(MaxMass, Def.DryMassKg);
			}
			const FString LongName = Longest ? Longest->Label : FString();
			const FString LongMass = FormatKg(MaxMass);
			const float LongW = FMath::CeilToFloat(FMath::Max(MeasureWidth(LongName, 20.f, EWeight::Bold), MeasureWidth(LongMass, 16.f, EWeight::Medium)) - 0.001f);
			const float PW = Even(LongW + 32.f);
			const float PH = 10.f + LineHeight(20.f) + 12.f + LineHeight(16.f) + 10.f;
			const int32 P = Plate(TEXT("wheel.centre"), CX - PW * 0.5f, CY - FMath::RoundToFloat(PH * 0.5f), PW, PH, GaspHudStyle::Plate, true);
			const float Top = Frame.Plates[P].Rect.Min.Y;
			if (Pieces.IsValidIndex(Lit))
			{
				TextAt(TEXT("wheel.centre.name"), Pieces[Lit].Label, CX - PW * 0.5f + 16.f, Top + 10.f, 20.f, EWeight::Bold, Text, PW - 32.f, 0, P, LongName);
				TextAt(TEXT("wheel.centre.mass"), FormatKg(Pieces[Lit].DryMassKg), CX - PW * 0.5f + 16.f, Top + 10.f + LineHeight(20.f) + 12.f, 16.f, EWeight::Medium, Text2,
					PW - 32.f, 0, P, LongMass);
			}
			const float R = FMath::CeilToFloat(FMath::Sqrt(FMath::Square(PW * 0.5f) + FMath::Square(PH * 0.5f))) + 10.f;
			Annulus(TEXT("wheel.ring"), FVector2f(CX, CY), R - 2.f, R, WheelRing);
			// The pointer: on the ring, turned toward the lit piece.
			const float Angle = FMath::DegreesToRadians(360.f * Lit / FMath::Max(1, N));
			auto Turn = [this, Angle](const FVector2f& P0)
			{
				const FVector2f D = P0 - FVector2f(CX, CY);
				return FVector2f(CX + D.X * FMath::Cos(Angle) - D.Y * FMath::Sin(Angle), CY + D.X * FMath::Sin(Angle) + D.Y * FMath::Cos(Angle));
			};
			Triangle(TEXT("wheel.pointer"), Turn(FVector2f(CX, CY - R - 14.f)), Turn(FVector2f(CX + 9.f, CY - R - 2.f)), Turn(FVector2f(CX - 9.f, CY - R - 2.f)), Amber);
		}

		/** Element 7: the build hint, bottom centre. Returns its top. */
		float BuildHint(const FString& Status, bool bBlocked, bool bLegend)
		{
			const float LH = LineHeight(16.f);
			TArray<FRunItem> Legend;
			float LegendW = 0.f;
			if (bLegend)
			{
				// Sized for the wider of the two devices' legends, so the plate keeps its size when the player swaps.
				Legend = ControlRow(LegendEntries(), Device, 16.f);
				for (const EGaspInputDevice Each : BothDevices)
				{
					LegendW = FMath::Max(LegendW, RunWidth(ControlRow(LegendEntries(), Each, 16.f)));
				}
			}
			// The status slot is fixed by the longest status the hint can show, so the plate doesn't change size as you aim.
			static float CachedLongW = 0.f;
			static FString CachedLongStr;
			if (CachedLongW <= 0.f)
			{
				for (const FString& S : AllBuildStatuses())
				{
					const float SW = FMath::CeilToFloat(MeasureWidth(S, 16.f, EWeight::Medium) - 0.001f);
					if (SW > CachedLongW)
					{
						CachedLongW = SW;
						CachedLongStr = S;
					}
				}
			}
			float LongW = FMath::CeilToFloat(MeasureWidth(Status, 16.f, EWeight::Medium) - 0.001f);
			FString LongStr = Status;
			if (CachedLongW > LongW)
			{
				LongW = CachedLongW;
				LongStr = CachedLongStr;
			}
			const float PW = Even(FMath::Max(LongW, LegendW) + 32.f);
			const float RowH = 26.f;
			const float PH = bLegend ? 10.f + LH + 12.f + RowH + 10.f : 10.f + LH + 10.f;
			const float X = CX - PW * 0.5f, Y = H - PadTopBottom - PH;
			const int32 P = Plate(TEXT("hint"), X, Y, PW, PH, GaspHudStyle::Plate, true);
			TextAt(TEXT("hint.status"), Status, CX - LongW * 0.5f, Y + 10.f, 16.f, EWeight::Medium, bBlocked ? Amber : Text, LongW, 0, P, LongStr);
			if (bLegend)
			{
				Run(TEXT("hint.legend"), Legend, CX - RunWidth(Legend) * 0.5f, Y + 10.f + LH + 12.f + (RowH - LH) * 0.5f, P);
			}
			return Y;
		}
	};
}

// --- Numbers -----------------------------------------------------------------------------------------------------------

FString GaspHudLayout::FormatAltitudeWhole(double Metres)
{
	return GaspHudLayoutImpl::SignedWhole((int64)FMath::RoundToDouble(Metres)) + TEXT(" m");
}

FString GaspHudLayout::FormatAltitudeTenths(double Metres)
{
	return GaspHudLayoutImpl::SignedDecimals(Metres, 1) + TEXT(" m");
}

FString GaspHudLayout::FormatClimb(double MetresPerSecond)
{
	// The slot holds -9.99 m/s; anything faster shows as that.
	return GaspHudLayoutImpl::SignedDecimals(FMath::Clamp(MetresPerSecond, -9.99, 9.99), 2) + TEXT(" m/s");
}

FString GaspHudLayout::FormatPercent(double Percent)
{
	return FString::Printf(TEXT("%d%%"), (int32)FMath::RoundToInt(FMath::Clamp(Percent, 0.0, 100.0)));
}

FString GaspHudLayout::FormatCelsius(double Celsius)
{
	const int32 Whole = (int32)FMath::RoundToInt(Celsius);
	return FString::Printf(TEXT("%s%d °C"), Whole < 0 ? GaspHudLayoutImpl::Minus : TEXT(""), FMath::Abs(Whole));
}

FString GaspHudLayout::FormatKg(double Kilograms)
{
	return FString::FormatAsNumber((int32)FMath::RoundToInt(FMath::Clamp(Kilograms, 0.0, 9999.0))) + TEXT(" kg");
}

FString GaspHudLayout::FormatRigKg(double Kilograms)
{
	return FString::FormatAsNumber((int32)FMath::RoundToInt(FMath::Clamp(Kilograms, 0.0, 99999.0))) + TEXT(" kg");
}

FString GaspHudLayout::FormatSpareKg(double Kilograms)
{
	const int32 Whole = (int32)FMath::RoundToInt(FMath::Clamp(Kilograms, -99999.0, 99999.0));
	return FString::Printf(TEXT("%s%s kg"), Whole < 0 ? GaspHudLayoutImpl::Minus : Whole > 0 ? TEXT("+") : TEXT(""), *FString::FormatAsNumber(FMath::Abs(Whole)));
}

TArray<FGaspHudSystemRow> GaspHudLayout::WeightRows(double MassKg, double SpareLiftKg)
{
	TArray<FGaspHudSystemRow> Rows;
	FGaspHudSystemRow& Weight = Rows.AddDefaulted_GetRef();
	Weight.Label = TEXT("Weight");
	Weight.Value = FormatRigKg(MassKg);
	Weight.Longest = FormatRigKg(99999.0);
	FGaspHudSystemRow& Spare = Rows.AddDefaulted_GetRef();
	Spare.Label = TEXT("Spare lift");
	Spare.Value = FormatSpareKg(SpareLiftKg);
	Spare.Longest = FormatSpareKg(-99999.0);
	// Short of lift: the rig is sinking unless something holds it up. Caution, not danger: the hold may be catching it.
	Spare.Level = SpareLiftKg <= -GaspHudLayout::SpareLiftCautionKg ? EGaspHudLevel::Caution : EGaspHudLevel::Ok;
	return Rows;
}

// --- F19: the engine at the helm ----------------------------------------------------------------------------------------

FString GaspHudLayout::EngineHeadingWords(double HeadingDegrees)
{
	const double Unwound = FMath::UnwindDegrees(HeadingDegrees);
	const int32 Degrees = (int32)FMath::RoundToInt(FMath::Abs(Unwound));
	if (Degrees == 0)
	{
		return TEXT("straight ahead");
	}
	if (Degrees == 180)
	{
		return TEXT("straight astern");
	}
	return FString::Printf(TEXT("%d° to %s"), Degrees, Unwound > 0.0 ? TEXT("starboard") : TEXT("port"));
}

FString GaspHudLayout::EnginePushSentence(double Throttle, double HeadingDegrees)
{
	const FString Way = EngineHeadingWords(HeadingDegrees);
	return Throttle <= 0.0 ? FString::Printf(TEXT("The engine is off, pointing %s."), *Way) : FString::Printf(TEXT("The engine is pushing %s."), *Way);
}

FString GaspHudLayout::EngineDuration(double Minutes)
{
	if (Minutes < 1.0)
	{
		return TEXT("under a minute");
	}
	if (Minutes >= 120.0)
	{
		return FString::Printf(TEXT("%d hours"), (int32)FMath::Min(FMath::FloorToDouble(Minutes / 60.0), 99.0));
	}
	const int32 Whole = (int32)FMath::FloorToDouble(Minutes);
	return FString::Printf(TEXT("%d minute%s"), Whole, Whole == 1 ? TEXT("") : TEXT("s"));
}

void GaspHudLayout::EngineSupplySentences(double Throttle, double MethaneMinutes, double OxygenMinutes, bool bStarved, FString& OutFirst, FString& OutSecond)
{
	// The feed that runs out first (oxygen on a tie: it burns at four times methane's mass).
	const bool bOxygenFirst = OxygenMinutes <= MethaneMinutes;
	const double First = bOxygenFirst ? OxygenMinutes : MethaneMinutes;
	const double Second = bOxygenFirst ? MethaneMinutes : OxygenMinutes;
	const TCHAR* FirstName = bOxygenFirst ? TEXT("oxygen") : TEXT("methane");
	const TCHAR* FirstTitle = bOxygenFirst ? TEXT("Oxygen") : TEXT("Methane");
	const TCHAR* SecondName = bOxygenFirst ? TEXT("methane") : TEXT("oxygen");
	if (Throttle <= 0.0)
	{
		OutFirst = TEXT("It burns methane with the rig’s oxygen.");
		OutSecond = First <= 0.0 ? FString::Printf(TEXT("At full, there’s no %s to burn."), FirstName)
			: FString::Printf(TEXT("At full, %s runs out first, in %s."), FirstName, *EngineDuration(First));
		return;
	}
	OutFirst = bStarved || First <= 0.0 ? FString::Printf(TEXT("It’s short of %s, so it can’t run at this setting."), FirstName)
		: FString::Printf(TEXT("%s runs out first, in %s."), FirstTitle, *EngineDuration(First));
	OutSecond = Second <= 0.0 ? FString::Printf(TEXT("The %s has run out too."), SecondName)
		: FString::Printf(TEXT("The %s would last %s."), SecondName, *EngineDuration(Second));
}

TArray<FString> GaspHudLayout::AllEngineSentences()
{
	TArray<FString> All;
	for (const double Heading : { 0.0, 180.0, 179.0, -179.0, 135.0 })
	{
		All.Add(EnginePushSentence(0.0, Heading));
		All.Add(EnginePushSentence(1.0, Heading));
	}
	const double Times[] = { 0.0, 0.5, 1.0, 88.0, 119.0, 6000.0 };
	for (const double Throttle : { 0.0, 1.0 })
	{
		for (const bool bStarved : { false, true })
		{
			for (const double Methane : Times)
			{
				for (const double Oxygen : Times)
				{
					FString First, Second;
					EngineSupplySentences(Throttle, Methane, Oxygen, bStarved, First, Second);
					All.AddUnique(First);
					All.AddUnique(Second);
				}
			}
		}
	}
	return All;
}

FGaspHudEngineView GaspHudLayout::EngineView(double Throttle, double HeadingDegrees, double ThrustNewtons, double SpeedMetresPerSecond,
	double MethaneKg, double MethaneMinutes, double OxygenMinutes, bool bStarved)
{
	FGaspHudEngineView V;
	V.bShown = true;
	V.Throttle = Throttle <= 0.0 ? FString(TEXT("Off")) : FString::Printf(TEXT("%d%%"), (int32)FMath::RoundToInt(100.0 * FMath::Min(Throttle, 1.0)));
	V.Thrust = FString::Printf(TEXT("%.1f kN"), FMath::Clamp(ThrustNewtons / 1000.0, 0.0, 99.9));
	V.Speed = FString::Printf(TEXT("%.1f m/s"), FMath::Clamp(SpeedMetresPerSecond, 0.0, 99.9));
	const double Kg = FMath::Clamp(MethaneKg, 0.0, 9999.0);
	V.Methane = Kg < 100.0 ? FString::Printf(TEXT("%.1f kg"), Kg) : FString::FormatAsNumber((int32)FMath::RoundToInt(Kg)) + TEXT(" kg");
	V.Push = EnginePushSentence(Throttle, HeadingDegrees);
	EngineSupplySentences(Throttle, MethaneMinutes, OxygenMinutes, bStarved, V.Supply, V.Other);
	V.Level = Throttle > 0.0 && (bStarved || FMath::Min(MethaneMinutes, OxygenMinutes) < EngineLowMinutes) ? EGaspHudLevel::Caution : EGaspHudLevel::Ok;
	return V;
}

// --- Sentences ---------------------------------------------------------------------------------------------------------

FString GaspHudLayout::HoldSentence(bool bOn, const TCHAR* Mode, double Off)
{
	if (!bOn)
	{
		return TEXT("Altitude hold is off, so you’re flying by hand.");
	}
	// The code's "holding" band is 2 m (AltitudeHoldTuning::HoldingBand).
	const TCHAR* Doing = FMath::Abs(Off) <= 2.0 ? TEXT("holding the target") : Off < 0.0 ? TEXT("climbing to the target") : TEXT("descending to the target");
	return FString::Printf(TEXT("Altitude hold is on in %s mode and %s."), Mode, Doing);
}

TArray<FString> GaspHudLayout::AllHoldSentences()
{
	TArray<FString> All = { HoldSentence(false, TEXT("normal"), 0.0) };
	for (const TCHAR* Mode : { TEXT("normal"), TEXT("economy") })
	{
		for (const double Off : { 0.0, -10.0, 10.0 })
		{
			All.Add(HoldSentence(true, Mode, Off));
		}
	}
	return All;
}

FString GaspHudLayout::BuildStatus(int32 PieceIndex, int32 Turns, bool bHasGhost, EGaspBuildCheck Check)
{
	const TArray<FGaspPieceDef>& Pieces = GaspBuild::GetPieces();
	const FString Piece = Pieces.IsValidIndex(PieceIndex) ? Pieces[PieceIndex].Label : FString(TEXT("piece"));
	if (!bHasGhost)
	{
		return FString::Printf(TEXT("Look at the floor within reach to place the %s."), *Piece.ToLower());
	}
	const TCHAR* Reason = TEXT("It can’t go there.");
	switch (Check)
	{
	case EGaspBuildCheck::Ok: Reason = TEXT("It fits here."); break;
	case EGaspBuildCheck::OffRig: Reason = TEXT("That spot is off the rig."); break;
	case EGaspBuildCheck::OverlapsDeck: Reason = TEXT("The deck is already floor there."); break;
	case EGaspBuildCheck::NotAdjacent: Reason = TEXT("It has to touch the deck or another frame."); break;
	case EGaspBuildCheck::OverlapsPiece: Reason = TEXT("It overlaps another piece."); break;
	case EGaspBuildCheck::BlocksRig: Reason = TEXT("The railing, cabin or canisters are in the way."); break;
	case EGaspBuildCheck::BlocksPlayer: Reason = TEXT("You’re standing in the way."); break;
	case EGaspBuildCheck::OnlyOnePerRig: Reason = TEXT("The rig can only have one of these."); break;
	default: break;
	}
	return FString::Printf(TEXT("%s, turned %d°. %s"), *Piece, (int32)GaspBuild::TurnsToYaw(Turns), Reason);
}

FString GaspHudLayout::WheelHint(EGaspInputDevice Device)
{
	if (Device == EGaspInputDevice::KeyboardMouse)
	{
		return FString::Printf(TEXT("Move the mouse toward a piece or scroll to it, then let go of %s to pick it."),
			*GaspInputDevice::KeyCapLabel(GaspKeyboard::KeysFor(EGaspControl::Pieces)[0]));
	}
	return TEXT("Push the right stick toward a piece, then let go of Y to pick it.");
}

const TArray<FString>& GaspHudLayout::AllBuildStatuses()
{
	static const TArray<FString> All = []()
	{
		TArray<FString> Out;
		const int32 N = GaspBuild::GetPieces().Num();
		for (int32 Piece = 0; Piece < N; ++Piece)
		{
			Out.Add(BuildStatus(Piece, 0, false, EGaspBuildCheck::Ok));
			for (int32 Turns = 0; Turns < 4; ++Turns)
			{
				for (uint8 Check = 0; Check <= (uint8)EGaspBuildCheck::OnlyOnePerRig; ++Check)
				{
					Out.AddUnique(BuildStatus(Piece, Turns, true, (EGaspBuildCheck)Check));
				}
			}
		}
		Out.Add(WheelHint(EGaspInputDevice::Gamepad));
		Out.Add(WheelHint(EGaspInputDevice::KeyboardMouse));
		return Out;
	}();
	return All;
}

FString GaspHudLayout::ValvePrompt(bool bOpen)
{
	return bOpen ? TEXT("Close the valve.") : TEXT("Open the valve.");
}

FString GaspHudLayout::CanisterPrompt(double Kilograms)
{
	return FString::Printf(TEXT("Take oxygen from the canister. It has %.2f kg in it."), Kilograms);
}

FString GaspHudLayout::HelmPrompt()
{
	return TEXT("Sit at the helm.");
}

FString GaspHudLayout::CardTitle(EGaspInputDevice Device)
{
	if (Device == EGaspInputDevice::KeyboardMouse)
	{
		return FString::Printf(TEXT("These are the helm controls. Hold %s to see them again."),
			*GaspInputDevice::KeyCapLabel(GaspKeyboard::KeysFor(EGaspControl::ShowControls)[0]));
	}
	return TEXT("These are the helm controls. Hold View to see them again.");
}

FString GaspHudLayout::FootCardTitle(EGaspInputDevice Device)
{
	const FString Key = Device == EGaspInputDevice::KeyboardMouse
		? GaspInputDevice::KeyCapLabel(GaspKeyboard::KeysFor(EGaspControl::ShowControls)[0])
		: FString(TEXT("View"));
	return FString::Printf(TEXT("These are the controls on foot. They stay up while you hold %s."), *Key);
}

// --- Layout ------------------------------------------------------------------------------------------------------------

FVector2f GaspHudLayout::DesignScreenFor(const FIntPoint& ScreenSize)
{
	const float Scale = FMath::Max(0.01f, GaspHudStyle::UIScaleFor(ScreenSize));
	return FVector2f(ScreenSize.X / Scale, ScreenSize.Y / Scale);
}

GaspHudLayout::FDebugReadoutPlacement GaspHudLayout::PlaceDebugReadout(const FGaspHudFrame& Frame, const FVector2f& TextSize, bool bWheelOpen)
{
	FDebugReadoutPlacement Out;
	if (bWheelOpen || TextSize.X <= 0.f || TextSize.Y <= 0.f)
	{
		return Out;
	}
	const float W = Frame.Screen.X, H = Frame.Screen.Y;
	const float Pad = DebugReadoutPadding, Clear = DebugReadoutClearance;
	const float Left = GaspHudStyle::PadSide, Top0 = GaspHudStyle::PadTopBottom;
	auto Gap = [](const FBox2f& A, const FBox2f& B)
	{
		const float HG = FMath::Max(B.Min.X - A.Max.X, A.Min.X - B.Max.X);
		const float VG = FMath::Max(B.Min.Y - A.Max.Y, A.Min.Y - B.Max.Y);
		return HG < 0.f && VG < 0.f ? -1.f : FMath::Max(HG, VG);
	};
	auto IsClear = [&](const FBox2f& R)
	{
		if (R.Max.X > W - GaspHudStyle::PadSide + 0.01f || R.Max.Y > H - GaspHudStyle::PadTopBottom + 0.01f)
		{
			return false;
		}
		for (const FGaspHudPlate& P : Frame.Plates)
		{
			if (Gap(R, P.Rect) < Clear - 0.01f)
			{
				return false;
			}
		}
		return true;
	};
	auto RectAt = [&](float Top, float Scale)
	{
		return FBox2f(FVector2f(Left, Top), FVector2f(Left + TextSize.X * Scale + 2.f * Pad, Top + TextSize.Y * Scale + 2.f * Pad));
	};

	// Its own place, top left, when nothing is in the way.
	if (IsClear(RectAt(Top0, 1.f)))
	{
		Out.bShown = true;
		Out.Rect = RectAt(Top0, 1.f);
		return Out;
	}

	// Otherwise under everything stacked from the top: the plates that start in the top half, and any that start before the
	// stack above them has ended (the third warning under the helm card can start below the middle, F16).
	TArray<const FGaspHudPlate*> ByTop;
	for (const FGaspHudPlate& P : Frame.Plates)
	{
		ByTop.Add(&P);
	}
	ByTop.Sort([](const FGaspHudPlate& A, const FGaspHudPlate& B) { return A.Rect.Min.Y < B.Rect.Min.Y; });
	float Top = Top0;
	for (const FGaspHudPlate* P : ByTop)
	{
		if (P->Rect.Min.Y < FMath::Max(H * 0.5f, Top))
		{
			Top = FMath::Max(Top, P->Rect.Max.Y + Clear);
		}
	}
	// As large as fits above the plates below it and inside the screen; narrowing it may clear a panel, so settle twice.
	float Scale = FMath::Min(1.f, (W - 2.f * GaspHudStyle::PadSide - 2.f * Pad) / TextSize.X);
	for (int32 Pass = 0; Pass < 3; ++Pass)
	{
		const FBox2f R = RectAt(Top, Scale);
		float Bottom = H - GaspHudStyle::PadTopBottom;
		for (const FGaspHudPlate& P : Frame.Plates)
		{
			const bool bAcross = P.Rect.Min.X < R.Max.X + Clear && R.Min.X - Clear < P.Rect.Max.X;
			if (bAcross && P.Rect.Min.Y >= Top)
			{
				Bottom = FMath::Min(Bottom, P.Rect.Min.Y - Clear);
			}
		}
		Scale = FMath::Min(Scale, (Bottom - Top - 2.f * Pad) / TextSize.Y);
	}
	const FBox2f R = RectAt(Top, Scale);
	if (Scale >= DebugReadoutMinScale && IsClear(R))
	{
		Out.bShown = true;
		Out.Rect = R;
		Out.TextScale = Scale;
	}
	return Out;
}

FGaspHudFrame GaspHudLayout::Build(const FGaspHudView& View, const FVector2f& Screen)
{
	using namespace GaspHudLayoutImpl;
	FBuilder B(Screen);
	B.Device = View.Device;
	const bool bSeated = View.Mode == EGaspHudMode::Seated;
	const bool bWheel = View.Mode == EGaspHudMode::Wheel;
	const bool bBuilding = View.Mode == EGaspHudMode::Building;

	// Top centre: the instrument (on foot) or the helm instrument, then the controls card for where the player is
	// (F17: on foot too, but not over the open build wheel); the warnings under them.
	float WarningsTop = PadTopBottom;
	if (bSeated)
	{
		WarningsTop = B.HelmInstrument(View) + PlateGap;
	}
	else if (View.bHasRig)
	{
		WarningsTop = B.Instrument(View) + PlateGap;
	}
	if (View.bShowControlsCard && !bWheel)
	{
		WarningsTop = B.ControlsCard(WarningsTop, bSeated) + PlateGap;
	}

	if (bWheel)
	{
		B.Wheel(View);
	}
	else if (!bSeated)
	{
		B.Crosshair(!View.Prompt.IsEmpty());
	}

	B.Vitals(View);
	if (bSeated)
	{
		B.Systems(View);
		if (View.Engine.bShown)
		{
			B.EnginePanel(View.Engine); // F19
		}
	}

	float PromptBottom = B.H - PadTopBottom;
	if (bWheel)
	{
		B.BuildHint(WheelHint(View.Device), false, false);
	}
	else if (bBuilding)
	{
		PromptBottom = B.BuildHint(View.BuildStatus, View.bBuildBlocked, true) - PlateGap;
	}
	if (!bSeated && !bWheel && !View.Prompt.IsEmpty())
	{
		B.Prompt(View.Prompt, PromptBottom, View.bPromptUse);
	}

	B.Warnings(View, WarningsTop);
	return MoveTemp(B.Frame);
}
