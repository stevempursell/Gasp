"""Keys the island off its magenta, keeping soft edges, and halves it. The whole frame is kept (not trimmed), so the
game's rect for it stays the painting's own shape. Usage: cut.py in.png out.png"""
import sys, numpy as np
from PIL import Image
im = np.asarray(Image.open(sys.argv[1]).convert("RGB")).astype(np.float32)
r, g, b = im[..., 0], im[..., 1], im[..., 2]
m = np.minimum(r, b) - g
alpha = 1.0 - np.clip((m - 40.0) / 70.0, 0.0, 1.0)
spill = np.clip(m - 20.0, 0, None) * (alpha < 1.0)
rgba = np.dstack([np.clip(r - spill * 0.7, 0, 255), g, np.clip(b - spill * 0.8, 0, 255), alpha * 255]).astype(np.uint8)
piece = Image.fromarray(rgba, "RGBA")
piece = piece.resize((piece.width // 2, piece.height // 2), Image.LANCZOS)
piece.save(sys.argv[2]); print(sys.argv[2], piece.size)
