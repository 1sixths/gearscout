# GearScout by Sixths (v0.6.19) — weekly ilvl planner for WoW Midnight

Install: easiest is **Sixths Scout Helper** (option 3, or 1 for both addons). Manual: copy the `GearScout` folder into `World of Warcraft/_retail_/Interface/AddOns/`, then type `/gsc`.

## What it does
- Reads your equipped gear, Great Vault progress, Coffer Key Shards/keys and raid lockouts.
- Scores each task by **expected change in your average equipped ilvl** for YOUR gear
  (an item at 305 is worth nothing if every slot is already 305+).
- Vault tasks use "best pick of all vault options", so a 2nd/3rd slot is valued as extra choice.
- Sorts: Recommended (vault goals first, then best per hour), Time, Biggest upgrade, Upgrade/hour.
- "Minutes I have today" + **Plan it** stars (★) the best set of tasks that fits your time.
- Bountiful Delves (Tier 8) fold in getting a Coffer Key first when you don't have one, using the fastest shard source. Below Tier 8 it tells you to save your keys.

## New in v0.6.19
- **Finish your gear.** A new task lists worn pieces with no enchant or an empty socket, and what to put on each. If Best gear is replacing a piece, it lists the new one instead.
- Gems and plain ring enchants follow your stat order and targets. Weapon enchants, diamonds and Eyes of the Eagle follow guide picks for your spec (mostly Icy Veins).
- Sockets count when comparing items. Each is worth your spec's usual gem, filled or empty.
- Best gear says when to re-enchant or re-gem after a swap.
- Tracker: the arrows beside Next and Great Vault show properly.
- This update adds files: fully restart WoW.

## New in v0.6.18
- Crest upgrades always start at an item's next rank. A 2/6 chest could show "3/6 -> 4/6" because that rank gives +4 item levels and 2/6 -> 3/6 gives +3.
- Tasks that reward crests are valued with the same corrected order.
- "Upgrade X instead" shows the gain for exactly the ranks listed, and is only suggested when you can afford enough ranks to beat the worn item.
- Tracker: the "Click: details" hint no longer covers long steps in a small window.

## New in v0.6.17
- Best gear knows which weapons a spec needs. Protection (Paladin and Warrior) and Holy Paladin keep a one-hander and shield, Retribution and Arms keep a two-hander, and Enhancement keeps two one-handers. If you don't own the right kind, it still compares what you have.
- Talents tab: recommended builds load again. QFX Talent Data had moved to a new format.
- Each recommended build names its hero talents and how many of the top players use them.

## New in v0.6.16
- **Talents tab.** A recommended build for each Mythic+ dungeon and each raid boss (Heroic and Mythic), for every class and spec. Also opens with `/gsc talents`.
- On the spec you're playing, each build shows which talents to take and drop, or says it's the same as yours.
- **Copy build** selects the import code. Press Ctrl+C, then import it from the loadout list in your talent window.
- Save your own builds for any dungeon, boss or Delves. They show above the recommended one.
- Recommended builds need the free [QFX Talent Data](https://www.curseforge.com/wow/addons/qfx-talent-data) addon. Thank you, QFX! Your own builds work without it.
- This update adds files: fully restart WoW.

## New in v0.6.15
- **Trinkets use real sims.** For 29 specs, Best gear, tooltips and crest advice use [Bloodmallet](https://bloodmallet.com)'s SimulationCraft trinket charts, by item level: one target for raid, three and five targets for dungeons. Thank you, Bloodmallet!
- Healers, Guardian, Balance, Devastation and Augmentation have no public sims, so they use Icy Veins' trinket rankings and show a tier (S to F) instead of a percentage.
- A trinket with no sim or ranking is only listed for you to judge. It never replaces a rated one. PvP trinkets count only where there's a sim, at their own item level.
- Tooltips compare a trinket with the weaker one you wear, one line per build, and name the source and date.
- The sims use a standard, well-geared character. For a big decision, sim your own on Raidbots.
- This update adds files: fully restart WoW.

## New in v0.6.14
- Trinkets are treated as the rough guess they are:
  - PvP trinkets are never suggested for raid or dungeons.
  - Trinkets within 1% of yours are "about equal" and yours stays on.
  - A trinket that only wins because of an effect read from its text is listed as a rough guess, not equipped for you. One that's 13 or more item levels higher still replaces yours.
- Proc trinkets no longer count overlapping procs twice, so many are worth a little less. The PvP Insignia uses its real proc rate.
- An always-on stat and a proc in the same effect (Lightspire Core) are both counted. Sethraliss' Defiled Relic counts its extra hits.
- Voidlight Marl: once half or fewer of your slots can still use a 292, Agmera's box and the Marl hunts are marked as a gamble, with better uses for the Marl.
- The gear list refreshes when you change hero talents.

## New in v0.6.13
- **New Stats page** (Gear & crests > Stats), with dropdowns instead of a text box.
  - Tick dungeon and raid for each spec you gear for, and pick a hero talent for each. It's marked Recommended when the guides suggest it. "Automatic" follows the one you last used.
  - Set your own order as a table: rank, stat, and an optional cap or exact weight. The same rank means equal; skipping a number means a bigger drop. It shows what each row is worth and how GearScout reads the whole order.
  - Untick "Use my own order" to go back to the community order without losing yours.
- Orders are saved for this character or for all characters of this class.
- Typed orders understand `>>` for a bigger drop, and a weight on one stat (`haste 0.7 > crit > vers`).

## New in v0.6.12
- **Set your own stat order.** Gear & crests > Edit stats. Type an order (`mastery > haste = crit > vers`), a target (`mastery 1200 > int > haste = crit > vers = mastery`) or exact weights (`mastery 0.6, haste 0.52, crit 0.5, vers 0.4`). Save it for this character or for all your characters with that spec. `/gsc stats` does the same from chat.
- **Community stat orders** for all 40 specs from Method and Icy Veins, with separate orders per hero talent where the guides give them, picked from the hero talent you use. Checked weekly; the planner shows the sources and date.
- **My builds.** Tick the spec and content pairs you gear for (raid or dungeons). Tooltips show a line for each, and you can switch between them. Your main build drives the weekly plan and crest advice.
- Weapon DPS now counts for Strength and Agility specs, so weapon upgrades are worth more than before.
- Safe to vendor checks your own order, the community order and every hero talent's order before calling an item junk.
- "Single target" and "multi-target" are now called raid and dungeons.
- This update adds files: fully restart WoW.

## New in v0.6.11
- Coffer Keys are only suggested once Tier 8 Delves are in reach (item level 283, or once you've finished a Tier 8 this week). Before that you get a "Save your Coffer Keys for Tier 8" note, and the Labyrinth is left out because its chests need keys too.
- Every Delve step under Tier 8 says non-bountiful and "DON'T USE YOUR KEY", in the planner and on the tracker.
- Delves aim for the highest tier you're comfortable with, up to Tier 8. A lower tier says why: your item level, and when Tier 8 opens. Finishing a higher tier this week counts too.
- Key shards are valued toward a Tier 8 chest, even while your gear is lower.

## New in v0.6.10
- Best gear no longer treats the PvP item level line ("Increases item level to a minimum of ... in Arenas") as a special effect. Worn PvP gear with that line was blocking upgrades in its slot.
- A worn item whose effect can't be valued no longer holds its slot when it has the wrong main stat, or when you carry something 13+ item levels higher (except trinkets). When a slot is still held, Best gear and tooltips say which worn item is the reason.

## New in v0.6.9
- Weekly quests first: a "Pick up your weekly quests" task for Trailing Xal'atath and Unity Against the Void, with one waypoint and a suggested Unity option (Prey or Delves) that overlaps your plan. Matching tasks say "Also counts for..." with your progress and get credit for the reward. Reminds you to turn them in.
- One Prey task, at the hardest difficulty you should try. Nightmare is suggested from item level 275 (265 for tanks). Hard comes back once your Nightmare gear is done, if it would still help.

## New in v0.6.8
- Waypoint pin next to the current task on the tracker, and "Set waypoint" in the right-click menu. Uses TomTom, or the game's own map pin without it. Covers world quests, Silvermoon vendors, Prey hunts, Bountiful Delves, event and Delve entrances.
- The active task stays put until it's done, skipped, replaced with "Do this now" or no longer an upgrade. World quests are found from any zone, so flying to Voidstorm no longer loses them.
- Tier counts only this season's class set, not old tier or other sets.
- Catalyst waits until it can complete a set bonus: two Hero or Myth pieces, or all four at once with weaker ones.
- The tracker says "This week" for the all-week time setting.

## New in v0.6.7
- Agmera's Champion boxes: tells you to buy one when you have 750 Voidlight Marl, or suggests random Nightmare hunts to farm it. Ranks high when many slots are below 292 and fades as they fill.
- Steps for finishing Prey hunts quickly, on the task and the tracker.
- Azta'rec's one-time Hero and Myth crests, hidden once your character has beaten him.
- Optional note for unclaimed Talebound gear caches (never part of your plan), and a line about the Omnium Folio in the "?" guide.

## New in v0.6.6
- Item levels corrected: Mythic+ drops from +6 up, raid Great Vault rewards and Heroic dungeons. +5 and +9 keys added (Myth crests start at +9). Real crest amounts for Delves.
- Crest costs check your achievements: half price on tracks where another of your characters has the "of the Mist" achievement, and free ranks up to the best item level you've had in a slot.
- Crest trades cover every type (30 for 10) and only show once that character has unlocked them.
- Wah'du's Labyrinth quests: two Myth 321 items of your choice per character, with the best slots listed.
- Renown gear shows only once you have the renown, with corrected item levels.

## New in v0.6.3 – v0.6.5
- v0.6.5: an item's special effect is valued the same whether it's worn or in your bags (fixes Best gear swapping trinkets back and forth). After Equip all, Best gear checks itself and won't offer to undo its own swap.
- v0.6.4: right-click any task (tracker or planner) for Do this now / Skip for now / Skip for this week / More info / Never suggest this. Click a task for details. Planner button on the tracker; Next and Great Vault collapse. New-player help: "?" guide, "What is this?" on tasks, "Show tips" setting. Best gear finds the full set in one pass, recommends items whose base stats win even if their effect can't be valued, explains each swap; `/gsc compare`. Crests skip slots Best gear replaces. Vendor list skips PvP, utility and special-effect items; right-click to never suggest vendoring. Probe measures your own damage per second for damage-proc estimates.
- v0.6.3: fixed a Sim crash reading item levels.

## New in v0.6 (gear sim)
- Built-in stat estimate per spec (all 40, single-target and multi-target weights from Midnight Season 2 guides, with diminishing returns). Not SimC: an estimate.
- Item tooltips show "+X% (single target) / +Y% (multi-target)"; world quest rewards and Great Vault choices show their % too.
- Best gear (Gear & crests tab): checks equipped + bag gear, single and paired swaps, weapons as one unit, tier bonus kept in mind. Spec and profile (Auto / Single target / Multi-target) choices. Equip all (out of combat).
- Catalyst picks the pieces you'll keep longest: kept by Best gear, then track, then item level, then slots whose token boss you don't already kill.
- Crest upgrades ranked by % damage per crest.
- Safe to vendor list with reasons ("Sell / send to alt" for warbound or BoE items).
- Testing log now includes a playstyle probe (what Midnight lets addons read after a fight).
- `/gsc sim`, `/gsc weights`.
- v0.6.2: real proc rates from Wowhead for 31 of 33 proc trinkets and weapons.
- v0.6.1: trinket and weapon special effects are estimated (on-use uptime from cooldowns, procs from a researched list of 55 Season 2 items or an assumed rate, damage procs against a rough damage baseline). Tooltips say "Estimate: includes special effects (reasons)". Estimated items are never listed as safe to vendor. `/gsc effects` shows what was read.

## New in v0.5 (UI pass)
- New look: Inter font (bundled, OFL license in Media/), flat dark panels with gold accents.
- Tabs: Plan ("Do this now" card, time chips, Then list, See everything), Great Vault (3×3 grid with what unlocks each slot; click a tip to put it first in today's plan), Gear & crests, This week. Settings behind the gear icon.
- The tracker is now objective-style text on screen: current task with steps, next tasks, vault bars. Right-click the header to lock, Ctrl + wheel to scale.

## New in v0.4
- Completion is detected automatically (Prey by quest name, reward chests/caches when opened, delves, dungeons, M+, raid bosses). No Done button; Skip has Undo, right-click restores.
- Learns real item levels from your loot and real run/queue times from your play ("your avg").
- World quest upgrades: lists active world quests whose reward beats that slot.
- Weekly events (Vaults of Atal'Utek, Purging the Vaults, Soiree, Abundance, Haranir, Stormarion, Amani Abyss, Special Assignments, Apex Cache), Labyrinth of Kindo'jan, renown gear, catch-up for fresh 90s.
- Crest upgrades list the exact items; unusable crests suggest trading up. "Open your Great Vault" task.
- Tier set: pieces/4, missing slots, which bosses drop them, Catalyst charges.
- Plan tracker is resizable (drag the corner); taller shows more upcoming tasks.
- `/gsc learned`, `/gsc weekly`.
- v0.4.1: "Testing log" checkbox (bottom right of the planner; same as `/gsc log`, stays on until unticked), lighter logging, 1,000-entry log.

## New in v0.3
- Minimap button (on by default; checkbox in the planner). Left-click: planner. Right-click: plan tracker.
- Plan tracker: small, scalable (Ctrl + mouse wheel) window with the current task (Done / Skip) and what's next.
- Dungeon role: pick the role you queue as (Auto, Tank, Healer, DPS). Queue time depends on it.
- "Show hidden tasks" explains why something isn't suggested (no upgrade, ilvl too low, done this week).
- `/gsc slack <n>` loosens the item-level cutoffs; `/gsc resetweek` clears Done/Skip marks.

## New in v0.2
- Crests: reads each item's upgrade track ("Champion 3/6"), counts the crests you hold, and adds the
  value of each task's crest reward to its score, but only for upgrades you can still use.
- "Spend crests" row when you already hold enough for upgrades.
- Extra time: the two best crest farms you didn't plan are marked with a diamond; the footer shows spare minutes.
- Weekly tracking for Prey gear (2/difficulty) and gear caches. Needs trigger IDs: run `/gsc log`, do a
  Nightmare Prey and open a cache, then `/gsc dumplog` and send me the output.

## Commands
- `/gsc` toggle window · `/gsc key 8` highest key you'll run · `/gsc raid heroic` highest raid difficulty
- `/gsc solo` solo-only toggle · `/gsc sim` · `/gsc compare` · `/gsc effects` · `/gsc time 45` today's budget · `/gsc log` / `/gsc dumplog` / `/gsc weekly` · `/gsc help`

## Tuning
All item levels, run times, drop rates and recommended ilvls are in `Data.lua`.
Entries marked `approx = true` are guesses (heroic dungeon loot, ritual sites, raid vault ilvl, shard source rates).
Swap the tables when Season 3 (patch 12.2) lands.

## Known v1 limits
- Prey/cache tracking is inactive until trigger IDs are filled in (see /gsc log).
- Raid lockout assumes bosses are killed in order.
- Delve crest amounts are placeholders (10/run); Ritual Site crests are unknown.
