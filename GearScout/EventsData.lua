local ADDON, ns = ...
ns.Data = ns.Data or {}

-- Midnight Season 2 (12.1.x) weekly events / tier / renown / catch-up data. Compiled 2026-12-07.
-- Sources: warcraft.wiki.gg, Method.gg, Icy Veins, Blizzard news. Wowhead pages were unreachable
-- from the research tool (empty responses), so quest IDs come only from warcraft.wiki.gg pages
-- (which embed Wowhead/WoWDB links) or from Wowhead URLs surfaced in search results.
-- nil / {} = not found. approx = true means a value is estimated or a source was ambiguous.
-- mins = typical minutes including travel (my estimates, tune in game).
-- Common caches: pinnacle caches hold ~1,800 gold, 100 Voidlight Marl, Coffer Key Shards, and
-- 20 Veteran Mistcrest; the first two earned each week also hold a Veteran-track piece.
-- Source: https://warcraft.wiki.gg/wiki/Apex_Cache , https://warcraft.wiki.gg/wiki/Victorious_Stormarion_Pinnacle_Cache

local PINNACLE_NOTE = "Pinnacle cache: first two earned each week contain 1 Veteran-track item."

ns.Data.events = {
  -- Vaults of Atal'Utek (Coiled Isle). Warleader Abdumati weekly = "Purging the Vaults" (own entry below).
  -- Ancient Foe: one of Congealed Malice / Susarikk / Khu'tulak spawns per week; must be killed within 10 min.
  -- Source: https://warcraft.wiki.gg/wiki/Temple_Patrol
  { key = "vaults", label = "Vaults of Atal'Utek", zone = "Coiled Isle", mins = 25, group = true,
    questIDs = {}, -- no weekly quest ID found for the Ancient Foe kill itself
    cacheItemIDs = {}, cacheNames = { "Venom-Drenched Sack" },
    gear = { ilvl = 279, note = "Venom-Drenched Sack (Ancient Foe) has Veteran-track gear; ilvl not stated by source (Veteran 1/6 = 279). First weekly kill also drops a Venom-Cursed Fragment (2 fragments = Champion-track piece, counts for Great Vault and tier 4pc per Method).", firstTwoOnly = false },
    shards = 0, crests = { crest = "champion", amount = 10 },
    other = "200 Corrosive Coins + Corrosive Soul + Venom-Cursed Fragment (first kill of the week).", approx = true,
    source = "https://warcraft.wiki.gg/wiki/Temple_Patrol" },

  -- Purging the Vaults: quest 95520 (warcraft.wiki.gg), weekly meta quest, level 90, counts as Tier 7 World Activity.
  -- Source: https://warcraft.wiki.gg/wiki/Purging_the_Vaults
  { key = "purging", label = "Purging the Vaults", zone = "Coiled Isle", mins = 20, group = false,
    questIDs = { 95520 },
    cacheItemIDs = {}, cacheNames = {},
    gear = { ilvl = nil, note = "No gear directly. Trovehunter's Bounty map: Hidden Trove in a Tier 8+ Delve can give Hero-track (305) gear.", firstTwoOnly = false },
    shards = 125, crests = nil,
    other = "Trovehunter's Bounty, 2 Corrosive Soul; counts as a Tier 7 World Activity for the Great Vault. Suggested group of 3 (not required).", approx = false,
    source = "https://warcraft.wiki.gg/wiki/Purging_the_Vaults" },

  -- Saltheril's Soiree: weekly "Fortify the Runestones: <faction>" -> Surplus Bag of Party Favors (pinnacle cache).
  -- Quest IDs 90573 Magisters, 90574 Blood Knights, 90575 Farstriders, 90576 Shades of the Row (Wowhead URLs from search).
  -- Source: https://warcraft.wiki.gg/wiki/Fortify_the_Runestones:_Magisters , https://warcraft.wiki.gg/wiki/Saltheril%27s_Soiree
  { key = "soiree", label = "Saltheril's Soiree", zone = "Eversong Woods", mins = 20, group = false,
    questIDs = { 90573, 90574, 90575, 90576 },
    cacheItemIDs = {}, cacheNames = { "Surplus Bag of Party Favors" },
    gear = { ilvl = 279, note = PINNACLE_NOTE .. " Veteran ilvl not stated by source (Veteran 1/6 = 279).", firstTwoOnly = true },
    shards = nil, crests = { crest = "veteran", amount = 20 },
    other = "Wiki types the Fortify quest Weekly Group (5) though the event is public; also Favor of the Court (3 Saltheril's Favor). Renown 9 Silvermoon Court helm quest.", approx = true,
    source = "https://warcraft.wiki.gg/wiki/Fortify_the_Runestones:_Magisters" },

  -- Abundance: weekly "Abundant Offerings" (wiki) / "Weekly: Abundance" (Icy Veins, 20,000 points) -> Overflowing Abundant Satchel + Pinnacle Cache.
  -- Quest ID not found. Source: https://warcraft.wiki.gg/wiki/Abundance , https://www.icy-veins.com/wow/midnight-world-events-guide
  { key = "abundance", label = "Abundance", zone = "Zul'Aman (Loaknit Den; cave rotates zones every 8h)", mins = 15, group = false,
    questIDs = {},
    cacheItemIDs = {}, cacheNames = { "Overflowing Abundant Satchel" },
    gear = { ilvl = 279, note = PINNACLE_NOTE .. " Veteran ilvl not stated by source.", firstTwoOnly = true },
    shards = nil, crests = { crest = "veteran", amount = 20 },
    other = "3-minute loot run; 1,000 Amani Tribe rep. Repeatable for Unalloyed Abundance vendor currency.", approx = true,
    source = "https://warcraft.wiki.gg/wiki/Abundance" },

  -- Legends of the Haranir: weekly "Lost Legends" (Icy Veins) -> Avid Learner's Supply Pack (Midnight Weekly Cache) + Pinnacle Cache (wiki).
  -- Account-wide lockout: one participation per week (2026-03-05 hotfix).
  -- Quest ID 93932 "Legendary Prosperity" (Hara'ti renown 8 belt quest, weekly per Icy Veins) is the closest known ID; unconfirmed as the event completion flag.
  -- Source: https://warcraft.wiki.gg/wiki/Legends_of_the_Haranir , https://www.icy-veins.com/wow/news/players-are-doing-world-events-for-champion-gear-in-midnight/
  { key = "haranir", label = "Legends of the Haranir", zone = "Harandar", mins = 15, group = false,
    questIDs = {}, -- 93932 (renown belt quest) unconfirmed as the weekly flag; left out
    cacheItemIDs = {}, cacheNames = { "Avid Learner's Supply Pack", "Pinnacle Cache" },
    gear = { ilvl = 279, note = PINNACLE_NOTE .. " Veteran ilvl not stated by source.", firstTwoOnly = true },
    shards = nil, crests = { crest = "veteran", amount = 20 },
    other = "Short relic scenario; 1,000 Hara'ti rep and a decor item. Renown 8 belt quest (Veteran).", approx = true,
    source = "https://warcraft.wiki.gg/wiki/Legends_of_the_Haranir" },

  -- Stormarion Assault (Voidstorm): runs every 30 min; 5 min setup + 3 waves. Weekly -> Victorious Stormarion Pinnacle Cache.
  -- Quest 93892 ("Midnight: Stormarion Assault", part of the Unity Against the Void meta; rewards Apex Cache per wiki) is the only ID found. Low confidence.
  -- Source: https://warcraft.wiki.gg/wiki/Victorious_Stormarion_Pinnacle_Cache , https://warcraft.wiki.gg/wiki/Midnight:_Stormarion_Assault
  { key = "stormarion", label = "Stormarion Assault", zone = "Voidstorm", mins = 15, group = false,
    questIDs = {}, -- 93892 may not be the pinnacle-cache weekly; left out
    cacheItemIDs = {}, cacheNames = { "Victorious Stormarion Pinnacle Cache" },
    gear = { ilvl = 279, note = PINNACLE_NOTE .. " Veteran ilvl not stated by source.", firstTwoOnly = true },
    shards = nil, crests = { crest = "veteran", amount = 20 },
    other = "Contents also: 5 Stormarion Core, mount/pet chances. Repeatable event; Singularity renown 7 trinket quest.", approx = true,
    source = "https://warcraft.wiki.gg/wiki/Victorious_Stormarion_Pinnacle_Cache" },

  -- Amani Abyss: no dedicated page or quest data retrievable (wiki page fetch failed; Icy Veins lists only "Abyss Anglers").
  -- Source: https://warcraft.wiki.gg/wiki/Midnight_Season_2
  { key = "amaniabyss", label = "Amani Abyss", zone = "Zul'Aman", mins = 15, group = false,
    questIDs = {},
    cacheItemIDs = {}, cacheNames = {},
    gear = { ilvl = nil, note = "Rewards not verified; listed as a Season 2 weekly activity on the wiki.", firstTwoOnly = true },
    shards = nil, crests = nil,
    other = "Unverified. Icy Veins' Zul'Aman coast event is Abyss Anglers (Angler Pearls).", approx = true,
    source = "https://warcraft.wiki.gg/wiki/Midnight_Season_2" },

  -- Special Assignments: complete 3 WQs in a zone -> unlock 1-2 Special Assignments, reward Fabled Veteran's Cache
  -- (Coiled Isle: Fabled Coiled Isle Veteran's Cache). Quest IDs / item IDs not found.
  -- Source: https://warcraft.wiki.gg/wiki/Special_Assignments
  { key = "special", label = "Special Assignments", zone = "Per zone (Eversong, Zul'Aman, Harandar, Voidstorm, Coiled Isle)", mins = 25, group = false,
    questIDs = {},
    cacheItemIDs = {}, cacheNames = { "Fabled Veteran's Cache", "Fabled Coiled Isle Veteran's Cache" },
    gear = { ilvl = 279, note = "Pinnacle cache rule applies (first two per week have Veteran gear). Ilvl not stated.", firstTwoOnly = true },
    shards = nil, crests = { crest = "veteran", amount = 20 },
    other = "Need 3 other world quests in the zone first. Only the cache rewards are listed.", approx = true,
    source = "https://warcraft.wiki.gg/wiki/Special_Assignments" },

  -- Apex Cache: reward of the weekly meta quests, handled by ns.Data.weeklies. Listed here only so it takes
  -- its share of the "first two caches hold gear" chance. Source: https://warcraft.wiki.gg/wiki/Apex_Cache
  { key = "apex", label = "Apex Cache", viaWeekly = true, questIDs = { 93744 },
    gear = { ilvl = 279, firstTwoOnly = true }, crests = { crest = "veteran", amount = 20 } },
}

-- Labyrinth of Kindo'jan: 12.1.5 mega-delve, 9 chambers, final Nemesis Kindo'jan. Source notes conflict (see below).
-- Source: https://warcraft.wiki.gg/wiki/Labyrinth_of_Kindo%27jan , https://www.method.gg/guides/the-labyrinth-of-kindojan-delve-guide-wow-midnight ,
--         https://www.icy-veins.com/wow/labyrinth-of-kindojan-delve-guide
ns.Data.labyrinth = {
  label = "Labyrinth of Kindo'jan",
  zone = "Eversong Woods (SE, near Zul'Aman border; quest starts at Tokka's Landing, Coiled Isle)",
  mins = 30,
  loot = { -- Delve tiers 1-11 recommended ilvl; loot assumed to follow normal Bountiful delve table (not directly confirmed).
    perTier = { [8] = 295, [11] = 295 }, note = "Bountiful Coffers use delve loot by tier; 3 Heroic Soul Fragments = random Hero 2/6 (308) delve piece; 3 Mythical Soul Fragments = Myth-track armor pick (Venerated Loa Armament); vendor Wah'du sells Myth 2/6 (321) for 3 Mythical Soul Fragments.",
    fragmentHero = 308 },
  vault = { counts = true, ilvl = nil, note = "Counts toward World vault row. Wiki: each chamber counts as its own delve; Method: 3 rooms = 1 delve, 9 rooms = 3 delves. Icy Veins: 3 chambers = 1 vault slot." },
  crests = nil, -- no crest rewards found
  keyRequired = true, -- Bountiful Coffer Keys open the coffers; entry itself needs no key (wiki)
  -- Wah'du's catch-up quests: 1 Mythical Soul Fragment each, 6 per character ever; 3 buy one Myth 2/6
  -- item of your choice. All six have been out since late Nov 2026. Sources disagree on weapons, so only
  -- armor, cloak, neck and rings are counted. https://warcraft.wiki.gg/wiki/Mythical_Soul_Fragment
  wahdu = { itemID = 285065, ilvl = 321, perItem = 3, total = 6, minIlvl = 288, mins = 15,
    slots = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 15 } },
  note = "Players 1-5; solo Tier 11 possible. Recommended ilvl by tier (Method): T1 170 ... T8 296, T11 309.",
  approx = true,
  source = "https://warcraft.wiki.gg/wiki/Labyrinth_of_Kindo%27jan",
}

-- Tier 36 (Venomous Abyss). Source: https://warcraft.wiki.gg/wiki/The_Venomous_Abyss , https://warcraft.wiki.gg/wiki/Tier_36
-- Catalyst: https://warcraft.wiki.gg/wiki/Venomblight_Manaflux
ns.Data.tier = {
  setBonusIlvlEquiv = { [2] = 4, [4] = 10 },
  tokenSlots = { [1] = "head", [3] = "shoulder", [5] = "chest", [7] = "legs", [10] = "hands" },
  bosses = {
    [1]  = { "The Twin Fangs" },
    [3]  = { "The Lost Explorers" },
    [5]  = { "Vashnik the Malignant" },
    [7]  = { "Sszorak" },
    [10] = { "Entombed Sentinels" },
  },
  omni = { boss = "Ula'tek", item = "Slumbering Coil Curio", note = "Any slot; hand in to Kirana in Silvermoon. Unique; ilvl follows difficulty killed on." },
  catalyst = { currencyName = "Venomblight Manaflux", currencyID = 3465,
    unboundID = 62871, -- "Midnight Season 2: Catalyst Unbound" (wowhead, warcraft.wiki.gg)
    note = "Accumulates 1 per two weeks (max 8); more drops (M+, Tidebound Grotto/Venomous Abyss bosses, Bountiful Delves, rated PvP) after the Catalyst Unbound feat." },
  -- Season 2 class set names (Tier 36). No source lists the numeric set IDs, so sets are matched by name
  -- on English clients. Season 1 sets (Tier 35) and any other set don't count.
  setNames = {
    "Baleful Grave-Knight's Crucible", "Abyssal Doomhound's Pursuit", "Bark of the Enigmatic Dreamwatcher",
    "Echo of Calamity", "Skulking Viper's Ambush", "Primal Leywarden's Attire", "Guile of the Monkey King",
    "Radiance of the Consecrated Flame", "Cosmic Penitent's Raiment", "Chosen Bloodslayer's Hexweave",
    "Ophidian Oracle's Prophecy", "Damned Necrolyte's Shattered Restraints", "Jade Warlord's Dominion",
  },
  source = "https://warcraft.wiki.gg/wiki/The_Venomous_Abyss",
}

-- Weekly meta quests from the Silvermoon hub. Quest IDs are from Sam's own testing log (2026-12-26);
-- Trailing Xal'atath: https://wowcosmos.com/quests/98172/ (one source says it runs every other week).
-- match = task ids (Lua patterns) that advance the quest; title = also required in the task's title.
local DELVES = { { "^delve$" }, { "^labyrinth" }, { "^vault_world", "Delve" }, { "^delve_regular$" } }
local DUNGEONS = { { "^dng_" }, { "^mplus" }, { "^vault_dungeon" } }
ns.Data.weeklies = {
  { key = "xal", id = 98172, name = "Trailing Xal'atath", npc = "Vereesa Windrunner", npcID = 270465, approx = true,
    reward = "a Spark of Tides and an Apex Cache", runs = 5, -- runs: rough guess for 100 Fading Voidwhispers
    how = "100 Fading Voidwhispers from Delves, dungeons, treasures and rares",
    match = { DELVES[1], DELVES[2], DELVES[3], DELVES[4], DUNGEONS[1], DUNGEONS[2], DUNGEONS[3] } },
  { key = "unity", id = 93744, name = "Unity Against the Void", npc = "Lady Liadrin", reward = "an Apex Cache",
    options = {
      { id = 93910, key = "prey", name = "Prey", match = { { "^prey_" }, { "^agmera_farm" }, { "^vault_world", "Prey" } } },
      { id = 93909, key = "delves", name = "Delves", match = DELVES },
      { id = 93911, key = "dungeons", name = "Dungeons", match = DUNGEONS },
      { id = 93766, key = "wq", name = "World Quests", match = { { "^wq_" } } },
      { id = 93912, name = "Raid", match = { { "^raid_" }, { "^vault_raid" } } },
      { id = 93892, name = "Stormarion Assault", match = { { "^event_stormarion" } } },
      { id = 93890, name = "Abundance", match = { { "^event_abundance" } } },
      { id = 93889, name = "Saltheril's Soiree", match = { { "^event_soiree" } } },
      { id = 98232, name = "Vaults of Atal'Utek", match = { { "^event_vaults" } } },
      { id = 95843, name = "Ritual Sites", match = { { "^vault_world", "Ritual" } } },
      { id = 95842, name = "Void Assaults" }, { id = 93913, name = "World Boss" }, { id = 93769, name = "Housing" },
      { id = 96727, name = "Offworld Showdowns" }, { id = 93767, name = "Arcantina" }, { id = 94457, name = "Battlegrounds" },
    } },
}
ns.Data.nightmarishTask = 94446 -- "A Nightmarish Task": rewarded a Scalebound Herald's Flute in Sam's log

-- Outdoor maps to search for world quests and delves wherever you are: Silvermoon, Eversong Woods, Zul'Aman,
-- Harandar, Voidstorm, Coiled Isle. Searching only from your own zone loses the others.
-- https://www.icy-veins.com/wow/midnight-skyriding-glyphs
ns.Data.worldQuestMaps = { 2393, 2395, 2437, 2413, 2405, 2512 }

-- Task id (or prefix ending in "_") -> { map, x, y, name }. Only places with a source; tasks without one get
-- no waypoint button. Silvermoon: https://www.wowhead.com/guide/midnight/silvermoon-city-hub-zones-maps-locations-rewards
-- Events: https://www.wowhead.com/guide/midnight/world-and-zone-events-locations-rewards
-- Not found: Warleader Abdumati. Abundance moves between zones.
ns.Data.waypoints = {
  weekly_          = { 2393, 49.0, 64.6, "Vereesa Windrunner and Lady Liadrin" }, -- wiki, wowcosmos
  spend_crests     = { 2393, 48.3, 61.7, "Cuzolth (item upgrades)" },
  trade_           = { 2393, 48.3, 61.7, "Vaskarn (crest trades)" },
  tier_catalyst    = { 2393, 40.2, 64.8, "Catalyst" },
  vault_loot       = { 2393, 50.2, 66.2, "Great Vault" },
  prey             = { 2393, 55.0, 63.4, "Astalor Bloodsworn (Prey)" },
  agmera_buy       = { 2393, 42.2, 58.7, "Agmera" },
  info_talebound   = { 2393, 49.4, 65.5, "Traveling Raven" },
  catchup_1        = { 2393, 48.1, 49.2, "Maren Silverwing" },
  labyrinth        = { 2395, 63.0, 72.3, "Labyrinth of Kindo'jan" }, -- altgearer.com
  labyrinth_myth   = { 2395, 63.0, 72.3, "Wah'du, Labyrinth of Kindo'jan" },
  aztarec          = { 2512, 51.2, 30.7, "Venomfall Deeps" },
  event_soiree     = { 2395, 43.3, 47.5, "Saltheril's Haven" },
  event_stormarion = { 2405, 26.4, 67.6, "Stormarion Assault" },
  event_haranir    = { 2413, 54.2, 53.0, "Legends of the Haranir" },
  renown_1         = { 2512, 58.8, 46.0, "Jan'sari the Watchful" },
  renown_3         = { 2395, 43.3, 47.5, "Saltheril's Haven" },
  renown_4         = { 2413, 54.2, 53.0, "Legends of the Haranir" },
  renown_5         = { 2405, 26.4, 67.6, "Stormarion Assault" },
  raid_normal      = { 2509, 47.2, 21.7, "The Venomous Abyss" },
  raid_heroic      = { 2509, 47.2, 21.7, "The Venomous Abyss" },
  raid_mythic      = { 2509, 47.2, 21.7, "The Venomous Abyss" },
}

-- Renown gear: Champion bracers from the new faction; the four older items are Veteran in Season 2
-- (they stop at 295) and each needs a quest tied to that faction's weekly event. Shown only once the
-- renown is reached; low priority. mins includes the event.
-- Source: https://www.icy-veins.com/wow/news/players-are-picking-up-four-easy-gear-upgrades-in-midnight-season-2/ ,
--         https://www.method.gg/guides/how-to-gear-fast-and-reach-item-level-335-in-wow-midnight-season-2
ns.Data.renownGear = {
  { faction = "Zul'jarra's Forces",  renown = 9, invSlot = 9,  track = "Champion", ilvl = 292, mins = 10, how = "Quest from Jan'sari at Tokka's Landing" },
  { faction = "Amani Tribe",         renown = 9, invSlot = 2,  track = "Veteran",  ilvl = 279, mins = 25, how = "Quest: take part in Abundance" },
  { faction = "Silvermoon Court",    renown = 9, invSlot = 1,  track = "Veteran",  ilvl = 279, mins = 30, how = "Quest: complete Saltheril's Soiree" },
  { faction = "Hara'ti",             renown = 8, invSlot = 6,  track = "Veteran",  ilvl = 279, mins = 25, how = "Quest: find a relic in Legends of the Haranir" },
  { faction = "The Singularity",     renown = 7, invSlot = 13, track = "Veteran",  ilvl = 279, mins = 25, how = "Quest: win a Stormarion Assault" },
}

-- Agmera (Silvermoon 42.2, 58.6) sells a Warbound box with one random Champion 1/6 item.
-- Marl per random Nightmare hunt: https://www.method.gg/guides/new-and-best-ways-to-farm-voidlight-marl-in-midnight-patch-12-0-5
-- (from patch 12.0.5: verify in Season 2). Currency ID: https://warcraft.wiki.gg/wiki/Voidlight_Marl
ns.Data.agmera = { currencyID = 3316, cost = 750, ilvl = 292, perHunt = 200 }

-- Azta'rec, the season's boss delve. Crests are one time per character; group kills count.
-- Sources: https://www.icy-veins.com/wow/aztarec-delve-guide ,
--   https://www.icy-veins.com/wow/news/this-delve-boss-ignores-the-weekly-crest-cap-in-midnight-season-2/
-- hardID = "Purging the Poison" (??). "My Venomous Nemesis" (either difficulty) has no confirmed ID, so
-- it is matched by name among the achievements next to it.
ns.Data.aztarec = { hardID = 63332, anyName = "My Venomous Nemesis", idFrom = 63325, idTo = 63340,
  easy = { minIlvl = 290, mins = 12, hero = 30 }, hard = { minIlvl = 308, mins = 20, hero = 30, myth = 30 } }

-- Talebound caches from the Traveling Raven: once per Warband. IDs from ptr.wowdb.com.
ns.Data.talebound = {
  { id = 64423, text = "Finish any story on Normal: Champion cache", ilvl = 292 },
  { id = 64424, text = "Finish any story on Veteran: Hero cache", ilvl = 305 },
  { id = 64425, text = "Finish any story on Heroic: Hero cache", ilvl = 305 },
}

-- Queue requirements. Source: https://warcraft.wiki.gg/wiki/Midnight_Season_2
ns.Data.queueRequirements = { lfrIlvl = 276, heroicDungeonIlvl = 266, m0Ilvl = nil }

-- Catch-up gear for a fresh 90. World quest reward ilvl for Season 2 was not found in any source.
-- Source: https://www.method.gg/guides/gear-item-level-from-raid-bosses-and-mythic-dungeons-in-wow-midnight-season-2 ,
--         https://www.method.gg/guides/how-to-gear-fast-and-reach-item-level-335-in-wow-midnight-season-2 , https://warcraft.wiki.gg/wiki/Midnight_Season_2
ns.Data.catchUp = {
  { label = "Cache of Void-Touched Armaments", ilvl = 279, how = "Maren Silverwing, Silvermoon: 500 Field Accolades = random Veteran item, 750 = chosen slot.", mins = 20 },
  { label = "Trovehunter's Bounty delve", ilvl = 305, how = "Purging the Vaults weekly; Tier 8+ Delve gives one Hero-track item (305+).", mins = 15 },
}
