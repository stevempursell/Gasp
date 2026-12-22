"""Makes the game's icon.ico from the full-size emblem: make_icon.py emblem_1024.png out.ico
The small sizes are a closer crop, so the cloud and the planet still read in a taskbar."""
import sys
from PIL import Image, ImageDraw, ImageFilter

src, out = sys.argv[1], sys.argv[2]
im = Image.open(src).convert("RGBA")
k = im.width / 512.0
CLOSE = (88, 95, 330)   # Left, top and side of the closer crop, on a 512 picture.
x, y, s = CLOSE
close = im.crop((int(x * k), int(y * k), int((x + s) * k), int((y + s) * k)))
mask = Image.new("L", close.size, 0)
ImageDraw.Draw(mask).rounded_rectangle((0, 0, close.width - 1, close.height - 1), close.width * 0.16, fill=255)
clear = Image.new("RGBA", close.size, (0, 0, 0, 0))
clear.paste(close, (0, 0), Image.composite(close.getchannel("A"), Image.new("L", close.size, 0), mask))
made = []
for z in (256, 128, 64, 48, 32, 16):
    if z > 48:
        made.append(im.resize((z, z), Image.LANCZOS))
    else:
        made.append(clear.resize((z, z), Image.LANCZOS).filter(ImageFilter.UnsharpMask(0.6, 80, 0)))
made[0].save(out, sizes=[i.size for i in made], append_images=made[1:])
print([i.size for i in made])
