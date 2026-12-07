"""Median vs mean income per hour of play, per cave, at the journey's typical state.
Vectorised rock-by-rock sampling with numpy."""
import numpy as np
from sim3 import *
from sim3 import _prized_mult
from model import luck_weights
from journey3 import simulate
PM = _prized_mult()
MUTM = np.array([2,2,2.5,3,3,4,2.5,3,4,5,5,2.2]); MUTW = np.array([10,10,10,10,5,5,5,5,1.6,1.6,1.6,1.6]); MUTW=MUTW/MUTW.sum()

def hour_samples(cave, pick, level, n, A, s, days, hours=1.0, trials=2000, rng=None):
    rng = rng or np.random.default_rng(0)
    out = np.zeros(trials)
    ph = pick + 1 + s["hard_bonus"]
    base_L = gem_luck(pick, n, A, s, potion_avg(days))
    for name, lx, frenzy, qx, zx, mx in EVENTS:        # each event a quarter of the time
        L = base_L * lx * 1.05 * (1 + GEM_RUSH_SHARE)
        for who, lm, share in (("me", 1, 1.0), ("w", 0.5, s["worker_share"])):
            rocks = int(3600 * hours / 4 / seconds_per_rock(cave, pick, level, s, frenzy) * share)
            if rocks == 0: continue
            probs = tier_probs(cave, L * lm)
            tiers = list(probs); p = np.array([probs[t] for t in tiers]); p /= p.sum()
            idx = rng.choice(len(tiers), size=(trials, rocks), p=p)
            vals = np.array([10.0 if t == "Fool" else TIER_BASE[t] * CAVE_MULT[cave] *
                             (0.05 if gem_hardness(cave, t) > ph else 1) for t in tiers])
            pk = np.array([PM.get((cave, t), 1.0) > 1 for t in tiers])
            v = vals[idx]
            prized = pk[idx] & (rng.random((trials, rocks)) < 0.2 / 1.2)
            v = np.where(prized, v * 5, v)
            zw = np.array(luck_weights(SIZE_W, SIZE_S, s["Z"] * zx)); zw /= zw.sum()
            qwl = list(QUAL_W); qwl[-1] = 0
            qw = np.array(luck_weights(qwl, QUAL_S, s["Q"] * qx)); qw /= qw.sum()
            v *= np.array(SIZE_M)[rng.choice(7, size=(trials, rocks), p=zw)]
            v *= np.array(QUAL_M)[rng.choice(8, size=(trials, rocks), p=qw)]
            mut = rng.random((trials, rocks)) < 0.01 * (1 + s["mut"] * mx)
            v = np.where(mut, v * MUTM[rng.choice(12, size=(trials, rocks), p=MUTW)], v)
            out += v.sum(axis=1)
    mult = (1 + s["sell"] + s["comp_sell"]) * (1 + s["mastery_value"])
    return out * mult / hours

if __name__ == "__main__":
    _, log = simulate(verbose=False)
    rng = np.random.default_rng(1)
    seen = set()
    for e in log[:25]:
        if e["cave"] in seen: continue
        seen.add(e["cave"])
        run = e["run"]; s = progress_state(run); days = e["days"]; s["streak_luck"] = streak_luck(days)
        from journey3 import PICK_LEVEL
        pick = max(i for i in range(10) if i <= REC_PICK[e["cave"]-1] + 1) if False else None
        # best pick in that run = recommended for the cave or better
        pick = REC_PICK[e["cave"]-1] if run > 1 else 4
        x = hour_samples(e["cave"]-1, pick, PICK_LEVEL, e["n"], e["A"], s, days, hours=1.0, trials=1500, rng=rng)
        x3 = hour_samples(e["cave"]-1, pick, PICK_LEVEL, e["n"], e["A"], s, days, hours=3.0, trials=500, rng=rng)
        print(f"Cave {e['cave']:>2} run {run:>2}: 1h median/mean {np.median(x)/x.mean():.3f}  p10/mean {np.percentile(x,10)/x.mean():.3f} | 3h median/mean {np.median(x3)/x3.mean():.3f}")
