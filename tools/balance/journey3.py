"""Journey v3: linear world, caves permanent, rebirth resets pickaxe to Head Start."""
from sim3 import *

RUN1_TARGETS = [  # (kind, index, minute target)
    ("pick", 1, 4), ("cave", 1, 12), ("pick", 2, 25), ("cave", 2, 45),
    ("pick", 3, 65), ("cave", 3, 95), ("pick", 4, 125), ("cave", 4, 165),
]
# Run in which each deeper cave opens (run 1 = before the first rebirth)
UNLOCK_RUN = {5: 2, 6: 4, 7: 7, 8: 10, 9: 13, 10: 17, 11: 22}
PICK_LEVEL = 5
MEDIAN = 0.95   # a typical (median) player earns about 95% of average income over a run
RUN1_CAL = [0.746, 0.928, 0.958, 0.963, 0.824, 0.995, 0.753, 0.994]
REBIRTH1_CAL = 0.941
GATE_SHARE, REBIRTH_SHARE_UNLOCK, REBIRTH_SHARE = 0.4, 0.5, 0.5   # shares of income during the frontier phase   # per-step calibration from player_sim.py (median player)


def frontier_h(run):
    return 2.0 if run <= 10 else 3.6


def head_start(best_pick, n, A):
    gap = 3 if n < 5 else 2
    if A >= 1:
        gap = 1          # Ascension keeps you close to your best pickaxe
    return max(0, best_pick - gap)


def simulate(runs=120, verbose=True):
    prices = {}
    total_h = 0.0
    log = []
    unlocked = 0       # highest cave index unlocked (0 = cave 1)
    best_pick = 0
    n, A = 0, 0
    for run in range(1, runs + 1):
        s = progress_state(run)
        days = total_h / PLAY_H_PER_DAY
        s["streak_luck"] = streak_luck(days)
        climb_h = 0.0
        if run == 1:
            t_prev, pick, cave = 0, 0, 0
            for k, (kind, idx, t) in enumerate(RUN1_TARGETS):
                inc = first_session_income(cave, pick, 3, n, A, s) * SPEND_SHARE
                prices[(kind, idx)] = inc * (t - t_prev) / 60 * RUN1_CAL[k]
                if kind == "pick":
                    pick = idx
                else:
                    cave = idx
                t_prev = t
            unlocked, best_pick, climb_h = 4, 4, 165 / 60
        else:
            pick = head_start(best_pick, n, A)
            while pick < best_pick:
                cave, inc = best_cave_for(pick, unlocked, PICK_LEVEL, n, A, s, days)
                climb_h += prices[("pick", pick + 1)] / (inc * MEDIAN * SPEND_SHARE)
                pick += 1
        cave, inc = best_cave_for(best_pick, unlocked, PICK_LEVEL, n, A, s, days)
        F = frontier_h(run)
        opened = ""
        target = {v: k for k, v in UNLOCK_RUN.items()}.get(run)
        if target is not None and target > unlocked:
            gates = []
            if REC_PICK[target] > best_pick:
                gates.append(("pick", REC_PICK[target]))
            gates.append(("cave", target))
            cur_pick = best_pick
            for g in gates:
                c, inc_g = best_cave_for(cur_pick, unlocked, PICK_LEVEL, n, A, s, days)
                prices[g] = inc_g * MEDIAN * GATE_SHARE * F / len(gates)
                if g[0] == "pick":
                    cur_pick = g[1]
            best_pick = max(best_pick, REC_PICK[target])
            unlocked = target
            opened = ", ".join(f"{k} {i + 1 if k == 'cave' else PICKS[i][0]}" for k, i in gates)
        share = REBIRTH_SHARE_UNLOCK if opened else REBIRTH_SHARE
        rebirth_cost = inc * MEDIAN * F * share * (REBIRTH1_CAL if run == 1 else 1)
        run_h = climb_h + F
        total_h += run_h
        L = gem_luck(best_pick, n, A, s, potion_avg(days))
        log.append(dict(pick=best_pick, unlock=bool(opened), run=run, n=n, A=A, L=L, climb=climb_h, run_h=run_h, total=total_h,
                        days=total_h / PLAY_H_PER_DAY, cave=cave + 1, inc=inc,
                        rebirth=rebirth_cost, opened=opened))
        # rebirth / ascension
        if n == 24 and A == 0:
            n, A = 0, 1
        elif A >= 1 and n == 9:
            n, A = 0, A + 1
        else:
            n += 1
    if verbose:
        print(f"{'run':>3} {'n':>2} {'A':>1} {'luck':>7} {'climb':>6} {'run_h':>6} {'total':>6} {'day':>5} cave income/h rebirth opened")
        for e in log:
            print(f"{e['run']:>3} {e['n']:>2} {e['A']:>1} {e['L']:>7.1f} {e['climb']:>6.2f} {e['run_h']:>6.2f} "
                  f"{e['total']:>6.1f} {e['days']:>5.1f} {e['cave']:>4} {fmt(e['inc']):>8} {fmt(e['rebirth']):>7} {e['opened']}")
    return prices, log


if __name__ == "__main__":
    prices, log = simulate()
    print()
    order = sorted(prices, key=lambda g: prices[g])
    for g in order:
        print(g[0], g[1] + 1 if g[0] == "cave" else PICKS[g[1]][0], fmt(prices[g]))
