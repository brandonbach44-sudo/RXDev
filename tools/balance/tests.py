"""Validation suite: catches errors before anything is built."""
import random
from sim3 import *
from model2 import ONE_IN, COLS
from gems import GEMS, TIER_ORDER
import journey3

fails = []


def check(cond, msg):
    if not cond:
        fails.append(msg)


# 1. Gem list
names = [g[0] for g in GEMS]
check(len(GEMS) == 98, f"expected 98 gems, got {len(GEMS)}")
check(len(set(names)) == len(names), "duplicate gem names")

# 2. Every tier a cave can roll has at least one gem from that cave, and every gem can roll at home
for c in range(12):
    row = dict(zip(COLS, ONE_IN[c]))
    tiers_rollable = {t for t, x in row.items() if x} | {"Common"}
    tiers_present = {g[1] for g in GEMS if g[2] == c + 1}
    for t in tiers_rollable:
        check(t in tiers_present, f"cave {c+1} can roll {t} but has no {t} gem")
    for t in tiers_present:
        check(t in tiers_rollable, f"cave {c+1} has a {t} gem that can never roll")

# 3. Odds tables: probabilities sum to 1, never negative, luck never lowers rare chances
for c in range(12):
    prev = None
    for L in [1, 1.5, 3, 10, 36, 100, 250, 700, 2000]:
        p = tier_probs(c, L)
        check(abs(sum(p.values()) - 1) < 1e-9, f"cave {c+1} L={L} probs sum {sum(p.values())}")
        check(all(v >= 0 for v in p.values()), f"cave {c+1} negative prob")
        if prev:
            for t in ["Legendary", "Mythic", "Exotic", "Divine", "Celestial"]:
                if t in p:
                    # rarest tier must never get less likely with more luck
                    if t == [x for x in ["Celestial", "Divine", "Exotic", "Mythic", "Legendary"] if x in p][0]:
                        check(p[t] >= prev[t] - 1e-12, f"cave {c+1} {t} drops as luck rises at L={L}")
        prev = p

# 4. Monte Carlo of the actual roll procedure vs the exact formula
def roll_once(cave, L, rng):
    row = dict(zip(COLS, ONE_IN[cave]))
    for t in ["Celestial", "Divine", "Exotic", "Mythic", "Legendary", "Epic", "Rare", "Uncommon"]:
        x = row.get(t)
        if x and rng.random() < min(TIER_CAP[t], L ** EXP[t] / x):
            return t
    if cave >= 1 and rng.random() < 1 / 12:
        return "Fool"
    return "Common"

rng = random.Random(42)
N = 1_000_000
for cave, L in [(0, 1.0), (4, 1.5), (8, 11.0), (11, 36.0)]:
    counts = {}
    for _ in range(N):
        t = roll_once(cave, L, rng)
        counts[t] = counts.get(t, 0) + 1
    exact = tier_probs(cave, L)
    for t, p in exact.items():
        if p * N >= 200:  # only test tiers with enough samples
            obs = counts.get(t, 0) / N
            sigma = (p * (1 - p) / N) ** 0.5
            check(abs(obs - p) < 4 * sigma, f"MC mismatch cave {cave+1} L={L} {t}: {obs:.5f} vs {p:.5f}")

# 5. Size and quality tables
check(abs(sum(QUAL_W) - 100) < 1e-6, f"quality weights sum {sum(QUAL_W)}")
check(abs(sum(SIZE_W) - 100) < 1e-6, f"size weights sum {sum(SIZE_W)}")

# 6. Companion roll odds, wheel prize tables and mutation weights sum to 100
ROLL_ODDS = {
    "Stone": [70, 25, 4.5, 0.45, 0.05, 0, 0], "Iron": [45, 35, 15, 4.5, 0.45, 0.05, 0],
    "Gold": [25, 35, 25, 12, 2.8, 0.2, 0], "Diamond": [0, 20, 35, 30, 13, 2, 0],
    "Mythic": [0, 0, 15, 40, 35, 9.9, 0.1], "Celestial": [0, 0, 0, 20, 50, 28, 2],
}
for k, v in ROLL_ODDS.items():
    check(abs(sum(v) - 100) < 1e-6, f"{k} roll odds sum {sum(v)}")
WHEELS = {
    "Copper": [30, 20, 15, 12, 10, 7, 5, 1], "Silver": [25, 18, 15, 12, 12, 10, 6, 2],
    "Gold": [22, 18, 15, 12, 10, 10, 8, 5], "Diamond": [20, 15, 15, 12, 12, 11, 10, 5],
    "Celestial": [18, 17, 15, 12, 12, 10, 10, 6],
}
for k, v in WHEELS.items():
    check(abs(sum(v) - 100) < 1e-6, f"{k} wheel sums {sum(v)}")

# 7. Journey: prices rise, runs are sensible length, every cave opens, no NaN
prices, log = journey3.simulate(verbose=False)
seq = []
for c in range(1, 12):
    rp = REC_PICK[c]
    if rp != REC_PICK[c - 1]:
        seq.append(("pick", rp))
    seq.append(("cave", c))
for g in seq:
    check(g in prices, f"no price for {g}")
vals = [prices[g] for g in seq if g in prices]
check(all(b > a for a, b in zip(vals, vals[1:])), "gate prices are not strictly rising")
for e in log:
    check(e["run_h"] == e["run_h"] and 1.5 <= e["run_h"] <= 7.0, f"run {e['run']} length {e['run_h']:.2f}h out of range")
    check(e["climb"] <= 3.5, f"run {e['run']} climb {e['climb']:.2f}h too long")
first_r10 = next(e["total"] for e in log if e["n"] == 10 and e["A"] == 0)
cave12 = next(e["total"] for e in log if "cave 12" in e["opened"])
asc = next(e["total"] for e in log if e["A"] == 1)
check(25 <= first_r10 <= 40, f"Rebirth 10 at {first_r10:.1f}h")
check(75 <= cave12 <= 100, f"Cave 12 at {cave12:.1f}h")
check(95 <= asc <= 130, f"First Ascension at {asc:.1f}h")
reb = [e["rebirth"] for e in log if e["A"] == 0]
check(all(b >= a for a, b in zip(reb, reb[1:])), "rebirth costs decrease somewhere")

# 8. Luck cap and formula sanity
s = progress_state(30)
check(gem_luck(9, 25, 10, s, 1.0) == 250, "luck cap not applied")
check(rebirth_mult(0, 0) == 1, "rebirth mult at 0 should be 1")

# 8b. Every tier stays findable at any luck (Commons never vanish)
for c in range(12):
    for L in [1, 25, 250, 700, 5000]:
        p = tier_probs(c, L)
        check(p["Common"] > 0.05, f"cave {c+1} L={L}: Common only {p['Common']:.3f}")
        for tname, v in p.items():
            if tname != "Fool" or c >= 1:
                check(v > 0, f"cave {c+1} L={L}: {tname} impossible")

# 9. Hardness: the recommended pickaxe (level 0) keeps Common to Epic in its cave
for c in range(12):
    for t in ["Common", "Uncommon", "Rare", "Epic"]:
        check(gem_hardness(c, t) <= REC_PICK[c] + 1, f"cave {c+1} {t} shatters with the recommended pickaxe")
    check(gem_hardness(c, "Celestial") <= 12 if c == 11 else True, "Celestial hardness beyond max")

# Pickaxe upgrades: Wooden has none (a free level-10 Wooden would match Stone's hardness), and
# every level of every other pickaxe costs something.
from model import upgrade_cost, UPGRADABLE_FROM, UPGRADE_MAX_LEVEL
check(UPGRADABLE_FROM == 1, "only the Wooden pickaxe should lack upgrades")
check(upgrade_cost(0, 0, 1) is None, "the Wooden pickaxe must not be upgradable")
check(all(upgrade_cost(100, i, lv) > 0 for i in range(UPGRADABLE_FROM, len(PICKS)) for lv in range(1, UPGRADE_MAX_LEVEL + 1)),
      "an upgradable pickaxe has a free upgrade level")

print("FAILURES:" if fails else "ALL CHECKS PASSED")
for f in fails:
    print(" -", f)

# ---- prized gems: 5x rarer, 5x price, normal tier-mates untouched
import sim3 as _s
_m = _s._prized_mult()
assert abs(_m[(2, "Epic")] - (1 + 0.2 * 5) / 1.2) < 1e-9, "prized mult wrong"
assert all(v >= 1 for v in _m.values()), "prized must never lower value"
assert _m.get((0, "Common"), 1.0) == 1.0, "non-prized tiers unchanged"
print("prized pricing OK")

# ---- social luck: friends in server, Good Company perk, party. Solo prices untouched;
# a full social group stays a small edge (under 15% income early, under 5% from run 10)
import sim3 as _s3
assert abs(_s3.social_luck(1) - 0.03) < 1e-9 and abs(_s3.social_luck(5) - 0.09) < 1e-9, "friend luck wrong"
assert abs(_s3.social_luck(3, 3) - 0.18) < 1e-9, "Good Company max wrong"
_max = _s3.social_luck(3, 3, 4)
for _run, _cave, _pick, _n, _A, _cap in [(1, 0, 1, 0, 0, 1.15), (1, 2, 3, 0, 0, 1.15), (5, 5, 6, 4, 0, 1.10), (10, 8, 8, 9, 0, 1.05), (30, 11, 9, 5, 1, 1.05)]:
    _st = _s3.progress_state(_run)
    _solo = _s3.active_income(_cave, _pick, 5, _n, _A, _st, 0.2)
    _st["social_luck"] = _max
    _group = _s3.active_income(_cave, _pick, 5, _n, _A, _st, 0.2)
    assert _group / _solo < _cap, f"social edge too big in run {_run}: {_group/_solo:.3f}"
print("social luck OK")

# ---- secondary currencies: Prisms, Gem Dust, Rebirth Tokens, Essence, Shards (currencies.py)
import currencies as _cur
_cf = _cur.check()
assert not _cf, "currency checks failed:\n - " + "\n - ".join(_cf)
print("currencies OK")

# ---- companions, automation, geodes and expeditions (companions.py, milestone 6)
import companions as _cp
for _k, _v in _cp.ROLL_ODDS.items():
    assert abs(sum(_v) - 100) < 1e-6, f"{_k} companion odds sum {sum(_v)}"
    assert _v == ROLL_ODDS[_k], f"{_k} companion odds differ from section 6"
assert abs(_cp.ROLL_ODDS["Stone"][0] / _cp.COUNT_BY_RARITY[0] - 23.33) < 0.01, "Stone Common share wrong"
assert abs(100 / (_cp.ROLL_ODDS["Diamond"][5] / _cp.COUNT_BY_RARITY[5]) - 150) < 1e-6, "Diamond Mythic not 1 in 150"
assert sum(_cp.COUNT_BY_RARITY) + 1 == 23, "23 companions including Earl"
assert 2 * _cp.WORKER_CAP <= max(_s3.progress_state(r)["worker_share"] for r in range(1, 200)) + 1e-9, "worker cap above the model"
assert abs(_cp.COMPANION_LUCK_CAP - max(_s3.progress_state(r)["comp_luck"] for r in range(1, 200))) < 1e-9, "companion luck cap differs from the model"
assert _cp.level_mult(_cp.MAX_LEVEL) < 2.0, "max level more than doubles a bonus"
# First-mutation rolls: a real roll kind, and all 16 together under 5% of the Gold Rolls a
# player earns from breaks by the time Cave 12 opens (79 h at 1,600 breaks an hour).
assert _cp.FIRST_MUTATION_ROLL in _cp.ROLL_ODDS, "first-mutation roll is not a roll kind"
_gold_by_cave12 = 79 * 1600 / 250
assert _cp.MUTATION_COUNT < 0.05 * _gold_by_cave12, f"16 first-mutation rolls vs {_gold_by_cave12:.0f} Gold Rolls"
# Levelling by duplicates alone: about one duplicate a level, so a Common maxes in a few hours of Stone Rolls.
assert sum(_cp.xp_to_next(l) for l in range(1, _cp.MAX_LEVEL)) == 40 * sum(l * l for l in range(1, 25))
# Geodes and expeditions stay small next to active mining.
for _run, _cave, _pick, _n, _A in [(1, 0, 0, 0, 0), (1, 2, 2, 0, 0), (5, 5, 6, 4, 0), (30, 11, 9, 5, 1)]:
    _st = _s3.progress_state(_run)
    _L = _s3.gem_luck(_pick, _n, _A, _st, 0)
    _ph = _pick + 1 + _st["hard_bonus"]
    _share = _s3.geode_extra(_cave, _L, _st["Q"], _st["Z"], _st["mut"], _ph) / _s3.ev_break(_cave, _L, _st["Q"], _st["Z"], _st["mut"], _ph)
    assert _share < 0.07, f"geodes add {_share:.1%} in run {_run}"
    _act = _s3.active_income(_cave, _pick, 5, _n, _A, _st, 0.2)
    _exp = _s3.expedition_income(_cave, _pick, _n, _A, _st)
    assert _exp / _act < 0.08, f"expeditions are {_exp/_act:.1%} of active income in run {_run}"
# A drone's fuel is a small share of the Commons a player mines (about 65% of 1,600 breaks an hour).
assert 360 / _cp.DRONE_ROLLS_PER_COMMON * 4 < 0.5 * 1600 * 0.65, "4 drones burn over half the Commons"
print("companions and automation OK")

# ---- rebirth costs after Ascension 1 and the respec price (rebirth_costs.py, milestone 7)
import rebirth_costs as _rc
_rcf = _rc.check(_rc.table())
assert not _rcf, "rebirth cost checks failed:\n - " + "\n - ".join(_rcf)
print("rebirth costs OK")


# ---- all caves and exploration: spots, special nodes, Mimics, mechanics, drone vaults (exploration.py, milestone 8)
import exploration as _ex
_exf = _ex.check()
assert not _exf, "exploration checks failed:\n - " + "\n - ".join(_exf)
print("exploration OK")
