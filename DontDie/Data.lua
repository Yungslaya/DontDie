-- Don't Die: facts the addon looks up. Lists only, no logic.
local _, DD = ...

-- Mobs that killed the most players on Classic Hardcore realms, with the levels most of those players were.
-- name = { zone, lowest level, highest level }
DD.KILLERS = {
    ["Kobold Miner"] = { "Elwynn Forest", 5, 7 },
    ["Kobold Tunneler"] = { "Elwynn Forest", 5, 7 },
    ["Murloc Streamrunner"] = { "Elwynn Forest", 6, 8 },
    ["Porcine Entourage"] = { "Elwynn Forest", 7, 10 },
    ["Riverpaw Outrunner"] = { "Elwynn Forest", 7, 12 },
    ["Murloc Forager"] = { "Elwynn Forest", 8, 11 },
    ["Murloc Lurker"] = { "Elwynn Forest", 8, 11 },
    ["Hogger"] = { "Elwynn Forest", 8, 13 },
    ["Wendigo"] = { "Dun Morogh", 6, 7 },
    ["Leper Gnome"] = { "Dun Morogh", 7, 10 },
    ["Rockjaw Bonesnapper"] = { "Dun Morogh", 9, 12 },
    ["Lord Melenas"] = { "Teldrassil", 7, 9 },
    ["Burning Blade Apprentice"] = { "Durotar", 9, 13 },
    ["Gazz'uz"] = { "Durotar", 10, 14 },
    ["Voidwalker Minion"] = { "Durotar", 10, 18 },
    ["Snagglespear"] = { "Mulgore", 6, 7 },
    ["Rotting Ancestor"] = { "Tirisfal Glades", 5, 13 },
    ["Defias Trapper"] = { "Westfall", 11, 15 },
    ["Harvest Watcher"] = { "Westfall", 11, 15 },
    ["Defias Pillager"] = { "Westfall", 13, 17 },
    ["Defias Looter"] = { "Westfall", 13, 18 },
    ["Murloc Tidehunter"] = { "Westfall", 16, 20 },
    ["Stonesplinter Scout"] = { "Loch Modan", 10, 15 },
    ["Stonesplinter Seer"] = { "Loch Modan", 13, 17 },
    ["Greymist Coastrunner"] = { "Darkshore", 11, 16 },
    ["Son of Arugal"] = { "Silverpine Forest", 12, 15 },
    ["Hecklefang Hyena"] = { "The Barrens", 7, 17 },
    ["Kolkar Invader"] = { "The Barrens", 13, 20 },
    ["Sunscale Scytheclaw"] = { "The Barrens", 14, 19 },
    ["Black Dragon Whelp"] = { "Redridge Mountains", 16, 20 },
    ["Blackrock Outrunner"] = { "Redridge Mountains", 18, 24 },
    ["Besseleth"] = { "Stonetalon Mountains", 19, 27 },
    ["Befouled Water Elemental"] = { "Ashenvale", 20, 29 },
    ["Tarren Mill Deathguard"] = { "Hillsbrad Foothills", 23, 34 },
    ["Scalding Elemental"] = { "Thousand Needles", 28, 34 },
    ["Witherbark Headhunter"] = { "Arathi Highlands", 30, 42 },
    ["Dalaran Shield Guard"] = { "Alterac Mountains", 31, 40 },
    ["Undead Ravager"] = { "Desolace", 33, 42 },
}

-- What each class can use to live or get away in a fight. Only the ones in your spellbook are shown,
-- and one you can't use right now (no shield, wrong form, no mana) is faded.
DD.ESCAPES = {
    WARRIOR = { "Shield Wall", "Last Stand", "Piercing Howl", "Hamstring", "Intimidating Shout" },
    PALADIN = { "Divine Shield", "Lay on Hands", "Divine Protection", "Blessing of Protection", "Hammer of Justice" },
    HUNTER = { "Feign Death", "Scatter Shot", "Concussive Shot" },
    ROGUE = { "Vanish", "Evasion", "Sprint", "Blind", "Gouge" },
    PRIEST = { "Power Word: Shield", "Desperate Prayer", "Psychic Scream" },
    SHAMAN = { "Earthbind Totem", "Stoneclaw Totem", "Frost Shock", "Nature's Swiftness" },
    MAGE = { "Ice Block", "Frost Nova", "Blink", "Ice Barrier", "Cone of Cold" },
    WARLOCK = { "Death Coil", "Howl of Terror", "Fear" },
    DRUID = { "Barkskin", "Nature's Grasp", "Dash", "Entangling Roots" },
}
-- Feared mobs run and can bring friends. Not shown in dungeons.
DD.FEARS = { ["Intimidating Shout"] = true, ["Psychic Scream"] = true, ["Howl of Terror"] = true, ["Fear"] = true }
DD.RACIALS = { "War Stomp", "Stoneform", "Escape Artist" }

-- Healing potions, best first: { item, level needed }
DD.POTIONS = {
    { 13446, 45 }, { 223913, 40 }, { 3928, 35 }, { 18839, 35 }, { 288896, 1 }, { 1710, 21 }, { 223914, 20 }, { 287977, 1 },
    { 929, 12 }, { 268883, 12 }, { 4596, 5 }, { 858, 3 }, { 268882, 3 }, { 287967, 1 }, { 118, 1 }, { 268881, 1 }, { 287966, 1 },
}
DD.HEALTHSTONES = { 9421, 19012, 19013, 5510, 19010, 19011, 5509, 19008, 19009, 5511, 19006, 19007, 5512, 19004, 19005 }
DD.BANDAGES = { 232433, 14530, 14529, 8545, 8544, 6451, 6450, 3531, 3530, 2581, 1251 }
