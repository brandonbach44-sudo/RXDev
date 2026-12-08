"""Full balance simulation v3.

Linear world: caves stay unlocked forever (including through rebirth).
Rebirth resets cash, pickaxe (to the Head Start tier), gear and upgrades.
Includes perks, gear, enchants, charms, companions (boosters and workers),
drones, potions, the 15-minute event loop, Gem Rush, Lucky Wheels and
hardness/shattering. Expected values are exact; a Monte Carlo check of the
roll code runs in tests.py.
"""
import math
from model2 import ONE_IN, COLS, LADDER, EXP, TIER_BASE, FOOL_ONE_IN
from model import CAVE_MULT, SIZE_W, SIZE_M, SIZE_S, QUAL_M, QUAL_S, luck_weights, fmt

QUAL_W = [10, 15, 55.48, 13, 4.5, 1.5, 0.5, 0.02]
PICKS = [  # name, power, luck, price placeholder
    ("Wooden", 1, 0.00), ("Stone", 3, 0.05), ("Copper", 8, 0.10), ("Iron", 20, 0.20),
    ("Steel", 50, 0.35), ("Cobalt", 125, 0.60), ("Mythril", 300, 1.0),
    ("Dragonbone", 750, 1.75), ("Voidsteel", 2000, 3.0), ("Starforged", 5000, 5.0),
]
REC_PICK = [0, 1, 2, 3, 4, 4, 5, 5, 6, 7, 8, 9]
CAVE_HP = [4 * PICKS[REC_PICK[c]][1] for c in range(12)]
TIER_CAP = {"Uncommon": 0.40, "Rare": 0.35, "Epic": 0.30, "Legendary": 0.30, "Mythic": 0.25,
            "Exotic": 0.20, "Divine": 0.15, "Celestial": 0.10}
HELMET_LUCK = [0, 0.02, 0.02, 0.05, 0.05, 0.10, 0.10, 0.20, 0.20, 0.35]
TIER_HARD_BONUS = {"Common": 0, "Uncommon": 0, "Rare": 0, "Epic": 0, "Legendary": 1, "Mythic": 1,
                   "Exotic": 2, "Divine": 2, "Celestial": 2}
BAGS = [20, 50, 120, 300, 750, 2000, 5000, 12000, 25000, 50000, 50000, 50000]

SWING = 0.5            # seconds per swing at base speed
OVERHEAD = 0.7         # walking and aiming per rock
BAG_TRIP = 6           # seconds: sell cart at every cave entrance and layer, or teleport
PLAY_H_PER_DAY = 3.0   # assumed daily play for wheels and offline time
SPEND_SHARE = 0.6

# Social luck (added to B, the boost part of luck). The price model is a solo player,
# so these never change prices; tests.py checks they stay a small edge.
FRIEND_LUCK = 0.03       # per Roblox friend in the server, any cave (broke a rock in the last 2 min)
FRIEND_MAX = 3           # friends that count
GOOD_COMPANY_RANK = 0.01 # Good Company perk (Explorer tier 1, 3 x 1): extra per friend per rank
GOOD_COMPANY_RANKS = 3
PARTY_LUCK = 0.05        # per party member, up to 4


def social_luck(friends=0, perk_ranks=0, party=0):
    per = FRIEND_LUCK + GOOD_COMPANY_RANK * min(perk_ranks, GOOD_COMPANY_RANKS)
    return per * min(friends, FRIEND_MAX) + PARTY_LUCK * min(party, 4)

# ---------------------------------------------------------------- progression state
def progress_state(run):
    """Bonuses a typical player has during run `run` (1-based)."""
    r = run
    s = {"run": r}
    s["S"] = min(1.10, 0.10 + 0.05 * (r - 1))                 # Prospector perk Gem Luck
    s["sell"] = min(0.55, 0.03 * r)                          # Merchant perks
    s["power"] = min(0.50, 0.025 * r)                        # Miner perks
    s["speed"] = min(0.35, 0.02 * r) + 0.10                  # Miner perks + gloves
    s["Q"] = 1 + min(1.0, 0.04 * max(0, r - 3))              # Gemcutter + Lustre
    s["Z"] = 1 + min(0.5, 0.02 * max(0, r - 3))
    s["mut"] = min(0.8, 0.03 * max(0, r - 3))
    s["enchant_luck"] = 0 if r < 4 else min(0.20, 0.02 * (r - 3))
    s["charm_luck"] = 0.10 if r >= 2 else 0.0
    s["comp_luck"] = min(0.90, 0.02 + 0.035 * (r - 1))        # booster companions
    s["comp_sell"] = min(0.20, 0.01 * r)
    s["worker_share"] = min(0.60, 0.10 + 0.025 * (r - 1))     # extra break rate from 2 workers, at half luck
    s["drones"] = 0 if r == 1 else min(4, 2 + (r - 1) // 6)   # drones in the current best cave
    s["offline_h"] = min(8, 2 + 0.5 * (r - 1))               # offline cap: base 2h + Long Nap + Bedroll tokens
    s["offline_rate"] = 0.05 + min(0.10, 0.01 * (r - 1))     # base 5% of active income + Night Shift perk
    s["mastery_value"] = min(0.20, 0.01 * r)
    s["hard_bonus"] = 1 if r >= 3 else 0                     # upgrade level 10 on the main pickaxe
    return s


def rebirth_mult(n, A=0):
    return (1 + 0.25 * n ** 0.85) * (1 + 0.75 * A)


# ---------------------------------------------------------------- odds and value
def tier_probs(cave, L, top_cap=None):
    row = dict(zip(COLS, ONE_IN[cave]))
    probs, remain = {}, 1.0
    allowed = [t for t in LADDER if row.get(t)]
    if top_cap is not None:  # drones: capped one tier below the cave's top
        allowed = allowed[1:]
    for t in allowed:
        p = min(TIER_CAP[t], (1 / row[t]) * L ** EXP[t])
        probs[t] = remain * p
        remain *= (1 - p)
    fool = (1 / FOOL_ONE_IN) if cave >= 1 else 0
    probs["Fool"] = remain * fool
    probs["Common"] = remain * (1 - fool)
    return probs


def weighted_ev(w, mult, sens, luck):
    p = luck_weights(w, sens, luck)
    return sum(a * b for a, b in zip(p, mult))


def quality_ev(Q, cave):
    w = list(QUAL_W)
    if cave != 9:
        w[-1] = 0          # Glitched locked outside Void Rift for the typical player
    else:
        w[-1] *= 3
    return weighted_ev(w, QUAL_M, QUAL_S, Q)


def size_ev(Z):
    return weighted_ev(SIZE_W, SIZE_M, SIZE_S, Z)


def gem_hardness(cave, tier):
    return REC_PICK[cave] + 1 + TIER_HARD_BONUS[tier]



# Prized gems: 5x rarer than their tier-mate, sell for 5x. Average value per drop
# for that cave+tier rises by (n_normal + W*X)/(n_normal + W).
PRIZED_W, PRIZED_X = 0.2, 5.0
def _prized_mult():
    from gems import GEMS
    from completion2 import PRIZED
    g = {}
    for name, tier, cave in GEMS:
        g.setdefault((cave - 1, tier), []).append(name in PRIZED)
    out = {}
    for k, flags in g.items():
        n = flags.count(False); p = flags.count(True)
        out[k] = (n + p * PRIZED_W * PRIZED_X) / (n + p * PRIZED_W)
    return out
PRIZED_MULT = None

def ev_break(cave, L, Q, Z, mut, pick_hardness, top_cap=None, dust_frac=0.05):
    probs = tier_probs(cave, L, top_cap)
    v = 0.0
    for t, p in probs.items():
        if t == "Fool":
            v += p * 10
            continue
        global PRIZED_MULT
        if PRIZED_MULT is None:
            PRIZED_MULT = _prized_mult()
        val = TIER_BASE[t] * CAVE_MULT[cave] * PRIZED_MULT.get((cave, t), 1.0)
        if gem_hardness(cave, t) > pick_hardness:
            val *= dust_frac  # shattered: only Gem Dust, valued at about 5%
        v += p * val
    mut_ev = 1 + 0.01 * (1 + mut) * 2.0   # 1% base, average mutation about x3
    return v * size_ev(Z) * quality_ev(Q, cave) * mut_ev


# ---------------------------------------------------------------- time and income
def seconds_per_rock(cave, pick, level, s, frenzy=False):
    dmg = PICKS[pick][1] * (1 + 0.1 * level) * (1 + s["power"])
    hits = math.ceil(CAVE_HP[cave] / dmg)
    speed = (1 + s["speed"]) * (2 if frenzy else 1)
    return hits * SWING / speed + OVERHEAD + BAG_TRIP / BAGS[cave]


EVENTS = [  # (name, luck x, speed frenzy, quality x, size x, mutation x)
    ("Meteor Shower", 2.0, False, 1, 1, 1),
    ("Miner's Frenzy", 1.0, True, 1, 1, 1),
    ("Crystal Bloom", 1.0, False, 2, 2, 1),
    ("Blood Moon", 1.0, False, 1, 1, 2),
]
# Gem Rush: about once an hour (docs/gdd/06): after each rush the game waits 30 to 90 minutes
# (60 on average), then doubles Gem Luck for 3 minutes, so a rush is on 3 of every 63 minutes.
GEM_RUSH_SECONDS = 180
GEM_RUSH_GAP_SECONDS = 3600
GEM_RUSH_CYCLE = GEM_RUSH_GAP_SECONDS + GEM_RUSH_SECONDS
GEM_RUSH_SHARE = GEM_RUSH_SECONDS / GEM_RUSH_CYCLE

# Event nodes (docs/gdd/06): while Meteor Shower, Crystal Bloom or Blood Moon runs, 3 of each
# layer's 40 rocks are the event's own node. Node breaks are the only source of the event's
# mutation and secrets, so a node break is worth a little more than a plain one.
EVENT_NODES_PER_LAYER = 3
ROCKS_PER_LAYER = 40
NODE_SHARE = EVENT_NODES_PER_LAYER / ROCKS_PER_LAYER
SECRET_VALUE_X = 3             # a secret sells like its value class tier x 3 in that cave
GILDED = (40, 3.0)             # (rarity weight, multiplier): the mutation every cave can roll
EVENT_NODE = {
    # extra mutation on node breaks as (weight, multiplier); secrets as (1 in X, value class, min pick)
    "Meteor Shower": {"mut": (20, 4.0), "secrets": [(5000, "Legendary", 3)]},  # Starlit; Skystone Agate (Iron+)
    "Crystal Bloom": {"mut": (20, 3.0), "secrets": [(2500, "Epic", 0)]},       # Bloomed; Midnight Opal
    "Blood Moon": {"mut": None, "secrets": [(3000, "Mythic", 0)]},             # Cursed needs Dark Arts; Bloodmoon Garnet
}


def event_node_extra(name, cave, L, Q, Z, mut, ph, pick):
    """Extra expected cash of one event-node break over a plain break during event `name`."""
    node = EVENT_NODE.get(name)
    if not node:
        return 0.0
    extra = 0.0
    p_mut = 0.01 * (1 + mut)
    if node["mut"]:
        w, m = node["mut"]
        gain = (GILDED[0] * GILDED[1] + w * m) / (GILDED[0] + w) - GILDED[1]
        plain = ev_break(cave, L, Q, Z, mut, ph) / (1 + p_mut * 2.0)
        extra += plain * p_mut * gain
    for one_in, tier, min_pick in node["secrets"]:
        if pick >= min_pick and gem_hardness(cave, tier) <= ph:
            extra += TIER_BASE[tier] * CAVE_MULT[cave] * SECRET_VALUE_X / one_in * size_ev(Z) * quality_ev(Q, cave)
    return extra


def gem_luck(pick, n, A, s, potion_avg):
    G = PICKS[pick][2] + HELMET_LUCK[pick] + s["enchant_luck"] + s["charm_luck"]
    B = s["comp_luck"] + potion_avg + s.get("social_luck", 0.0)
    base = (1 + G + min(1.5, s["S"]) + B) * rebirth_mult(n, A)
    return min(base, 250) * (1 + s.get("streak_luck", 0.0))


def geode_extra(cave, L, Q, Z, mut, ph):
    """Extra expected cash per break from geode nodes (companions.py): a geode replaces the
    gem with GEODE_ROLLS rolls at +25% Gem Luck (cracked at once; saving them for a Gem Rush
    is a bonus on top)."""
    from companions import GEODE_ROLLS, GEODE_LUCK, geode_one_in
    plain = ev_break(cave, L, Q, Z, mut, ph)
    return (GEODE_ROLLS * ev_break(cave, L * GEODE_LUCK, Q, Z, mut, ph) - plain) / geode_one_in(cave)


def active_income(cave, pick, level, n, A, s, potion_avg, spot=1.05):
    """Expected cash per hour of active play, averaged over the event loop and Gem Rush."""
    base_L = gem_luck(pick, n, A, s, potion_avg)
    ph = pick + 1 + s["hard_bonus"]
    total = 0.0
    for name, lx, frenzy, qx, zx, mx in EVENTS:
        for rush, share in ((1, 1 - GEM_RUSH_SHARE), (2, GEM_RUSH_SHARE)):
            L = base_L * lx * rush * spot
            ev = ev_break(cave, L, s["Q"] * qx, s["Z"] * zx, s["mut"] * mx, ph)
            ev += NODE_SHARE * event_node_extra(name, cave, L, s["Q"] * qx, s["Z"] * zx, s["mut"] * mx, ph, pick)
            ev += geode_extra(cave, L, s["Q"] * qx, s["Z"] * zx, s["mut"] * mx, ph)
            rocks = 3600 / seconds_per_rock(cave, pick, level, s, frenzy)
            worker_rocks = rocks * s["worker_share"]
            ev_worker = ev_break(cave, L * 0.5, s["Q"], s["Z"], s["mut"], ph)
            total += 0.25 * share * (rocks * ev + worker_rocks * ev_worker)
    drone_L = base_L * 0.5
    drone_ev = ev_break(cave, drone_L, s["Q"], s["Z"], s["mut"], ph, top_cap=True)
    drones = s["drones"] * 360 * drone_ev
    mult = (1 + s["sell"] + s["comp_sell"]) * (1 + s["mastery_value"])
    return (total + drones) * mult


def streak_days(days_played):
    """A typical player plays every day, so their streak equals days played (capped where bonuses stop)."""
    return days_played


def streak_luck(days_played):
    """Hot Streak: +2% Gem Luck per day in a row, up to +20% at 10 days. Applied after the 250 cap."""
    return min(0.20, 0.02 * int(streak_days(days_played)))


def wheel_bonus(days_played):
    """Extra cash as a share of active income at 3 h played a day: Lucky Wheel cash prizes
    plus the Daily Streak calendar. Sizes are in minutes of income, matching the Lucky Wheels tab:
    Copper 1 (30%), jackpot 15 (1%); Silver 3 (25%); Gold 8 (22%); Diamond 15 (20%); Celestial 30 (18%).
    Silver, Gold, Diamond and Celestial jackpots pay rolls and items, not cash."""
    streak_jp = 1 + min(0.35, 0.05 * int(streak_days(days_played)))   # streak raises jackpot odds
    mins = PLAY_H_PER_DAY * 4 * (0.30 * 1 + 0.01 * streak_jp * 15)      # Copper, every 15 min of play
    if days_played >= 3:
        mins += 6 * (0.25 * 3)          # Silver: hourly, banks 3, about 6 a day for a 3 h player
    if days_played >= 7:
        mins += 4 * (0.22 * 8)          # Gold: every 4 h
    if days_played >= 14:
        mins += 2 * (0.20 * 15)         # Diamond: every 12 h
    if days_played >= 30:
        mins += 1 * (0.18 * 30)         # Celestial: daily
    # Daily Streak calendar (7-day loop): cash on day 3 (10 min), day 5 (15 min), day 7 (30 min)
    cal = [0, 0, 10, 0, 15, 0, 30]
    d = int(streak_days(days_played))
    mins += cal[d % 7] if d < 7 else sum(cal) / 7
    return mins / (PLAY_H_PER_DAY * 60)


def potion_avg(days_played):
    """Average Gem Luck from luck potions won on wheels (+1.0 for 15 min, Mega 60 min)."""
    mins = PLAY_H_PER_DAY * 4 * 0.07 * 15
    if days_played >= 3:
        mins += 6 * 0.15 * 15
    if days_played >= 7:
        mins += 4 * 0.15 * 60
    if days_played >= 14:
        mins += 2 * 0.15 * 120
    return min(1.0, mins / (PLAY_H_PER_DAY * 60))


def offline_income(cave, pick, n, A, s, hours):
    """Drone cash from one stretch away of `hours` (already capped at the offline cap): offline
    runs at 50% efficiency and stops when the drone's vault is full (exploration.py)."""
    from exploration import drone_offline_rolls
    base_L = gem_luck(pick, n, A, s, 0)
    ph = pick + 1 + s["hard_bonus"]
    ev = ev_break(cave, base_L * 0.5, s["Q"], s["Z"], s["mut"], ph, top_cap=True)
    return s["drones"] * ev * drone_offline_rolls(cave, hours, s.get("run", 1))


OFFLINE_H_PER_DAY = 24 - PLAY_H_PER_DAY


def offline_parts(cave, pick, level, n, A, s, days, act=None):
    """Offline cash per played hour: offline mining (rate x active income) plus drones."""
    if act is None:
        act = active_income(cave, pick, level, n, A, s, potion_avg(days))
    hours = min(s["offline_h"], OFFLINE_H_PER_DAY)
    mining = act * s["offline_rate"] * hours / PLAY_H_PER_DAY
    drones = offline_income(cave, pick, n, A, s, hours) / PLAY_H_PER_DAY
    return mining, drones


def expedition_income(cave, pick, n, A, s):
    """Expedition gems per played hour (companions.py): spare companions bring back gems from
    the player's best cave at half luck."""
    from companions import expedition_gems_per_day, EXPEDITION_LUCK
    ph = pick + 1 + s["hard_bonus"]
    ev = ev_break(cave, gem_luck(pick, n, A, s, 0) * EXPEDITION_LUCK, s["Q"], s["Z"], s["mut"], ph)
    slots = 2 + (1 if n >= 5 else 0) + (1 if A >= 1 else 0)
    return expedition_gems_per_day(slots) * ev / PLAY_H_PER_DAY


def income(cave, pick, level, n, A, s, days):
    pa = potion_avg(days)
    act = active_income(cave, pick, level, n, A, s, pa)
    om, od = offline_parts(cave, pick, level, n, A, s, days, act)
    return act * (1 + wheel_bonus(days)) + om + od + expedition_income(cave, pick, n, A, s)


def first_session_income(cave, pick, level, n, A, s):
    """Day-1 income: active mining plus the Copper wheel only (no offline earnings or
    streak cash exist yet in the first session)."""
    act = active_income(cave, pick, level, n, A, s, potion_avg(0))
    cop = 4 * (0.30 * 1 + 0.01 * 15) / 60
    return act * (1 + cop)


def best_cave_for(pick, unlocked, level, n, A, s, days):
    best, best_inc = 0, 0
    for c in range(unlocked + 1):
        inc = income(c, pick, level, n, A, s, days)
        if inc > best_inc:
            best, best_inc = c, inc
    return best, best_inc
