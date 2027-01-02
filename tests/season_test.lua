-- Season data and one-time sources: crest discounts, free ranks, trade-ups, Wah'du, renown.
local pass, bad = 0, 0
local function ok(c, m) if c then pass = pass + 1 else bad = bad + 1; print("FAIL " .. m) end end
local function near(a, b) return math.abs((a or -99) - b) < 1e-6 end

local gear, avg, tracks, cur, items, earned, renown, marks, flags = {}, 296, {}, {}, {}, {}, {}, {}, {}
local function allSlots(v) for _, s in ipairs({ 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17 }) do gear[s] = v end end
allSlots(296)
function GetAverageItemLevel() return avg, avg end
function GetInventoryItemLink(_, s) return gear[s] and ("item:" .. s) end
C_Item = { GetDetailedItemLevelInfo = function(l) return gear[tonumber((l:match("item:(%d+)")))] end,
  GetItemInfoInstant = function() return 1, nil, nil, "INVTYPE_WEAPON", nil, 2, 1 end,
  GetItemInfo = function() end, GetItemCount = function(id) return items[id] or 0, "extra" end }
C_Container = { GetContainerNumSlots = function() return flags.noBags and 0 or 16 end }
C_TooltipInfo = { GetInventoryItem = function(_, s) return { lines = tracks[s] and { { leftText = "Upgrade Level: " .. tracks[s] } } or {} } end }
C_CurrencyInfo = { GetCurrencyListSize = function() return 0 end, GetCurrencyInfo = function(id) return { quantity = cur[id] or 0, maxQuantity = 0 } end }
C_ItemUpgrade = { GetHighWatermarkForItem = function(l) return marks[tonumber((l:match("item:(%d+)")))] or 0, 999 end }
-- real return order: id, name, points, completed, month, day, year, description, flags, icon, reward, isGuild, wasEarnedByMe
function GetAchievementInfo(id)
  local e = earned[id]
  return id, "A" .. id, 0, e ~= nil, nil, nil, nil, "", 0, 1, "", false, e == "me", nil
end
C_MajorFactions = { GetMajorFactionIDs = function() local t = {}; for i = 1, #renown do t[i] = i end return t end,
  GetMajorFactionData = function(i) return { name = renown[i][1], renownLevel = renown[i][2] } end }
C_WeeklyRewards = { GetActivities = function() return {} end, HasAvailableRewards = function() return false end }
C_QuestLog = { IsQuestFlaggedCompleted = function() return false end }
C_DateAndTime = { GetSecondsUntilWeeklyReset = function() return 5000 end }
C_Timer = { After = function() end }
function GetNumSavedInstances() return 0 end
function GetNumSpecializations() return 1 end
function GetSpecializationInfo() return 1, nil, nil, nil, "DAMAGER" end
function GetSpecialization() return 1 end
function GetSpecializationRole() return "DAMAGER" end
function UnitLevel() return 90 end
function UnitClass() return "Mage", "MAGE" end
function UnitName() return "Tester" end
function GetRealmName() return "Realm" end
function time() return 1000 end
function CreateFrame() return { RegisterEvent = function() end, SetScript = function() end } end

local ns = {}
for _, f in ipairs({ "Data", "EventsData", "CrestData", "HelpData", "Core", "Crests", "Sources" }) do
  assert(loadfile("../GearScout/" .. f .. ".lua"))("GearScout", ns)
end
local GS, D = ns.GS, ns.Data
GearScoutDB = nil; GS:InitDB(); GS.db.showHidden = true
local function reset()
  GearScoutDB = nil; GS:InitDB(); GS.db.showHidden = true
  for _, t in ipairs({ tracks, cur, items, earned, renown, marks, flags }) do for k in pairs(t) do t[k] = nil end end
  avg = 296; allSlots(296)
end
local function find(id) for _, t in ipairs(GS:BuildTasks()) do if t.id == id then return t end end end
local HERO, CHAMP = 3445, 3444

-- data
local key = {}; for _, k in ipairs(D.keystones) do key[k.level] = k end
ok(key[6].loot == 305 and key[8].loot == 308 and key[10].loot == 311 and key[9], "key loot")
ok(D.crests.sources.keystone[9].crest == "myth" and D.crests.sources.delve[11].amount == 15, "crest sources")
for _, k in ipairs(D.keystones) do ok(D.crests.sources.keystone[k.level], "crests for +" .. k.level) end
ok(D.raid.difficulties[1].vault == 292 and D.raid.difficulties[4].vault == 334, "raid vault")

-- Warband discount: half only when someone else earned it, and remembered
tracks[1] = "Champion 1/6"; cur[CHAMP] = 40; GS:Scan()
ok(GS.crest.cost.champion == 20 and GS.crest.ready.champion.n == 2, "full price: 40 crests = 2 ranks")
earned[62412] = "alt"; GS:Scan()
ok(GS.crest.cost.champion == 10 and GS.crest.ready.champion.n == 4, "half price: 40 crests = 4 ranks")
ok(GS.crest.cost.hero == 20, "discount only for its own track")
earned[62412] = nil; GS:Scan()
ok(GS.crest.cost.champion == 10, "achievement remembered across characters")
earned[62412] = "me"; GS:Scan()
ok(GS.crest.cost.champion == 20, "no Warband discount for the character that earned it")

-- free ranks up to the slot's best item level
reset(); tracks[1] = "Champion 1/6"; marks[1] = 298; GS:Scan()
ok(GS.crest.ready.champion.n == 2, "ranks up to the watermark are free with 0 crests")
local t = find("spend_crests")
ok(t and t.steps[1]:find("free"), "step says free: " .. tostring(t and t.steps[1]))
ok(near(GS:CrestGain("champion", 20), 4), "new crests are valued on the first paid rank (298 -> 302)")

-- v0.6.18: ranks are bought in order, even though 3 -> 4 (+4) gains more than 2 -> 3 (+3)
local HEROK = "Hero 2/6"
reset(); tracks[5] = HEROK; tracks[10] = "Champion 2/6"; cur[HERO] = 20; cur[CHAMP] = 20; t = find("spend_crests")
local txt = table.concat(t and t.steps or {}, "\n")
ok(txt:find("Chest: Hero 2/6 %-> 3/6 %(%+3 ilvl"), "chest offers its next rank: " .. txt)
ok(txt:find("Hands: Champion 2/6 %-> 3/6 %(%+3 ilvl"), "hands offer their next rank: " .. txt)
ok(near(GS:CrestGain("hero", 20), 4), "the next 20 crests are worth rank 4")
cur[HERO] = 40; t = find("spend_crests")
ok(table.concat(t.steps, "\n"):find("Chest: Hero 2/6 %-> 4/6 %(%+7 ilvl"), "two affordable ranks read 2/6 -> 4/6")
do -- buying order on its own
  local function U(slot, rank, pct, x)
    local u = { slot = slot, rank = rank, pct = pct, gain = 3, cost = 20 }
    for k, v in pairs(x or {}) do u[k] = v end
    return u
  end
  local function seq(list) local o = {}; for _, u in ipairs(list) do o[#o + 1] = u.slot .. ":" .. u.rank end; return table.concat(o, " ") end
  local out, r = GS:OrderRanks({ U(5, 4, 0.9), U(5, 3, 0.2), U(6, 3, 0.3) }, 20)
  ok(seq(out) == "6:3 5:3 5:4" and r.n == 1, "best next rank first: " .. seq(out))
  out, r = GS:OrderRanks({ U(5, 3, 0.9), U(6, 2, 0.1, { cost = 0 }) }, 0)
  ok(seq(out) == "6:2 5:3" and r.n == 1, "free rank first: " .. seq(out))
  -- a bag item that needs two ranks to beat the worn one is bought whole or not at all
  local a, b = U(14, 3, 0.5, { bagLink = "x" }), U(14, 4, 0.5, { bagLink = "x" })
  a.pack = { a, b }; b.pack = a.pack
  out, r = GS:OrderRanks({ a, b, U(5, 3, 0.1) }, 20)
  ok(seq(out) == "5:3 14:3 14:4" and r.n == 1, "half a package is never funded: " .. seq(out))
  out, r = GS:OrderRanks({ a, b, U(5, 3, 0.1) }, 40)
  ok(seq(out) == "14:3 14:4 5:3" and r.n == 2, "a whole package is: " .. seq(out))
end

-- trade-ups: 30 for 10, only when unlocked on this character
reset(); tracks[1] = "Hero 1/6"; cur[CHAMP] = 70
ok(not find("trade_champion"), "no trade without the achievement")
earned[62412] = "alt"; ok(not find("trade_champion"), "another character's achievement doesn't unlock trades")
earned[62412] = "me"; t = find("trade_champion")
ok(t and t.title:find("Trade 60 champion crests up into 20 hero"), "trade in bundles: " .. tostring(t and t.title))

-- Wah'du
reset(); gear[7] = 280
t = find("labyrinth_myth")
ok(t and near(t.value, 41 / 16 / 3) and t.count == 3 and not t.hidden and t.detail:find("Legs %+41"), "fragment quest valued at a third of the best slot")
items[285065] = 3; t = find("labyrinth_myth")
ok(t and t.title:find("^Buy") and near(t.value, 41 / 16), "3 fragments: buy now")
flags.noBags = true; items[285065] = 0; GS:BuildTasks(); flags.noBags = nil; items[285065] = 3; GS:BuildTasks()
ok(select(2, GS:FragmentsSeen(D.labyrinth.wahdu)) == 3, "bags not loaded at login doesn't double count")
items[285065] = 0; ok(find("labyrinth_myth"), "after the first item, quests again")
for i = 1, 3 do items[285065] = i; GS:BuildTasks() end
items[285065] = 0; ok(not find("labyrinth_myth"), "hidden after both items")
reset(); avg = 270; allSlots(270); t = find("labyrinth_myth")
ok(t and t.hidden, "not suggested below Tier 8 gear")

-- renown: only when reached
reset(); allSlots(270)
ok(not find("renown_1"), "unknown renown is not suggested")
renown[1] = { "Zul'jarra's Forces", 8 }; ok(not find("renown_1"), "renown 8 is not enough")
renown[1][2] = 9; t = find("renown_1"); ok(t and t.title:find("Wrist 292"), "bracers at renown 9")
renown[2] = { "Silvermoon Court", 9 }; t = find("renown_3"); ok(t and t.title:find("279"), "helm is Veteran 279")

-- testing log snapshot
local logged = {}
ns.Tracker = { log = {}, IsLogging = function() return true end, AddLog = function(_, k, s) logged[#logged + 1] = k .. " " .. s end }
GS:BuildTasks(); GS:BuildTasks()
ok(#logged == 1 and logged[1]:find("^season adventurer cost=20"), "season snapshot logged once")
ns.Tracker = nil

-- Agmera and Marl
local MARL = 3316
reset(); allSlots(285); avg = 285; cur[MARL] = 1600
t = find("agmera_buy"); ok(t and t.count == 2 and near(t.value, 7 / 16), "buy with 1600 Marl: two boxes")
ok(not find("agmera_farm"), "no farming while a box is affordable")
cur[MARL] = 100; t = find("agmera_farm")
ok(t and t.hidden and t.reason:find("first"), "weekly Nightmare hunts come first")
ns.Tracker = { Remaining = function() return 0 end }
t = find("agmera_farm"); ok(t and not t.hidden and t.count == 4 and t.value >= 7 / 16 * 200 / 750 - 1e-6, "650 Marl short = 4 hunts")
allSlots(292); t = find("agmera_farm"); ok(not t, "no Marl farming once every slot is 292")
-- few slots left for a random box: still a task, but called a gamble
allSlots(300); gear[7] = 280; gear[8] = 280; t = find("agmera_farm")
ok(t and not t.hidden and t.steps[1]:find("^GAMBLE: only 2 of your") and #t.steps == #D.preySteps + 1 and t.notes[1]:find("Nebulous Voidcore") and t.notes[1]:find("alts"), "gamble step and note: " .. tostring(t and t.steps[1]))
cur[MARL] = 800; t = find("agmera_buy"); ok(t and t.steps[1]:find("^GAMBLE") and t.notes[1]:find("no other purpose"), "buying is called a gamble too")
allSlots(280); t = find("agmera_buy"); ok(t and not t.steps and not t.notes, "no warning while most slots can use one")
ns.Tracker = nil

-- Prey tips
reset(); t = find("prey_nightmare"); ok(t and t.steps and t.steps[1]:find("world quest"), "hunt steps")

-- Azta'rec
reset(); tracks[1] = "Hero 1/6"; t = find("aztarec")
ok(t and t.title:find("%(%?%): 30 Hero crests") and t.value > 0, "? at Tier 8 gear: " .. tostring(t and t.title))
local realInfo = GetAchievementInfo
function GetAchievementInfo(id) if id == 63331 then return id, "My Venomous Nemesis", 0, true, 1, 1, 1, "", 0, 1, "", false, true end return realInfo(id) end
ok(not find("aztarec"), "? hidden once beaten")
avg = 310; t = find("aztarec"); ok(t and t.title:find("%?%?") and t.title:find("30 Myth"), "?? when geared")
earned[63332] = "alt"; ok(find("aztarec"), "an alt's kill doesn't hide it (per character)")
earned[63332] = "me"; ok(not find("aztarec"), "?? hidden once beaten")
GetAchievementInfo = realInfo

-- Talebound note
reset(); t = find("info_talebound"); ok(t and #t.steps == 2, "caches that aren't upgrades are left out")
allSlots(285); t = find("info_talebound")
ok(t and #t.steps == 3 and t.cat == "blocked", "three caches listed, information only")
earned[64423] = "alt"; t = find("info_talebound"); ok(t and #t.steps == 2, "earned by anyone in the Warband is dropped")
earned[64424] = "alt"; earned[64425] = "alt"; ok(not find("info_talebound"), "note gone when all are earned")
reset(); local ts = GS:BuildTasks(); GS:Plan(ts, 600)
for _, x in ipairs(ts) do if x.id == "info_talebound" then ok(not x.planned, "never planned") end end

-- tier: only this season's sets count
local setOf, tomtom, printed, pinned = {}, nil, {}, nil
function C_Item.GetItemInfo(l)
  local s = tonumber((l:match("item:(%d+)")))
  return "I", l, 4, gear[s], 80, "", "", 1, "", 1, 0, 4, 1, 1, 10, setOf[s]
end
local setNames = { [2001] = "Primal Leywarden\226\128\153s Attire", [1500] = "Voidbreaker's Accordance", [1600] = "Some Crafted Set" }
function C_Item.GetItemSetInfo(id) return setNames[id] end
ok(GS:IsSeasonTier(2001) and not GS:IsSeasonTier(1500) and not GS:IsSeasonTier(1600), "only this season's sets are tier")
for _, n in ipairs(D.tier.setNames) do setNames[1] = n; ok(GS:IsSeasonTier(1), n) end
ok(#D.tier.setNames == 13, "a set for every class")
local MANA, UNBOUND = 3465, D.tier.catalyst.unboundID
reset(); setOf[1] = 1500; gear[7] = 292; tracks[7] = "Champion 1/6"; cur[MANA] = 1
ok(GS:TierState().have == 0, "old set piece is not counted")
ok(not find("tier_catalyst"), "one piece from 0/4 is not suggested")
t = find("tier_catalyst_wait"); ok(t and t.title:find("0/4") and t.detail:find("1 charge "), "wait note: " .. tostring(t and t.detail))
setOf[1] = 2001; ok(GS:TierState().have == 1, "this season's tier is counted")
setOf[1] = nil
local function allTracks(tr) for _, s in ipairs({ 1, 3, 5, 7, 10 }) do tracks[s] = tr end end
allTracks("Champion 1/6"); cur[MANA] = 3
ok(not find("tier_catalyst"), "3 charges, Champion pieces: wait for 4")
cur[MANA] = 5; t = find("tier_catalyst"); ok(t and t.title:find("make 4 tier pieces %(0/4 %-> 4/4%)"), "4 ready: do all four")
cur[MANA] = 3; tracks[1] = "Hero 1/6"; ok(not find("tier_catalyst"), "one Hero + one Champion still waits")
tracks[3] = "Hero 1/6"; t = find("tier_catalyst"); ok(t and t.title:find("make 2 tier pieces %(0/4 %-> 2/4%)"), "two Hero pieces: 2-set, third charge kept")
allTracks("Champion 1/6"); earned[UNBOUND] = "me"; t = find("tier_catalyst"); ok(t and t.title:find("make 2 "), "feat earned: weaker 2-set is fine")
earned[UNBOUND] = nil; setOf[1] = 2001; setOf[3] = 2001; cur[MANA] = 2
t = find("tier_catalyst"); ok(t and t.title:find("make 2 tier pieces %(2/4 %-> 4/4%)"), "finishing the 4-set with weaker pieces")
cur[MANA] = 1; ok(not find("tier_catalyst"), "2/4 -> 3/4 is not suggested")
setOf[1], setOf[3] = nil, nil

-- active task: Silvermoon -> Voidstorm
reset()
local here, voidQuests, wqDone, clock = 2393, true, false, 1000
function time() return clock end
C_Map = { GetBestMapForUnit = function() return here end,
  GetMapInfo = function(id)
    if id == 2537 then return { mapType = 2, name = "Quel'Thalas" } end
    if id == 2405 then return { mapType = 3, parentMapID = 1, name = "Voidstorm" } end -- no continent above it
    if id == 1 then return { mapType = 0, name = "Cosmic" } end
    return { mapType = 3, parentMapID = 2537, name = "Zone" .. id }
  end,
  GetMapChildrenInfo = function(id) return id == 2537 and { { mapID = 2395, name = "Eversong" }, { mapID = 2405, name = "Voidstorm" } } or {} end }
C_TaskQuest = { GetQuestsOnMap = function(m) return m == 2405 and voidQuests and { { questID = 7, mapID = 2405, x = 0.1, y = 0.2 } } or {} end,
  GetQuestInfoByQuestID = function() return "Void Things" end, GetQuestLocation = function() return 0.41, 0.52 end,
  GetQuestTimeLeftSeconds = function() return 3600 end }
C_QuestLog.IsWorldQuest = function() return true end
C_QuestLog.IsQuestFlaggedCompleted = function(q) return q == 7 and wqDone end
function HaveQuestRewardData() return true end
function GetNumQuestLogRewards() return 1 end
function GetQuestLogItemLink() return "|Hitem:7|h[Void Legs]|h" end
C_Item.GetItemInfoInstant = function(l) if l:find("Void Legs") then return 1, nil, nil, "INVTYPE_LEGS", nil, 4, 1 end return 1, nil, nil, "INVTYPE_WEAPON", nil, 2, 1 end
local oldD = C_Item.GetDetailedItemLevelInfo
C_Item.GetDetailedItemLevelInfo = function(l) if l:find("Void Legs") then return 330 end return oldD(l) end
local logs = {}
ns.Tracker = { log = {}, IsLogging = function() return true end, AddLog = function(_, k, s) logs[#logs + 1] = k .. "|" .. s end }
GS.seasonLogged = true
local function active() local ts = GS:BuildTasks(); GS:Plan(ts, 600); return GS.planOrder[1] and GS.planOrder[1].task.id end
cur[MARL] = 0; gear[7] = 285
GS.db.pinned = "wq_7"; ok(active() == "wq_7", "world quest is active in Silvermoon")
GS.db.pinned = nil
allSlots(280); gear[7] = 326; cur[MARL] = 5000 -- now Agmera's boxes are the better deal
here = 2405
ok(active() == "wq_7", "still active after flying to Voidstorm, even with a better task: " .. tostring(active()))
voidQuests = false; clock = clock + 60
ok(active() == "wq_7", "held while the game briefly stops listing it")
GS.db.pinned = "agmera_buy"; ok(active() == "agmera_buy", "Do this now replaces it")
GS.db.pinned = "wq_7"; active(); GS.db.pinned = nil
wqDone = true; ok(active() ~= "wq_7", "moves on when completed")
ok(logs[#logs]:find("^task|World quest: Void Things.* %-> .*no longer offered.*map 2405"), "change logged with zone and reason: " .. tostring(logs[#logs]))
wqDone, voidQuests = false, true; GS.db.activeByChar = {}; GS.db.pinned = "wq_7"; active(); GS.db.pinned = nil
GS:TaskSkip("wq_7", "now"); ok(active() ~= "wq_7", "skipping moves on"); GS:TaskUnskip("wq_7")

-- just after a /reload, before quest data has arrived
GS.db.activeByChar["Tester-Realm"] = { id = "wq_99", title = "Loading quest", t = clock }; GS.planStart = nil
active(); ok(GS.db.activeByChar["Tester-Realm"].id == "wq_99", "record kept during the login grace period")
clock = clock + 30; active(); ok(GS.db.activeByChar["Tester-Realm"].id ~= "wq_99", "replaced once the grace period is over")

-- waypoints
for id, p in pairs(D.waypoints) do ok(p[2] > 0 and p[2] < 100 and p[3] > 0 and p[3] < 100 and type(p[4]) == "string", "waypoint " .. id) end
local w = GS:WayFor(find("wq_7")); ok(w and w.map == 2405 and near(w.x, 0.41) and near(w.y, 0.52), "world quest location")
w = GS:WayFor({ id = "spend_crests" }); ok(w and near(w.x, 0.483) and w.title:find("Cuzolth"), "upgrade vendor")
ok(GS:WayFor({ id = "trade_hero" }).title:find("Vaskarn"), "prefix match")
ok(not GS:WayFor({ id = "mplus", title = "Mythic+ 6" }) and not GS:WayFor({ id = "raid_lfr" }), "no waypoint for queued content")
ok(GS:WayFor({ id = "prey_nightmare" }).title:find("Astalor") and GS:WayFor({ id = "vault_world_x", title = "Vault World: 2x Prey (Hard)" }).title:find("Astalor"), "hunts start at Astalor")
C_TaskQuest.GetQuestInfoByQuestID = function() return "Prey: Snake" end; GS:BuildTasks()
ok(GS:WayFor({ id = "prey_nightmare" }).title == "Prey: Snake", "with a hunt active: its world quest")
C_TaskQuest.GetQuestInfoByQuestID = function() return "Void Things" end; GS:BuildTasks()
C_AreaPoiInfo = { GetDelvesForMap = function(m) return m == 2395 and { 1, 2 } or {} end,
  GetAreaPOIInfo = function(_, p) return { name = "Delve" .. p, atlasName = p == 2 and "delves-bountiful" or "delves-regular", position = { GetXY = function() return 0.3, 0.4 end } } end }
ok(GS:WayFor({ id = "delve" }).title == "Delve2", "bountiful delve from the map")
local realPrint = print
local added, removed = {}, {}
TomTom = { AddWaypoint = function(_, m, x, y, o) added[#added + 1] = { m, x, y, o.title }; return "uid" .. #added end, RemoveWaypoint = function(_, u) removed[#removed + 1] = u end }
print = function(s) printed[#printed + 1] = s end
GS:SetWaypoint({ id = "spend_crests" }); GS:SetWaypoint({ id = "agmera_buy" })
ok(#added == 2 and #removed == 1 and removed[1] == "uid1" and added[2][4] == "GearScout: Agmera", "TomTom: old GearScout waypoint replaced")
TomTom = nil; UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { m, x, y } end }
C_Map.SetUserWaypoint = function(p) pinned = p end
ok(GS:SetWaypoint({ id = "agmera_buy" }) == "map pin" and pinned[1] == 2393, "without TomTom: the game's map pin")
ok(GS:SetWaypoint({ id = "mplus" }) == nil and printed[#printed]:find("couldn't"), "says so when there's no spot")
print = realPrint; ns.Tracker = nil

-- Prey: one task, hardest first
local role, flagged, onq, objs, ready = "DAMAGER", {}, {}, {}, {}
function GetSpecializationRole() return role end
C_TaskQuest = nil
C_QuestLog.IsQuestFlaggedCompleted = function(q) return flagged[q] or false end
C_QuestLog.IsOnQuest = function(q) return onq[q] or false end
C_QuestLog.GetQuestObjectives = function(q) return objs[q] end
C_QuestLog.ReadyForTurnIn = function(q) return ready[q] or false end
local function preys() local n, l = 0, nil; for _, x in ipairs(GS:BuildTasks()) do if x.id:find("^prey_") then n, l = n + 1, x end end return n, l end
local function at(v) reset(); avg = v; allSlots(v); return preys() end
local n; n, t = at(275); ok(n == 1 and t.id == "prey_nightmare" and t.detail:find("drop to Prey %(Hard%)"), "damage dealer at 275: Nightmare only")
n, t = at(274); ok(n == 1 and t.id == "prey_hard" and t.detail:find("drop to Prey %(Normal%)"), "274: Hard")
role = "TANK"; n, t = at(265); ok(t.id == "prey_nightmare", "tank at 265: Nightmare"); n, t = at(264); ok(t.id == "prey_hard", "tank at 264: Hard"); role = "DAMAGER"
n, t = at(200); ok(n == 1 and t.id == "prey_normal", "fresh: Normal")
at(276); for _, x in ipairs(GS:BuildTasks()) do ok(not x.title:find("Prey %(Normal%)") and not x.title:find("Prey %(Hard%)"), "no easier hunts in Vault tasks: " .. x.title) end
local capped = { prey_nightmare = true }
ns.Tracker = { Remaining = function(_, k, l) return capped[k] and 0 or l end }
n, t = at(276); ok(n == 1 and t.id == "prey_hard" and t.detail:find("Prey %(Nightmare%) gear is done"), "Nightmare capped: Hard while 279 still helps")
n, t = at(285); ok(n == 1 and t.id == "prey_nightmare", "Nightmare capped, Hard gear no help: Nightmare again")
ns.Tracker = nil

-- weekly quests
reset(); avg = 285; allSlots(285); t = find("weekly_pickup")
ok(t and #t.steps == 2 and t.steps[1]:find("Trailing Xal'atath") and t.steps[1]:find("if offered") and t.steps[2]:find("choose Prey"), "both weeklies to pick up: " .. tostring(t and t.steps[2]))
ok(GS:WayFor(t).title:find("Liadrin"), "one waypoint for both")
GS.db.activeByChar = {}; local ts2 = GS:BuildTasks(); GS:Plan(ts2, 60); ok(GS.planOrder[1].task.id == "weekly_pickup", "pickup comes first")
GS.db.activeByChar = { ["Tester-Realm"] = { id = "prey_nightmare", title = "x", t = clock } }
ts2 = GS:BuildTasks(); GS:Plan(ts2, 60); ok(GS.planOrder[1].task.id == "prey_nightmare" and GS.planOrder[2].task.id == "weekly_pickup", "but doesn't interrupt the active task")
allSlots(330); avg = 330; ok(find("weekly_pickup") and not find("weekly_pickup").hidden, "still shown when geared (Spark)")
reset(); avg = 285; allSlots(285); local before = find("prey_nightmare").value
onq[93910] = true; objs[93910] = { { numFulfilled = 1, numRequired = 3 } }
t = find("weekly_pickup"); ok(t and #t.steps == 1 and t.steps[1]:find("Xal"), "Unity picked up: only the other one left")
t = find("prey_nightmare"); ok(t.value > before and t.detail:find("^Also counts for Unity %(1/3%)"), "hunts credited with progress: " .. t.detail)
ok(not (find("delve") or { detail = "" }).detail:find("Unity"), "Delves not credited for the Prey option")
objs[93910][1].numFulfilled = 3; ready[93910] = true; t = find("weekly_turnin")
ok(t and t.steps[1]:find("Unity Against the Void %(Prey%) to Lady Liadrin"), "turn-in reminder")
onq[93910], ready[93910] = nil, nil; flagged[93744], flagged[93910] = true, true
ok(not find("weekly_turnin") and #find("weekly_pickup").steps == 1, "Unity done")
onq[98172] = true; ok(not find("weekly_pickup"), "nothing left to pick up")
ok((find("dng_m0") or {}).detail:find("Trailing Xal"), "dungeons count for Trailing Xal'atath")
flagged[98172] = true; onq[98172] = nil; ok(not find("weekly_pickup"), "both done")
flagged = {}; GS:Progress().absent = { xal = true }; ok(#find("weekly_pickup").steps == 1, "not offered this week")
ok(not find("event_apex"), "old Apex Cache task is gone")
t = find("prey_nightmare"); ok(t.notes and table.concat(t.notes, " "):find("Nightmarish Task"), "flute note")
flagged[94446] = true; t = find("prey_nightmare"); ok(not table.concat(t.notes or {}, " "):find("Nightmarish Task"), "flute note gone once done")
flagged = {}

-- Coffer Keys: only at Tier 8+, and every lower Delve step says so
local realCur = GS.CurrencyInfo
local keysHeld = 2
GS.CurrencyInfo = function(self, name)
  if name == D.keys.keyCurrencyName then return { quantity = keysHeld, cap = 0, earned = 0, found = true } end
  return realCur(self, name)
end
local function text(x) return table.concat({ x.title or "", x.detail or "", table.concat(x.steps or {}, " "), table.concat(x.notes or {}, " ") }, " ") end
local function atIlvl(v) reset(); avg = v; allSlots(v); return GS:BuildTasks() end
for _, v in ipairs({ 240, 262, 270, 275, 282 }) do
  for _, held in ipairs({ 0, 2 }) do
    keysHeld = held
    local seen = 0
    for _, x in ipairs(atIlvl(v)) do
      if not x.hidden then
        ok(not x.title:find("Bountiful"), v .. ": no Bountiful task: " .. x.title)
        if x.id:find("^vault_world") and x.title:find("Delve") then
          seen = seen + 1
          ok(x.title:find("non%-bountiful", 1) and x.steps[1]:find("DON'T USE YOUR KEY") and x.steps[2]:find("T8 opens at 283"), v .. ": warned: " .. text(x))
        end
        ok(x.id ~= "labyrinth", v .. ": Labyrinth chests need keys")
      end
    end
    ok(seen > 0, v .. ": regular Delves still suggested")
    t = find("delve"); ok(t and t.cat == "blocked" and t.value == 0 and t.title:find("Save your Coffer Keys for Tier 8 %(item level 283%+%)"), v .. ": save note")
    ok((t.detail:find("2 keys") ~= nil) == (held == 2), "says how many keys: " .. t.detail)
  end
end
keysHeld = 2
atIlvl(275); t = nil
for _, x in ipairs(GS:BuildTasks()) do if x.id:find("^vault_world_T6 Delve") then t = x end end
ok(t and t.steps[2]:find("^T6 for now: your item level is 275"), "highest tier in reach, with the reason")
local low = GS:ShardValue(); ok(low > 0, "shards keep a value"); D.delves[6].loot = 999; ok(near(GS:ShardValue(), low), "shards are valued at Tier 8, not your current tier"); D.delves[6].loot = 282
ok(find("weekly_pickup").steps[1]:find("DON'T USE YOUR KEY") and find("weekly_pickup").steps[2]:find("DON'T USE YOUR KEY"), "weekly pickup warns")
onq[93909] = true; objs[93909] = { { numFulfilled = 0, numRequired = 3 } }
ok(not find("delve_regular"), "vault Delves already cover the weekly")
local realVault = GS.AddVaultTasks; GS.AddVaultTasks = function() end
t = find("delve_regular"); ok(t and t.value > 0 and t.title == "T6 Delve (non-bountiful)" and t.steps[1]:find("DON'T USE YOUR KEY") and t.detail:find("Unity"), "Delve weekly gets a regular Delve")
atIlvl(283); ok(not find("delve_regular") and find("delve").detail:find("Unity"), "at Tier 8 the Bountiful task covers it")
GS.AddVaultTasks = realVault; onq[93909] = nil
atIlvl(283); t = find("delve"); ok(t.title == "Bountiful Delve T8" and t.cat == "loot" and t.count == 2, "keys suggested from 283")
ok(text(t):find("highest tier you're comfortable with") and not text(t):find("T11"), "encourages the highest comfortable tier")
local bount; for _, x in ipairs(GS:BuildTasks()) do if x.title:find("T8 Bountiful Delve") then bount = true end; ok(not (x.steps and x.steps[1] == GS.NO_KEY), "no warning step at T8") end
ok(bount, "Bountiful vault option at T8")
keysHeld = 0; ok(find("delve").cat == "prereq", "no keys at T8: earn one"); keysHeld = 2
atIlvl(294); GS.avg = 303; ok(table.concat(GS:DelveNotes(), " "):find("T11 is optional"), "T11 note from 303")
-- a tier finished this week counts, even under its item level
local cleared = { [7] = 1 }
ns.Tracker = { Remaining = function(_, _, l) return l end, Delves = function(_, tier) return cleared[tier] or 0 end }
atIlvl(270); ok(GS:BestDelveTier(true).tier == 7 and not GS:KeysWorthIt(), "cleared T7: suggest T7, still no key")
cleared[8] = 1; ok(GS:KeysWorthIt() and find("delve").title == "Bountiful Delve T8", "cleared T8: keys are fine")
ns.Tracker = nil; GS.CurrencyInfo = realCur

-- help exists for every new task
for _, id in ipairs({ "weekly_", "agmera_", "aztarec", "info_talebound", "labyrinth_myth" }) do ok(ns.HelpData.tasks[id], "help for " .. id) end

if bad > 0 then print("FAIL " .. bad); os.exit(1) end
print("all passed (" .. pass .. ")")
