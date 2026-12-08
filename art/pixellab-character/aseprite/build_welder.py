# Art D, Aseprite take: writes build_welder.lua, which Aseprite runs headless to build welder.aseprite
# with named layers (pack, far leg, coat, near leg, head, near arm), ready for animation.
# Default: exactly the OpenPixel drawing (Steve's pick, 2026-12-03), split into layers.
# --combined: the earlier version, with the rounder workbench-style head on the OpenPixel body
#   (written to combined-welder.*). All drawn by hand.
# Run: uv run --with pillow python build_welder.py [--combined], then
#   "C:/Program Files/Aseprite/Aseprite.exe" -b --script build_welder.lua
import os, re, sys
here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(here, '..', 'openpixel'))
import welder_map as wm
COMBINED = '--combined' in sys.argv

HEAD = r'''
..............OOOOO
............OOihhihhOO
...........OhhhihhGggG
..........OihhhhhhGlLGO
..........OhhhbbbbGLLGO
....OOOO..OHhhhhssGGGGO
..OORRRROOOHhhSssskkksO
.ORrrrrrrROHhhSsskkOkkO
.ORRrrRRRROHhSsskMmmmmMO
.ORRRrrRRROOHSssSMmmmmMO
.OORRRRRROO.OSSSOMMMMOFfFO
.OXXXXXXXXOzzzzzZOOOOOFFFO
.OXxxxxxxXOZZcdeeedcTOOOOO
'''

def build_rows():
    body = [r.ljust(32, '.') for r in wm.MAP.strip('\n').split('\n')]
    rows = body
    if COMBINED:
        head = [r.ljust(32, '.') for r in HEAD.strip('\n').split('\n')]
        rows = head + body[len(head):]
    assert len(rows) == 48 and all(len(r) == 32 for r in rows), [len(r) for r in rows]
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            assert ch == '.' or ch in wm.PAL, (x, y, ch)
    return rows

def layer_of(x, y):
    if COMBINED and y <= 10:
        return 'pack' if x <= 9 else 'head'
    if not COMBINED and y <= 10:
        # the bedroll's right edge steps out under the back of the head
        edge = 8 if y <= 8 else (9 if y == 9 else 10)
        return 'pack' if y >= 6 and x <= edge else 'head'
    if not COMBINED and y == 11 and x >= 17:
        return 'head'  # underside of the mask
    if y <= 31 and x <= 10:
        return 'pack'
    if y >= 35:
        return 'far_leg' if x <= 14 else 'near_leg'
    if 12 <= y <= 20 and 13 <= x <= 18:
        return 'near_arm'
    if 21 <= y <= 28 and 14 <= x <= 19:
        return 'near_arm'
    return 'coat'

ORDER = ['pack', 'far_leg', 'coat', 'near_leg', 'head', 'near_arm']  # back to front

def main():
    rows = build_rows()
    per = {k: [] for k in ORDER}
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch != '.':
                per[layer_of(x, y)].append((x, y, wm.PAL[ch]))
    pre = 'combined-' if COMBINED else ''
    out = os.path.join(here, pre + 'welder.aseprite').replace('\\', '/')
    png = os.path.join(here, pre + 'welder-1x.png').replace('\\', '/')
    L = ['local spr = Sprite(32, 48, ColorMode.RGB)',
         'local first = spr.layers[1]']
    for i, name in enumerate(ORDER):
        if i == 0:
            L.append(f'local lay = first; lay.name = "{name}"')
        else:
            L.append(f'lay = spr:newLayer(); lay.name = "{name}"')
        L.append('local img = Image(32, 48, ColorMode.RGB)' if i == 0 else 'img = Image(32, 48, ColorMode.RGB)')
        for x, y, hx in per[name]:
            r, g, b = int(hx[1:3], 16), int(hx[3:5], 16), int(hx[5:7], 16)
            L.append(f'img:drawPixel({x},{y},Color{{r={r},g={g},b={b},a=255}})')
        L.append('spr:newCel(lay, 1, img, Point(0,0))')
    L.append(f'spr:saveAs("{out}")')
    L.append(f'spr:saveCopyAs("{png}")')
    open(os.path.join(here, 'build_welder.lua'), 'w').write('\n'.join(L) + '\n')
    print({k: len(v) for k, v in per.items()})

if __name__ == '__main__':
    main()
