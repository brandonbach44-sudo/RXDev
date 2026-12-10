# Game feel

Every action in the game gives feedback, and every reward celebrates in proportion to how rare it was. One shared scale, the **Celebration level**, decides how big a moment is, so a rare gem, a rare companion and a wheel jackpot all feel consistent.

## Celebration levels

The level comes from the odds of the exact result, with all its parts combined. A Huge Radiant Molten Epic is rarer than a plain Epic, so it celebrates bigger. The odds used are the ones the player actually had at that moment, so a Legendary that is common for an endgame player does not interrupt them, while the same gem is a big moment for a new player.

| Level | Odds of the result | Typical examples | Length | Visual | Sound | Camera | Who notices |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 0 Normal | Better than 1 in 10 | Common and Uncommon gems, Stone Rolls | Instant | Gem pops out in its tier colour with a small sparkle | Soft clink | None | You |
| 1 Nice | 1 in 10 to 100 | Rare gems, Iron Rolls | 0.5 seconds | Coloured burst and a small "Rare!" pop-up | Bright chime | None | You |
| 2 Great | 1 in 100 to 1,000 | Epic and Legendary gems, Huge sizes, Gold Rolls | 1 second | Burst plus a short light beam and a name banner | Rising chime | Tiny shake | You; nearby players see the beam |
| 3 Amazing | 1 in 1,000 to 10,000 | Mythic gems, Colossal sizes, Prismatic quality, Diamond Rolls | 2 seconds | Light rays, the gem spins in front of the camera, banner with the odds | Short fanfare | Slow zoom | Nearby players get a chat message |
| 4 Incredible | 1 in 10,000 to 100,000 | Exotic gems, Glitched quality, Celestial Rolls | 3 seconds | Screen flash in the tier colour, particles fill the screen, slow motion | Big fanfare with bass | Zoom and half-second slow motion | Server-wide announcement |
| 5 Legendary moment | 1 in 100,000 to 1,000,000 | Divine gems, secret gems | 5 seconds | The sky changes colour for everyone in the server, and a beam is visible from Gem Plaza | Orchestral hit | Cinematic orbit around the player | Server banner, plus celebration luck for nearby players |
| 6 Once in a lifetime | Rarer than 1 in 1,000,000 | Celestial gems, the Perfect Forgery | 8 seconds (skippable after 3) | Full cutscene: the world darkens, the gem rises, a rainbow shockwave spreads | Unique theme | Full cinematic | Announced across all servers; added to the Hall of Fame |

- Levels 0 to 2 never interrupt mining; the player can keep swinging through them.
- Players can shrink effects or skip repeats of levels 3 and 4 in settings. Levels 5 and 6 always play the first time.
- The nearest shopkeeper and nearby companions react with a cheer at level 3 and up.

**Exact rule.** A gem's level is the higher of two checks:

1. **Value check.** Each cave has five cash cutoffs. A gem worth at least the cutoff gets that level. The cutoffs are set so a gem that valuable is a 1-in-10 (level 1), 1-in-100 (2), 1-in-1,000 (3), 1-in-10,000 (4), 1-in-100,000 (5) or 1-in-1,000,000 (6) find at the player's luck. They come from `tools/balance/celebration.py` as a lookup table by cave and luck, so the game never does the maths live.
2. **Trait floors.** Some traits always get at least a set level, even on a cheap gem: any mutation 2, Giant 2, Prismatic 2, Colossal 3, Glitched 3, Rainbow, Ascended or Heartbound mutation 3, prized gem 4, secret gem 5, Divine 5, Celestial 6, Perfect Forgery 6.

No single common trait (such as any Large or any Polished gem) triggers a bigger reveal on its own; that would fire on about 1 break in 3 and get old fast.

| Level | Cave 1 cutoff | Cave 2 cutoff | Cave 1 examples |
| --- | --- | --- | --- |
| 0 | Under 50 | Under 225 | Quartz, Amethyst, Huge Quartz |
| 1 | 50 | 225 | Topaz (150), Radiant Amethyst (125) |
| 2 | 375 | 1,350 | Large Polished Topaz (450), Starlit Topaz (600), any Giant |
| 3 | 1,500 | 6,750 | Huge Radiant Topaz (2,250), Flawless Topaz, Colossal Quartz (floor) |
| 4 | 5,625 | 18,000 | Huge Radiant Starlit Topaz (9,000), Giant Flawless Topaz (12,000) |
| 5 | 15,000 | 56,250 | Colossal Radiant Topaz (18,750) |
| 6 | 37,500 | 112,500 | Colossal Prismatic Topaz (93,750) |

Cutoffs rise as the player's luck rises, so the same gem celebrates less once it is easy for them.

**How often each level fires** (simulated at 1,600 breaks an hour, about the same in every cave): level 1 every 25 seconds, level 2 every 1 to 2 minutes, level 3 every 15 to 20 minutes, level 4 every 6 to 7 hours, level 5 every 2 to 3 days of play (about every 10 hours in Cave 12, where Divines live), level 6 a handful of times in a player's life.

## Mining feedback

### Rock health bar

- A thin bar appears above a rock on the first hit, then fades 2 seconds after the last hit.
- It drains smoothly with each hit; a crit flashes yellow and drains in a chunk.
- Optional damage numbers (off by default) can be turned on in settings.
- In Guardian fights, each plate has its own bar, and the Guardian has a large bar at the top of the screen.

### Cracks and hits

- Every rock shows crack decals at 75%, 50% and 25% health, so players can see progress without the bar.
- Each hit throws small rock chips and sparks coloured by the pickaxe's material (wood splinters, stone dust, metal sparks, glowing embers for the top tiers).
- Hit sounds vary slightly in pitch so mining never sounds repetitive.
- Crits add a 0.03-second hit pause and a louder crack.

### Swinging

- Three swing animations alternate so mining looks natural.
- Heavier pickaxes swing with a bigger wind-up but the same timing, so upgrades look powerful.
- Pickaxe skins and enchantments leave a coloured trail on each swing.
- Holding to mine on mobile loops smoothly; the Hold Steady perk adds speed lines as swings ramp up.
- Auto-Swing and the Auto-Miner use the same animations so they never look robotic.

### Breaking and collecting

- The rock bursts into chunks that fall and fade, with a dust puff.
- The gem arcs out, lands, bobs and glows in its tier colour, then flies to the player (with Auto-Collect) or is picked up on touch.
- A pop-up shows the value and XP gained ("+150", "+10 XP").
- **Shattered gems** appear for a moment, crack like glass with a sharp sound, get a grey "Seen" stamp, and turn into dust particles that fly to the player.

### Special rocks

| Rock | How it looks | When found |
| --- | --- | --- |
| Sparkle rock | Faint twinkles drifting off it | Normal break, at Celebration level by result |
| Glimmer | Flashes gold with a 10-second ring timer around it | Golden burst when broken in time |
| Vein | A glowing crack in the wall linking its rocks | Each rock pulses when hit |
| Hidden pocket wall | Fine cracks and a faint draft of dust | The wall collapses and light floods the room |
| Mimic | Looks normal; when hit, legs pop out and it squeaks | Confetti and a cartoon "caught!" when broken |
| Event nodes | Meteors crash down with an impact ring, bloom nodes grow from the floor, blood nodes pulse red | Event-coloured burst |

### Backpack and selling

- The backpack icon fills like a meter, bulges and turns red when full, with one warning sound.
- Selling sends coins flying into the cash counter, which counts up. Big sales trigger a coin fountain.

## Unlocks and purchases

Every unlock has its own moment, and the bigger the unlock, the bigger the moment.

| Moment | Animation | Scales up by |
| --- | --- | --- |
| Level up | A ring of light rises from the player; the new level number pops; "+1 Perk Point" chip | Every 10th level adds a bigger burst and a title card |
| Perk bought | The node lights up and a line of light runs to the next node | Key perks glow purple; capstones light the whole branch |
| Pickaxe bought or forged | The golem hammers, sparks fly, and the pickaxe rises and spins with its name | Higher tiers get more sparks, a longer reveal and a unique sound |
| Pickaxe upgrade level | A quick hammer strike and a "+10% power" pop-up | Level 10 adds a golden flash |
| Enchantment | Runes spiral around the pickaxe | Key enchants glow purple with a deeper sound |
| Cave bought | Its portal segment lights up, the door rumbles open, and the camera peeks inside for 2 seconds | Deeper caves get a longer, grander reveal |
| Depth layer bought | Stairs or a shaft open with a rumble | Layer 5 shakes the screen slightly |
| Rebirth | The screen fades to white, the player glows, a "Rebirth N" stamp lands, and the new luck multiplier counts up | Every 5th rebirth adds a ring of embers |
| Ascension | Like a rebirth but bigger: the Ascendant Halo forms around the player | Each Ascension adds a brighter halo |
| Companion roll | The roll opens (stone cracks, crystal shatters, star bursts) | Uses the Celebration level of the companion's odds; shiny adds a gold flash; Rainbow fusion has its own swirl |
| Wheel spin | The wheel spins and slows, with ticks on each slice | Higher wheels spin longer; jackpots trigger confetti at their Celebration level |
| Mutation found | A mutation-specific effect: frost spreads, lava cracks glow, stars twinkle, and so on | Celebration level by combined odds |
| Secret gem | A "SECRET FOUND" title card and the riddle reveals its answer | Always level 5 |
| Collection book | The book icon flips a page on the HUD | Set complete: a trophy pops up and lands on the shelf |
| New zone discovered | A title card with the zone's name, like entering a new area in an adventure game | Hidden areas get a chime and a map stamp |
| Aura or title unlocked | The aura wraps around the player; the title card slides in | Rarer auras get longer reveals |
| Gem displayed in the Vault | The pedestal rises with the gem and its label lights up | Legendary and up get a glass case closing |
| World event starts | The sky tints, a banner slides in and the music shifts | Blood Moon dims the lights; Meteor Shower adds falling streaks |

## Guardians

- **Warning:** screen rumble, a banner and a countdown.
- **Rise:** the Guardian bursts out of the floor in a shower of rocks.
- **Plates:** glow so players know what to mine; each has its own health bar.
- **Attacks:** a red marker grows on the floor for its warning time; getting hit shows dizzy stars for the stun.
- **Core phase:** the Guardian collapses, the core opens with a bright glow and a "x3 DAMAGE" banner.
- **Defeat:** it shatters in an explosion of gems that shower everyone who helped.

## Sound and music

- Each cave has its own calm music loop that changes when a world event starts.
- Tier sounds climb in pitch from Common to Celestial, so players learn rarity by ear.
- Volume sliders for music, effects and announcements.

## Mobile and performance

- A particle budget per player; effects scale down on low-end devices.
- Levels 4 to 6 use fewer particles on phones but keep the camera moves and sound, so they still feel big.
- Phone vibration on level 2 and up, stronger for higher levels.
- A "reduce effects" setting for players who want calm mining.

## Animation and sound list

The rule: **every player action gets a visible and audible response within 0.1 seconds**, and the size of the response matches how much the action matters. This list is the full set for launch. Each effect has an ID so code and assets can share one name: `FX_` is the visual and `SFX_` the sound with the same suffix (for example `FX_SELL_COINS` and `SFX_SELL_COINS`). Claude Code may merge, split or add effects while building, as long as every row here is covered.

### Rules for every effect

- **Sound variety:** every repeated sound has 3 to 5 takes and a random pitch shift of ±5%, so nothing sounds looped.
- **Volume groups:** Music, Effects, UI and Announcements, each with a slider in Settings.
- **Never blocking:** anything under level 3 plays while the player keeps mining. Menus never wait for an animation to finish before taking input.
- **Skippable:** anything over 1.5 seconds can be skipped with a tap after its first play.
- **Mobile:** particle counts halve on low-end devices; camera moves and sounds stay. A "Reduce effects" setting cuts screen shake, flashes and slow motion.
- **Easing:** pop-ins use a back-out ease (a slight overshoot), fades use quad-out, counters count up over 0.4 to 1.2 seconds depending on size.
- **Haptics:** a light tap on mobile for sells, purchases and level 2 reveals; stronger for level 3 and up.

### Mining

| ID | Trigger | Animation | Sound | Length |
| --- | --- | --- | --- | --- |
| SWING | Each swing | One of 3 alternating swings; heavier pickaxes wind up more; skin trail | Whoosh, heavier for higher pickaxes | 0.5 s |
| HIT_ROCK | Pickaxe hits a rock | Rock chips and dust in the rock's colour, material sparks (wood splinters to glowing embers), rock shakes 2 studs | Crack, per cave material (stone, crystal, ice, magma), 5 takes | 0.15 s |
| HIT_CRIT | Critical hit | Yellow flash, bigger chip burst, 0.03 s hit pause | Louder crack with a ring | 0.2 s |
| ROCK_HEALTH | First hit on a rock | Thin bar appears above it, drains smoothly, crit drains in a chunk, fades 2 s after the last hit | None | Ongoing |
| ROCK_CRACK | Rock at 75%, 50% and 25% health | Crack decal grows one stage | Small crunch | 0.1 s |
| ROCK_BREAK | Rock breaks | Bursts into chunks that fall and fade, dust puff | Crumble | 0.4 s |
| GEM_POP | Gem comes out (level 0) | Gem arcs out, lands, bobs and glows in its tier colour | Clink pitched by tier | 0.3 s |
| FIND_POPUP | Gem comes out | A glass chip at the broken rock in the gem's rarity colour (tier badge, tier, gem name) rises and fades; other players see it only for Legendary or better; nothing stays above the player | None (GEM_POP plays) | 1.5 s |
| GEM_COLLECT | Gem picked up | Gem shrinks and flies to the backpack icon, which pulses | Soft pop | 0.3 s |
| VALUE_POPUP | Gem collected | "+150" and "+10 XP" float up and fade | None | 0.6 s |
| SHATTER | Gem too hard for the pickaxe | Gem appears, cracks like glass, grey "Seen" stamp, dust flies to player | Sharp glass break | 0.6 s |
| ROCK_RESPAWN | Rock respawns | Rises from the ground with a dust ring | Low thud | 0.4 s |
| SPARKLE_ROCK | Sparkle rock exists | Faint twinkles drift off it | Very quiet shimmer within 15 studs | Loop |
| GLIMMER | Glimmer starts | Rock flashes gold, a 10 s ring timer drains around it | Bright chime, then a ticking that speeds up | 10 s |
| VEIN | Vein in view; vein rock hit | Glowing crack links its rocks; hit rock pulses | Hum when hit | Loop |
| POCKET_OPEN | Hidden pocket wall breaks | Wall collapses, light floods the room, dust | Rumble and a choir "ahh" | 1.5 s |
| MIMIC | Mimic is hit; caught; escapes | Legs pop out, it runs and squeaks; caught: confetti and "Caught!"; escaped: dives into the wall | Squeak, scamper; fanfare; a sad slide whistle | 0.5 to 1.5 s |
| GEODE_CRACK | Geode opened | Slot reel spins 3 times, each result pops with its reveal level | Reel clicks, a ding for each result | 1.5 to 3 s |
| PING | Prospector's Ping | Sonar ring expands 60 studs; sparkle rocks, veins and pockets outline through walls for 10 s | Sonar ping and echo | 1 s + 10 s |
| BAG_FULL | Backpack full | Backpack icon bulges and turns red, "Full" tag | One warning thunk (not repeated) | 0.5 s |
| AUTO_TOGGLE | Auto-Swing or Auto-Miner on/off | Button lights up, a small gear spins over the player | Click and a whirr | 0.3 s |
| LAYER_ENTER | Entering a new layer | Layer name title card slides in | Deep whoosh | 1.5 s |

### Gem reveals

Reveals follow the Celebration levels above (`REVEAL_0` to `REVEAL_6`), plus these extras that stack on top:

| ID | Trigger | Animation | Sound |
| --- | --- | --- | --- |
| REVEAL_SIZE | Giant or Colossal | The gem grows in two steps with a camera dip | Two rising thumps |
| REVEAL_QUALITY | Radiant or better | A shine sweep across the gem | Glassy sweep |
| REVEAL_MUTATION | Any mutation | The mutation's own effect: frost spreads, lava cracks glow, stars twinkle, and so on | The mutation's own sound (listed on the Variants tab) |
| REVEAL_PRIZED | Prized gem | Rock flashes gold first, then a gold-shard shatter and a "PRIZED" banner | Unique prized chime |
| REVEAL_NEW | First time finding a gem | "NEW!" stamp, the book icon flips a page | Page flip and a sparkle |
| REVEAL_FAKE | Fool's gem | Plays a fake high-tier reveal, then cracks and a "FAKE!" stamp | Fanfare that cuts to a kazoo |
| REVEAL_RECORD | New personal best for a gem | "New best!" ribbon | Short ding |

### Selling and currency

| ID | Trigger | Animation | Sound | Length |
| --- | --- | --- | --- | --- |
| SELL_COINS | Selling gems | Gems drop into the cart; coins burst out and fly in an arc into the cash counter at the top of the screen, 5 to 30 coins depending on the amount; the counter counts up and pulses | Coin clinks as each coin lands, then a cash-register "ka-ching" | 0.8 to 1.5 s |
| SELL_BIG | Sale worth 10+ minutes of income | Coin fountain, the counter glows gold | Bigger coin cascade | 1.5 s |
| CASH_GAIN | Any other cash (wheel, quest, offline) | A small coin stack flies to the counter | Short clink | 0.5 s |
| CASH_SPEND | Buying anything | The counter counts down, coins fly from it to the item | Coins sliding out | 0.5 s |
| CANT_AFFORD | Not enough cash | Price shakes side to side and flashes red | Soft "bonk" | 0.3 s |
| DUST_GAIN | Gem Dust gained | Purple dust swirls into the Dust counter | Sandy shimmer | 0.5 s |
| PRISM_GAIN | Prisms gained | Rainbow shards fly to the Prism counter | Crystal chime | 0.5 s |
| OFFLINE_RETURN | Welcome-back screen | Totals count up one by one (cash, drone gems, XP), then a "Collect" button bounces | Ticking count, then a ka-ching | 2 s |

### Purchases and upgrades

| ID | Trigger | Animation | Sound |
| --- | --- | --- | --- |
| BUY_PICKAXE | Pickaxe bought or forged | The golem hammers, sparks fly, the new pickaxe rises and spins with its name; higher tiers get more sparks and a longer reveal | Anvil strikes, then a tier-specific shine |
| UPGRADE_LEVEL | Pickaxe or gear level | One hammer strike and "+10% power" | Clang |
| UPGRADE_MAX | Level 10 reached | Golden flash and "MAX" | Clang and a choir note |
| FORGE_GEMS | Gems handed in to forge | Each gem flies into the furnace, which glows brighter | Whoosh per gem, furnace roar |
| ENCHANT | Enchant added or rerolled | Runes spiral around the pickaxe; key enchants glow purple | Magic swirl, deeper for key enchants |
| SOCKET | Gem socketed | Gem snaps into the pickaxe, a ring of its colour pulses | Click and a shimmer |
| BUY_GEAR | Helmet, backpack, gloves or boots | The item appears on the character with a sparkle outline | Equip sound by item (helmet clank, bag zip) |
| BUY_CAVE | Cave gate opened | The blocker lights up, shudders and breaks apart in dust, the camera peeks down the ramp for 2 s, the cave's name card. Cave 2's Root Gate: the roots shudder and pull back, the door swings open, and the camera peeks through the opening. Cave 3's Chime Gate: the seven tuned crystals rise out of the way one after another, then a faceted crystal bridge grows across the crack in the cavern's rim row by row (about 4 s) while the camera looks across the void toward the sleeping King. Cave 4's Slag Sluice: the winches clank and the iron sluice rises on its chains, a surge of glowing lava races out under the grating and down the Mother Vein, and the tube's cracks flare brighter in a wave from the gate outward while the camera follows the surge out to the Lava Falls | Rumble and the new cave's music sting; the Root Gate adds a soft leafy rustle (no sound asset yet); the Chime Gate plays a rising scale of notes (`CHIME`, one per crystal and bridge row); the Slag Sluice adds a winch clank and a rush of hot wind (no sound assets yet) |
| BUY_LAYER | Depth layer opened | Stairs or a shaft opens with dust; layer 5 shakes the screen | Rumble |
| BUY_DRONE | Drone placed | Drone unfolds, lights blink, first roll pops | Mechanical unfold and a beep |
| BUY_ROBUX | Robux purchase | Gift-box opens, item pops out | Unwrap and a fanfare |

### Perk tree

| ID | Trigger | Animation | Sound |
| --- | --- | --- | --- |
| TREE_OPEN | Open the tree | Tree fades in from the centre outwards; bought nodes glow | Soft magical swell |
| NODE_HOVER | Select a node | Node grows 10%, info card slides in | Tiny tick |
| NODE_BUY | Perk point spent | Node fills with light, a line of light runs to the next node, which unlocks with a pulse | Rising chime, pitch rises with the rank |
| NODE_KEY | Key perk bought | Node glows purple, small shockwave across the tree | Deep gong |
| NODE_CAPSTONE | Capstone bought | The whole branch lights from the root to the top | Choir chord |
| NODE_LOCKED | Tap a locked node | Node shakes, the requirement flashes | Soft bonk |
| POINT_GAIN | Perk point earned | "+1 Perk Point" chip flies to the tree button, which glows until opened | Sparkle |
| RESPEC | Reset the tree | Light drains from every node back into the points counter | Reverse swell |

### Lucky Wheels and streak

| ID | Trigger | Animation | Sound |
| --- | --- | --- | --- |
| WHEEL_READY | A spin is ready | HUD wheel button spins once and glows, notification chip | Bright ding |
| WHEEL_SPIN | Spin | Wheel accelerates, then slows; the pointer flicks on each slice; higher wheels spin longer | A tick per slice that slows with the wheel |
| WHEEL_NEAR | Slowing near the jackpot | Jackpot slice glows, slight camera push | Ticks get louder, a held note |
| WHEEL_PRIZE | Lands on a prize | Slice flashes, prize flies out to its counter or inventory | Prize ding |
| WHEEL_JACKPOT | Jackpot | Confetti, lights around the rim chase, reveal at the prize's Celebration level | Slot-machine jackpot bells |
| WHEEL_UNLOCK | New wheel unlocked | New wheel drops into the Pavilion with a shockwave | Heavy thud and a fanfare |
| STREAK_LOGIN | Daily calendar pop-up | Today's square flips, reward flies out; day 7 is a chest that shakes, then bursts open | Flip; for day 7 a chest creak and fanfare |
| STREAK_UP | Streak grows | HUD flame grows and flickers, the number ticks up | Fire whoosh |
| STREAK_SHIELD | Shield used | Shield icon blocks a falling crack over the flame | Clang |
| STREAK_HALVED | Streak halved | Flame shrinks with a puff of smoke | Soft fizz (not harsh) |
| STREAK_MILESTONE | 7, 14, 30, 60 or 100 days | Title card and the reward reveal | Celebration sound by level |

### Companions

| ID | Trigger | Animation | Sound |
| --- | --- | --- | --- |
| ROLL_BAR | Roll bar filling | Bar under the level card fills with each break; it shows for 3 s after it changes, then hides; it glows when 90% full | None until full |
| ROLL_EARNED | Roll earned | Roll icon (stone, iron, gold, diamond, star) pops from the bar into the HUD | Pop, pitched by roll tier |
| ROLL_REEL | Opening a roll | Reel of every possible companion with its odds, spins and lands; Stone and Iron under 1 s | Reel ticks, then a landing thunk |
| HATCH | Companion revealed | Roll cracks (stone cracks, crystal shatters, star bursts), companion jumps out and lands by the player; level by its odds | Crack, then the companion's own call |
| SHINY | Shiny companion | Gold flash and sparkles | Twinkling bell |
| DUPE_MERGE | Duplicate merged | Copy flies into the owned companion, its level number ticks up | Whoosh and a level ding |
| COMP_LEVEL | Companion levels up | Small ring of light, "Lv 12" pop | Ding |
| RAINBOW_FUSE | 5 copies fused | Five copies orbit, merge in a rainbow swirl | Rising arpeggio |
| COMP_IDLE | Companion idle | Each has 2 idle animations (look around, sit) and a happy hop when a gem drops | Its own small call, rarely |
| COMP_WORK | Worker mining | Small swing animation on rocks | Quieter version of the hit sound |
| EXPEDITION | Sent and returned | Leaves through a portal; returns with a bag that bursts open | Portal whoosh; a bag pop |

### Rebirth, Ascension and progress

| ID | Trigger | Animation | Sound |
| --- | --- | --- | --- |
| LEVEL_UP | Player levels up | Ring of light rises from the player, new level number pops; every 10th level adds a title card | Rising chime |
| REBIRTH | Rebirth | Screen fades to white, player glows, "Rebirth N" stamp lands, new luck multiplier counts up; every 5th adds embers | Deep whoomph, then a bell |
| ASCEND | Ascension | Like a rebirth, plus the halo forms around the player; brighter each Ascension | Choir and a bass hit |
| QUEST_DONE | Quest complete | Quest card stamps "Done", reward flies to its counter | Stamp and a ding |
| BOOK_PAGE | New book page | Book icon flips a page on the HUD | Page flip |
| SET_DONE | Collection set complete | Trophy pops up and flies to the Vault shelf | Fanfare |
| JOURNAL | Discovery found | Journal entry inks in, map stamp | Pen scratch and a chime |
| ZONE_ENTER | Entering a named zone (Mine Entrance, any Journal zone) | The zone's name at top centre for 3 s, then it fades; a first visit adds a "New zone · +Prisms" line; no names stay in the world | Short sting |
| AURA_UNLOCK | Aura earned | Aura wraps around the player, title card slides in | Shimmer, longer for rarer auras |
| SECRET_FOUND | Secret gem | "SECRET FOUND" title card, the riddle reveals its answer | Level 5 sound plus a riddle chime |

### Events, Guardians and the world

| ID | Trigger | Animation | Sound |
| --- | --- | --- | --- |
| EVENT_START | World event starts | Sky tints; a 2 s title card (name and bonus) pops in, holds, then shrinks into the event chip at top centre (dot, name, timer, in the event's tint); the music shifts | Event sting: Meteor rumble, Frenzy drumroll, Bloom chimes, Blood Moon low drone |
| EVENT_END | Event ends | Banner slides out, countdown to the next | Soft whoosh |
| METEOR_NODE | Meteor node lands | Streak from the ceiling, impact ring, glowing rock | Whistle and impact |
| BLOOM_NODE | Bloom node grows | Crystal flower grows from the floor | Soft chimes |
| BLOOD_NODE | Blood node | Red rock pulses like a heartbeat | Low heartbeat |
| GEM_RUSH | Gem Rush starts | Golden border around the screen, "GEM RUSH x2" banner | Fast drumroll |
| GUARDIAN_WARN | Guardian waking | Screen rumble, banner, countdown | Rumbling and a horn |
| GUARDIAN_RISE | Guardian appears | Bursts from the floor in a rock shower | Roar and crashing rocks |
| GUARDIAN_PLATE | Plate hit and broken | Plate's own bar drains; breaks off with sparks | Metal clang; a heavy break |
| GUARDIAN_ATTACK | Attack warning and hit | Red marker grows on the floor; a hit shows dizzy stars | Charge-up hum; a bonk |
| GUARDIAN_CORE | Core phase | Collapses, core opens with a glow, "x3 DAMAGE" banner | Power-up whoosh |
| GUARDIAN_DEFEAT | Defeated | Shatters into a shower of gems over everyone who helped | Explosion and coin rain |
| ANNOUNCE | Server or global announcement | Banner across the top with the player's name and the find | Announcement chime, by level |
| CAVE_CHIME | Crystal Caverns: walking the Chime bridge or past a hanging chime, striking a singing crystal | The struck crystal flares; the five singing crystals hum louder as you near | `CHIME`, pitched per crystal (the singing crystals play their own notes; five in order opens the Prism Chamber vault) |
| SHARD_CRACK | Crystal Caverns: touching a glowing tile on the Shard Bridge during its challenge | The tile flashes white and the challenge fails ("Cracked! Start again from the pad") | `SHARD_CRACK`, a glassy crack |

### Menus, HUD and Vault

| ID | Trigger | Animation | Sound |
| --- | --- | --- | --- |
| UI_BUTTON | Any button | Presses down 5%, springs back | Soft click |
| UI_OPEN / UI_CLOSE | Any menu | Scales from 90% with a fade; closes faster than it opens | Paper swoosh / softer swoosh |
| UI_TAB | Change tab | Underline slides to the new tab | Tick |
| UI_NOTIFY | Red dot on a button | Dot pops in and bounces once | None |
| UI_TOAST | Small message | Slides in from the top, leaves after 3 s | Soft blip |
| UI_ERROR | Something not allowed | Shakes, red outline | Bonk |
| HUD_GLASS | Always | HUD panels are dark crystal glass (base 0.2 transparent, gradient darkening to near black), a 1 px white highlight line along each panel's top inner edge, a bright border at 0.15 transparency; they read over bright sky and dark caves alike | None |
| CASH_SHIMMER | Every 8 s | A light band sweeps across the Cash panel (1.2 s) | None |
| HERE_PANEL | Hold Q (gamepad: right stick press), or Menu → Here | The Here panel (luck stats, event bonus, Spotlight gem, mutations here) shows while held, or until toggled off | None |
| GEODE_BADGE | Closed geodes waiting | A small lilac "◆ count" badge on the bag; hidden at zero | None |
| UI_TOOLTIP | Hold on an item | Card fades in beside it | None |
| SHOP_HELLO | Walking up to a stand | Shopkeeper waves, the menu prompt pops | Shopkeeper's own sound (crab click, golem grunt, bat squeak, mole whistle) |
| VAULT_ENTER | Entering the Vault | Door swings open, lights turn on in a row | Heavy door and a hum |
| VAULT_PLACE | Gem put on a pedestal | Pedestal rises, label lights up; Legendary and up get a glass case closing | Rising whir, glass clink |
| TELEPORT | Waystone teleport | Player dissolves into sparkles, reappears in a ring of light | Whoosh out, whoosh in |
| LIFT_ROPE | Lift rope to the surface | Player grabs the rope and zips up out of view | Pulley whirr |

### Ambient

- Each cave has its own music loop and ambience (dripping water, lava bubbles, wind), which shifts during world events.
- Gem Plaza has light music, crowd murmur and fountain sounds; the Wheel Pavilion has faint carnival music when nearby.
- Tier sounds climb in pitch from Common to Celestial, so players learn rarity by ear.
