# Art D, softened take (Steve's pick of the OpenPixel sprite, made less boxy), 2026-12-03.
# Drawn new by hand, same palette and 48 px height as welder_map.py, true side view facing right.
# Changes from welder_map.py: slight forward lean (head and shoulders 2 px ahead of the feet), rounder and
# lumpier pack with a strapped bedroll, a strap over the shoulder, a bend at the elbow with the hand a little
# forward, a belt at the waist, folds in the coat, a hem that flares at the back, knees not locked, a little
# rust and soot.
# 2026-12-03, Steve: the first mask stuck out like a duck's bill. Now a flat half-mask over the mouth and jaw,
# the nose showing, and a small dull-steel filter under the chin pointing down, joined to the hose.
# Run: uv run --with pillow python welder_soft_map.py   (writes welder_soft.json, plus PNGs)
import json, os
from PIL import Image
from welder_map import PAL, load, to_image, to_openpixel
PAL.update({'W': '#55524a', 'w': '#7d786c'})  # dull steel for the mask filter

MAP = """
..............OO.OOO
............OOihhihhhOO
...........OhihHiihhHhiO
...........OHhiHhhihhhhiO
...........OHHhhbbbbbGgGO
...........OHhhhhhhskGLGO
....OOOOOO.OHhhhhhsskGGGO
..OrrRrrbrROHhhhSskkkOkkO
.ORrrRrrbrROHhhSsskkkkkkkO
.ORRrrRRbRRROHhSMMMmmmmMO
..OORRRRbRROOOHSSSMmmmMO
...OXXXXXXXOzzzzzzZOWwOO
.OOxxxxxxxXOCbbcdeeOWWOO
.OXxxyyxxxXOCbbCeeddOOTO
.OXXXXXXXXXOCcbCeeddCctO
.OxyxxxxxxXOCccCedddCcTO
.ObbbubbbbbOCccCedddCdtO
.OxxxxxxxxXOcccCdeddCtO
OxCCCCCxxxXOcccCdeddCTO
OxCyyyCxxxXOcccCdeddCtO
OxCyuyCxxxXOccccCdddCtO
OxCyyyCxxxOCccccCCdeddO
OxCyyyCxxxOCbbbbbCdeddO
OxCCCCCxxxOCbbubbCdeddO
OxxxxxxxxxOCccccdCddddO
.OxxxxxyxxOCccdccCCCCCO
.ObbbubbbbOCccdccObnnbO
.OxxxxxxxXOCcdcccObbnbO
.OXxxxxxxXOCcdcccOOOOOO
..OXxxxxXXOCcdcccdcccdO
...OXXXXXOOCcdccccdccdO
....OOOOOOOCcRcccdcccdO
.........OCCdccccdcccdcO
........OCCcdcccRcdccdcO
........OOOOOOOOOOOOOOOO
...........OPPPOppppO
...........OPPPOppppO
............OPPPOppppO
............OPPPOpPppO
............OPPPOppppO
...........OPPPOppppO
...........OPPPOppppO
...........OBBBObnnbO
...........OBBBObbbbO
...........OBBBObbbnbO
..........OBBBBObbbbnbO
..........OBBBBOBBBBBBO
..........OOOOOOOOOOOOO
"""

if __name__ == '__main__':
    here = os.path.dirname(os.path.abspath(__file__))
    rows = load(MAP)
    data = to_openpixel(rows, 'Main character, standing, side view facing right (softened)')
    json.dump(data, open(os.path.join(here, 'welder_soft.json'), 'w'))
    im = to_image(rows)
    im.save(os.path.join(here, 'welder_soft-1x.png'))
    im.resize((128, 192), Image.NEAREST).save(os.path.join(here, 'welder_soft-4x.png'))
    print('ok')
