"""Sky parallax layers (Art G, 2026-12-08), from sky-plate-v3.png (passed) and Gemini isolations of it.
All layers are in the plate's art pixels (texels): 1 texel = 5.738 px of the plate.
Each layer is made to repeat sideways without a seam (min-cut quilting over an overlap)."""
import sys; sys.path.insert(0, 'scripts')
from pixtools import *
from scipy import ndimage

P = 5.738
TILE_OVERLAP = 32

def texels(path):
    v = load(path)
    px, ox, py, oy = find_grid(v, 5.5, 6.0, 0.002)
    return snap_fast(v, P, ox, P, oy)

def keyed(path, min_island=6, own_grid=False):
    if own_grid:
        v = load(path); px, ox, py, oy = find_grid(v, 3.5, 7.5, 0.002); s = snap_fast(v, px, ox, py, oy)
    else:
        s = texels(path)
    bg = magenta_mask(s, tol=120) | ((s[..., 0] > 200) & (s[..., 2] > 200) & (s[..., 1] < 150))
    lab_, n = ndimage.label(~bg)
    sizes = ndimage.sum(np.ones_like(lab_), lab_, range(1, n + 1))
    keep = np.isin(lab_, 1 + np.nonzero(sizes >= min_island)[0])
    return to_rgba(s, ~keep)

def fringe(img):
    a = img[..., 3] > 0
    edge = a & ~ndimage.binary_erosion(a, structure=np.ones((3, 3)))
    R, G, B = img[..., 0], img[..., 1], img[..., 2]
    tint = edge & (B > G + 30) & (R > G + 50) & (B > 150)
    # replace with the median of opaque non-tinted neighbours
    out = img.copy()
    for y, x in zip(*np.nonzero(tint)):
        nb = img[max(y - 1, 0):y + 2, max(x - 1, 0):x + 2].reshape(-1, 4)
        nb = nb[(nb[:, 3] > 0) & ~((nb[:, 2] > nb[:, 1] + 30) & (nb[:, 0] > nb[:, 1] + 50) & (nb[:, 2] > 150))]
        if len(nb): out[y, x] = np.median(nb, axis=0).astype(int)
        else: out[y, x] = 0
    return out

def purge_tint(img, reach=2):
    """Magenta-tinted pixels near the layer's outline (left from keying): drop them if on the outline,
    else recolour from untinted neighbours. The lightning's lavender glow sits deep inside and is kept."""
    a = img[..., 3] > 0
    R, G, B = img[..., 0], img[..., 1], img[..., 2]
    tint = a & (R > G + 15) & (B > G + 15) & ~((R > 200) & (G > 200))
    near = a & ~ndimage.binary_erosion(a, structure=np.ones((3, 3)), iterations=reach, border_value=1)
    bad = tint & near
    out = img.copy()
    edge = a & ~ndimage.binary_erosion(a, structure=np.ones((3, 3)), border_value=1)
    out[bad & edge] = 0
    for y, x in zip(*np.nonzero(bad & ~edge)):
        nb = img[max(y - 1, 0):y + 2, max(x - 1, 0):x + 2].reshape(-1, 4)
        ok = (nb[:, 3] > 0) & ~((nb[:, 0] > nb[:, 1] + 15) & (nb[:, 2] > nb[:, 1] + 15))
        out[y, x] = np.median(nb[ok], axis=0).astype(int) if ok.any() else 0
    return out, int(bad.sum())

def mincut_seam(A, B):
    """A, B: h x w x 4 overlap strips (A continues from the left, B into the right).
    Returns a boolean h x w mask: True = take from A. Dynamic-programming vertical cut."""
    def cost(p, q):
        d = np.abs(p[..., :3] - q[..., :3]).sum(-1).astype(float)
        d += 400 * (p[..., 3] != q[..., 3])
        return d
    e = cost(A, B); h, w = e.shape
    acc = e.copy(); back = np.zeros((h, w), int)
    for y in range(1, h):
        for x in range(w):
            lo, hi = max(x - 1, 0), min(x + 2, w)
            k = lo + np.argmin(acc[y - 1, lo:hi]); back[y, x] = k; acc[y, x] += acc[y - 1, k]
    path = np.zeros(h, int); path[-1] = np.argmin(acc[-1])
    for y in range(h - 1, 0, -1): path[y - 1] = back[y, path[y]]
    return np.arange(w)[None, :] < path[:, None]

def make_seamless(img, ov=TILE_OVERLAP):
    """Wrap the right end over the left start: result width = w - ov, tiles with no seam."""
    w = img.shape[1]
    A = img[:, w - ov:]; B = img[:, :ov]
    m = mincut_seam(A, B)
    out = img[:, :w - ov].copy()
    out[:, :ov] = np.where(m[..., None], A, B)
    return out

def far_sky(width, height):
    """Flat colour bands sampled from the plate's clear sky, with 2-row checker steps between bands."""
    stops = [(0, (63, 118, 139)), (24, (72, 125, 139)), (42, (92, 141, 147)), (60, (117, 158, 157)),
             (80, (134, 162, 153)), (95, (150, 171, 156)), (99, (180, 182, 162)), (102, (205, 193, 165)),
             (105, (232, 207, 171)), (112, (240, 200, 160)), (122, (236, 188, 150))]
    img = np.zeros((height, width, 4), np.int32); img[..., 3] = 255
    for i, (y0, c) in enumerate(stops):
        y1 = stops[i + 1][0] if i + 1 < len(stops) else height
        img[y0:y1, :, :3] = c
        if i > 0 and y1 - y0 > 4:  # checker the first row of each band with the band above
            prev = stops[i - 1][1]
            row = img[y0, :, :3]; row[::2] = prev
    return img

def planet_strip(plate):
    """Flatten the plate's planet arc (top rim y = 102 + 0.0025 (x-130)^2) to straight bands; middle columns only."""
    x0, x1, y0 = 100, 176, 95
    k = 0.0025
    h = plate.shape[0] - y0
    out = np.zeros((h, x1 - x0, 3), np.int32)
    for i, x in enumerate(range(x0, x1)):
        sh = int(round(k * (x - 130) ** 2))
        col = plate[y0 + sh:, x]
        col = np.concatenate([col, np.repeat(col[-1:], sh, 0)]) if sh else col
        out[:, i] = col[:h]
    cut = 124 - y0                                   # below this the plate has bank-cloud tips
    reps = out[cut - 10:cut]
    while out.shape[0] - cut > 0:
        n = min(10, out.shape[0] - cut); out[cut:cut + n] = reps[:n]; cut += n
    rgba = np.concatenate([out, np.full(out.shape[:2] + (1,), 255)], 2)
    # rows that are still plain sky colour above the glow become transparent
    return rgba

if __name__ == '__main__':
    import os
    plate = texels('sky-plate-v3.png')
    H, W = plate.shape[:2]
    print('plate texels', W, 'x', H)

    # Gemini's second pass (gem-*-join.png) made each cloud layer one continuous formation whose ends
    # roughly match; the min-cut join below closes the wrap.
    # gem-storm-ends: Gemini finished the storm's cut-off ends inside magenta margins, so the layer's
    # edges are empty sky and it repeats with no join. (gem-storm-join filled the whole sky; a computed
    # join left a straight slope.)
    storm = fringe(keyed('sky/gem-storm-ends.png', own_grid=True))
    ys = np.nonzero(storm[..., 3].any(1))[0]
    storm = storm[:134] if storm.shape[0] >= 134 else np.pad(storm, ((0, 134 - storm.shape[0]), (0, 0), (0, 0)))
    # The corner banks come from gem-banks (Gemini's continuous bank in gem-banks-join hid the planet).
    from split_banks import split_banks
    from join_banks import contour_join
    corner = fringe(split_banks(keyed('sky/gem-banks.png')))
    L, R = corner[:, :112], corner[:, 138:]
    gap = np.zeros((corner.shape[0], 48, 4), np.int32)
    banks_wide = np.concatenate([gap, contour_join(R, L, 16), gap], 1)   # wrap: transparent meets transparent

    planet = planet_strip(plate)
    pw = planet.shape[1]
    # quilt the planet strip to a longer seamless band: S + S with min-cut joins
    two = np.concatenate([planet, planet[:, ::-1], planet], 1)
    planet_t = make_seamless(two[:, :pw * 2 + TILE_OVERLAP])
    # top of the planet layer: fade the glow out into the far sky with a checker, transparent above
    py0 = 95
    full_planet = np.zeros((H, planet_t.shape[1], 4), np.int32)
    full_planet[py0:] = planet_t
    for y in (py0, py0 + 1):
        full_planet[y, (y % 2)::2, 3] = 0
        full_planet[y][full_planet[y, :, 3] == 0] = 0

    storm_t, nb = purge_tint(storm); print('storm tinted px fixed', nb)
    print('storm edge columns empty:', not storm[:, 0, 3].any(), not storm[:, -1, 3].any())
    banks_t, nb = purge_tint(banks_wide); print('banks tinted px fixed', nb)
    sky_t = far_sky(storm_t.shape[1], H)

    os.makedirs('sky', exist_ok=True)
    def drop_specks(img, n=4):
        lab_, k = ndimage.label(img[..., 3] > 0, structure=np.ones((3, 3)))
        sz = ndimage.sum(np.ones_like(lab_), lab_, range(1, k + 1))
        small = np.isin(lab_, 1 + np.nonzero(sz < n)[0]); img = img.copy(); img[small] = 0
        return img, int(small.sum())
    storm_t, n1 = drop_specks(storm_t); banks_t, n2 = drop_specks(banks_t)
    print('specks dropped', n1, n2)
    layers = {'sky-1-far': sky_t, 'sky-2-planet': full_planet, 'sky-3-storm': storm_t, 'sky-4-side-banks': banks_t}
    for name, im in layers.items():
        save(im, f'sky/{name}.png')
        save(upscale(im, 6), f'sky/{name}-x6.png')
        print(name, im.shape[1], 'x', im.shape[0])
