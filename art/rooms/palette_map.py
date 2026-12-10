"""The master palette for room pieces, and the mapping every sheet goes through.

  palette_map.py build          -> writes palette.png (one swatch per colour, 16 per row, 12 px each)
  palette_map.py in.png out.png -> maps an image's opaque pixels to the nearest palette colour (no dithering)

The palette is built once from the finished ships (ship.png and second_wind.png, median cut to 96 colours over their
opaque pixels), 64 colours median-cut from the seven clean room sheets (for lamp glow and lit wood), plus the hex colours of the style sheet and a few accent ramps rooms need that the ships lack
(storm-battery blue-white, sonar teal glow, forge ember). It is locked: rebuild only if you mean to re-map every piece.
"""
import sys, os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
PIC = os.path.join(HERE, "../../prototypes/playable-ship/pictures")
STYLE_HEX = ["3B2421", "5D3A29", "8C5333", "B8784E", "D99B6A", "2B231D", "4E3B2C", "7A5C3D", "A8814F", "CFA668",
             "1A2238", "2D3D5A", "4A637A", "8E9BA8", "C79E83", "40362C", "78644A", "A68F70", "F2A83B", "211717"]   # (the sheet's health red left out: it turned lamp glow into blotches)
ACCENTS = ["0E1420", "1B2A44", "2E5A8C", "4F8FD0", "8CC8F0", "CDEBFF", "F4FBFF",          # storm blue to white
           "0C2A2A", "12484A", "1C7A74", "2FB3A6", "6FE6D2", "C8FFF2",                    # sonar teal glow
           "F07A1A", "FFB347", "FFE39A", "FFF6D8",                                       # ember and lamp cores
           "0A0808", "141012", "1E1A1C"]                                                 # void for holes and openings

def _lab(rgb):
    c = rgb.astype(np.float64) / 255.0
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    xyz = c @ np.array([[0.4124, 0.2126, 0.0193], [0.3576, 0.7152, 0.1192], [0.1805, 0.0722, 0.9505]])
    xyz /= np.array([0.9505, 1.0, 1.089])
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)

def build():
    px = []
    for name, region in [("ship.png", None), ("second_wind.png", None)]:
        a = np.asarray(Image.open(os.path.join(PIC, name)).convert("RGBA"))
        ok = a[..., 3] > 250
        rgb = a[..., :3][ok]
        r, g, b = rgb[:, 0].astype(int), rgb[:, 1].astype(int), rgb[:, 2].astype(int)
        keep = ~((r - g > 60) & (b - g > 30))              # drop magenta and the maroon backdrop
        px.append(rgb[keep])
    def cut(px, n):
        px = px[np.random.default_rng(1).choice(len(px), 400000, replace=len(px) < 400000)]
        q = Image.fromarray(px.reshape(-1, 400, 3).astype(np.uint8)).quantize(colors=n, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
        return np.array(q.getpalette()[:n * 3]).reshape(-1, 3)
    ships = cut(np.concatenate(px), 96)
    # plus the rooms' own light: lamp glow and lit wood the ships hardly have (all seven clean sheets, sampled once)
    rp = []
    for room in ("boiler", "cargo", "map", "sonar", "tank", "forge", "storm"):
        a = np.asarray(Image.open(os.path.join(HERE, room, "clean.png")).convert("RGB")).astype(int)
        r, g, b = a[..., 0], a[..., 1], a[..., 2]
        rp.append(a[~((r - g > 60) & (b - g > 60))])
    rooms = cut(np.concatenate(rp), 64)
    cols = np.concatenate([ships, rooms])
    extra = np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in STYLE_HEX + ACCENTS])
    cols = np.concatenate([cols, extra])
    # drop near-duplicates (delta E < 3)
    lab = _lab(cols); keep = []
    for i in range(len(cols)):
        if all(np.linalg.norm(lab[i] - lab[j]) > 3 for j in keep): keep.append(i)
    cols = cols[keep]
    cols = cols[np.argsort(_lab(cols)[:, 0])]
    n = len(cols); rows = (n + 15) // 16
    out = np.zeros((rows * 12, 16 * 12, 3), np.uint8)
    for i, c in enumerate(cols):
        out[(i // 16) * 12:(i // 16) * 12 + 12, (i % 16) * 12:(i % 16) * 12 + 12] = c
    Image.fromarray(out).save(os.path.join(HERE, "palette.png"))
    print("palette colours", n)

def palette():
    a = np.asarray(Image.open(os.path.join(HERE, "palette.png")).convert("RGB"))
    cols = a[6::12, 6::12].reshape(-1, 3)
    # unused swatches at the end of the last row are black (0,0,0); keep one black at most
    seen, out = set(), []
    for c in map(tuple, cols):
        if c not in seen: seen.add(c); out.append(c)
    return np.array(out)

_PAL = None
def map_rgba(arr):
    """arr: HxWx4 uint8. Returns a copy with opaque pixels mapped to the palette."""
    global _PAL
    if _PAL is None: _PAL = (palette(), _lab(palette()))
    cols, lab = _PAL
    out = arr.copy()
    m = arr[..., 3] > 0
    src = arr[..., :3][m]
    uniq, inv = np.unique(src.reshape(-1, 3), axis=0, return_inverse=True)
    d = ((_lab(uniq)[:, None, :] - lab[None, :, :]) ** 2).sum(-1)
    out[..., :3][m] = cols[d.argmin(1)][inv.ravel()]
    return out

if __name__ == "__main__":
    if sys.argv[1] == "build": build()
    else:
        a = np.asarray(Image.open(sys.argv[1]).convert("RGBA"))
        Image.fromarray(map_rgba(a)).save(sys.argv[2])
