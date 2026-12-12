# Puts the Gemini-painted textures (textures_ai/) into a kit output folder, over textures.py's stand-ins.
#   python3 use_ai_textures.py <out_dir>        after textures.py, before kit.py
# Each is tinted so its average colour moves most of the way to the colour its part has on the Second Wind. The tint
# multiplies, so boards, brush strokes and patches keep their contrast. Brick has no painted version, so it keeps
# the stand-in. It also prints how big the jump is across each texture's edges next to the change inside it: about
# 4 or less tiles cleanly, and the first iron, with rust round its rim, was 8 to 11.
import os, sys
import numpy as np
from PIL import Image

OUT = sys.argv[1]
HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "textures_ai")
# name: (the colour to move its average to, how far to move it)
TINT = {"hull": ("6f523c", 0.85), "planks": ("7c5a3e", 0.6), "deck": ("94704a", 0.6), "canvas": ("a8936f", 0.85), "iron": ("5f616b", 0.6)}

for name, (colour, far) in TINT.items():
    a = np.array(Image.open(os.path.join(HERE, name + ".png")).convert("RGB"), float)
    lr = np.abs(a[:, 0] - a[:, -1]).mean() / np.abs(a[:, 1:] - a[:, :-1]).mean()
    tb = np.abs(a[0] - a[-1]).mean() / np.abs(a[1:] - a[:-1]).mean()
    want = np.array([int(colour[i:i + 2], 16) for i in (0, 2, 4)], float)
    a *= 1.0 + (want / a.reshape(-1, 3).mean(0) - 1.0) * far
    Image.fromarray(np.clip(a, 0, 255).astype("uint8")).save(os.path.join(OUT, name + ".png"))
    print("%-7s edge jump: sides %.1f, top and bottom %.1f" % (name, lr, tb))
