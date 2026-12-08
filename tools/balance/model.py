"""Gem Depths balance model.

Computes odds, expected value per break, break times and income per hour,
then derives prices that hit pacing targets. All inputs mirror the design doc.
"""
import math

TIERS = ["Common", "Fool", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Exotic", "Divine", "Celestial"]
BASE = [5, None, 25, 150, 900, 6_000, 50_000, 600_000, 10_000_000, 500_000_000]
FOOL_VALUE = 10  # flat, any cave
SENS = [0, 0, 0.10, 0.25, 0.40, 0.55, 0.70, 0.85, 1.0, 1.0]

CAVE_W = [
    [70, 0, 24, 6, 0, 0, 0, 0, 0, 0],
    [58, 8, 25, 9, 0, 0, 0, 0, 0, 0],
    [54, 8, 24, 11, 3, 0, 0, 0, 0, 0],
    [52, 8, 23, 11, 5, 1, 0, 0, 0, 0],
    [51, 8, 23, 11, 5.5, 1.5, 0, 0, 0, 0],
    [50, 8, 23, 11, 6, 2, 0, 0, 0, 0],
    [50, 8, 22, 11, 6, 2.5, 0.5, 0, 0, 0],
    [49, 8, 22, 11, 6.5, 2.6, 0.9, 0, 0, 0],
    [50, 8, 22, 10, 6, 2.8, 1.1, 0.1, 0, 0],
    [49.5, 8, 22, 10, 6, 3, 1.3, 0.2, 0, 0],
    [52, 8, 22, 10, 5, 2, 0.9, 0.09, 0.01, 0],
    [51.8899, 8, 22, 10, 5, 2, 1, 0.1, 0.01, 0.0001],
]
CAVE_MULT = [1, 3, 10, 30, 100, 300, 1e3, 3e3, 1e4, 3e4, 1e5, 3e5]

SIZE_W = [15, 25, 45, 10, 4, 0.9, 0.1]
SIZE_M = [0.5, 0.8, 1, 1.5, 3, 8, 25]
SIZE_S = [0, 0, 0, 0.5, 0.75, 0.9, 1]

QUAL_W = [10, 15, 55, 13, 4.5, 1.5, 0.9, 0.1]
QUAL_M = [0.3, 0.6, 1, 2, 5, 10, 25, 100]
QUAL_S = [0, 0, 0, 0.5, 0.75, 0.9, 1, 1]

# Pickaxes: name, power, luck, hardness
PICKS = [
    ("Wooden", 1, 0.00), ("Stone", 3, 0.05), ("Copper", 8, 0.10), ("Iron", 20, 0.20),
    ("Steel", 50, 0.35), ("Cobalt", 125, 0.60), ("Mythril", 300, 1.0),
    ("Dragonbone", 750, 1.75), ("Voidsteel", 2000, 3.0), ("Starforged", 5000, 5.0),
]
REC_PICK = [0, 1, 2, 3, 4, 4, 5, 5, 6, 7, 8, 9]  # recommended pickaxe index per cave
# Pickaxe upgrades: +10% power per level, level n costs 2% of the pickaxe's price times n,
# +1 hardness at level 10. The Wooden pickaxe (index 0) cannot be upgraded: it is free, so its
# upgrades would cost nothing, and a level-10 Wooden would match Stone's hardness.
UPGRADE_MAX_LEVEL = 10
UPGRADE_COST_SHARE = 0.02
UPGRADABLE_FROM = 1  # first pickaxe index that has upgrade levels (Stone)


def upgrade_cost(pick_price, pick_idx, level):
    """Cash for upgrade level `level` (1-10), or None if this pickaxe has no upgrades."""
    if pick_idx < UPGRADABLE_FROM:
        return None
    return pick_price * UPGRADE_COST_SHARE * level
# Rock HP on layer 1: 4 hits for the recommended pickaxe at level 0
CAVE_HP = [4 * PICKS[REC_PICK[c]][1] for c in range(12)]


def luck_weights(w, sens, L):
    adj = [wi * (1 + (L - 1) * si) for wi, si in zip(w, sens)]
    tot = sum(adj)
    return [a / tot for a in adj]


def tier_probs(cave, L):
    return luck_weights(CAVE_W[cave], SENS, L)


def size_ev(Z=1.0):
    p = luck_weights(SIZE_W, SIZE_S, Z)
    return sum(pi * m for pi, m in zip(p, SIZE_M))


def quality_ev(Q=1.0, glitch_allowed=False, glitch_x3=False):
    w = list(QUAL_W)
    if not glitch_allowed:
        w[-1] = 0
    elif glitch_x3:
        w[-1] *= 3
    p = luck_weights(w, QUAL_S, Q)
    return sum(pi * m for pi, m in zip(p, QUAL_M))


MUT_EV = 1 + 0.01 * (3.0 - 1)  # 1% mutate, average x3


def ev_break(cave, L, Z=1.0, Q=1.0, sell_bonus=0.0):
    p = tier_probs(cave, L)
    tier_val = 0.0
    for i, pi in enumerate(p):
        if TIERS[i] == "Fool":
            tier_val += pi * FOOL_VALUE / CAVE_MULT[cave]  # flat, convert later
        else:
            tier_val += pi * BASE[i]
    gem_part = tier_val * CAVE_MULT[cave]
    q = quality_ev(Q, glitch_allowed=(cave == 9), glitch_x3=(cave == 9))
    return gem_part * size_ev(Z) * q * MUT_EV * (1 + sell_bonus)


def break_seconds(cave, pick_idx, pick_level, speed_bonus=0.0, power_bonus=0.0,
                  layer=1, overhead=0.7, swing=0.5):
    hp = CAVE_HP[cave] * (2 ** (layer - 1))
    dmg = PICKS[pick_idx][1] * (1 + 0.1 * pick_level) * (1 + power_bonus)
    hits = math.ceil(hp / dmg)
    return hits * swing / (1 + speed_bonus) + overhead


def one_in(p):
    return float("inf") if p <= 0 else 1 / p


def fmt(n):
    for unit, v in (("Q", 1e15), ("T", 1e12), ("B", 1e9), ("M", 1e6), ("K", 1e3)):
        if abs(n) >= v:
            return f"{n / v:.3g}{unit}"
    return f"{n:.3g}"
