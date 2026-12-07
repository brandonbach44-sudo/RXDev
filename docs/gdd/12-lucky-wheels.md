# Lucky Wheels

> Exported from the design doc as plain text (tables are column-aligned).

```text
There are five wheels, from Copper to Celestial. The lowest wheel spins every 15 minutes,
and each higher wheel spins less often but pays much more. Players unlock higher wheels
by logging in and playing on more days, so the wheels reward coming back without
punishing a missed day.

Wheel tiers

 Wheel       Unlocked at      Free spin every      Jackpot chance

 Copper      Day 1            15 minutes of play   1%

 Silver      3 days played    1 hour               2%

 Gold        7 days played    4 hours              5%

 Diamond     14 days played   12 hours             5%

 Celestial   30 days played   24 hours             6%

    A day played is any calendar day where the player logs in and plays at least 10
    minutes. Days do not need to be in a row, and a missed day never takes a wheel away.
    The Copper Wheel only recharges while you are in the game; the higher wheels
    recharge in real time, even offline.
    Each wheel banks up to 3 spins, so a player who misses a few hours does not lose
    them.
    Wheels never reset on rebirth or Ascension.

Daily Streak: playing days in a row
Wheels unlock by total days played, so nobody loses a wheel. Playing days in a row builds
a streak (a flame counter on the HUD) with four rewards on top. A day counts when the
player plays at least 10 minutes that calendar day (server time, UTC). Simulated, a daily
player earns about 13% more than one with no streak once the streak is built: a real reason
to come back, not a wall for anyone who misses days.

1. Hot Streak luck. +2% Gem Luck per streak day, up to +20% at 10 days. It multiplies
after the luck cap, so it still matters at the endgame. The flame next to the luck display
grows with it.

2. Streak calendar. A 7-day loop of login rewards, claimed from a pop-up when the player
joins. Day 7 is the big one. Breaking the streak restarts the calendar at day 1.

 Streak day      Reward

 1               Iron Roll and a Luck Potion

 2               Stone Geode and 500 Gem Dust

 3               10 minutes of income

 4               Gold Roll

 5               15 minutes of income and a Mega Luck Potion

 6               Crystal Geode and 100 Prisms

 7               Streak Chest: 30 minutes of income, a Diamond
                 Roll (a Mythic Roll from week 3 of the streak on)
                 and 300 Prisms

3. Wheel jackpots. +5% jackpot chance on every wheel per streak day, up to +35% at 7
days.

4. Streak milestones (permanent, kept even if the streak later breaks):

 Streak       Reward

 7 days       "On a Roll" title and a small flame trail on swings

 14 days      Ember Pup companion (Booster: +0.05 Gem Luck,
              +5% offline cash), only from streaks

 30 days      "Dedicated" title and the Ember aura

 60 days      Golden flame trail and a gold flame on the HUD
              counter

 100 days     "Unbreakable" title and the Eternal Flame pickaxe
              skin

Streak Chest Prisms go to the Prism shop like any other Prisms: cosmetics, a Streak
Shield or an extra Daily Request (prices on Numbers and Balance).

Missing a day:

   One free Streak Shield a week covers one missed day automatically, with a short
   notice: "Your shield saved your 12-day streak." Extra shields cost 1,000 Prisms
   (never Robux), and a player can hold at most 2.
   With no shield, the streak is halved, not reset (a 20-day streak becomes 10), so a long
   streak never feels lost in one day. The calendar restarts at day 1.
   Welcome back: a player returning after 3 or more days away gets 30 minutes of x2
   Gem Luck, so coming back always feels good.

Streaks never reset on rebirth or Ascension, and streak rewards are never sold for Robux.

Where and how you spin
   The Wheel Pavilion in Gem Plaza shows all five wheels, and a wheel button on the
   HUD lets players spin from anywhere.
   A small notification pops up when a spin is ready.
   Copper spins take about 2 seconds; higher wheels spin longer, and the Celestial
   Wheel has a full slow-down finish.
   Each slice's size matches its real odds, and the exact odds show beside the wheel.
   Cash prizes scale with the player's current income, so the wheels stay useful from day
   1 to month 6.

Prizes

Copper Wheel

 Prize                                       Chance

 1 minute of income                          30%

 150 Gem Dust                                20%

 3 Stone Rolls                               15%

 Iron Roll                                   12%

 Prize                                          Chance

 Speed Potion                                   10%

 Luck Potion                                    7%

 Stone Geode                                    5%

 Jackpot: Gold Roll and 15 minutes of income    1%

Silver Wheel

 Prize                                            Chance

 3 minutes of income                              25%

 Gold Roll                                        18%

 Luck Potion                                      15%

 Crystal Geode                                    12%

 50 Prisms                                        12%

 1,500 Gem Dust                                   10%

 XP Potion                                        6%

 Jackpot: Diamond Roll and a Mega Luck Potion     2%

Gold Wheel

 Prize                                           Chance

 8 minutes of income                             22%

 Diamond Roll                                    18%

 Mega Luck Potion                                15%

 Star Geode                                      12%

 Variant Polish                                  10%

 150 Prisms                                      10%

 Prize                                           Chance

 Expedition finisher (ends one expedition now)   8%

 Jackpot: Mythic Roll and 10 Guardian Shards     5%

Diamond Wheel

 Prize                     Chance

 15 minutes of income      20%

 Mythic Roll               15%

 2 Mega Luck Potions       15%

 10 Guardian Shards        12%

 Enchant reroll token      12%

 3 Star Geodes             11%

 400 Prisms                10%

 Jackpot: Celestial Roll   5%

Celestial Wheel

 Prize                                                Chance

 30 minutes of income                                 18%

 3 Mythic Rolls                                       17%

 Guardian Summon totem                                15%

 Celestial Roll                                       12%

 30 Guardian Shards                                   12%

 1,000 Prisms                                         10%

 A Fortune outfit piece                               10%

 Prize                                                       Chance

 Jackpot: 3 Celestial Rolls, a Fortune Shard and a           6%
 server announcement

Jackpot meter and wheel-only rewards
      Every wheel has a jackpot meter that fills with each spin without a jackpot. After 50
      spins on the same wheel, the next spin is a guaranteed jackpot.
      Fortune set: a wheel-only cosmetic set (helmet, cape, gloves and a golden roulette
      pickaxe skin). Pieces come from the Celestial Wheel, and 10 Fortune Shards from
      Celestial jackpots craft the pickaxe skin.
      Wheel titles: "Lucky Spinner" for 100 jackpots across all wheels, "High Roller" for a
      Celestial jackpot.

Beyond 30 days
Players who keep coming back get small extra rewards, so long-term players always have
something to look forward to.

 Days played         Bonus

 60                  Celestial Wheel banks up to 5 spins

 100                 A gold wheel skin and the "Regular" title

 180                 Celestial Wheel recharges every 20 hours

 365                 Anniversary wheel skin and a one-time
                     Anniversary Spin with a guaranteed jackpot

Guardrails
      Spins are never sold for Robux, so the wheels stay a free reward and nothing random
      is paid for.
      Extra spins on any wheel come only from play: quests, the battle pass, the Requests
      board and achievements.
```
