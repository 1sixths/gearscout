# GearScout by Sixths (v0.2.1) — weekly ilvl planner for WoW Midnight

Install: easiest is **Sixths Scout Helper** (option 3, or 1 for both addons). Manual: copy the `GearScout` folder into `World of Warcraft/_retail_/Interface/AddOns/`, then type `/gsc`.

## What it does
- Reads your equipped gear, Great Vault progress, Coffer Key Shards/keys and raid lockouts.
- Scores each task by **expected change in your average equipped ilvl** for YOUR gear
  (an item at 305 is worth nothing if every slot is already 305+).
- Vault tasks use "best pick of all vault options", so a 2nd/3rd slot is valued as extra choice.
- Sorts: Recommended (vault goals first, then best per hour), Time, Biggest upgrade, Upgrade/hour.
- "Minutes I have today" + **Plan it** stars (★) the best set of tasks that fits your time.
- Bountiful Delves fold in getting a Coffer Key first when you don't have one, using the fastest shard source.

## New in v0.2
- Crests: reads each item's upgrade track ("Champion 3/6"), counts the crests you hold, and adds the
  value of each task's crest reward to its score, but only for upgrades you can still use.
- "Spend crests" row when you already hold enough for upgrades.
- Extra time: the two best crest farms you didn't plan are marked with a diamond; the footer shows spare minutes.
- Weekly tracking for Prey gear (2/difficulty) and gear caches. Needs trigger IDs: run `/gsc log`, do a
  Nightmare Prey and open a cache, then `/gsc dumplog` and send me the output.

## Commands
- `/gsc` toggle window · `/gsc key 8` highest key you'll run · `/gsc raid heroic` highest raid difficulty
- `/gsc solo` solo-only toggle · `/gsc time 45` today's budget · `/gsc log` / `/gsc dumplog` / `/gsc weekly` · `/gsc help`

## Tuning
All item levels, run times, drop rates and recommended ilvls are in `Data.lua`.
Entries marked `approx = true` are guesses (heroic dungeon loot, ritual sites, raid vault ilvl, shard source rates).
Swap the tables when Season 3 (patch 12.2) lands.

## Known v1 limits
- Prey/cache tracking is inactive until trigger IDs are filled in (see /gsc log).
- Raid lockout assumes bosses are killed in order.
- Delve crest amounts are placeholders (10/run); Ritual Site crests are unknown.
