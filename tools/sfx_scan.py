"""List the separate sounds inside a long recording: start, length, loudness, and rough pitch centre."""
import sys, numpy as np, soundfile as sf
def events(path, gate_db=-38.0, gap=0.35, min_len=0.04):
    info = sf.info(path); sr = info.samplerate; hop = int(sr * 0.01)
    env = []
    with sf.SoundFile(path) as f:
        for block in f.blocks(blocksize=hop * 2000, dtype="float32", always_2d=True):
            m = np.abs(block).max(axis=1); n = len(m) // hop
            env.append(m[: n * hop].reshape(n, hop).max(axis=1))
    env = np.concatenate(env); peak = env.max() or 1.0
    on = env > peak * 10 ** (gate_db / 20)
    out = []; i = 0; g = int(gap / 0.01)
    while i < len(on):
        if on[i]:
            j = i; last = i
            while j < len(on) and j - last <= g:
                if on[j]: last = j
                j += 1
            if (last - i + 1) * 0.01 >= min_len:
                out.append((i * 0.01, (last - i + 1) * 0.01, 20 * np.log10(env[i:last + 1].max() / 1.0 + 1e-9)))
            i = j
        else: i += 1
    return info, out
if __name__ == "__main__":
    for p in sys.argv[1:]:
        info, ev = events(p)
        print("\n%s\n  %.1fs %dHz %dch %s, %d sounds" % (p.split("/")[-1][:70], info.duration, info.samplerate, info.channels, info.subtype, len(ev)))
        for s, l, db in ev[:40]: print("   %7.2f  %5.2fs  %5.1fdB" % (s, l, db))
