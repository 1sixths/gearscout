-- GearScout season data. Everything tuneable lives here so a new season is a data swap.
-- Season: Midnight Season 2 (patch 12.1.x). Item levels gathered from Icy Veins, Method,
-- and Warcraft Wiki in Dec 2026. Values marked approx = true are best guesses: verify in game.
-- mins = estimated minutes per run INCLUDING travel / group forming. Tune these to your own pace.
-- minIlvl = equipped ilvl at which the content is comfortable (not the hard requirement).
-- drops = expected items per run for YOU (personal loot share).

local ADDON, ns = ...

ns.Data = {
  season = "Midnight Season 2 (12.1.x)",
  ilvlSlots = 16,
  ilvlSlack = 5, -- content is suggested from (minIlvl - slack); /gsc slack <n> to change

  -- Queue / group-forming minutes added on top of run time, by the role you'll play there.
  -- finder = Dungeon Finder / Raid Finder queue; premade = forming a group in the Group Finder.
  queueMins = {
    finder  = { TANK = 2, HEALER = 3, DAMAGER = 12 },
    premade = { TANK = 3, HEALER = 4, DAMAGER = 12 },
  }, -- slots that make up average item level (2H weapons count twice)

  -- Fallback Great Vault thresholds if the API returns nothing (raid / dungeons / world)
  vaultThresholds = { raid = { 2, 4, 6 }, dungeon = { 1, 4, 8 }, world = { 2, 4, 8 } },
  vaultFallbackIlvl = { raid = 292, dungeon = 289, world = 279 },

  -- Delves. End-of-run loot needs a Bountiful delve + Restored Coffer Key. Loot caps at T8.
  -- Regular (non-bountiful) delves still count for the World vault row.
  delves = {
    { tier = 1,  loot = 266, vault = 279, minIlvl = 0,   mins = 10 },
    { tier = 2,  loot = 269, vault = 282, minIlvl = 262, mins = 10 },
    { tier = 3,  loot = 272, vault = 285, minIlvl = 266, mins = 11 },
    { tier = 4,  loot = 276, vault = 289, minIlvl = 270, mins = 12 },
    { tier = 5,  loot = 279, vault = 292, minIlvl = 274, mins = 13 },
    { tier = 6,  loot = 282, vault = 298, minIlvl = 278, mins = 14 },
    { tier = 7,  loot = 292, vault = 302, minIlvl = 283, mins = 15 },
    { tier = 8,  loot = 295, vault = 305, minIlvl = 288, mins = 16 },
    { tier = 11, loot = 295, vault = 305, minIlvl = 308, mins = 22,
      note = "T11 is optional: same gear and Vault reward as T8, plus Hero crests and an Ascendant Venomstone from a Bountiful one." },
  },

  -- Prey hunts. End-of-hunt loot is limited to 2 per week per difficulty.
  -- With the default slack of 5, Nightmare starts at 275 (265 for tanks): estimates agreed with Sam.
  prey = {
    { key = "normal",    label = "Prey (Normal)",    loot = 266, vault = 279, minIlvl = 0,   mins = 12, lootLimit = 2 },
    { key = "hard",      label = "Prey (Hard)",      loot = 279, vault = 292, minIlvl = 262, tankIlvl = 255, mins = 15, lootLimit = 2 },
    { key = "nightmare", label = "Prey (Nightmare)", loot = 292, vault = 305, minIlvl = 280, tankIlvl = 270, mins = 20, lootLimit = 2 },
  },
  preyShards = 75,
  -- Fastest way through a Hard or Nightmare hunt (the tracker shows the first three).
  preySteps = {
    "Go to the \"Prey:\" world quest on your map: its traps are clustered there",
    "Disarm traps and click the red Anguish on the way; finish the world quest if you still need progress",
    "Keep looted traps for ambushes: using one on your target makes it flee",
    "Loot the Anguish it leaves behind after an ambush",
    "Nightmare: an Afflicted Soul (Tier 6+ Bountiful Delves; under Tier 8 DON'T USE YOUR KEY) speeds up the hunt and adds a Champion item once a week",
  },

  -- Ritual Sites: World-row vault credit only (loot not modelled).
  ritualSites = {
    { tier = 1, vault = 292, minIlvl = 280, mins = 15, approx = true },
    { tier = 2, vault = 295, minIlvl = 286, mins = 15, approx = true },
    { tier = 3, vault = 302, minIlvl = 292, mins = 16, approx = true },
    { tier = 4, vault = 308, minIlvl = 298, mins = 17, approx = true },
    { tier = 5, vault = 315, minIlvl = 306, mins = 18, approx = true },
  },

  dungeons = {
    { key = "heroic", label = "Heroic dungeon (random queue)", loot = 276, vault = 289, minIlvl = 260, mins = 18,
      queue = "finder", drops = 0.8, group = true, approx = true },
    { key = "m0", label = "Mythic 0 dungeon", loot = 292, vault = 302, minIlvl = 280, mins = 22,
      queue = "premade", drops = 0.8, group = true, note = "Daily lockout per dungeon. Needs a premade group." },
  },

  -- Mythic+ (end-of-run loot / vault). Group forming time included in mins.
  keystoneDrops = 0.4,
  keystoneQueue = "premade", -- keystone mins below exclude group forming
  keystones = {
    { level = 2,  loot = 295, vault = 305, minIlvl = 288, mins = 25 },
    { level = 4,  loot = 298, vault = 308, minIlvl = 294, mins = 26 },
    { level = 5,  loot = 302, vault = 308, minIlvl = 297, mins = 27 },
    { level = 6,  loot = 305, vault = 311, minIlvl = 300, mins = 28 },
    { level = 7,  loot = 305, vault = 315, minIlvl = 303, mins = 28 },
    { level = 8,  loot = 308, vault = 315, minIlvl = 306, mins = 30 },
    { level = 9,  loot = 308, vault = 315, minIlvl = 309, mins = 31, note = "Myth crests start at +9." },
    { level = 10, loot = 311, vault = 318, minIlvl = 312, mins = 32,
      note = "+10 and higher also awards an Ascendant Venomstone." },
  },

  raid = {
    name = "The Venomous Abyss",
    bosses = 8,
    bossTier = { 1, 2, 2, 3, 3, 3, 4, 4 }, -- which loot column each boss uses
    difficulties = {
      { key = "lfr",    label = "Raid Finder", diffID = 17, minIlvl = 276, loot = { 279, 282, 285, 289 }, vault = 292, minsPerBoss = 9, queue = "finder", queueShare = 0.5, drops = 0.2 },
      { key = "normal", label = "Normal raid", diffID = 14, minIlvl = 288, loot = { 292, 295, 298, 302 }, vault = 305, minsPerBoss = 17, queue = "premade", queueShare = 0.25, drops = 0.2 },
      { key = "heroic", label = "Heroic raid", diffID = 15, minIlvl = 302, loot = { 305, 308, 311, 315 }, vault = 318, minsPerBoss = 22, queue = "premade", queueShare = 0.25, drops = 0.2 },
      { key = "mythic", label = "Mythic raid", diffID = 16, minIlvl = 316, loot = { 318, 321, 324, 344 }, vault = 334, minsPerBoss = 30, drops = 0.2 },
    },
  },

  -- Weekly activity caches: first two each week contain Veteran gear.
  caches = { label = "Weekly pinnacle caches", loot = 279, count = 2, mins = 20, approx = true },

  keys = {
    minTier = 8, -- never suggest spending a key below this tier: the chest gets better up to here
    shardsPerKey = 100,
    weeklyShardCap = 600,
    shardCurrencyName = "Coffer Key Shard",
    keyCurrencyName = "Restored Coffer Key",
    -- Shard sources, best rate wins. Prey shards are credited on the Prey task instead.
    sources = {
      { label = "Rare elites on a flying loop", shards = 50,  mins = 4,  approx = true },
      { label = "World quests that reward shards", shards = 30, mins = 4, approx = true },
      { label = "Weekly quests / special assignments", shards = 100, mins = 20, approx = true },
    },
    vendorNote = "Delver's Journey rank 6: buy 2 keys/week from Naleidea Rivergleam (outside the shard cap).",
  },
}

-- Weekly reward tracking (filled in after running /gsc log in game).
-- trackTriggers.quests: [questID] = "prey_nightmare" etc.; items: [cacheItemID] = "caches"
-- trackFlagQuests: hidden weekly quests that flag a gear reward, e.g. prey_nightmare = { id1, id2 }
ns.Data.trackTriggers = { quests = {}, items = {} }
ns.Data.trackFlagQuests = {}
