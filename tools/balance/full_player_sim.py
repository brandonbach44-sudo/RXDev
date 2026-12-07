"""Many simulated players through the whole game (runs 2 to 120).
Run 1 comes from the rock-by-rock player_sim. Later runs step 15 minutes at a time with income
drawn from the real roll distribution of that run's cave and gear (median_check sampler):
climb back with 60% of income, then save for new caves (40%) and the rebirth (50%)."""
import numpy as np, journey3 as J, player_sim as P
from sim3 import *
from median_check import hour_samples
prices, log = J.simulate(verbose=False)
P.PRICES = prices
rng = np.random.default_rng(7)
# 15-minute income noise per run (ratio to mean), from real roll sampling
noise = {}
for e in log:
    s = progress_state(e["run"]); s["streak_luck"] = streak_luck(e["days"])
    x = hour_samples(e["cave"] - 1, e["pick"], J.PICK_LEVEL, e["n"], e["A"], s, e["days"], hours=0.25, trials=300, rng=rng)
    noise[e["run"]] = x / x.mean()
def player(seed):
    r = np.random.default_rng(seed)
    run1 = P.play(seed, log[0]["rebirth"])[1] / 60
    t = run1; marks = {"Rebirth 1": t}
    unlocked, best_pick, n, A = 4, 4, 1, 0
    for e in log[1:]:
        run = e["run"]; s = progress_state(run); days = t / PLAY_H_PER_DAY; s["streak_luck"] = streak_luck(days)
        nz = noise[run]
        pick = J.head_start(best_pick, n, A)
        while pick < best_pick:      # climb back
            cave, inc = best_cave_for(pick, unlocked, J.PICK_LEVEL, n, A, s, days)
            need = prices[("pick", pick + 1)]
            while need > 0:
                g = inc * 0.25 * J.SPEND_SHARE * r.choice(nz); need -= g; t += 0.25
            t -= 0.25 * (-need) / g          # exact finish inside the last step
            pick += 1
        target = {v: k for k, v in J.UNLOCK_RUN.items()}.get(run)
        gates = []
        if target is not None and target > unlocked:
            if REC_PICK[target] > best_pick: gates.append(("pick", REC_PICK[target]))
            gates.append(("cave", target))
        gate_need = sum(prices[g] for g in gates); reb_need = e["rebirth"]
        cur_pick = best_pick; t_reb = None
        while gate_need > 0 or reb_need > 0:
            cave, inc = best_cave_for(cur_pick, unlocked, J.PICK_LEVEL, n, A, s, days)
            got = inc * 0.25 * r.choice(nz); t += 0.25
            if gate_need > 0:
                gate_need -= got * J.GATE_SHARE
                if gate_need <= 0 and gates:
                    best_pick = max(best_pick, REC_PICK[target]); unlocked = target; cur_pick = best_pick
                    marks.setdefault(f"Cave {target + 1}", t - 0.25 * (-gate_need) / (got * J.GATE_SHARE))
            if reb_need > 0:
                reb_need -= got * J.REBIRTH_SHARE
                if reb_need <= 0: t_reb = t - 0.25 * (-reb_need) / (got * J.REBIRTH_SHARE)
        t = max(t_reb if t_reb is not None else t, marks.get(f"Cave {target + 1}", 0) if gates else 0)
        if n == 24 and A == 0: n, A = 0, 1; marks["Ascension 1"] = t
        elif A >= 1 and n == 9: n, A = 0, A + 1; marks[f"Ascension {A}"] = t
        else:
            n += 1
            if n == 10 and A == 0: marks["Rebirth 10"] = t
    return marks
N = 60
res = [player(i) for i in range(N)]
model = {"Rebirth 1": log[0]["total"]}
for e in log:
    pass
keys = ["Rebirth 1", "Rebirth 10", "Cave 6", "Cave 8", "Cave 10", "Cave 12", "Ascension 1", "Ascension 5", "Ascension 10"]
print(f"{'milestone':13} {'p10':>8} {'median':>8} {'p90':>8}   hours of play (day at 3 h/day)")
for k in keys:
    xs = sorted(m[k] for m in res if k in m)
    if not xs: continue
    q = lambda f: xs[int(f * (len(xs) - 1))]
    print(f"{k:13} {q(.1):>7.1f}h {q(.5):>7.1f}h {q(.9):>7.1f}h   day {q(.5)/3:.0f}")
