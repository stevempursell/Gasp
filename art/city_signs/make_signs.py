"""Paints the lettering onto Ember Reach's shop signs. For each sign it crops the city painting round the board (21:9,
so Gemini's answer is the same shape), asks Gemini to letter the name onto the board and change nothing else, then
keeps only the board, as pictures/city/signs/<key>.png, which city.gd draws over the painting in place of text.
Run from F:/Dev/gasp-fable:
  uv run --no-project --with google-genai --with python-dotenv --with pillow python art/city_signs/make_signs.py [key ...]
"""
import subprocess, sys, os
from PIL import Image

HERE = "art/city_signs/"
CITY = "prototypes/playable-ship/pictures/city/city.png"
OUT = "prototypes/playable-ship/pictures/city/signs/"
PICTURE = (-12.9, -648.4, 1761.3, 983.0)   # city.gd PICTURE: where the painting sits, in city units.
# key, words, the board's middle and its size in city units (from city.gd's signs).
SIGNS = [
    ("jobs", "Mission office", (304, -139), (118, 33)),
    ("repair", "Shipwright's yard", (525, -148), (92, 24)),
    ("charts", "Chart room", (1060, -122), (64, 21)),
    ("kettle", "The Kettle", (1300, -141), (82, 28)),
    ("lodgings", "Rooms to let", (1696, -141), (78, 27)),
    ("plaque", "Ember Reach", (154, -127), (50, 30)),
]
STYLE = ("Keep the exact same pixel-art painting style, palette and lighting. The lettering is painted on by hand, "
         "the way a sign painter would: cream or pale gold letters with a thin dark edge, in a sturdy old-fashioned "
         "serif, filling the board neatly with a small margin, every letter clear and spelled exactly. Change nothing "
         "else in the picture: same board, same frame, same everything around it, same size and position.")


def px(u, axis):
    k = 4096.0 / PICTURE[2]
    return (u - PICTURE[axis]) * k


def main():
    want = sys.argv[1:]
    os.makedirs(OUT, exist_ok=True)
    city = Image.open(CITY).convert("RGBA")
    k = city.width / PICTURE[2]
    for key, words, mid, size in SIGNS:
        if want and key not in want:
            continue
        w = size[0] + 40.0
        h = w / (21.0 / 9.0)
        box = (int(px(mid[0] - w / 2, 0)), int(px(mid[1] - h / 2, 1)), int(px(mid[0] + w / 2, 0)), int(px(mid[1] + h / 2, 1)))
        crop = city.crop(box)
        src = HERE + key + "_in.png"
        crop.save(src)
        got = HERE + key + "_out.png"
        small = (" This board is small: letter the two words on two lines, \"Ember\" above \"Reach\", small, with a wide "
                 "margin all round, so the whole of both words sits well inside the board.") if key == "plaque" else ""
        prompt = ("This is a close crop of a pixel-art painting of a floating city. In the middle there is a blank "
                  "wooden shop sign board. Paint the words \"%s\" onto that board.%s %s") % (words, small, STYLE)
        subprocess.run([sys.executable, "tools/paint.py", got, "21:9", "1K", prompt, src], check=True)
        out = Image.open(got).convert("RGBA").resize(crop.size, Image.LANCZOS)
        # Keep only the board itself, a little grown.
        bx0 = int((mid[0] - size[0] / 2 - 3) * k - box[0] - PICTURE[0] * k)
        by0 = int((mid[1] - size[1] / 2 - 3) * k - box[1] - PICTURE[1] * k)
        bx1 = int((mid[0] + size[0] / 2 + 3) * k - box[0] - PICTURE[0] * k)
        by1 = int((mid[1] + size[1] / 2 + 3) * k - box[1] - PICTURE[1] * k)
        board = out.crop((bx0, by0, bx1, by1))
        # Where the painting was see-through (the sky round a hanging sign), keep it see-through.
        board.putalpha(crop.crop((bx0, by0, bx1, by1)).getchannel("A"))
        board.save(OUT + key + ".png")
        print(key, "board", (mid[0] - size[0] / 2 - 3, mid[1] - size[1] / 2 - 3, size[0] + 6, size[1] + 6))


if __name__ == "__main__":
    main()
