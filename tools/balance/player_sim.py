"""Agent simulation of a real player's first run, rock by rock, with random rolls.
Checks the deterministic targets hold under luck variance.
The player mines their newest cave, sells when the bag is full, spins the Copper wheel
every 15 minutes, and spends 60% of cash on the next pickaxe or cave (40% goes to gear,
upgrades and the Auto-Swing, as in the economy model). Sessions are 3 hours a day with
offline earnings between them and the Daily Streak calendar at each login."""
import random, math, sys
from sim3 import *
from sim3 import _prized_mult
from model import luck_weights
from journey3 import simulate
from companions import geode_one_in, GEODE_LUCK, GEODE_ROLLS
PRICES, _ = simulate(verbose=False)
ORDER = [("pick",1),("cave",1),("pick",2),("cave",2),("pick",3),("cave",3),("pick",4),("cave",4)]
TARGET_MIN = [4,12,25,45,65,95,125,165]
REBIRTH = None
PM = _prized_mult()
MUT_TABLE = [(10,2),(10,2),(10,2.5),(10,3),(5,3),(5,4),(5,2.5),(5,3),(1.6,4),(1.6,5),(1.6,5),(1.6,2.2)]
MW = [w for w,_ in MUT_TABLE]; MM = [m for _,m in MUT_TABLE]

def roll_gem(rng, cave, L, Q, Z, mut, ph):
    probs = tier_probs(cave, L)
    r = rng.random(); acc = 0
    for t, p in probs.items():
        acc += p
        if r < acc: break
    if t == "Fool": return 10, t
    val = TIER_BASE[t] * CAVE_MULT[cave]
    k = PM.get((cave, t), 1.0)
    if k > 1:   # prized split: 1 normal + 1 prized at weight 0.2
        val *= 5 if rng.random() < 0.2/1.2 else 1
    if gem_hardness(cave, t) > ph: return val * 0.05, "shatter"
    sz = rng.choices(SIZE_M, weights=luck_weights(SIZE_W, SIZE_S, Z))[0]
    qw = list(QUAL_W); qw[-1] = 0
    q = rng.choices(QUAL_M, weights=luck_weights(qw, QUAL_S, Q))[0]
    m = rng.choices(MM, weights=MW)[0] if rng.random() < 0.01 * (1 + mut) else 1
    return val * sz * q * m, t

def play(seed, rebirth_cost):
    rng = random.Random(seed)
    s = progress_state(1); s["streak_luck"] = 0
    t = 0.0; cash = 0.0; bag = 0; bag_val = 0.0
    pick, cave, level = 0, 0, 3
    step = 0; times = []; firsts = {}
    ev_offset = rng.randrange(4)
    rush_phase = rng.uniform(0, GEM_RUSH_CYCLE); next_wheel = 900
    session_end = 3 * 3600; recent_income = []
    while True:
        # world event and Gem Rush
        ev = EVENTS[(int(t // 900) + ev_offset) % 4]
        name, lx, frenzy, qx, zx, mx = ev
        rush = 2 if ((t + rush_phase) % GEM_RUSH_CYCLE) < GEM_RUSH_SECONDS else 1   # Gem Rush: 3 min about hourly
        L = gem_luck(pick, 0, 0, s, potion_avg(0)) * lx * rush * 1.05
        spr = seconds_per_rock(cave, pick, level, s, frenzy) - BAG_TRIP / BAGS[cave]
        ph = pick + 1 + s["hard_bonus"]
        for who, luck in (("me", L), ("worker", L * 0.5)):
            if who == "worker" and rng.random() > s["worker_share"]: continue
            v, tier = roll_gem(rng, cave, luck, s["Q"] * qx, s["Z"] * zx, s["mut"] * mx, ph)
            if rng.random() < NODE_SHARE:   # an event node: its event's mutation and secrets
                v += event_node_extra(name, cave, luck, s["Q"] * qx, s["Z"] * zx, s["mut"] * mx, ph, pick)
            if rng.random() < 1 / geode_one_in(cave):   # a geode node: 3 rolls at +25% luck instead
                v = sum(roll_gem(rng, cave, luck * GEODE_LUCK, s["Q"] * qx, s["Z"] * zx, s["mut"] * mx, ph)[0]
                        for _ in range(GEODE_ROLLS))
            v *= (1 + s["sell"] + s["comp_sell"]) * (1 + s["mastery_value"])
            bag += 1; bag_val += v
            if tier in ("Rare","Epic","Legendary") and tier not in firsts: firsts[tier] = t/60
        t += spr
        if bag >= BAGS[cave]:
            t += BAG_TRIP; recent_income.append((t, bag_val))
            spend = 0.6 if step < len(ORDER) else 0.5
            cash += bag_val * spend; bag = 0; bag_val = 0
        if t >= next_wheel:   # Copper wheel: 30% 1 min of income, 1% jackpot 15 min
            next_wheel += 900
            inc_h = sum(v for tt, v in recent_income if tt > t - 900) * 4
            r = rng.random()
            cash += (inc_h / 60 * (1 if r < 0.30 else 15 if r > 0.99 else 0)) * 0.6
        if step < len(ORDER):
            kind, idx = ORDER[step]
            if cash >= PRICES[(kind, idx)]:
                cash -= PRICES[(kind, idx)]
                if kind == "pick": pick = idx
                else: cave = idx
                times.append(t / 60); step += 1
        elif level < 5:
            level = 5          # pickaxe upgrades to level 5 once Cave 5 is open (as in the model)
        elif cash >= rebirth_cost:
            return times, t / 60, firsts
        if t >= session_end:   # log off: offline earnings for 21 h, then next day's calendar
            inc_h = sum(v for tt, v in recent_income if tt > t - 3600)
            cash += inc_h * s["offline_rate"] * min(s["offline_h"], 21) * 0.6
            cash += inc_h / 60 * 0 * 0.6     # day 2 calendar is a Luck Potion, no cash
            session_end += 3 * 3600

def medians(N=300):
    _, log = simulate(verbose=False)
    res = [play(i, log[0]['rebirth']) for i in range(N)]
    meds = [sorted(r[0][i] for r in res)[N//2] for i in range(8)]
    return meds, sorted(r[1] for r in res)[N//2], log[0]['run_h']*60

if __name__ == "__main__":
    _, log = simulate(verbose=False)
    rc = log[0]["rebirth"]
    N = int(sys.argv[1]) if len(sys.argv) > 1 else 400
    res = [play(i, rc) for i in range(N)]
    import statistics as st
    names = ["Stone pickaxe","Cave 2","Copper pickaxe","Cave 3","Iron pickaxe","Cave 4","Steel pickaxe","Cave 5"]
    print(f"{'milestone':16} {'target':>7} {'p10':>7} {'median':>7} {'p90':>7}  (minutes of play)")
    for i, n in enumerate(names):
        xs = sorted(r[0][i] for r in res)
        print(f"{n:16} {TARGET_MIN[i]:>7} {xs[N//10]:>7.0f} {xs[N//2]:>7.0f} {xs[9*N//10]:>7.0f}")
    xs = sorted(r[1] for r in res)
    print(f"{'First rebirth':16} {log[0]['run_h']*60:>7.0f} {xs[N//10]:>7.0f} {xs[N//2]:>7.0f} {xs[9*N//10]:>7.0f}")
    for tier in ("Rare","Epic","Legendary"):
        xs = sorted(r[2].get(tier, 1e9) for r in res)
        print(f"first {tier:10} median {xs[N//2]:.0f} min, p90 {xs[9*N//10]:.0f} min")
