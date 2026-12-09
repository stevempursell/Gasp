"""Game-size props, 4 texels to a world unit."""
import sys, numpy as np
from PIL import Image
out = sys.argv[1]
def save(im, name, size): im.resize(size, Image.LANCZOS).save(f"{out}/{name}.png"); print(name, size)
save(Image.open("cut/crate.png"), "crate", (160, 160))
w = np.asarray(Image.open("cut/top-1.png")).copy()[:556, :, :]
r, g, b = [w[..., c].astype(np.float32) for c in range(3)]
yy = np.mgrid[0:w.shape[0], 0:w.shape[1]][0]
brass = (g > 0.7 * r) & (b < 0.55 * r) & (r > 120) & (yy > 330)
w[..., 3][brass] = 0
save(Image.fromarray(w), "wheel", (256, 256))
save(Image.open("cut/top-2.png"), "gauge", (180, 240))
save(Image.open("cut/top-4.png"), "valve", (152, 152))
save(Image.open("cut/top-5.png"), "winch", (184, 140))
save(Image.open("cut/top-7.png"), "hook", (60, 216))
