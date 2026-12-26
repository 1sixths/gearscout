local ADDON, ns = ...
ns.Data = ns.Data or {}

-- Midnight Season 2 (patch 12.1.x) gear-upgrade crest data. Compiled 2026-12-07.
-- Sources: Icy Veins (mistcrests news + gear upgrading guide), Method.gg (upgrade tracks,
-- mistcrests-from-M+-and-raid), warcraft.wiki.gg (*_Mistcrest, Midnight_Season_2), conquestcapped.com.
-- Values marked approx = true are estimates; nil = not found in any source.
ns.Data.crests = {
  -- Icy Veins news: "Each upgrade costs a fixed 20 crests" (rank 1 free; 2..6 cost 20 each = 100 per track).
  -- (Early 12.1 scaling costs were called a bug by Blizzard.) A small gold cost also applies (amount unknown).
  costPerRank = 20,
  -- Half price on a track once ANOTHER character in the Warband has its "of the Mist" achievement.
  -- (The character that earned it has every slot at that track's cap, so its ranks are free anyway.)
  discountCost = 10,
  -- IDs from warcraft.wiki.gg / wowdb external links (checked 2026-12-26; they are NOT consecutive).
  achievements = { adventurer = 62410, veteran = 62411, champion = 62412, hero = 62414, myth = 62416 },

  -- warcraft.wiki.gg currency pages (IDs inferred from wowhead/wowdb links on each page)
  types = {
    { key = "adventurer", name = "Adventurer Mistcrest", currencyID = 3442 },
    { key = "veteran",    name = "Veteran Mistcrest",    currencyID = 3443 },
    { key = "champion",   name = "Champion Mistcrest",   currencyID = 3444 },
    { key = "hero",       name = "Hero Mistcrest",       currencyID = 3445 },
    { key = "myth",       name = "Myth Mistcrest",       currencyID = 3446 },
  },

  -- ilvls: Method.gg (Champion/Hero/Myth exact); Adventurer/Veteran endpoints from Icy Veins,
  -- middle ranks derived from the shared +3,+3,+4,+3,+3 step pattern (approx, not directly sourced).
  -- Icy Veins/conquestcapped: each track uses the Mistcrest of the same name, 20 per rank.
  tracks = {
    Adventurer = { ilvls = { 266, 269, 272, 276, 279, 282 },
      crestForRank = { [2]="adventurer", [3]="adventurer", [4]="adventurer", [5]="adventurer", [6]="adventurer" } },
    Veteran = { ilvls = { 279, 282, 285, 289, 292, 295 },
      crestForRank = { [2]="veteran", [3]="veteran", [4]="veteran", [5]="veteran", [6]="veteran" } },
    Champion = { ilvls = { 292, 295, 298, 302, 305, 308 },
      crestForRank = { [2]="champion", [3]="champion", [4]="champion", [5]="champion", [6]="champion" } },
    Hero = { ilvls = { 305, 308, 311, 315, 318, 321 },
      crestForRank = { [2]="hero", [3]="hero", [4]="hero", [5]="hero", [6]="hero" } },
    Myth = { ilvls = { 318, 321, 324, 328, 331, 334 },
      crestForRank = { [2]="myth", [3]="myth", [4]="myth", [5]="myth", [6]="myth" } },
  },

  sources = {
    -- Crest TYPE per tier: Icy Veins news (T1-4 adv, T5-6 vet, T7-10 champ, T11 hero; Icy gear guide says T7-8 champ).
    -- Amounts: warcraft.wiki.gg Midnight_Season_2 (Bountiful; T1-3 give none). T8+ clearing all
    -- nemesis packs = +5 extra (not counted here).
    delve = {
      [4]  = { crest = "adventurer", amount = 4 },
      [5]  = { crest = "veteran",    amount = 4 },
      [6]  = { crest = "veteran",    amount = 6 },
      [7]  = { crest = "champion",   amount = 4 },
      [8]  = { crest = "champion",   amount = 6 },
      [11] = { crest = "hero",       amount = 15 },
    },

    -- Crest type: Icy Veins gear guide (Normal=Adventurer, Hard=Veteran, Nightmare=Champion).
    -- Amount: warcraft.wiki.gg Midnight_Season_2 says "10 crests per hunt" (approx).
    prey = {
      normal    = { crest = "adventurer", amount = 10, approx = true },
      hard      = { crest = "veteran",    amount = 10, approx = true },
      nightmare = { crest = "champion",   amount = 10, approx = true },
    },

    -- warcraft.wiki.gg Midnight_Season_2: heroic = 10 Veteran; Mythic 0 = 10 Champion.
    heroic = { crest = "veteran",  amount = 10 },
    m0     = { crest = "champion", amount = 10 },

    -- Method.gg mistcrests-from-M+ page / conquestcapped (agree). No timed-bonus data found; amounts are per completed key.
    keystone = {
      [2]  = { crest = "champion", amount = 12 },
      [4]  = { crest = "hero",     amount = 10 },
      [5]  = { crest = "hero",     amount = 10, approx = true }, -- warcraft.wiki.gg
      [6]  = { crest = "hero",     amount = 14 },
      [7]  = { crest = "hero",     amount = 16 },
      [8]  = { crest = "hero",     amount = 18 },
      [9]  = { crest = "myth",     amount = 10 }, -- warcraft.wiki.gg
      [10] = { crest = "myth",     amount = 12 },
    },

    -- Method.gg: 10-20 per boss, scaling with boss order; midpoint used (approx).
    -- Final boss Ula'tek also gives +10 of the next tier up. LFR type from Icy Veins/warcraft.wiki.gg (Veteran), amount unknown.
    raid = {
      lfr    = { crest = "veteran",  amount = 15, approx = true },
      normal = { crest = "champion", amount = 15, approx = true },
      heroic = { crest = "hero",     amount = 15, approx = true },
      mythic = { crest = "myth",     amount = 15, approx = true },
    },

    -- Ritual Sites: conquestcapped says tiers pay "the matching Season 2 crest" but gives no amounts; Icy/Method
    -- describe them as paying Field Accolades. Unknown, left nil.
    ritual = {
      [1] = { crest = nil, amount = nil },
      [2] = { crest = nil, amount = nil },
      [3] = { crest = nil, amount = nil },
      [4] = { crest = nil, amount = nil },
      [5] = { crest = nil, amount = nil },
    },
  },

  notes = {
    -- Cap: conflicting. Icy Veins news: global weekly cap per type, rises by 100/week per type, unspent carries over.
    -- Method: once capped you receive the next lower crest type. warcraft.wiki.gg: hotfix 2026-10-20 (12.1.5) made
    -- crests UNCAPPED; conquestcapped confirms the cap was lifted at the Oct 20 reset. Treat as uncapped now.
    "Weekly cap lifted by the 2026-10-20 hotfix (12.1.5); earlier it started at 100 and rose by 100 per week per crest type. Some wiki infoboxes still show 100.",
    -- conquestcapped.com
    "Warband discount: earning the upgrade achievement for a tier halves that tier's cost for other characters (20 -> 10 per rank).",
    "Re-reaching an ilvl already attained in that slot on the same character costs no crests (conquestcapped.com).",
    "Crafted gear costs 80 crests (conquestcapped.com). Small gold cost per upgrade, amount unknown.",
    "Veteran crests can be converted to Champion at 3:1 after Veteran gear is 295 in every slot; Vaskarn in Silvermoon exchanges 10 higher-tier crests for 1 lower-tier bundle (warcraft.wiki.gg, Icy Veins).",
    "Uncapped extras: Nemesis boss Azta'rec gives 30 Hero (and 30 Myth in week 2); Tier 11 delve Gilded Stash gives Hero/Myth crests up to 4 per week.",
  },
  -- Trading spare crests up at Vaskarn in Silvermoon: 30 for 10. Each step unlocks on the character
  -- that earns that track's "of the Mist" achievement.
  tradeUp = {
    adventurer = { to = "veteran",  ratio = 3, bundle = 10 },
    veteran    = { to = "champion", ratio = 3, bundle = 10 },
    champion   = { to = "hero",     ratio = 3, bundle = 10 },
    hero       = { to = "myth",     ratio = 3, bundle = 10 },
  },
}
