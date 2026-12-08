import sys; sys.path.insert(0, 'scripts')
from pixtools import *
names = ['sky-1-far', 'sky-2-planet', 'sky-3-storm', 'sky-4-side-banks']
L = [load(f'sky/{n}.png', 'RGBA') for n in names]
H = L[0].shape[0]; WIDE = 430
def tile(im, w, shift=0):
    reps = int(np.ceil((w + shift) / im.shape[1])) + 1
    t = np.concatenate([im] * reps, 1)
    return t[:, shift:shift + w]
def over(dst, src):
    a = src[..., 3:] / 255
    dst[..., :3] = (src[..., :3] * a + dst[..., :3] * (1 - a)).astype(int); return dst
# stacked, each layer repeated sideways (shifted as if scrolled) - seams would show as breaks
comp = np.zeros((H, WIDE, 4), np.int32); comp[..., 3] = 255
for im, sh in zip(L, [0, 40, 90, 150]):
    comp = over(comp, tile(im, WIDE, sh))
# exploded: each layer alone on a checker, two tiles side by side with a marker at the join
rows = []
for im in L:
    w = im.shape[1] * 2
    ck = np.zeros((H, w, 4), np.int32); ck[..., 3] = 255
    yy, xx = np.mgrid[0:H, 0:w]; ck[..., :3] = np.where(((yy // 6 + xx // 6) % 2)[..., None] == 0, 90, 120)
    ck = over(ck, tile(im, w))
    ck[:3, im.shape[1]-1:im.shape[1]+1, :3] = (255, 0, 0)  # tiny red tick at the join
    rows.append(ck)
mw = max(r.shape[1] for r in rows)
rows = [np.pad(r, ((0, 4), (0, mw - r.shape[1]), (0, 0))) for r in rows]
save(upscale(comp, 3), 'sky/sky-stacked-preview-x3.png')
save(upscale(np.concatenate(rows, 0), 2), 'sky/sky-layers-tiled-x2.png')
