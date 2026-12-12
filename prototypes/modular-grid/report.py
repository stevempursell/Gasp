# Reads the robot's files and says whether the rules leave more than one good ship.
#   python3 report.py random_0.csv random_1.csv ... climb_0.csv ...
# For each frame: how far layouts spread, how much any one thing explains the score, where each room sits in the
# best tenth, and how many different ships come close to the best. Two ships are the same kind if two cells or
# fewer differ, so one swap doesn't make a new kind. Needs pandas.
import sys
import pandas as pd

NAMES = {0: "the test frame (4 over 2)", 1: "the hauler (5 in a row)", 2: "the diver (2 wide, 3 deep)"}
d = pd.concat([pd.read_csv(p, dtype={"layout": str}) for p in sys.argv[1:]], ignore_index=True)
if "how" not in d:
    d["how"] = "random"


def kinds(rows):
    """The different ships in a list, best first: one for each kind."""
    out = []
    for _, r in rows.sort_values("score", ascending=False).iterrows():
        if all(sum(a != b for a, b in zip(r.layout, o.layout)) > 2 for o in out):
            out.append(r)
    return out


for fr, g in d.groupby("frame"):
    print("\n== Frame %d: %s" % (fr, NAMES[fr]))
    r = g[g.how == "random"]
    if len(r):
        top, mid, low = r.score.max(), r.score.median(), r.score.min()
        print("random: %d layouts, score %d to %d, middle %d" % (len(r), low, top, mid))
        feats = [c for c in ("at_risk", "risk_steps", "tanks", "holds", "boiler_vented", "boiler_sheltered", "filter_fresh",
                             "filter_joined", "map_window", "plated", "crates", "off_wheel") if c in r and r[c].nunique() > 1]
        r = r.assign(lean_size=r.lean.abs())
        one = sorted(((r[c].corr(r.score) ** 2, c) for c in feats + ["lean_size"]), reverse=True)
        print("how much of the score one thing explains: " + ", ".join("%s %d%%" % (c, 100 * v) for v, c in one[:6]))
        near = r[r.score >= top - 0.15 * (top - low)]
        print("close to the best (top 15%% of the spread): %d layouts, %d different kinds" % (len(near), len(kinds(near))))
        best = r.nlargest(max(1, len(r) // 10), "score")
        has = {k: 100 * best.layout.str.contains(k).mean() for k in "BTCGFM"}
        print("rooms in the best tenth: " + ", ".join("%s %d%%" % (k, v) for k, v in has.items()))
    c = g[g.how == "climbed"]
    if len(c):
        top = c.score.max()
        ks = kinds(c)
        print("climbed: %d starts ended at %d to %d, %d different kinds" % (len(c), c.score.min(), top, len(ks)))
        for k in ks[:8]:
            print("   %-7s %-5s worth %3d  heat %3d  air %3d  crates %.1f  strayed %3d  lean %+.1f" % (k.layout, k.ladders, k.score, k.heat, k.air, k.crates, k.strayed, k.lean))
