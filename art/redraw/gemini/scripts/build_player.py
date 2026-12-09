"""Build the player's walk and idle (Art G, 2026-12-08). Run from art/redraw/gemini.
Walk: Gemini frames (walk/gem-walk-N.png) snapped to the 10 px grid, outline fringe cleaned,
mapped to player-clean's palette, original head pasted back. Idle: player-clean with a 1 px breath and a blink."""
import sys, json; sys.path.insert(0, 'scripts')
from walkbuild import *
from scipy import ndimage
from PIL import Image

OUTLINE = pal[np.argmin(pal.sum(1))]

def clean_fringe(img):
    """Edge pixels tinted by the magenta background -> outline colour."""
    a = img[..., 3] > 0
    edge = a & ~ndimage.binary_erosion(a, structure=np.ones((3, 3)))
    r, g, b = img[..., 0], img[..., 1], img[..., 2]
    tint = edge & (b > g + 8) & (r > g + 35)
    out = img.copy(); out[tint, :3] = OUTLINE
    return out, int(tint.sum())

def walk_frame(i):
    f = load(f'walk/snapfull-{i}.png', 'RGBA')
    f, dy = ground(f)
    f, n = clean_fringe(f)
    f = palmap(f)
    f = paste_head(f, dy)
    return f, n

WALK = [1, 4, 2, 5, 6, 2]          # contact, settle, passing, contact, settle, passing
WALK_MS = [110] * 6

base = np.zeros((120, 89, 4), np.int32); base[OY:OY + H, OX:OX + W] = orig

def breathe(img, rows=50):
    out = img.copy()
    top = OY + rows
    out[1:top + 1] = img[0:top]; out[0] = 0
    # keep the lower body exactly where it was below the seam
    out[top + 1:] = img[top + 1:]
    return out

def blink(img, dy=0):
    out = img.copy()
    skin = orig[19, 31, :3]
    for (ex) in (30, 37):
        for ey in (18, 19):
            if orig[ey, ex, :3].sum() < 150: out[OY + dy + ey, OX + ex, :3] = skin
        out[OY + dy + 20, OX + ex - 1, :3] = orig[20, 30, :3]
        out[OY + dy + 20, OX + ex, :3] = orig[20, 30, :3]
    return out

down = breathe(base)
IDLE = [base, base, down, down, blink(base), base, down, down]
IDLE_MS = [300, 300, 350, 350, 120, 300, 350, 350]

walk = []
for i in WALK:
    f, n = walk_frame(i); walk.append(f); print('frame', i, 'fringe px fixed', n)

allf = walk + IDLE
ys = np.nonzero(np.any([f[..., 3].any(1) for f in allf], axis=0))[0]
xs = np.nonzero(np.any([f[..., 3].any(0) for f in allf], axis=0))[0]
y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
crop = lambda f: f[y0:y1, x0:x1]
walk = [crop(f) for f in walk]; IDLE = [crop(f) for f in IDLE]
fh, fw = walk[0].shape[:2]
print('frame size', fw, 'x', fh, ' original sits at x', OX - x0, 'y', OY - y0)

import os; os.makedirs('player', exist_ok=True)
def strip(frames):
    return np.concatenate(frames, axis=1)
save(strip(walk), 'player/player-walk-sheet.png')
save(strip(IDLE), 'player/player-idle-sheet.png')
for k, f in enumerate(walk): save(f, f'player/walk-{k + 1}.png')
for k, f in enumerate(IDLE): save(f, f'player/idle-{k + 1}.png')

# previews: 4x on a warm backdrop, filmstrip + GIF
BG = (236, 178, 132)
def onbg(f, k=4):
    up = upscale(f, k); a = up[..., 3:] / 255
    return (up[..., :3] * a + np.array(BG) * (1 - a)).astype(np.uint8)
def gif(frames, ms, path):
    ims = [Image.fromarray(onbg(f)) for f in frames]
    ims[0].save(path, save_all=True, append_images=ims[1:], duration=ms, loop=0, disposal=2)
gif(walk, WALK_MS, 'player/player-walk-preview-x4.gif')
gif(IDLE, IDLE_MS, 'player/player-idle-preview-x4.gif')
gap = np.zeros((fh, 4, 4), np.int32)
save(onbg(strip(sum([[f, gap] for f in walk], [])[:-1])), 'player/player-walk-filmstrip-x4.png')
save(onbg(strip(sum([[f, gap] for f in IDLE], [])[:-1])), 'player/player-idle-filmstrip-x4.png')
json.dump({'frame_w': int(fw), 'frame_h': int(fh), 'walk_ms': WALK_MS, 'idle_ms': IDLE_MS,
           'feet_row': int(fh - 1), 'player_clean_offset': [int(OX - x0), int(OY - y0)],
           'walk_from_gemini_frames': WALK}, open('player/player-anim.json', 'w'), indent=1)
