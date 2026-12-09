"""Shrink the cut parts to game size. Each part gets a height in world units; 6 texels a unit."""
import sys
from PIL import Image
PARTS = {0: ("head", 17.0), 2: ("head-mask", 18.4), 4: ("head-helmet", 19.2), 1: ("coat", 30.0), 3: ("pack", 22.0),
         5: ("arm-upper", 10.0), 6: ("arm-lower", 13.0), 10: ("leg-upper", 12.0), 9: ("leg-lower", 14.0)}
for k, (name, tall) in PARTS.items():
    im = Image.open(f"cut/part-{k}.png")
    h = round(tall * 6.0); w = round(im.width * h / im.height)
    im.resize((w, h), Image.LANCZOS).save(f"{sys.argv[1]}/{name}.png")
    print(name, w, h, round(w / 6.0, 2))
