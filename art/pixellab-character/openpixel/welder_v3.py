# Art D, version 3 (2026-12-03): the 48 px player redrawn by hand to follow Steve's painted three-variant
# picture (art/pixellab-character/reference-steve-air-variants.png, reference only; no pixels taken from it).
# Steve chose: a 48 px sprite in play, plus a large detailed portrait elsewhere (portrait still to come).
# From the picture: lighter tan coat with a stand-up collar and brass buckles down the front, shorter coat
# showing more leg, grey trousers with a patched knee, tall boots with buckled straps, chunky dark gloves,
# spikier lighter hair with a friendly eye and a brass clip, a riveted full mask with an orange eye, an ear
# ring and a toothed jaw guard, and the steel helmet with a square brass faceplate.
# Three heads on one body, so the game can swap them with the air:
#   welder_v3_face   : safe air
#   welder_v3_mask   : bad air, full riveted mask
#   welder_v3_helmet : bad air, round steel helmet
# Run: uv run --with pillow python welder_v3.py
import json, os, sys
from PIL import Image

PAL = {
    'O': '#2a1a12',                                            # outline, dark warm brown
    'H': '#4e2e18', 'h': '#7e4c26', 'i': '#a8703a',            # hair
    'S': '#9a6448', 's': '#c48a64', 'k': '#e0aa80', 'E': '#1e1410',  # skin, eye
    'G': '#8a6a30', 'g': '#d0aa5a', 'U': '#6a4e24',            # brass: mid, light, dark
    'C': '#5e3c1e', 'c': '#86592e', 'd': '#a8743e', 'e': '#c8925a',  # coat, tan
    'T': '#3a2c22',                                            # undercoat
    'X': '#3a2c21', 'x': '#574231', 'y': '#735a40',            # pack canvas
    'R': '#7a3418', 'r': '#b0552a',                            # bedroll
    'b': '#4a2e1c', 'n': '#6e4a2e', 'u': '#c9a050',            # leather strap, buckle
    'K': '#3a2518', 'j': '#5a3a26',                            # gloves
    'P': '#3e3c3c', 'p': '#5a5856', 'Q': '#86827a',            # trousers, patch / grey metal
    'B': '#4a2c1a', 'N': '#6e4426',                            # boots
    'M': '#3a2a20', 'm': '#5e4434',                            # mask iron
    'A': '#9a2e1a', 'a': '#e8642a', 'q': '#ffc080',            # mask eye lens
    'W': '#4c4840', 'w': '#6c675c', 'v': '#948d7e',            # helmet steel
    'L': '#3e5a5e', 'l': '#9ab8b4',                            # helmet glass
    'F': '#8a6a30', 'f': '#c9a050', 'z': '#4e4038', 'Z': '#2f2722',  # helmet filter, hose
}

BODY = r'''
.OOxxxxxxxXOCbbcdeeedcdO
.OXxxyyxxxXOCbbCeeddCcdO
.OXXXXXXXXXOCcbCeeddCcuO
.OxyxxxxxxXOCccCedddCcdO
.ObbbubbbbbOCccCedddCcdO
.OxxxxxxxxXOcccCdeddCcuO
OxCCCCCxxxXOcccCdeddCcdO
OxCyyyCxxxXOcccCdeddCcdO
OxCyuyCxxxXOccccCdddCcuO
OxCyyyCxxxOCccccccCdeddCO
OxCyyyCxxxOCbbbbbCdeddCO
OxCCCCCxxxOCbbubbCdeddCO
OxxxxxxxxxOCccccdCddddCO
.OxxxxxyxxOCccdccOKjjKKO
.ObbbubbbbOCccdccOKjjjKO
.OxxxxxxxXOCcdcccOKKjKKO
.OXxxxxxxXOCcdccccOOOOOO
..OXxxxxXXOCcdcccdcccudO
...OXXXXXOOCcdccccdccddO
....OOOOOCCcdcccRcdccddO
........OOOOOOOOOOOOOOOO
...........OPPPOppppO
...........OPPPOppppO
...........OPPPOpQQpO
...........OPPPOpQQpO
...........OPPPOppppO
...........OPPPOppppO
..........OBNBBOBNNBBO
...........OBBBOBNNBO
...........ObubObuubO
...........OBBBOBNNBO
...........OBBBOBNNBO
...........OBBBOBNNNBO
..........OBBBBOBNNNNBO
..........OBBBBOBBBBBBBO
..........OOOOOOOOOOOOOO
'''

HEADS = {
'face': r'''
..............O..OO
............OOhOOhiOOhO
...........OhhihhhiihhhO
..........OHhihhhhihhihO
..........OHHhhhhhhgGhiO
...........OHhhhhhhskkhhO
....OOOOOO.OHhhhhSskkEkkO
..OrrRrrbrROHhhhhSkkkEkkO
.ORrrRrrbrROHhhhSskkkkkkkO
.ORRrrRRbRRROdhSskkkkSkkO
..OORRRRbRROOdeSSssskkkO
...OXXXXXXXOCdedSSOOOOO
''',
'mask': r'''
..............OOOOO
............OOMmmmmOO
...........OMmmgmmmmMO
..........OMmmmmmmmmmMO
..........OMmmgmmmmgmmmMO
...........OMmmmmmMAaAMmO
....OOOOOO.OMmUgUmMaqaMmO
..OrrRrrbrROMmgMgmMAaAMmO
.ORrrRrrbrROMmUgUmMMMMMmmO
.ORRrrRRbRRROdMmmMQMQMQMO
..OORRRRbRROOdeMmMQMQMMO
...OXXXXXXXOCdedOOOOOOO
''',
'helmet': r'''
...............OOOOO
.............OOwwwwwOO
............OwwvvwwwwwO
...........OWwvwwwwwwwO
...........OWwwwwwwGGGGGO
...........OWwwwwwGlLLLGO
....OOOOOO.OWwwwwwGLSOLGO
..OrrRrrbrROWwrwwwGLSSLGO
.ORrrRrrbrROWwwwwwGLLLLGO
.ORRrrRRbRRROWwwwwGGGGGGO
..OORRRRbRROOWFfFWWWWWWO
...OXXXXXXXOzZOGGgGGGGO
''',
}

def rows_of(text):
    return [r.ljust(32, '.') for r in text.strip('\n').split('\n')]

def build(head):
    rows = rows_of(HEADS[head]) + rows_of(BODY)
    bad = [(i, len(r)) for i, r in enumerate(rows) if len(r) != 32]
    if bad or len(rows) != 48:
        sys.exit(f'{head}: rows={len(rows)} bad widths={bad}')
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch != '.' and ch not in PAL:
                sys.exit(f'{head}: unknown key {ch!r} at {x},{y}')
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
    for head in HEADS:
        rows = build(head)
        json.dump(to_openpixel(rows, f'Main character v3, standing, side view facing right, {head}'),
                  open(os.path.join(here, f'welder_v3_{head}.json'), 'w'))
        im = to_image(rows)
        im.save(os.path.join(here, f'welder_v3_{head}-1x.png'))
        im.resize((128, 192), Image.NEAREST).save(os.path.join(here, f'welder_v3_{head}-4x.png'))
    print('ok')
