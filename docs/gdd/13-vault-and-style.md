# Vault and style

> Exported from the design doc as plain text (tables are column-aligned).

```text
The Vault is every player's home base: a private cave room that shows off their best gems,
each on a labelled pedestal, alongside their companions, trophies and auras. Gem-themed
outfits and a Signature Gem let players wear their best finds out in the world too.

The Vault

Getting there
    Each player's Vault door stands in Gem Plaza, showing their Signature Gem above it.
    Touch your own door to enter. Touch a friend's door, or pick them from the friends list,
    to visit theirs.
    Each Vault is its own private room, so it can be as large and detailed as players make it.

Gem storage
The backpack is only for the current mining trip. Gems you want to keep live in your
Vault's storage, so players never have to sell something special just to make room.

    Send to Vault: from the backpack, any gem can be sent straight to storage from
    anywhere, with no walking needed. Auto-sell's keep-best rules send kept gems here
    automatically.
    Storage chests: players start with room for 500 kept gems. Chest upgrades (cash)
    and milestones raise it to 25,000.
    Sorted shelves: storage can be sorted by tier, cave, value, size, quality, mutation or
    newest, and searched by name.
    Everything in one place: stored gems can be displayed, socketed, used at the Forge
    or Bench, fed to companions or sold, all from the storage screen.
    The storage chests are physical in the Vault room and fill up with visible gems as
    storage grows, so a big collection looks big.

Your Vault as home
The Vault is a player's own space next to the shared Gem Plaza: the plaza is for buying,
upgrading and meeting people, and the Vault is where everything a player owns lives and
is shown off. Players can set the Vault as their spawn point instead of the plaza, and a HUD
button teleports them home from anywhere.

Gem pedestals
Pedestals are the heart of the Vault. Each one holds a single gem at full size, with a label
plate in front of it.

 The label shows           Example

 Full name                 Huge Radiant Frozen Sapphire

 Odds of that exact find   1 in 2,350,000

 Where and when            Frostbite Depths, layer 4, 12 March

 Event or secret note      Found during a Blood Moon

    Players start with 5 pedestals and earn up to 50 through Vault upgrades (cash) and
    collection milestones.
    Best-of mode fills the pedestals automatically with your most valuable or rarest gems.
    Players can also place gems by hand.
    A displayed gem is locked: it cannot be sold, ground or fused until it is taken off the
    pedestal.
    Legendary and better gems get a glass case, rotating light and their tier's sound when
    a visitor walks up.

Companion habitat
Companions not equipped roam the Vault with name tags showing their level, plus a gold
sparkle for shinies and a rainbow trail for Rainbow forms. The expedition board is here too,
so players send companions on trips from home.

Walls and rooms
    Trophy wall: Guardian trophies, cave set trophies, the Golden Duck shelf and a case
    for secret gems.
    Aura gallery: every aura you own on a display stand.
    Wardrobe: your gem outfits on mannequins.
    Vault workshop: a drone plot and a Geode Station, so home is useful as well as
    decorative.
    Room themes: each cave you fully discover unlocks a room theme (crystal, lava, ice,
    coral, void and more), and Vault size upgrades add new rooms.

Vault score
Each Vault gets a score from the rarity and value of its displayed gems, trophies and
auras. A Vault leaderboard in Gem Plaza lists the top Vaults so players can visit them.
Visitors can like a Vault, and likes give the owner a small Prism reward, capped per day.

Signature Gem
Every player picks one gem they have found as their Signature Gem. By default it is their
rarest find.

    It tints their character's glow and pickaxe trail in that gem's colour.
    It appears on leaderboards, their Vault door and their find cards. Nothing floats
    above the player's head; finds show as a pop-up at the broken rock (FIND_POPUP).

Gem outfits (Gemwear)
Every gem has a matching outfit. Wearing a Ruby set tells everyone you have mined a lot
of Rubies; wearing a Celestial set tells them something much bigger. Outfits are cosmetic
only.

 Piece                Unlocks when you

 Helmet               Find the gem

 Gloves               Reach the Silver mastery star for it (100 found)

 Cape or vest         Reach the Gold mastery star (1,000 found)

 Pickaxe skin         Find one of Radiant quality or better

 Mutation recolour    Find it with a mutation; a Frozen Ruby, for example,
                      unlocks an icy version of the Ruby set

To keep the art workload sensible, each tier has one base outfit design, and each gem's
set recolours it with that gem's colour and adds its tier's effects. That gives 98 sets from 9
designs. Mixing pieces from different sets is allowed, so players can build their own look.
```
