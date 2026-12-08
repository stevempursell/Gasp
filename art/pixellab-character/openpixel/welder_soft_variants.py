# Art D: two head variants of the softened sprite (Steve, 2026-12-03: "a full helmet/mask when outside
# breathable air and no mask when breathing safely"). Same body as welder_soft_map.py, so the game can swap
# the sprite when the air changes. Drawn by hand.
#   welder_soft_nomask.*  : safe air. Bare face, goggles still on the forehead, no hose or filter.
#   welder_soft_fullmask.*: unbreathable air, the current pick. Fitted full-face mask (see FULLMASK).
#   welder_soft_helmet.*  : unbreathable air, earlier try. Round steel helmet, brass rim, glass faceplate, filter at the
#                           back of the helmet joined by the hose to the pack.
# Run: uv run --with pillow python welder_soft_variants.py
import json, os, re
from PIL import Image
from welder_map import PAL, load, to_image, to_openpixel
import welder_soft_map as soft

PAL.update({'W': '#4c4840', 'w': '#6c675c', 'v': '#948d7e'})  # weathered steel: dark, mid, highlight
PAL.update({'A': '#9a2e1a', 'a': '#d9582a', 'q': '#ffb070'})  # mask eye lens: deep, bright, glint

NOMASK = {
    9:  ".ORRrrRRbRRROHhSsskkkkSkO",
    10: "..OORRRRbRROOOHSSSsssskkO",
    11: "...OXXXXXXXOCcdSSSSOOOO",
    12: ".OOxxxxxxxXOCbbcdeeedcTO",
    13: ".OXxxyyxxxXOCbbCeeddCcTO",
}

# Full-face mask (Steve: "more like Starlord"). An original fitted mask in that spirit, not a copy: it follows
# the head's shape, with one big rust-orange eye lens, a ridged mouth grille, a brass disc over the ear,
# and the hair still showing. The hose runs from the jaw to the pack.
FULLMASK = {
    4:  "...........OHHhhhhMmmmmmO",
    5:  "...........OHhhhhMmmMMMmO",
    6:  "....OOOOOO.OHhhGGMmMaqMmO",
    7:  "..OrrRrrbrROHhGWGMmMAaMmO",
    8:  ".ORrrRrrbrROHhhGGMmmMMmmMO",
    9:  ".ORRrrRRbRRROHhMmmmMwMwMwO",
    10: "..OORRRRbRROOOHMmmMwMwMmO",
    11: "...OXXXXXXXOzzzZOOOOOOOO",
    12: ".OOxxxxxxxXOCbbcdeeedcTO",
    13: ".OXxxyyxxxXOCbbCeeddCcTO",
}

HELMET = {
    0:  "...............OOOOO",
    1:  ".............OOwwwwwOO",
    2:  "............OwwvvwwwwwO",
    3:  "...........OWwvwwwwwwwO",
    4:  "...........OWwwwwwwGGGGGO",
    5:  "...........OWwwwwwGlLLLGO",
    6:  "....OOOOOO.OWwwwwwGLSOLGO",
    7:  "..OrrRrrbrROWwrwwwGLSSLGO",
    8:  ".ORrrRrrbrROWwwwwwGLLLLGO",
    9:  ".ORRrrRRbRRROWwwwwGGGGGGO",
    10: "..OORRRRbRROOWFfFWWWWWWO",
    11: "...OXXXXXXXOzZOGGgGGGGO",
    12: ".OOxxxxxxxXOCbbcdeeedcTO",
    13: ".OXxxyyxxxXOCbbCeeddCcTO",
}

def variant(rep):
    m = re.search(r'\n(.*)\n', soft.MAP, re.S)
    rows = soft.MAP.strip('\n').split('\n')
    for k, v in rep.items():
        rows[k] = v
    return load('\n'.join(rows))

if __name__ == '__main__':
    here = os.path.dirname(os.path.abspath(__file__))
    for name, rep, title in [('nomask', NOMASK, 'no mask (safe air)'), ('helmet', HELMET, 'helmet (unbreathable air)'),
                             ('fullmask', FULLMASK, 'full-face mask (unbreathable air)')]:
        rows = variant(rep)
        json.dump(to_openpixel(rows, f'Main character, standing, side view facing right, {title}'),
                  open(os.path.join(here, f'welder_soft_{name}.json'), 'w'))
        im = to_image(rows)
        im.save(os.path.join(here, f'welder_soft_{name}-1x.png'))
        im.resize((128, 192), Image.NEAREST).save(os.path.join(here, f'welder_soft_{name}-4x.png'))
    print('ok')
