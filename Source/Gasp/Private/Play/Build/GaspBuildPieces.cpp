// Building on the rig (backlog F7): the piece table and grid geometry. See GaspBuildPieces.h.

#include "Play/Build/GaspBuildPieces.h"

#include "Sim/GaspEngineTuning.h"

namespace
{
	// Greybox colours. Pipes are a cool grey-blue, machines read apart from them and from the deck.
	const FLinearColor BuildPipeColour(0.42f, 0.50f, 0.58f);
	const FLinearColor BuildFlangeColour(0.20f, 0.22f, 0.25f);
	const FLinearColor BuildStandColour(0.30f, 0.30f, 0.30f);
	const FLinearColor BuildValveColour(0.28f, 0.33f, 0.40f);
	const FLinearColor BuildHandwheelColour(0.10f, 0.75f, 0.15f);
	const FLinearColor BuildTankColour(0.80f, 0.82f, 0.84f);
	const FLinearColor BuildScoopColour(0.85f, 0.42f, 0.08f);
	const FLinearColor BuildFrameColour(0.32f, 0.33f, 0.35f);
	const FLinearColor BuildFrameEdgeColour(0.85f, 0.62f, 0.05f);
	const FLinearColor BuildReactorColour(0.22f, 0.36f, 0.30f);
	const FLinearColor BuildReactorBandColour(0.95f, 0.80f, 0.10f);
	const FLinearColor BuildBurnerColour(0.55f, 0.16f, 0.10f);
	const FLinearColor BuildFuelNozzleColour(0.85f, 0.15f, 0.10f);
	const FLinearColor BuildOxygenNozzleColour(0.15f, 0.45f, 0.90f);
	const FLinearColor BuildCondenserColour(0.55f, 0.72f, 0.85f);
	const FLinearColor BuildEngineColour(0.30f, 0.34f, 0.24f);
	const FLinearColor BuildEngineFinColour(0.90f, 0.62f, 0.05f);
	const FLinearColor BuildEngineBladeColour(0.12f, 0.12f, 0.13f);
	const FLinearColor BuildSeparatorColour(0.80f, 0.68f, 0.12f);

	// Pipe look: 16 cm bore line with 24 cm flanges at each end, on a stand.
	constexpr float BuildPipeDiameter = 16.f;
	constexpr float BuildFlangeDiameter = 24.f;
	constexpr float BuildFlangeLength = 4.f;

	FGaspPieceShapeDef BuildShape(EGaspPieceShape Shape, const FVector& Centre, const FVector& Size, const FLinearColor& Colour, const FRotator& Rotation = FRotator::ZeroRotator)
	{
		FGaspPieceShapeDef Def;
		Def.Shape = Shape;
		Def.Centre = Centre;
		Def.Size = Size;
		Def.Rotation = Rotation;
		Def.Colour = Colour;
		return Def;
	}

	/** A cylinder lying from one point to another along an axis (X or Y). */
	FGaspPieceShapeDef BuildTube(const FVector& From, const FVector& To, float Diameter, const FLinearColor& Colour)
	{
		const FVector Span = To - From;
		const bool bAlongX = FMath::Abs(Span.X) >= FMath::Abs(Span.Y);
		// The engine cylinder's axis is Z: pitch 90 lays it along X, roll 90 along Y.
		const FRotator Rotation = bAlongX ? FRotator(90.f, 0.f, 0.f) : FRotator(0.f, 0.f, 90.f);
		return BuildShape(EGaspPieceShape::Cylinder, (From + To) * 0.5f, FVector(Diameter, Diameter, Span.Size()), Colour, Rotation);
	}

	/** A port at a cell face, with a flange there and a tube to it from Hub. */
	void BuildAddPort(FGaspPieceDef& Def, const FVector& Hub, const FVector& Direction, float Reach)
	{
		FGaspPortDef Port;
		Port.Direction = Direction;
		Port.Location = FVector(0.f, 0.f, GaspBuild::PortHeight) + Direction * Reach;
		Def.Ports.Add(Port);
		Def.Shapes.Add(BuildTube(Hub, Port.Location, BuildPipeDiameter, BuildPipeColour));
		Def.Shapes.Add(BuildTube(Port.Location - Direction * BuildFlangeLength, Port.Location, BuildFlangeDiameter, BuildFlangeColour));
	}

	/** A one-cell pipe piece with ends in the given directions. */
	FGaspPieceDef BuildPipe(FName Id, const TCHAR* Label, EGaspPieceKind Kind, double MassKg, double Volume, std::initializer_list<FVector> Directions)
	{
		FGaspPieceDef Def;
		Def.Id = Id;
		Def.Label = Label;
		Def.Kind = Kind;
		Def.GridCell = GaspBuild::PipeCell;
		Def.FootprintCells = 1;
		const float Half = GaspBuild::PipeCell * 0.5f;
		Def.Bounds = FBox(FVector(-Half, -Half, 0.f), FVector(Half, Half, GaspBuild::PortHeight + 20.f));
		Def.DryMassKg = MassKg;
		Def.FluidVolume = Volume;
		const FVector Hub(0.f, 0.f, GaspBuild::PortHeight);
		for (const FVector& Direction : Directions)
		{
			BuildAddPort(Def, Hub, Direction, Half);
		}
		// A joint block at the hub, and a stand down to the floor.
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Box, Hub, FVector(BuildPipeDiameter + 2.f), BuildPipeColour));
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Box, FVector(0.f, 0.f, (GaspBuild::PortHeight - 9.f) * 0.5f), FVector(6.f, 6.f, GaspBuild::PortHeight - 9.f), BuildStandColour));
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Box, FVector(0.f, 0.f, 1.f), FVector(22.f, 22.f, 2.f), BuildStandColour));
		return Def;
	}

	FGaspPieceDef BuildFrame()
	{
		FGaspPieceDef Def;
		Def.Id = TEXT("Frame");
		Def.Label = TEXT("Floor frame");
		Def.Kind = EGaspPieceKind::Frame;
		Def.GridCell = GaspBuild::FrameCell;
		Def.FootprintCells = 1;
		const float Half = GaspBuild::FrameCell * 0.5f;
		constexpr float Thick = 20.f;
		constexpr float Edge = 8.f;
		Def.Bounds = FBox(FVector(-Half, -Half, -Thick), FVector(Half, Half, 0.f));
		// Aluminium grating on steel beams: 2 x 2 m, about 120 kg.
		Def.DryMassKg = 120.0;
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Box, FVector(0.f, 0.f, -Thick * 0.5f), FVector(Half * 2.f - 2.f * Edge, Half * 2.f - 2.f * Edge, Thick), BuildFrameColour));
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Box, FVector(Half - Edge * 0.5f, 0.f, -Thick * 0.5f), FVector(Edge, Half * 2.f, Thick), BuildFrameEdgeColour));
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Box, FVector(-Half + Edge * 0.5f, 0.f, -Thick * 0.5f), FVector(Edge, Half * 2.f, Thick), BuildFrameEdgeColour));
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Box, FVector(0.f, Half - Edge * 0.5f, -Thick * 0.5f), FVector(Half * 2.f - 2.f * Edge, Edge, Thick), BuildFrameEdgeColour));
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Box, FVector(0.f, -Half + Edge * 0.5f, -Thick * 0.5f), FVector(Half * 2.f - 2.f * Edge, Edge, Thick), BuildFrameEdgeColour));
		return Def;
	}

	FGaspPieceDef BuildValve()
	{
		// Pipe-style ends on +X and -X; a valve body, a stem and a handwheel on top.
		FGaspPieceDef Def = BuildPipe(TEXT("Valve"), TEXT("Valve"), EGaspPieceKind::Valve, 22.0, 0.004, { FVector(1.f, 0.f, 0.f), FVector(-1.f, 0.f, 0.f) });
		const FVector Hub(0.f, 0.f, GaspBuild::PortHeight);
		Def.Bounds.Max.Z = GaspBuild::PortHeight + 40.f;
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Box, Hub, FVector(26.f, 26.f, 26.f), BuildValveColour));
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Cylinder, Hub + FVector(0.f, 0.f, 22.f), FVector(4.f, 4.f, 20.f), BuildFlangeColour));
		FGaspPieceShapeDef Wheel = BuildShape(EGaspPieceShape::Cylinder, Hub + FVector(0.f, 0.f, 33.f), FVector(34.f, 34.f, 4.f), BuildHandwheelColour);
		Wheel.bIndicator = true;
		Def.Shapes.Add(Wheel);
		return Def;
	}

	/** A three-cell machine: bounds, ports on cell faces at the footprint's edge. */
	FGaspPieceDef BuildMachine(FName Id, const TCHAR* Label, EGaspPieceKind Kind, double MassKg, double Volume, float Height, std::initializer_list<FVector> Directions)
	{
		FGaspPieceDef Def;
		Def.Id = Id;
		Def.Label = Label;
		Def.Kind = Kind;
		Def.GridCell = GaspBuild::PipeCell;
		Def.FootprintCells = 3;
		const float Half = GaspBuild::PipeCell * 1.5f;
		Def.Bounds = FBox(FVector(-Half, -Half, 0.f), FVector(Half, Half, Height));
		Def.DryMassKg = MassKg;
		Def.FluidVolume = Volume;
		for (const FVector& Direction : Directions)
		{
			FGaspPortDef Port;
			Port.Direction = Direction;
			Port.Location = FVector(0.f, 0.f, GaspBuild::PortHeight) + Direction * Half;
			Def.Ports.Add(Port);
			// A nozzle out to the footprint's edge, with a flange.
			Def.Shapes.Add(BuildTube(Port.Location - Direction * 15.f, Port.Location, BuildPipeDiameter, BuildPipeColour));
			Def.Shapes.Add(BuildTube(Port.Location - Direction * BuildFlangeLength, Port.Location, BuildFlangeDiameter, BuildFlangeColour));
		}
		return Def;
	}

	FGaspPieceDef BuildTank()
	{
		// A 2.5 m^3 pressure vessel on legs, with a nozzle at each end (bow and stern when unturned).
		FGaspPieceDef Def = BuildMachine(TEXT("Tank"), TEXT("Tank"), EGaspPieceKind::Tank, 380.0, 2.5, 200.f, { FVector(1.f, 0.f, 0.f), FVector(-1.f, 0.f, 0.f) });
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Cylinder, FVector(0.f, 0.f, 108.f), FVector(136.f, 136.f, 176.f), BuildTankColour));
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Cylinder, FVector(0.f, 0.f, 197.f), FVector(60.f, 60.f, 6.f), BuildFlangeColour));
		for (const FVector& Leg : { FVector(48.f, 48.f, 0.f), FVector(-48.f, 48.f, 0.f), FVector(48.f, -48.f, 0.f), FVector(-48.f, -48.f, 0.f) })
		{
			Def.Shapes.Add(BuildShape(EGaspPieceShape::Box, Leg + FVector(0.f, 0.f, 12.f), FVector(10.f, 10.f, 24.f), BuildStandColour));
		}
		return Def;
	}

	FGaspPieceDef BuildScoop()
	{
		// A compressor skid with an intake funnel on top and one outlet nozzle (stern when unturned).
		FGaspPieceDef Def = BuildMachine(TEXT("Scoop"), TEXT("Scoop"), EGaspPieceKind::Scoop, 450.0, 0.05, 190.f, { FVector(-1.f, 0.f, 0.f) });
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Box, FVector(0.f, 0.f, 45.f), FVector(126.f, 126.f, 90.f), BuildScoopColour));
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Cylinder, FVector(0.f, 0.f, 98.f), FVector(40.f, 40.f, 16.f), BuildFlangeColour));
		// The funnel: the cone turned over, wide end up.
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Cone, FVector(0.f, 0.f, 148.f), FVector(130.f, 130.f, 84.f), BuildScoopColour, FRotator(180.f, 0.f, 0.f)));
		return Def;
	}

	FGaspPieceDef BuildReactor()
	{
		// F4's 2.5 MW reactor with its pumps; the helium loop runs up to the exchanger in the envelope's mouth, so there
		// are no pipe ends on the deck. 1.2 t is a game number: a real micro-reactor with full shielding weighs ten
		// times that; this one is assumed to rely on a shadow shield and the deck's distance from the cabin.
		FGaspPieceDef Def = BuildMachine(TEXT("Reactor"), TEXT("Reactor"), EGaspPieceKind::Reactor, 1200.0, 0.0, 220.f, {});
		Def.bOnePerRig = true;
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Box, FVector(0.f, 0.f, 10.f), FVector(146.f, 146.f, 20.f), BuildStandColour));
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Cylinder, FVector(0.f, 0.f, 110.f), FVector(126.f, 126.f, 180.f), BuildReactorColour));
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Cylinder, FVector(0.f, 0.f, 150.f), FVector(130.f, 130.f, 14.f), BuildReactorBandColour));
		// The coolant risers, going up towards the envelope.
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Cylinder, FVector(30.f, 0.f, 210.f), FVector(16.f, 16.f, 20.f), BuildFlangeColour));
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Cylinder, FVector(-30.f, 0.f, 210.f), FVector(16.f, 16.f, 20.f), BuildFlangeColour));
		return Def;
	}

	FGaspPieceDef BuildBurner()
	{
		// F4's 10 MW hydrogen-oxygen burner: fuel in at the first end (red flange), oxygen at the second (blue), and a
		// flue that points up into the envelope's mouth.
		FGaspPieceDef Def = BuildMachine(TEXT("Burner"), TEXT("Burner"), EGaspPieceKind::Burner, 300.0, 0.004, 190.f, { FVector(-1.f, 0.f, 0.f), FVector(1.f, 0.f, 0.f) });
		Def.bOnePerRig = true;
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Box, FVector(0.f, 0.f, 45.f), FVector(100.f, 100.f, 90.f), BuildBurnerColour));
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Cylinder, FVector(0.f, 0.f, 140.f), FVector(50.f, 50.f, 100.f), BuildFlangeColour));
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Cone, FVector(0.f, 0.f, 175.f), FVector(70.f, 70.f, 30.f), BuildBurnerColour, FRotator(180.f, 0.f, 0.f)));
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Box, FVector(-62.f, 0.f, 50.f), FVector(6.f, 30.f, 30.f), BuildFuelNozzleColour));
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Box, FVector(62.f, 0.f, 50.f), FVector(6.f, 30.f, 30.f), BuildOxygenNozzleColour));
		return Def;
	}

	FGaspPieceDef BuildEngine()
	{
		// F19: the 200 kW methane-oxygen engine on a skid, methane in at the first end (red flange) and oxygen at the
		// second (blue). A mast carries the gearbox head and the 4 m propeller with its hub 4.2 m up; the head swings
		// round on the mast to push the rig any way, its tail fin pointing back from where it pushes.
		const float Hub = (float)(Gasp::Sim::EngineTuning::HubHeight * 100.0);
		const float BladeSpan = (float)(Gasp::Sim::EngineTuning::PropellerDiameter * 100.0);
		FGaspPieceDef Def = BuildMachine(TEXT("Engine"), TEXT("Engine"), EGaspPieceKind::Engine, 450.0, 0.004, Hub + BladeSpan * 0.5f,
			{ FVector(-1.f, 0.f, 0.f), FVector(1.f, 0.f, 0.f) });
		Def.bOnePerRig = true;
		Def.SpinHub = FVector(84.f, 0.f, Hub);
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Box, FVector(0.f, 0.f, 20.f), FVector(140.f, 140.f, 40.f), BuildStandColour));
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Box, FVector(0.f, 0.f, 75.f), FVector(110.f, 100.f, 70.f), BuildEngineColour));
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Box, FVector(-62.f, 0.f, 50.f), FVector(6.f, 30.f, 30.f), BuildFuelNozzleColour));
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Box, FVector(62.f, 0.f, 50.f), FVector(6.f, 30.f, 30.f), BuildOxygenNozzleColour));
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Cylinder, FVector(0.f, 0.f, (110.f + Hub) * 0.5f), FVector(26.f, 26.f, Hub - 110.f), BuildFlangeColour));

		auto Swivel = [&Def](FGaspPieceShapeDef Shape) { Shape.bSwivel = true; Def.Shapes.Add(Shape); };
		Swivel(BuildTube(FVector(-80.f, 0.f, Hub), FVector(64.f, 0.f, Hub), 56.f, BuildEngineColour));
		Swivel(BuildShape(EGaspPieceShape::Box, FVector(-78.f, 0.f, Hub + 46.f), FVector(44.f, 5.f, 64.f), BuildEngineFinColour));
		// The spinner: the cone turned so its tip points along +X.
		Swivel(BuildShape(EGaspPieceShape::Cone, FVector(84.f, 0.f, Hub), FVector(40.f, 40.f, 34.f), BuildFlangeColour, FRotator(-90.f, 0.f, 0.f)));
		// Two blades through the hub, one along Z and one along Y, that spin about X.
		for (const float Roll : { 0.f, 90.f })
		{
			FGaspPieceShapeDef Blade = BuildShape(EGaspPieceShape::Box, Def.SpinHub, FVector(8.f, 30.f, BladeSpan), BuildEngineBladeColour, FRotator(0.f, 0.f, Roll));
			Blade.bSwivel = true;
			Blade.bSpin = true;
			Def.Shapes.Add(Blade);
		}
		return Def;
	}

	FGaspPieceDef BuildSeparator()
	{
		// F19: a methane separator. A fan draws the air through a cold trap and two carbon beds that hold its methane
		// (see GaspEngineTuning.h); one outlet nozzle (stern when unturned).
		FGaspPieceDef Def = BuildMachine(TEXT("Separator"), TEXT("Methane separator"), EGaspPieceKind::Separator, 500.0, 0.05, 200.f, { FVector(-1.f, 0.f, 0.f) });
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Box, FVector(0.f, 0.f, 10.f), FVector(146.f, 146.f, 20.f), BuildStandColour));
		for (const float Y : { -34.f, 34.f })
		{
			Def.Shapes.Add(BuildShape(EGaspPieceShape::Cylinder, FVector(18.f, Y, 107.f), FVector(54.f, 54.f, 174.f), BuildSeparatorColour));
		}
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Box, FVector(-40.f, 0.f, 60.f), FVector(44.f, 120.f, 80.f), BuildFlangeColour));
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Cylinder, FVector(60.f, 0.f, 60.f), FVector(70.f, 70.f, 12.f), BuildStandColour, FRotator(90.f, 0.f, 0.f)));
		return Def;
	}

	FGaspPieceDef BuildCondenser()
	{
		// A finned cold coil in a 0.2 m^3 shell, pipe ends at both ends; whatever it is piped into, it cools.
		FGaspPieceDef Def = BuildMachine(TEXT("Condenser"), TEXT("Condenser"), EGaspPieceKind::Condenser, 350.0, 0.2, 160.f, { FVector(1.f, 0.f, 0.f), FVector(-1.f, 0.f, 0.f) });
		Def.Shapes.Add(BuildShape(EGaspPieceShape::Cylinder, FVector(0.f, 0.f, 50.f), FVector(60.f, 60.f, 110.f), BuildFlangeColour, FRotator(90.f, 0.f, 0.f)));
		for (int32 Fin = 0; Fin < 7; ++Fin)
		{
			const float X = -54.f + 18.f * Fin;
			Def.Shapes.Add(BuildShape(EGaspPieceShape::Box, FVector(X, 0.f, 95.f), FVector(6.f, 120.f, 120.f), BuildCondenserColour));
		}
		return Def;
	}
}

const TCHAR* LexToString(EGaspBuildCheck Check)
{
	switch (Check)
	{
	case EGaspBuildCheck::Ok: return TEXT("ok");
	case EGaspBuildCheck::UnknownPiece: return TEXT("unknown piece");
	case EGaspBuildCheck::OffRig: return TEXT("off the rig");
	case EGaspBuildCheck::OverlapsDeck: return TEXT("over the deck (the deck is already floor)");
	case EGaspBuildCheck::NotAdjacent: return TEXT("not next to the deck or another frame");
	case EGaspBuildCheck::OverlapsPiece: return TEXT("overlaps another piece");
	case EGaspBuildCheck::BlocksRig: return TEXT("in the way of the rig's railing, cabin or canisters");
	case EGaspBuildCheck::BlocksPlayer: return TEXT("in the way of the player");
	case EGaspBuildCheck::OnlyOnePerRig: return TEXT("the rig already has one");
	default: return TEXT("?");
	}
}

FName GaspBuild::RemovedSink()
{
	static const FName Name(TEXT("Deconstructed"));
	return Name;
}

const TArray<FGaspPieceDef>& GaspBuild::GetPieces()
{
	// One line per piece, in wheel order (clockwise from the top). Masses are steel greybox estimates; volumes are
	// internal, m^3 (a 14 cm bore half-metre pipe holds about 7.7 litres).
	static const TArray<FGaspPieceDef> Pieces = {
		BuildFrame(),
		BuildPipe(TEXT("PipeStraight"), TEXT("Straight pipe"), EGaspPieceKind::Pipe, 9.0, 0.0077, { FVector(1.f, 0.f, 0.f), FVector(-1.f, 0.f, 0.f) }),
		BuildPipe(TEXT("PipeElbow"), TEXT("Elbow"), EGaspPieceKind::Pipe, 8.0, 0.0077, { FVector(1.f, 0.f, 0.f), FVector(0.f, 1.f, 0.f) }),
		BuildPipe(TEXT("PipeTee"), TEXT("Tee"), EGaspPieceKind::Pipe, 12.0, 0.0115, { FVector(1.f, 0.f, 0.f), FVector(-1.f, 0.f, 0.f), FVector(0.f, 1.f, 0.f) }),
		BuildValve(),
		BuildTank(),
		BuildScoop(),
		BuildCondenser(),
		BuildBurner(),
		BuildReactor(),
		BuildEngine(),
		BuildSeparator(),
	};
	return Pieces;
}

const FGaspPieceDef* GaspBuild::FindPiece(FName Id)
{
	return GetPieces().FindByPredicate([Id](const FGaspPieceDef& Def) { return Def.Id == Id; });
}

int32 GaspBuild::FindPieceIndex(FName Id)
{
	return GetPieces().IndexOfByPredicate([Id](const FGaspPieceDef& Def) { return Def.Id == Id; });
}

int32 GaspBuild::NormaliseTurns(int32 Turns)
{
	return ((Turns % 4) + 4) % 4;
}

FVector GaspBuild::RotateQuarter(const FVector& V, int32 Turns)
{
	switch (NormaliseTurns(Turns))
	{
	case 1: return FVector(-V.Y, V.X, V.Z);
	case 2: return FVector(-V.X, -V.Y, V.Z);
	case 3: return FVector(V.Y, -V.X, V.Z);
	default: return V;
	}
}

FBox GaspBuild::PlacedBounds(const FGaspPieceDef& Def, const FGaspPlacement& Placement)
{
	const FVector A = RotateQuarter(Def.Bounds.Min, Placement.Turns);
	const FVector B = RotateQuarter(Def.Bounds.Max, Placement.Turns);
	return FBox(A.ComponentMin(B) + Placement.Centre, A.ComponentMax(B) + Placement.Centre);
}

FVector GaspBuild::PlacedPortLocation(const FGaspPieceDef& Def, const FGaspPlacement& Placement, int32 PortIndex)
{
	return Placement.Centre + RotateQuarter(Def.Ports[PortIndex].Location, Placement.Turns);
}

FVector GaspBuild::PlacedPortDirection(const FGaspPieceDef& Def, const FGaspPlacement& Placement, int32 PortIndex)
{
	return RotateQuarter(Def.Ports[PortIndex].Direction, Placement.Turns);
}

FGaspPlacement GaspBuild::SnapToGrid(const FGaspPieceDef& Def, const FVector& DeckPoint, int32 Turns)
{
	// Odd footprints centre on a cell's centre.
	const double Cell = Def.GridCell;
	FGaspPlacement Placement;
	Placement.PieceId = Def.Id;
	Placement.Turns = NormaliseTurns(Turns);
	Placement.Centre = FVector((FMath::FloorToDouble(DeckPoint.X / Cell) + 0.5) * Cell, (FMath::FloorToDouble(DeckPoint.Y / Cell) + 0.5) * Cell, 0.0);
	return Placement;
}

bool GaspBuild::BoxesOverlap(const FBox& A, const FBox& B)
{
	constexpr double Hair = 0.5;
	return A.Min.X < B.Max.X - Hair && B.Min.X < A.Max.X - Hair
		&& A.Min.Y < B.Max.Y - Hair && B.Min.Y < A.Max.Y - Hair
		&& A.Min.Z < B.Max.Z - Hair && B.Min.Z < A.Max.Z - Hair;
}

double GaspBuild::RayBoxDistance(const FBox& Box, const FVector& Origin, const FVector& Direction)
{
	double Near = 0.0;
	double Far = TNumericLimits<double>::Max();
	for (int32 Axis = 0; Axis < 3; ++Axis)
	{
		const double O = Origin[Axis];
		const double D = Direction[Axis];
		const double Lo = Box.Min[Axis];
		const double Hi = Box.Max[Axis];
		if (FMath::Abs(D) < 1e-12)
		{
			if (O < Lo || O > Hi)
			{
				return -1.0;
			}
			continue;
		}
		double T1 = (Lo - O) / D;
		double T2 = (Hi - O) / D;
		if (T1 > T2)
		{
			Swap(T1, T2);
		}
		Near = FMath::Max(Near, T1);
		Far = FMath::Min(Far, T2);
		if (Near > Far)
		{
			return -1.0;
		}
	}
	return Near;
}

int32 GaspBuild::WheelSliceForStick(const FVector2D& Stick, int32 SliceCount)
{
	if (SliceCount <= 0 || Stick.Size() < WheelDeadZone)
	{
		return INDEX_NONE;
	}
	// Clockwise from straight up: up is 0 degrees, right 90.
	double Degrees = FMath::RadiansToDegrees(FMath::Atan2(Stick.X, Stick.Y));
	const double Slice = 360.0 / SliceCount;
	Degrees = FMath::Fmod(Degrees + Slice * 0.5 + 720.0, 360.0);
	return FMath::Clamp((int32)FMath::FloorToDouble(Degrees / Slice), 0, SliceCount - 1);
}

FVector2D GaspBuild::WheelStickForSlice(int32 Slice, int32 SliceCount)
{
	const double Radians = FMath::DegreesToRadians(360.0 * Slice / FMath::Max(1, SliceCount));
	return FVector2D(FMath::Sin(Radians), FMath::Cos(Radians));
}
