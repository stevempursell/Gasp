"""Cut the game's sound effects out of the Sonniss GDC bundle in F:/Dev/SFX (royalty-free, no credit needed).
Each pick is: game sound name, part of a source file name, start, length, and options. Writes mono 44.1 kHz OGG."""
import glob, os, subprocess, sys, numpy as np, soundfile as sf, imageio_ffmpeg
from scipy.signal import resample_poly, butter, sosfilt
SRC, OUT = "F:/Dev/SFX", sys.argv[1]
FF = imageio_ffmpeg.get_ffmpeg_exe()
WOOD, METAL, STICK = "WOODImpt_Wooden Hit", "METLImpt_Metal Bangs", "WEAPBlnt_Spear And Stick"
ROPE, LOCK, SEAT = "Flicking Carabiner On Rope", "Tinkering Antique Lock", "Creaky Seat"
PICKS = [
    # name, source, start, length, options
    ("knock-1", STICK, 0.02, 0.24, {}), ("knock-2", STICK, 0.64, 0.25, {}), ("knock-3", STICK, 1.98, 0.24, {}),
    ("step-1", STICK, 2.57, 0.18, {"low": 900, "peak": 0.5}), ("step-2", STICK, 3.46, 0.14, {"low": 900, "peak": 0.5}),
    ("step-3", STICK, 8.59, 0.22, {"low": 900, "peak": 0.5}), ("step-4", STICK, 4.36, 0.2, {"low": 900, "peak": 0.5}),
    ("thump-1", WOOD, 13.30, 0.95, {}), ("thump-2", WOOD, 27.28, 0.95, {}), ("thump-3", WOOD, 49.55, 0.95, {}),
    ("boom-1", WOOD, 2.27, 2.6, {}), ("boom-2", WOOD, 20.87, 1.8, {}),
    ("clang-1", METAL, 16.90, 0.9, {}), ("clang-2", METAL, 22.13, 1.1, {}), ("clang-3", METAL, 19.40, 0.5, {}),
    ("clunk-1", METAL, 8.08, 0.32, {}), ("clunk-2", METAL, 14.09, 0.25, {}), ("clunk-3", METAL, 27.25, 0.3, {}),
    ("click-1", "MECHLtch_Click Deep Mechanism Latch", 0.00, 0.16, {}), ("click-2", "UIClick_UI Button Analog Vintage", 0.00, 0.18, {}),
    ("clink-1", ROPE, 2.65, 0.85, {}), ("clink-2", ROPE, 4.02, 0.95, {}),
    ("rope-1", ROPE, 0.01, 0.43, {}), ("rope-2", ROPE, 1.85, 0.45, {}), ("unrope-1", ROPE, 0.91, 0.4, {}), ("unrope-2", ROPE, 5.56, 0.57, {}),
    ("creak-1", SEAT, 1.94, 2.0, {}), ("creak2-1", SEAT, 0.12, 1.0, {}),
    ("bell-1", "04 Church Bells, Near Distance", 1.61, 3.6, {"fade": 2.4}),
    ("thunder-1", "THUN_Interior Thunder Rumble", 0.07, 9.0, {"fade": 3.0}), ("thunder-2", "STORM_Texas Rain Thunder", 1.00, 9.0, {"fade": 3.0}),
    ("paper-1", "Encyclopedia Glossy Page Turn", 0.00, 0.42, {}), ("paper-2", "PAPRHndl_Game Play Cards", 0.00, 0.2, {}),
    ("rattle", "WINDInt_Wind Strong Metal Rattle", 10.0, 7.0, {"loop": 1.0, "peak": 0.6}),
    ("wind", "Eye Of The Storm", 40.0, 24.0, {"loop": 4.0, "peak": 0.6}),
    ("scrape", "Large Metal Box, Drag", 20.0, 5.0, {"loop": 1.0, "peak": 0.6}),
]
def cut(name, source, start, length, o):
    path = [p for p in glob.glob(SRC + "/*/*.wav") if source in p][0]
    sr = sf.info(path).samplerate
    pre = 0.0 if "loop" in o else min(0.008, start)
    x, _ = sf.read(path, start=int((start - pre) * sr), frames=int((length + pre) * sr), dtype="float32", always_2d=True)
    x = x.mean(axis=1)
    x = resample_poly(x, 441, sr // 100)
    if "low" in o:
        x = sosfilt(butter(4, o["low"], "low", fs=44100, output="sos"), x)
    if "loop" in o:
        n = int(o["loop"] * 44100); k = np.linspace(0, 1, n)
        x[:n] = x[:n] * np.sqrt(k) + x[-n:] * np.sqrt(1 - k); x = x[:-n]
    else:
        n = min(len(x) // 2 if "fade" in o else len(x) // 3, int(o.get("fade", 0.05) * 44100)); x[-n:] *= np.linspace(1, 0, n) ** (2 if "fade" in o else 1); x[:64] *= np.linspace(0, 1, 64)
    x = x / (np.abs(x).max() + 1e-9) * o.get("peak", 0.89)
    wav = os.path.join(OUT, name + ".tmp.wav"); sf.write(wav, x, 44100, subtype="PCM_16")
    subprocess.run([FF, "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "5", os.path.join(OUT, name + ".ogg")], capture_output=True, check=True)
    os.remove(wav)
    print("%-10s %5.2fs  from %s" % (name, len(x) / 44100, os.path.basename(path)[:60]))
for p in PICKS: cut(*p)
