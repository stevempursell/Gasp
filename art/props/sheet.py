import sys, glob
from PIL import Image
fs = sorted(glob.glob(sys.argv[1] + "/*.png"))
ims = [Image.open(f) for f in fs]
hh = 260
ims = [i.resize((max(1, i.width * hh // i.height), hh)) for i in ims]
out = Image.new("RGB", (sum(i.width + 12 for i in ims), hh + 12), (40, 90, 60))
x = 6
for i in ims:
    out.paste(i, (x, 6), i); x += i.width + 12
out.save(sys.argv[2]); print(fs)
