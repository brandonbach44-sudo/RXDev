"""Rebirth costs after Ascension 1, and the perk respec price (milestone 7).

The cost of each rebirth comes from the journey model (journey3.py): the rebirth costs a share of
the run's income, so it rises with luck through an Ascension and drops back when an Ascension
resets rebirth luck. Ascension 0 costs are in Config.Rebirth.costs already; this script prints
the table for Ascensions 1 to 10 (10 resets each: 9 rebirths and the Ascension, which is the
10th reset and pays its cost) and the growth used past Ascension 10.

Every cost is rounded down to 2 significant figures, like the Ascension 0 table.

Run:  python3 rebirth_costs.py          (table and checks)
      python3 rebirth_costs.py --luau   (the Luau for Config.Rebirth)
"""
import math
import sys

import journey3

ASCENSIONS = 10
RESETS_PER_ASCENSION = 10   # every Ascension after the first needs Rebirth 10

# Respec: the first is free; later ones cost RESPEC_BASE x level ^ RESPEC_EXPONENT cash.
RESPEC_BASE = 500
RESPEC_EXPONENT = 2


def respec_cost(level):
    return RESPEC_BASE * level ** RESPEC_EXPONENT


def floor2(x):
    """Round down to 2 significant figures, but never coarser than a whole trillion, so costs
    past 100T still rise from one rebirth to the next."""
    if x <= 0:
        return 0
    digits = int(math.floor(math.log10(x))) - 1
    step = min(10 ** digits, 10 ** 12) if x >= 1e12 else 10 ** digits
    return int(x // step * step)


def table():
    # 25 resets in Ascension 0, then 10 per Ascension: enough runs to finish Ascension 10.
    runs = 25 + ASCENSIONS * RESETS_PER_ASCENSION
    _, log = journey3.simulate(runs=runs, verbose=False)
    out = {}
    for e in log:
        if e["A"] >= 1:
            out.setdefault(e["A"], [])
            out[e["A"]].append(floor2(e["rebirth"]))
    return out


def growth(t):
    """Average rise of an Ascension's costs over the one before, over the last 5 Ascensions."""
    ratios = [t[a][0] / t[a - 1][0] for a in range(ASCENSIONS - 4, ASCENSIONS + 1)]
    return round(sum(ratios) / len(ratios), 3)


def check(t):
    fails = []
    for a in range(1, ASCENSIONS + 1):
        row = t.get(a, [])
        if len(row) != RESETS_PER_ASCENSION:
            fails.append(f"Ascension {a} has {len(row)} costs, not {RESETS_PER_ASCENSION}")
            continue
        if any(b < c for b, c in zip(row[1:], row[:-1])):
            fails.append(f"Ascension {a} costs drop within the Ascension")
        rises = [b / c - 1 for b, c in zip(row[1:], row[:-1])]
        if a == 1 and not (0.03 <= min(rises) and max(rises) <= 0.2):
            fails.append(f"Ascension 1 costs rise {min(rises):.0%} to {max(rises):.0%} a rebirth, doc says about 4% to 18%")
    if abs(t[1][0] - 28e12) > 1e12:
        fails.append(f"Ascension 1 starts at {t[1][0]:.3g}, doc says 28T")
    if abs(t[ASCENSIONS][0] - 86e12) > 3e12:
        fails.append(f"Ascension 10 starts at {t[ASCENSIONS][0]:.3g}, doc says about 86T")
    if not 1.0 < growth(t) < 1.15:
        fails.append(f"growth past Ascension 10 is {growth(t)}")
    # Respec: cheap next to a rebirth, rising with level.
    if respec_cost(30) > 0.05 * 28e6:
        fails.append("a level 30 respec costs over 5% of the first rebirth")
    if respec_cost(200) > 0.01 * 150e9:
        fails.append("a level 200 respec costs over 1% of Rebirth 11")
    return fails


def fmt(x):
    for unit, size in (("T", 1e12), ("B", 1e9), ("M", 1e6)):
        if x >= size:
            v = x / size
            return f"{v:g} * {unit}"
    return str(x)


if __name__ == "__main__":
    t = table()
    if "--luau" in sys.argv:
        print("\tafterAscension = {")
        for a in range(1, ASCENSIONS + 1):
            print(f"\t\t{{ {', '.join(fmt(c) for c in t[a])} }},")
        print("\t},")
        print(f"\tbeyondGrowth = {growth(t)},")
        print(f"\trespec = {{ base = {RESPEC_BASE}, exponent = {RESPEC_EXPONENT} }},")
    else:
        for a in range(1, ASCENSIONS + 1):
            print(f"A{a:2d}: " + ", ".join(f"{c / 1e12:.0f}T" for c in t[a]))
        print("growth past Ascension 10:", growth(t))
        fails = check(t)
        print("\n".join(fails) if fails else "rebirth costs OK")
