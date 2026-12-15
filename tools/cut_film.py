"""Cuts a film the robot made (a --write-movie .avi and the log it printed) into one clip per mission.

The robot prints "FILM clip <frame> <name>" where each clip starts, and "FILM busy/free <frame>" whenever somebody
starts or stops talking or the board opens or shuts. Talking runs at its own pace and the flying in between is hurried
four times over, so a clip is about as long as it's worth watching. Each clip goes in the media folder as an H.264
.mp4, with a still of the same name for the page.

    uv run --no-project --with imageio-ffmpeg python tools/cut_film.py film.avi film.log F:/Dev/gasp-media
"""
import re
import subprocess
import sys
from pathlib import Path

import imageio_ffmpeg

FPS = 30
HURRY = 4.0
FF = imageio_ffmpeg.get_ffmpeg_exe()


def read_log(log):
    clips, busy = [], []
    for line in Path(log).read_text(encoding="utf8", errors="replace").splitlines():
        m = re.match(r"FILM clip (\d+) ?(.*)$", line.strip())
        if m:
            clips.append((int(m.group(1)), m.group(2).strip()))
            continue
        m = re.match(r"FILM (busy|free) (\d+)$", line.strip())
        if m:
            busy.append((m.group(1) == "busy", int(m.group(2))))
    return clips, busy


def pieces(a, b, busy):
    """The stretches from frame a to b, each with how fast it plays."""
    cuts, state = [a], False
    for on, f in busy:
        if f <= a:
            state = on
        elif f < b:
            cuts.append(f)
    cuts.append(b)
    out = []
    for f0, f1 in zip(cuts, cuts[1:]):
        if f1 - f0 < 2:
            state = not state
            continue
        out.append([f0, f1, 1.0 if state else HURRY])
        state = not state
    return [p for p in out if p[1] > p[0]]


def cut(avi, name, parts, out_dir):
    v, a, chain = [], [], ""
    # The clip is read from just its own stretch of the film, so the times inside it start from there.
    start, end = parts[0][0] / FPS, parts[-1][1] / FPS
    for i, (f0, f1, speed) in enumerate(parts):
        t0, t1 = f0 / FPS - start, f1 / FPS - start
        tempo = "atempo=2,atempo=2" if speed == 4.0 else "anull"
        chain += f"[0:v]trim=start={t0:.3f}:end={t1:.3f},setpts=(PTS-STARTPTS)/{speed}[v{i}];"
        chain += f"[0:a]atrim=start={t0:.3f}:end={t1:.3f},asetpts=PTS-STARTPTS,{tempo}[a{i}];"
        v.append(f"[v{i}][a{i}]")
    chain += "".join(v) + f"concat=n={len(parts)}:v=1:a=1[v][a]"
    script = Path(out_dir) / ".cut_film_filter.txt"
    script.write_text(chain, encoding="utf8")
    mp4 = Path(out_dir) / f"{name}.mp4"
    subprocess.run([FF, "-y", "-loglevel", "error", "-ss", f"{start:.3f}", "-to", f"{end:.3f}", "-i", str(avi), "-/filter_complex", str(script), "-map", "[v]", "-map", "[a]",
                    "-c:v", "libx264", "-preset", "medium", "-crf", "20", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "160k",
                    "-movflags", "+faststart", str(mp4)], check=True)
    script.unlink()
    # The still is from the first talking in the clip, a second in.
    talk = next((p for p in parts if p[2] == 1.0 and p[1] - p[0] > FPS * 2), parts[0])
    jpg = Path(out_dir) / "page" / "posters" / f"{name}.jpg"
    subprocess.run([FF, "-y", "-loglevel", "error", "-ss", f"{talk[0] / FPS + 1.0:.2f}", "-i", str(avi), "-frames:v", "1", "-q:v", "3", str(jpg)], check=True)
    return mp4


def main():
    avi, log, out_dir = sys.argv[1:4]
    clips, busy = read_log(log)
    for (f0, name), (f1, _) in zip(clips, clips[1:]):
        if not name:
            continue
        parts = pieces(f0, f1, busy)
        mp4 = cut(avi, name, parts, out_dir)
        print(f"{mp4.name}: {(f1 - f0) / FPS / 60:.1f} min played, {sum((p[1] - p[0]) / p[2] for p in parts) / FPS / 60:.1f} min as a clip")


main()
