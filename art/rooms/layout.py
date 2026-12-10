"""Shared room geometry. Piece coordinates are the finished piece: 220 x 200 px (110 x 100 game units at 2 px a unit).

A piece is the slot's fixed frame (side walls with the doorways, ceiling beam with the ladder hatch, floor beam),
which is the same in every piece, plus the room's interior painted inside it. Gemini paints only interiors on the
room sheets, so the doorways and hatch can never drift; the frame comes from the empty-slot sheet.
"""
PW, PH = 220, 200           # finished piece
WALL = 14                   # side wall thickness
CEIL = 10                   # ceiling beam
FLOOR = 190                 # floor line (top of the floor beam); the beam runs to the bottom edge
DOOR_H = 138                # doorway height, sitting on the floor line
DOOR_TOP = FLOOR - DOOR_H   # 52
HATCH_X0, HATCH_X1 = 90, 130  # ladder opening in the ceiling, 40 px wide, centred
IX0, IY0, IX1, IY1 = WALL, CEIL, PW - WALL, FLOOR   # interior: 192 x 180
IW, IH = IX1 - IX0, IY1 - IY0

# Sheets are 1:1 at 2K (2048 x 2048): four boxes in a 2 x 2 grid, read like text: D C / B A.
SW = SH = 2048
CLASSES = ["d", "c", "b", "a"]
ROOMS = ["boiler", "cargo", "map", "sonar", "tank", "forge", "storm"]

def boxes(w_over_h):
    """Top-left corners and size of the four boxes for a box shape, as big as fits."""
    bw = (SW - 3 * 40) // 2
    bh = round(bw / w_over_h)
    gy = (SH - 2 * bh) // 3
    gx = (SW - 2 * bw) // 3
    return [(gx + c * (bw + gx), gy + r * (bh + gy)) for r in range(2) for c in range(2)], bw, bh

def openings():
    """Rectangles (x0, y0, x1, y1) in piece px that must read as dark openings."""
    return {"left_door": (0, DOOR_TOP, WALL, FLOOR), "right_door": (PW - WALL, DOOR_TOP, PW, FLOOR),
            "hatch": (HATCH_X0, 0, HATCH_X1, CEIL)}
