"""Join the right corner bank to the left corner bank (Art G). In the overlap the cloud top slides smoothly
from one bank's top line to the other's; colours come from a min-cut choice between the two."""
import numpy as np

def tops(img):
    a = img[..., 3] > 0
    H = a.shape[0]
    return np.where(a.any(0), a.argmax(0), H)

def contour_join(A, B, ov, rim=(250, 200, 150)):
    """A ends on the right, B starts on the left; their last/first ov columns overlap."""
    from build_sky import mincut_seam
    H = A.shape[0]
    a, b = A[:, -ov:], B[:, :ov]
    ta, tb = tops(a), tops(b)
    t0, t1 = ta[0], tb[-1]
    xs = np.arange(ov) / (ov - 1)
    s = xs * xs * (3 - 2 * xs)                      # smoothstep
    top = np.round(t0 + (t1 - t0) * s).astype(int)
    m = mincut_seam(a, b)
    rows = np.arange(H)[:, None]
    pick = np.where(m[..., None], a, b)
    other = np.where(m[..., None], b, a)
    pick = np.where((pick[..., 3:] > 0), pick, other)  # fall back to whichever is opaque
    mid = np.where(rows >= top[None, :], 1, 0)[..., None] * pick
    mid[..., 3] = np.where((rows >= top[None, :]) & (pick[..., 3] > 0), 255, 0)
    # light rim on the new top line where the shape was cut
    for x in range(ov):
        y = top[x]
        if y < H and mid[y, x, 3] and y not in (ta[x], tb[x]):
            mid[y, x, :3] = rim
    return np.concatenate([A[:, :-ov], mid, B[:, ov:]], 1)


def bottoms(img):
    a = img[..., 3] > 0
    H = a.shape[0]
    return np.where(a.any(0), H - 1 - a[::-1].argmax(0), -1)

def contour_join2(A, B, ov):
    """Like contour_join, but both the top and the bottom line slide from A's to B's (for floating clouds)."""
    from build_sky import mincut_seam
    H = A.shape[0]
    a, b = A[:, -ov:], B[:, :ov]
    t0, t1 = tops(a)[0], tops(b)[-1]
    b0, b1 = bottoms(a)[0], bottoms(b)[-1]
    xs = np.arange(ov) / (ov - 1); s = xs * xs * (3 - 2 * xs)
    top = np.round(t0 + (t1 - t0) * s).astype(int)
    bot = np.round(b0 + (b1 - b0) * s).astype(int)
    m = mincut_seam(a, b)
    pick = np.where(m[..., None], a, b); other = np.where(m[..., None], b, a)
    pick = np.where(pick[..., 3:] > 0, pick, other)
    rows = np.arange(H)[:, None]
    inside = (rows >= top[None]) & (rows <= bot[None]) & (pick[..., 3] > 0)
    # holes inside the new outline: borrow the nearest opaque pixel in the same column
    mid = np.where(inside[..., None], pick, 0)
    for x in range(ov):
        for y in range(top[x], bot[x] + 1):
            if 0 <= y < H and not mid[y, x, 3]:
                col = np.where(pick[:, x, 3] > 0)[0]
                if len(col): mid[y, x] = pick[col[np.abs(col - y).argmin()], x]
    return np.concatenate([A[:, :-ov], mid, B[:, ov:]], 1)

def wrap_join(img, ov):
    """Make a layer repeat: its right end flows into its left start."""
    w = img.shape[1]
    joined = contour_join2(img, img, ov)   # img's last ov cols overlapped with img's first ov cols
    # joined = img[:, :w-ov] + mid + img[:, ov:]  -> the mid block is the wrap; keep one period
    mid = joined[:, w - ov:w]
    out = img[:, :w - ov].copy(); out[:, :ov] = mid
    return out
