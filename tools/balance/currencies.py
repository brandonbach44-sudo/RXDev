"""Secondary currencies: Prisms, Gem Dust, Rebirth Tokens, Mutation Essence and Guardian Shards.

Cash is simulated in sim3.py / journey3.py. This file takes the same simulated journey
(cave, pickaxe, luck and hours for every run) and works out how much of each other
currency a typical player earns, then checks that every price lands at its target time.

Run:  python3 currencies.py          (tables)
      tests.py imports check() and fails on any miss.
"""
import io
import contextlib
import math

from sim3 import (progress_state, seconds_per_rock, tier_probs, gem_hardness, CAVE_MULT,
                  PLAY_H_PER_DAY)
from model2 import TIER_BASE
import journey3

TIERS = ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Exotic", "Divine", "Celestial"]
TIER_NUM = {t: i + 1 for i, t in enumerate(TIERS)}
PICK_NAMES = ["Wooden", "Stone", "Copper", "Iron", "Steel", "Cobalt", "Mythril", "Dragonbone",
              "Voidsteel", "Starforged"]

# ============================================================ PRISMS (earned only, never sold)
PRISM_SOURCES = {           # per-unit amounts; how often each happens is in prisms_on_day()
    "daily_quest": 25,      # 3 a day
    "weekly_quest": 150,    # 3 a week
    "request": 100,         # 3 requests a day; 1 in 3 pays Prisms (others pay cash or rolls)
    "streak_day6": 100,     # streak calendar day 6
    "streak_chest": 300,    # streak calendar day 7 (replaces the old Streak Token)
    "wheel_silver": 50,     # 12% slice, about 6 spins a day
    "wheel_gold": 150,      # 10% slice, about 4 spins a day
    "wheel_diamond": 400,   # 10% slice, 2 spins a day
    "wheel_celestial": 1000,  # 10% slice, 1 spin a day
    "pass_free_season": 3000,  # free battle pass track, per 8-week season
    "vault_like": 2,        # per like, capped at 40 a day
}
ACHIEVEMENT_TIERS = {"Easy": (90, 10), "Medium": (60, 25), "Hard": (35, 60), "Epic": (15, 150)}  # count, Prisms
ONE_TIME = {"mutation_first_finds": 22 * 50, "zones": 15 * 25, "miner_notes": 60 * 10}
# First find of each gem pays Prisms once, by tier (collection book). Common to Legendary first
# finds land in the first 60 days; Mythic and rarer ones over days 61 to 180.
FIRST_FIND_PRISMS = {"Common": 5, "Uncommon": 10, "Rare": 15, "Epic": 25, "Legendary": 40,
                     "Mythic": 75, "Exotic": 150, "Divine": 300, "Celestial": 600}
FIRST_FIND_EARLY = ("Common", "Uncommon", "Rare", "Epic", "Legendary")
FIRST_FIND_MAX_SHARE = 0.08  # all first finds stay under 8% of a player's first 180 days of Prisms


def first_find_totals():
    """(early, late) Prisms from first finds of all 98 gems."""
    from gems import GEMS
    early = sum(FIRST_FIND_PRISMS[g[1]] for g in GEMS if g[1] in FIRST_FIND_EARLY)
    late = sum(FIRST_FIND_PRISMS[g[1]] for g in GEMS if g[1] not in FIRST_FIND_EARLY)
    return early, late

PRISM_PRICES = {
    "Magnet charm": 1500,
    "Speed Potion (2 a day max)": 150,
    "XP Potion (2 a day max)": 200,
    "Extra Daily Request": 250,
    "Streak Shield (hold 2 max)": 1000,
    "Vault decoration": (300, 3000),
    "Cosmetic, common": 800,
    "Cosmetic, rare": 2500,
    "Cosmetic, epic": 6000,
    "Cosmetic, legendary (weekly rotation)": 15000,
    "Companion of the week (fixed, not a roll)": 5000,
}


def achievements_total():
    return sum(n * p for n, p in ACHIEVEMENT_TIERS.values())


def achievement_prisms(day):
    """Achievements are front-loaded: most easy ones fall in week 1."""
    tot = achievements_total()
    if day <= 3:
        return 0.15 * tot / 3
    if day <= 14:
        return 0.25 * tot / 11
    if day <= 60:
        return 0.35 * tot / 46
    if day <= 180:
        return 0.25 * tot / 120
    return 0.0


def prisms_on_day(day, hours=PLAY_H_PER_DAY, streak=True):
    """Prisms earned on calendar day `day` by a player who plays `hours` that day."""
    S = PRISM_SOURCES
    p = 3 * S["daily_quest"] + 3 * S["weekly_quest"] / 7 + S["request"]
    p += S["pass_free_season"] / 56
    p += 10 * S["vault_like"] if day >= 7 else 0
    p += achievement_prisms(day)
    p += sum(ONE_TIME.values()) / 60 if day <= 60 else 0
    ff_early, ff_late = first_find_totals()
    p += ff_early / 60 if day <= 60 else ff_late / 120 if day <= 180 else 0
    silver_spins = min(6, 3 + hours)           # hourly, banks 3
    gold_spins = min(4, 2 + hours / 4) if hours < 3 else 4
    if day >= 3:
        p += silver_spins * 0.12 * S["wheel_silver"]
    if day >= 7:
        p += gold_spins * 0.10 * S["wheel_gold"]
    if day >= 14:
        p += 2 * 0.10 * S["wheel_diamond"]
    if day >= 30:
        p += 1 * 0.10 * S["wheel_celestial"]
    if streak and day >= 6:
        p += (S["streak_day6"] + S["streak_chest"]) / 7
    return p


def prisms_cumulative(days, **kw):
    out, c = [], 0.0
    for d in range(1, days + 1):
        c += prisms_on_day(d, **kw)
        out.append(c)
    return out


def wheel_share(day):
    S = PRISM_SOURCES
    w = 6 * 0.12 * S["wheel_silver"] + 4 * 0.10 * S["wheel_gold"] + 2 * 0.10 * S["wheel_diamond"] \
        + 0.10 * S["wheel_celestial"]
    return w / prisms_on_day(day)


# ============================================================ GEM DUST
DUST_PER_GEM = {"Common": 1, "Uncommon": 3, "Rare": 10, "Epic": 40, "Legendary": 200, "Mythic": 1000,
                "Exotic": 8000, "Divine": 60000, "Celestial": 1_000_000}
FOOL_DUST = 3
FOOL_GROUND = 0.8          # most fakes go to the Grinder (keep a few for the set and recuts)
GRIND_COMMONS_FROM_RUN = 3  # the Grinder takes Commons by default from Rebirth 2 on
WHEEL_DUST = {"copper": 150, "silver_bag": 1500, "streak_day2": 500}
STEADY_TIERS = ("Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic")  # Exotic+ shatters are windfalls

ENCHANT_ROLL = [600, 4000, 6000, 10000]          # per slot; reroll costs the same; locking one slot doubles it
ENCHANT_LEVEL_MULT = {2: 1, 3: 2, 4: 4, 5: 8}     # cost to reach level N = mult x the slot's roll cost
AWAKEN_DUST = 50_000
SLOT_PICK = [3, 5, 8, 10]                         # Iron, Cobalt, Voidsteel, Awakened Starforged (index 10 = awakened)

POLISH_STEP = ["Cracked>Flawed", "Flawed>Standard", "Standard>Polished", "Polished>Radiant",
               "Radiant>Flawless", "Flawless>Prismatic", "Prismatic>Glitched"]
POLISH_SUCCESS = [0.90, 0.80, 0.60, 0.40, 0.20, 0.08, 0.02]
POLISH_STEP_MULT = [1, 1, 2, 3, 5, 8, 15]
POLISH_BASE = {"Common": 1, "Uncommon": 2, "Rare": 5, "Epic": 15, "Legendary": 60, "Mythic": 200,
               "Exotic": 600, "Divine": 2000, "Celestial": 8000}
# Design rule: a polished or infused gem keeps the sale value of the quality it was found at,
# so the Bench feeds the Variant Book, Vault and Signature Gem, never cash.


def polish_cost(tier, start, end):
    """Expected Dust to polish one gem from step index `start` up to `end` (failures keep the gem)."""
    return sum(POLISH_BASE[tier] * POLISH_STEP_MULT[i] / POLISH_SUCCESS[i] for i in range(start, end))


def dust_per_hour(e):
    """Steady Dust per active hour for journey run e (median player: no Exotic+ shatters)."""
    run = e["run"]
    s = progress_state(run)
    cave = max(0, e["cave"] - 1)
    rph = 3600 / seconds_per_rock(cave, e["pick"], journey3.PICK_LEVEL, s) * (1 + s["worker_share"])
    pr = tier_probs(cave, e["L"])
    ph = e["pick"] + 1 + s["hard_bonus"]
    per_break = pr.get("Fool", 0) * FOOL_DUST * FOOL_GROUND
    for t, p in pr.items():
        if t == "Fool":
            continue
        shatter = gem_hardness(cave, t) > ph
        if shatter and t in STEADY_TIERS:
            per_break += p * DUST_PER_GEM[t]
        elif t == "Common" and run >= GRIND_COMMONS_FROM_RUN:
            per_break += p * DUST_PER_GEM[t]
    wheel = 4 * 0.20 * WHEEL_DUST["copper"]
    return rph * per_break + wheel


def dust_per_day_extra(days):
    d = 0.0
    if days >= 3:
        d += 6 * 0.10 * WHEEL_DUST["silver_bag"]
    d += WHEEL_DUST["streak_day2"] / 7
    return d


def common_cash_share(e):
    """Share of cash income that Commons would have paid (what grinding them gives up)."""
    cave = max(0, e["cave"] - 1)
    pr = tier_probs(cave, e["L"])
    ev = sum(p * TIER_BASE[t] for t, p in pr.items() if t != "Fool")
    return pr.get("Common", 0) * TIER_BASE["Common"] / ev


# ============================================================ REBIRTH TOKENS
# Earned at each rebirth: the tier number of the best gem found that run (Common 1 to
# Celestial 9) plus 1 per cave opened. Ascension resets tokens and the token shop.
TOKEN_SHOP = [  # (upgrade, level costs, what the journey sim assumes, buy priority)
    ("Head Start", [10, 40], "start 3 pickaxe tiers below your best (L1), 2 below (L2)"),
    ("Early Automation", [15], "Auto-Swing and Auto-Collect from minute one"),
    ("Bedroll", [10, 15, 20, 25], "+1 offline hour per level"),
    ("Swift Climb", [8, 12, 16, 20, 24], "pickaxes below your best cost 2% less per level"),
    ("Bigger Drone Vault", [10, 15, 20], "+50% drone vault per level"),
    ("Pity Memory", [15, 25], "keep 25% / 50% of pity counters"),
    ("Gem Memory", [30], "keep one gem of your best tier"),
]
BUY_ORDER = ["Head Start", "Head Start", "Early Automation", "Bedroll", "Swift Climb",
             "Bedroll", "Pity Memory", "Swift Climb", "Bigger Drone Vault", "Bedroll",
             "Swift Climb", "Gem Memory", "Pity Memory", "Bedroll", "Bigger Drone Vault",
             "Swift Climb", "Swift Climb", "Bigger Drone Vault"]
SWIFT_CLIMB_PER_LEVEL = 0.02


def shop_total():
    return sum(sum(c) for _, c, _ in TOKEN_SHOP)


def best_tier_in_run(e):
    """Highest tier a median player finds in run e (chance of at least one >= 50%)."""
    s = progress_state(e["run"])
    cave = max(0, e["cave"] - 1)
    breaks = 3600 / seconds_per_rock(cave, e["pick"], journey3.PICK_LEVEL, s) * e["run_h"]
    pr = tier_probs(cave, e["L"])
    best = "Common"
    for t in TIERS:
        p = pr.get(t, 0)
        if p > 0 and 1 - (1 - p) ** breaks >= 0.5:
            best = t
    return best


def caves_opened(e):
    return e["cave"]


def token_timeline(log):
    """Tokens per rebirth and when each shop purchase happens, per Ascension."""
    rows, bank, bought, by_asc = [], 0, [], {}
    cur_A = 0
    levels = {name: 0 for name, _, _ in TOKEN_SHOP}
    for e in log:
        if e["A"] != cur_A:          # Ascension: tokens and shop reset
            by_asc[cur_A] = dict(levels)
            cur_A, bank = e["A"], 0
            levels = {name: 0 for name, _, _ in TOKEN_SHOP}
        earned = TIER_NUM[best_tier_in_run(e)] + caves_opened(e)
        bank += earned
        for name in BUY_ORDER:
            costs = dict((n, c) for n, c, _ in TOKEN_SHOP)[name]
            lv = levels[name]
            if lv < len(costs) and bank >= costs[lv]:
                bank -= costs[lv]
                levels[name] += 1
                bought.append((e["A"], e["n"] + 1, name, lv + 1))
            elif lv < len(costs):
                break                 # buy in order; save for the next item
        rows.append((e["A"], e["n"] + 1, best_tier_in_run(e), earned, bank))
    by_asc[cur_A] = dict(levels)
    return rows, bought, by_asc


# ============================================================ GUARDIAN SHARDS (one shared kind)
# Shards from every Guardian are the same currency; they also pay for Infuse, so there is
# no separate Mutation Essence. A relic is crafted at its Guardian's altar (in that cave)
# after defeating it at least once.
GUARDIANS_JOINED_PER_DAY = 2.0      # a 3-hour player, 1 wake per hour per busy cave
SHARDS_PER_FIGHT = 2.5              # 1 to 5 by damage share; a failed fight still gives 1
WHEEL_SHARDS = {"gold_jackpot": 10, "diamond": 10, "celestial": 30}
SHARDS_RELIC, SHARDS_TROPHY, SHARDS_TOTEM = 40, 10, 5
RELIC_CAVES = [1, 4, 5, 6, 7, 8, 9, 10, 11, 12]   # caves whose Guardian drops a relic (the Prism Pick is a secret)
TROPHY_CAVES = list(range(1, 13))
INFUSE_SHARDS = {"x2 to x3 mutations": 10, "x5 to x10 mutations": 30, "x25 to x50 mutations": 100}


def shards_on_day(day):
    s = GUARDIANS_JOINED_PER_DAY * SHARDS_PER_FIGHT
    if day >= 7:
        s += 4 * 0.05 * WHEEL_SHARDS["gold_jackpot"]
    if day >= 14:
        s += 2 * 0.12 * WHEEL_SHARDS["diamond"]
    if day >= 30:
        s += 0.12 * WHEEL_SHARDS["celestial"]
    return s


def cave_open_day(log):
    opened = {k: 0.0 for k in range(1, 6)}
    for e in log:
        for part in e["opened"].split(", "):
            if part.startswith("cave "):
                k = int(part.split()[1])
                opened.setdefault(k, e["days"] - e["run_h"] / PLAY_H_PER_DAY)
    return opened


def shard_timeline(log, days=170):
    """Relics first (as each Guardian becomes reachable), then trophies; the rest goes to Infuse."""
    opened = cave_open_day(log)
    queue = [("relic", c, SHARDS_RELIC) for c in RELIC_CAVES] + [("trophy", c, SHARDS_TROPHY) for c in TROPHY_CAVES]
    queue.sort(key=lambda q: (q[0] != "relic", opened[q[1]]))
    bank, done, infuse_spend = 0.0, [], 0.0
    for d in range(1, days + 1):
        bank += shards_on_day(d)
        while queue and opened[queue[0][1]] + 1 <= d and bank >= queue[0][2]:
            kind, cave, cost = queue.pop(0)
            bank -= cost
            done.append((kind, cave, d))
        if not queue:
            infuse_spend += bank
            bank = 0
    return done, infuse_spend


# ============================================================ VARIANT BOOK ROWS
# A row is one gem found in all 8 qualities. Each row pays Prisms once and gets a gold frame
# in the book and the Vault; row milestones give titles and a little Quality Luck.
ROW_PRISMS = {"Common": 50, "Uncommon": 75, "Rare": 100, "Epic": 200, "Legendary": 400, "Mythic": 800,
              "Exotic": 1500, "Divine": 3000, "Celestial": 5000}
ROW_MILESTONES = [(25, "+1% Quality Luck"), (100, "+1% Quality Luck, title Gem Polisher"),
                  (250, "+1% Quality Luck"), (500, "+1% Quality Luck, title Master Cutter"),
                  (784, "+1% Quality Luck, Glitched pickaxe skin, title Flawless")]


def variant_row_cost(tier):
    """Dust to take one gem from Standard to Glitched, recording every quality on the way
    (Cracked and Flawed copies turn up naturally)."""
    return polish_cost(tier, 2, 7)


def variant_rows(log):
    """Rows finished over time: Dust left after the enchant plan buys the cheapest rows among
    gems from caves the player has opened. Returns [(day, rows, prisms_from_rows)]."""
    from gems import GEMS
    tl = dust_timeline(log)
    plan_done = [(11, enchant_plan_cost(0)), (59, enchant_plan_cost(1)), (126, enchant_plan_cost(2)),
                 (155, AWAKEN_DUST), (277, enchant_plan_cost(3))]
    out = []
    for total_h, day, cum, e in tl:
        left = max(0.0, cum - sum(c for t_done, c in plan_done if t_done <= total_h))
        costs = sorted((variant_row_cost(t), t) for n, t, c in GEMS if c <= max(1, e["cave"]))
        rows, prisms = 0, 0
        for cost, t in costs:
            if left < cost:
                break
            left -= cost
            rows += 1
            prisms += ROW_PRISMS[t]
        out.append((day, rows, prisms))
    return out


# ============================================================ RUN
def swift_climb_effect():
    """Hours to Cave 12 and Ascension 1 with and without Swift Climb (not in the coin model).
    Swift Climb levels follow the token purchases above: Ascension 0 from about Rebirth 8,
    later Ascensions 1 level from rebirth 3 and 2 from rebirth 7."""
    src = open(journey3.__file__).read()
    src = src.replace("            while pick < best_pick:",
                      "            sw = TOK(n, A)\n            while pick < best_pick:")
    src = src.replace('climb_h += prices[("pick", pick + 1)] / (inc * MEDIAN * SPEND_SHARE)',
                      'climb_h += prices[("pick", pick + 1)] * (1 - SW * sw) / (inc * MEDIAN * SPEND_SHARE)')

    def tok(n, A):
        if A == 0:
            return max(0, min(5, (n - 6) // 3 + 1)) if n >= 6 else 0
        return (1 if n >= 3 else 0) + (1 if n >= 7 else 0)
    g = {"__name__": "journey_swift", "TOK": tok, "SW": SWIFT_CLIMB_PER_LEVEL}
    exec(compile(src, journey3.__file__, "exec"), g)
    out = []
    for sim in (journey3.simulate, g["simulate"]):
        with contextlib.redirect_stdout(io.StringIO()):
            _, lg = sim(verbose=False)
        out.append((next(e["total"] for e in lg if "cave 12" in e["opened"]),
                    next(e["total"] for e in lg if e["A"] == 1), lg[-1]["total"]))
    return out


def journey():
    with contextlib.redirect_stdout(io.StringIO()):
        _, log = journey3.simulate(verbose=False)
    return log


def dust_timeline(log):
    """Cumulative steady Dust by total hours; returns list of (total_h, day, cum_dust, run)."""
    out, cum = [], 0.0
    for e in log:
        cum += dust_per_hour(e) * e["run_h"] + dust_per_day_extra(e["days"]) * e["run_h"] / PLAY_H_PER_DAY
        out.append((e["total"], e["days"], cum, e))
    return out


def hours_to_dust(timeline, amount):
    for t, d, c, e in timeline:
        if c >= amount:
            return t, d
    return math.inf, math.inf


def run1_minutes_to_dust(amount):
    """Minute of play in run 1 when steady Dust first reaches `amount` (Fool's gems and the Copper wheel)."""
    stops = sorted((m, k, i) for k, i, m in journey3.RUN1_TARGETS)
    s = progress_state(1)
    cave, pick, last, cum = 0, 0, 0.0, 0.0
    for m, k, i in stops + [(10_000, "end", 0)]:
        rph = 3600 / seconds_per_rock(cave, pick, 0, s)
        pr = tier_probs(cave, 1.1)
        rate = (rph * pr.get("Fool", 0) * FOOL_DUST * FOOL_GROUND + 4 * 0.20 * WHEEL_DUST["copper"]) / 60
        if cum + rate * (m - last) >= amount:
            return last + (amount - cum) / rate
        cum += rate * (m - last)
        last = m
        if k == "cave":
            cave = i
        elif k == "pick":
            pick = i
    return math.inf


def enchant_plan_cost(slot, rerolls=2):
    roll = ENCHANT_ROLL[slot]
    return roll * (1 + rerolls) + roll * sum(ENCHANT_LEVEL_MULT.values())


def first_pick_time(log, pick):
    for e in log:
        if e["pick"] >= pick:
            return e["total"] - e["run_h"]
    return math.inf


def check(verbose=False):
    """Return a list of failures. Targets are written next to each check."""
    fails = []
    log = journey()

    # Prisms
    cum3 = prisms_cumulative(180)
    cum1 = prisms_cumulative(180, hours=1.0)
    day_magnet = next(d for d, c in enumerate(cum3, 1) if c >= PRISM_PRICES["Magnet charm"])
    if day_magnet > 3:
        fails.append(f"Magnet charm on day {day_magnet}, target day 3 or sooner")
    late = prisms_on_day(60)
    days_leg = PRISM_PRICES["Cosmetic, legendary (weekly rotation)"] / late
    if not 14 <= days_leg <= 35:
        fails.append(f"legendary cosmetic takes {days_leg:.0f} days of late earnings, target 14 to 35")
    if not 1 <= PRISM_PRICES["Streak Shield (hold 2 max)"] / late <= 3:
        fails.append("Streak Shield should cost 1 to 3 days of Prisms")
    if wheel_share(60) > 0.5:
        fails.append(f"wheels give {wheel_share(60):.0%} of Prisms, target under 50%")
    if cum1[29] < 0.6 * cum3[29]:
        fails.append("a 1-hour player gets under 60% of a 3-hour player's Prisms by day 30")
    ff_share = sum(first_find_totals()) / cum3[179]
    if ff_share > FIRST_FIND_MAX_SHARE:
        fails.append(f"first finds pay {ff_share:.1%} of 180-day Prisms, target under {FIRST_FIND_MAX_SHARE:.0%}")

    # Dust
    tl = dust_timeline(log)
    for e in log:
        if e["run"] >= GRIND_COMMONS_FROM_RUN and common_cash_share(e) > 0.03:
            fails.append(f"run {e['run']}: grinding Commons gives up {common_cash_share(e):.1%} of cash, target under 3%")
    t_first = run1_minutes_to_dust(ENCHANT_ROLL[0])
    iron_min = dict(((k, i), m) for k, i, m in journey3.RUN1_TARGETS)[("pick", 3)]
    if t_first - iron_min > 45:
        fails.append(f"first enchant {t_first - iron_min:.0f} min after Iron, target under 45 minutes")
    targets = [  # slot, plan done by (hours played)
        (0, 20.0),     # slot 1 levelled to V with 2 rerolls by about Rebirth 8 (not before 8 h)
        (1, 60.0),     # slot 2 done by about Cave 11
        (2, 135.0),    # slot 3 done within about 30 h of Ascension 1
    ]
    spent = 0.0
    plan_rows = []
    for slot, by in targets:
        spent += enchant_plan_cost(slot)
        t, d = hours_to_dust(tl, spent)
        plan_rows.append((slot + 1, enchant_plan_cost(slot), t, d, by))
        if t > by:
            fails.append(f"enchant slot {slot + 1} plan done at {t:.0f} h, target {by:.0f} h")
        if t < 0.4 * by and by > 20 or t < 8:
            fails.append(f"enchant slot {slot + 1} plan done at {t:.0f} h, too easy (target {by:.0f} h)")
    spent += AWAKEN_DUST
    t_aw, _ = hours_to_dust(tl, spent)
    asc1 = next(e["total"] for e in log if e["A"] == 1)
    if not asc1 <= t_aw <= asc1 + 60:
        fails.append(f"Awakening dust ready at {t_aw:.0f} h, Ascension 1 at {asc1:.0f} h")
    spent += enchant_plan_cost(3)
    t4, _ = hours_to_dust(tl, spent)
    asc5 = next(e["total"] for e in log if e["A"] == 5)
    if t4 > asc5:
        fails.append(f"slot 4 plan done at {t4:.0f} h, after Ascension 5 ({asc5:.0f} h)")

    late_day = dust_per_hour(log[40]) * PLAY_H_PER_DAY + dust_per_day_extra(60)
    leg_days = polish_cost("Legendary", 2, 6) / late_day
    if not 1 <= leg_days <= 4:
        fails.append(f"polishing a Legendary to Prismatic takes {leg_days:.1f} days of dust, target 1 to 4")

    # Rebirth tokens
    rows, bought, by_asc = token_timeline(log)
    hs = [(A, n) for A, n, name, lv in bought if name == "Head Start"]
    if not hs or hs[0] != (0, 1):
        fails.append("Head Start level 1 is not affordable right after Rebirth 1")
    if len(hs) < 2 or hs[1][1] > 5:
        fails.append("Head Start level 2 is not affordable by Rebirth 5 (the journey sim assumes it)")
    a0 = sum(by_asc[0].values())
    total_levels = sum(len(c) for _, c, _ in TOKEN_SHOP)
    if a0 < 0.8 * total_levels:
        fails.append(f"only {a0}/{total_levels} token upgrades by Ascension 1, target 80%")
    if 1 in by_asc:
        a1 = sum(by_asc[1].values())
        if not 0.4 * total_levels <= a1 <= 0.85 * total_levels:
            fails.append(f"{a1}/{total_levels} upgrades in a 10-rebirth Ascension, target 40% to 85% (a real choice)")

    base, swift = swift_climb_effect()
    for name, a, b in zip(("Cave 12", "Ascension 1", "Ascension 10"), base, swift):
        if (a - b) / a > 0.02:
            fails.append(f"Swift Climb makes {name} {100 * (a - b) / a:.1f}% faster, target under 2% (it is not in the coin model)")

    # Guardian Shards
    done, infuse = shard_timeline(log)
    relics = [d for k, c, d in done if k == "relic"]
    trophies = [d for k, c, d in done if k == "trophy"]
    asc5_day = next(e["days"] for e in log if e["A"] == 5)
    if not relics or relics[0] > 10:
        fails.append(f"first relic on day {relics[0] if relics else 'never'}, target day 10 or sooner")
    if len(relics) < len(RELIC_CAVES) or relics[-1] > asc5_day:
        fails.append(f"all relics by day {relics[-1] if len(relics) == len(RELIC_CAVES) else 'never'}, target Ascension 5 (day {asc5_day:.0f})")
    if len(trophies) < len(TROPHY_CAVES):
        fails.append("not every trophy is affordable by day 170")
    if shards_on_day(120) < INFUSE_SHARDS["x2 to x3 mutations"]:
        fails.append("late shards should pay for at least one small Infuse a day")

    # Variant Book rows: the first row within the first week, about 25 rows by day 60
    vr = variant_rows(log)
    first_row_day = next((d for d, r, p in vr if r >= 1), None)
    if first_row_day is None or first_row_day > 7:
        fails.append(f"first Variant Book row on day {first_row_day}, target within the first week")
    r60 = max(r for d, r, p in vr if d <= 60)
    if not 15 <= r60 <= 60:
        fails.append(f"{r60} Variant Book rows by day 60, target 15 to 60 (first milestone is 25)")

    if verbose:
        report(log, cum3, cum1, tl, plan_rows, t_aw, asc1, t4, rows, bought, by_asc)
    return fails


def report(log, cum3, cum1, tl, plan_rows, t_aw, asc1, t4, rows, bought, by_asc):
    print("PRISMS per day (3 h player): day 1 %.0f, day 7 %.0f, day 14 %.0f, day 30 %.0f, day 60 %.0f"
          % tuple(prisms_on_day(d) for d in (1, 7, 14, 30, 60)))
    print("  1 h player day 30: %.0f a day" % prisms_on_day(30, hours=1.0))
    print("  cumulative 3 h: day 7 %.0f, day 30 %.0f, day 90 %.0f, day 180 %.0f" % (cum3[6], cum3[29], cum3[89], cum3[179]))
    print("  cumulative 1 h: day 7 %.0f, day 30 %.0f, day 90 %.0f" % (cum1[6], cum1[29], cum1[89]))
    print("  wheels share at day 60: %.0f%%; achievements total %d" % (100 * wheel_share(60), achievements_total()))
    print("\nDUST per active hour by stage (steady, no Exotic+ shatters):")
    for e in log[:24:3] + log[25::10]:
        print("  run %3d A%d cave %2d %-10s %7.0f dust/h   commons=%.1f%% of cash" %
              (e["run"], e["A"], e["cave"], PICK_NAMES[e["pick"]], dust_per_hour(e), 100 * common_cash_share(e)))
    for slot, cost, t, d, by in plan_rows:
        print(f"  enchant slot {slot}: plan {cost:,} dust, done at {t:.0f} h (day {d:.0f}), target {by:.0f} h")
    print(f"  Awakening ({AWAKEN_DUST:,}) ready at {t_aw:.0f} h; Ascension 1 at {asc1:.0f} h; slot 4 done at {t4:.0f} h")
    print(f"  first enchant (slot 1 roll) at minute {run1_minutes_to_dust(ENCHANT_ROLL[0]):.0f} of run 1 (Iron at 65)")
    late_day = dust_per_hour(log[40]) * PLAY_H_PER_DAY + dust_per_day_extra(60)
    print(f"  late-game dust per 3 h day: {late_day:,.0f}")
    print("  Polish Standard to Prismatic, expected dust: " +
          ", ".join(f"{t} {polish_cost(t, 2, 6):,.0f}" for t in TIERS))
    print("\nREBIRTH TOKENS (Ascension 0):")
    for A, n, best, earned, bank in rows[:25:4]:
        print(f"  rebirth {n:2d}: best {best:9s} +{earned} tokens")
    print("  purchases: " + ", ".join(f"R{n} {name} {lv}" for A, n, name, lv in bought if A == 0))
    print("  shop levels bought by Ascension: " + ", ".join(f"A{a}: {sum(v.values())}" for a, v in by_asc.items()))
    print(f"  shop total {shop_total()} tokens")
    base, swift = swift_climb_effect()
    print("  Swift Climb effect: " + ", ".join(f"{n} {a:.1f} h -> {b:.1f} h" for n, a, b in zip(("Cave 12", "Asc 1", "Asc 10"), base, swift)))
    print("\nSHARDS per day: day 1 %.1f, day 7 %.1f, day 14 %.1f, day 30+ %.1f" % tuple(shards_on_day(d) for d in (1, 7, 14, 30)))
    done, infuse = shard_timeline(log)
    print("  relics on days: " + ", ".join(f"cave {c} d{d}" for k, c, d in done if k == "relic"))
    print("  trophies done by day %d; shards left for Infuse by day 170: %.0f" % (max(d for k, c, d in done if k == "trophy"), infuse))
    vr = variant_rows(log)
    print("\nVARIANT BOOK rows finished: " + ", ".join(f"day {d:.0f} {r} rows ({p:,} Prisms)" for d, r, p in vr[:30:4] + vr[30::20]))
    print("  Variant Book row Dust (Standard to Glitched): " + ", ".join(f"{t} {variant_row_cost(t):,.0f}" for t in TIERS))


if __name__ == "__main__":
    f = check(verbose=True)
    print("\n" + ("ALL CURRENCY CHECKS PASSED" if not f else "FAILURES:\n - " + "\n - ".join(f)))
