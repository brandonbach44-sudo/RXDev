"""Companions, automation, geodes and expeditions (milestone 6).

The design (docs/gdd/04, 10 and 11) leaves these numbers open; they are set here, modelled in
sim3.py (geodes and expeditions add income) and checked in tests.py. The game's config modules
copy them: src/shared/Config/Companions.luau, Expeditions.luau, Drones.luau and Economy.luau.
"""

# ---------------------------------------------------------------- companions
MAX_LEVEL = 25
LEVEL_BONUS = 0.04          # each level above 1 adds 4% of the level-1 bonus or work speed
SHINY_ONE_IN = 50
SHINY_MULT = 1.25
RAINBOW_MULT = 1.50
RAINBOW_COPIES = 5          # the maxed companion plus 4 spare maxed copies
GOLDEN_DUCK = 0.10          # all other equipped companions' bonuses +10%
FAMILY_BOND = 0.25          # Olly and Earl both equipped: both +25%
WORKER_CAP = 0.30           # one worker never mines faster than 30% of you, so 2 workers <= 60% (sim3)
COMPANION_LUCK_CAP = 0.90   # booster companions add at most +0.9 Gem Luck (sim3 comp_luck)
WORKER_RANGE = 15           # studs from the player
WORKER_CRIT = (0.10, 2.0)   # Ancient Golem: 10% of its hits deal double damage
DIAMOND_PITY = 10           # every 10th Diamond Roll without a Legendary or better gets one
FIRST_MUTATION_ROLL = "Gold"  # the companion roll for the first find of each mutation (16 in all)
MUTATION_COUNT = 16


def xp_to_next(level):
    """Companion XP from `level` to `level + 1`. A duplicate always adds one whole level; fed
    gems give the same XP a break of that gem gives the player (LevelService.xpFor)."""
    return 40 * level * level


def level_mult(level):
    return 1 + LEVEL_BONUS * (level - 1)


ROLL_ODDS = {  # percent per rarity: Common, Uncommon, Rare, Epic, Legendary, Mythic, Secret
    "Stone": [70, 25, 4.5, 0.45, 0.05, 0, 0], "Iron": [45, 35, 15, 4.5, 0.45, 0.05, 0],
    "Gold": [25, 35, 25, 12, 2.8, 0.2, 0], "Diamond": [0, 20, 35, 30, 13, 2, 0],
    "Mythic": [0, 0, 15, 40, 35, 9.9, 0.1], "Celestial": [0, 0, 0, 20, 50, 28, 2],
}
COUNT_BY_RARITY = [3, 4, 4, 3, 3, 3, 2]   # rollable companions per rarity (Earl is never rolled)

# ---------------------------------------------------------------- automation
AUTO_MINER_PRICE = 250_000      # needs Cave 3 (docs/gdd/04)
AUTO_MINER_SPEED = 0.70         # swings at 70% speed
AUTO_MINER_STAY_STUDS = 20      # Stay Here radius
DRONE_ROLLS_PER_COMMON = 5      # a Common gem of fuel runs a drone for 5 rolls
DRONE_TANK_PER_VAULT = 1.0      # fuel tank holds as many Commons as the drone's vault holds gems
OFFLINE_MIN_AWAY_S = 300        # under 5 minutes away pays nothing (no rejoin farming)
INCOME_MEMORY = 0.5             # "recent active income": each session's cash/hour weighs half

# ---------------------------------------------------------------- geodes
GEODE_ONE_IN = 120              # 1 rock in 120 is a geode node, in every cave
GEODE_ONE_IN_SPECIAL = 75       # Cave 3 (Crystal Caverns), whose special node is the geode
GEODE_ROLLS = 3                 # 4 with the Crystal Spiderling
GEODE_LUCK = 1.25               # +25% Gem Luck
GEODE_STEP_CHANCE = 0.25        # Crystal Geode +1 size step, Star Geode +1 quality step


def geode_one_in(cave):  # cave is 0-based in the model
    return GEODE_ONE_IN_SPECIAL if cave == 2 else GEODE_ONE_IN


# ---------------------------------------------------------------- expeditions
# length -> (hours, gem rolls, Gem Dust, geodes, roll chance, roll kind, find chance)
EXPEDITIONS = {
    "1h": (1, 8, 20, 0, 0.0, None, 0.0),
    "4h": (4, 25, 60, 1, 0.25, "Iron", 0.0),
    "8h": (8, 45, 100, 2, 0.70, "Gold", 0.02),
}
EXPEDITION_LUCK = 0.5           # finds roll at half your Gem Luck
RARITY_MULT = {"Common": 1.0, "Uncommon": 1.15, "Rare": 1.3, "Epic": 1.5, "Legendary": 1.75,
               "Mythic": 2.0, "Secret": 2.25, "Unique": 2.5}   # more gems from rarer companions
EXPEDITION_SLOTS = 2            # +1 at Rebirth 5, +1 at Ascension 1
EXPEDITION_RUNS_PER_DAY = 2     # per slot for a 3 h/day player: one 8 h overnight, one 8 h by day
TYPICAL_RARITY = 1.3            # the typical spare companion sent is about Rare


def expedition_gems_per_day(slots=EXPEDITION_SLOTS):
    hours, rolls, _, geodes, *_ = EXPEDITIONS["8h"]
    return slots * EXPEDITION_RUNS_PER_DAY * (rolls * TYPICAL_RARITY + geodes * GEODE_ROLLS)
