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

-- help exists for every new task
for _, id in ipairs({ "agmera_", "aztarec", "info_talebound", "labyrinth_myth" }) do ok(ns.HelpData.tasks[id], "help for " .. id) end

if bad > 0 then print("FAIL " .. bad); os.exit(1) end
print("all passed (" .. pass .. ")")
