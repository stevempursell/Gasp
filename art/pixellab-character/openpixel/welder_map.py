# Art D, take 2: the main character drawn by hand, pixel by pixel, at the 48 px player height.
# Design follows Steve's asset sheet (reference 7): short messy brown hair, long open brown coat,
# big backpack with a bedroll. Added for the unbreathable air: goggles on the forehead, a mask with a
# brass filter, and a hose from the mask over the shoulder to the pack. True side view, facing right.
# Run: uv run --with pillow python welder_map.py   (writes welder.json for OpenPixel, plus PNGs)
import json, sys, os
from PIL import Image

PAL = {
    'O': '#2a1a12',  # outline, dark warm brown (never black)
    'H': '#2c1a11', 'h': '#4a2c1a', 'i': '#6e4228',            # hair
    'S': '#8a5a40', 's': '#b98260', 'k': '#d29c74',            # skin
    'G': '#9a7232', 'g': '#d0aa5a', 'L': '#56645f', 'l': '#a6b4aa',  # goggles: brass rim, smoky lens
    'M': '#3a302a', 'm': '#5a4a3e',                            # mask rubber
    'F': '#8a6a30', 'f': '#c9a050',                            # mask filter, brass
    'Z': '#2f2722', 'z': '#4e4038',                            # hose
    'C': '#3f2a1c', 'c': '#5c3c24', 'd': '#7a5130', 'e': '#966841',  # coat
    'T': '#2f3230', 't': '#474a44',                            # shirt
    'X': '#3a2c21', 'x': '#574231', 'y': '#735a40',            # pack canvas
    'R': '#6e3420', 'r': '#9a5430',                            # bedroll, rust
    'b': '#5a3a26', 'n': '#7a5236', 'B': '#3a251a', 'u': '#c9a050',  # leather, brass buckle
    'P': '#2e2d2e', 'p': '#4a4642',                            # trousers
}

MAP = """
............OO.OOO
..........OOihhihhhOO
.........OhihHiihhHhiO
.........OHhiHhhihhhhiO
.........OHHhhbbbbbGgGO
.........OHhhhhhhskGLGO
...OOOOOOOHhhhhhsskGGGO
.ORrrRrrROHhhhSskkkOkkO
.ORrRRrrROHhhSsskkMmmmMO
.ORrrrrRrROHhSsssMmmmFfFO
..ORRRRRROOOHSSSOMMMMFFFO
.OXXXXXXXXOzzzzzZOOOOOOO
.OXxxxxxxXOZZcdeeedcTO
.OXxxyyxxXOccCeeddCcTO
.OXXXXXXXXOccCeeddCctO
.OxyxxxxxXOccCedddCcTO
.ObbbubbbbOccCedddCdtO
.OxxxxxxxXOccCdeddCctO
.OCCCCCxxXOccCdeddCdTO
.OCyyyCxxXOccCdeddCctO
.OCyuyCxxXOccCCdddCdtO
.OCyyyCxxXObbCCdeddCuO
.OCyyyCxxXObbbCdeddCbO
.OCCCCCxxXOcccCdeddCtO
.OxxxxxxxXOcccCddddCTO
.OxxxxxyxXOcccCCCCCCtO
.ObbbubbbbOcccObnnbOtO
.OxxxxxxxXOcccObbnbOcO
.OXxxxxxxXOCcccOOOOccO
.OXXxxxxXXOccccdccdccO
..OXXXXXXOOccccdcccdcO
...OOOOOOOOCcccdcccdcO
..........OCccccdcccdcO
..........OCcRcccdcccdO
..........OOOOOOOOOOOOO
...........OPPPOppppO
...........OPPPOppppO
...........OPPPOppppO
...........OPPPOpPppO
...........OPPPOppppO
...........OPPPOppppO
...........OPPPOppppO
...........OBBBObnnbO
...........OBBBObbbbO
...........OBBBObbbnbO
..........OBBBBObbbbnbO
..........OBBBBOBBBBBBO
..........OOOOOOOOOOOOO
"""

def load(text):
    rows = [r.ljust(32, '.') for r in text.strip('\n').split('\n')]
    bad = [(i, len(r)) for i, r in enumerate(rows) if len(r) != 32]
    if bad or len(rows) != 48:
        sys.exit(f'bad map: rows={len(rows)} wrong widths={bad}')
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch != '.' and ch not in PAL:
                sys.exit(f'unknown key {ch!r} at {x},{y}')
    return rows

def to_image(rows):
    im = Image.new('RGBA', (32, 48), (0, 0, 0, 0))
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch != '.':
                hx = PAL[ch]
                im.putpixel((x, y), (int(hx[1:3], 16), int(hx[3:5], 16), int(hx[5:7], 16), 255))
    return im

def to_openpixel(rows, name):
    px = [[(PAL[ch] if ch != '.' else None) for ch in r] for r in rows]
    return {"version": 1, "revision": 1, "name": name, "width": 32, "height": 48, "loop": True,
            "layers": [{"id": "body", "name": "Body", "visible": True, "opacity": 1}],
            "frames": [{"durationMs": 120, "layers": [{"layerId": "body", "pixels": px}]}]}

if __name__ == '__main__':
    here = os.path.dirname(os.path.abspath(__file__))
    rows = load(MAP)
    json.dump(to_openpixel(rows, 'Main character, standing, side view facing right'),
              open(os.path.join(here, 'welder.json'), 'w'))
    im = to_image(rows)
    im.save(os.path.join(here, 'welder-1x.png'))
    im.resize((128, 192), Image.NEAREST).save(os.path.join(here, 'welder-4x.png'))
    print('ok')
