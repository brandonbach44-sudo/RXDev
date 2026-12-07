"""Rarity-ladder odds model (replaces the weight-sensitivity tier roll).

Each tier from Uncommon up has a base chance per break, written as 1 in X.
Luck raises it: p = min(1, p_base * L ** e_tier). Tiers are checked rarest
first; the first success wins. If nothing hits, the break is Fool's
(caves 2+, fixed 1 in 12) or Common.
"""
from model import BASE, FOOL_VALUE, CAVE_MULT, size_ev, quality_ev, MUT_EV, fmt, one_in

LADDER = ["Celestial", "Divine", "Exotic", "Mythic", "Legendary", "Epic", "Rare", "Uncommon"]
EXP = {"Uncommon": 0.5, "Rare": 0.6, "Epic": 0.7, "Legendary": 0.8, "Mythic": 0.85,
       "Exotic": 0.9, "Divine": 0.95, "Celestial": 1.0}
TIER_BASE = {"Common": 5, "Uncommon": 25, "Rare": 150, "Epic": 900, "Legendary": 6_000,
             "Mythic": 50_000, "Exotic": 600_000, "Divine": 10_000_000, "Celestial": 500_000_000}

# Base "1 in X" per cave (None = not in this cave)
ONE_IN = [
    # Unc, Rare, Epic, Leg, Myth, Exo, Div, Cel
    [4, 15, None, None, None, None, None, None],
    [4, 12, None, None, None, None, None, None],
    [4, 10, 150, None, None, None, None, None],
    [4, 10, 80, 2_000, None, None, None, None],
    [4, 9, 60, 1_500, None, None, None, None],
    [4, 9, 50, 1_000, None, None, None, None],
    [4, 9, 40, 600, 10_000, None, None, None],
    [4, 8, 35, 500, 6_000, None, None, None],
    [4, 8, 30, 400, 3_000, 100_000, None, None],
    [4, 8, 25, 300, 2_000, 60_000, None, None],
    [4, 8, 25, 250, 1_500, 40_000, 1_000_000, None],
    [4, 7, 20, 200, 1_200, 25_000, 500_000, 10_000_000],
]
COLS = ["Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Exotic", "Divine", "Celestial"]
FOOL_ONE_IN = 12


def tier_probs(cave, L):
    """Exact probability of each tier for one break."""
    row = dict(zip(COLS, ONE_IN[cave]))
    probs = {}
    remain = 1.0
    for t in LADDER:
        x = row.get(t)
        if not x:
            continue
        p = min(1.0, (1 / x) * L ** EXP[t])
        probs[t] = remain * p
        remain *= (1 - p)
        if remain <= 0:
            break
    fool = (1 / FOOL_ONE_IN) if cave >= 1 else 0
    probs["Fool"] = remain * fool
    probs["Common"] = remain * (1 - fool)
    return probs


def ev_break(cave, L, Z=1.0, Q=1.0, sell_bonus=0.0):
    probs = tier_probs(cave, L)
    v = 0.0
    for t, p in probs.items():
        if t == "Fool":
            v += p * FOOL_VALUE
        else:
            v += p * TIER_BASE[t] * CAVE_MULT[cave]
    q = quality_ev(Q, glitch_allowed=(cave == 9), glitch_x3=(cave == 9))
    return v * size_ev(Z) * q * MUT_EV * (1 + sell_bonus)
