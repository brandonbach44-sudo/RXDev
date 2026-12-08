"""All caves and exploration (milestone 8).

The design (docs/gdd/04-mining-gameplay.md and 08-caves.md) names these systems but leaves most
of their numbers open; they are set here and checked by check() (run from tests.py):

- Places worth choosing: veins, glimmers and hidden pockets, plus sparkle rocks, must fit inside
  the spot bonus the economy already assumes (sim3.active_income, spot = 1.05).
- Each cave's special node and the Mimics stay a small extra on top of plain mining.
- Cave mechanics (heat, cold, tides, ...) set their timers here; heat and cold slow players a
  little, mushrooms help a little.
- Drone vaults: a vault caps what a drone earns while its owner is away. sim3.offline_parts uses
  drone_offline_rolls() so the cap is part of every price.

The game copies these into src/shared/Config/Exploration.luau and Journal.luau.
"""
import sim3

# ---------------------------------------------------------------- places worth choosing
ROCKS_PER_LAYER = 40
SPAWN_POINTS_PER_LAYER = 90     # placeholder maps: about 90 wall and floor points per layer
SPARKLE_ONE_IN = 20             # x2 Gem Luck (existing)
SPARKLE_LUCK = 2.0

VEINS_PER_LAYER = 1
VEIN_POINTS = (5, 8)            # spawn points along the glowing crack
VEIN_RADIUS = 14                # studs: a vein is a wall point and its nearest wall points within this
VEIN_LUCK = 1.25
VEIN_MOVE_MINUTES = 20          # a vein closes and a new one opens elsewhere in the layer

GLIMMER_MINUTES = 15            # one of your nodes glimmers about every 15 minutes you mine (4 an hour)
GLIMMER_SECONDS = 10            # break it before it fades
GLIMMER_LUCK = 3.0
GLIMMER_CAUGHT = 0.7            # share of glimmers a hand miner breaks in time
ROCK_READER = 0.10              # perk: glimmers 10% more common per rank (3 ranks)

POCKETS_PER_LAYER = 1           # the design allows 1 or 2; placeholder maps have one
POCKET_NODES = 10
POCKET_LUCK = 1.5
POCKET_REFILL_MINUTES = 60
POCKET_WALL_HITS = 15           # the wall has 15 rocks' worth of health for its layer

BREAKS_PER_HOUR = 1600          # a hand miner (milestone 5 pacing)

# ---------------------------------------------------------------- Mimics and Ping
MIMIC_ONE_IN = 500
MIMIC_SECONDS = 15              # to catch it
MIMIC_HOP_SECONDS = 1.5         # it runs to a new spot this often...
MIMIC_HOP_SLOW = 0.5            # ...plus this much longer after each hit
MIMIC_HOP_STUDS = 10            # how far one hop goes at most
MIMIC_MIN_TIER = "Epic"         # or the cave's top tier if lower
GOLDEN_MIMIC_ONE_IN = 20        # of Mimics on deep layers
GOLDEN_MIMIC_LAYER = 4          # layers 4 and 5
GOLDEN_MIN_TIER = "Legendary"
MIMIC_SHARDS = 1                # per catch (2 for a Golden Mimic)
MIMIC_SHARDS_GOLDEN = 2
MIMIC_COMPANION_SHARDS = 25
MIMIC_CAUGHT = 0.8              # share a hand miner catches

PING_COOLDOWN = 30
PING_RANGE = 60
PING_SECONDS = 10
PING_MASTER = (5, 20)           # per rank: -5 s cooldown, +20 studs (3 ranks: 15 s, 120 studs)

# ---------------------------------------------------------------- special nodes (one per cave)
# 1 in N rocks in that cave. Geodes (Cave 3) are in companions.py.
SPECIAL = {
    "shiny": dict(cave=1, one_in=50, min_tier="Uncommon"),
    "mossy": dict(cave=2, one_in=40, xp=2.0),
    "lava": dict(cave=4, one_in=40, value=2.0, heat=0.10),
    "frozen": dict(cave=5, one_in=50, thaw_hits=3, tier_steps=1, step_chance=0.3),
    "clam": dict(cave=6, one_in=80, pearl_chance=0.05),
    "treasureChest": dict(cave=7, one_in=250, rolls=5),
    "spore": dict(cave=8, one_in=80, burst=4, burst_health=0.25),
    "goldPile": dict(cave=9, one_in=40, cash=1.0),
    "rift": dict(cave=10, one_in=40, reroll_common=True),
    "meteor": dict(cave=11, one_in=100, tier_steps=2, step_chance=0.1),
    "heart": dict(cave=12, one_in=500, rolls=10, health=4),
}
TREASURE_NOSE = 0.15            # perk: chests and secret nodes 15% more common (treasureChest, clam, goldPile)
GEOLOGIST = 0.10                # perk: geodes and special nodes 10% more common

# ---------------------------------------------------------------- cave mechanics
HEAT = dict(fill_seconds=90, slow=0.30, cool_seconds=2, hazard_ward=0.20)   # Cave 4
COLD = dict(fill_seconds=120, slow=0.30, warm_seconds=2)                    # Cave 5
TIDE_SECONDS = 120              # Cave 6: high and low tide swap every 2 minutes; veins open at low tide
HAUNTED = dict(every_minutes=10, seconds=60)                                # Cave 7
MINECART_SECONDS = 4            # a ride between two stations
MUSHROOM = dict(luck=0.10, seconds=60, max_stacks=5, regrow_seconds=45)     # Cave 8
WAKE = dict(per_hit=0.0015, decay_per_second=0.004, roar_cooldown=300)      # Cave 9 (server-wide meter)
GRAVITY = dict(gravity=0.35)    # Cave 10: gravity-flip rooms (placeholder: low gravity)
GLITCHED_CAVE10 = 3             # Glitched three times as likely in the Void Rift
METEOR_DROP = dict(every_minutes=10, nodes=5, stay_seconds=120)              # Cave 11: extra plain rocks
HEARTBEAT = dict(beat_seconds=1.2, window=0.18, late=0.25, damage=2.0)       # Cave 12
CAVE12_ROCKS = 20               # "few huge nodes": half the rocks, drawn twice as big
DUCK_HUNTER_DUCKS = 12

# ---------------------------------------------------------------- Explorer's Journal
ZONES_PER_CAVE = 15             # 3 per layer
HIDDEN_PER_CAVE = 2             # one on layer 1, one deeper (Cave 1 has its two from the design)
NOTES_PER_CAVE = 5
EGGS_PER_CAVE = 1
CHALLENGE_SECONDS = 90          # time limit for each placeholder challenge
ZONE_PRISMS = 25                # numbers tab: one-time finds
NOTE_PRISMS = 10
HIDDEN_ROLLS = 3                # a hidden area's chest: 3 bonus rolls on the cave's table
HIDDEN_LUCK = 1.25
FULL_CAVE_LUCK = 0.01           # +1% Gem Luck per fully discovered cave


def discoveries_per_cave():
    return ZONES_PER_CAVE + HIDDEN_PER_CAVE + NOTES_PER_CAVE + 1 + EGGS_PER_CAVE + 1


# ---------------------------------------------------------------- drones
# (name, unlock cave, seconds per roll, vault size, luck) as in src/shared/Config/Drones.luau
DRONES = [
    ("Rusty", 3, 10, 100, 0.5),
    ("Drill", 5, 8, 300, 0.75),
    ("Crystal", 7, 6, 1_000, 1.0),
    ("Dragon", 9, 5, 3_000, 1.25),
    ("Void", 11, 4, 10_000, 1.5),
]
OFFLINE_EFFICIENCY = 0.5
BIGGER_VAULT = 0.5              # token upgrade: +50% vault a level, 3 levels


def best_drone(cave):
    """The best drone a player owns once `cave` (0-based) is their best cave."""
    best = None
    for d in DRONES:
        if d[1] <= cave + 1:
            best = d
    return best


def vault_levels(run):
    """Bigger Drone Vault levels a typical player has bought (token shop, from about run 10)."""
    return max(0, min(3, (run - 5) // 5))


def drone_offline_rolls(cave, hours, run):
    """Rolls one drone makes while its owner is away `hours` (already capped at the offline cap),
    stopping when the vault is full. The economy model's drones roll 360 an hour at half luck."""
    d = best_drone(cave)
    if d is None:
        return 0.0
    vault = d[3] * (1 + BIGGER_VAULT * vault_levels(run))
    return min(360 * OFFLINE_EFFICIENCY * hours, vault)


def drone_fill_hours(d, levels=0):
    """Hours away until a drone's vault is full, at its own roll speed offline."""
    rate = 3600 / d[2] * OFFLINE_EFFICIENCY
    return d[3] * (1 + BIGGER_VAULT * levels) / rate


# ---------------------------------------------------------------- checks
STAGES = [  # run, cave (0-based), pickaxe index, rebirths, Ascensions: as in tests.py
    (1, 0, 0, 0, 0), (1, 2, 2, 0, 0), (1, 3, 3, 0, 0), (5, 5, 6, 4, 0),
    (10, 8, 8, 9, 0), (20, 9, 8, 9, 1), (30, 11, 9, 5, 1),
]
TIER_LADDER = ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Exotic", "Divine", "Celestial"]


def _state(run, cave, pick, n, A):
    s = sim3.progress_state(run)
    L = sim3.gem_luck(pick, n, A, s, 0)
    ph = pick + 1 + s["hard_bonus"]
    return s, L, ph


def _ev(cave, L, s, ph):
    return sim3.ev_break(cave, L, s["Q"], s["Z"], s["mut"], ph)


def spot_share(cave, L, s, ph):
    """Extra cash per break from sparkle rocks, veins, glimmers and pockets, as a share of a
    plain break."""
    plain = _ev(cave, L, s, ph)
    def extra(mult):
        return _ev(cave, L * mult, s, ph) / plain - 1
    vein_nodes = ROCKS_PER_LAYER * sum(VEIN_POINTS) / 2 / SPAWN_POINTS_PER_LAYER
    shares = {
        "sparkle": extra(SPARKLE_LUCK) / SPARKLE_ONE_IN,
        "vein": extra(VEIN_LUCK) * VEINS_PER_LAYER * vein_nodes / ROCKS_PER_LAYER,
        "glimmer": extra(GLIMMER_LUCK) * (60 / GLIMMER_MINUTES) * (1 + 3 * ROCK_READER) * GLIMMER_CAUGHT / BREAKS_PER_HOUR,
        "pocket": extra(POCKET_LUCK) * POCKETS_PER_LAYER * POCKET_NODES * 60 / POCKET_REFILL_MINUTES / BREAKS_PER_HOUR,
    }
    return shares


def assumed_spot_share(cave, L, s, ph):
    """What sim3's spot = 1.05 already pays for, as a share of a plain break."""
    return _ev(cave, L * 1.05, s, ph) / _ev(cave, L, s, ph) - 1


def _min_tier_ev(cave, L, s, ph, min_tier):
    """A roll that is at least `min_tier` (or the cave's top tier): the tier ladder above it,
    renormalised."""
    probs = sim3.tier_probs(cave, L)
    top = max((t for t in probs if t in TIER_LADDER), key=TIER_LADDER.index)
    floor = min(TIER_LADDER.index(min_tier), TIER_LADDER.index(top))
    keep = {t: p for t, p in probs.items() if t in TIER_LADDER and TIER_LADDER.index(t) >= floor}
    total = sum(keep.values())
    plain = _ev(cave, L, s, ph)
    # Value of each tier alone: ev_break restricted by weighting.
    value = 0.0
    for t, p in keep.items():
        value += p / total * _tier_value(cave, L, s, ph, t)
    return value / plain


def _tier_value(cave, L, s, ph, tier):
    """Expected cash of one gem of `tier` in `cave` (size, quality, mutation, prized and
    shattering as ev_break)."""
    probs = sim3.tier_probs(cave, L)
    p = probs.get(tier, 0)
    if p <= 0:
        return 0.0
    # ev_break is linear in the tier probabilities: isolate one tier by differencing.
    base = sim3.ev_break(cave, L, s["Q"], s["Z"], s["mut"], ph)
    saved = sim3.tier_probs
    sim3.tier_probs = lambda c, l, top_cap=None: {k: (1.0 if k == tier else 0.0) for k in probs}
    try:
        v = sim3.ev_break(cave, L, s["Q"], s["Z"], s["mut"], ph)
    finally:
        sim3.tier_probs = saved
    return v


def _step_ev(cave, L, s, ph, steps, chance):
    """Expected value ratio when the rolled tier may step up `steps` times (each at `chance`),
    never past the cave's top tier."""
    probs = sim3.tier_probs(cave, L)
    tiers = [t for t in TIER_LADDER if t in probs]
    plain = _ev(cave, L, s, ph)
    total = 0.0
    for t, p in probs.items():
        if t not in tiers:
            total += p * 10  # Fool's
            continue
        i = tiers.index(t)
        # number of successful steps: each attempt only if the previous succeeded
        dist = {}
        reach = 1.0
        for k in range(steps + 1):
            stop = reach * (1 - chance) if k < steps else reach
            j = min(i + k, len(tiers) - 1)
            dist[j] = dist.get(j, 0) + stop
            reach *= chance
        for j, q in dist.items():
            total += p * q * _tier_value(cave, L, s, ph, tiers[j])
    return total / plain


def special_share(name, L, s, ph):
    """Extra cash per break in its cave from one special node kind, as a share of a plain break."""
    sp = SPECIAL[name]
    cave = sp["cave"] - 1
    plain = _ev(cave, L, s, ph)
    if "rolls" in sp:
        ratio = sp["rolls"]
    elif "value" in sp:
        ratio = sp["value"]
    elif "cash" in sp:
        ratio = 1 + sp["cash"]
    elif "min_tier" in sp:
        ratio = _min_tier_ev(cave, L, s, ph, sp["min_tier"])
    elif "tier_steps" in sp:
        ratio = _step_ev(cave, L, s, ph, sp["tier_steps"], sp["step_chance"])
    elif "pearl_chance" in sp:
        # The cave's pearl (Abyss Pearl: a Prized Epic, worth 5 Epics) replaces the find.
        pearl = _tier_value(cave, L, s, ph, "Epic") / sim3._prized_mult().get((cave, "Epic"), 1.0) * 5
        ratio = 1 - sp["pearl_chance"] + sp["pearl_chance"] * pearl / plain
    elif "burst" in sp:
        # Four small nodes at a quarter health each: four breaks for the time of one.
        ratio = 1 + sp["burst"] * (1 - sp["burst_health"])
    elif "reroll_common" in sp:
        pc = sim3.tier_probs(cave, L)["Common"]
        common_value = _tier_value(cave, L, s, ph, "Common")
        ratio = 1 + pc * (plain - common_value) / plain
    else:  # mossy: XP only
        ratio = 1
    return (ratio - 1) / sp["one_in"]


def mimic_share(cave, layer, L, s, ph):
    plain = _ev(cave, L, s, ph)
    mimic = _min_tier_ev(cave, L, s, ph, MIMIC_MIN_TIER)
    if layer >= GOLDEN_MIMIC_LAYER:
        golden = _min_tier_ev(cave, L, s, ph, GOLDEN_MIN_TIER)
        mimic = (1 - 1 / GOLDEN_MIMIC_ONE_IN) * mimic + golden / GOLDEN_MIMIC_ONE_IN
    return (MIMIC_CAUGHT * mimic - 1) / MIMIC_ONE_IN


def mushroom_gain(run, cave, pick, n, A):
    """Income gain in the Fungal Hollow for a player who keeps an average of 3 stacks."""
    s = sim3.progress_state(run)
    a = sim3.active_income(cave, pick, 5, n, A, s, 0.2)
    s["social_luck"] = s.get("social_luck", 0) + 3 * MUSHROOM["luck"]
    b = sim3.active_income(cave, pick, 5, n, A, s, 0.2)
    return b / a - 1


def check():
    fails = []
    for run, cave, pick, n, A in STAGES:
        s, L, ph = _state(run, cave, pick, n, A)
        spots = spot_share(cave, L, s, ph)
        paid = assumed_spot_share(cave, L, s, ph)
        # Sparkle rocks were priced in milestone 2; the new spots stay under 2% of a break, so
        # derived prices move under 2% and the config prices stand.
        new = spots["vein"] + spots["glimmer"] + spots["pocket"]
        if new > 0.02:
            fails.append(f"run {run} cave {cave+1}: veins, glimmers and pockets add {new:.2%}")
        # Mimics (1 in 500, Epic or better: design numbers) are a jackpot, not income.
        for layer in (1, 5):
            m = mimic_share(cave, layer, L, s, ph)
            if m > 0.07:
                fails.append(f"run {run} cave {cave+1} layer {layer}: Mimics add {m:.2%}")
    # Special nodes: each adds under 4% in its own cave, at the luck of a player who just opened it
    # and of a late player there.
    for name, sp in SPECIAL.items():
        cave = sp["cave"] - 1
        for run, pick, n, A in [(1 + cave // 3, min(9, sim3.REC_PICK[cave]), min(9, cave), 0), (30, 9, 5, 1)]:
            s, L, ph = _state(run, cave, pick, n, A)
            share = special_share(name, L, s, ph)
            if share > 0.04 or share < 0:
                fails.append(f"{name} adds {share:.2%} in cave {cave+1} (run {run})")
    # Heat and cold: a player who cools off now and then loses under 10%.
    for mech in (HEAT, COLD):
        avg_slow = mech["slow"] * 0.3  # a third of the time slowed, on average
        if avg_slow > 0.10:
            fails.append(f"heat/cold cost {avg_slow:.0%}")
    if mushroom_gain(10, 7, 7, 9, 0) > 0.20:
        fails.append("mushrooms add over 20% in the Fungal Hollow")
    # Ping Master at 3 ranks: 15 s and 120 studs (Skill Tree tab).
    if PING_COOLDOWN - 3 * PING_MASTER[0] != 15 or PING_RANGE + 3 * PING_MASTER[1] != 120:
        fails.append("Ping Master max differs from the Skill Tree tab")
    # Drone vaults: each drone's vault lasts at least 30 minutes away and at most a day; later
    # drones last longer, so offline income grows with the vault.
    hours = [drone_fill_hours(d) for d in DRONES]
    if any(h < 0.5 or h > 24 for h in hours):
        fails.append(f"drone vault hours out of range: {hours}")
    if any(b < a for a, b in zip(hours, hours[1:])):
        fails.append("a later drone's vault fills faster")
    # Offline earnings stay near the share the design gives them (25-30% late); the vault cap
    # never raises it.
    for run, cave, pick, n, A in STAGES[3:]:
        s = sim3.progress_state(run)
        act = sim3.active_income(cave, pick, 5, n, A, s, sim3.potion_avg(30))
        om, od = sim3.offline_parts(cave, pick, 5, n, A, s, 30, act)
        share = (om + od) / (act + om + od)
        if share > 0.34:
            fails.append(f"offline is {share:.0%} of income in run {run}")
    if discoveries_per_cave() != 25:
        fails.append(f"{discoveries_per_cave()} discoveries per cave")
    return fails


def report():
    print("Spot shares (extra cash per break) vs the 1.05 the economy assumes:")
    for run, cave, pick, n, A in STAGES:
        s, L, ph = _state(run, cave, pick, n, A)
        spots = spot_share(cave, L, s, ph)
        parts = ", ".join(f"{k} {v:.2%}" for k, v in spots.items())
        print(f"  run {run:2d} cave {cave+1:2d} L={L:6.1f}: {parts}; new {spots['vein'] + spots['glimmer'] + spots['pocket']:.2%}"
              f" (paid {assumed_spot_share(cave, L, s, ph):.2%}); Mimics L1 {mimic_share(cave, 1, L, s, ph):.2%},"
              f" L5 {mimic_share(cave, 5, L, s, ph):.2%}")
    print("Special nodes (extra cash per break in their cave, new player / late player):")
    for name, sp in SPECIAL.items():
        cave = sp["cave"] - 1
        a = _state(1 + cave // 3, cave, min(9, sim3.REC_PICK[cave]), min(9, cave), 0)
        b = _state(30, cave, 9, 5, 1)
        print(f"  {name:13s} cave {cave+1:2d} 1 in {sp['one_in']:3d}: {special_share(name, a[1], a[0], a[2]):.2%}"
              f" / {special_share(name, b[1], b[0], b[2]):.2%}")
    print(f"Mushrooms (3 stacks on average) in Cave 8: +{mushroom_gain(10, 7, 7, 9, 0):.1%} income")
    print("Drone vaults (hours away until full, base / 3 Bigger Vault levels):")
    for d in DRONES:
        print(f"  {d[0]:8s} vault {d[3]:6d}: {drone_fill_hours(d):5.1f} h / {drone_fill_hours(d, 3):5.1f} h")
    print("Offline share of income (day 30 of a 3 h player):")
    for run, cave, pick, n, A in STAGES[3:]:
        s = sim3.progress_state(run)
        act = sim3.active_income(cave, pick, 5, n, A, s, sim3.potion_avg(30))
        om, od = sim3.offline_parts(cave, pick, 5, n, A, s, 30, act)
        print(f"  run {run:2d} cave {cave+1:2d}: mining {om/act:.1%}, drones {od/act:.1%},"
              f" offline share {(om+od)/(act+om+od):.1%}")
    print(f"Discoveries per cave: {discoveries_per_cave()}")


if __name__ == "__main__":
    report()
    f = check()
    print("FAILURES:" if f else "exploration OK")
    for x in f:
        print(" -", x)
