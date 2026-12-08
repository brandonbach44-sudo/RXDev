# Balance simulations

Python scripts that produce every number in `docs/gdd/02-numbers-and-balance.md`. Change a number here first, re-run the tests, then copy the result into `src/shared/Config`.

Needs Python 3.10+ and numpy (`pip install numpy`). Run everything from this folder.

## Run

```
python3 tests.py               # must print ALL CHECKS PASSED before any number ships
python3 journey3.py            # full journey: luck, income, rebirth costs, cave and pickaxe prices
python3 player_sim.py 300      # 300 rock-by-rock players through the first run (median vs targets)
python3 full_player_sim.py     # 60 players from day 1 to Ascension 10 (about 3 minutes)
python3 calibrate_run1.py      # re-tune first-run prices to the median player (about 1 minute)
python3 completion2.py         # hours to finish each cave's gem page
python3 currencies.py          # earn rates and prices for the non-coin currencies
python3 celebration.py --luau  # reveal-level cash cutoffs, as a Luau config module
python3 rebirth_costs.py --luau # after-Ascension rebirth costs and the respec price, as Luau
python3 exploration.py         # exploration numbers: spot, special node and Mimic shares, drone vault hours
```

## Files

| File | What it is |
|---|---|
| `model.py` | Base tables: tier values, cave multipliers, size and quality weights, weighted-luck roll |
| `model2.py` | Rarity ladder: base "1 in X" per cave and tier, luck exponents |
| `gems.py` | The 98 gems with tier and home cave |
| `sim3.py` | Full economy model: perks, gear, companions, drones, events, Gem Rush, wheels, streak, offline, hardness, prized gems, social luck |
| `journey3.py` | Simulates the whole journey and derives every price from target times |
| `player_sim.py` | Agent player for run 1 with real random rolls |
| `full_player_sim.py` | Agent players for the whole game, income drawn from the real roll distribution |
| `median_check.py` | Median versus average income per hour (prices target the median player) |
| `calibrate_run1.py` | Tunes `RUN1_CAL` in `journey3.py` so the median player hits each minute target |
| `completion2.py` | Coupon-collector time to complete each cave, with prized gems |
| `currencies.py` | Prisms, Gem Dust, Rebirth Tokens, Mutation Essence and Guardian Shards: earn rates on the simulated journey, prices and timing checks |
| `celebration.py` | Celebration (reveal) level cutoffs by cave and luck |
| `exploration.py` | Milestone 8: veins, glimmers, pockets, Mimics, Ping, special nodes, cave mechanics, Journal rewards, and the drone vault cap used by `sim3.offline_parts` |
| `rebirth_costs.py` | Rebirth costs after each Ascension (from `journey3`), growth past Ascension 10, and the perk respec price |
| `tests.py` | Validation suite: odds sum to 1, Monte Carlo matches the formula, prices rise, pacing lands in its windows |

## Rules

- `tests.py` must pass before a number change is committed.
- After changing anything that affects income in the first run, re-run `calibrate_run1.py` and paste its `RUN1_CAL` and `REBIRTH1_CAL` into `journey3.py`.
- The game's config modules are copied from these outputs; they are never tuned by hand in Luau.
