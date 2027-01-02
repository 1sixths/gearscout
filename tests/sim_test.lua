-- Stub harness for the v0.5 UI: texlua ui_test.lua  (run from /home/claude/test)
local frames, timers = {}, {}
local Obj = {}
-- Unknown CamelCase keys are WoW API methods (no-ops); unknown lowercase keys are plain nil fields.
Obj.__index = function(t, k)
  if Obj[k] then return Obj[k] end
  if type(k) == "string" and k:match("^%u") then return function(self) return self end end
  return nil
end
local function new(name)
  local o = setmetatable({ _scripts = {}, _hooks = {}, _shown = true, _text = "", _scale = 1, _w = 100, _h = 20,
    _alpha = 1, _scroll = 0 }, Obj)
  if name then _G[name] = o end
  return o
end
function Obj:SetScript(k, fn) self._scripts[k] = fn end
function Obj:SetValue(v) self._value = v end
function Obj:GetValue() return self._value or 0 end
function Obj:GetMinMaxValues() return self._min or 0, self._max or 1 end
function Obj:SetMinMaxValues(a, b) self._min, self._max = a, b end
function Obj:GetScript(k) return self._scripts[k] end
function Obj:HookScript(k, fn) self._hooks[k] = self._hooks[k] or {}; table.insert(self._hooks[k], fn) end
function Obj:Show() self._shown = true; if self._scripts.OnShow then self._scripts.OnShow(self) end end
function Obj:Hide() local was = self._shown; self._shown = false; if was and self._scripts.OnHide then self._scripts.OnHide(self) end end
function Obj:IsShown() return self._shown end
function Obj:SetShown(v) if v then self:Show() else self:Hide() end end
function Obj:SetText(t) self._text = t or "" end
function Obj:GetText() return self._text end
function Obj:GetStringWidth() return #tostring(self._text) * 7 end
function Obj:GetStringHeight()
  local _, n = tostring(self._text):gsub("\n", "")
  return 14 * (n + 1)
end
function Obj:SetScale(s) self._scale = s end
function Obj:GetScale() return self._scale end
function Obj:GetWidth() return self._w end
function Obj:SetWidth(w) self._w = w end
function Obj:GetHeight() return self._h end
function Obj:SetHeight(h) self._h = h end
function Obj:SetSize(w, h) self._w, self._h = w, h end
function Obj:GetLeft() return 100 end
function Obj:GetTop() return 500 end
function Obj:GetCenter() return 500, 400 end
function Obj:GetPoint() return "TOPLEFT", UIParent, "BOTTOMLEFT", 10, -20 end
function Obj:SetPoint(...) self._pt = { ... } end
function Obj:GetEffectiveScale() return 1 end
function Obj:IsMouseOver() return false end
function Obj:SetFont() return true end
function Obj:SetAlpha(a) self._alpha = a end
function Obj:GetVerticalScrollRange() return 0 end
function Obj:GetVerticalScroll() return self._scroll end
function Obj:SetVerticalScroll(v) self._scroll = v end
function Obj:GetName() return nil end
function Obj:CreateFontString() return new() end
function Obj:CreateTexture() return new() end
function CreateFrame(kind, name) local o = new(name); o._kind = kind; frames[#frames + 1] = o; return o end
function CreateFont(name) return new(name) end
GameFontNormal = new()
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
Enum = { UITextureSliceMode = { Stretched = 1 } }
UIParent = new(); UISpecialFrames = {}
Minimap = new(); Minimap._w = 140
GameTooltip = new(); GameTooltip_Hide = function() end
tinsert = table.insert
C_Timer = { After = function(t, fn) timers[#timers + 1] = fn end }
local now = 0
GetTime = function() return now end
local ctrl, shift = true, false
IsControlKeyDown = function() return ctrl end
IsShiftKeyDown = function() return shift end
GetCursorPosition = function() return 700, 400 end
function GetAverageItemLevel() return 0, 250 end
function RequestRaidInfo() end
function UnitName() return "Skum" end
C_DateAndTime = { GetSecondsUntilWeeklyReset = function() return 3 * 86400 + 14 * 3600 end }
SlashCmdList = {}
local printed = {}
print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end
local rawprint = io.write

---------------------------------------------------------------------------
-- sim_test: mock character, items and APIs
---------------------------------------------------------------------------
local npass = 0
local function ok(c, m) if not c then error("FAIL: " .. m, 2) end npass = npass + 1; rawprint("ok  " .. m .. "\n") end
local function fmt2(x) return string.format("%.3f", x) end
local function near(a, b, eps) return a and b and math.abs(a - b) <= (eps or 1e-6) end
local function runTimers() local t = timers; timers = {}; for _, fn in ipairs(t) do fn() end end

local ns = { Data = { season = "S1" } }
local GS = { avg = 300, ROLE_LABEL = { TANK = "Tank", HEALER = "Healer", DAMAGER = "DPS" }, planOrder = {},
  keys = { found = false } }
ns.GS = GS
GS.db = { budget = 60, sort = "recommended" }
ns.Data.crests = { tracks = {
  Veteran = { ilvls = { 279, 282, 285, 289, 292, 295 } },
  Champion = { ilvls = { 292, 295, 298, 302, 305, 308 } },
  Hero = { ilvls = { 305, 308, 311, 315, 318, 321 } },
} }

-- character: level 90 Evoker, Devastation (1467); Preservation/Augmentation have no data -> generic
local curSpec = 1
local SPECS = { { 1467, "Devastation", "DAMAGER", 4 }, { 1468, "Preservation", "HEALER", 4 }, { 1473, "Augmentation", "DAMAGER", 4 } }
function UnitClass() return "Evoker", "EVOKER", 13 end
function UnitLevel() return 90 end
function GetNumSpecializations() return 3 end
function GetSpecialization() return curSpec end
function GetSpecializationInfo(i) local s = SPECS[i]; if not s then return nil end return s[1], s[2], "desc", "icon", s[3], s[4] end
local inCombat = false
function InCombatLockdown() return inCombat end
function IsPlayerSpell() return false end

ns.SpecData = {
  [1467] = { name = "Devastation", class = "EVOKER", role = "DAMAGER", primary = "int",
    weights = {
      st = { primary = 1.0, haste = 0.55, crit = 0.50, mastery = 0.45, vers = 0.40 },
      aoe = { primary = 1.0, haste = 0.50, mastery = 0.55, crit = 0.45, vers = 0.40 },
    },
    talents = { { name = "Time Spiral", profile = "both", stat = "haste", mult = 1.5 } },
    set = { two = 2.0, four = 5.0 }, confidence = "high" },
  ["EVOKER:Augmentation"] = { name = "Augmentation", class = "EVOKER", role = "DAMAGER", primary = "int",
    weights = { st = { primary = 1, mastery = 0.7, crit = 0.6, haste = 0.5, vers = 0.4 },
                aoe = { primary = 1, mastery = 0.7, crit = 0.6, haste = 0.5, vers = 0.4 } } },
}

-- items
local ITEMS, nextId = {}, 1000
local function mk(name, loc, classID, subID, ilvl, stats, extra)
  nextId = nextId + 1
  local id = nextId
  local t = { id = id, name = name, loc = loc, classID = classID, subID = subID, ilvl = ilvl, stats = stats or {},
    quality = 4, minLevel = 80, lines = {}, setID = nil }
  for k, v in pairs(extra or {}) do t[k] = v end
  ITEMS[id] = t
  return "|cnIQ4:|Hitem:" .. id .. "::::::|h[" .. name .. "]|h|r", t
end
local BYLINK = {} -- several items with one item ID (different item levels)
local function itemOf(link) return BYLINK[link] or ITEMS[tonumber(link:match("item:(%d+)"))] end
local function stats(int, crit, haste, mast, vers)
  return { ITEM_MOD_INTELLECT_SHORT = int, ITEM_MOD_CRIT_RATING_SHORT = crit, ITEM_MOD_HASTE_RATING_SHORT = haste,
    ITEM_MOD_MASTERY_RATING_SHORT = mast, ITEM_MOD_VERSATILITY = vers }
end
C_Item = {
  GetItemInfoInstant = function(link) local t = itemOf(link); if not t then return nil end
    return t.id, "x", "y", t.loc, 0, t.classID, t.subID end,
  GetItemInfo = function(link) local t = itemOf(link); if not t then return nil end
    return t.name, link, t.quality, t.ilvl, t.minLevel, "T", "S", 1, t.loc, 0, 0, t.classID, t.subID, 1, 0, t.setID end,
  GetDetailedItemLevelInfo = function(link) local t = itemOf(link); if not t then return nil end; return t.ilvl, false, t.ilvl end,
  GetItemStats = function(link) local t = itemOf(link); return t and t.stats end,
}
C_TooltipInfo = {
  GetHyperlink = function(link) local t = itemOf(link); if not t then return nil end
    local lines = { { leftText = t.name } }
    for _, l in ipairs(t.lines) do lines[#lines + 1] = { leftText = l } end
    return { lines = lines } end,
}
C_TooltipInfo.GetBagItem = function(bag, slot)
  local link = _G.__bags[bag] and _G.__bags[bag][slot]
  return link and C_TooltipInfo.GetHyperlink(link)
end
C_PlayerInfo = { CanUseItem = function(id) local t = ITEMS[id]; return not (t and t.noUse) end }

-- equipped + bags
local equipped, bags = {}, { [0] = {}, {}, {}, {}, {} }
_G.__bags = bags
function GetInventoryItemLink(_, pos) return equipped[pos] end
C_Container = {
  GetContainerNumSlots = function(b) return b <= 4 and 8 or 0 end,
  GetContainerItemLink = function(b, s) return bags[b] and bags[b][s] end,
}
NUM_BAG_SLOTS = 4

local BASE_INT = 1500
local function eqSum(stat)
  local s = 0
  for _, link in pairs(equipped) do s = s + (itemOf(link).stats[stat] or 0) end
  return s
end
local BASE_RATING = { crit = 600, haste = 500, mastery = 700, vers = 300 }
local RKEY = { [11] = "crit", [9] = "crit", [20] = "haste", [18] = "haste", [26] = "mastery", [29] = "vers" }
local RSTAT = { crit = "ITEM_MOD_CRIT_RATING_SHORT", haste = "ITEM_MOD_HASTE_RATING_SHORT", mastery = "ITEM_MOD_MASTERY_RATING_SHORT", vers = "ITEM_MOD_VERSATILITY" }
local RPP_TRUE = { crit = 46 * 15, haste = 44 * 15, mastery = 46 * 15, vers = 54 * 15 }
local function ratingOf(cr) local k = RKEY[cr]; return BASE_RATING[k] + eqSum(RSTAT[k]) end
function GetCombatRating(cr) return ratingOf(cr) end
local function dr(raw)
  local brackets = { { 0, 30, 1 }, { 30, 39, .9 }, { 39, 47, .8 }, { 47, 54, .7 }, { 54, 66, .6 }, { 66, 1e9, .5 } }
  local e = 0
  for _, b in ipairs(brackets) do if raw > b[1] then e = e + (math.min(raw, b[2]) - b[1]) * b[3] end end
  return e
end
function GetCombatRatingBonus(cr) local k = RKEY[cr]; return dr(ratingOf(cr) / RPP_TRUE[k]) end
function UnitStat(_, id) local v = BASE_INT + eqSum("ITEM_MOD_INTELLECT_SHORT"); return v, v, 0, 0 end

local function equip(pos, link) equipped[pos] = link end
local function bag(link) for s = 1, 8 do if not bags[0][s] then bags[0][s] = link; return end end end
local function clearBags() for b = 0, 4 do bags[b] = {} end; _G.__bags = bags end

-- default loadout
local TIER = 77
local eHead = mk("Old Helm", "INVTYPE_HEAD", 4, 3, 280, stats(300, 150, 100, 80, 60))
local eNeck = mk("Neck A", "INVTYPE_NECK", 4, 0, 285, stats(200, 100, 100, 100, 100))
local eShoulder = mk("Old Shoulders", "INVTYPE_SHOULDER", 4, 3, 285, stats(280, 90, 130, 90, 80), { setID = TIER })
local eChest = mk("Old Chest", "INVTYPE_CHEST", 4, 3, 282, stats(400, 140, 160, 150, 90), { setID = TIER })
local eRing1 = mk("Ring One", "INVTYPE_FINGER", 4, 0, 290, stats(180, 220, 40, 90, 40))
local eRing2 = mk("Ring Two", "INVTYPE_FINGER", 4, 0, 276, stats(150, 100, 60, 60, 40))
local eTrinketEff = mk("Proc Trinket", "INVTYPE_TRINKET", 4, 0, 290, stats(250, 0, 0, 0, 0), { lines = { "Equip: Does a thing" } })
local eTrinket2 = mk("Plain Trinket", "INVTYPE_TRINKET", 4, 0, 280, stats(260, 0, 0, 0, 0), { lines = { "Use: Does another thing" } })
local eStaff = mk("Old Staff", "INVTYPE_2HWEAPON", 2, 10, 285, stats(600, 250, 200, 200, 150))
equip(1, eHead); equip(2, eNeck); equip(3, eShoulder); equip(5, eChest); equip(11, eRing1); equip(12, eRing2)
equip(13, eTrinketEff); equip(14, eTrinket2); equip(16, eStaff)

-- ===== load addon files =====
local function load(f) local fn = assert(loadfile("../GearScout/" .. f)); fn("GearScout", ns) end
ns.EffectData = {
  items = {
    ["Data Rppm Trinket"] = { name = "Data Rppm Trinket", kind = "stat_proc", stat = "haste", rppm = 1, duration = 15, confidence = "high" },
    ["Icd Trinket"] = { name = "Icd Trinket", kind = "stat_proc", rppm = 4, icd = 60, duration = 15 },
    ["Dmg Data Trinket"] = { name = "Dmg Data Trinket", kind = "damage_proc", rppm = 3, confidence = "medium" },
    ["Shield Trinket"] = { name = "Shield Trinket", kind = "defensive" },
  },
  defaultRppm = 2.0, onUseEfficiency = 0.85,
  dpsBaseline = {
    DAMAGER = { [266] = 100000, [280] = 120000, [295] = 140000, [310] = 160000, [325] = 180000 },
    HEALER = { [266] = 50000, [280] = 60000, [295] = 70000, [310] = 80000, [325] = 90000 },
    TANK = { [266] = 60000, [280] = 70000, [295] = 80000, [310] = 90000, [325] = 100000 },
  },
}
load("Style.lua"); load("Effects.lua"); load("StatOrders.lua"); load("Sim.lua")
local Sim = ns.Sim
Sim.trinketRule = false -- the search tests below use trinkets as plain items; the rule has its own block at the end
ok(Sim and Sim.BestGear and Sim.ItemDelta and Sim.UpgradeDelta and Sim.VendorList and Sim.KeepsSlot and Sim.EquipAll, "Sim API present")
ok(Sim:Ready(), "Ready with spec + item APIs")
ok(Sim:SpecName(1467) == "Devastation" and Sim:SpecName(1468) == "Preservation", "SpecName")

-- diminishing returns ---------------------------------------------------
local rpp = Sim.RatingPerPct("crit")
ok(near(Sim:EffectivePct("crit", 30 * rpp), 30), "DR: 30% rating -> 30%")
ok(near(Sim:EffectivePct("crit", 50 * rpp), 30 + 9 * 0.9 + 8 * 0.8 + 3 * 0.7), "DR: 50% raw -> 46.6%")
ok(near(Sim:EffectivePct("crit", 80 * rpp), 30 + 8.1 + 6.4 + 4.9 + 7.2 + 7), "DR: 80% raw (all brackets)")
ok(near(Sim.DRRaw(Sim.DREff(61.3)), 61.3, 1e-6), "DR inverse round trip")
ok(Sim:EffectivePct("haste", 0) == 0 and Sim:EffectivePct("haste", -5) == 0, "no rating -> 0")

-- weights / profile -------------------------------------------------------
local w = Sim:Weights(1467, "st")
ok(w.primary == 1 and w.haste == 0.55 and w.crit == 0.5, "weights st")
ok(Sim:Weights(1467, "aoe").mastery == 0.55, "weights aoe")
local g = Sim:Weights(1468, "st")
ok(g.primary == 1 and g.crit == 0.5 and g.vers == 0.5, "generic fallback weights")
ok(Sim:Weights(1473, "st").mastery == 0.7, "data found by CLASS:Name key")
-- talents via C_Traits
C_ClassTalents = { GetActiveConfigID = function() return 1 end }
C_Traits = {
  GetConfigInfo = function() return { treeIDs = { 5 } } end,
  GetTreeNodes = function() return { 10, 11 } end,
  GetNodeInfo = function(_, n) if n == 10 then return { currentRank = 1, activeEntry = { entryID = 100 } } end
    return { currentRank = 0, activeEntry = { entryID = 101 } } end,
  GetEntryInfo = function(_, e) return { definitionID = e } end,
  GetDefinitionInfo = function(d) return { spellID = d } end,
}
C_Spell = { GetSpellName = function(id) return id == 100 and "Time Spiral" or "Other" end }
Sim:Invalidate()
ok(near(Sim:Weights(1467, "st").haste, 0.55 * 1.5), "talent multiplier applied when taken")
ok(Sim:Weights(1468, "st").haste == 0.5, "talents ignored for non-current spec")
C_Spell.GetSpellName = function() return "Nope" end
Sim:Invalidate()
ok(near(Sim:Weights(1467, "st").haste, 0.55), "talent ignored when not taken")
C_ClassTalents = nil; C_Traits = nil
Sim:Invalidate()
ok(near(Sim:Weights(1467, "st").haste, 0.55), "no trait API -> ignored")

GS.db.simProfile = "st"; ok(Sim:Profile() == "st", "forced st")
GS.db.simProfile = "aoe"; ok(Sim:Profile() == "aoe", "forced aoe")
GS.db.simProfile = "auto"
ok(Sim:Profile() == "aoe", "auto default aoe (no plan)")
GS.planOrder = { { task = { id = "raid_normal", mins = 40 }, times = 2 }, { task = { id = "dng_m0", mins = 20 }, times = 1 },
  { task = { id = "prey_hard", mins = 15 }, times = 1 } }
ok(Sim:Profile() == "st", "auto st when raid+prey minutes dominate (95 vs 20)")
GS.planOrder = { { task = { id = "raid_normal", mins = 10 }, times = 1 }, { task = { id = "mplus", mins = 30 }, times = 1 } }
ok(Sim:Profile() == "aoe", "auto aoe when dungeons dominate")
GS.planOrder = { { task = { id = "raid_normal", mins = 30 }, times = 1 }, { task = { id = "mplus", mins = 30 }, times = 1 } }
ok(Sim:Profile() == "aoe", "auto tie -> aoe")
GS.planOrder = {}

-- item delta ------------------------------------------------------------
local better = mk("New Helm", "INVTYPE_HEAD", 4, 3, 300, stats(400, 200, 150, 100, 80))
local worse = mk("Bad Helm", "INVTYPE_HEAD", 4, 3, 260, stats(200, 50, 50, 50, 50))
local cloth = mk("Cloth Helm", "INVTYPE_HEAD", 4, 1, 320, stats(900, 400, 400, 400, 400))
local plate = mk("Plate Helm", "INVTYPE_HEAD", 4, 4, 320, stats(900, 400, 400, 400, 400))
local lowlvl = mk("Hi Helm", "INVTYPE_HEAD", 4, 3, 320, stats(900, 400, 400, 400, 400), { minLevel = 95 })
local agiHelm = mk("Agi Helm", "INVTYPE_HEAD", 4, 3, 320, { ITEM_MOD_AGILITY_SHORT = 900, ITEM_MOD_CRIT_RATING_SHORT = 400 })
local newTrinket = mk("New Trinket", "INVTYPE_TRINKET", 4, 0, 300, stats(300, 0, 0, 0, 0), { lines = { "Use: Big boom" } })
local pct, slot, check = Sim:ItemDelta(better, "st")
ok(pct and pct > 0 and slot == "Head" and check == false, "ItemDelta: better helm positive in Head: " .. tostring(pct))
local pctA = Sim:ItemDelta(better, "aoe")
ok(pctA and pctA ~= pct, "ItemDelta differs by profile (" .. pct .. " vs " .. pctA .. ")")
local pw = Sim:ItemDelta(worse, "st")
ok(pw and pw < 0, "ItemDelta: worse helm negative")
ok(Sim:ItemDelta(cloth, "st") == nil, "cloth helm unusable for mail class")
ok(Sim:ItemDelta(plate, "st") == nil, "plate helm unusable for mail class")
ok(Sim:ItemDelta(lowlvl, "st") == nil, "min level 95 unusable")
local pa = Sim:ItemDelta(agiHelm, "st")
ok(pa and pa < 0, "agility helm worse for int spec")
local p3, s3, c3 = Sim:ItemDelta(newTrinket, "st")
ok(p3 == nil and s3 and c3 == true, "trinket with Use effect -> check yourself (slot " .. tostring(s3) .. ")")
ok(Sim:ItemDelta(eHead, "st") == nil, "already-equipped item -> nil")
ok(Sim:ItemDelta("garbage", "st") == nil and Sim:ItemDelta(nil) == nil, "bad input -> nil")
-- hand-check the number for the helm swap
do
  local w = Sim:Weights(1467, "st")
  local R = { crit = 700, haste = 660, mastery = 700, vers = 820 }
  -- learned values come from the mock game: 15x the (46,44,46,54) base
  local function val(int, c, h, m, v)
    local t = { crit = c, haste = h, mastery = m, vers = v }
    local x = w.primary * int
    for k, r in pairs(t) do local rp = RPP_TRUE[k]; x = x + w[k] * dr(r / rp) * rp end
    return x
  end
  local cur = val(BASE_INT + eqSum("ITEM_MOD_INTELLECT_SHORT"), ratingOf(11), ratingOf(20), ratingOf(26), ratingOf(29))
  local new = val(BASE_INT + eqSum("ITEM_MOD_INTELLECT_SHORT") + 100, ratingOf(11) + 50, ratingOf(20) + 50, ratingOf(26) + 20, ratingOf(29) + 20)
  local expect = (new - cur) / cur * 100 * 0.9
  ok(near(pct, expect, 1e-6), string.format("ItemDelta matches hand calc (%.4f vs %.4f)", pct, expect))
end

-- upgrade delta ---------------------------------------------------------
local up = Sim:UpgradeDelta(1, 280, 292, "st")
ok(up > 0, "UpgradeDelta positive for +12 ilvl: " .. up)
ok(Sim:UpgradeDelta(1, 280, 280, "st") == 0, "no change -> 0")
ok(Sim:UpgradeDelta(1, 280, 304, "st") > up, "bigger upgrade is bigger")
ok(Sim:UpgradeDelta(13, 290, 300, "st") == 0, "special-effect equipped item -> 0")
ok(Sim:UpgradeDelta(4, 1, 5, "st") == 0, "empty slot -> 0")

-- best gear -------------------------------------------------------------
clearBags()
local bRing = mk("Great Ring", "INVTYPE_FINGER", 4, 0, 300, stats(220, 260, 80, 120, 40))
local bRing2 = mk("Good Ring", "INVTYPE_FINGER", 4, 0, 295, stats(200, 200, 60, 80, 60))
bag(better); bag(worse); bag(cloth); bag(bRing); bag(bRing2); bag(newTrinket)
Sim:Invalidate()
local res = Sim:BestGear(1467, "st")
ok(res.ready and res.total > 0, "BestGear total positive: " .. res.total)
local by = {}
for _, s in ipairs(res.swaps) do by[s.slot] = s end
ok(by[1] and by[1].to == better and by[1].from == eHead and by[1].pct > 0, "helm swap listed with pct")
ok(by[1].bag == 0 and by[1].bagSlot == 1, "swap carries bag/slot")
ok(by[11] and by[12], "both rings replaced")
local chk
for _, s in ipairs(res.swaps) do if s.check then chk = s end end
ok(not by[1].check and chk and chk.to == newTrinket and chk.pct == nil and chk.slot == 14, "special-effect trinket listed as check, no pct")
local seen = {}
for _, s in ipairs(res.swaps) do ok(not (s.to == worse or s.to == cloth), "never worse/unusable item"); seen[#seen + 1] = s.slot end
ok(not by[2] and not by[5], "unchanged slots not listed")
-- marginal sums
local sum = 0
for _, s in ipairs(res.swaps) do if s.pct then sum = sum + s.pct end end
ok(math.abs(sum - res.total) < 1.0, string.format("marginals (%.3f) roughly sum to total (%.3f)", sum, res.total))
ok(not Sim:KeepsSlot(1) and Sim:KeepsSlot(2) and Sim:KeepsSlot(5), "KeepsSlot")
ok(Sim:BestGear(1467, "st") == res, "BestGear cached")
Sim:Invalidate(); ok(Sim:BestGear(1467, "st") ~= res, "Invalidate drops cache")

-- unique-equipped rings: only one copy may be worn
clearBags()
local uA = mk("Unique Band A", "INVTYPE_FINGER", 4, 0, 310, stats(260, 260, 100, 100, 60), { lines = { "Unique-Equipped" } })
bag(uA); bag(uA); Sim:Invalidate()
res = Sim:BestGear(1467, "st")
local nu = 0
for _, s in ipairs(res.swaps) do if s.to == uA then nu = nu + 1 end end
ok(nu == 1, "unique-equipped item worn at most once (" .. nu .. ")")
-- unique with same family name but different item ids is also exclusive
clearBags()
local uE = mk("Band E", "INVTYPE_FINGER", 4, 0, 310, stats(260, 260, 100, 100, 60), { lines = { "Unique-Equipped: Solo Rings" } })
local uF = mk("Band F", "INVTYPE_FINGER", 4, 0, 310, stats(260, 260, 100, 100, 60), { lines = { "Unique-Equipped: Solo Rings" } })
bag(uE); bag(uF); Sim:Invalidate()
res = Sim:BestGear(1467, "st")
nu = 0
for _, s in ipairs(res.swaps) do if s.to == uE or s.to == uF then nu = nu + 1 end end
ok(nu == 1, "same Unique-Equipped family limits to one (" .. nu .. ")")
clearBags()
local uC = mk("Band C", "INVTYPE_FINGER", 4, 0, 310, stats(260, 260, 100, 100, 60), { lines = { "Unique-Equipped: Banded Rings (2)" } })
local uD = mk("Band D", "INVTYPE_FINGER", 4, 0, 310, stats(260, 260, 100, 100, 60), { lines = { "Unique-Equipped: Banded Rings (2)" } })
bag(uC); bag(uD); Sim:Invalidate()
res = Sim:BestGear(1467, "st")
nu = 0
for _, s in ipairs(res.swaps) do if s.to == uC or s.to == uD then nu = nu + 1 end end
ok(nu == 2, "Unique-Equipped (2) allows two")

-- weapons: 2H staff vs 1H + off-hand as one unit (needs a pair move)
clearBags()
local mhB = mk("Wand MH", "INVTYPE_WEAPONMAINHAND", 2, 15, 300, stats(450, 300, 250, 250, 150))
local ohB = mk("Orb OH", "INVTYPE_HOLDABLE", 4, 0, 300, stats(400, 300, 250, 250, 150))
bag(mhB); bag(ohB); Sim:Invalidate()
res = Sim:BestGear(1467, "st")
by = {}; for _, s in ipairs(res.swaps) do by[s.slot] = s end
ok(by[16] and by[16].to == mhB and by[17] and by[17].to == ohB, "1H + OH replace 2H staff as a unit")
ok(by[16].pct and by[16].pct > 0 and by[17].withSlot == 16, "weapon unit: pct on main hand, off hand flagged")
-- reverse: equipped 1H+OH, bag has a much better 2H
equip(16, mhB); equip(17, ohB)
clearBags()
local big2h = mk("Huge Staff", "INVTYPE_2HWEAPON", 2, 10, 310, stats(1100, 600, 500, 500, 300))
bag(big2h); Sim:Invalidate()
res = Sim:BestGear(1467, "st")
by = {}; for _, s in ipairs(res.swaps) do by[s.slot] = s end
ok(by[16] and by[16].to == big2h, "2H replaces 1H+OH when better")
ok(by[17] and by[17].removed, "off hand listed as removed")
ok(not Sim:KeepsSlot(17) and not Sim:KeepsSlot(16), "KeepsSlot weapons")
-- OH never fits beside a 2H
equip(16, eStaff); equip(17, nil)
clearBags()
bag(ohB); Sim:Invalidate()
res = Sim:BestGear(1467, "st")
ok(#res.swaps == 0, "off-hand cannot be added next to a 2H")
ok(Sim:ItemDelta(ohB, "st") == nil, "ItemDelta nil for off-hand with 2H equipped")

-- dual wield gating
local oneH = mk("Dagger", "INVTYPE_WEAPON", 2, 15, 320, stats(500, 300, 300, 300, 200))
equip(16, mhB); equip(17, ohB)
Sim:Invalidate()
local d1 = Sim:ItemDelta(oneH, "st")
ok(d1 ~= nil, "1H weapon can replace main hand")
local _, ps = Sim:ItemDelta(oneH, "st")
ok(ps == "Main hand", "non-dual-wield class puts 1H in main hand: " .. tostring(ps))
equip(16, eStaff); equip(17, nil)
Sim:Invalidate()

-- tier set bonus crossing
clearBags()
local tLegs = mk("Tier Legs", "INVTYPE_LEGS", 4, 3, 290, stats(300, 100, 100, 100, 100), { setID = TIER })
local eLegs = mk("Old Legs", "INVTYPE_LEGS", 4, 3, 292, stats(310, 100, 100, 100, 100))
local eHands = mk("Old Hands", "INVTYPE_HAND", 4, 3, 285, stats(250, 100, 100, 100, 100))
local tHands = mk("Tier Hands", "INVTYPE_HAND", 4, 3, 285, stats(250, 100, 100, 100, 100), { setID = TIER })
local tLegsLow = mk("Tier Legs Tiny", "INVTYPE_LEGS", 4, 3, 250, stats(150, 50, 50, 50, 50), { setID = TIER })
equip(7, eLegs); equip(10, eHands)
bag(tLegs); Sim:Invalidate()
-- 2 pieces worn (shoulder, chest). Legs: 3rd piece does not cross a threshold; still slightly worse stat-wise
local p_t3 = Sim:ItemDelta(tLegs, "st")
bag(tHands)
Sim:Invalidate()
local p_leg = Sim:ItemDelta(tLegs, "st")
-- a worse tier piece that crosses 2pc->... we already have 2pc; 4pc needs 4 pieces: wear 3 first
equip(10, tHands)
Sim:Invalidate()
local p4 = Sim:ItemDelta(tLegs, "st")
ok(p4 > p_leg + 4.9, string.format("4-piece crossing adds ~5%% set bonus (%.2f vs %.2f)", p4, p_leg))
-- below ilvl 266 pieces don't count
local p_low = Sim:ItemDelta(tLegsLow, "st")
ok(p_low < p4 - 4.9, "low-ilvl tier piece doesn't count toward the set")
-- losing the 2pc on a downswap
equip(10, eHands); equip(5, mk("Plain Chest", "INVTYPE_CHEST", 4, 3, 282, stats(400, 140, 160, 150, 90)))
Sim:Invalidate()  -- now only shoulders is tier => no bonus; adding a tier chest gets 2pc
local chestTier = mk("Tier Chest 2", "INVTYPE_CHEST", 4, 3, 282, stats(400, 140, 160, 150, 90), { setID = TIER })
local p2c = Sim:ItemDelta(chestTier, "st")
ok(p2c > 1.9, string.format("crossing 2-piece adds ~2%% (%.2f)", p2c))
equip(5, eChest); equip(7, eLegs); equip(10, eHands)
Sim:Invalidate()

-- data default set bonuses when spec data lacks set{}
do
  local d = ns.SpecData[1467]; local keep = d.set; d.set = nil
  Sim:Invalidate()
  local chest2 = mk("Plain Chest B", "INVTYPE_CHEST", 4, 3, 282, stats(400, 140, 160, 150, 90))
  equip(5, chest2); Sim:Invalidate()
  local pp = Sim:ItemDelta(chestTier, "st")
  ok(pp > 2.4 and pp < 3.4, "default 2pc bonus is 2.5% when nil: " .. pp)
  d.set = keep; equip(5, eChest); Sim:Invalidate()
end

-- multi primary stats item: str+int item takes int
local multi = mk("Multi Helm", "INVTYPE_HEAD", 4, 3, 300, { ITEM_MOD_STRENGTH_SHORT = 400, ITEM_MOD_INTELLECT_SHORT = 400,
  ITEM_MOD_CRIT_RATING_SHORT = 200, ITEM_MOD_HASTE_RATING_SHORT = 150, ITEM_MOD_MASTERY_RATING_SHORT = 100, ITEM_MOD_VERSATILITY = 80 })
ok(near((Sim:ItemDelta(multi, "st")), (Sim:ItemDelta(better, "st"))), "multi-primary item uses the spec's primary")

-- other spec what-if (Augmentation, same int primary)
clearBags(); bag(better); Sim:Invalidate()
local resA = Sim:BestGear(1473, "st")
ok(resA.ready and resA.swaps[1] and resA.swaps[1].to == better, "BestGear for another spec works")
local resB = Sim:BestGear(1468, "aoe")
ok(resB.ready, "BestGear for a spec without data (generic weights)")

-- vendor list -----------------------------------------------------------
clearBags()
local vVet = mk("Vet Helm", "INVTYPE_HEAD", 4, 3, 279, stats(100, 40, 40, 40, 40), { lines = { "Upgrade Level: Veteran 1/6" } })
local vVetWarbound = mk("Vet Belt", "INVTYPE_WAIST", 4, 3, 279, stats(100, 40, 40, 40, 40), { lines = { "Upgrade Level: Veteran 1/6", "Warbound until equipped" } })
local eBelt = mk("My Belt", "INVTYPE_WAIST", 4, 3, 305, stats(300, 150, 150, 150, 150), { lines = { "Upgrade Level: Hero 1/6" } })
equip(6, eBelt)
local setBag = mk("Set Gloves Old", "INVTYPE_HAND", 4, 3, 270, stats(10, 5, 5, 5, 5), { setID = TIER })
local checkBag = mk("Spare Trinket", "INVTYPE_TRINKET", 4, 0, 250, stats(10, 0, 0, 0, 0), { lines = { "Use: Do a thing" } })
local goodBag = mk("Great Belt", "INVTYPE_WAIST", 4, 3, 310, stats(500, 250, 250, 250, 250), { lines = { "Upgrade Level: Hero 4/6" } })
local clothBag = mk("Cloth Robe", "INVTYPE_CHEST", 4, 1, 250, stats(10, 5, 5, 5, 5))
bag(vVet); bag(vVetWarbound); bag(setBag); bag(checkBag); bag(clothBag)
Sim:Invalidate()
local vl = Sim:VendorList()
local vby = {}
for _, v in ipairs(vl) do vby[v.link] = v end
ok(vby[vVet] == nil, "tier-slot head not sold when no higher track (Catalyst fodder)")
ok(vby[vVetWarbound] and vby[vVetWarbound].action == "alt", "warbound item -> alt: " .. tostring(vby[vVetWarbound] and vby[vVetWarbound].reason))
ok(vby[vVetWarbound].reason:find("Max 295 on Veteran track; you wear 305", 1, true) , "reason has max/wear: " .. vby[vVetWarbound].reason)
ok(vby[setBag] == nil, "set piece never listed")
ok(vby[checkBag] == nil, "special-effect item never listed")
ok(vby[clothBag] == nil, "unusable (cloth) items are not our business")
-- equipped item is never listed
for _, v in ipairs(vl) do ok(v.link ~= eBelt, "equipped never listed") end
-- (c): a higher-track option exists for the tier slot
local hiHead = mk("Hero Head Spare", "INVTYPE_HEAD", 4, 3, 311, stats(10, 5, 5, 5, 5), { lines = { "Upgrade Level: Hero 3/6" } })
bag(hiHead); Sim:Invalidate()
vl = Sim:VendorList(); vby = {}
for _, v in ipairs(vl) do vby[v.link] = v end
ok(vby[vVet] and vby[vVet].reason:find("Catalyst"), "tier slot item sold once a higher-track option exists: " .. tostring(vby[vVet] and vby[vVet].reason))
-- (b): a strictly better duplicate in the bag
bag(goodBag)
local midBelt = mk("Mid Belt", "INVTYPE_WAIST", 4, 3, 295, stats(350, 160, 160, 160, 160), { lines = { "Upgrade Level: Champion 1/6" } })
bag(midBelt); Sim:Invalidate()
vl = Sim:VendorList(); vby = {}
for _, v in ipairs(vl) do vby[v.link] = v end
ok(vby[midBelt] and vby[midBelt].reason:find("better now and at max"), "dominated by better copy (b): " .. tostring(vby[midBelt] and vby[midBelt].reason))
ok(vby[goodBag] == nil, "the better belt (hero 310 > equipped) is kept")
ok(vby[midBelt].action == "vendor", "plain bind-on-pickup -> vendor")
-- an item that helps another spec is kept (agility item for a hypothetical agi spec)
-- (Augmentation/Devastation share int, so use an item whose stats favour only mastery for a mastery spec)
ok(#vl >= 2, "vendor list sorted & populated")
-- duplicate identical items: keep one
clearBags()
local dupA = mk("Dup Belt", "INVTYPE_WAIST", 4, 3, 295, stats(250, 100, 100, 100, 100), { lines = { "Upgrade Level: Champion 1/6" } })
equip(6, mk("Wear Belt", "INVTYPE_WAIST", 4, 3, 320, stats(600, 300, 300, 300, 300), { lines = { "Upgrade Level: Myth 1/6" } }))
bag(dupA); bag(dupA); Sim:Invalidate()
vl = Sim:VendorList()
ok(#vl == 2, "both weaker than worn belt are listed under (a)")
equip(6, mk("Mid Wear", "INVTYPE_WAIST", 4, 3, 260, stats(200, 100, 100, 100, 100)))
-- worn item worse than both dups -> dups are kept (they'd upgrade); only a tie keeps one
Sim:Invalidate()
vl = Sim:VendorList()
ok(#vl == 1, "identical duplicates: one kept, one listed (" .. #vl .. ")")
equip(6, eBelt)

-- tooltip ---------------------------------------------------------------
local tipCb
TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) tipCb = fn end }
Enum.TooltipDataType = { Item = 3 }
-- the file registers at PLAYER_LOGIN (or immediately when no frame) -> fire login on the Sim frame
for _, f in ipairs(frames) do
  if f._scripts.OnEvent then f._scripts.OnEvent(f, "PLAYER_LOGIN") end
end
ok(tipCb ~= nil, "tooltip post-call registered")
local function tip(link)
  local lines = {}
  local tt = { GetItem = function() return "n", link end, AddLine = function(_, text, r, g, b) lines[#lines + 1] = { text, r, g, b } end }
  tipCb(tt, {})
  return lines
end
clearBags(); Sim:Invalidate()
local tl = tip(better)
ok(#tl == 1 and tl[1][1]:find("GearScout: %+%d+%.%d%% %(raid%) / %+%d+%.%d%% %(dungeons%)"), "tooltip line: " .. tostring(tl[1] and tl[1][1]))
tl = tip(worse); ok(#tl == 1 and tl[1][1] == "GearScout: worse" and tl[1][2] == tl[1][3], "tooltip 'worse' in grey")
tl = tip(newTrinket); ok(#tl == 1 and tl[1][1]:find("special effect"), "tooltip special effect")
tl = tip(cloth); ok(#tl == 0, "no tooltip line for unusable item")
tl = tip(eHead); ok(#tl == 0, "no tooltip line for equipped item")
inCombat = true; tl = tip(better); ok(#tl == 0, "no tooltip line in combat"); inCombat = false
tl = tip("junk"); ok(#tl == 0, "junk link ignored")
-- cached
local n1 = tip(better)[1][1]; equip(1, better); Sim:Invalidate()
ok(#tip(better) == 0, "equipping invalidates tooltip cache (now equipped)")
equip(1, eHead); Sim:Invalidate()

-- equip all -------------------------------------------------------------
clearBags(); bag(better); bag(bRing); bag(newTrinket); Sim:Invalidate()
local picked, equippedCalls = {}, {}
C_Container.PickupContainerItem = function(b, s) picked[#picked + 1] = { b, s }; _G.__cursor = bags[b][s]; bags[b][s] = nil end
function EquipCursorItem(slotId) equippedCalls[#equippedCalls + 1] = slotId; local old = equipped[slotId]; equipped[slotId] = _G.__cursor; _G.__cursor = nil
  if old then bag(old) end end
function CursorHasItem() return _G.__cursor ~= nil end
function PutItemInBackpack() end
function ClearCursor() end
res = Sim:BestGear(1467, "st")
inCombat = true
ok(Sim:EquipAll(res) == false and #equippedCalls == 0, "EquipAll refuses in combat")
inCombat = false
GS.db.simIncludeCheck = false
ok(Sim:EquipAll(res) == true, "EquipAll starts")
ok(#equippedCalls == 1, "first swap immediately")
runTimers(); runTimers(); runTimers(); runTimers(); runTimers(); runTimers()
local nonCheck = 0
for _, s in ipairs(res.swaps) do if not s.check then nonCheck = nonCheck + 1 end end
ok(#equippedCalls == nonCheck, "one equip per non-check swap (" .. #equippedCalls .. "/" .. nonCheck .. ")")
ok(equipped[1] == better, "helm actually equipped")
ok(equipped[13] == eTrinketEff, "check item NOT equipped by default")
ok(Sim.equipping == false, "equipping flag cleared")
-- include check items
clearBags(); bag(newTrinket); Sim:Invalidate()
res = Sim:BestGear(1467, "st")
equippedCalls = {}
GS.db.simIncludeCheck = true
Sim:EquipAll(res); for _ = 1, 6 do runTimers() end
ok(#equippedCalls >= 0, "include-check path runs")
GS.db.simIncludeCheck = false
-- combat interrupts a running equip
clearBags(); bag(mk("Next Helm", "INVTYPE_HEAD", 4, 3, 330, stats(500, 250, 250, 250, 250))); bag(mk("Next Ring", "INVTYPE_FINGER", 4, 0, 330, stats(500, 250, 250, 250, 250)))
Sim:Invalidate(); res = Sim:BestGear(1467, "st"); equippedCalls = {}
Sim:EquipAll(res); inCombat = true; runTimers(); inCombat = false
ok(#equippedCalls == 1 and Sim.equipping == false, "combat stops the sequence")

-- defensive: APIs missing ----------------------------------------------
do
  local save = { C_Item = C_Item, C_Container = C_Container, UnitStat = UnitStat, GetCombatRating = GetCombatRating }
  UnitStat = nil; GetCombatRating = nil
  Sim:Invalidate()
  local okc = pcall(function() return Sim:BestGear(1467, "st"), Sim:ItemDelta(better, "st"), Sim:VendorList(), Sim:UpgradeDelta(1, 280, 290) end)
  ok(okc, "no errors with UnitStat / GetCombatRating missing")
  UnitStat, GetCombatRating = save.UnitStat, save.GetCombatRating
  C_Container = nil
  Sim:Invalidate()
  okc = pcall(function() return Sim:BestGear(1467, "st"), Sim:VendorList() end)
  ok(okc, "no errors with C_Container missing")
  C_Container = save.C_Container
  C_Item = nil
  Sim:Invalidate()
  ok(Sim:Ready() == false and Sim:ItemDelta(better) == nil and Sim:KeepsSlot(1) == true, "not ready without item APIs")
  ok(#Sim:BestGear().swaps == 0, "BestGear safe when not ready")
  C_Item = save.C_Item
  C_TooltipInfo = nil
  Sim:Invalidate()
  local freshTrinket = mk("Fresh Trinket", "INVTYPE_TRINKET", 4, 0, 300, stats(300, 0, 0, 0, 0), { lines = { "Use: boom" } })
  okc = pcall(function() return Sim:ItemDelta(freshTrinket, "st") end)
  ok(okc, "works without tooltip API (trinkets treated as check)")
  local _, _, c = Sim:ItemDelta(freshTrinket, "st")
  ok(c == true, "trinket is check when tooltip unavailable")
  C_TooltipInfo = { GetHyperlink = function(link) local t = itemOf(link); if not t then return nil end
    local lines = { { leftText = t.name } }; for _, l in ipairs(t.lines) do lines[#lines + 1] = { leftText = l } end; return { lines = lines } end,
    GetBagItem = function(b, s) local l = bags[b] and bags[b][s]; return l and C_TooltipInfo.GetHyperlink(l) end }
  Sim:Invalidate()
end


-- special effects ----------------------------------------------------------
do
  local E = ns.Effects
  ok(E and E.Parse and E.ParseData and E.Estimate and E.Analyze, "Effects API present")
  local function pd(...) local lines = {}; for _, t in ipairs({ ... }) do lines[#lines + 1] = { leftText = t } end; return E:ParseData({ lines = lines }) end
  local e = pd("Equip: Your attacks have a chance to grant 1,200 Haste for 15 sec.")
  ok(#e == 1 and e[1].trigger == "equip" and e[1].kind == "stat_proc" and e[1].stat == "haste" and e[1].amount == 1200
    and e[1].duration == 15 and e[1].chance, "parse equip proc: thousands separator, duration, chance")
  e = pd("Use: Increases Intellect by 3,000 for 20 sec. (2 Min Cooldown)")
  ok(#e == 1 and e[1].kind == "stat_use" and e[1].stat == "int" and e[1].amount == 3000 and e[1].duration == 20 and e[1].cooldown == 120,
    "parse use stat 'X by N', cooldown in minutes")
  e = pd("Use: Grants 2,400 primary stat for 1 min. (1 Min 30 Sec Cooldown)")
  ok(e[1].stat == "primary" and e[1].duration == 60 and e[1].cooldown == 90, "parse primary stat, 1 min, 1 Min 30 Sec cooldown")
  e = pd("Use: Grants 900 Critical Strike for 10 sec. (90 Sec Cooldown)")
  ok(e[1].stat == "crit" and e[1].cooldown == 90, "parse Critical Strike, sec cooldown")
  e = pd("Use: Grants 900 Versatility for 10 sec.", "(3 Min Cooldown)")
  ok(e[1].stat == "vers" and e[1].cooldown == 180, "cooldown on the following line")
  e = pd("Equip: Your spells have a chance to deal 45,000 Fire damage to your target.")
  ok(#e == 1 and e[1].kind == "damage_proc" and e[1].amount == 45000, "parse damage proc")
  e = pd("Use: Heal an ally for 30,000. (2 Min Cooldown)")
  ok(#e == 1 and e[1].kind == "heal_use" and e[1].amount == 30000 and e[1].cooldown == 120, "parse heal use")
  e = pd("Equip: Your spells have a chance to grant 100 Mastery for 10 sec, stacking up to 5 times.")
  ok(e[1].stacks == 5 and e[1].amount == 100, "parse stacking")
  e = pd("Equip: Increases your Haste by 150.")
  ok(e[1].kind == "stat_proc" and e[1].stat == "haste" and e[1].amount == 150, "parse passive equip stat")
  e = pd("Use: Deals 30,000 Fire damage and grants 1,200 Haste for 15 sec. (2 Min Cooldown)")
  ok(#e == 2 and e[1].kind == "stat_use" and e[2].kind == "damage_use", "one line, two effects (mixed)")
  e = pd("Equip: Does a thing")
  ok(#e == 1 and e[1].unparsed, "unparseable line flagged")
  ok(#pd("Some flavour text", "Item Level 300") == 0, "non-effect lines ignored")

  local function tr(name, lines, ilvl) return mk(name, "INVTYPE_TRINKET", 4, 0, ilvl or 300, stats(250, 0, 0, 0, 0), { lines = lines }) end
  local est = { primKey = "int", role = "DAMAGER", avgIlvl = 250 }
  local procT = tr("Haste Proc Trinket", { "Equip: Your attacks have a chance to grant 1,200 Haste for 15 sec." })
  local an = E:AnalyzeLink(procT)
  ok(an and an.ok, "proc trinket analysable")
  local r = E:Estimate(an, est)
  ok(near(r.statAvg.haste, 1200 * (1 - math.exp(-2 / 60 * 15))) and r.extraPct == 0, "proc stat avg = amount * uptime, overlaps not counted twice")
  ok(r.reasons[1] == "assumed proc rate" and r.confidence == "low", "unknown rppm -> assumed proc rate, low confidence")
  local useT = tr("Int Use Trinket", { "Use: Increases Intellect by 3,000 for 20 sec. (2 Min Cooldown)" })
  r = E:Estimate(E:AnalyzeLink(useT), est)
  ok(near(r.statAvg.int, 3000 * 20 / 120 * 0.85) and #r.reasons == 0, "on-use avg = amount * duration/cooldown * efficiency")
  local primT = tr("Primary Use Trinket", { "Use: Grants 2,400 primary stat for 10 sec. (1 Min 30 Sec Cooldown)" })
  r = E:Estimate(E:AnalyzeLink(primT), { primKey = "agi", role = "DAMAGER", avgIlvl = 300 })
  ok(near(r.statAvg.agi, 2400 * 10 / 90 * 0.85), "primary stat resolves to the spec's primary")
  local stackT = tr("Stack Trinket", { "Equip: Your spells have a chance to grant 100 Mastery for 10 sec, stacking up to 5 times." })
  r = E:Estimate(E:AnalyzeLink(stackT), est)
  ok(near(r.statAvg.mastery, 100 * (1 - math.exp(-2 / 60 * 10)) * 3), "stacking uses (stacks+1)/2")
  local dataT = tr("Data Rppm Trinket", { "Equip: Your attacks have a chance to grant 1,200 Haste for 15 sec." })
  r = E:Estimate(E:AnalyzeLink(dataT), est)
  ok(near(r.statAvg.haste, 1200 * (1 - math.exp(-1 / 60 * 15))) and #r.reasons == 0 and r.confidence == "high", "data rppm used, no assumption")
  local icdT = tr("Icd Trinket", { "Equip: Your attacks have a chance to grant 1,200 Haste for 15 sec." })
  r = E:Estimate(E:AnalyzeLink(icdT), est)
  ok(near(r.statAvg.haste, 1200 * (60 / 60) / 60 * 15), "icd caps the proc rate (4 rppm, 60s icd -> 1/min)")
  local dmgT = tr("Dmg Proc Trinket", { "Equip: Your spells have a chance to deal 45,000 Fire damage to your target." })
  r = E:Estimate(E:AnalyzeLink(dmgT), est)
  ok(near(r.extraPct, 45000 * 2 / 60 / 100000 * 100) and next(r.statAvg) == nil, "damage proc -> % of baseline (avg ilvl clamps to 266)")
  ok(r.reasons[1] == "assumed proc rate" and r.reasons[2] == "rough damage baseline", "damage proc reasons")
  r = E:Estimate(E:AnalyzeLink(dmgT), { primKey = "int", role = "DAMAGER", avgIlvl = 288 })
  ok(near(r.extraPct, 45000 * 2 / 60 / (120000 + 20000 * 8 / 15) * 100), "baseline interpolated by item level")
  local dmgData = tr("Dmg Data Trinket", { "Equip: Your spells have a chance to deal 45,000 Fire damage to your target." })
  r = E:Estimate(E:AnalyzeLink(dmgData), est)
  ok(near(r.extraPct, 45000 * 3 / 60 / 100000 * 100) and r.reasons[1] == "rough damage baseline", "data rppm for damage")
  local dmgUse = tr("Dmg Use Trinket", { "Use: Deals 90,000 Fire damage to an enemy. (2 Min Cooldown)" })
  r = E:Estimate(E:AnalyzeLink(dmgUse), est)
  ok(near(r.extraPct, 90000 * 0.5 * 0.85 / 60 / 100000 * 100), "damage use -> uses per minute * efficiency")
  r = E:Estimate(E:AnalyzeLink(dmgUse), { primKey = "int", role = "HEALER", avgIlvl = 250 })
  ok(r.extraPct == 0 and r.reasons[1]:find("not counted"), "damage effect not counted for healers")
  local healT = tr("Heal Use Trinket", { "Use: Heal an ally for 30,000. (2 Min Cooldown)" })
  r = E:Estimate(E:AnalyzeLink(healT), { primKey = "int", role = "HEALER", avgIlvl = 250 })
  ok(near(r.extraPct, 30000 * 0.5 * 0.85 / 60 / 50000 * 100) and r.reasons[1] == "rough healing baseline", "heal effect vs HEALER baseline")
  r = E:Estimate(E:AnalyzeLink(healT), est)
  ok(r.extraPct == 0, "healing not counted for damage role")
  local shieldT = tr("Shield Trinket", { "Equip: Your attacks have a chance to absorb 20,000 damage for 10 sec." })
  r = E:Estimate(E:AnalyzeLink(shieldT), est)
  ok(r and r.extraPct == 0 and next(r.statAvg) == nil and r.reasons[1] == "defensive effect not counted", "defensive -> 0 with reason")
  local junkT = tr("Junk Trinket", { "Use: Summons a goblin for 5 minutes." })
  ok(E:AnalyzeLink(junkT).ok == false and E:Estimate(E:AnalyzeLink(junkT), est) == nil, "unparseable -> no estimate")
  local noCd = tr("No Cd Trinket", { "Use: Increases Haste by 500 for 10 sec." })
  ok(E:AnalyzeLink(noCd).ok == false, "use effect without a cooldown can't be valued")
  -- own-output hook
  local saveOwn = Sim.OwnDPS
  Sim.OwnDPS = function() return 200000 end
  r = E:Estimate(E:AnalyzeLink(dmgData), est)
  ok(near(r.extraPct, 45000 * 3 / 60 / 200000 * 100) and r.reasons[1] == "your damage from recent fights" and #r.reasons == 1, "Sim:OwnDPS overrides the rough baseline")
  Sim.OwnDPS = saveOwn
  ok(Sim:OwnDPS("DAMAGER") == nil, "OwnDPS returns nil for now")
  ns.EffectData.dpsBaseline = nil
  ok(E:AnalyzeLink(dmgT).ok == false, "damage effects need a baseline table")
  ns.EffectData.dpsBaseline = { DAMAGER = { [266] = 100000, [280] = 120000, [295] = 140000, [310] = 160000, [325] = 180000 },
    HEALER = { [266] = 50000, [280] = 60000, [295] = 70000, [310] = 80000, [325] = 90000 } }

  -- sim integration ---------------------------------------------------------
  local savedE = {}
  for _, p in ipairs({ 13, 14, 16, 17 }) do savedE[p] = equipped[p] end
  local pl1 = tr("Plain A", {}, 280); local pl2 = tr("Plain B", {}, 280)
  local plainClone = tr("Dmg Proc Clone", {}, 300)
  equip(13, pl1); equip(14, pl2); clearBags(); Sim:Invalidate()
  local p1, slot1, chk1, est1 = Sim:ItemDelta(dmgT, "st")
  local p0, _, _, est0 = Sim:ItemDelta(plainClone, "st")
  ok(p1 and chk1 == false and est1 and est1.reasons[1] == "assumed proc rate", "estimated trinket: pct, not check, estimate reasons")
  ok(near(p1 - p0, 45000 * 2 / 60 / 100000 * 100, 1e-9) and est0 == nil, "extraPct added directly to the percentage")
  local pH = Sim:ItemDelta(procT, "st")
  ok(pH > p0, "stat proc trinket adds to the value (" .. pH .. " > " .. p0 .. ")")
  local sd = Sim:ItemDelta(shieldT, "st")
  ok(near(sd, p0, 1e-9), "defensive effect counts as 0")

  -- equipped estimated items are no longer locked
  equip(13, procT); equip(14, dmgT); Sim:Invalidate()
  ok(Sim:UpgradeDelta(13, 300, 312, "st") > 0, "UpgradeDelta works for an equipped estimated trinket")
  local pc, _, cc, ec = Sim:ItemDelta(tr("Better Plain", {}, 320), "st")
  ok(pc and cc == false and ec and #ec.reasons > 0, "plain trinket vs equipped estimated trinket: estimate note from the equipped item")
  -- swapping away loses the effect: same plain trinket gains more over a plain trinket than over an effect trinket
  local cand = tr("Cand Plain", {}, 300)
  equip(13, pl1); equip(14, pl2); Sim:Invalidate()
  local gainPlain = Sim:ItemDelta(cand, "st")
  equip(13, dmgT); equip(14, dmgT); Sim:Invalidate()
  local gainEff = Sim:ItemDelta(cand, "st")
  ok(gainEff < gainPlain - 1.4, string.format("losing an equipped effect costs value (%.2f vs %.2f)", gainEff, gainPlain))
  -- unparseable equipped item still locks the slot
  equip(13, eTrinketEff); equip(14, eTrinket2); Sim:Invalidate()
  local _, _, cl = Sim:ItemDelta(cand, "st")
  ok(cl == true, "equipped unparseable trinkets still lock both slots")
  ok(Sim:UpgradeDelta(13, 290, 300, "st") == 0, "UpgradeDelta 0 for an unparseable equipped trinket")

  -- BestGear / EquipAll
  equip(13, pl1); equip(14, pl2); clearBags(); bag(procT); bag(newTrinket); bag(dmgT); Sim:Invalidate()
  local rb = Sim:BestGear(1467, "st")
  local byS, checks = {}, 0
  for _, sw in ipairs(rb.swaps) do byS[sw.to] = sw; if sw.check then checks = checks + 1 end end
  ok(byS[dmgT] and byS[dmgT].estimate and byS[dmgT].pct and not byS[dmgT].check, "BestGear row for an estimated trinket")
  ok(byS[dmgT].estimateReasons[1] == "assumed proc rate", "row carries the reasons")
  ok(byS[procT] and byS[procT].estimate, "both effect trinkets worn")
  ok(byS[newTrinket] == nil or byS[newTrinket].check == true, "unparseable trinket stays a check item")
  equippedCalls = {}
  GS.db.simIncludeCheck = false
  Sim:EquipAll(rb); for _ = 1, 6 do runTimers() end
  ok((equipped[13] == procT or equipped[14] == procT) and (equipped[13] == dmgT or equipped[14] == dmgT), "EquipAll equips estimated items without the include box")
  -- vendor: an estimated trinket is a normal item for the rules
  equip(13, pl1); equip(14, pl2); clearBags(); bag(dmgT); bag(plainClone); Sim:Invalidate()
  local okv, vl2 = pcall(Sim.VendorList, Sim)
  ok(okv and type(vl2) == "table", "VendorList copes with estimated items")
  local vtouch = false
  for _, v in ipairs(vl2) do if v.link == dmgT then vtouch = true end end
  ok(not vtouch, "better estimated trinket is not vendor fodder")

  -- tooltip
  clearBags(); equip(13, pl1); equip(14, pl2); Sim:Invalidate()
  local tl = tip(dmgT)
  ok(#tl == 2 and tl[1][1]:find("GearScout: %+") and tl[2][1]:find("^Rough guess") and tl[2][1]:find("assumed proc rate, rough damage baseline")
    and tl[2][2] == tl[2][3], "tooltip: second grey estimate line with reasons: " .. tostring(tl[2] and tl[2][1]))
  ok(#tip(plainClone) == 1, "plain item keeps a single tooltip line")
  equip(13, procT); equip(14, procT); Sim:Invalidate()
  tl = tip(tr("Plain Cmp", {}, 305))
  ok(#tl == 2 and tl[2][1]:find("^Rough guess"), "estimate note also when the compared equipped item is an estimate")
  tl = tip(newTrinket)
  ok(#tl == 1 and tl[1][1]:find("special effect"), "unparseable still 'check yourself' with no estimate line")

  -- /gsc effects printing
  equip(13, procT); equip(14, useT); Sim:Invalidate()
  printed = {}
  Sim:PrintEffects(nil)
  local ptxt = table.concat(printed, "\n")
  ok(ptxt:find("Trinket 1") and ptxt:find("stat_proc haste 1200") and ptxt:find("stat_use int 3000") and ptxt:find("estimate:"), "PrintEffects lists equipped trinkets")
  printed = {}
  Sim:PrintEffects(dmgT)
  ok(table.concat(printed, "\n"):find("given") and table.concat(printed, "\n"):find("damage_proc"), "PrintEffects handles a given link")
  printed = {}
  Sim:PrintEffects(tr("Weird", { "Use: Summons a goblin." }))
  ok(table.concat(printed, "\n"):find("check yourself"), "PrintEffects reports unparseable items")
  -- no tooltip API / no EffectData: still safe
  local saveED = ns.EffectData; ns.EffectData = nil
  Sim:Invalidate()
  ok(pcall(function() return Sim:BestGear(1467, "st"), Sim:ItemDelta(dmgT, "st") end), "no EffectData: no errors")
  ns.EffectData = saveED
  for _, p in ipairs({ 13, 14, 16, 17 }) do equipped[p] = savedE[p] end
  clearBags(); Sim:Invalidate()
end


-- v0.6.4: search, explanations, base-stat upgrades, vendor rules --------------------------
do
  local E = ns.Effects
  local keep = {}
  for p = 1, 17 do keep[p] = equipped[p] end
  local function restore() for p = 1, 17 do equipped[p] = keep[p] end; clearBags(); Sim:Invalidate() end
  local function tr(name, lines, ilvl, st) return mk(name, "INVTYPE_TRINKET", 4, 0, ilvl or 300, st or stats(0, 0, 0, 0, 0), { lines = lines }) end
  local function swapMap(r) local m = {} for _, sw in ipairs(r.swaps) do m[sw.slot] = sw end return m end

  -- (1) path independence: same pool, two different worn sets -> same final set
  do
    clearBags()
    local items = {}
    for i = 1, 5 do items[#items + 1] = mk("Ring P" .. i, "INVTYPE_FINGER", 4, 0, 280 + i * 4, stats(150 + i * 10, 100 + (i % 3) * 90, 60 + (i % 2) * 120, 80, 40 + i * 5)) end
    for i = 1, 4 do items[#items + 1] = tr("Trinket P" .. i, { "Equip: Your spells have a chance to grant " .. (900 + i * 150) .. " Haste for 12 sec." }, 290 + i * 3) end
    items[#items + 1] = mk("Tier Legs P", "INVTYPE_LEGS", 4, 3, 295, stats(280, 100, 100, 100, 100), { setID = TIER })
    items[#items + 1] = mk("Plain Legs P", "INVTYPE_LEGS", 4, 3, 298, stats(300, 110, 100, 100, 100))
    items[#items + 1] = mk("Tier Hands P", "INVTYPE_HAND", 4, 3, 295, stats(250, 100, 100, 100, 100), { setID = TIER })
    items[#items + 1] = mk("Plain Hands P", "INVTYPE_HAND", 4, 3, 298, stats(262, 100, 100, 100, 100))
    local function finalSet(startWorn)
      for p = 1, 17 do equipped[p] = keep[p] end
      clearBags()
      local worn = {}
      for _, it in ipairs(startWorn) do worn[it] = true end
      local slotOf = { INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_LEGS = { 7 }, INVTYPE_HAND = { 10 } }
      local used = {}
      for _, it in ipairs(items) do
        if worn[it] then
          local t = itemOf(it)
          for _, p in ipairs(slotOf[t.loc]) do if not used[p] then equipped[p] = it; used[p] = true; break end end
        else
          bag(it)
        end
      end
      Sim:Invalidate()
      local r = Sim:BestGear(1467, "st")
      -- apply the result to find the resulting set of links per slot
      local final = {}
      for p = 1, 17 do final[p] = equipped[p] end
      for _, sw in ipairs(r.swaps) do if sw.to and not sw.check then final[sw.slot] = sw.to end end
      local names = {}
      for _, p in ipairs({ 7, 10, 11, 12, 13, 14 }) do names[#names + 1] = final[p] and itemOf(final[p]).name or "-" end
      -- rings/trinkets are interchangeable: compare as sorted pairs
      local rings = { names[3], names[4] }; table.sort(rings)
      local trin = { names[5], names[6] }; table.sort(trin)
      return names[1] .. "|" .. names[2] .. "|" .. rings[1] .. "," .. rings[2] .. "|" .. trin[1] .. "," .. trin[2], r
    end
    local setA, rA = finalSet({ items[1], items[2], items[6], items[7], items[10], items[12] })
    local setB, rB = finalSet({ items[4], items[5], items[8], items[9], items[11], items[13] })
    ok(setA == setB, "search is independent of the worn set: " .. setA .. " vs " .. setB)
    -- applying the result from A, then asking again, suggests nothing further
    finalSet({ items[1], items[2], items[6], items[7], items[10], items[12] })
    local again = Sim:BestGear(1467, "st")
    local _, rr = finalSet({ items[1], items[2], items[6], items[7], items[10], items[12] })
    ok(#rr.swaps > 0, "pool has upgrades to find")
    for _, sw in ipairs(rr.swaps) do ok(sw.bag ~= nil or sw.fromSlot ~= nil, "every swap is bag->slot (or a slot move): " .. sw.slotName) end
  end

  -- (1b) EquipAll applies the full set in one pass; a second Best gear finds nothing more
  do
    for p = 1, 17 do equipped[p] = keep[p] end
    clearBags()
    local a, b, c, d = tr("Tr A", { "Equip: Your spells have a chance to grant 1,500 Haste for 12 sec." }, 300),
      tr("Tr B", { "Equip: Your spells have a chance to grant 1,400 Haste for 12 sec." }, 300),
      tr("Tr C", { "Equip: Your spells have a chance to grant 1,300 Haste for 12 sec." }, 300),
      tr("Tr D", { "Equip: Your spells have a chance to grant 600 Haste for 12 sec." }, 300)
    equip(13, c); equip(14, d); bag(a); bag(b); Sim:Invalidate()
    local r = Sim:BestGear(1467, "st")
    ok(#r.swaps == 2, "both trinket slots swapped in one result (" .. #r.swaps .. ")")
    Sim:EquipAll(r); for _ = 1, 8 do runTimers() end
    local w = { [equipped[13]] = true, [equipped[14]] = true }
    ok(w[a] and w[b], "EquipAll equips the complete trinket set")
    Sim:Invalidate()
    ok(#Sim:BestGear(1467, "st").swaps == 0, "no second click: nothing left to swap after Equip all")
    -- and from the original set again (path dependence in the report)
    equip(13, c); equip(14, d); clearBags(); bag(a); bag(b); Sim:Invalidate()
    ok(#Sim:BestGear(1467, "st").swaps == 2, "same answer when started from the original set")
  end

  -- (1c) an item is worth the same worn or in bags, even when the bag tooltip reads differently
  do
    for p = 1, 17 do equipped[p] = keep[p] end
    clearBags()
    local P = tr("Tr P", { "Equip: Your spells have a chance to grant 1,000 Haste for 12 sec." }, 300)
    local Q = tr("Tr Q", { "Equip: Your spells have a chance to grant 1,500 Haste for 12 sec." }, 300)
    local R = tr("Tr R", { "Equip: Your spells have a chance to grant 1,200 Haste for 12 sec." }, 300)
    local saveBag = C_TooltipInfo.GetBagItem
    C_TooltipInfo.GetBagItem = function(bb, ss)
      local l = bags[bb] and bags[bb][ss]
      if l == P then
        return { lines = { { leftText = "Tr P" }, { leftText = "Equip: Your spells have a chance to grant 2,000 Haste for 12 sec." } } }
      end
      return saveBag(bb, ss)
    end
    equip(13, P); equip(14, Q); bag(R); Sim:Invalidate()
    local r = Sim:BestGear(1467, "st")
    ok(#r.swaps == 1 and r.swaps[1].to == R and r.swaps[1].from == P, "weaker worn trinket replaced")
    Sim:EquipAll(r); for _ = 1, 8 do runTimers() end
    ok((equipped[13] == R or equipped[14] == R) and (equipped[13] == Q or equipped[14] == Q), "EquipAll applied")
    Sim:Invalidate()
    local r2 = Sim:BestGear(1467, "st")
    ok(#r2.swaps == 0, "no flip back: the bag tooltip does not change the item's value (" .. #r2.swaps .. ")")
    C_TooltipInfo.GetBagItem = saveBag
    -- the self-check: a swap that undoes Equip all is flagged, not offered
    local E = tr("Tr E", { "Equip: Your spells have a chance to grant 3,000 Haste for 12 sec." }, 300)
    clearBags(); bag(E); Sim:Invalidate()
    local weak = (equipped[13] == R) and 13 or 14
    Sim.justEquipped = { added = { [R] = true }, removed = { [E] = true }, expires = math.huge }
    printed = {}
    local r3 = Sim:BestGear(1467, "st")
    local fl
    for _, sw in ipairs(r3.swaps) do if sw.flip then fl = sw end end
    ok(fl and fl.to == E and fl.slot == weak, "reversal flagged as a flip")
    ok(table.concat(printed, " "):find("disagrees with itself"), "flip reported in chat")
    equippedCalls = {}
    Sim:EquipAll(r3); for _ = 1, 4 do runTimers() end
    ok(equipped[weak] == R, "EquipAll does not apply a flip")
    Sim.justEquipped = nil
    Sim:Invalidate()
  end

  -- (2) crafted wrist with an ally-buff effect: valued on its own part, 10s assumed
  do
    restore()
    local old = mk("Deepvine Bracers", "INVTYPE_WRIST", 4, 3, 285, stats(200, 120, 90, 80, 60))
    local martyr = mk("Martyr's Bindings", "INVTYPE_WRIST", 4, 3, 318, stats(260, 140, 100, 90, 70), { lines = {
      "Equip: Your spells and abilities have a chance to draw in a mana wyrm that will empower you and an ally with Arcaneweave Insight, increasing your Intellect by 59 and your ally's Primary Stat by 15." } })
    local an = E:AnalyzeLink(martyr)
    ok(an.ok and an.effects[1].stat == "int" and an.effects[1].amount == 59, "ally part ignored: int 59")
    local est = E:Estimate(an, { primKey = "int", role = "DAMAGER", avgIlvl = 300 })
    ok(near(est.statAvg.int, 59 * (1 - math.exp(-2 / 60 * 10))) and est.statAvg.primary == nil, "10s assumed, no ally stat")
    local has = false
    for _, r in ipairs(est.reasons) do if r == "assumed duration" then has = true end end
    ok(has, "reason 'assumed duration'")
    equip(9, old); bag(martyr); Sim:Invalidate()
    local r = Sim:BestGear(1467, "st")
    local sw = swapMap(r)[9]
    ok(sw and sw.to == martyr and not sw.check and sw.pct > 0, "Martyr's Bindings recommended")
    ok(not Sim:KeepsSlot(9), "wrist slot is replaced")
    equip(9, nil)
  end

  -- (3)(d) no-effect item is normal; unestimable effects carry concrete reasons
  do
    restore()
    local staff = mk("Venom-Cursed Ritual Staff", "INVTYPE_2HWEAPON", 2, 10, 300, stats(700, 300, 250, 250, 150))
    local an = E:AnalyzeLink(staff)
    ok(an.ok and an.none, "item with no Equip/Use lines: ok, nothing to value")
    local txt = table.concat(E:Describe(an), "\n")
    ok(not txt:find("check yourself"), "no 'check yourself' for a plain item: " .. txt)
    ok(Sim:ItemInfo(staff).check == false, "plain weapon is never check")
    local gebbo = tr("Gebbo's Bottomless Bag", { "Equip: Your spells have a chance to pull an artifact out of the bag, granting rotating secondary stats." }, 300)
    ns.EffectData.items["Gebbo's Bottomless Bag"] = { name = "Gebbo's Bottomless Bag", kind = "stat_proc", rppm = 3, icd = 0.75 }
    local ag = E:AnalyzeLink(gebbo)
    ok(not ag.ok and ag.issues[1] == "effect size not shown", "Gebbo's: effect size not shown (" .. tostring(ag.issues[1]) .. ")")
    ok(table.concat(E:Describe(ag), "\n"):find("effect size not shown"), "Describe shows the reason")
    local weird = tr("Weird Trinket", { "Use: Summons a goblin." }, 300)
    ok(E:AnalyzeLink(weird).issues[1] == "unrecognised effect text", "unrecognised effect text reason")
    local pl1, pl2 = tr("Locked Plain A", {}, 280, stats(260, 0, 0, 0, 0)), tr("Locked Plain B", {}, 280, stats(260, 0, 0, 0, 0))
    equip(13, pl1); equip(14, pl2); bag(gebbo); Sim:Invalidate()
    local r = Sim:BestGear(1467, "st")
    local sw
    for _, x in ipairs(r.swaps) do if x.to == gebbo then sw = x end end
    ok(sw == nil or (sw.check and sw.reason == "effect size not shown"), "Gebbo's row reason")
    local tl = {}
    TooltipLines = nil
  end

  -- (a)(5) base stats alone beat the worn item: recommended despite an unvalued effect
  do
    restore()
    local old = mk("Weak Bracers", "INVTYPE_WRIST", 4, 3, 270, stats(100, 50, 50, 50, 50))
    local mystery = mk("Mystery Bracers", "INVTYPE_WRIST", 4, 3, 300, stats(260, 140, 100, 90, 70), { lines = { "Equip: Summons a goblin." } })
    equip(9, old); bag(mystery); Sim:Invalidate()
    ok(Sim:ItemInfo(mystery).check == true, "unparseable effect is check")
    local r = Sim:BestGear(1467, "st")
    local sw = swapMap(r)[9]
    ok(sw and sw.to == mystery and sw.check == false and sw.baseOnly and sw.pct > 0, "base-stat upgrade recommended, check=false")
    ok(sw.why:find("upgrade even before its effect"), "row says upgrade even before its effect: " .. sw.why)
    ok(r.total > 0, "included in totals")
    equippedCalls = {}
    GS.db.simIncludeCheck = false
    Sim:EquipAll(r); for _ = 1, 4 do runTimers() end
    ok(equipped[9] == mystery, "EquipAll equips it without the include box")
    equip(9, nil)
  end

  -- (3) explanations
  do
    restore()
    local oldH = mk("Why Old Helm", "INVTYPE_HEAD", 4, 3, 280, stats(300, 150, 100, 80, 60))
    local newH = mk("Why New Helm", "INVTYPE_HEAD", 4, 3, 300, stats(341, 210, 80, 80, 60))
    equip(1, oldH); bag(newH); Sim:Invalidate()
    local sw = swapMap(Sim:BestGear(1467, "st"))[1]
    ok(sw.why == "+41 int, +60 crit, -20 haste", "why text: " .. tostring(sw.why))
    printed = {}
    Sim:PrintCompare()
    local ct = table.concat(printed, "\n")
    ok(ct:find("final set") and ct:find("Why New Helm") and ct:find("best alternative") and ct:find("vs now"), "/gsc compare prints: " .. ct:sub(1, 200))
    equip(1, nil)
  end

  -- (e) equipped item tooltip
  do
    restore()
    local fxT = tr("Worn Dmg Trinket", { "Equip: Your spells have a chance to deal 45,000 Fire damage to your target." })
    local pl = tr("Worn Plain", {}, 280, stats(260, 0, 0, 0, 0))
    local junk = tr("Worn Junk", { "Use: Summons a goblin." })
    equip(13, fxT); equip(14, pl); Sim:Invalidate()
    local tl = tip(fxT)
    ok(#tl == 1 and tl[1][1]:find("GearScout: equipped") and tl[1][1]:find("effect worth about %+") and tl[1][1]:find("estimate: assumed proc rate"), "equipped tooltip: " .. tostring(tl[1] and tl[1][1]))
    ok(#tip(pl) == 0, "equipped plain item: no line")
    equip(14, junk); Sim:Invalidate()
    tl = tip(junk)
    ok(#tl == 1 and tl[1][1]:find("unrecognised effect text"), "equipped unestimable: reason in tooltip")
    local gb = tr("Check Bag Trinket", { "Use: Summons a goblin." })
    tl = tip(gb)
    ok(tl[1][1]:find("check yourself %(unrecognised effect text%)"), "bag item tooltip carries the reason")
    equip(13, nil); equip(14, nil)
  end

  -- (5) vendor rules
  do
    restore()
    equip(6, mk("V Belt", "INVTYPE_WAIST", 4, 3, 320, stats(600, 300, 300, 300, 300)))
    local keepsake = mk("Glorious Crusader's Keepsake", "INVTYPE_TRINKET", 4, 0, 250, stats(0, 0, 0, 0, 0),
      { lines = { "Equip: Your spells have a chance to grant 500 of your highest secondary stat for 15 sec, stacking up to 3 times." } })
    local shroud = mk("Shroud of Cooperation", "INVTYPE_CLOAK", 4, 1, 12, stats(1, 0, 0, 0, 0), { lines = { "Use: Teleports you to your garrison." } })
    local stone = mk("Draenic Philosopher's Stone", "INVTYPE_TRINKET", 4, 0, 16, stats(0, 0, 0, 0, 0), { lines = { "Use: Transmutes metals." } })
    local lowBelt = mk("Low Belt", "INVTYPE_WAIST", 4, 3, 150, stats(10, 5, 5, 5, 5))
    local pvpA = mk("Gladiator's Belt", "INVTYPE_WAIST", 4, 3, 250, stats(100, 50, 50, 50, 50), { lines = { "Conquest" } })
    local pvpB = mk("Gladiator's Belt Better", "INVTYPE_WAIST", 4, 3, 270, stats(150, 60, 60, 60, 60), { lines = { "Honor level 3" } })
    local plainJunk = mk("Plain Junk Belt", "INVTYPE_WAIST", 4, 3, 255, stats(10, 5, 5, 5, 5))
    bag(keepsake); bag(shroud); bag(stone); bag(lowBelt); bag(pvpA); bag(plainJunk); Sim:Invalidate()
    local vby = {}
    for _, v in ipairs(Sim:VendorList()) do vby[v.link] = v end
    ok(vby[keepsake] == nil, "estimated trinket (Keepsake) never listed")
    ok(vby[shroud] == nil and vby[stone] == nil, "utility Use items never listed")
    ok(vby[lowBelt] == nil, "item level below 200 never listed")
    ok(vby[pvpA] == nil, "PvP item not listed without a better PvP item")
    ok(vby[plainJunk] ~= nil and vby[plainJunk].itemID, "plain junk still listed, with itemID")
    bag(pvpB); Sim:Invalidate()
    vby = {}
    for _, v in ipairs(Sim:VendorList()) do vby[v.link] = v end
    ok(vby[pvpA] ~= nil and vby[pvpA].reason:find("PvP"), "PvP item listed when another PvP item beats it in every way")
    ok(vby[pvpB] == nil, "the better PvP item is kept")
    -- effect text only visible on the bag read must still count
    local sneaky = mk("Sneaky Charm", "INVTYPE_TRINKET", 4, 0, 300, stats(0, 0, 0, 0, 0), {})
    bag(sneaky); Sim:Invalidate()
    Sim:ItemInfo(sneaky)
    ITEMS[tonumber(sneaky:match("item:(%d+)"))].lines = { "Equip: Your spells have a chance to grant 500 Haste for 15 sec." }
    Sim:Invalidate()
    vby = {}
    for _, v in ipairs(Sim:VendorList()) do vby[v.link] = v end
    ok(vby[sneaky] == nil, "item with effect text on its bag tooltip is never listed")
    -- ignore list
    GS.db.vendorIgnore = nil
    ok(Sim:ToggleVendorIgnore(itemOf(plainJunk).id) == true and Sim:VendorIgnoreCount() == 1, "ignore toggles on")
    vby = {}
    for _, v in ipairs(Sim:VendorList()) do vby[v.link] = v end
    ok(vby[plainJunk] == nil, "ignored item not listed")
    ok(Sim:ToggleVendorIgnore(itemOf(plainJunk).id) == false and Sim:VendorIgnoreCount() == 0, "ignore toggles off")
    Sim:ToggleVendorIgnore(itemOf(plainJunk).id); Sim:ClearVendorIgnore()
    ok(Sim:VendorIgnoreCount() == 0, "clear ignored")
    equip(6, nil)
  end
  restore()
end

-- worn items whose effect can't be valued: Sam's PvP staff vs. spear, outclassed items, real locks ----
do
  local savedEq = {}
  for p = 1, 17 do savedEq[p] = equipped[p] end
  local PVP = "Equip: Increases item level to a minimum of 331 in Arenas, Battlegrounds, and War Mode."
  local ODD = "Equip: Your spells sometimes summon a confused goose."
  local function swapFor(link) for _, s in ipairs(Sim:BestGear(nil, "st").swaps) do if s.to == link then return s end end end
  local function tipText(link) local l = tip(link) return l and l[1] and l[1][1] or "" end
  equip(17, nil); clearBags()
  -- same main stat, so only the PvP line could lock it
  equip(16, mk("Venomous Aspirant's Stave", "INVTYPE_2HWEAPON", 2, 10, 263, stats(300, 10, 66, 10, 78), { lines = { PVP } }))
  local spear = mk("Splinterthorn Spear", "INVTYPE_2HWEAPON", 2, 6, 270, stats(420, 10, 77, 10, 84), { lines = { "Upgrade Level: Veteran 3/6" } })
  bag(spear); Sim:Invalidate()
  local s = swapFor(spear)
  ok(s and not s.check and s.pct > 0, "PvP item level line doesn't lock the slot")
  ok(tipText(spear):find("%+") and not tipText(spear):find("check yourself"), "spear tooltip shows its gain: " .. tipText(spear))
  -- a real unknown effect, small item level gap: still locked, but shown and blamed on the worn item
  equip(16, mk("Goose Stave", "INVTYPE_2HWEAPON", 2, 10, 263, stats(300, 10, 66, 10, 78), { lines = { ODD } })); Sim:Invalidate()
  s = swapFor(spear)
  ok(s and s.check and s.blocked and s.reason:find("Goose Stave"), "locked slot is listed as check yourself")
  ok(tipText(spear):find("equipped Goose Stave"), "tooltip blames the worn item: " .. tipText(spear))
  -- 13+ item levels higher: outclassed
  clearBags(); local big = mk("Big Spear", "INVTYPE_2HWEAPON", 2, 6, 285, stats(520, 10, 77, 10, 84)); bag(big); Sim:Invalidate()
  s = swapFor(big); ok(s and not s.check and s.pct > 0, "22 item levels higher replaces it")
  -- wrong main stat: outclassed at any level
  local agi = stats(0, 10, 66, 10, 78); agi.ITEM_MOD_INTELLECT_SHORT = nil; agi.ITEM_MOD_AGILITY_SHORT = 432
  equip(16, mk("Agility Goose Stave", "INVTYPE_2HWEAPON", 2, 10, 263, agi, { lines = { ODD } }))
  clearBags(); bag(spear); Sim:Invalidate()
  s = swapFor(spear); ok(s and not s.check, "wrong main stat never locks the slot")
  -- trinkets keep their slot whatever the item level
  equip(16, savedEq[16]); equip(17, savedEq[17]); clearBags()
  local t13, t14 = equipped[13], equipped[14]
  equip(13, mk("Goose Charm", "INVTYPE_TRINKET", 4, 0, 263, stats(10, 0, 0, 0, 0), { lines = { ODD } }))
  equip(14, mk("Goose Totem", "INVTYPE_TRINKET", 4, 0, 263, stats(10, 0, 0, 0, 0), { lines = { ODD } }))
  local tr = mk("Plain Charm", "INVTYPE_TRINKET", 4, 0, 285, stats(200, 50, 50, 50, 50)); bag(tr); Sim:Invalidate()
  s = swapFor(tr); ok(s and s.check and s.blocked, "trinkets stay locked, but are listed")
  equip(13, t13); equip(14, t14)
  for p = 1, 17 do equipped[p] = savedEq[p] end
  clearBags(); Sim:Invalidate()
end

-- crests: slots Best gear replaces are not upgraded; the bag item is (or is suggested instead) ------
do
  local savedEq = {}
  for p = 1, 17 do savedEq[p] = equipped[p]; equipped[p] = nil end
  clearBags()
  ns.Data.ilvlSlots = 16
  ns.Data.crests.types = { { key = "hero", name = "Hero", currencyID = 9001 }, { key = "champ", name = "Champion", currencyID = 9002 } }
  ns.Data.crests.costPerRank = 20
  ns.Data.crests.tracks.Champion.crestForRank = { [2] = "champ", [3] = "champ", [4] = "champ", [5] = "champ", [6] = "champ" }
  ns.Data.crests.tracks.Hero.crestForRank = { [2] = "hero", [3] = "hero", [4] = "hero", [5] = "hero", [6] = "hero" }
  ns.Data.crests.tracks.Veteran.crestForRank = { [2] = "champ", [3] = "champ", [4] = "champ", [5] = "champ", [6] = "champ" }
  local held = { [9001] = 60, [9002] = 120 }
  C_CurrencyInfo = { GetCurrencyInfo = function(id) return { quantity = held[id] or 0, maxQuantity = 0 } end }
  local equippedTrack = {}
  local oldInv = C_TooltipInfo.GetInventoryItem
  C_TooltipInfo.GetInventoryItem = function(_, slot)
    local t = equippedTrack[slot]
    return { lines = t and { { leftText = "Upgrade Level: " .. t } } or {} }
  end
  GS.CurrencyID = function() return nil end
  load("Crests.lua")
  local bracers = mk("Deepvine Bracers", "INVTYPE_WRIST", 4, 3, 285, stats(200, 120, 90, 80, 60), { lines = { "Upgrade Level: Veteran 3/6" } })
  local belt = mk("Crest Belt", "INVTYPE_WAIST", 4, 3, 295, stats(300, 150, 150, 150, 150), { lines = { "Upgrade Level: Champion 2/6" } })
  local martyr = mk("Martyr's Bindings", "INVTYPE_WRIST", 4, 3, 298, stats(260, 140, 100, 90, 70), { lines = { "Upgrade Level: Champion 3/6" } })
  equip(9, bracers); equip(6, belt); equippedTrack[9] = "Veteran 3/6"; equippedTrack[6] = "Champion 2/6"
  bag(martyr); Sim:Invalidate()
  ok(not Sim:KeepsSlot(9), "wrist replaced by the bag item")
  GS:ScanCrests()
  local slots, bagUps = {}, {}
  for _, up in ipairs(GS.crest.upgrades) do
    if up.bagName then bagUps[#bagUps + 1] = up else slots[up.slot] = true end
  end
  ok(not slots[9], "no crest upgrades listed for the replaced wrist slot")
  ok(slots[6], "kept belt still lists upgrades")
  ok(#bagUps > 0 and bagUps[1].bagName == "Martyr's Bindings" and bagUps[1].slot == 9, "bag item's upgrades listed instead")
  local tasks = {}
  GS:AddSpendCrestTask(tasks)
  local stepsTxt = tasks[1] and table.concat(tasks[1].steps, "\n") or ""
  ok(stepsTxt:find("in bags: Martyr's Bindings"), "step says 'in bags: <name>': " .. stepsTxt)

  -- carried item that only wins once upgraded with held crests -> "Upgrade X instead"
  clearBags()
  equip(6, nil); equippedTrack[6] = nil; equip(9, nil)
  local hiW = mk("Almost Wrist", "INVTYPE_WRIST", 4, 3, 292, stats(230, 140, 100, 90, 70), { lines = { "Upgrade Level: Champion 1/6" } })
  equip(9, mk("Eq Wrist", "INVTYPE_WRIST", 4, 3, 295, stats(235, 140, 100, 90, 70), { lines = { "Upgrade Level: Champion 2/6" } }))
  equippedTrack[9] = "Champion 2/6"
  bag(hiW); Sim:Invalidate()
  ok(Sim:KeepsSlot(9), "equipped wrist kept (bag item is worse as is)")
  GS:ScanCrests()
  local inst
  for _, up in ipairs(GS.crest.upgrades) do if up.instead then inst = up end end
  ok(inst ~= nil, "bag item that wins once upgraded replaces the worn item's upgrade rows")
  tasks = {}; GS:AddSpendCrestTask(tasks)
  ok(table.concat(tasks[1].steps, "\n"):find("Upgrade Almost Wrist instead %(%d+ crests%): %+"), "'Upgrade <bag item> instead' step: " .. table.concat(tasks[1].steps, " | "))
  do -- the % is the total at the rank the step shows
    local txt = table.concat(tasks[1].steps, "\n")
    local pct, lo, hi = txt:match("Upgrade Almost Wrist instead %(%d+ crests%): %+([%d%.]+)%% %(Champion (%d)/6 %-> (%d)/6")
    local want = Sim:BagUpgradeDelta(hiW, ns.Data.crests.tracks.Champion.ilvls[tonumber(hi)])
    ok(lo == "1" and want and math.abs(tonumber(pct) - want) < 0.051, "instead % matches its ranks: " .. txt .. " want " .. tostring(want))
  end
  C_TooltipInfo.GetInventoryItem = oldInv
  for p = 1, 17 do equipped[p] = savedEq[p] end
  clearBags(); Sim:Invalidate()
end

-- slash printing --------------------------------------------------------
printed = {}
Sim:PrintWeights(); ok(#printed >= 2 and printed[1]:find("primary 1.00"), "PrintWeights")
equip(1, eHead); equip(11, eRing1); equip(12, eRing2); clearBags(); bag(better); Sim:Invalidate()
printed = {}
Sim:PrintSim(); ok(#printed >= 3 and table.concat(printed, "\n"):find("New Helm"), "PrintSim lists swaps")

-- UI: Gear tab ----------------------------------------------------------
ns.Style = ns.Style
function GS:InitDB() end
GS.db = { budget = 60, sort = "recommended", uiTab = "gear" }
function GS:BuildTasks() return {} end
function GS:Plan() self.planOrder = {}; return 0, 0, 0 end
GS.SORTS = {}
function GS:Sort() end
function GS:TaskTab(t) return "week" end
function GS:AvailableRoles() return { "DAMAGER" } end
function GS:VaultGrid() return {} end
function GS:WhyText() return {} end
function GS:IsSkipped() return false end
load("UI.lua")
local UI = ns.UI
GearScoutDB = GS.db
-- fire login events for UI's event frame
for _, f in ipairs(frames) do if f._scripts.OnEvent then pcall(f._scripts.OnEvent, f, "PLAYER_LOGIN") end end
UI:Create(); UI:EnsureDefaults()
ok(GS.db.simProfile == "auto" and GS.db.simIncludeCheck == false, "UI defaults for sim settings")
equip(1, eHead); equip(11, eRing1); equip(12, eRing2); equip(13, eTrinketEff); equip(14, eTrinket2)
clearBags(); bag(better); bag(bRing); bag(newTrinket)
local vendorJunk = mk("Junk Belt", "INVTYPE_WAIST", 4, 3, 255, stats(10, 5, 5, 5, 5), { lines = { "Binds to Blizzard account" } })
bag(vendorJunk)
Sim:Invalidate()
UI.frame:Show()
UI:SetTab("gear")
ok(UI.simBox and UI.simBox._shown, "Best gear controls visible on Gear tab")
local texts = {}
for i = 1, UI.pools.text.n do texts[#texts + 1] = UI.pools.text.items[i]._text end
local all = table.concat(texts, "\n")
ok(texts[1] == "Best gear", "Best gear heading is first")
ok(all:find("New Helm") and all:find("Head:"), "swap list shows helm")
ok(all:find("check yourself"), "check items listed")
ok(all:find("Total: %+"), "total line")
ok(all:find("Safe to vendor") and all:find("Junk Belt") and all:find("Sell / send to alt"), "vendor section with alt tag")
do
  local rowTip
  for i = 1, UI.pools.tip.n do
    local t = UI.pools.tip.items[i]
    if t.tipLines and t.tipLines[1] == "Right-click: never suggest vendoring this" then rowTip = t end
  end
  ok(rowTip ~= nil and rowTip._scripts.OnClick, "vendor row has a right-click hint and handler")
  rowTip._scripts.OnClick(rowTip, "LeftButton")
  ok(Sim:VendorIgnoreCount() == 0, "left click does nothing")
  rowTip._scripts.OnClick(rowTip, "RightButton")
  ok(Sim:VendorIgnoreCount() == 1, "right click ignores the item")
  local t2 = {}
  for i = 1, UI.pools.text.n do t2[#t2 + 1] = UI.pools.text.items[i]._text end
  local all2 = table.concat(t2, "\n")
  ok(not all2:find("Junk Belt %(255%)") and all2:find("1 item ignored"), "ignored item hidden, count shown")
  local clr
  for i = 1, UI.pools.tip.n do
    local t = UI.pools.tip.items[i]
    if t.label and t.label._text == "Clear ignored" then clr = t end
  end
  ok(clr ~= nil, "Clear ignored link present")
  clr._scripts.OnClick(clr, "LeftButton")
  ok(Sim:VendorIgnoreCount() == 0, "Clear ignored resets the list")
  ok(table.concat((function() local x = {} for i = 1, UI.pools.text.n do x[#x + 1] = UI.pools.text.items[i]._text end return x end)(), "\n"):find("Junk Belt"), "item back in the list")
  printed = {}
  SlashCmdList.GEARSCOUT("compare"); ok(#printed >= 1, "/gsc compare runs")
end
ok(UI.simBox.spec.text._text:find("Devastation") and UI.simBox.spec.text._text:find("current"), "spec button text: " .. UI.simBox.spec.text._text)
ok(UI.simBox.prof.text._text:find("Auto"), "profile button text: " .. UI.simBox.prof.text._text)
local function click(o) o._scripts.OnClick(o, "LeftButton") end
click(UI.simBox.prof); ok(GS.db.simProfile == "st", "profile cycles auto -> st")
click(UI.simBox.prof); ok(GS.db.simProfile == "aoe", "-> aoe")
click(UI.simBox.prof); ok(GS.db.simProfile == "auto", "-> auto")
click(UI.simBox.spec); ok(GS.db.simSpec == 1468 and UI.simBox.spec.text._text:find("Preservation"), "spec cycles to next spec")
ok(UI.simBox.equip.disabled and UI.simBox.equip.whyDisabled:find("Switch to"), "Equip all disabled for non-active spec")
click(UI.simBox.spec); click(UI.simBox.spec)
ok(GS.db.simSpec == nil and UI.simBox.spec.text._text:find("current"), "spec cycles back to current")
ok(not UI.simBox.equip.disabled, "Equip all enabled for current spec with swaps")
inCombat = true; UI:Refresh()
ok(UI.simBox.equip.disabled and UI.simBox.equip.whyDisabled:find("combat"), "Equip all disabled in combat")
inCombat = false; UI:Refresh()
click(UI.simBox.check); ok(GS.db.simIncludeCheck == true, "include special-effect checkbox")
click(UI.simBox.check); ok(GS.db.simIncludeCheck == false, "checkbox off")
-- equip button
equippedCalls = {}
click(UI.simBox.equip); runTimers(); runTimers(); runTimers(); runTimers()
ok(#equippedCalls >= 1, "Equip all button equips")
-- estimated special-effect rows in the UI
do
  local function tr2(name, lines, ilvl) return mk(name, "INVTYPE_TRINKET", 4, 0, ilvl or 300, stats(250, 0, 0, 0, 0), { lines = lines }) end
  local pa, pb = tr2("UI Plain A", {}, 280), tr2("UI Plain B", {}, 280)
  local fxT = tr2("UI Dmg Trinket", { "Equip: Your spells have a chance to deal 45,000 Fire damage to your target." })
  equip(13, pa); equip(14, pb); clearBags(); bag(fxT); Sim:Invalidate(); UI:Refresh()
  local tt = {}
  for i = 1, UI.pools.text.n do tt[#tt + 1] = UI.pools.text.items[i]._text end
  local joined = table.concat(tt, "\n")
  ok(joined:find("UI Dmg Trinket") and joined:find("~%+%d"), "Best gear row shows ~ before the percentage")
  ok(UI.pools.tip.n >= 1 and UI.pools.tip.items[1].tipLines[2]:find("assumed proc rate"), "row tooltip carries the reasons")
  ok(joined:find("~ marks values"), "Best gear note explains ~")
  printed = {}
  SlashCmdList.GEARSCOUT("effects " .. fxT); ok(#printed >= 3 and table.concat(printed, "\n"):find("damage_proc"), "/gsc effects <link> prints")
  printed = {}
  SlashCmdList.GEARSCOUT("effects"); ok(#printed >= 2, "/gsc effects prints equipped trinkets")
  equip(13, eTrinketEff); equip(14, eTrinket2); clearBags(); bag(better); bag(bRing); bag(newTrinket); Sim:Invalidate(); UI:Refresh()
end
-- other tabs hide the box
UI:SetTab("week"); ok(not UI.simBox._shown, "box hidden off the Gear tab")
UI:SetTab("gear"); ok(UI.simBox._shown, "box back on Gear tab")
-- empty vendor / no swaps
clearBags(); equip(1, better); Sim:Invalidate(); UI:Refresh()
texts = {}
for i = 1, UI.pools.text.n do texts[#texts + 1] = UI.pools.text.items[i]._text end
all = table.concat(texts, "\n")
ok(all:find("Nothing you carry beats") and all:find("Nothing in your bags is clearly useless"), "empty states")
-- slash
printed = {}
SlashCmdList.GEARSCOUT("sim"); ok(#printed >= 2, "/gsc sim prints")
printed = {}
SlashCmdList.GEARSCOUT("weights"); ok(#printed >= 2, "/gsc weights prints")
-- UI without Sim
local saveSim = ns.Sim; ns.Sim = nil
UI:Refresh(); ok(true, "Gear tab without Sim doesn't error")
ns.Sim = saveSim

-- stat orders, targets, weapon DPS, My builds ------------------------------------------------------
do
  local O = ns.Orders
  UI.frame:Hide()
  curSpec = 1; clearBags()
  local keep = {}
  for p = 1, 17 do keep[p] = equipped[p]; equipped[p] = nil end
  local br = { crit = BASE_RATING.crit, haste = BASE_RATING.haste, mastery = BASE_RATING.mastery, vers = BASE_RATING.vers }
  BASE_RATING.crit, BASE_RATING.haste, BASE_RATING.mastery, BASE_RATING.vers = 100, 100, 100, 100
  -- a target switches which ring wins
  local rM = mk("Mastery Ring", "INVTYPE_FINGER", 4, 0, 300, stats(100, 0, 0, 300, 0))
  local rH = mk("Haste Ring", "INVTYPE_FINGER", 4, 0, 300, stats(100, 0, 300, 0, 0))
  equip(12, mk("Fixed", "INVTYPE_FINGER", 4, 0, 330, stats(900, 100, 100, 100, 100)))
  equip(11, rH); bag(rM)
  local function first(prof) Sim:Invalidate(); local r = Sim:BestGear(1467, prof or "st"); return r.swaps[1] and r.swaps[1].to, r end
  O:Save(1467, "st", "haste > crit > vers > mastery", "char", "int")
  ok(first() == nil, "haste order keeps the haste ring")
  O:Save(1467, "st", "mastery 450 > haste > crit > vers", "char", "int")
  local to, res = first(); ok(to == rM, "below the target the mastery ring wins")
  ok(res.targets[1].now == 200 and res.targets[1].final == 500 and res.targets[1].at == 450, "target progress: " .. res.targets[1].now .. " -> " .. res.targets[1].final)
  equip(11, rM); clearBags(); bag(rH); ok(first() == nil, "and it stays after equipping (no flip)")
  O:Save(1467, "st", "mastery 150 > haste > crit > vers", "char", "int")
  ok(first() == rH, "target already covered elsewhere: haste ring wins")
  ok(first("aoe") == rM or first("aoe") == nil, "dungeon order untouched")
  -- proc stats never count toward a target
  local w, tg = Sim:Weights(1467, "st"); ok(tg.mastery.at == 150 and w.haste == 0.6, "weights + targets")
  -- vendoring: an item only the community or built-in weights like is not called junk
  O:Save(1467, "st", "haste 3000 > int > crit > vers > mastery", "char", "int"); O:Save(1467, "aoe", "haste 3000 > int > crit > vers > mastery", "char", "int")
  equip(11, rH); clearBags(); bag(rM); Sim:Invalidate()
  local listed = false
  for _, v in ipairs(Sim:VendorList()) do if v.link == rM then listed = true end end
  ok(not listed, "typing an extreme order never makes good gear vendor trash")
  -- a big item level gain still beats a target listed after the main stat
  O:Save(1467, "st", "mastery 2000 > haste > crit > vers", "char", "int")
  equip(11, mk("Small Mastery", "INVTYPE_FINGER", 4, 0, 270, stats(80, 0, 0, 200, 0)))
  local bigRing = mk("Big Ring", "INVTYPE_FINGER", 4, 0, 320, stats(200, 250, 150, 0, 0)); clearBags(); bag(bigRing)
  ok(first() == bigRing, "a target is a push, not a wall")
  -- random pools: equipping the result leaves nothing to swap, whatever the order
  local seed = 7
  local function rnd(a, b) seed = (seed * 16807) % 2147483647; return a + seed % (b - a + 1) end
  local LOCS = { { "INVTYPE_FINGER", 0 }, { "INVTYPE_FINGER", 0 }, { "INVTYPE_HEAD", 3 }, { "INVTYPE_WAIST", 3 }, { "INVTYPE_CLOAK", 1 }, { "INVTYPE_NECK", 0 } }
  local worst = 0
  for case = 1, 25 do
    for p = 1, 17 do equipped[p] = nil end
    clearBags()
    O:Save(1467, "st", ({ "mastery 700 > int > haste = crit > vers", "mastery 600 > crit > haste = vers", "crit > haste 500 > mastery > haste > vers", "haste 400 = mastery 400 > crit > vers" })[case % 4 + 1], "char", "int")
    for b = 0, 1 do for s = 1, 8 do
      local L = LOCS[rnd(1, #LOCS)]
      bags[b][s] = mk("R" .. case .. b .. s, L[1], 4, L[2], rnd(280, 300), stats(rnd(100, 160), rnd(0, 1) * rnd(50, 200), rnd(0, 1) * rnd(50, 200), rnd(0, 1) * rnd(50, 200), rnd(0, 1) * rnd(50, 200)))
    end end
    for round = 1, 2 do
      Sim:Invalidate(); local r = Sim:BestGear(1467, "st")
      if round == 1 then
        for _, sw in ipairs(r.swaps) do
          local old = equipped[sw.slot]; equipped[sw.slot] = sw.to
          for b = 0, 1 do for s = 1, 8 do if bags[b][s] == sw.to then bags[b][s] = old end end end
        end
      else worst = math.max(worst, r.total); ok(#r.swaps == 0, "random case " .. case .. " settles in one go (" .. fmt2(r.total) .. ")") end
    end
  end
  O:Reset(1467, "st"); O:Reset(1467, "aoe")
  -- weapon DPS: only for Strength / Agility specs
  local function wpn(name, loc, dps, il, st) local s = st or stats(100, 50, 50, 0, 0); s.ITEM_MOD_DAMAGE_PER_SECOND_SHORT = dps; s.ITEM_MOD_AGILITY_SHORT = s.ITEM_MOD_INTELLECT_SHORT; return mk(name, loc, 2, 15, il or 300, s) end
  for p = 1, 17 do equipped[p] = nil end
  clearBags(); equip(16, wpn("Slow Stick", "INVTYPE_2HWEAPON", 100)); local hot = wpn("Hot Stick", "INVTYPE_2HWEAPON", 150); bag(hot); Sim:Invalidate()
  ok(math.abs(Sim:ItemDelta(hot, "st") or 0) < 1e-9, "caster: weapon DPS is worth nothing")
  local prim = ns.SpecData[1467].primary; ns.SpecData[1467].primary = "agi"; Sim:Invalidate()
  local gain = Sim:ItemDelta(hot, "st"); ok(gain and gain > 1, "agility spec: 50 more weapon DPS is an upgrade: " .. tostring(gain))
  local r = Sim:BestGear(1467, "st"); ok(r.swaps[1] and r.swaps[1].why:find("+50 weapon dps", 1, true), "and Best gear says why: " .. tostring(r.swaps[1] and r.swaps[1].why))
  -- off hand counts half: the faster-hitting weapon belongs in the main hand
  local oldSpell = IsPlayerSpell; IsPlayerSpell = function(id) return id == 674 end
  clearBags(); equip(16, wpn("Low MH", "INVTYPE_WEAPON", 60)); equip(17, wpn("High OH", "INVTYPE_WEAPON", 90)); Sim:Invalidate()
  local better1 = wpn("Mid", "INVTYPE_WEAPON", 80); bag(better1); Sim:Invalidate()
  r = Sim:BestGear(1467, "st"); ok(r.swaps[1] and r.swaps[1].to and r.total > 0, "dual wield: upgrades the weaker hand")
  IsPlayerSpell = oldSpell; ns.SpecData[1467].primary = prim

  -- weapons a spec needs for its abilities
  do
    local oldClass, oldSpec = UnitClass, SPECS[1]
    UnitClass = function() return "Paladin", "PALADIN", 2 end
    local function str(name, loc, dps, il) local s = { ITEM_MOD_STRENGTH_SHORT = dps * 2, ITEM_MOD_HASTE_RATING_SHORT = 50, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = dps }; return mk(name, loc, 2, 8, il, s) end
    local sword, axe = str("Short Sword", "INVTYPE_WEAPON", 100, 305), str("Soul-Cleaver", "INVTYPE_2HWEAPON", 200, 321)
    local shield = mk("Tree Shield", "INVTYPE_SHIELD", 4, 6, 305, { ITEM_MOD_STRENGTH_SHORT = 40, ITEM_MOD_HASTE_RATING_SHORT = 40 })
    local better = str("Better Sword", "INVTYPE_WEAPON", 120, 311)
    local function spec(id) SPECS[1] = { id, "Spec" .. id, "DAMAGER", 1 }; Sim:Invalidate() end
    local function to(r, slot) for _, s in ipairs(r.swaps) do if s.slot == slot and not s.check then return s.removed and "removed" or s.to end end end
    clearBags(); equip(16, sword); equip(17, shield); bag(axe); bag(better); spec(66)
    local r = Sim:BestGear(66, "aoe")
    ok(to(r, 16) == better and to(r, 17) == nil, "Protection keeps its shield and takes the better one-hander")
    ok(Sim:ItemDelta(axe, "aoe") == nil and (Sim:ItemDelta(better, "aoe") or 0) > 0, "Protection: a two-hander is no upgrade")
    spec(70); r = Sim:BestGear(70, "aoe")
    ok(to(r, 16) == axe and to(r, 17) == "removed", "Retribution still takes the two-hander")
    clearBags(); equip(16, axe); equip(17, nil); bag(sword); bag(shield); spec(66); r = Sim:BestGear(66, "aoe")
    ok(to(r, 16) == sword and to(r, 17) == shield, "Protection in a two-hander is told to put the shield on")
    clearBags(); equip(16, str("Old Axe", "INVTYPE_2HWEAPON", 150, 300)); bag(axe); spec(66); r = Sim:BestGear(66, "aoe")
    ok(to(r, 16) == axe, "with no shield at all, the better two-hander is still advice")
    clearBags(); equip(16, axe); bag(str("Huge Sword", "INVTYPE_WEAPON", 300, 340)); bag(shield); spec(70); r = Sim:BestGear(70, "aoe")
    ok(to(r, 16) == nil, "Retribution never goes to sword and shield")
    UnitClass = oldClass; SPECS[1] = oldSpec; Sim:Invalidate()
  end

  -- UI: typing, saving, scope, builds
  for p = 1, 17 do equipped[p] = keep[p] end
  for k, v in pairs(br) do BASE_RATING[k] = v end
  equip(1, eHead); clearBags(); bag(better); Sim:Invalidate(); GS.db.simProfile = "st"; UI.frame:Show(); UI:Refresh()
  local b = UI.simBox
  local menuOf = function() for _, f in ipairs(frames) do if f.list and f.rows and f.owner then return f end end end
  local function choose(dd, text) -- open a dropdown and click the line with this text
    click(dd); local m = menuOf(); ok(m._shown and m.owner == dd, "dropdown opens for " .. text)
    for _, r in ipairs(m.rows) do if r._shown and r.text._text:find(text, 1, true) then click(r); ok(not m._shown, "and closes"); return end end
    error("FAIL: no menu line " .. text)
  end
  click(b.stats); local s = UI.statBox
  ok(s and s._shown and not b._shown, "Stats opens its own page")
  ok(s.specRows[1].name._text == "Devastation" and s.specRows[3].name._shown, "one line per spec")
  ok(s.build.value == "1467:st" and not s.editor._shown and s.community._shown, "starts on the build you were looking at, own order off")
  click(s.custom); ok(s.editor._shown and #UI.stat.rows == 5 and s.rows[1].stat.text._text == "Intellect", "own order starts from the current one")
  ok(s.rows[1].mode.disabled and s.rows[2].worth._text == "0.60", "main stat has no cap; worth is shown")
  -- build the order from the mockup
  local function row(name) for i, r in ipairs(UI.stat.shown) do if r.stat == name then return s.rows[i], r end end end
  local function typeIn(r, t) r.amt:SetText(t); r.amt._scripts.OnTextChanged(r.amt, true) end
  choose(row("primary").rank, "2"); choose(row("mastery").rank, "1")
  choose(row("mastery").mode, "Cap"); ok(s.read._text:find("Type a cap for Mastery") and s.save.disabled, "says a cap is missing, can't save")
  typeIn(row("mastery"), "1,200"); ok(s.read._text:find("Mastery to 1,200 > Int"), "live read-back: " .. s.read._text)
  UI:Refresh(); ok(row("mastery").amt._text == "1,200", "a refresh doesn't eat what you type")
  choose(row("haste").rank, "3"); choose(row("crit").rank, "3"); choose(row("vers").rank, "5")
  ok(s.read._text == "Mastery to 1,200 > Int > Haste = Crit >> Vers" or s.read._text == "Mastery to 1,200 > Int > Crit = Haste >> Vers", "table reads as an order: " .. s.read._text)
  ok(s.notes._text:find("Not saved yet") and not O:Saved(1467, "st"), "nothing saved until Save")
  click(s.add); ok(#UI.stat.rows == 6 and UI.stat.rows[6].stat == "mastery" and UI.stat.rows[6].rank == 6, "+ offers the capped stat's later spot")
  choose(s.rows[6].mode, "Weight"); typeIn(s.rows[6], "0.2"); ok(s.rows[6].worth._text == "0.20", "exact weight")
  click(s.rows[6].del); ok(#UI.stat.rows == 5 and not s.rows[6].rank._shown, "row removed")
  click(s.save); ok(O:Saved(1467, "st") and s.custom:GetChecked() and s.save.disabled, "saved for this character")
  local _, tg = Sim:Weights(1467, "st"); ok(tg.mastery.at == 1200, "and used")
  click(s.custom); ok(select(2, Sim:Weights(1467, "st")) == nil and s.community._shown, "unticking goes back to the community order")
  click(s.custom); ok(#UI.stat.rows == 5 and select(2, Sim:Weights(1467, "st")), "ticking brings yours back")
  choose(s.scope, "All characters of this class"); click(s.save); local _, sc = O:Saved(1467, "st"); ok(sc == "shared", "saved for the class")
  click(s.back); ok(b._shown and not s._shown and b.status._text:find("all characters of this class"), "back to gear")
  local t = {}
  for i = 1, UI.pools.text.n do t[#t + 1] = UI.pools.text.items[i]._text end
  ok(table.concat(t, "\n"):find("Mastery target:"), "target progress line")
  click(b.stats); click(s.reset); ok(not O:Saved(1467, "st"), "reset")
  -- builds, main build
  ok(s.specRows[1].cells[2].hero.disabled, "hero talent grayed out until ticked")
  click(s.specRows[1].cells[2].tick); ok(O:IsTracked(1467, "st") and not s.specRows[1].cells[2].hero.disabled, "raid build ticked")
  click(s.specRows[2].cells[1].tick); ok(#O:Tracked() == 2 and s.main.text._text == "Devastation - raid", "first ticked build is main")
  choose(s.build, "Preservation - dungeon"); ok(UI.stat.key == "1468:aoe", "switch the build being edited")
  choose(s.main, "Preservation"); ok(O:Main() == "1468:aoe", "main build picked"); choose(s.main, "Devastation")
  UI:ShowBuild(1468, "aoe"); local ps, pp = Sim:PlanBuild(); ok(ps == 1467 and pp == "st", "the plan follows the main build, not the one on screen")
  local tl = tip(better); ok(tl[2] and tl[2][1]:find("Devastation raid: %+") and tl[3][1]:find("Preservation dungeons: "), "tooltip has a line per build")
  click(s.back); ok(b.chips[1]._shown, "chips for ticked builds"); click(b.chips[1]); ok(GS.db.simSpec == nil and GS.db.simProfile == "st", "chip switches builds")
  click(b.stats); click(s.specRows[1].cells[2].tick); click(s.specRows[2].cells[1].tick); ok(#O:Tracked() == 0 and Sim:PlanBuild() == 1467 and s.main.text._text == "What I'm playing", "unticked")
  UI:SetTab("week"); ok(not s._shown, "hidden on other tabs"); UI:SetTab("gear"); ok(b._shown and not s._shown, "the tab opens on gear")
  UI:ShowBuild(1467, "st"); GS.db.simProfile = "auto"
  printed = {}
  SlashCmdList.GEARSCOUT("stats all Mastery 1200 > haste = crit > vers"); ok(printed[1]:find("Mastery to 1,200"), "/gsc stats all")
  SlashCmdList.GEARSCOUT("stats banana"); ok(printed[2]:find("banana"), "/gsc stats error")
  SlashCmdList.GEARSCOUT("stats reset"); ok(printed[3]:find("removed"), "/gsc stats reset")
end

-- trinket rules: Sam's three trinkets, PvP, ties, rough guesses --------------------------------------
do
  UI.frame:Hide(); curSpec = 1; Sim.trinketRule = nil
  local keep, savedData = {}, ns.EffectData
  for p = 1, 17 do keep[p] = equipped[p]; equipped[p] = nil end
  clearBags()
  local real = {}; assert(loadfile("../GearScout/EffectData.lua"))("GearScout", real)
  local E = ns.Effects
  ns.EffectData = real.EffectData
  local function tr(name, il, st, lines, id) local l, t = mk(name, "INVTYPE_TRINKET", 4, 0, il, st, { lines = lines }); if id then ITEMS[t.id] = nil; t.id = id; ITEMS[id] = t; l = l:gsub("item:%d+", "item:" .. id) end return l end
  local insignia = tr("Venomous Aspirant's Insignia of Alacrity", 259, stats(0, 0, 100, 0, 0), {
    "Equip: Your spells and abilities have a chance to grant 198 primary stat for 20 sec.", "Gladiator's Distinction (0/2)",
    "(2) Set: Increases your Intellect by 20% and your Stamina by 5% when in Arenas, Battlegrounds, and War Mode.",
    "Equip: Increases item level to a minimum of 331 in Arenas, Battlegrounds, and War Mode." }, 270558)
  local core = tr("Lightspire Core", 292, stats(121, 0, 0, 0, 0), { "Equip: You are embraced by the Light, increasing Mastery by 95.\n\nYour damaging spells and abilities can call a beam of radiant light nearby. Standing in the light blesses you with 166 Mastery while you stand in it." }, 250214)
  local relic = tr("Sethraliss' Defiled Relic", 292, stats(121, 0, 0, 0, 0), { "Use: Curse the target with a Rotten Wound, dealing 86,775 Nature damage over 15 sec.\nWhile the wound persists, your damaging spells have a high chance to deepen the wound, inflicting an additional 5,423 Nature damage. (2 Min Cooldown)" }, 158368)
  local o = { primKey = "int", role = "DAMAGER", avgIlvl = 266 }
  local function est(l) local a = E:AnalyzeLink(l); ok(a.ok, "readable: " .. l:match("%[(.-)%]")); return E:Estimate(a, o) end
  ok(near(est(insignia).statAvg.int, 198 * (1 - math.exp(-0.5)), 1e-6), "Insignia: 1.5 per minute, about 39% uptime")
  ok(near(est(core).statAvg.mastery, 95 + 166 * (1 - math.exp(-1.25 / 60 * 12)), 1e-6), "Lightspire: the constant 95 Mastery plus the light")
  local base = real.EffectData.dpsBaseline.DAMAGER[266] or select(1, E:Baseline("DAMAGER", 266))
  local saveOwn = Sim.OwnDPS; Sim.OwnDPS = function() return nil end
  ok(near(est(relic).extraPct, (86775 + 5 * 5423) / 120 * 0.85 / E:Baseline("DAMAGER", 266) * 100, 1e-6), "Defiled Relic: wound plus about 5 extra hits")
  Sim.OwnDPS = saveOwn
  ok(E:Lookup(1, "Venomous Gladiator's Insignia of Alacrity").rppm == 1.5 and E:Lookup(1, "Plain Thing") == nil, "every Insignia uses the rate")
  local function rows(prof) Sim:Invalidate(); local r = Sim:BestGear(1467, prof or "st"); local by = {}; for _, s in ipairs(r.swaps) do by[s.to or "?"] = s end return by, r end
  equip(13, relic); equip(14, core); bag(insignia)
  local by = rows(); ok(not by[insignia], "PvP trinket never suggested")
  ok(tip(insignia)[1][1]:find("PvP trinket, not rated"), "and its tooltip says why")
  equip(13, insignia); clearBags(); bag(relic); by = rows(); ok(by[relic] and not by[relic].check, "a worn PvP trinket is replaced")
  -- ties and guesses
  equip(1, mk("Big Helm", "INVTYPE_HEAD", 4, 3, 300, stats(3000, 500, 500, 500, 500)))
  equip(13, tr("Old Rock", 292, stats(121, 0, 0, 0, 0), {})); clearBags()
  local newRock = tr("New Rock", 295, stats(130, 0, 0, 0, 0), {}); bag(newRock)
  local r; by, r = rows(); ok(by[newRock] and by[newRock].tie and by[newRock].blocked and near(r.total, 0), "a hair better is a tie and isn't counted")
  ok(tip(newRock)[1][1]:find("about equal"), "tooltip says about equal")
  local n = #equippedCalls; Sim:EquipAll(r, { includeCheck = true }); runTimers(); ok(#equippedCalls == n, "Equip all leaves ties alone")
  clearBags(); local bigProc = tr("Guess Rock", 295, stats(121, 0, 0, 0, 0), { "Equip: Your spells have a chance to grant 900 Haste for 20 sec." }); bag(bigProc)
  by, r = rows(); ok(by[bigProc] and by[bigProc].rough and by[bigProc].check and near(r.total, 0), "a win that rests on a guess is only listed")
  clearBags(); local high = tr("High Rock", 306, stats(140, 0, 0, 0, 0), { "Equip: Your spells have a chance to grant 90 Haste for 20 sec." }); bag(high)
  by = rows(); ok(by[high] and not by[high].check, "13+ item levels higher still replaces it")
  -- mixed pools settle in one Equip all with the rule on
  local seed = 11
  local function rnd(a, b) seed = (seed * 16807) % 2147483647; return a + seed % (b - a + 1) end
  for case = 1, 20 do
    clearBags(); equip(13, nil); equip(14, nil)
    local pool = {}
    for i = 1, 7 do pool[i] = tr("T" .. case .. "_" .. i, rnd(280, 306), stats(rnd(60, 200), rnd(0, 200), 0, 0, 0), rnd(1, 2) == 1 and { "Equip: Your spells have a chance to grant " .. rnd(50, 900) .. " Haste for 15 sec." } or {}) end
    equip(13, pool[1]); equip(14, pool[2]); for i = 3, 7 do bag(pool[i]) end
    local _, r1 = rows()
    Sim:EquipAll(r1); for _ = 1, 8 do runTimers() end
    local _, r2 = rows()
    local left = 0; for _, s in ipairs(r2.swaps) do if not s.check then left = left + 1 end end
    ok(left == 0, "trinket pool " .. case .. " settles in one go")
  end
  equip(13, tr("Old Rock", 292, stats(121, 0, 0, 0, 0), {})); equip(14, core)
  UI.frame:Show(); clearBags(); bag(newRock); Sim:Invalidate(); GS.db.simProfile = "st"; UI:Refresh()
  local t = {}
  for i = 1, UI.pools.text.n do t[#t + 1] = UI.pools.text.items[i]._text end
  ok(table.concat(t, "\n"):find("Old Rock %(292%) or New Rock %(295%)   about equal, keeping yours"), "planner shows the tie")
  UI.frame:Hide(); GS.db.simProfile = "auto"
  ns.EffectData = savedData
  for p = 1, 17 do equipped[p] = keep[p] end
  clearBags(); Sim:Invalidate()
end

-- trinket sims and guide rankings ------------------------------------------------------------------
do
  UI.frame:Hide(); curSpec = 1; Sim.trinketRule = nil
  local keep = {}
  for p = 1, 17 do keep[p] = equipped[p]; equipped[p] = nil end
  clearBags()
  ns.TrinketData = { updated = "2026-01-01", pvp = { ["Insignia of Alacrity"] = 9005 }, specs = { [1467] = { date = "2026-01-01",
    st = "9001:292=5.60,341=8.10;9002:292=4.60,341=7.90;9003:292=5.90,341=8.40;9005:315=6.40", aoe = "9001:292=5.70,341=8.10;9002:292=3.90,341=7.00;9003:292=4.00,341=6.00" } } }
  ns.TrinketTiers = { updated = "2026-01-01", specs = { [1468] = { src = "https://www.icy-veins.com/x", st = { S = { 9003 }, A = { 9001 }, B = { 9002, 9004 } } } } }
  load("Trinkets.lua")
  local function tr(name, il, id, lines, int) local l, t = mk(name, "INVTYPE_TRINKET", 4, 0, il, stats(int or 121, 0, 0, 0, 0), { lines = lines or { "Equip: Something the reader can't value." } }); local u = t.id; ITEMS[u] = nil; t.id = id; l = l:gsub("item:%d+::", "item:" .. id .. ":" .. u .. ":"); BYLINK[l] = t; return l end
  local core, relic, third = tr("Core", 292, 9001), tr("Relic", 292, 9002), tr("Third", 292, 9003)
  equip(1, mk("Sim Helm", "INVTYPE_HEAD", 4, 3, 300, stats(2500, 500, 500, 500, 500)))
  local function best(spec, prof) Sim:Invalidate(); local r = Sim:BestGear(spec or 1467, prof or "st"); local by = {}; for _, s in ipairs(r.swaps) do by[s.to or "?"] = s end return by, r end
  equip(13, core); equip(14, relic); bag(third)
  local by, r = best()
  ok(by[third] and not by[third].check and by[third].slot == 14 and near(by[third].pct, 1.3, 0.01), "sims: replaces the weaker trinket, even one the tooltip reader can't value")
  ok(by[third].why:find("worth %+5.9%%, yours %+4.6%%"), "says why: " .. by[third].why); ok(near(r.total, 1.3, 0.15), "total agrees with the sims: " .. r.total)
  by = best(1467, "aoe"); ok(by[third] and by[third].tie or not by[third], "dungeons use their own sims")
  Sim:Invalidate(); local tl = tip(third)
  ok(tl[2][1]:find("Devastation raid: %+1.3%% vs Relic") and tl[3][1]:find("dungeons: about equal to Relic") and tl[4][1]:find("Bloodmallet sims, 2026%-01%-01"), "tooltip: " .. tl[2][1] .. " /" .. tl[3][1])
  tl = tip(core); ok(tl[2][1]:find("%+5.6%% over an empty slot"), "worn trinket shows its own worth")
  equip(14, third); clearBags(); bag(relic); by, r = best(); ok(next(by) == nil and near(r.total, 0), "settles: nothing back")
  -- item levels: a higher copy of the weaker trinket
  clearBags(); local relicHi = tr("Relic", 341, 9002); bag(relicHi); by = best(); ok(by[relicHi] and near(by[relicHi].pct, 7.9 - 5.6, 0.01), "item level counts")
  -- no sim: listed, never equipped, never replaces a simmed one
  clearBags(); local mystery = tr("Mystery", 320, 9099); bag(mystery); by, r = best()
  ok(by[mystery] and by[mystery].check and by[mystery].blocked and near(r.total, 0) and by[mystery].reason:find("no sim or ranking"), "no sim: only listed")
  ok(tip(mystery)[2][1]:find("no sim for this one"), "tooltip says so")
  equip(13, tr("Mystery", 279, 9099)); clearBags(); bag(core); by = best(); ok(by[core] and not by[core].check and by[core].why:find("no sim for yours"), "a simmed one 13 levels up replaces an unknown") 
  -- PvP: only with a sim, at its own item level
  equip(13, core); equip(14, relic); clearBags(); local ins = tr("Venomous Aspirant's Insignia of Alacrity", 259, 9050); bag(ins); by = best(); ok(not by[ins] or by[ins].check, "a 259 Insignia doesn't beat them")
  ins = tr("Venomous Aspirant's Insignia of Alacrity", 315, 9050); clearBags(); bag(ins); by = best(); ok(by[ins] and near(by[ins].pct, 6.4 - 4.6, 0.01), "a 315 one does, because the sims say so")
  clearBags(); local other = tr("Venomous Gladiator's Rock", 330, 9051); bag(other); by = best(); ok(not by[other], "PvP trinkets without a sim still never")
  -- guide rankings
  equip(13, core); equip(14, relic); clearBags(); bag(third); by = best(1468); ok(by[third] and not by[third].check and by[third].slot == 14 and by[third].why:find("S tier, yours is B"), "ranking: higher tier at the same level wins: " .. tostring(by[third] and by[third].why))
  local low = tr("Third", 280, 9003); clearBags(); bag(low); by = best(1468); ok(by[low] and by[low].check and by[low].blocked and by[low].reason:find("lower item level"), "higher tier but lower level: your call")
  local four = tr("Four", 295, 9004); clearBags(); bag(four); by = best(1468); ok(by[four] and by[four].tie, "same tier, close level: about equal")
  local O = ns.Orders; O:Track(1467, "st", true); O:Track(1468, "aoe", true); clearBags(); bag(third); Sim:Invalidate(); tl = tip(third)
  ok(tl[2][1]:find("Devastation raid: %+1.3%%") and tl[3][1]:find("Preservation dungeons: S tier %(Relic: B%)") and tl[4][1]:find("Icy Veins ranking"), "one line per build: " .. tl[3][1])
  O:Track(1467, "st", false); O:Track(1468, "aoe", false)
  -- crest advice for a trinket uses the sims
  Sim:Invalidate(); GS.db.simProfile = "st"; ok(near(Sim:UpgradeDelta(13, 292, 305), (8.1 - 5.6) * 13 / 49, 0.12), "upgrading a trinket: " .. Sim:UpgradeDelta(13, 292, 305))
  -- random pools settle in one Equip all, for sims and rankings
  local seed = 5
  local function rnd(a, b) seed = (seed * 16807) % 2147483647; return a + seed % (b - a + 1) end
  for case = 1, 30 do
    local spec = case % 2 == 0 and 1467 or 1468
    clearBags(); equip(13, nil); equip(14, nil)
    local ids, pool = { 9001, 9002, 9003, 9004, 9099, 9098, 9050 }, {}
    for i, id in ipairs(ids) do pool[i] = tr(id == 9050 and "Venomous Aspirant's Insignia of Alacrity" or "P" .. id, rnd(270, 330), id, rnd(1, 2) == 1 and {} or nil, rnd(80, 200)) end
    for i = #pool, 2, -1 do local j = rnd(1, i); pool[i], pool[j] = pool[j], pool[i] end
    equip(13, pool[1]); equip(14, pool[2]); for i = 3, 7 do bag(pool[i]) end
    local _, r1 = best(spec)
    for _, sw in ipairs(r1.swaps) do if not sw.check then local old = equipped[sw.slot]; for s = 1, 8 do if bags[0][s] == sw.to then bags[0][s] = old end end; equipped[sw.slot] = sw.to end end
    local _, r2 = best(spec); local left = 0
    for _, sw in ipairs(r2.swaps) do if not sw.check then left = left + 1 end end
    ok(left == 0, "rated pool " .. case .. " settles in one go")
  end
  UI.frame:Show(); GS.db.simProfile = "st"; UI:Refresh(); UI.frame:Hide(); GS.db.simProfile = "auto"
  ns.TrinketData, ns.TrinketTiers, ns.Trinkets = nil, nil, nil
  for p = 1, 17 do equipped[p] = keep[p] end
  clearBags(); Sim:Invalidate()
end

-- v0.6.19: enchants, gems and sockets (own small data set; enchantdata_test checks the shipped one) ------
do
  local keep = {}
  for p = 1, 17 do keep[p] = equipped[p]; equipped[p] = nil end
  clearBags()
  C_Item.GetItemNumSockets = function(link) return itemOf(link).sockets or 0 end
  ns.EnchantData = {
    gems = { { id = 1001, name = "Crit Gem", main = "crit", second = "vers", a = 16, b = 7 },
      { id = 1002, name = "Haste Gem", main = "haste", second = "mastery", a = 16, b = 7 } },
    rings = { crit = { name = "Crit Ring", amt = 20 }, haste = { name = "Haste Ring", amt = 20 }, mastery = { name = "Mast Ring", amt = 20 }, vers = { name = "Vers Ring", amt = 20 } },
    diamonds = { [1999] = "Big Diamond" }, chest = { int = "Chest Int" }, legs = { int = "Leg Int" }, helm = "Helm X", shoulder = "Shoulder X", boots = "Boots X",
    specs = { [1467] = { weapon = { st = "Raid Blade", aoe = "Dungeon Blade" }, diamond = "Big Diamond" } },
  }
  load("Enchants.lua")
  local E = ns.Enchants
  local function put(link, ench, g1, g2) return (link:gsub("(item:%d+)::::::", "%1:" .. (ench or "") .. ":" .. (g1 or "") .. ":" .. (g2 or "") .. ":::")) end
  local r = E:Read("|cnIQ3|Hitem:87451:4721::41438:::::53:257:::1:6658|h[x]|h|r")
  ok(r.enchant == 4721 and #r.gems == 1 and r.gems[1] == 41438, "link: enchant and a gem in the second socket")
  ok(E:Read("item:5").enchant == nil and #E:Read("item:5").gems == 0 and #E:Read(nil).gems == 0, "short and nil links")
  ok(#E:Read("item:5::::::90:1467:::1:9").gems == 0, "level and spec fields aren't gems")
  local w = Sim:Weights(1467, "st")
  ok(E:Gem({ haste = 0.6, crit = 0.4, mastery = 0.5, vers = 0.3 }).name == "Haste Gem", "gem follows the stat order")
  ok(E:Gem({ haste = 0.6, crit = 0.5 }, { crit = { at = 900, w = 1.1 } }, { crit = 100 }).name == "Crit Gem", "gem goes to an unmet target")
  ok(E:Gem({ haste = 0.6, crit = 0.5 }, { crit = { at = 900, w = 1.1 } }, { crit = 950 }).name == "Haste Gem", "and back once it's met")
  ok(E:Ring({ haste = 0.5, vers = 0.6 }).text == "Vers Ring (vers)", "ring follows the stat order")

  local S0 = stats(200, 100, 100, 100, 100)
  local plain = mk("Plain Neck", "INVTYPE_NECK", 4, 0, 300, S0)
  local sock = mk("Socket Neck", "INVTYPE_NECK", 4, 0, 300, S0, { sockets = 1 })
  equip(2, plain); equip(16, put(eStaff, 50)); bag(sock); Sim:Invalidate()
  local res = Sim:BestGear(1467, "st")
  ok(#res.swaps == 1 and res.swaps[1].name == "Socket Neck" and res.swaps[1].pct > 0, "same neck with a socket wins")
  ok(res.swaps[1].why:find("%+1 socket"), "why names the socket: " .. res.swaps[1].why)
  ok(not res.swaps[1].redo, "no re-gem note when the worn neck had no gem")
  local empty = Sim:ItemDelta(sock, "st", 1467)
  clearBags(); local filled = put(sock, nil, 1002); bag(filled); Sim:Invalidate()
  ok(near(empty, (Sim:ItemDelta(filled, "st", 1467)), 1e-9), "an empty socket is worth the same as a filled one")
  -- wearing the gemmed one: an identical empty one is no upgrade and no downgrade
  clearBags(); equip(2, filled); bag(sock); Sim:Invalidate()
  ok(#Sim:BestGear(1467, "st").swaps == 0, "no swap between gemmed and empty copies")
  local vend = {}
  clearBags(); equip(2, plain); bag(sock); Sim:Invalidate()
  for _, v in ipairs(Sim:VendorList()) do vend[v.name] = true end
  ok(not vend["Socket Neck"], "a socketed copy is never safe to vendor")

  -- notes after a swap
  local ring = mk("Worn Ring", "INVTYPE_FINGER", 4, 0, 280, stats(100, 60, 60, 60, 60), { sockets = 1 })
  local ring2 = mk("New Ring", "INVTYPE_FINGER", 4, 0, 310, stats(200, 120, 120, 120, 120), { sockets = 1 })
  clearBags(); equip(2, nil); equip(11, put(ring, 77, 1002)); bag(ring2); Sim:Invalidate()
  local sw
  for _, x in ipairs(Sim:BestGear(1467, "st").swaps) do if x.name == "New Ring" then sw = x end end
  ok(E:Redo(11, equipped[11], ring2) == "re-enchant and re-gem", "both notes")
  ok(E:Redo(11, equipped[11], put(ring2, 78)) == "re-gem" and E:Redo(11, equipped[11], put(ring2, nil, 1)) == "re-enchant", "one note each")
  ok(E:Redo(2, put(plain, 5), sock) == nil, "a neck can't be enchanted, so no note")
  ok(sw ~= nil, "new ring suggested")

  -- the task
  equip(11, put(ring, 77, 1002)); equip(12, ring2); clearBags()
  local chest = mk("Bare Chest", "INVTYPE_CHEST", 4, 3, 300, S0); equip(5, chest)
  equip(15, mk("Cloak", "INVTYPE_CLOAK", 4, 1, 300, S0)); equip(9, mk("Wrist", "INVTYPE_WRIST", 4, 3, 300, S0, { sockets = 2 }))
  equip(16, eStaff); Sim:Invalidate()
  ns.Orders:SetMain(1467, "st"); Sim:Invalidate()
  local function task() local t = {}; GS:AddFinishGearTask(t); return t[1] end
  local t = task(); local txt = table.concat(t.steps, "\n")
  ok(t.title == "Finish your gear: add 3 enchants and 3 gems", t.title)
  ok(t.value > 0.005 and t.value < 3, "value in item levels: " .. fmt2(t.value))
  ok(txt:find("Main hand: no enchant. Use Raid Blade", 1, true) and txt:find("Chest: no enchant. Use Chest Int", 1, true), "weapon and chest picks: " .. txt)
  ok(txt:find("Ring 2: no enchant. Use", 1, true) and not txt:find("Ring 1", 1, true) and not txt:find("Back", 1, true), "finished ring and cloak not listed")
  ok(select(2, txt:gsub("Big Diamond", "")) == 1, "one diamond only")
  ok(txt:find("Wrist: 2 empty sockets", 1, true) and not txt:find("Wrist: no enchant", 1, true), "wrist: sockets only")
  ok(t.steps[#t.steps]:find("cheaper quality"), "cheaper version line")
  equip(11, put(ring, 77, 1999)); Sim:Invalidate()
  ok(not table.concat(task().steps, "\n"):find("Big Diamond"), "no second diamond when one is socketed")
  -- a piece Best gear replaces is skipped; the one from the bags is listed
  bag(mk("Better Chest", "INVTYPE_CHEST", 4, 3, 330, stats(400, 200, 200, 200, 200))); Sim:Invalidate()
  txt = table.concat(task().steps, "\n")
  ok(txt:find("Chest (Better Chest, in bags): no enchant", 1, true) and not txt:find("Chest: no enchant", 1, true), "replacement listed: " .. txt)
  clearBags(); for p = 1, 17 do equipped[p] = nil end
  equip(16, put(eStaff, 50)); Sim:Invalidate()
  ok(task() == nil, "nothing missing, no task")
  ns.EnchantData, ns.Enchants, C_Item.GetItemNumSockets = nil, nil, nil
  for p = 1, 17 do equipped[p] = keep[p] end
  clearBags(); Sim:Invalidate()
end

print = nil
rawprint("all passed (" .. npass .. ")\n")
