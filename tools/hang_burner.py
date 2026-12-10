import numpy as np
from PIL import Image, ImageFilter
h = Image.open("art/marks/hoses/second-wind-fit.png").convert("RGBA")      # hose + burner painted over the balloon
c = Image.open("art/marks/hoses/second-wind-fit-c.png").convert("RGBA")    # clean balloon
box = (834, 391, 947, 570); DOWN = 60
ha = np.asarray(h).astype(int); ca = np.asarray(c).astype(int)
x0, y0, x1, y1 = box
diff = np.abs(ha[y0:y1, x0:x1, :3] - ca[y0:y1, x0:x1, :3]).sum(axis=2)
# The burner and chains: where the two paintings differ, or anything opaque below the clean balloon's edge.
m = (diff > 70) | ((ca[y0:y1, x0:x1, 3] < 40) & (ha[y0:y1, x0:x1, 3] > 40))
mi = Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(5))
piece = h.crop(box); piece.putalpha(Image.fromarray(np.minimum(np.asarray(mi), np.asarray(piece)[..., 3]).astype(np.uint8)))
piece.save("art/marks/hoses/second-wind-burner-piece.png")
# The balloon itself comes from the clean painting, so the burner's old place on the fabric is gone.
LINE = 588
b = ha.copy(); b[:LINE] = np.where(ca[:LINE, :, 3:4] > 40, ca[:LINE], ha[:LINE])
base = Image.fromarray(b.astype(np.uint8)); base.alpha_composite(piece, (x0, y0 + DOWN))
base.save("art/marks/hoses/second-wind-fit-hang.png")
bg = Image.new("RGBA", base.size, (60, 120, 200, 255)); bg.alpha_composite(base); bg.alpha_composite(Image.new("RGBA", (1,1)))
bg.crop((700, 380, 1100, 760)).resize((800, 760), Image.NEAREST).convert("RGB").save("C:/Users/Steve/AppData/Local/Temp/claude/s/145429566498/scratchpad/hang.jpg")
