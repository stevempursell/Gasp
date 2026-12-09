"""Split the corner cloud banks from the upper pink clouds Gemini left in gem-banks: grow two seed sets through the cloud mask."""
import numpy as np
from collections import deque

def split_banks(b):
    a = b[..., 3] > 0
    H, W = a.shape
    g, bl = b[..., 1], b[..., 2]
    rows = np.arange(H)[:, None]
    lab = np.zeros((H, W), np.int8)
    cols = np.arange(W)[None, :]
    lab[a & ((rows >= 96) | ((cols < 60) & (rows >= 76)))] = 1   # bank seeds: low down, and the left bank top
    lab[a & ((rows < 66) | ((rows < 96) & (bl > g + 5)))] = 2   # upper clouds: high up, or pink
    q = deque(zip(*np.nonzero(lab)))
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            yy, xx = y + dy, x + dx
            if 0 <= yy < H and 0 <= xx < W and a[yy, xx] and not lab[yy, xx]:
                lab[yy, xx] = lab[y, x]; q.append((yy, xx))
    out = b.copy(); out[lab != 1] = 0
    return out
