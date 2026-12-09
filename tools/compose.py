"""Composes and renders GASP's music. Run: uv run --no-project --with numpy --with soundfile python compose.py OUT_DIR"""
import sys
import numpy as np
import soundfile as sf

SR = 44100
rng = np.random.default_rng(11)
NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def m(name):
    n = NAMES[name[0]]
    rest = name[1:]
    if rest[0] == "#":
        n += 1
        rest = rest[1:]
    elif rest[0] == "b":
        n -= 1
        rest = rest[1:]
    return 12 * (int(rest) + 1) + n


def hz(note):
    return 440.0 * 2.0 ** ((note - 69) / 12.0)


def env(n, a, r):
    e = np.ones(n)
    a = min(int(a * SR), n // 2)
    r = min(int(r * SR), n - a)
    if a > 0:
        e[:a] = np.linspace(0, 1, a) ** 1.5
    if r > 0:
        e[n - r:] = np.linspace(1, 0, r) ** 1.5
    return e


def pluck(note, dur, bright=0.5):
    f = hz(note)
    n = int(dur * SR)
    p = max(2, int(round(SR / f)))
    buf = rng.uniform(-1, 1, p)
    # Soften the pick.
    for _ in range(int(2 + (1 - bright) * 6)):
        buf = 0.5 * (buf + np.roll(buf, 1))
    out = np.empty(n)
    decay = 0.996 ** (220.0 / f * 1.0) if f > 220 else 0.9975
    i = 0
    while i < n:
        k = min(p, n - i)
        out[i:i + k] = buf[:k]
        buf = decay * (0.5 * buf + 0.5 * np.roll(buf, 1))
        i += k
    return out * env(n, 0.002, min(0.3, dur * 0.3))


def bowed(note, dur, vib=0.006, harm=9, attack=0.14):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = hz(note)
    depth = vib * np.clip((t - 0.25) / 0.5, 0, 1)
    phase = 2 * np.pi * f * (t + depth * np.sin(2 * np.pi * 5.2 * t) / (2 * np.pi * 5.2) * 2 * np.pi)
    out = np.zeros(n)
    for h in range(1, harm + 1):
        if f * h > 7000:
            break
        out += np.sin(phase * h + h) / (h ** 1.15) * (1.0 if h != 2 else 1.3)
    out += rng.normal(0, 0.012, n)
    swell = 0.85 + 0.15 * np.sin(np.pi * np.clip(t / max(dur, 0.01), 0, 1))
    return out * env(n, attack, min(0.35, dur * 0.4)) * swell * 0.5


def pad(notes, dur, harm=5, attack=1.2, release=1.5, tremolo=0.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for note in notes:
        for det in (-0.004, 0.0, 0.005):
            f = hz(note) * (1 + det)
            ph = rng.uniform(0, 6.28)
            for h in range(1, harm + 1):
                out += np.sin(2 * np.pi * f * h * t + ph * h) / (h ** 1.8)
    out /= max(1, len(notes)) * 3
    if tremolo > 0:
        out *= 1 - tremolo * (0.5 + 0.5 * np.sin(2 * np.pi * 4.6 * t))
    return out * env(n, attack, release)


def bass(note, dur):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = hz(note)
    out = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(4 * np.pi * f * t) + 0.12 * np.sin(6 * np.pi * f * t)
    return out * env(n, 0.02, min(0.4, dur * 0.5)) * np.exp(-t * 0.6)


def musicbox(note, dur=2.6):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = hz(note)
    out = np.sin(2 * np.pi * f * t) * np.exp(-t * 2.2)
    out += 0.45 * np.sin(2 * np.pi * f * 4.02 * t) * np.exp(-t * 7.0)
    out += 0.2 * np.sin(2 * np.pi * f * 9.3 * t) * np.exp(-t * 14.0)
    return out * env(n, 0.001, 0.2)


def drum(dur=0.7, f0=70.0, noise=0.25):
    n = int(dur * SR)
    t = np.arange(n) / SR
    sweep = f0 * (1 + 1.2 * np.exp(-t * 30))
    out = np.sin(2 * np.pi * np.cumsum(sweep) / SR) * np.exp(-t * 7)
    nz = rng.normal(0, 1, n) * np.exp(-t * 40) * noise
    return out + nz


def tick(bright=1.0):
    n = int(0.05 * SR)
    t = np.arange(n) / SR
    return (np.sin(2 * np.pi * 2600 * t) + 0.6 * np.sin(2 * np.pi * 4100 * t)) * np.exp(-t * 160) * bright


class Mix:
    def __init__(self, seconds):
        self.n = int(seconds * SR)
        self.dry = np.zeros((self.n + SR * 8, 2))
        self.wet = np.zeros((self.n + SR * 8, 2))

    def add(self, sound, at, gain=1.0, pan=0.0, send=0.3):
        i = int(at * SR)
        k = len(sound)
        if i + k > len(self.dry):
            k = len(self.dry) - i
            sound = sound[:k]
        l = np.cos((pan + 1) * np.pi / 4) * gain
        r = np.sin((pan + 1) * np.pi / 4) * gain
        self.dry[i:i + k, 0] += sound * l
        self.dry[i:i + k, 1] += sound * r
        self.wet[i:i + k, 0] += sound * l * send
        self.wet[i:i + k, 1] += sound * r * send

    def render(self, room=2.6, wet=0.9):
        # A hall: decaying noise, darker as it fades.
        k = int(room * SR)
        t = np.arange(k) / SR
        out = self.dry.copy()
        for ch in range(2):
            ir = rng.normal(0, 1, k) * np.exp(-t * 6.9 / room)
            spec = np.fft.rfft(ir)
            freqs = np.fft.rfftfreq(k, 1 / SR)
            spec *= 1 / (1 + (freqs / 3200.0) ** 2)
            spec[freqs < 120] *= 0.2
            ir = np.fft.irfft(spec, k)
            ir /= np.sqrt(np.sum(ir ** 2))
            size = 1
            while size < len(self.wet) + k:
                size *= 2
            conv = np.fft.irfft(np.fft.rfft(self.wet[:, ch], size) * np.fft.rfft(ir, size), size)[:len(self.wet)]
            out[:, ch] += conv * wet
        # Fold everything past the end back onto the start, so the piece loops without a seam.
        body = out[:self.n].copy()
        tail = out[self.n:]
        body[:len(tail)] += tail[:self.n] if len(tail) > self.n else tail
        body /= np.max(np.abs(body)) / 0.82
        return np.tanh(body * 1.15) / np.tanh(1.15) * 0.82


def calm():
    bpm = 78.0
    beat = 60.0 / bpm
    bar = beat * 4
    chords = [
        ("D2", ["D3", "A3", "D4", "F#4"]), ("C#2", ["C#3", "A3", "E4", "A4"]), ("B1", ["B2", "F#3", "B3", "D4"]),
        ("G1", ["G2", "D3", "G3", "B3"]), ("F#2", ["F#3", "A3", "D4", "F#4"]), ("G2", ["G3", "B3", "D4", "G4"]),
        ("E2", ["E3", "G3", "B3", "D4"]), ("A1", ["A2", "E3", "A3", "C#4"])]
    tune = [[("F#4", 2), ("A4", 1), ("D5", 1)], [("C#5", 3), ("B4", .5), ("A4", .5)], [("B4", 2), ("D5", 1), ("B4", 1)],
            [("A4", 1.5), ("G4", .5), ("B4", 2)], [("A4", 2), ("F#4", 1), ("A4", 1)], [("G4", 2), ("B4", 1), ("D5", 1)],
            [("E5", 2), ("D5", 1), ("B4", 1)], [("C#5", 2), ("A4", 2)]]
    reply = [[("D5", 3), ("F#5", 1)], [("E5", 2), ("C#5", 2)], [("D5", 1), ("B4", 1), ("F#4", 2)], [("G4", 3), ("B4", 1)],
             [("A4", 1), ("D5", 1), ("F#5", 2)], [("G5", 2), ("D5", 2)], [("B4", 1), ("D5", 1), ("E5", 2)], [("E5", 2), ("C#5", 2)]]
    mix = Mix(bar * 40)
    order = [0, 1, 2, 1, 3]   # 0 arps alone, 1 low tune, 2 reply up high, 3 thin ending that leads back to the start
    for s, kind in enumerate(order):
        for b, (root, notes) in enumerate(chords):
            at = (s * 8 + b) * bar
            mix.add(pad([m(x) for x in notes[:3]], bar + 1.2, harm=4), at, 0.16 if kind != 3 else 0.11, 0.0, 0.5)
            mix.add(bass(m(root), bar * 0.95), at, 0.34, 0.0, 0.1)
            if kind in (1, 2):
                mix.add(bass(m(root) + 7, beat * 1.5), at + beat * 2.5, 0.16, 0.0, 0.1)
            pattern = [0, 1, 2, 3, 2, 1, 2, 3] if kind != 3 else [0, 2, 1, 3]
            step = bar / len(pattern)
            for i, p in enumerate(pattern):
                loud = (0.26 if i % 4 == 0 else 0.17) * (0.8 if kind == 0 else 1.0)
                mix.add(pluck(m(notes[p]) + 12, step * 3.0, 0.45), at + i * step + rng.uniform(0, 0.012), loud, -0.35 + 0.2 * (p / 3), 0.45)
            line = None
            if kind == 1:
                line, shift, g = tune[b], -12, 0.36
            elif kind == 2:
                line, shift, g = reply[b], -12, 0.34
            if line:
                t = at
                for name, beats in line:
                    mix.add(bowed(m(name) + shift, beats * beat * 1.04), t, g, 0.18, 0.55)
                    t += beats * beat
            if kind == 2 and b % 2 == 0:
                mix.add(musicbox(m(notes[3]) + 24, 3.0), at + beat * 3, 0.07, 0.5, 0.8)
            if kind != 0 and b % 4 == 3:
                mix.add(drum(0.5, 95.0, 0.05), at + beat * 3.5, 0.10, -0.1, 0.4)
    return mix.render(2.8, 0.9)


def storm():
    bpm = 112.0
    beat = 60.0 / bpm
    bar = beat * 4
    chords = [("D2", ["D3", "F3", "A3"]), ("D2", ["D3", "F3", "A3"]), ("Bb1", ["Bb2", "D3", "F3"]), ("Bb1", ["Bb2", "D3", "F3"]),
              ("G1", ["G2", "Bb2", "D3"]), ("G1", ["G2", "Bb2", "D3"]), ("A1", ["A2", "C#3", "E3"]), ("A1", ["A2", "C#3", "E3"])]
    high = [("A5", 8), ("Bb5", 6), ("A5", 2), ("G5", 4), ("Bb5", 4), ("A5", 4), ("C#6", 2), ("E6", 2)]
    high2 = [("D6", 6), ("C6", 2), ("Bb5", 4), ("D6", 4), ("D6", 2), ("Bb5", 2), ("G5", 4), ("A5", 3), ("C#6", 1), ("E6", 4)]
    mix = Mix(bar * 48)
    for s in range(6):
        for b, (root, notes) in enumerate(chords):
            at = (s * 8 + b) * bar
            r = m(root) + 12
            # The low strings, never letting up.
            shape = [0, 0, 7, 0, 0, 12, 7, 0] if s % 2 == 0 else [0, 0, 7, 0, 3, 0, 7, 12]
            for i, up in enumerate(shape):
                g = 0.30 if i in (0, 3, 6) else 0.19
                mix.add(bowed(r + up, beat * 0.46, vib=0.0, harm=7, attack=0.012), at + i * beat * 0.5, g * (0.75 if s == 0 else 1.0), -0.2, 0.25)
            mix.add(bass(m(root), bar * 0.9), at, 0.36, 0.0, 0.05)
            if s >= 1:
                for hit, g in ((0, 0.5), (1.5, 0.3), (3, 0.38), (3.5, 0.22)):
                    mix.add(drum(0.6, 62.0, 0.2), at + hit * beat, g * 0.55, 0.1, 0.35)
            for i in range(16):
                if s == 0 and i % 2:
                    continue
                mix.add(tick(1.0 if i % 4 == 0 else 0.45), at + i * beat * 0.25, 0.05, 0.55 if i % 2 else 0.4, 0.2)
            if b % 2 == 0 and s >= 1:
                mix.add(pad([m(x) + 12 for x in notes], bar * 2 + 0.6, harm=6, attack=1.4, release=0.9), at, 0.20 if s < 4 else 0.26, -0.3, 0.5)
        line = high if s in (2, 3) else (high2 if s in (4, 5) else None)
        if line and s % 2 == 0:
            t = s * 8 * bar
            for name, beats in line + line if s == 2 else line:
                pass
        if line:
            t = s * 8 * bar
            total = 0.0
            for name, beats in line:
                if total >= 32:
                    break
                mix.add(bowed(m(name), beats * beat * 1.02, vib=0.008, harm=6, attack=0.2), t, 0.20 if s < 4 else 0.24, 0.4, 0.6)
                t += beats * beat
                total += beats
    return mix.render(2.2, 0.75)


def wreck():
    bpm = 64.0
    beat = 60.0 / bpm
    bar = beat * 4
    chords = [(["A2", "E3", "A3"], "A1"), (["F2", "C3", "A3"], "F1"), (["C3", "G3", "E4"], "C2"), (["E2", "B2", "G#3"], "E1")]
    box = [[("E5", 1), ("C5", 1), ("A4", 2)], [], [("F5", 1), ("C5", 1), ("A4", 1), ("C5", 1)], [("A4", 3), (None, 1)],
           [("G5", 1), ("E5", 1), ("C5", 2)], [], [("G#4", 1), ("B4", 1), ("E5", 2)], [(None, 2), ("D5", 1), ("B4", 1)],
           [("C5", 1), ("E5", 1), ("A5", 2)], [], [("A5", 1), ("F5", 1), ("C5", 2)], [(None, 2), ("A4", 2)],
           [("E5", 1.5), ("D5", .5), ("C5", 2)], [], [("B4", 2), ("G#4", 2)], [(None, 2), ("E4", 2)]]
    mix = Mix(bar * 32)
    for s in range(2):
        for b in range(16):
            at = (s * 16 + b) * bar
            notes, root = chords[(b // 2) % 4]
            if b % 2 == 0:
                mix.add(pad([m(x) for x in notes], bar * 2 + 2.0, harm=7, attack=2.0, release=2.4, tremolo=0.12), at, 0.24, 0.0, 0.5)
                mix.add(bass(m(root) + 12, bar * 1.8), at, 0.16, 0.0, 0.2)
                mix.add(pluck(m(notes[0]), 4.0, 0.25), at + beat * 2, 0.22, -0.4, 0.7)
            if s == 1 and b % 2 == 1:
                mix.add(pluck(m(notes[1]), 3.5, 0.3), at + beat * 1, 0.16, 0.45, 0.7)
                mix.add(pluck(m(notes[2]), 3.5, 0.3), at + beat * 2.5, 0.13, 0.3, 0.7)
            t = at
            for name, beats in box[b]:
                if name:
                    mix.add(musicbox(m(name) + (12 if s == 0 else 0), 3.0), t + rng.uniform(0, 0.02), 0.26, 0.15 * (1 if s == 0 else -1), 0.75)
                    if s == 1:
                        mix.add(musicbox(m(name) + 12, 2.0), t + beat * 0.5, 0.07, 0.5, 0.9)
                t += beats * beat
            if s == 1 and b in (3, 7, 11):
                mix.add(bowed(m(notes[2]) + 12, bar * 0.9, vib=0.004, harm=3, attack=0.9), at + beat, 0.07, -0.5, 0.9)
    return mix.render(3.6, 1.1)


if __name__ == "__main__":
    out = sys.argv[1]
    for name, make in (("calm", calm), ("storm", storm), ("wreck", wreck)):
        data = make()
        # In pieces: the encoder falls over if handed a whole piece at once.
        with sf.SoundFile(f"{out}/{name}.ogg", "w", SR, 2, format="OGG", subtype="VORBIS") as f:
            for i in range(0, len(data), SR // 2):
                f.write(data[i:i + SR // 2])
        print(name, round(len(data) / SR, 1), "s", "peak", round(float(np.max(np.abs(data))), 2), "rms", round(float(np.sqrt(np.mean(data ** 2))), 3))
