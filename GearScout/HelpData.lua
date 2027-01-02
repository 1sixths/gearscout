local ADDON, ns = ...

-- Beginner help text for GearScout (Midnight Season 2, patch 12.1.x, Dec 2026).
-- Task help is matched against task ids: exact key first, then the longest matching prefix.
-- Keep every string short (under ~220 characters).
ns.HelpData = {
  tasks = {
    ["delve"] = {
      what = "A Delve is a short solo or small-group dungeon with scaling difficulty tiers. Finishing one gives gear and counts toward the World row of your Great Vault.",
      where = "Use a Delve entrance on the world map. Bountiful Delves are marked with a glowing stone door icon.",
      tip = "End gear needs a Bountiful Delve plus a Restored Coffer Key. Save keys for Tier 8, where the chest is best. Without a key you still get Vault credit.",
    },
    ["delve_regular"] = {
      what = "A regular Delve for your weekly quest. You don't need a Coffer Key for it.",
      where = "Pick a Delve entrance on the world map without the glowing Bountiful icon.",
      tip = "Do the highest tier you're comfortable with. In a Bountiful Delve under Tier 8, DON'T USE YOUR KEY.",
    },
    ["prey_"] = {
      what = "A Prey hunt is a solo quest where you track down and fight a dangerous elite who also hunts you. Harder difficulties drop better gear.",
      where = "Start from Astalor in Silvermoon, the main Prey hub. Pick Normal, Hard or Nightmare.",
      tip = "Try the hardest difficulty you can: Nightmare is manageable early, especially for tanks. Fastest way: go to the \"Prey:\" world quest, clear the traps and red Anguish around it, and save looted traps for ambushes. Gear is limited to 2 per week for each difficulty; dying costs progress.",
    },
    ["dng_heroic"] = {
      what = "Heroic dungeons are five-player dungeons run at Heroic difficulty. Bosses drop gear, and each run counts toward the Dungeons row of your Great Vault.",
      where = "Queue from the Group Finder (the eye icon on your minimap) as Heroic dungeon and the game forms the group for you.",
      tip = "Queue time depends on your role. Tanks and healers get in fast, damage dealers can wait several minutes.",
    },
    ["dng_m0"] = {
      what = "Mythic 0 dungeons are five-player dungeons at Mythic difficulty with no keystone and no timer. They drop better gear than Heroic.",
      where = "Form a group yourself in the Group Finder (Premade Groups) and pick a Mythic dungeon.",
      tip = "Each dungeon locks you out for the day after you clear it, and you need a premade group, not a random queue.",
    },
    ["mplus"] = {
      what = "Mythic+ is a timed Mythic dungeon made harder by a keystone level. Higher levels give better end-of-run gear and a better Great Vault slot.",
      where = "Use a keystone, or join someone else's, through Group Finder Premade Groups. Beginners can start at +2.",
      tip = "Beat the timer for the best loot. A run that goes over time still counts, but with worse rewards.",
    },
    ["raid_lfr"] = {
      what = "Raid Finder is the easiest raid difficulty. You queue alone, the game builds a 25-player group, and bosses can drop gear for you.",
      where = "Open the Group Finder (eye icon), choose Raid Finder, and queue for the current raid, The Venomous Abyss.",
      tip = "You need a minimum item level to queue. Bosses unlock in wings as you go, so each wing takes its own queue.",
    },
    ["raid_normal"] = {
      what = "Normal raid is a 10 to 30 player group fight through the raid's bosses at the standard difficulty. Bosses drop better gear than Raid Finder.",
      where = "Join a Normal group in the Group Finder (Premade Groups) or run with a guild or friends at the raid entrance.",
      tip = "Each boss can only be killed once per week per difficulty. Bosses killed also fill the Raid row of your Great Vault.",
    },
    ["raid_heroic"] = {
      what = "Heroic raid is a harder version of the raid with better gear. You need a coordinated group that knows the boss fights.",
      where = "Find a Heroic group in the Group Finder (Premade Groups) or join a guild raid team.",
      tip = "Watch a short boss guide first. Heroic punishes mistakes, and each boss gives one weekly loot chance.",
    },
    ["raid_mythic"] = {
      what = "Mythic raid is the hardest raid difficulty, fixed at 20 players, with the best gear. It is normally done by organized guilds.",
      where = "Join a guild that raids Mythic, or apply to Mythic groups through the Group Finder (Premade Groups).",
      tip = "Expect scheduled raid nights and a lot of practice. Most players should clear Heroic first.",
    },
    ["vault_world"] = {
      what = "This task fills the World row of your Great Vault, using activities like Delves, Prey hunts and Ritual Sites. Each row unlocks up to three reward choices.",
      where = "Do the activity named in the task. Delves, Prey and Ritual Sites are listed in their own tasks.",
      tip = "The Vault shows the item level of your reward slot, so a higher tier activity makes a better pick. Opens after weekly reset.",
    },
    ["vault_dungeon"] = {
      what = "This task fills the Dungeons row of your Great Vault. More dungeon clears, or higher Mythic+ levels, unlock more and better reward choices.",
      where = "Run Heroic, Mythic 0 or Mythic+ dungeons from the Group Finder, as named in the task.",
      tip = "The row counts your best runs, so a few high runs beat many low ones. Rewards arrive after the weekly reset.",
    },
    ["vault_raid"] = {
      what = "This task fills the Raid row of your Great Vault. Each different boss you kill this week counts, and tougher difficulties give better rewards.",
      where = "Kill bosses in Raid Finder, Normal, Heroic or Mythic, as named in the task.",
      tip = "Raid Finder bosses count too, so queueing early in the week is an easy way to unlock the first slots.",
    },
    ["vault_loot"] = {
      what = "Your Great Vault from last week is ready to open. You pick one reward, so choose the item that raises your gear the most.",
      where = "Click the Great Vault chest in a major city such as Silvermoon.",
      tip = "You can only take one item and the choice is final. Compare each item with what you wear in that slot first.",
    },
    ["spend_crests"] = {
      what = "Crests are currency earned in dungeons, raids and events. Spend them at an upgrade vendor to raise an item you already own, without needing a drop.",
      where = "Use the item upgrade vendor in Silvermoon, then pick the gear piece you wear and the upgrade level.",
      tip = "Each crest type only upgrades items up to a limit set by its track. Upgrade the piece you will keep longest.",
    },
    ["finish_gear"] = {
      what = "Enchants and gems add stats to gear you already wear. This lists pieces with no enchant or an empty socket, and what to put on each.",
      where = "Buy them at the auction house or from a crafter, then use them on the item. Death Knights use a Runeforge for weapons.",
      tip = "Gems and most ring enchants follow your stat order. Weapon enchants, diamonds and special rings follow guide picks. Moving to a new piece soon? Use the cheaper quality.",
    },
    ["trade_"] = {
      what = "Spare crests trade up into the next type, 30 for 10. Each trade unlocks on a character when it earns that track's 'of the Mist' achievement.",
      where = "Talk to Vaskarn in Silvermoon.",
      tip = "Trading costs more than one crest for each new crest, so only trade when you need the better type to finish an upgrade.",
    },
    ["tier_catalyst"] = {
      what = "The Catalyst turns a piece of gear you already own into the matching class tier set piece, keeping its item level. Sets give bonuses at 2 and 4 pieces.",
      where = "Use the Catalyst in Silvermoon. It costs one charge, which is the Venomblight Manaflux currency.",
      tip = "Charges build up slowly until you unlock your set bonuses, then more start dropping. GearScout waits until you can complete a bonus, and saves weaker pieces for doing all four at once.",
    },
    ["tier_info"] = {
      what = "A tier set is a themed armor set from the raid with bonuses when you wear 2 or 4 pieces. This note shows which slots you are missing.",
      where = "Tier tokens drop from The Venomous Abyss raid bosses. The Catalyst and the Great Vault raid row can also give tier.",
      tip = "Four pieces is the main goal. This is information only, so there is nothing to click to complete it.",
    },
    ["wq_"] = {
      what = "A world quest is a short repeatable quest out in the world. This one rewards a piece of gear that would raise your item level.",
      where = "Check the zone named in the task. World quests show on the zone map with a blue exclamation mark.",
      tip = "Check the weapon type suits your spec, and remember a world quest gear piece is picked when you turn it in.",
    },
    ["renown_"] = {
      what = "Renown is your standing with a Midnight faction. At certain ranks a faction gives you a free piece of gear, so it is guaranteed progress.",
      where = "Earn renown by doing quests and activities in that faction's zone, then do the reward quest the faction gives.",
      tip = "Low priority: other sources are faster. Only the Zul'jarra bracers are Champion; the other four are Veteran and stop at 295.",
    },
    ["catchup_"] = {
      what = "Catch-up gear helps new level 90 characters, or ones with low item level, to catch up with players who started earlier in the season.",
      where = "For Field Accolades gear, visit Maren Silverwing in Silvermoon. For the bounty delve, start from Purging the Vaults.",
      tip = "This is mostly for fresh characters. If your gear is already high, GearScout will rank these tasks lower.",
    },
    ["labyrinth"] = {
      what = "The Labyrinth of Kindo'jan is a very large Delve with nine chambers and a final boss. It is built for one to five players.",
      where = "The quest starts at Tokka's Landing on the Coiled Isle. The Labyrinth entrance is in Eversong Woods.",
      tip = "Bountiful Coffers inside need Restored Coffer Keys: only spend them on Tier 8+. Wiki and guides disagree on how chambers count for the Vault.",
    },
    ["labyrinth_myth"] = {
      what = "Wah'du gives six quests per character, each worth one Mythical Soul Fragment. Three fragments buy a Myth item, so you can get two in total.",
      where = "Wah'du stands just inside the Labyrinth of Kindo'jan in Eversong Woods. His quests need a chamber on Tier 8 or higher.",
      tip = "Missed weeks can be caught up. Buy these before using the Catalyst or crafting in that slot. Guides disagree on whether he sells weapons, so check his stock.",
    },
    ["agmera_"] = {
      what = "Agmera sells a Warbound box with one random Champion item for 750 Voidlight Marl. It's a solo way to fill slots far below 292.",
      where = "Agmera is in the Silvermoon Bazaar (42.2, 58.6). For random hunts, talk to Astalor in Silvermoon.",
      tip = "Random hunts unlock at Prey rank 2 and Nightmare at rank 4. A geared character can farm the Marl and send the box to an alt. Marl also buys a weekly Nebulous Voidcore bonus roll (2,000 from Orin Straylight in Silvermoon).",
    },
    ["aztarec"] = {
      what = "Azta'rec is this season's Delve boss. Each difficulty gives crests once per character: 30 Hero on ?, then 30 Hero and 30 Myth on ??.",
      where = "Venomfall Deeps, on the north side of the Coiled Isle.",
      tip = "Clear a Tier 7 Delve with a life left to open ?, and a Tier 10 to open ??. You can bring a group. If you beat ? already, skip straight to ??.",
    },
    ["info_talebound"] = {
      what = "Talebound is a separate story mode. A few first clears give gear caches, once for your whole Warband. It's optional and never part of your plan.",
      where = "Play it from character select. Collect the caches from the Traveling Raven near the Great Vault in Silvermoon.",
      tip = "Save a Hero cache for the character that needs it most. This note goes away once the stories are finished.",
    },
    ["event_vaults"] = {
      what = "Vaults of Atal'Utek is a group event on the Coiled Isle. Defeat the Ancient Foe boss of the week within 10 minutes for gear and crests.",
      where = "Go to the Coiled Isle. One of three Ancient Foes spawns there each week.",
      tip = "It is easier with a group. Only the first kill each week drops the extra Venom-Cursed Fragment.",
    },
    ["event_purging"] = {
      what = "Purging the Vaults is a weekly group quest on the Coiled Isle. It gives Coffer Key Shards, a Trovehunter's Bounty map and World Vault credit.",
      where = "Talk to Warleader Abdumati on the Coiled Isle. A group of three is suggested, not required.",
      tip = "The Trovehunter's Bounty map needs a Tier 8 or higher Delve to find a Hidden Trove with Hero-level gear.",
    },
    ["event_soiree"] = {
      what = "Saltheril's Soiree is a weekly party event in Eversong Woods. Doing the faction Fortify the Runestones quest gives a Surplus Bag of Party Favors with gear.",
      where = "Go to Eversong Woods, near Silvermoon, and talk to the event organizers for the week's quest.",
      tip = "Only the first two weekly activity caches you open each week contain gear, so do not expect gear from every bag.",
    },
    ["event_abundance"] = {
      what = "Abundance is a weekly loot event in Zul'Aman. Collect Abundance points in a short cave run to earn a satchel and a cache with gear.",
      where = "Go to Zul'Aman. The Loaknit Den cave moves to a new zone every 8 hours.",
      tip = "It only takes about three minutes. The cave location changes, so check the map before you set out.",
    },
    ["event_haranir"] = {
      what = "Legends of the Haranir is a short weekly event in Harandar. You join a relic scenario and earn a supply pack and a cache with gear.",
      where = "Go to Harandar and start the event from its marker on the map.",
      tip = "You can do it once per week for your whole account, so use the character that benefits most.",
    },
    ["event_stormarion"] = {
      what = "Stormarion Assault is a public event in Voidstorm. Defend against three waves of void forces and you earn a cache with gear.",
      where = "Go to Voidstorm. The event starts every 30 minutes, with a short setup first.",
      tip = "Check the timer and arrive a few minutes early. The cache's gear only comes for the first two caches each week.",
    },
    ["event_amaniabyss"] = {
      what = "Amani Abyss is a weekly activity in Zul'Aman listed by the wiki for this season. Its rewards are not fully confirmed.",
      where = "Go to Zul'Aman and look for the activity on the map.",
      tip = "This entry is a best guess, so treat the time and rewards as rough and check in game.",
    },
    ["event_special"] = {
      what = "Special Assignments are extra quests that unlock after you finish three other world quests in a zone. They reward a cache with gear.",
      where = "Do three world quests in a zone, then look for the Special Assignment marker on that zone's map.",
      tip = "Each zone has its own assignments. Only the first two caches each week give gear.",
    },
    ["weekly_"] = {
      what = "Trailing Xal'atath and Unity Against the Void are the big weekly quests. Things you already do count toward them, so pick them up before you start.",
      where = "Vereesa Windrunner and Lady Liadrin stand together by the Great Vault in Silvermoon.",
      tip = "Unity lets you choose what counts: pick something already in your plan, such as Prey or Delves. Trailing Xal'atath may only be offered every other week.",
    },
  },

  -- Extra topics linked from tasks that name them.
  topics = {
    ["Ritual Site"] = {
      what = "A Ritual Site is a short instanced scenario for one to five players where you disrupt a cult ritual. Each run gives World credit for the Great Vault.",
      where = "Find an active Curious Obelisk with a Ritual Site icon on the map in Eversong Woods or Zul'Aman, then interact with it.",
      tip = "Higher tiers need more Challenges turned on. Tier 3 needs 1, Tier 4 needs 2, Tier 5 needs at least 4, Tier 6 needs 6.",
    },
    ["Bountiful"] = {
      what = "A Bountiful Delve has a locked chest at the end of your first run each day. It holds the best Delve gear, but only if you have a Restored Coffer Key.",
      where = "Look on the world map for the delve with a glowing stone door icon. One delve in each zone is Bountiful per day.",
      tip = "You can finish the delve without a key, but the chest will stay locked. Under Tier 8, leave it locked: DON'T USE YOUR KEY. The best chest gear starts at Tier 8.",
    },
    ["Coffer Key"] = {
      what = "A Restored Coffer Key opens the Bountiful chest at the end of a Delve. You make one from Coffer Key Shards, which drop from many activities.",
      where = "Collect shards from rare enemies, world quests, weekly quests and Prey hunts. Naleidea Rivergleam sells 2 keys a week at Delver's Journey rank 6.",
      tip = "Shards you can earn each week are capped. Save keys until you can do Tier 8, then use them there. Shop keys do not count against the cap.",
    },
    ["Great Vault"] = {
      what = "The Great Vault is a weekly chest. Raids, dungeons and world activities fill three rows, and each row unlocks up to three item choices for you to pick from.",
      where = "Open the Vault chest in a major city such as Silvermoon after the weekly reset.",
      tip = "You pick only one item per week and cannot change it. Each row uses your best runs, not the latest ones.",
    },
    ["Crests"] = {
      what = "Crests are currencies earned in dungeons, raids, Delves and events. You spend them to upgrade gear you already own to a higher item level.",
      where = "Use the item upgrade vendor in Silvermoon. Your crest counts are in the Currency tab of your character panel.",
      tip = "There is no weekly cap. Ranks cost half once another of your characters has that track's 'of the Mist' achievement, and are free up to the best item level you've had in that slot.",
    },
    ["Catalyst"] = {
      what = "The Catalyst converts a piece of gear you own into your class's tier set piece, keeping item level. Set bonuses unlock at 2 and 4 pieces.",
      where = "Use the Catalyst in Silvermoon. Each conversion costs one charge of Venomblight Manaflux.",
      tip = "Charges are limited, so choose the pieces you will wear for longest. GearScout suggests which to convert.",
    },
    ["Prey"] = {
      what = "Prey is a Midnight solo hunt where you track an elite and survive its ambush. There are three difficulties: Normal, Hard and Nightmare.",
      where = "Talk to Astalor in Silvermoon to start a hunt.",
      tip = "End-of-hunt gear is limited to 2 per week for each difficulty. Nightmare opens after a Season 2 snake hunt on Nightmare.",
    },
    ["Prey (Nightmare)"] = {
      what = "Nightmare is the hardest Prey difficulty. Its hunts add more dangers in combat, such as ambushes, exploding snakes and traps, but drop the best Prey gear.",
      where = "Talk to Astalor in Silvermoon and choose the Nightmare hunt.",
      tip = "Limit is 2 loot drops per week at this difficulty. Be near your recommended item level before you try it.",
    },
    ["Delve"] = {
      what = "A Delve is a short scenario for one to five players, with a companion who fights alongside you. Higher tiers are harder and give better rewards.",
      where = "Use Delve entrances on the world map. At Tier 8, look for the Bountiful one for end chest loot.",
      tip = "Do the highest tier you're comfortable with, up to Tier 8, where gear stops improving. Under Tier 8, DON'T USE YOUR KEY.",
    },
    ["T8 Delve"] = {
      what = "Tier 8 is the highest Delve level where the end chest loot keeps getting better. Higher tiers add more difficulty but not better chest gear.",
      where = "Choose Tier 8 when you enter a Delve, usually at a Bountiful Delve.",
      tip = "Tier 8 is hard at low item level. Do it only when your gear is near the recommended number for it.",
    },
  },

  -- The "?" guide in the planner header.
  guide = {
    { title = "What GearScout does",
      text = "GearScout looks at your gear, Great Vault and weekly progress, then suggests what to do next to raise your item level. It picks the best use of your time." },
    { title = "The time slider",
      text = "Tell GearScout how long you can play. It plans tasks that fit that time, best gains first, and shows a total for the plan." },
    { title = "Tabs",
      text = "Plan lists what to do now. Great Vault shows your three rows. Gear & crests covers upgrades, tier and the Catalyst, and is where you set your own stat order. Talents has builds to copy. This week shows weekly events and what you have done." },
    { title = "+avg ilvl vs +% damage",
      text = "+avg ilvl is the change in your average equipped item level. +% damage is a simulation estimate from your stat weights. Special effects are only estimated." },
    { title = "Talent builds",
      text = "The Talents tab lists a build for each Mythic+ dungeon and raid boss, and what to change from your talents. Click Copy build, press Ctrl+C, then import it from the loadout list in your talent window. Recommended builds need the free QFX Talent Data addon." },
    { title = "Skip, Do this now, Never",
      text = "Right-click a task for Do this now, Skip for now (until logout), Skip for this week, More info, or Never suggest this." },
    { title = "Tracker",
      text = "The tracker is a small window with your next tasks. Use the Planner button to open the full planner, click a task for details, and collapse the Next and Vault sections." },
    { title = "Omnium Folio (optional)",
      text = "Its runes on Quel'Danas are optional and add only a very small amount of power, so GearScout doesn't plan for them." },
    { title = "Testing log",
      text = "The Testing log records what the addon saw while you play. Sending it to the developer helps fix wrong times, missing rewards and bad suggestions." },
  },

  -- Short explanations for the planner's section headings.
  sections = {
    bestgear = "Best gear shows which pieces you should wear from your bags or from what you have earned. Swapping them can raise your average item level or damage without any running.",
    vendor = "Vendor lists gear you can buy with currencies you already have. It is often a safe upgrade.",
    crests = "Crests are used to upgrade items you own. This section shows what your crests could buy right now.",
    tier = "Tier set pieces give bonuses at 2 and 4 pieces. This section shows what you have and how to get the rest.",
    vault = "The Great Vault gives you a reward each week for raids, dungeons and world activities. This section shows your progress and what to do for better choices.",
  },
}
