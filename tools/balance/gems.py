"""Exact gem list (mirrors the Gems tab). (name, tier, home cave 1-12)."""
GEMS = [
    ("Quartz", "Common", 1), ("Calcite", "Common", 1), ("Agate", "Common", 1), ("Tiger's Eye", "Common", 1),
    ("Amethyst", "Uncommon", 1), ("Citrine", "Uncommon", 1), ("Topaz", "Rare", 1),
    ("Jasper", "Common", 2), ("Hematite", "Common", 2), ("Peridot", "Uncommon", 2), ("Malachite", "Uncommon", 2),
    ("Moonstone", "Rare", 2), ("Aquamarine", "Rare", 2),
    ("Fluorite", "Common", 3), ("Selenite", "Common", 3), ("Garnet", "Uncommon", 3), ("Lapis Lazuli", "Uncommon", 3),
    ("Opal", "Rare", 3), ("Iolite", "Rare", 3), ("Sapphire", "Epic", 3), ("Prism Quartz", "Epic", 3),
    ("Obsidian", "Common", 4), ("Basalt Glass", "Common", 4), ("Carnelian", "Uncommon", 4), ("Fire Agate", "Uncommon", 4),
    ("Sunstone", "Rare", 4), ("Ruby", "Epic", 4), ("Spinel", "Epic", 4), ("Magmaheart", "Legendary", 4),
    ("Ice Quartz", "Common", 5), ("Blue Lace Agate", "Uncommon", 5), ("Kyanite", "Rare", 5), ("Zircon", "Rare", 5),
    ("Tanzanite", "Epic", 5), ("Diamond", "Legendary", 5), ("Glacier Pearl", "Legendary", 5),
    ("Coral Stone", "Common", 6), ("Turquoise", "Uncommon", 6), ("Tourmaline", "Rare", 6), ("Emerald", "Epic", 6),
    ("Abyss Pearl", "Epic", 6), ("Black Opal", "Legendary", 6), ("Paraiba Tourmaline", "Legendary", 6),
    ("Bloodstone", "Common", 7), ("Smoky Quartz", "Uncommon", 7), ("Chrysoberyl", "Rare", 7), ("Alexandrite", "Epic", 7),
    ("Imperial Topaz", "Epic", 7), ("Demantoid", "Legendary", 7), ("Painite", "Mythic", 7), ("Ghostlight", "Mythic", 7),
    ("Glowcap Crystal", "Common", 8), ("Prehnite", "Uncommon", 8), ("Sporeglass", "Rare", 8), ("Jadeite", "Epic", 8),
    ("Imperial Jade", "Legendary", 8), ("Red Beryl", "Mythic", 8), ("Benitoite", "Mythic", 8),
    ("Ember Shard", "Common", 9), ("Gold Nugget", "Uncommon", 9), ("Fire Opal", "Rare", 9), ("Dragonscale Ruby", "Epic", 9),
    ("Padparadscha", "Legendary", 9), ("Musgravite", "Mythic", 9), ("Dragon's Eye", "Exotic", 9), ("Emberheart", "Exotic", 9),
    ("Void Pebble", "Common", 10), ("Shadow Quartz", "Uncommon", 10), ("Nullstone", "Rare", 10), ("Riftglass", "Epic", 10),
    ("Eclipse Diamond", "Legendary", 10), ("Taaffeite", "Mythic", 10), ("Grandidierite", "Mythic", 10),
    ("Voidglass", "Exotic", 10), ("Stormglass", "Exotic", 10),
    ("Meteorite Chip", "Common", 11), ("Moldavite", "Uncommon", 11), ("Tektite", "Rare", 11),
    ("Starlight Sapphire", "Epic", 11), ("Comet Diamond", "Legendary", 11), ("Nebula Opal", "Mythic", 11),
    ("Starfall Shard", "Exotic", 11), ("Frostmoon Pearl", "Exotic", 11), ("Sunstone Crown", "Divine", 11),
    ("Aurora Prism", "Divine", 11),
    ("Core Ember", "Common", 12), ("Magma Pearl", "Uncommon", 12), ("Primal Garnet", "Rare", 12),
    ("Worldroot Emerald", "Epic", 12), ("Titan's Diamond", "Legendary", 12), ("Ancient Painite", "Mythic", 12),
    ("Leviathan Scale", "Exotic", 12), ("Phoenix Tear", "Divine", 12), ("Titan's Core", "Divine", 12),
    ("Leviathan Pearl", "Divine", 12), ("Heartstone of the Deep", "Celestial", 12), ("Genesis Crystal", "Celestial", 12),
    ("The Last Star", "Celestial", 12),
]
TIER_ORDER = ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Exotic", "Divine", "Celestial"]


def by_cave_tier():
    d = {}
    for name, tier, cave in GEMS:
        d.setdefault((cave, tier), []).append(name)
    return d


if __name__ == "__main__":
    print("total gems", len(GEMS))
    names = [g[0] for g in GEMS]
    assert len(names) == len(set(names)), "duplicate gem names"
    for t in TIER_ORDER:
        print(t, sum(1 for g in GEMS if g[1] == t))
    for c in range(1, 13):
        print("cave", c, sum(1 for g in GEMS if g[2] == c))
