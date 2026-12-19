"""Cuts trailer shots out of films the robot made. The robot prints "FILM shot <frame> <name> in|out" round each shot
(handles included); each shot is saved as <name>.mp4 (H.264, AAC), no longer than its length in the shot list.

    uv run --no-project --with imageio-ffmpeg python tools/cut_shots.py OUT_DIR film.avi film.log [film2.avi film2.log ...]
"""
import re
import subprocess
import sys
from pathlib import Path

import imageio_ffmpeg

FPS = 30
FF = imageio_ffmpeg.get_ffmpeg_exe()
# The longest each shot may be, and whether to keep its end rather than its start when it runs over.
LONGEST = {"01": 12, "02": 12, "03": 15, "04": 12, "05": 15, "06": 15, "07": 10, "08": 15, "09": 10, "10": 12,
           "11": 12, "12": 10, "13": 12, "14": 10, "15": 20, "16": 12, "17": 12, "18": 10, "19": 12, "20": 15}
KEEP_END = {"03", "05", "16"}


def marks(log):
    out = {}
    for line in Path(log).read_text(encoding="utf8", errors="replace").splitlines():
        m = re.match(r"FILM shot (\d+) (\S+) (in|out)$", line.strip())
        if m:
            f, name, which = int(m.group(1)), m.group(2), m.group(3)
            d = out.setdefault(name, {})
            if which == "in" and "in" not in d:
                d["in"] = f
            if which == "out":
                d["out"] = f
    return out


def main():
    out_dir = Path(sys.argv[1])
    out_dir.mkdir(parents=True, exist_ok=True)
    args = sys.argv[2:]
    for avi, log in zip(args[0::2], args[1::2]):
        for name, d in marks(log).items():
            if "in" not in d or "out" not in d or d["out"] <= d["in"]:
                print("skipped", name, d)
                continue
            a, b = d["in"] / FPS, d["out"] / FPS
            most = LONGEST.get(name[:2], 15)
            if b - a > most:
                a, b = (b - most, b) if name[:2] in KEEP_END else (a, a + most)
            dest = out_dir / (name + ".mp4")
            subprocess.run([FF, "-y", "-loglevel", "error", "-ss", "%.3f" % a, "-i", avi, "-t", "%.3f" % (b - a),
                            "-c:v", "libx264", "-preset", "slow", "-crf", "17", "-pix_fmt", "yuv420p", "-profile:v", "high",
                            "-color_range", "tv", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", str(dest)], check=True)
            print("%s: %.1fs from %.1fs of %s" % (dest.name, b - a, a, Path(avi).name))


main()
