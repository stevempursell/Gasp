"""Boiler cleanup (Art G, 2026-12-08): Gemini redraw at the source's size (boiler/gem-boiler-v3.png),
snapped to its 9.375 px grid, magenta keyed out, fringe fixed, small islands dropped."""
import sys; sys.path.insert(0, 'scripts')
from sheet import *
from scipy import ndimage
from PIL import Image

v = load('boiler/gem-boiler-v3.png')
g = find_grid(v, 8.5, 10.5, 0.002)
s = snap(v, *g)
bg = magenta_mask(s)
lab_, n = ndimage.label(~bg)
sizes = ndimage.sum(np.ones_like(lab_), lab_, range(1, n + 1))
keep = ndimage.binary_fill_holes(lab_ == (1 + np.argmax(sizes)))
r = crop_alpha(to_rgba(s, ~keep))
a = r[..., 3] > 0
edge = a & ~ndimage.binary_erosion(a, structure=np.ones((3, 3)))
R, G, B = r[..., 0], r[..., 1], r[..., 2]
tint = edge & (B > G + 8) & (R > G + 35)
dark = r[a][:, :3][np.argmin(r[a][:, :3].sum(1))]
r[tint, :3] = dark
# leftover magenta-ish anywhere
inner = a & (B > G + 40) & (R > G + 60)
print('grid', [round(x, 3) for x in g], 'size', r.shape[1], 'x', r.shape[0], 'fringe fixed', int(tint.sum()), 'magenta left', int(inner.sum()))
# reduce Gemini's colour noise to a tidy palette (k-means style median cut, no dithering)
rgb = Image.fromarray(r[..., :3].astype(np.uint8))
q = np.asarray(rgb.quantize(colors=56, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert('RGB')).astype(np.int32)
r[..., :3] = np.where(a[..., None], q, 0)
print('colours', len(np.unique(r[a][:, :3], axis=0)))
save(r, 'boiler/boiler-clean.png')
# preview: boiler next to the player at 4x, both at the source's scale, plus the source crop at 4x
pl = load('player-clean.png', 'RGBA')
k = 4
sh = sheet([r, pl], k=k, gap=8, bg=(70, 50, 40))
src = Image.open('../../../docs/direction/reference-12-source-image.jpg').convert('RGB').crop((290, 368, 390, 505))
src = np.asarray(src.resize((src.width * k, src.height * k), Image.NEAREST)).astype(np.int32)
H = max(sh.shape[0], src.shape[0])
out = np.zeros((H, sh.shape[1] + src.shape[1] + 32, 3), np.int32); out[:] = (70, 50, 40)
out[H - sh.shape[0]:, :sh.shape[1]] = sh
out[H - src.shape[0]:, sh.shape[1] + 32:] = src
save(out, 'boiler/boiler-preview-x4.png')
