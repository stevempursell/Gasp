// Building on the rig (backlog F7): the piece table and the grid geometry every piece shares.
//
// Everything here is in the deck's frame (as AGaspRig: origin at the deck's top centre, X bow, Y starboard, Z up),
// in centimetres. Pieces turn only in quarter turns about Z, so every port lands exactly on the grid and two ends
// that meet coincide exactly.
//
// Two grids:
// - Pipes and machines sit on a 50 cm grid. A piece's footprint is an odd number of cells, so its centre is a cell
//   centre and its ports (pipe ends and machine nozzles) sit on cell faces, 50 cm above the floor. Two pieces in
//   neighbouring cells therefore meet end to end, which is what makes rigid pipe runs straight, as in Stationeers.
// - Frame tiles sit on a 200 cm grid lined up with the deck's edges. They extend the floor outboard of the deck.
//
// To add a piece, add one entry to the table in GaspBuildPieces.cpp.

#pragma once

#include "CoreMinimal.h"

enum class EGaspPieceKind : uint8
{
	/** A floor tile that extends the deck. No fluid. */
	Frame,
	/** A rigid pipe section: one fluid volume joining all its ends. */
	Pipe,
	/** An inline valve: two fluid volumes, one per end, with an F3 valve between them. */
	Valve,
	/** A pressure tank: one fluid volume. */
	Tank,
	/** A scoop: a compressor that takes in air (an F3 scoop on its own volume). Run and stopped with the rig's others. */
	Scoop,
	/** The reactor and its exchanger (F4's). No fluid of ours: its coolant loop is inside the heat model. One per rig. */
	Reactor,
	/** A burner (F4's): two inlet volumes, fuel (hydrogen) on its first end and oxygen on its second. One per rig. */
	Burner,
	/** A condenser: one volume joining both ends, cooled to a set temperature while it runs. */
	Condenser,
	/** F19: the engine: two inlet volumes, methane on its first end and oxygen on its second, and a propeller on a mast
	 *  that swings round to push the rig any way. One per rig. */
	Engine,
	/** F19: a methane separator: a scoop that keeps only the air's methane. Run and stopped with the scoops. */
	Separator,
};

enum class EGaspPieceShape : uint8
{
	Box,
	/** The engine cylinder: axis along Z before rotation. */
	Cylinder,
	/** The engine cone: tip towards +Z before rotation. */
	Cone,
};

/** One greybox part of a piece's look, in the piece's own frame. */
struct FGaspPieceShapeDef
{
	EGaspPieceShape Shape = EGaspPieceShape::Box;
	FVector Centre = FVector::ZeroVector;
	/** Full size before rotation, cm (a cylinder's diameter is X and Y, its length Z). */
	FVector Size = FVector(100.f);
	FRotator Rotation = FRotator::ZeroRotator;
	FLinearColor Colour = FLinearColor::Gray;
	/** Shows state: a valve's handwheel, green open and red closed. */
	bool bIndicator = false;
	/** F19: turns with the engine's heading, about the piece's vertical axis through its centre. */
	bool bSwivel = false;
	/** F19: spins with the propeller, about the swivelling head's X axis through FGaspPieceDef::SpinHub. */
	bool bSpin = false;
};

/** A pipe end or machine nozzle: where it is and which way it faces, in the piece's own frame. */
struct FGaspPortDef
{
	FVector Location = FVector::ZeroVector;
	/** Unit axis vector pointing out of the piece. */
	FVector Direction = FVector::ForwardVector;
};

/** One line of the piece table. */
struct GASP_API FGaspPieceDef
{
	FName Id;
	/** What the wheel shows. */
	FString Label;
	EGaspPieceKind Kind = EGaspPieceKind::Pipe;

	/** Grid cell size, cm, and the footprint's width in cells (odd). */
	float GridCell = 50.f;
	int32 FootprintCells = 1;

	/** The space the piece takes up, in its own frame. Placement refuses overlaps of this box. */
	FBox Bounds = FBox(ForceInit);

	/** Dry mass, kg. */
	double DryMassKg = 0.0;

	/** Internal volume of each fluid volume, m^3 (a valve has one per side). Zero for a frame. */
	double FluidVolume = 0.0;

	TArray<FGaspPortDef> Ports;
	TArray<FGaspPieceShapeDef> Shapes;

	/** At most one of these on a rig (the reactor and the burner: F4 models one of each; F19's engine). */
	bool bOnePerRig = false;

	/** F19: the propeller's hub in the piece's own frame, cm (the spinning shapes turn about it). */
	FVector SpinHub = FVector::ZeroVector;

	bool CarriesFluid() const { return FluidVolumeCount() > 0; }

	/** How many F3 volumes the piece adds: two for a valve or a burner, none for a frame or the reactor. */
	int32 FluidVolumeCount() const
	{
		switch (Kind)
		{
		case EGaspPieceKind::Frame:
		case EGaspPieceKind::Reactor:
			return 0;
		case EGaspPieceKind::Valve:
		case EGaspPieceKind::Burner:
		case EGaspPieceKind::Engine:
			return 2;
		default:
			return 1;
		}
	}
};

/** Where a piece goes: which one, its centre on the deck (cm, deck frame, on the floor) and its quarter turns. */
struct GASP_API FGaspPlacement
{
	FName PieceId;
	FVector Centre = FVector::ZeroVector;
	/** Quarter turns about Z, 0 to 3: each is +90 degrees of yaw (X towards Y, clockwise seen from above). */
	int32 Turns = 0;

	bool operator==(const FGaspPlacement& Other) const
	{
		return PieceId == Other.PieceId && Centre == Other.Centre && Turns == Other.Turns;
	}
};

/** Why a placement was refused. */
enum class EGaspBuildCheck : uint8
{
	Ok,
	UnknownPiece,
	/** Some of it would hang over the sky: not over the deck or a frame tile. */
	OffRig,
	/** A frame tile over the deck itself (the deck is already floor). */
	OverlapsDeck,
	/** A frame tile that touches neither the deck's edge nor another tile. */
	NotAdjacent,
	/** It would overlap a piece already placed. */
	OverlapsPiece,
	/** It would overlap the rig's railings, cabin or oxygen canisters. */
	BlocksRig,
	/** It would overlap the player. */
	BlocksPlayer,
	/** The rig already has one of these (a reactor, a burner or an engine). */
	OnlyOnePerRig,
};

GASP_API const TCHAR* LexToString(EGaspBuildCheck Check);

namespace GaspBuild
{
	/** Height of every port above the floor, cm. */
	inline constexpr float PortHeight = 50.f;

	/** The pipe and machine grid, and the frame grid, cm. */
	inline constexpr float PipeCell = 50.f;
	inline constexpr float FrameCell = 200.f;

	/** How far from the eye the player can build or remove, cm. Generous, for a gamepad. */
	inline constexpr float Reach = 600.f;

	/** How far the aim point can be from a free pipe end to snap onto it, cm (floor distance). */
	inline constexpr float EndSnapRadius = 40.f;

	/** How far the player can turn a valve from, cm. */
	inline constexpr float ValveReach = 300.f;

	/** Where the fluid of a removed piece goes (F3's DeconstructPiece sink). */
	GASP_API FName RemovedSink();

	/** Every piece, in wheel order. */
	GASP_API const TArray<FGaspPieceDef>& GetPieces();
	GASP_API const FGaspPieceDef* FindPiece(FName Id);
	GASP_API int32 FindPieceIndex(FName Id);

	/** Rotates a piece-frame vector by quarter turns about Z, exactly (no trigonometry). */
	GASP_API FVector RotateQuarter(const FVector& V, int32 Turns);
	GASP_API int32 NormaliseTurns(int32 Turns);

	/** The yaw of a number of quarter turns, degrees. */
	inline float TurnsToYaw(int32 Turns) { return 90.f * (float)NormaliseTurns(Turns); }

	/** The piece's bounds in the deck frame. */
	GASP_API FBox PlacedBounds(const FGaspPieceDef& Def, const FGaspPlacement& Placement);

	/** A port's location and direction in the deck frame. */
	GASP_API FVector PlacedPortLocation(const FGaspPieceDef& Def, const FGaspPlacement& Placement, int32 PortIndex);
	GASP_API FVector PlacedPortDirection(const FGaspPieceDef& Def, const FGaspPlacement& Placement, int32 PortIndex);

	/** The grid placement whose cell holds a deck-frame point (the centre goes to that cell's centre, on the floor). */
	GASP_API FGaspPlacement SnapToGrid(const FGaspPieceDef& Def, const FVector& DeckPoint, int32 Turns);

	/** True when two boxes overlap by more than a hair (touching faces do not count). */
	GASP_API bool BoxesOverlap(const FBox& A, const FBox& B);

	/** Distance along a ray to where it enters a box, or a negative number if it misses. */
	GASP_API double RayBoxDistance(const FBox& Box, const FVector& Origin, const FVector& Direction);

	/** The wheel's slice for a stick position (clockwise from straight up), or INDEX_NONE inside the dead zone. */
	GASP_API int32 WheelSliceForStick(const FVector2D& Stick, int32 SliceCount);

	/** A stick position that picks a slice: the unit vector through the slice's middle. */
	GASP_API FVector2D WheelStickForSlice(int32 Slice, int32 SliceCount);

	/** Stick deflection needed to pick a wheel slice. */
	inline constexpr float WheelDeadZone = 0.5f;
}
