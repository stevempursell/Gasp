"""Paints one room picture for the Second Wind's bays, in the hold's painted style.

    paint_room.py new KIND GUIDE.png            the Blender render of KIND in the middle bay, painted as class D
    paint_room.py up KIND CLASS FROM.png        a painted room picture (220 by 200) upgraded to CLASS (c, b or a)

The room goes into the middle bay of the painted hold, between the finished boiler room and empty bay, so Gemini
paints it to match them; the result is lined up with what was sent by search and the middle bay is cut out as
prototypes/playable-ship/pictures/rooms/KIND_CLASS.png. Working files go in art/blender/renders/kit/.
Run from F:/Dev/gasp-fable with:
    uv run --no-project --with google-genai --with python-dotenv --with pillow --with numpy --with opencv-python-headless python art/blender/paint_room.py ...
"""
import sys, os, subprocess
import numpy as np
from PIL import Image, ImageFilter

ROOT = "F:/Dev/gasp-fable/"
R = ROOT + "art/blender/renders/"
K = R + "kit/"
G = ROOT + "prototypes/playable-ship/pictures/"
WIN = (489, 984, 1189, 1284)          # the strip round the hold sent to Gemini, in painting pixels (2 to the unit)
BAY = (8, 118)                        # the middle bay, game x
os.makedirs(K, exist_ok=True)


def px(x, y):
    return int(round((x + 358.4) * 2)), int(round((y + 492.1) * 2))


def ship():
    """The ship as the game draws her: the painting, then the front layer with its openings."""
    b = Image.open(G + "second_wind.png").convert("RGBA")
    f = Image.open(G + "second_wind_front.png").convert("RGBA")
    out = Image.new("RGBA", b.size, (255, 0, 255, 255))
    out.alpha_composite(b)
    return out, f


def middle_mask():
    op = np.array(Image.open(R + "openings_v4.png")) > 128
    m = np.zeros(op.shape, bool)
    x0, _ = px(BAY[0], 0)
    x1, _ = px(BAY[1], 0)
    m[:, x0:x1] = op[:, x0:x1]
    return m


def context(room):
    """The hold with ROOM (an RGBA image the size of the whole painting, or a 220 by 200 picture) in the middle bay."""
    base, front = ship()
    a = np.array(base).astype(float)
    if room.size == (220, 200):
        full = Image.new("RGBA", base.size, (0, 0, 0, 0))
        full.paste(room, px(BAY[0], 22))
        room = full
    r = np.array(room.convert("RGBA")).astype(float)
    m = middle_mask()[:, :, None]
    a[:, :, :3] = np.where(m, r[:, :, :3], a[:, :, :3])
    out = Image.fromarray(a.astype(np.uint8))
    out.alpha_composite(front)
    return out.crop(WIN).convert("RGB")


def paint(inp, out, prompt):
    subprocess.run(["uv", "run", "--no-project", "--with", "google-genai", "--with", "python-dotenv", "--with", "pillow",
                    "python", ROOT + "tools/paint.py", out, "21:9", "2K", prompt, inp, R + "style_ref.png"], check=True)


def align(sent, got):
    """Gemini's picture, scaled and shifted to lie on what was sent. Gemini sometimes zooms in, so every zoom from
    none to half again is tried, and each is matched by normalised correlation."""
    import cv2
    W, H = WIN[2] - WIN[0], WIN[3] - WIN[1]
    pad = 16
    ref = cv2.GaussianBlur(np.array(Image.open(sent).convert("L")).astype(np.float32), (5, 5), 0)
    ref = cv2.copyMakeBorder(ref, pad, pad, pad, pad, cv2.BORDER_REPLICATE)
    P = Image.open(got).convert("RGB")
    g = np.array(P.convert("L")).astype(np.float32)
    best = None
    for s in np.arange(0.97, 1.55, 0.01):
        for k in (0.98, 0.99, 1.0, 1.01):
            tw, th = int(round(W / s)), int(round(H / s * k))
            if tw > ref.shape[1] or th > ref.shape[0]:
                continue
            t = cv2.GaussianBlur(cv2.resize(g, (tw, th), interpolation=cv2.INTER_AREA), (5, 5), 0)
            r = cv2.matchTemplate(ref, t, cv2.TM_CCOEFF_NORMED)
            _, v, _, loc = cv2.minMaxLoc(r)
            if best is None or v > best[0]:
                best = (v, s, k, loc[0] - pad, loc[1] - pad, tw, th)
    v, s, k, x, y, tw, th = best
    out = Image.open(sent).convert("RGB")
    out.paste(P.resize((tw, th), Image.LANCZOS), (x, y))
    print("aligned", round(v, 3), round(s, 2), k, x, y)
    return out


def cut(strip):
    x, y = px(BAY[0], 22)
    return strip.crop((x - WIN[0], y - WIN[1], x - WIN[0] + 220, y - WIN[1] + 200)).convert("RGBA")


STYLE = ("in exactly the same hand-made pixel-art style as the rooms on either side of it and as the second picture "
         "(the same ship): crisp dark outlines, chunky hand-placed shading, a limited warm palette, visible pixels, "
         "no smooth gradients. Its back wall is the same rough weathered boards as the other rooms, its floor the same "
         "worn planks, lit warmly by its own small brass oil lantern with deep shadow in the corners.")
KEEP = ("Keep every object at exactly the same position and size. Keep the rooms on either side, the frame, the "
        "deck and the hull exactly as they are. Keep the flat magenta background. No text.")
WHAT = {
    "sonar": "a sonar room: a workbench along the back wall with a boxy iron listening set with a round glowing green-teal screen and brass dials, a pair of leather earphones hanging on a hook, a brass horn on the wall, cables running up into the deck, a small stool",
    "map": "a chart room: a large hand-drawn chart of floating islands pinned in a frame on the back wall, a wooden chart table with a chart spread on it, brass dividers and a small globe, a barrel of rolled charts",
    "tank": "a tank room: two tall riveted iron tanks on cradles, the left one rust-red for heat and the right one blue-grey for oxygen, each with a brass gauge and a red valve wheel, copper pipes up into the deck; whatever the class, the left tank stays rust-red and the right one blue-grey",
    "forge": "a forge: a brick hearth with glowing coals under an iron hood and flue going up into the deck, an anvil on a tree stump, hammers and tongs hanging on a rack on the back wall, a quench bucket",
    "storm": "a storm battery: a wooden rack of glass cells each holding a crackling blue-white spark, a big coil of copper turns on an iron core, white porcelain insulators and a big brass lever switch with a wooden handle on the back wall, wires running up into the deck",
    "boiler": "a boiler room: a pot-bellied riveted iron boiler with a glowing grate, copper pipes up into the deck, a coal scuttle",
    "cargo": "a cargo hold: stacked wooden crates, burlap sacks, a banded barrel and a shelf of jars",
    "tank3": "a tank room: two tall riveted iron tanks on cradles, the left one rust-red for heat and the right one blue-grey for oxygen, each with a brass gauge and a red valve wheel, and beside them a small dull green-grey iron cylinder for foul air with a flat lid; the small cylinder has one tall narrow sight glass down its front in a brass frame, and that glass is EMPTY and very dark, almost black, all the way down; copper pipes up into the deck; whatever the class, the left tank stays rust-red, the middle one blue-grey and the small one green-grey, and the sight glass stays dark and empty",
    "tank4": "a tank room: two riveted iron tanks on cradles, the left one rust-red for heat and the next one blue-grey for oxygen, each with a brass gauge and a red valve wheel, and on the right two small cylinders: a dull green-grey iron one with a flat lid for foul air, and a copper one with a rounded top for ember gas; each small cylinder has one tall narrow sight glass down its front in a brass frame, and those glasses are EMPTY and very dark, almost black, all the way down; copper pipes up into the deck; whatever the class, the tanks keep their colours (rust-red, blue-grey, green-grey, copper) and the sight glasses stay dark and empty",
    "filter": "a filter room for foul air: on the left a tall glass column glowing with murky green gas, fed by a copper pipe from the deck above; a small iron fan housing with a red hand wheel; a stack of three iron drums packed with charcoal, banded in brass, the top lid propped open; on the right a little blue-grey receiver with a brass gauge and a copper pipe up into the deck; the gas in the column always stays a murky green",
}
CLASS = {
    "c": "Upgrade it to class C: the same room and the same things in the same places, but sound and properly repaired: no patches or rust holes, fresher wood, tidy fittings, a little brass.",
    "b": "Upgrade it to class B: the same room and the same things in the same places, but well made: polished brass trim and gauges, riveted plates, good timber, neat pipe work, a second small lamp.",
    "a": "Upgrade it to class A: the same room and the same things in the same places, but the finest made: gleaming brass and copper, engraved plates, varnished wood, glass and fine instruments, rich warm light.",
}


def main():
    mode, kind = sys.argv[1], sys.argv[2]
    if mode == "new":
        guide = Image.open(sys.argv[3]).convert("RGBA")
        cls = "d"
        sent = K + "%s_d_in.png" % kind
        context(guide).save(sent)
        prompt = ("The first picture is a strip of a pixel-art airship with a cutaway of three rooms below deck between "
                  "wooden posts. The left and right rooms are finished. The middle room is a rough 3D render of %s. "
                  "Repaint the middle room %s Make it look patched together and worn, class D. %s") % (WHAT[kind], STYLE, KEEP)
    else:
        cls, src = sys.argv[3], sys.argv[4]
        sent = K + "%s_%s_in.png" % (kind, cls)
        context(Image.open(src).convert("RGBA")).save(sent)
        prompt = ("The first picture is a strip of a pixel-art airship with a cutaway of three rooms below deck between "
                  "wooden posts. The middle room is %s. %s Paint it %s %s") % (WHAT[kind], CLASS[cls], STYLE, KEEP)
    got = K + "%s_%s_out.png" % (kind, cls)
    paint(sent, got, prompt)
    strip = align(sent, got)
    strip.save(K + "%s_%s_aligned.png" % (kind, cls))
    pic = cut(strip)
    pic.save(G + "rooms/%s_%s.png" % (kind, cls))
    print("wrote", kind, cls)


if __name__ == "__main__":
    main()
