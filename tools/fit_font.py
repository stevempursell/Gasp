"""Makes the game's lettering out of Alegreya (SIL Open Font License, no reserved name): one weight, full-height
numbers, and drawn larger in its box so it takes the same room as the font the menus were laid out with.
Usage: fit_font.py prototypes/ship-builder/source/Alegreya-Variable.ttf prototypes/playable-ship/fonts/airship.ttf (from the top folder)"""
import sys
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.pens.transformPen import TransformPen
f = instancer.instantiateVariableFont(TTFont(sys.argv[1]), {"wght": 530})
# The plain numbers sit at different heights. Swap in the ones that all stand as tall as a capital.
names = set(f.getGlyphOrder())
swap = {}
for look in f["GSUB"].table.FeatureList.FeatureRecord:
    if look.FeatureTag == "lnum":
        for i in look.Feature.LookupListIndex:
            for sub in f["GSUB"].table.LookupList.Lookup[i].SubTable:
                sub = getattr(sub, "ExtSubTable", sub)
                swap.update(getattr(sub, "mapping", {}))
taller = f["glyf"]["H"].yMax / f["glyf"]["one.lf"].yMax
for old, tall in swap.items():
    pen = TTGlyphPen(None)
    f.getGlyphSet()[tall].draw(TransformPen(pen, (taller * 0.97, 0, 0, taller, 0, 0)))
    wide, left = f["hmtx"][tall]
    f["glyf"][tall] = pen.glyph()
    f["hmtx"][tall] = (round(wide * taller * 0.97), round(left * taller * 0.97))
    for shape in (old, old.replace(".lf", "") + ".tosf"):
        if shape in f["glyf"].glyphs:
            f["glyf"][shape] = f["glyf"][tall]
            f["hmtx"][shape] = f["hmtx"][tall]
em = f["head"].unitsPerEm
new = round(em * 0.86)
f["head"].unitsPerEm = new
up, down = round(new * 1.04), round(new * 0.31)
f["hhea"].ascent, f["hhea"].descent, f["hhea"].lineGap = up, -down, 0
o = f["OS/2"]; o.sTypoAscender, o.sTypoDescender, o.sTypoLineGap, o.usWinAscent, o.usWinDescent = up, -down, 0, up, down
for n in (1, 4, 16):
    f["name"].setName("Alegreya Airship", n, 3, 1, 0x409)
f.save(sys.argv[2])
import glob, re
have = f.getBestCmap()
want = set("".join(open(p, encoding="utf8").read() for p in glob.glob("prototypes/playable-ship/*.gd")))
print("numbers swapped:", len(swap), "missing:", [hex(ord(c)) for c in want if ord(c) > 126 and ord(c) not in have])
