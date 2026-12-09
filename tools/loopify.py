"""Turns a generated piece into one that goes round without a join: trims the quiet off both ends, blends the last
few seconds into the first, evens out the loudness, and writes OGG. Usage: loopify.py IN OUT [blend seconds]"""
import sys
import numpy as np
import soundfile as sf

src, out = sys.argv[1], sys.argv[2]
blend_s = float(sys.argv[3]) if len(sys.argv) > 3 else 5.0
data, sr = sf.read(src, always_2d=True)
if data.shape[1] == 1:
    data = np.repeat(data, 2, axis=1)
win = sr // 10
loud = np.sqrt(np.mean(data[:len(data) // win * win].reshape(-1, win, 2) ** 2, axis=(1, 2)))
keep = np.nonzero(loud > 0.012)[0]
a, b = keep[0] * win, (keep[-1] + 1) * win
# Leave out any fade the piece ends on: stop where it's last at half its usual loudness.
usual = np.median(loud[keep[0]:keep[-1]])
full = np.nonzero(loud > usual * 0.5)[0]
b = min(b, (full[-1] + 1) * win)
data = data[a:b]
n = int(blend_s * sr)
k = np.linspace(0, 1, n)[:, None]
head = data[:n] * np.sin(k * np.pi / 2) + data[-n:] * np.cos(k * np.pi / 2)
body = np.concatenate([head, data[n:-n]])
rms = np.sqrt(np.mean(body ** 2))
body *= 0.11 / rms
peak = np.max(np.abs(body))
if peak > 0.95:
    body = np.tanh(body / peak * 1.6) / np.tanh(1.6) * 0.95
with sf.SoundFile(out, "w", sr, 2, format="OGG", subtype="VORBIS") as f:
    for i in range(0, len(body), sr // 2):
        f.write(body[i:i + sr // 2])
print(out, "from", round(len(data) / sr, 1), "s to", round(len(body) / sr, 1), "s, trimmed", round(a / sr, 1), "s off the front, rate", sr, "peak was", round(float(peak), 2))
