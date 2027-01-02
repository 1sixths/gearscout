-- GearScout stat-based gear sim: weights per spec/profile, diminishing returns, best-gear hill climb,
-- per-item deltas for tooltips, and a "safe to vendor" list. An ESTIMATE, not SimulationCraft.
-- Every WoW API call that might not exist (or might error) is wrapped; nothing here should ever throw.
local ADDON, ns = ...
local Sim = {}
ns.Sim = Sim

local floor, max, min, fmt = math.floor, math.max, math.min, string.format

---------------------------------------------------------------------------
-- Constants
---------------------------------------------------------------------------
local ST = { "crit", "haste", "mastery", "vers" }
local DAMP = 0.9              -- damps %-change (it is an estimate)
local ILVL_GROWTH = 1.0105    -- approx stat growth per item level
local TIER_MIN_ILVL = 266
local TIER_SLOTS = { 1, 3, 5, 7, 10 }
local IS_TIER = { [1] = true, [3] = true, [5] = true, [7] = true, [10] = true }
local EPS_PCT = 0.05          -- hill climb stops when no move improves by more than this
local POS_ORDER = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17 }
local SLOT_NAME = {
  [1] = "Head", [2] = "Neck", [3] = "Shoulder", [5] = "Chest", [6] = "Waist", [7] = "Legs", [8] = "Feet",
  [9] = "Wrist", [10] = "Hands", [11] = "Ring 1", [12] = "Ring 2", [13] = "Trinket 1", [14] = "Trinket 2",
  [15] = "Back", [16] = "Main hand", [17] = "Off hand",
}
Sim.SLOT_NAME = SLOT_NAME

-- Rating per 1% at level 90 (APPROX: only used until the real value is learned from your own
-- GetCombatRating / GetCombatRatingBonus, which overrides these as soon as a rating is above zero).
local DEFAULT_RPP = { crit = 700, haste = 660, mastery = 700, vers = 820 }

-- Retail diminishing returns on the rating-derived percentage.
local BRACKETS = { { 0, 30, 1.0 }, { 30, 39, 0.9 }, { 39, 47, 0.8 }, { 47, 54, 0.7 }, { 54, 66, 0.6 }, { 66, 1e9, 0.5 } }

local PRIM_KEY = { [1] = "str", [2] = "agi", [4] = "int" }
local KEY_PRIM = { str = 1, agi = 2, int = 4 }

local STAT_KEYS = {
  str = { "ITEM_MOD_STRENGTH_SHORT", "ITEM_MOD_STRENGTH" },
  agi = { "ITEM_MOD_AGILITY_SHORT", "ITEM_MOD_AGILITY" },
  int = { "ITEM_MOD_INTELLECT_SHORT", "ITEM_MOD_INTELLECT" },
  crit = { "ITEM_MOD_CRIT_RATING_SHORT", "ITEM_MOD_CRIT_RATING", "ITEM_MOD_CRIT_MELEE_RATING_SHORT", "ITEM_MOD_CRIT_SPELL_RATING_SHORT" },
  haste = { "ITEM_MOD_HASTE_RATING_SHORT", "ITEM_MOD_HASTE_RATING", "ITEM_MOD_HASTE_MELEE_RATING_SHORT", "ITEM_MOD_HASTE_SPELL_RATING_SHORT" },
  mastery = { "ITEM_MOD_MASTERY_RATING_SHORT", "ITEM_MOD_MASTERY_RATING" },
  dps = { "ITEM_MOD_DAMAGE_PER_SECOND_SHORT", "ITEM_MOD_DAMAGE_PER_SECOND" },
  vers = { "ITEM_MOD_VERSATILITY", "ITEM_MOD_VERSATILITY_SHORT", "ITEM_MOD_VERSATILITY_RATING_SHORT", "ITEM_MOD_CR_VERSATILITY_SHORT" },
}

local LOC_POS = {
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
  INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
  INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
  INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_RANGED = { 16 }, INVTYPE_RANGEDRIGHT = { 16 },
  INVTYPE_WEAPON = { 16, 17 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
}
local ARMOR_LOCS = { INVTYPE_HEAD = 1, INVTYPE_SHOULDER = 1, INVTYPE_CHEST = 1, INVTYPE_ROBE = 1, INVTYPE_WAIST = 1,
  INVTYPE_LEGS = 1, INVTYPE_FEET = 1, INVTYPE_WRIST = 1, INVTYPE_HAND = 1 }
local TWO_HAND = { INVTYPE_2HWEAPON = true, INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true }
local OFFHAND_ONLY = { INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true, INVTYPE_WEAPONOFFHAND = true }
local ARMOR_FOR = { WARRIOR = 4, PALADIN = 4, DEATHKNIGHT = 4, HUNTER = 3, SHAMAN = 3, EVOKER = 3,
  ROGUE = 2, DRUID = 2, MONK = 2, DEMONHUNTER = 2, PRIEST = 1, MAGE = 1, WARLOCK = 1 }
local SHIELD_CLASS = { WARRIOR = true, PALADIN = true, SHAMAN = true }
local NO_HOLDABLE = { WARRIOR = true, DEATHKNIGHT = true, DEMONHUNTER = true, HUNTER = true, ROGUE = true }
-- Spec IDs that can dual wield (used when IsPlayerSpell(674) is unavailable or for non-active specs).
local DUAL = { [259] = true, [260] = true, [261] = true, [251] = true, [577] = true, [581] = true, [1480] = true,
  [268] = true, [269] = true, [263] = true, [72] = true }
-- Attack power from weapons (Strength and Agility specs): 6 per point of weapon DPS, the same 6 the game and
-- SimulationCraft use. With two weapons it is (main + half of off hand) x 2/3. 1 attack power = 1 main stat.
local WEAPON_AP = 6
-- where a loadout's totals keep the part of a stat that comes from trinket procs etc. (not on your character sheet)
local FXK = { crit = "fcrit", haste = "fhaste", mastery = "fmastery", vers = "fvers" }
local TITANS_GRIP = { [72] = true }
-- Weapons a spec needs for its abilities, which stat weights can't see: a shield for Shield of the Righteous, Avenger's
-- Shield and Shield Slam; a two-hander for Retribution and Arms; two one-handers for Enhancement.
local WEAPON_KIND = { [65] = "shield", [66] = "shield", [73] = "shield", [70] = "two", [71] = "two", [263] = "dual" }
local KIND_OK = {
  shield = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true, INVTYPE_SHIELD = true },
  two = { INVTYPE_2HWEAPON = true },
  dual = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true, INVTYPE_WEAPONOFFHAND = true },
}

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function try(fn, ...)
  if type(fn) ~= "function" then return nil end
  local r = { pcall(fn, ...) }
  if not r[1] then return nil end
  return unpack(r, 2)
end

local function DB()
  return (ns.GS and ns.GS.db) or nil
end

local function Strip(s)
  s = tostring(s or "")
  s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[%w_:]+:", ""):gsub("|r", "")
  return s
end

local function StartsWith(s, prefix)
  if not prefix or prefix == "" then return false end
  return s:sub(1, #prefix):lower() == prefix:lower()
end

local version = 1
local cache = {}
local function ResetCache()
  cache = { best = {}, bestData = {}, ctx = {}, tip = {}, specs = nil, eq = nil, bags = nil, bagItems = nil,
    vendor = nil, talents = nil, state = {} }
end
ResetCache()

function Sim:Invalidate()
  version = version + 1
  ResetCache()
end

local playerClass
local function PlayerClass()
  local _, c = try(UnitClass, "player")
  return c or playerClass or "WARRIOR"
end

local function Say(msg)
  print("|cffffd100GearScout:|r " .. tostring(msg))
end

---------------------------------------------------------------------------
-- Diminishing returns and rating <-> % conversion
---------------------------------------------------------------------------
local function DREff(raw)
  local e = 0
  for _, b in ipairs(BRACKETS) do
    if raw > b[1] then e = e + (min(raw, b[2]) - b[1]) * b[3] end
  end
  return e
end

local function DRRaw(eff)
  local left = eff
  for _, b in ipairs(BRACKETS) do
    local cap = (b[2] - b[1]) * b[3]
    if left <= cap then return b[1] + left / b[3] end
    left = left - cap
  end
  return eff
end
Sim.DREff, Sim.DRRaw = DREff, DRRaw

local mem = {}
local function RPPTable()
  local db = DB()
  if db then
    db.simRpp = db.simRpp or {}
    return db.simRpp
  end
  return mem
end

local function RPP(stat)
  local v = RPPTable()[stat]
  if type(v) == "number" and v > 0 then return v end
  return DEFAULT_RPP[stat]
end
Sim.RatingPerPct = RPP

-- Percentage you actually get from `rating` of `stat` after diminishing returns.
function Sim:EffectivePct(stat, rating)
  rating = tonumber(rating) or 0
  if rating <= 0 then return 0 end
  return DREff(rating / RPP(stat))
end

-- Rating-equivalent of that effective % (so diminishing returns lower the value of more rating).
local function EffRating(stat, rating)
  if rating <= 0 then return 0 end
  local rpp = RPP(stat)
  return DREff(rating / rpp) * rpp
end

local function CRId(stat, primKey)
  local spell = primKey == "int"
  if stat == "crit" then return spell and (CR_CRIT_SPELL or 11) or (CR_CRIT_MELEE or 9) end
  if stat == "haste" then return spell and (CR_HASTE_SPELL or 20) or (CR_HASTE_MELEE or 18) end
  if stat == "mastery" then return CR_MASTERY or 26 end
  return CR_VERSATILITY_DAMAGE_DONE or 29
end

-- Your real ratings, learning rating-per-% from the game's own numbers.
local function PlayerRatings(primKey)
  local r = {}
  local t = RPPTable()
  for _, s in ipairs(ST) do
    local cr = CRId(s, primKey)
    local rating = tonumber((try(GetCombatRating, cr))) or 0
    local bonus = tonumber((try(GetCombatRatingBonus, cr)))
    r[s] = rating
    if rating > 0 and bonus and bonus > 0 then
      local raw = DRRaw(bonus) -- the game's % already includes diminishing returns
      if raw > 0 then t[s] = rating / raw end
    end
  end
  return r
end

---------------------------------------------------------------------------
-- Specs and weights
---------------------------------------------------------------------------
local function FindData(specID, class, name)
  local SD = ns.SpecData
  if type(SD) ~= "table" then return nil end
  if specID and SD[specID] then return SD[specID] end
  if class and name then
    local key = class .. ":" .. name
    if SD[key] then return SD[key] end
    for k, v in pairs(SD) do
      if type(k) == "string" and k:lower() == key:lower() then return v end
    end
    for _, v in pairs(SD) do
      if type(v) == "table" and v.class == class and v.name == name then return v end
    end
  end
  return nil
end

local function ClassSpecs()
  if cache.specs then return cache.specs end
  local list = {}
  local class = PlayerClass()
  local n = tonumber((try(GetNumSpecializations))) or 0
  for i = 1, n do
    local id, name, _, _, role, primStat = try(GetSpecializationInfo, i)
    if id then
      local data = FindData(id, class, name)
      list[#list + 1] = { id = id, name = name, index = i, role = role, class = class, data = data,
        primKey = (data and data.primary) or PRIM_KEY[primStat] or "int" }
    end
  end
  cache.specs = list
  return list
end

local function CurrentSpecID()
  local idx = try(GetSpecialization)
  if not idx then return nil end
  local id = try(GetSpecializationInfo, idx)
  return id
end

local function SpecInfoByID(specID)
  if not specID then return nil end
  for _, sp in ipairs(ClassSpecs()) do
    if sp.id == specID then return sp end
  end
  local d = type(ns.SpecData) == "table" and ns.SpecData[specID]
  if d then return { id = specID, name = d.name, class = d.class, data = d, primKey = d.primary or "int" } end
  return nil
end

function Sim:CurrentSpecID() return CurrentSpecID() end

-- { { id, name, current }, ... } for the character's class.
function Sim:SpecList()
  local cur = CurrentSpecID()
  local out = {}
  for _, sp in ipairs(ClassSpecs()) do
    out[#out + 1] = { id = sp.id, name = sp.name, current = sp.id == cur, hasData = sp.data ~= nil }
  end
  return out
end

function Sim:PrimKey(specID)
  local sp = SpecInfoByID(specID)
  return sp and sp.primKey or nil
end

function Sim:SpecName(specID)
  local sp = SpecInfoByID(specID)
  if sp and sp.name then return sp.name end
  return specID and ("Spec " .. tostring(specID)) or "?"
end

-- Names (lowercase) of the talents you have taken; empty when the trait APIs are unavailable.
local function TalentNames()
  if cache.talents then return cache.talents end
  local set = {}
  pcall(function()
    local cfg = C_ClassTalents.GetActiveConfigID()
    if not cfg then return end
    local info = C_Traits.GetConfigInfo(cfg)
    for _, treeID in ipairs(info and info.treeIDs or {}) do
      for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
        local node = C_Traits.GetNodeInfo(cfg, nodeID)
        local entryID = node and (node.currentRank or 0) > 0 and node.activeEntry and node.activeEntry.entryID
        if entryID then
          local e = C_Traits.GetEntryInfo(cfg, entryID)
          local def = e and e.definitionID and C_Traits.GetDefinitionInfo(e.definitionID)
          local sid = def and def.spellID
          local nm
          if sid then
            nm = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(sid)) or (GetSpellInfo and GetSpellInfo(sid))
          end
          if nm then set[nm:lower()] = true end
        end
      end
    end
  end)
  cache.talents = set
  return set
end

local function Profile2(p) return (p == "st") and "st" or "aoe" end

-- Weights for a spec + content. Second result: targets { stat = { at = rating, w = weight until reached } }.
-- Order: your saved order, the community order for your hero talent, then the built-in weights (SpecData).
-- variant: "base" ignores your own order, "hero:<Name>" takes that hero's community order.
function Sim:Weights(specID, profile, variant)
  profile = Profile2(profile)
  specID = specID or CurrentSpecID()
  local sp = SpecInfoByID(specID)
  local data = sp and sp.data
  local rs = sp and ns.Orders and ns.Orders:Resolve(specID, profile, sp.primKey, variant)
  if rs then
    local c = {}
    for k, v in pairs(rs.P.w) do c[k] = v end
    return c, next(rs.P.tgt) and rs.P.tgt or nil
  end
  local w = { primary = 1, crit = 0.5, haste = 0.5, mastery = 0.5, vers = 0.5 }
  local src = data and type(data.weights) == "table" and (data.weights[profile] or data.weights.st or data.weights.aoe)
  if src then
    for k in pairs(w) do
      if type(src[k]) == "number" then w[k] = src[k] end
    end
  end
  if data and type(data.talents) == "table" and specID == CurrentSpecID() then
    local taken = TalentNames()
    for _, t in ipairs(data.talents) do
      local prof = t.profile
      if t.name and (prof == nil or prof == "both" or prof == profile) and taken[tostring(t.name):lower()]
        and w[t.stat or ""] and type(t.mult) == "number" and t.stat ~= "primary" then
        w[t.stat] = w[t.stat] * t.mult
      end
    end
  end
  return w
end

-- Best guess whether you are on single target (raid boss / Prey) or multi-target content today.
function Sim:Profile()
  local db = DB()
  local p = db and db.simProfile or "auto"
  if p == "st" or p == "aoe" then return p end
  local GS = ns.GS
  local st, aoe = 0, 0
  for _, e in ipairs(GS and GS.planOrder or {}) do
    local t = e.task
    if t then
      local m = (t.mins or 0) * (e.times or 1)
      local id = tostring(t.id or "")
      if id:sub(1, 5) == "raid_" or id:sub(1, 5) == "prey_" then st = st + m else aoe = aoe + m end
    end
  end
  return (st > aoe) and "st" or "aoe"
end

local PROFILE_LABEL = { st = "raid", aoe = "dungeons" }
function Sim:ProfileLabel(p) return PROFILE_LABEL[p] or "dungeons" end

-- The spec + content the weekly plan, crests and tasks are for: your main build, or what you play now.
function Sim:PlanBuild()
  local id, p
  if ns.Orders then id, p = ns.Orders.Split(ns.Orders:Main()) end
  if id and SpecInfoByID(id) then return id, Profile2(p) end
  return CurrentSpecID(), self:Profile()
end

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------
local infoCache = {}

-- "Equip: Increases item level to a minimum of 331 in Arenas, Battlegrounds, and War Mode." does nothing
-- outside PvP, so it isn't a special effect.
function Sim.IsPvPLine(text)
  local l = tostring(text or ""):lower()
  return l:find("item level", 1, true) and (l:find("arena", 1, true) or l:find("battleground", 1, true)
    or l:find("war mode", 1, true)) and true or false
end

-- Scan tooltip lines: effect text (Equip:/Use:/Chance on hit:), Use: text and PvP markers.
local function ScanLines(data)
  local f = { hasEffect = false, hasUse = false, pvp = false }
  if not data or type(data.lines) ~= "table" then return f end
  local fEquip = ITEM_SPELL_TRIGGER_ONEQUIP or "Equip:"
  local fUse = ITEM_SPELL_TRIGGER_ONUSE or "Use:"
  local fProc = ITEM_SPELL_TRIGGER_ONPROC or "Chance on hit:"
  for _, line in ipairs(data.lines) do
    local text = line and Strip(line.leftText)
    if text and text ~= "" then
      if Sim.IsPvPLine(text) then
        f.pvp = true
      elseif StartsWith(text, fUse) then
        f.hasEffect, f.hasUse = true, true
      elseif StartsWith(text, fEquip) or StartsWith(text, fProc) then
        f.hasEffect = true
      end
      local lower = text:lower()
      if lower:find("pvp", 1, true) or lower:find("conquest", 1, true) or lower:find("%f[%a]honor%f[%A]") then f.pvp = true end
    end
  end
  return f
end

local function EffectCat(e)
  return type(e.kind) == "string" and (e.kind:match("^(%a+)_") or e.kind) or "unknown"
end

local function ParseTip(info, data)
  if not data or type(data.lines) ~= "table" then
    -- nothing readable: keep whatever an earlier read found
    if not info.tipParsed then
      info.alt, info.uniqueMax, info.fx = false, 1, nil
      info.check = info.equipLoc == "INVTYPE_TRINKET"
      info.fxReason = info.check and "tooltip not readable" or nil
    end
    return
  end
  local fUnique = ITEM_UNIQUE_EQUIPPABLE or "Unique-Equipped"
  local upg = ITEM_UPGRADE_TOOLTIP_FORMAT_STRING or "Upgrade Level: %s %d/%d"
  local upgPat = upg:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.-)"):gsub("%%d", "(%%d+)")
  local alt, unique, uniqueMax, track, cur, top = false, nil, 1, nil, nil, nil
  for _, line in ipairs(data.lines) do
    local text = line and Strip(line.leftText)
    if text and text ~= "" then
      if StartsWith(text, fUnique) then
        unique = Strip(text:match(":%s*([^%(]+)") or tostring(info.itemID)):gsub("%s+$", "")
        uniqueMax = tonumber(text:match("%((%d+)%)")) or 1
        if unique == "" then unique = tostring(info.itemID) end
      end
      local lower = text:lower()
      if lower:find("warbound", 1, true) or lower:find("binds to blizzard", 1, true)
        or lower:find("blizzard account bound", 1, true) or lower:find("binds when equipped", 1, true)
        or (ITEM_BIND_TO_BNETACCOUNT and text == ITEM_BIND_TO_BNETACCOUNT)
        or (ITEM_BNETACCOUNTBOUND and text == ITEM_BNETACCOUNTBOUND)
        or (ITEM_BIND_ON_EQUIP and text == ITEM_BIND_ON_EQUIP) then
        alt = true
      end
      local tr, c, t = text:match(upgPat)
      if tr and not track then track, cur, top = tr, tonumber(c), tonumber(t) end
    end
  end
  info.tipParsed = true
  info.alt = alt or info.alt or false
  if unique then info.unique, info.uniqueMax = unique, uniqueMax end
  info.uniqueMax = info.uniqueMax or 1
  if track then info.track, info.trackCur, info.trackTop = track, cur, top end

  -- effect text. Sticky: a later read that shows fewer lines never turns a special-effect item into a plain one.
  local fl = ScanLines(data)
  info.hasEffect = info.hasEffect or fl.hasEffect
  info.hasUse = info.hasUse or fl.hasUse
  info.pvp = info.pvp or fl.pvp
  if fl.hasEffect then
    info.check, info.fx, info.fxReason, info.useOdd = false, nil, nil, false
    local an
    if ns.Effects and ns.Effects.Analyze then
      local okA, r = pcall(ns.Effects.Analyze, ns.Effects, { data = data, itemID = info.itemID, name = info.name })
      if okA and type(r) == "table" then an = r end
    end
    if not an then
      info.check, info.fxReason = true, "effect estimator not loaded"
    elseif an.ok then
      if not an.none then info.fx = an end
    else
      info.check = true
      info.fxReason = (#(an.issues or {}) > 0) and table.concat(an.issues, ", ") or "unrecognised effect text"
    end
    if an then
      for _, e in ipairs(an.effects or {}) do
        local cat = EffectCat(e)
        if e.trigger == "use" and cat ~= "stat" and cat ~= "damage" then info.useOdd = true end
      end
      if fl.hasUse and not an.ok then info.useOdd = true end
    end
  elseif not info.hasEffect then
    info.check, info.fx, info.fxReason = false, nil, nil
  end
end

-- An item's value must not depend on where it sits. Effect numbers come from the item link's
-- tooltip, the same one used whether the item is worn or in bags. The bag tooltip is read first
-- only for things the link can't show (binding, PvP text); the link read then wins for effects.
local function ReadTip(info, link, bag, bslot)
  local bd, hd
  if bag and bslot and C_TooltipInfo and C_TooltipInfo.GetBagItem then
    bd = try(C_TooltipInfo.GetBagItem, bag, bslot)
    info.bagRead = bd and true or false
  end
  if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
    hd = try(C_TooltipInfo.GetHyperlink, link)
  end
  if bd then ParseTip(info, bd); info.fxSrc = "bag" end
  if hd then ParseTip(info, hd); info.fxSrc = "link" end
  if not bd and not hd then ParseTip(info, nil) end
end

local function NormStats(raw)
  local st = { str = 0, agi = 0, int = 0, crit = 0, haste = 0, mastery = 0, vers = 0, dps = 0 }
  if type(raw) ~= "table" then return st end
  for key, names in pairs(STAT_KEYS) do
    local v = 0
    for _, n in ipairs(names) do
      local x = tonumber(raw[n])
      if x and x > v then v = x end
    end
    st[key] = v
  end
  return st
end

-- Cached static facts about an item link. nil for non-strings.
local function ItemInfo(link, bag, bslot)
  if type(link) ~= "string" then return nil end
  local info = infoCache[link]
  if info and not info.pending then
    if bag and not info.bagRead and info.gear then ReadTip(info, link, bag, bslot) end
    return info
  end
  info = info or { link = link }
  local ok, itemID, _, _, equipLoc, _, classID, subID = pcall(C_Item.GetItemInfoInstant, link)
  info.itemID, info.equipLoc, info.classID, info.subID = ok and itemID or nil, ok and equipLoc or nil, classID, subID
  if not ok or not itemID or not LOC_POS[equipLoc or ""] or (classID ~= 2 and classID ~= 4) then
    info.gear, info.pending = false, false
    infoCache[link] = info
    return info
  end
  info.gear = true
  local r = { pcall(C_Item.GetItemInfo, link) }
  info.name = (r[1] and r[2]) or link:match("%[(.-)%]")
  info.quality = r[1] and r[4] or nil
  info.minLevel = r[1] and r[6] or nil
  info.setID = r[1] and r[17] or nil
  if info.setID == 0 then info.setID = nil end
  info.anySet = info.setID -- old tier and other sets: still never listed as safe to vendor
  if info.setID and ns.GS and ns.GS.IsSeasonTier and not ns.GS:IsSeasonTier(info.setID) then info.setID = nil end
  info.ilvl = tonumber((try(C_Item.GetDetailedItemLevelInfo, link))) or (r[1] and tonumber(r[5])) or nil
  local raw = try(C_Item.GetItemStats, link)
  info.stats = NormStats(raw)
  info.sockets, info.gems = 0, 0
  if ns.Enchants then info.sockets, info.gems = ns.Enchants:Sockets(link) end
  info.pending = not (r[1] and r[2] and info.ilvl and raw)
  if not info.tipRead then
    ReadTip(info, link, bag, bslot)
    info.tipRead = true
  elseif bag and not info.bagRead then
    ReadTip(info, link, bag, bslot)
  end
  if info.pending then cache.incomplete = true end
  infoCache[link] = info
  return info
end
Sim.ItemInfo = function(_, link) return ItemInfo(link) end

local function DualWield(specID)
  if specID == CurrentSpecID() then
    local ok, r = pcall(IsPlayerSpell, 674)
    if ok and r then return true end
  end
  return DUAL[specID] and true or false
end

-- Can this character wear the item at all (armor type, level, shields, weapon type)?
local function Usable(info)
  if not info or not info.gear or info.pending then return false end
  local lvl = tonumber((try(UnitLevel, "player"))) or 90
  if info.minLevel and info.minLevel > lvl then return false end
  local class = PlayerClass()
  local loc = info.equipLoc
  if info.classID == 4 then
    if info.subID == 5 then return false end -- cosmetic
    if ARMOR_LOCS[loc] then
      local need = ARMOR_FOR[class]
      if need and info.subID ~= need then return false end
    end
    if loc == "INVTYPE_SHIELD" and not SHIELD_CLASS[class] then return false end
    if loc == "INVTYPE_HOLDABLE" and NO_HOLDABLE[class] then return false end
  elseif info.classID == 2 then
    if C_PlayerInfo and C_PlayerInfo.CanUseItem then
      local ok, res = pcall(C_PlayerInfo.CanUseItem, info.itemID)
      if ok and res == false then return false end
    end
  end
  return true
end

local function TrackData()
  local c = ns.Data and ns.Data.crests
  return c and c.tracks
end

local function TrackDef(name)
  local t = TrackData()
  if not t or not name then return nil end
  if t[name] then return t[name] end
  for k, v in pairs(t) do
    if tostring(k):lower() == tostring(name):lower() then return v end
  end
end

local function TrackRank(info)
  local d = info and TrackDef(info.track)
  return d and d.ilvls and d.ilvls[1] or 0
end

local function MaxIlvl(info)
  local d = info and TrackDef(info.track)
  if d and d.ilvls and info.trackTop and d.ilvls[info.trackTop] then
    return max(d.ilvls[info.trackTop], info.ilvl or 0)
  end
  return info and info.ilvl or 0
end

-- Item "object" used inside loadouts.
local function NewItem(link, bag, bslot, pos0, order)
  local info = ItemInfo(link, bag, bslot)
  if not info or not info.gear then return nil end
  return { link = link, info = info, bag = bag, bagSlot = bslot, pos0 = pos0, order = order or 0,
    ilvl = info.ilvl or 0, stc = {} }
end

local Rated, Value -- trinket ratings and loadout value, defined below
local function StOf(it, primKey)
  local scale = it.scale
  local c = (not scale) and it.stc[primKey]
  if c then return c end
  local s = it.info.stats
  local f = scale or 1
  c = { prim = (s[primKey] or 0) * f, crit = s.crit * f, haste = s.haste * f, mastery = s.mastery * f, vers = s.vers * f,
    dps = (s.dps or 0) * f }
  if not scale then it.stc[primKey] = c end
  return c
end

local function Scaled(it, f)
  local c = {}
  for k, v in pairs(it) do c[k] = v end
  c.scale = f
  return c
end

-- Estimated special-effect value of an item for a context: { s = { prim, crit, haste, mastery, vers }, extra, reasons, conf }
local function FxOf(it, ctx)
  local an = it.info.fx
  if not an or (ctx.simmed and it.info.equipLoc == "INVTYPE_TRINKET") then return nil end
  local c = ctx.fx[it.info]
  if c ~= nil then return c or nil end
  local est
  if ns.Effects and ns.Effects.Estimate then
    local ok, r = pcall(ns.Effects.Estimate, ns.Effects, an, { primKey = ctx.primKey, role = ctx.role, avgIlvl = ctx.avgIlvl })
    if ok then est = r end
  end
  local rec
  if est then
    local sa = est.statAvg or {}
    rec = { s = { prim = sa[ctx.primKey] or 0, crit = sa.crit or 0, haste = sa.haste or 0, mastery = sa.mastery or 0,
      vers = sa.vers or 0 }, extra = est.extraPct or 0, reasons = est.reasons or {}, conf = est.confidence }
  else
    rec = { s = { prim = 0, crit = 0, haste = 0, mastery = 0, vers = 0 }, extra = 0, reasons = { "effect not estimated" }, conf = "low" }
  end
  ctx.fx[it.info] = rec
  return rec
end

-- reasons (deduplicated, in order) of every estimated item in `items`; second result = any estimated item at all
local function FxReasons(ctx, items)
  local reasons, seen, any = {}, {}, false
  for _, it in ipairs(items) do
    local fx = it and FxOf(it, ctx)
    if fx then
      any = true
      for _, r in ipairs(fx.reasons) do
        if not seen[r] then seen[r] = true; reasons[#reasons + 1] = r end
      end
    end
  end
  return reasons, any
end

local function Equipped()
  if cache.eq then return cache.eq end
  local eq = {}
  for _, pos in ipairs(POS_ORDER) do
    local link = try(GetInventoryItemLink, "player", pos)
    if link then
      local it = NewItem(link, nil, nil, pos, 0)
      if it then eq[pos] = it end
    end
  end
  cache.eq = eq
  return eq
end

local function ScanBags()
  if cache.bags then return cache.bags end
  local out = {}
  local nb = NUM_BAG_SLOTS or 4
  local CC = C_Container
  for bag = 0, CC and nb or -1 do
    local n = tonumber((try(CC.GetContainerNumSlots, bag))) or 0
    for s = 1, n do
      local link = try(CC.GetContainerItemLink, bag, s)
      if link then out[#out + 1] = { bag = bag, slot = s, link = link } end
    end
  end
  cache.bags = out
  return out
end

-- Bag gear this character can wear. list = non-special items, checks = items with Equip/Use effects.
local function BagGear()
  if cache.bagItems then return cache.bagItems end
  local list, checks, all = {}, {}, {}
  local order = 0
  for _, b in ipairs(ScanBags()) do
    local link = b.link
    if not infoCache[link] or infoCache[link].gear ~= false then
      local it = NewItem(link, b.bag, b.slot, nil, order + 1)
      if it and Usable(it.info) then
        order = order + 1
        it.order = order
        all[#all + 1] = it
        if it.info.check then checks[#checks + 1] = it else list[#list + 1] = it end
      end
    end
  end
  local function byIlvl(a, b) return (a.ilvl or 0) > (b.ilvl or 0) end
  table.sort(list, byIlvl)
  table.sort(checks, byIlvl)
  cache.bagItems = { list = list, checks = checks, all = all }
  return cache.bagItems
end

---------------------------------------------------------------------------
-- Evaluation context (spec + profile)
---------------------------------------------------------------------------
local function SumEquipped(eq, primKey)
  local t = { prim = 0, crit = 0, haste = 0, mastery = 0, vers = 0, dps = 0 }
  for _, it in pairs(eq) do
    local s = StOf(it, primKey)
    for k, v in pairs(s) do t[k] = t[k] + v end
  end
  return t
end

local function CurrentPrimKey()
  local sp = SpecInfoByID(CurrentSpecID())
  return sp and sp.primKey or "int"
end

-- Totals of the player with their current gear for a given primary stat.
local function BaseTotals(primKey)
  if cache.state[primKey] then return cache.state[primKey] end
  local eq = Equipped()
  local curKey = CurrentPrimKey()
  local ratings = PlayerRatings(primKey)
  local sumKey = SumEquipped(eq, primKey)
  local sumCur = SumEquipped(eq, curKey)
  local okStat, _, effStat = pcall(UnitStat, "player", KEY_PRIM[curKey])
  local curStat = okStat and tonumber(effStat) or nil
  local offset = 0
  if curStat and curStat > 0 then offset = curStat - sumCur.prim end
  local base = { prim = sumKey.prim + offset, crit = ratings.crit, haste = ratings.haste,
    mastery = ratings.mastery, vers = ratings.vers }
  if base.prim < 0 then base.prim = 0 end
  cache.state[primKey] = base
  return base
end

local function AvgIlvl()
  -- first result = best gear you carry (does not change when you swap), second = what you wear
  local ok, a, b = pcall(GetAverageItemLevel)
  local v = ok and tonumber(a) or nil
  if not v or v <= 0 then v = ok and tonumber(b) or nil end
  if not v or v <= 0 then v = tonumber(ns.GS and ns.GS.avg) or 280 end
  return v
end

-- The rule applies only when you own weapons that meet it: someone without a shield still gets advice.
local function WeaponKind(specID)
  local kind = WEAPON_KIND[specID]
  if not kind then return nil end
  local one, two, shield = 0, 0, 0
  local function count(it)
    local loc = it.info.equipLoc
    if loc == "INVTYPE_SHIELD" then shield = shield + 1
    elseif loc == "INVTYPE_2HWEAPON" then two = two + 1
    elseif KIND_OK.dual[loc] then one = one + 1 end
  end
  for _, it in pairs(Equipped()) do count(it) end
  for _, it in ipairs(BagGear().all) do count(it) end
  local own = kind == "shield" and one > 0 and shield > 0 or kind == "two" and two > 0 or kind == "dual" and one > 1
  return own and kind or nil
end

local function GetCtx(specID, profile, variant)
  profile = Profile2(profile)
  local key = tostring(specID) .. ":" .. profile .. (variant and (":" .. variant) or "")
  if cache.ctx[key] then return cache.ctx[key] end
  local sp = SpecInfoByID(specID)
  if not sp then return nil end
  local data = sp.data
  local set = data and data.set or {}
  local base = BaseTotals(sp.primKey)
  local eq = Equipped()
  local eqSum = SumEquipped(eq, sp.primKey)
  local w, tgt = Sim:Weights(specID, profile, variant)
  local ctx = {
    sp = sp, specID = specID, profile = profile, primKey = sp.primKey,
    w = w, tgt = tgt, wdps = sp.primKey ~= "int",
    set = { two = tonumber(set.two) or 2.5, four = tonumber(set.four) or 4.0 },
    base = base,
    naked = { prim = base.prim - eqSum.prim, crit = base.crit - eqSum.crit, haste = base.haste - eqSum.haste,
      mastery = base.mastery - eqSum.mastery, vers = base.vers - eqSum.vers },
    dual = DualWield(specID),
    tg = TITANS_GRIP[specID] and true or false,
    kind = WeaponKind(specID),
    role = sp.role or (data and data.role) or "DAMAGER",
    avgIlvl = AvgIlvl(),
    fx = {}, rated = {},
  }
  if ns.Enchants then
    -- every socket counts as the spec's usual gem, filled or not. Gems you wear are already in your ratings.
    ctx.gem = ns.Enchants:Gem(w, tgt, base)
    ctx.ring = ns.Enchants:Ring(w, tgt, base)
    for k, v in pairs(ctx.gem and ctx.gem.stats or {}) do
      for _, it in pairs(eq) do ctx.naked[k] = ctx.naked[k] - v * (it.info.gems or 0) end
    end
  end
  ctx.ratesTrinkets = ns.Trinkets and Sim.trinketRule ~= false and ns.Trinkets:Kind(specID, profile) ~= nil or false
  ctx.simmed = ns.Trinkets and ns.Trinkets:Kind(specID, profile) == "sim" or false
  do -- your weighted stats now, to turn sim percentages into the same scale
    local mh, oh = eq[16] and StOf(eq[16], sp.primKey).dps or 0, eq[17] and StOf(eq[17], sp.primKey).dps or 0
    ctx.vb = Value(ctx, { prim = base.prim, crit = base.crit, haste = base.haste, mastery = base.mastery, vers = base.vers,
      mh = mh, oh = oh })
  end
  cache.ctx[key] = ctx
  return ctx
end

-- Pick the tier set to aim for from everything you own (worn + carried): the set that fills the most tier
-- slots (lowest id on ties). Independent of what happens to be worn right now.
local function ResolveSet(ctx, eq, extra)
  local slots = {}
  local function add(it, pos)
    if it and it.info.setID and (it.ilvl or 0) >= TIER_MIN_ILVL and IS_TIER[pos] then
      local t = slots[it.info.setID]
      if not t then t = {}; slots[it.info.setID] = t end
      t[pos] = true
    end
  end
  for _, p in ipairs(TIER_SLOTS) do add(eq[p], p) end
  for _, it in ipairs(extra or {}) do
    local pos = LOC_POS[it.info.equipLoc]
    if pos then add(it, pos[1]) end
  end
  local best, bc
  for id, t in pairs(slots) do
    local c = 0
    for _ in pairs(t) do c = c + 1 end
    if not bc or c > bc or (c == bc and id < best) then best, bc = id, c end
  end
  ctx.setID = best
end

local function SetBonus(ctx, n)
  local b = 0
  if n >= 2 then b = b + ctx.set.two end
  if n >= 4 then b = b + ctx.set.four end
  return b
end

local function WeaponAP(mh, oh)
  if oh and oh > 0 then return ((mh or 0) + oh / 2) * 2 / 3 * WEAPON_AP end
  return (mh or 0) * WEAPON_AP
end

function Value(ctx, tot)
  local w, tgt = ctx.w, ctx.tgt
  local v = w.primary * tot.prim
  if ctx.wdps and (tot.mh or tot.oh) then v = v + w.primary * WeaponAP(tot.mh, tot.oh) end
  for _, s in ipairs(ST) do
    local r = tot[s]
    if r and r > 0 then
      local e = EffRating(s, r)
      v = v + w[s] * e
      local t = tgt and tgt[s]
      if t then
        -- only character-sheet rating counts toward a target, and only up to it
        local sheet = min(r - (tot[FXK[s]] or 0), t.at)
        v = v + (t.w - w[s]) * EffRating(s, sheet)
      end
    end
  end
  return v
end

-- Sim or guide rating of a trinket for this spec + content (nil when there is none).
function Rated(ctx, it)
  if not it or it.info.equipLoc ~= "INVTYPE_TRINKET" or not ns.Trinkets then return nil end
  local il = it.ilvl or 0
  if it.scale then il = il + math.log(it.scale) / math.log(ILVL_GROWTH) end
  local key = it.link .. "@" .. floor(il * 10 + 0.5)
  local r = ctx.rated[key]
  if r == nil then
    r = ns.Trinkets:Rate(it.info.itemID, it.info.name, il, ctx.specID, ctx.profile) or false
    ctx.rated[key] = r
  end
  return r or nil, il
end

-- Per-item contribution (base stats + estimated special effect), cached per context.
local function NoFx(it)
  local c = {}
  for k, v in pairs(it) do c[k] = v end
  c.cb, c.nofx = nil, true
  return c
end

local function Contrib(ctx, it)
  local scale = it.scale
  local cache0 = (not scale) and it.cb and it.cb[ctx]
  if cache0 then return cache0 end
  local s = StOf(it, ctx.primKey)
  local c = { prim = s.prim, crit = s.crit, haste = s.haste, mastery = s.mastery, vers = s.vers, extra = 0, dps = s.dps or 0,
    fcrit = 0, fhaste = 0, fmastery = 0, fvers = 0 }
  if ctx.gem and (it.info.sockets or 0) > 0 then -- upgrades don't raise a gem, so no scaling
    for k, v in pairs(ctx.gem.stats) do c[k] = c[k] + v * it.info.sockets end
  end
  -- simmed specs: a trinket is worth what the sims say. Its stats still count (targets, totals), so only the
  -- difference is added. One without a sim stands in as an average trinket.
  local r, il = nil, nil
  if ctx.simmed and it.info.equipLoc == "INVTYPE_TRINKET" then
    r, il = Rated(ctx, it)
    local w = ctx.w
    local own = w.primary * c.prim
    for _, k in ipairs(ST) do own = own + w[k] * c[k] end
    local pct = r and r.pct or ns.Trinkets:Average(il, ctx.specID, ctx.profile) or 0
    c.extra = pct - (ctx.vb > 0 and own / ctx.vb * 100 * DAMP or 0)
  elseif it.info.fx and not it.nofx then
    local fx = FxOf(it, ctx)
    if fx then
      local f = scale or 1
      c.prim = c.prim + fx.s.prim * f
      c.crit = c.crit + fx.s.crit * f
      c.haste = c.haste + fx.s.haste * f
      c.mastery = c.mastery + fx.s.mastery * f
      c.vers = c.vers + fx.s.vers * f
      c.extra = fx.extra * f
      c.fcrit, c.fhaste, c.fmastery, c.fvers = fx.s.crit * f, fx.s.haste * f, fx.s.mastery * f, fx.s.vers * f
    end
  end
  if not scale then
    it.cb = it.cb or {}
    it.cb[ctx] = c
  end
  return c
end

local function IsTierPiece(ctx, it, pos)
  return ctx.setID and IS_TIER[pos] and it.info.setID == ctx.setID and (it.ilvl or 0) >= TIER_MIN_ILVL
end

-- Adds (sign 1) or removes (-1) what an item brings besides its plain stats: weapon DPS by hand, proc stats.
local function AddSide(ctx, t, c, pos, sign)
  if ctx.wdps then
    if pos == 16 then t.mh = t.mh + sign * c.dps elseif pos == 17 then t.oh = t.oh + sign * c.dps end
  end
  if ctx.tgt then
    t.fcrit, t.fhaste = t.fcrit + sign * c.fcrit, t.fhaste + sign * c.fhaste
    t.fmastery, t.fvers = t.fmastery + sign * c.fmastery, t.fvers + sign * c.fvers
  end
end

-- Totals + tier-piece count of a loadout (pos -> item).
local function Eval(ctx, L)
  local n = ctx.naked
  local t = { prim = n.prim, crit = n.crit, haste = n.haste, mastery = n.mastery, vers = n.vers, extra = 0,
    mh = 0, oh = 0, fcrit = 0, fhaste = 0, fmastery = 0, fvers = 0 }
  local tier = 0
  for pos, it in pairs(L) do
    local c = Contrib(ctx, it)
    t.prim = t.prim + c.prim
    t.crit = t.crit + c.crit
    t.haste = t.haste + c.haste
    t.mastery = t.mastery + c.mastery
    t.vers = t.vers + c.vers
    t.extra = t.extra + c.extra
    AddSide(ctx, t, c, pos, 1)
    if IsTierPiece(ctx, it, pos) then tier = tier + 1 end
  end
  return t, tier
end

local ALLPOS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17 }

-- Eval of L2 reached from L (whose totals are tot/tier) by adding and removing only the items that differ.
local function EvalFrom(ctx, L, tot, tier, L2)
  local t = { prim = tot.prim, crit = tot.crit, haste = tot.haste, mastery = tot.mastery, vers = tot.vers, extra = tot.extra,
    mh = tot.mh, oh = tot.oh, fcrit = tot.fcrit, fhaste = tot.fhaste, fmastery = tot.fmastery, fvers = tot.fvers }
  local tr = tier
  for _, p in ipairs(ALLPOS) do
    local a, b = L[p], L2[p]
    if a ~= b then
      if a then
        local c = Contrib(ctx, a)
        t.prim, t.crit, t.haste = t.prim - c.prim, t.crit - c.crit, t.haste - c.haste
        t.mastery, t.vers, t.extra = t.mastery - c.mastery, t.vers - c.vers, t.extra - c.extra
        AddSide(ctx, t, c, p, -1)
        if IsTierPiece(ctx, a, p) then tr = tr - 1 end
      end
      if b then
        local c = Contrib(ctx, b)
        t.prim, t.crit, t.haste = t.prim + c.prim, t.crit + c.crit, t.haste + c.haste
        t.mastery, t.vers, t.extra = t.mastery + c.mastery, t.vers + c.vers, t.extra + c.extra
        AddSide(ctx, t, c, p, 1)
        if IsTierPiece(ctx, b, p) then tr = tr + 1 end
      end
    end
  end
  return t, tr
end

local function Pct(ctx, totNew, tierNew, totOld, tierOld)
  local vo = Value(ctx, totOld)
  if vo <= 0 then return 0 end
  local vn = Value(ctx, totNew)
  return (vn - vo) / vo * 100 * DAMP + (SetBonus(ctx, tierNew) - SetBonus(ctx, tierOld))
    + ((totNew.extra or 0) - (totOld.extra or 0))
end

-- Slots an item may take when searching (ignores where it is worn now).
local function IsPvP(info)
  if info.pvp then return true end
  local n = tostring(info.name or "")
  return n:find("Gladiator's", 1, true) or n:find("Combatant's", 1, true) or n:find("Aspirant's", 1, true)
end
-- PvP trinkets without a sim are never suggested for raid or dungeons (a worn one can still be replaced).
local function PvPTrinket(it, ctx) return not (ctx and Rated(ctx, it)) and it.info.equipLoc == "INVTYPE_TRINKET" and not it.pos0 and IsPvP(it.info) and true or false end

local function SearchPositions(it, ctx)
  local loc = it.info.equipLoc
  local base = LOC_POS[loc]
  if not base then return {} end
  if ctx.kind and (base[1] == 16 or base[1] == 17) and not KIND_OK[ctx.kind][loc] then return {} end
  if loc == "INVTYPE_WEAPON" then
    if ctx.kind == "shield" then return { 16 } end
    if ctx.dual then return { 16, 17 } end
    return { 16 }
  end
  if loc == "INVTYPE_2HWEAPON" and ctx.tg then return { 16, 17 } end
  return base
end

local function Positions(it, ctx)
  if it.pos0 then return { it.pos0 } end
  return SearchPositions(it, ctx)
end

local function Copy(L)
  local c = {}
  for k, v in pairs(L) do c[k] = v end
  return c
end

-- A worn item whose effect can't be valued keeps its slot, unless it's clearly outclassed: it has the wrong
-- main stat for the spec, or something in `items` for that slot is 13+ item levels higher (not trinkets:
-- their effects can be worth more than the levels). Sets e.open for this context.
local OUTCLASS_ILVL = 13
local PRIMS = { "str", "agi", "int" }
local function MarkLocks(ctx, eq, items)
  for pos, e in pairs(eq) do
    if e.info.check then
      local st, other = e.info.stats or {}, false
      for _, k in ipairs(PRIMS) do if k ~= ctx.primKey and (st[k] or 0) > 0 then other = true end end
      e.open = other and (st[ctx.primKey] or 0) == 0 or (ctx.ratesTrinkets and e.info.equipLoc == "INVTYPE_TRINKET") or false -- PickTrinkets decides
      if not e.open and e.info.equipLoc ~= "INVTYPE_TRINKET" then
        for _, it in ipairs(items or {}) do
          if it ~= e and not it.info.pending and (it.ilvl or 0) >= (e.ilvl or 0) + OUTCLASS_ILVL then
            for _, p in ipairs(SearchPositions(it, ctx)) do if p == pos then e.open = true end end
          end
        end
      end
    end
  end
end
local function Locks(e) return e and e.pos0 and e.info.check and not e.open and true or false end

-- Place `it` at `pos`. Returns the new loadout, or nil if it would displace a locked special-effect item.
local function Apply(L, it, pos, ctx)
  local L2 = {}
  for p, x in pairs(L) do
    if x ~= it then L2[p] = x end
  end
  local displaced = L[pos]
  if displaced ~= it and Locks(displaced) then return nil, true end
  L2[pos] = it
  if pos == 16 and TWO_HAND[it.info.equipLoc] then
    local oh = L2[17]
    if oh and not (ctx.tg and oh.info.equipLoc == "INVTYPE_2HWEAPON" and it.info.equipLoc == "INVTYPE_2HWEAPON") then
      if Locks(oh) then return nil, true end
      L2[17] = nil
    end
  end
  return L2
end

local function Valid(L, ctx)
  local mh, oh = L[16], L[17]
  if oh and not mh then return false end
  if mh and OFFHAND_ONLY[mh.info.equipLoc] then return false end
  if oh then
    local lm, lo = mh.info.equipLoc, oh.info.equipLoc
    if TWO_HAND[lm] and not (ctx.tg and lm == "INVTYPE_2HWEAPON" and lo == "INVTYPE_2HWEAPON") then return false end
    if lo == "INVTYPE_WEAPON" or lo == "INVTYPE_2HWEAPON" then
      if not ctx.dual then return false end
    elseif not OFFHAND_ONLY[lo] then
      return false
    end
  end
  local seen
  for _, it in pairs(L) do
    local u = it.info.unique
    if u then
      seen = seen or {}
      seen[u] = (seen[u] or 0) + 1
      if seen[u] > (it.info.uniqueMax or 1) then return false end
    end
  end
  return true
end

-- Does the whole set have the weapons the spec needs (see WEAPON_KIND)?
local function Fits(L, ctx)
  if not ctx.kind then return true end
  local mh, oh = L[16] and L[16].info.equipLoc, L[17] and L[17].info.equipLoc
  if ctx.kind == "two" then return mh == "INVTYPE_2HWEAPON" end
  if ctx.kind == "shield" then return KIND_OK.dual[mh or ""] and oh == "INVTYPE_SHIELD" or false end
  return KIND_OK.dual[mh or ""] and KIND_OK.dual[oh or ""] or false
end

-- Best placement of one item into an otherwise unchanged loadout. Returns pct, pos, blocked.
local function BestPlacement(ctx, L0, tot0, tier0, it)
  local best, bestPos, blocked
  for _, pos in ipairs(Positions(it, ctx)) do
    if L0[pos] ~= it then
      local L2, locked = Apply(L0, it, pos, ctx)
      if L2 and Valid(L2, ctx) then
        local t2, tr2 = Eval(ctx, L2)
        local p = Pct(ctx, t2, tr2, tot0, tier0)
        if not best or p > best then best, bestPos = p, pos end
      elseif locked then
        blocked = true
      end
    end
  end
  return best, bestPos, blocked
end

---------------------------------------------------------------------------
-- Public: readiness, item delta, upgrade delta
---------------------------------------------------------------------------
function Sim:Ready()
  if not (C_Item and C_Item.GetItemStats and C_Item.GetItemInfoInstant) then return false end
  if not CurrentSpecID() then return false end
  return true
end

local function WornLowest(L0, it, ctx)
  local low, pos
  for _, p in ipairs(Positions(it, ctx)) do
    local e = L0[p]
    local lv = e and e.ilvl or 0
    if not low or lv < low then low, pos = lv, p end
  end
  return pos, low
end

function Sim:ItemDelta(link, profile, specID)
  if type(link) ~= "string" or not self:Ready() then return nil end
  profile = Profile2(profile or self:Profile())
  local sid = specID or CurrentSpecID()
  local info = ItemInfo(link)
  if not info or not info.gear or not Usable(info) then return nil end
  local ctx = GetCtx(sid, profile)
  if not ctx then return nil end
  local eq = Equipped()
  local it = NewItem(link, nil, nil, nil, 1)
  if not it then return nil end
  local positions = Positions(it, ctx)
  for _, pos in ipairs(positions) do
    if eq[pos] and eq[pos].link == link then return nil end -- already wearing it
  end
  ResolveSet(ctx, eq, { it })
  MarkLocks(ctx, eq, { it })
  local tot0, tier0 = Eval(ctx, eq)
  local pct, pos, blocked = BestPlacement(ctx, eq, tot0, tier0, it)
  if info.check then
    -- effect cannot be valued: still an upgrade if its base stats alone beat what it would replace
    if pct and pct > EPS_PCT then
      return pct, SLOT_NAME[pos], false, { reasons = {}, baseOnly = true, reason = info.fxReason }
    end
    local p = WornLowest(eq, it, ctx)
    return nil, SLOT_NAME[p or positions[1]], true, { reason = info.fxReason }
  end
  if not pct then
    if blocked then
      local p = WornLowest(eq, it, ctx)
      local worn
      for _, q in ipairs(positions) do if Locks(eq[q]) then worn = eq[q].info.name end end
      return nil, SLOT_NAME[p or positions[1]], true, { reasons = {}, worn = worn or "off hand" }
    end
    return nil
  end
  -- items involved in the comparison: the new one and whatever it displaces
  local involved = { it }
  local L2 = Apply(eq, it, pos, ctx)
  for _, x in pairs(eq) do
    if not L2 or L2[x.pos0] ~= x then involved[#involved + 1] = x end
  end
  local reasons, any = FxReasons(ctx, involved)
  return pct, SLOT_NAME[pos], false, any and { reasons = reasons } or nil
end

-- The usual gem and the best plain ring enchant for a spec (see Enchants.lua).
function Sim:GemAndRing(specID, profile)
  local ctx = GetCtx(specID, profile)
  return ctx and ctx.gem, ctx and ctx.ring
end

-- % gain from adding plain stats ({ haste = 20 }) to what you wear.
function Sim:StatsPct(stats, specID, profile)
  local ctx = GetCtx(specID, profile)
  if not ctx then return 0 end
  local a, tier = Eval(ctx, Equipped())
  local b = {}
  for k, v in pairs(a) do b[k] = v + (stats[k] or 0) end
  return Pct(ctx, b, tier, a, tier)
end

-- % gain from one more average item level, to turn a % into item levels.
function Sim:IlvlPct(specID, profile)
  local ctx = GetCtx(specID, profile)
  if not ctx then return 0 end
  local eq, up = Equipped(), {}
  for pos, it in pairs(eq) do up[pos] = it.info.equipLoc == "INVTYPE_TRINKET" and it or Scaled(it, ILVL_GROWTH) end
  local a, ta = Eval(ctx, eq)
  local b, tb = Eval(ctx, up)
  return Pct(ctx, b, tb, a, ta)
end

function Sim:UpgradeDelta(invSlot, fromIlvl, toIlvl, profile)
  if not self:Ready() then return 0 end
  local sid, planProf = self:PlanBuild()
  profile = Profile2(profile or planProf)
  local ctx = GetCtx(sid, profile)
  local eq = Equipped()
  local it = eq[invSlot]
  if not ctx or not it or (it.info.check and not Rated(ctx, it)) then return 0 end
  fromIlvl = tonumber(fromIlvl) or it.ilvl
  toIlvl = tonumber(toIlvl)
  if not toIlvl or toIlvl == fromIlvl then return 0 end
  ResolveSet(ctx, eq)
  local tot0, tier0 = Eval(ctx, eq)
  local up = Scaled(it, ILVL_GROWTH ^ (toIlvl - fromIlvl))
  local L2 = Copy(eq)
  L2[invSlot] = up
  local t2, tr2 = Eval(ctx, L2)
  return Pct(ctx, t2, tr2, tot0, tier0)
end

---------------------------------------------------------------------------
-- Best gear: exhaustive-ish search over everything you own (worn + carried)
---------------------------------------------------------------------------
local CAND_PER_SLOT = 10
local EPS_CLIMB = 1e-7
local PAIR_TOP = 30

-- weighted linear score of one item (used only to order and cap candidates and to seed the search)
-- push = true counts every target stat at its before-target weight
local function Lin(ctx, it, push)
  local c = Contrib(ctx, it)
  local w = ctx.w
  local v = w.primary * c.prim + w.crit * c.crit + w.haste * c.haste + w.mastery * c.mastery + w.vers * c.vers
  if ctx.wdps then v = v + w.primary * c.dps * WEAPON_AP end
  if push and ctx.tgt then
    for s, t in pairs(ctx.tgt) do v = v + (t.w - w[s]) * (c[s] - c[FXK[s]]) end
  end
  if c.extra ~= 0 then v = v + c.extra / (100 * DAMP) * (ctx.v0 or 0) end
  return v
end

local function SlotLocked(eq, pos)
  if Sim.trinketRule ~= false and (pos == 13 or pos == 14) then return true end -- picked by PickTrinkets
  return Locks(eq[pos])
end

-- Every item you could wear (worn items are ordinary pool members: they may move or be put back).
local uidCounter = 0
local function BuildPool(ctx, eq, bags)
  local pool, seen = {}, {}
  local function add(it)
    if it and not seen[it] then
      seen[it] = true
      uidCounter = uidCounter + 1
      it.uid = uidCounter
      it.skey = tostring(it.link)
      pool[#pool + 1] = it
    end
  end
  ctx.trinkets = {}
  for _, p in ipairs(POS_ORDER) do
    local e = eq[p]
    if e and not Locks(e) and not (Sim.trinketRule ~= false and (p == 13 or p == 14)) then add(e) end
  end
  for _, it in ipairs(bags.all) do
    if not it.info.pending and not PvPTrinket(it, ctx) then
      if Sim.trinketRule ~= false and it.info.equipLoc == "INVTYPE_TRINKET" then ctx.trinkets[#ctx.trinkets + 1] = it else add(it) end
    end
  end
  -- a start-independent estimate of your total weighted stats, to turn "% of output" effects into stat units
  ctx.v0 = nil
  local L, used = {}, {}
  for _, pos in ipairs(ALLPOS) do
    local best, bs
    for _, it in ipairs(pool) do
      if not used[it] then
        for _, p in ipairs(SearchPositions(it, ctx)) do
          if p == pos then
            local v = Lin(ctx, it)
            if not bs or v > bs or (v == bs and it.skey < best.skey) then best, bs = it, v end
            break
          end
        end
      end
    end
    if best then L[pos] = best; used[best] = true end
  end
  local v0 = Value(ctx, (Eval(ctx, L)))
  if not v0 or v0 <= 0 then v0 = Value(ctx, ctx.base) end
  ctx.v0 = v0
  return pool
end

local function BuildCands(ctx, eq, pool)
  local posCands, pushCands = {}, ctx.tgt and {} or nil
  local lin, push = {}, {}
  for _, it in ipairs(pool) do
    lin[it] = Lin(ctx, it)
    if ctx.tgt then push[it] = Lin(ctx, it, true) end
  end
  local function cmpPush(a, b)
    if push[a] ~= push[b] then return push[a] > push[b] end
    return a.skey < b.skey
  end
  local function cmp(a, b)
    local la, lb = lin[a], lin[b]
    if la ~= lb then return la > lb end
    return a.skey < b.skey
  end
  for _, pos in ipairs(ALLPOS) do
    local list = {}
    for _, it in ipairs(pool) do
      for _, p in ipairs(SearchPositions(it, ctx)) do
        if p == pos then list[#list + 1] = it; break end
      end
    end
    table.sort(list, cmp)
    local keep, kept = {}, {}
    for i = 1, min(CAND_PER_SLOT, #list) do keep[#keep + 1] = list[i]; kept[list[i]] = true end
    if IS_TIER[pos] and ctx.setID then
      local n = 0
      for _, it in ipairs(list) do
        if not kept[it] and IsTierPiece(ctx, it, pos) and n < 2 then keep[#keep + 1] = it; kept[it] = true; n = n + 1 end
      end
    end
    if ctx.tgt then -- also keep the items that are best while a target isn't reached yet
      table.sort(list, cmpPush)
      local pk = {}
      for i = 1, min(CAND_PER_SLOT, #list) do
        pk[i] = list[i]
        if not kept[list[i]] then keep[#keep + 1] = list[i]; kept[list[i]] = true end
      end
      pushCands[pos] = pk
    end
    posCands[pos] = keep
  end
  return posCands, lin, pushCands
end

local function PosOK(it, pos, ctx)
  for _, p in ipairs(SearchPositions(it, ctx)) do
    if p == pos then return true end
  end
  return false
end

local function Signature(L)
  local t = {}
  for i, p in ipairs(ALLPOS) do t[i] = L[p] and L[p].uid or 0 end
  return table.concat(t, ",")
end

-- Hill climb: best single move or best pair of moves, repeated to convergence.
local function Climb(S, L)
  local ctx, pool, score = S.ctx, S.pool, S.score
  local tot, tier = Eval(ctx, L)
  local cur = score(tot, tier)
  for _ = 1, 60 do
    local inL = {}
    for _, it in pairs(L) do inL[it] = true end
    local moves = {}
    local bestS, bestL, bestT, bestTr = cur + EPS_CLIMB, nil, nil, nil
    for _, it in ipairs(pool) do
      if not inL[it] then
        for _, pos in ipairs(SearchPositions(it, ctx)) do
          local L2 = Apply(L, it, pos, ctx)
          if L2 then
            local t2, tr2 = EvalFrom(ctx, L, tot, tier, L2)
            local sc = score(t2, tr2)
            moves[#moves + 1] = { it = it, pos = pos, L = L2, s = sc, i = #moves + 1 }
            if sc > bestS and Valid(L2, ctx) then bestS, bestL, bestT, bestTr = sc, L2, t2, tr2 end
          end
        end
      end
    end
    table.sort(moves, function(a, b) if a.s ~= b.s then return a.s > b.s end return a.i < b.i end)
    local top = min(PAIR_TOP, #moves)
    for i = 1, top do
      local m1 = moves[i]
      for j = i + 1, top do
        local m2 = moves[j]
        if m2.pos ~= m1.pos and m2.it ~= m1.it then
          local L3 = Apply(m1.L, m2.it, m2.pos, ctx)
          if L3 and Valid(L3, ctx) then
            local t3, tr3 = EvalFrom(ctx, L, tot, tier, L3)
            local sc = score(t3, tr3)
            if sc > bestS then bestS, bestL, bestT, bestTr = sc, L3, t3, tr3 end
          end
        end
      end
    end
    if not bestL then break end
    L, tot, tier, cur = bestL, bestT, bestTr, bestS
  end
  return L, cur
end

-- Exhaustive: every pair of candidates for two interchangeable slots (rings, trinkets).
local function PairPass(S, L, posA, posB)
  local ctx, eq, score = S.ctx, S.eq, S.score
  if SlotLocked(eq, posA) or SlotLocked(eq, posB) then return L end
  local list, seen = {}, {}
  for _, pos in ipairs({ posA, posB }) do
    for _, it in ipairs(S.posCands[pos] or {}) do
      if not seen[it] then seen[it] = true; list[#list + 1] = it end
    end
  end
  local bestL, bestS = L, score(Eval(ctx, L))
  for i = 1, #list do
    for j = i + 1, #list do
      local a, b = list[i], list[j]
      local L3
      if PosOK(a, posA, ctx) and PosOK(b, posB, ctx) then
        L3 = Copy(L); L3[posA], L3[posB] = a, b
      elseif PosOK(b, posA, ctx) and PosOK(a, posB, ctx) then
        L3 = Copy(L); L3[posA], L3[posB] = b, a
      end
      if L3 then
        -- the two chosen items may currently sit elsewhere in the pair; they are overwritten above
        local t3, tr3 = Eval(ctx, L3)
        local sc = score(t3, tr3)
        if sc > bestS + EPS_CLIMB and Valid(L3, ctx) then bestL, bestS = L3, sc end
      end
    end
  end
  return bestL
end

-- Weapons as one unit: every main hand with every off hand (or none).
local function WeaponPass(S, L)
  local ctx, eq, score = S.ctx, S.eq, S.score
  if SlotLocked(eq, 16) or SlotLocked(eq, 17) then return L end
  local bestL, bestS = L, score(Eval(ctx, L))
  local ohs = { false }
  for _, it in ipairs(S.posCands[17] or {}) do ohs[#ohs + 1] = it end
  for _, mh in ipairs(S.posCands[16] or {}) do
    for _, oh in ipairs(ohs) do
      if oh ~= mh then
        local L3 = Copy(L)
        L3[16] = mh
        L3[17] = oh or nil
        local t3, tr3 = Eval(ctx, L3)
        local sc = score(t3, tr3)
        if sc > bestS + EPS_CLIMB and Valid(L3, ctx) then bestL, bestS = L3, sc end
      end
    end
  end
  return bestL
end

local function Search(S, L)
  local best = L
  for _ = 1, 10 do
    best = Climb(S, best)
    local before = S.score(Eval(S.ctx, best))
    local L2 = PairPass(S, best, 11, 12)
    L2 = PairPass(S, L2, 13, 14)
    L2 = WeaponPass(S, L2)
    if S.score(Eval(S.ctx, L2)) <= before + EPS_CLIMB then break end
    best = L2
  end
  return best
end

-- seeds that do not depend on what you currently wear
local function Starts(S)
  local ctx, eq, posCands, lin = S.ctx, S.eq, S.posCands, S.lin
  local function greedy(tierPick)
    local L = {}
    for _, pos in ipairs(POS_ORDER) do
      if SlotLocked(eq, pos) then
        L[pos] = eq[pos]
      else
        local pickList = posCands[pos] or {}
        if tierPick and tierPick[pos] ~= nil then pickList = tierPick[pos] end
        for _, it in ipairs(pickList) do
          local used = false
          for _, x in pairs(L) do if x == it then used = true; break end end
          if not used then
            local L2 = Copy(L); L2[pos] = it
            if Valid(L2, ctx) then L = L2; break end
          end
        end
      end
    end
    return L
  end
  local starts = { greedy(nil) }
  if S.pushCands then starts[#starts + 1] = greedy(S.pushCands) end
  if ctx.setID then
    local withTier = {}
    for _, pos in ipairs(TIER_SLOTS) do
      if not SlotLocked(eq, pos) then
        local bt, bn
        for _, it in ipairs(posCands[pos] or {}) do
          if IsTierPiece(ctx, it, pos) then bt = bt or it elseif not bn then bn = it end
        end
        if bt then withTier[#withTier + 1] = { pos = pos, tier = bt, non = bn, pen = bn and (lin[bn] - lin[bt]) or 0 } end
      end
    end
    table.sort(withTier, function(a, b) if a.pen ~= b.pen then return a.pen < b.pen end return a.pos < b.pos end)
    for k = 0, #withTier do
      local pick = {}
      for i, w in ipairs(withTier) do
        if i <= k then pick[w.pos] = { w.tier } elseif w.non then pick[w.pos] = { w.non } end
      end
      starts[#starts + 1] = greedy(pick)
    end
  end
  return starts
end

-- Trinkets are chosen after everything else, by the best source for the spec:
--   sims (Bloodmallet): 1% or more better wins, closer is a tie and the worn one stays;
--   guide ranking: a higher tier at the same item level or above wins;
--   neither: a rough guess from the tooltip. It only wins by 1%+ with the new effect counted as nothing.
-- When only one of the two is rated, a rated one 13+ item levels higher wins; the rest is listed for the player.
-- Empty slots, worn PvP trinkets and better copies of the same trinket are always filled or replaced.
local TRINKET_TIE = 1.0
Sim.TRINKET_TIE = TRINKET_TIE

-- "swap" | "tie" | "rough" | "mixed" | "lower" | "worse", and the gain in % when there is one
local function TrinketVerdict(ctx, new, old, gain, plainGain)
  local rn, ro = Rated(ctx, new), old and Rated(ctx, old)
  local up = (new.ilvl or 0) - (old and old.ilvl or 0)
  if not old then return "swap", rn and rn.pct or gain end
  if new.info.itemID and new.info.itemID == old.info.itemID then return up > 0 and "swap" or "worse", gain end
  if rn and ro and rn.pct then
    local d = rn.pct - ro.pct
    if d >= TRINKET_TIE then return "swap", d end
    return d > 0 and "tie" or "worse", d
  end
  if IsPvP(old.info) and not (ro and not rn) then return (rn or gain > 0) and "swap" or "worse", gain end
  if rn and ro then
    if rn.rank > ro.rank and up >= 0 then return "swap", gain end
    if rn.rank == ro.rank then return up >= OUTCLASS_ILVL and "swap" or up > 0 and "tie" or "worse", gain end
    return rn.rank > ro.rank and "lower" or "worse", gain
  end
  if rn or ro then
    if rn and up >= OUTCLASS_ILVL then return "swap", gain end
    return (rn or up > 0) and "mixed" or "worse", gain
  end
  if gain <= 0 then return "worse", gain end
  if up >= OUTCLASS_ILVL then return "swap", gain end
  if gain < TRINKET_TIE then return "tie", gain end
  if new.info.fx and plainGain < TRINKET_TIE then return "rough", gain end
  return "swap", gain
end

-- which of two possible trinket moves comes first: rated ones, the bigger step up in tier, the bigger gain
local function Ahead(a, b)
  if a.rated ~= b.rated then return a.rated > b.rated end
  if a.step ~= b.step then return a.step > b.step end
  if math.abs(a.gain - b.gain) > 1e-9 then return a.gain > b.gain end
  return tostring(a.it.link) < tostring(b.it.link)
end

local function PickTrinkets(S, L)
  local ctx, eq, score = S.ctx, S.eq, S.score
  S.held = {}
  if Sim.trinketRule == false then return L end -- tests of the search itself switch the rule off
  local cands = S.trinkets
  for _ = 1, 6 do
    local best
    S.held = {}
    for _, pos in ipairs({ 13, 14 }) do
      local old = L[pos]
      if not Locks(old) then
        for _, it in ipairs(cands) do
          -- an effect nobody can value is only worth mentioning next to a rated trinket
          local blind = it.info.check and not Rated(ctx, it) and not (old and Rated(ctx, old))
          if it ~= L[13] and it ~= L[14] and not blind then
            local Ln, Lp = Copy(L), Copy(L)
            Ln[pos], Lp[pos] = it, NoFx(it)
            if Valid(Ln, ctx) then
              local base = score(Eval(ctx, L))
              local v, gain = TrinketVerdict(ctx, it, old, score(Eval(ctx, Ln)) - base, score(Eval(ctx, Lp)) - base)
              local m = { pos = pos, it = it, gain = gain, verdict = v, L = Ln, rated = Rated(ctx, it) and 1 or 0, step = 0 }
              local rn, ro = Rated(ctx, it), old and Rated(ctx, old)
              if rn and rn.rank then m.step = rn.rank - (ro and ro.rank or 0) end
              if v == "swap" then
                if not best or Ahead(m, best) then best = m end
              elseif v ~= "worse" and (not S.held[pos] or Ahead(m, S.held[pos])) then
                S.held[pos] = m
              end
            end
          end
        end
      end
    end
    if not best then break end
    L = best.L
  end
  -- one trinket is listed for one slot only
  local a, b = S.held[13], S.held[14]
  if a and b and a.it == b.it then S.held[a.gain >= b.gain and 14 or 13] = nil end
  for _, pos in ipairs({ 13, 14 }) do if L[pos] ~= eq[pos] then S.held[pos] = nil end end
  -- keep a worn trinket in the slot it is in
  if L[13] and L[14] and (L[13] == eq[14] or L[14] == eq[13]) then L = Copy(L); L[13], L[14] = L[14], L[13] end
  return L
end

-- Full optimisation. Returns { L, score, ctx, eq, pool, posCands, tot0, tier0, ... }
local function Optimize(ctx, eq, bags)
  ResolveSet(ctx, eq, bags.all)
  MarkLocks(ctx, eq, bags.all)
  local pool = BuildPool(ctx, eq, bags)
  local posCands, lin, pushCands = BuildCands(ctx, eq, pool)
  local tot0, tier0 = Eval(ctx, eq)
  local vo = Value(ctx, tot0)
  if vo <= 0 then vo = 1 end
  local k = 100 * DAMP / vo
  local function score(t, tr) return Value(ctx, t) * k + SetBonus(ctx, tr) + (t.extra or 0) end
  local S = { ctx = ctx, eq = eq, pool = pool, posCands = posCands, lin = lin, pushCands = pushCands, score = score, trinkets = ctx.trinkets, tot0 = tot0, tier0 = tier0,
    score0 = score(tot0, tier0) }

  local starts = { Copy(eq) }
  for _, L in ipairs(Starts(S)) do starts[#starts + 1] = L end
  local seen, results = {}, {}
  for _, L0 in ipairs(starts) do
    local sig = Signature(L0)
    if not seen[sig] then
      seen[sig] = true
      local L = Search(S, L0)
      if Valid(L, ctx) and Fits(L, ctx) then
        local sc = score(Eval(ctx, L))
        local diff = 0
        for _, p in ipairs(ALLPOS) do if L[p] ~= eq[p] then diff = diff + 1 end end
        results[#results + 1] = { L = L, s = sc, diff = diff, sig = Signature(L) }
      end
    end
  end
  table.sort(results, function(a, b)
    if math.abs(a.s - b.s) > 1e-9 then return a.s > b.s end
    if a.diff ~= b.diff then return a.diff < b.diff end
    return a.sig < b.sig
  end)
  local L = results[1] and results[1].L or Copy(eq)

  -- exact ties go to what you already wear (no pointless swaps between identical items)
  for _, pos in ipairs(ALLPOS) do
    local o = eq[pos]
    if o and L[pos] ~= o and not SlotLocked(eq, pos) then
      local inL = false
      for _, x in pairs(L) do if x == o then inL = true; break end end
      if not inL then
        local Lr = Copy(L); Lr[pos] = o
        if Valid(Lr, ctx) and Fits(Lr, ctx) and score(Eval(ctx, Lr)) >= score(Eval(ctx, L)) - 1e-9 then L = Lr end
      end
    end
  end

  -- rings / trinkets / weapon hands are interchangeable: keep each item where it already is so every
  -- swap is "bag item -> slot" and Equip all can apply the whole set in one pass
  for _, pr in ipairs({ { 11, 12 }, { 13, 14 }, { 16, 17 } }) do
    local a, b = L[pr[1]], L[pr[2]]
    if a and b and a ~= b then
      local now = (a == eq[pr[1]] and 1 or 0) + (b == eq[pr[2]] and 1 or 0)
      local alt = (b == eq[pr[1]] and 1 or 0) + (a == eq[pr[2]] and 1 or 0)
      if alt > now and PosOK(b, pr[1], ctx) and PosOK(a, pr[2], ctx) then
        local Ls = Copy(L); Ls[pr[1]], Ls[pr[2]] = b, a
        if Valid(Ls, ctx) then L = Ls end
      end
    end
  end

  L = PickTrinkets(S, L)
  S.L = L
  S.total = score(Eval(ctx, L)) - S.score0
  return S
end

---------------------------------------------------------------------------
-- Explanations
---------------------------------------------------------------------------
local STAT_ORDER = { "prim", "crit", "haste", "mastery", "vers", "dps" }

local function StatDiffs(ctx, a, b)
  local sa = a and StOf(a, ctx.primKey) or { prim = 0, crit = 0, haste = 0, mastery = 0, vers = 0 }
  local sb = b and StOf(b, ctx.primKey) or { prim = 0, crit = 0, haste = 0, mastery = 0, vers = 0 }
  local out = {}
  for _, k in ipairs(STAT_ORDER) do
    local x = (sa[k] or 0) - (sb[k] or 0)
    local d = (x >= 0) and floor(x + 0.5) or -floor(-x + 0.5)
    if d ~= 0 and (k ~= "dps" or ctx.wdps) then
      out[#out + 1] = { label = (k == "prim") and ctx.primKey or (k == "dps") and "weapon dps" or k, d = d, k = k }
    end
  end
  return out
end

local function DiffText(ctx, a, b, maxN)
  local d = StatDiffs(ctx, a, b)
  -- primary first, then the secondaries by size
  table.sort(d, function(x, y)
    if (x.k == "prim") ~= (y.k == "prim") then return x.k == "prim" end
    if math.abs(x.d) ~= math.abs(y.d) then return math.abs(x.d) > math.abs(y.d) end
    return x.k < y.k
  end)
  local parts = {}
  for i = 1, min(maxN or 4, #d) do parts[i] = fmt("%+d %s", d[i].d, d[i].label) end
  return table.concat(parts, ", ")
end

local function BonusLevel(n) return n >= 4 and 4 or (n >= 2 and 2 or 0) end

local function TierPhrase(tier0, tierF)
  local l0, lf = BonusLevel(tier0), BonusLevel(tierF)
  if lf > l0 then return fmt("gains %d-piece", lf) end
  if lf < l0 then return fmt("loses %d-piece", l0) end
  if lf > 0 then return fmt("keeps %d-piece", lf) end
  return nil
end

-- % of output the special effect of `it` is worth inside loadout L (nil when it has no estimated effect)
local function EffectWorth(ctx, L, it)
  if not it or not it.info.fx then return nil end
  local Lw = Copy(L)
  local stripped = NoFx(it)
  local found = false
  for p, x in pairs(L) do
    if x == it then Lw[p] = stripped; found = true end
  end
  if not found then return nil end
  local t1, tr1 = Eval(ctx, L)
  local t2, tr2 = Eval(ctx, Lw)
  return Pct(ctx, t1, tr1, t2, tr2)
end

local function WhyText(ctx, newIt, oldIt, tier0, tierF, L)
  local parts = {}
  local d = DiffText(ctx, newIt, oldIt, ctx.wdps and 5 or 4)
  if d ~= "" then parts[#parts + 1] = d end
  local ds = (newIt and newIt.info.sockets or 0) - (oldIt and oldIt.info.sockets or 0)
  if ds ~= 0 then parts[#parts + 1] = fmt("%+d socket%s", ds, math.abs(ds) == 1 and "" or "s") end
  if newIt and newIt.info.check then
    parts[#parts + 1] = "upgrade even before its effect"
  elseif newIt and newIt.info.fx then
    local w = EffectWorth(ctx, L, newIt)
    if w then parts[#parts + 1] = fmt("effect ~%+.1f%%", w) end
  end
  local touchesTier = false
  for _, it in ipairs({ newIt or false, oldIt or false }) do
    if it and it.info.setID and ctx.setID and it.info.setID == ctx.setID and (it.ilvl or 0) >= TIER_MIN_ILVL
      and LOC_POS[it.info.equipLoc] and IS_TIER[LOC_POS[it.info.equipLoc][1]] then touchesTier = true end
  end
  if touchesTier then
    local tp = TierPhrase(tier0, tierF)
    if tp then parts[#parts + 1] = tp end
  end
  local text = table.concat(parts, ", ")
  -- "stats, ...; keeps 4-piece" reads better with a semicolon before the tier note
  text = text:gsub(", (keeps %d%-piece)$", "; %1"):gsub(", (gains %d%-piece)$", "; %1"):gsub(", (loses %d%-piece)$", "; %1")
  return text
end

---------------------------------------------------------------------------
-- Best gear result
---------------------------------------------------------------------------
local function SwapEntry(pos, fin, orig)
  local e = { slot = pos, slotName = SLOT_NAME[pos] }
  if orig then e.from, e.fromIlvl, e.fromName = orig.link, orig.ilvl, orig.info.name end
  if fin then
    e.to, e.toIlvl, e.name, e.quality = fin.link, fin.ilvl, fin.info.name, fin.info.quality
    e.bag, e.bagSlot = fin.bag, fin.bagSlot
    e.itemID = fin.info.itemID
    if orig and ns.Enchants then e.redo = ns.Enchants:Redo(pos, orig.link, fin.link) end
  end
  return e
end

function Sim:BestGear(specID, profile, opts)
  local planSpec, planProf = self:PlanBuild()
  profile = Profile2(profile or (specID and self:Profile()) or planProf)
  specID = specID or planSpec
  local res = { swaps = {}, total = 0, specID = specID, profile = profile, ready = false }
  if not self:Ready() or not specID then return res end
  local key = tostring(specID) .. ":" .. profile
  local c = cache.best[key]
  if c and (not c.incomplete or (GetTime and GetTime() or 0) < (c.expires or 0)) then return c end
  local ctx = GetCtx(specID, profile)
  if not ctx then return res end

  local eq = Equipped()
  local bags = BagGear()
  local D = Optimize(ctx, eq, bags)
  local L = D.L
  local tot0, tier0 = D.tot0, D.tier0
  local function PctOf(Lx)
    local t, tr = Eval(ctx, Lx)
    return D.score(t, tr) - D.score0
  end
  local L0 = eq

  -- report: items now worn that were not worn there before, and items that were worn and left
  local swaps, byPos = {}, {}
  local weaponChanged = false
  local totFinal, tierFinal = Eval(ctx, L)
  for _, pos in ipairs(POS_ORDER) do
    local fin, orig = L[pos], eq[pos]
    if fin ~= orig then
      if fin then
        local e = SwapEntry(pos, fin, orig)
        e.check = false
        if fin.info.check and not Rated(ctx, fin) then e.baseOnly = true end
        if fin.pos0 then e.fromSlot = fin.pos0; e.bag, e.bagSlot = nil, nil end
        e.why = WhyText(ctx, fin, orig, tier0, tierFinal, L)
        swaps[#swaps + 1] = e
        byPos[pos] = e
        if pos == 16 or pos == 17 then weaponChanged = true end
      elseif orig and pos == 17 then
        local e = SwapEntry(pos, nil, orig)
        e.check, e.removed, e.pct = false, true, 0
        e.why = "two-hander replaces both hands"
        swaps[#swaps + 1] = e
        byPos[pos] = e
        weaponChanged = true
      end
    end
  end
  for _, e in ipairs(swaps) do
    if not e.removed then
      local isWeapon = e.slot == 16 or e.slot == 17
      if isWeapon and weaponChanged then
        if e.slot == 17 and byPos[16] then
          e.pct, e.withSlot = 0, 16
        else
          local Lr = Copy(L)
          Lr[16], Lr[17] = eq[16], eq[17]
          local t2, tr2 = Eval(ctx, Lr)
          e.pct = Valid(Lr, ctx) and Pct(ctx, totFinal, tierFinal, t2, tr2) or PctOf(L)
        end
      else
        local Lr = Copy(L)
        Lr[e.slot] = eq[e.slot]
        if Valid(Lr, ctx) then
          local t2, tr2 = Eval(ctx, Lr)
          e.pct = Pct(ctx, totFinal, tierFinal, t2, tr2)
        else
          local Ls = L[e.slot] and Apply(L0, L[e.slot], e.slot, ctx)
          e.pct = Ls and PctOf(Ls) or 0
        end
      end
    end
  end

  -- trinkets: say what the choice rests on
  for _, e in ipairs(swaps) do
    if (e.slot == 13 or e.slot == 14) and L[e.slot] and Sim.trinketRule ~= false then
      local rn, ro = Rated(ctx, L[e.slot]), Rated(ctx, eq[e.slot])
      if rn and rn.pct then
        e.why = fmt("sims: worth %+.1f%%", rn.pct) .. (ro and fmt(", yours %+.1f%%", ro.pct) or eq[e.slot] and ", no sim for yours" or "")
        if ro then e.pct = rn.pct - ro.pct else e.estimate, e.estimateReasons = true, { "no sim for the trinket you wear" } end
      elseif rn then
        e.why = rn.tier .. " tier" .. (ro and (", yours is " .. ro.tier) or eq[e.slot] and ", yours isn't ranked" or "") .. " (" .. tostring(ns.Trinkets:Source(specID, profile)) .. ")"
      end
    end
  end

  -- estimate flags: a swap is an estimate when the new or the replaced item has an estimated special effect
  for _, e in ipairs(swaps) do
    local items = { L[e.slot], eq[e.slot] }
    if (e.slot == 16 or e.slot == 17) and weaponChanged then
      items[#items + 1] = L[16]; items[#items + 1] = L[17]; items[#items + 1] = eq[16]; items[#items + 1] = eq[17]
    end
    local reasons, any = FxReasons(ctx, items)
    if any then e.estimate, e.estimateReasons = true, reasons end
  end

  -- Self-check: right after Equip all, a swap that undoes one of its own moves means the values
  -- disagree. Don't offer it; say so and log the numbers.
  local je = Sim.justEquipped
  if je and (GetTime and GetTime() or 0) < (je.expires or 0) then
    for _, e in ipairs(swaps) do
      if e.to and e.from and je.removed[e.to] and je.added[e.from] then
        e.flip = true
        e.why = "Equip all just removed this. GearScout bug, not offered: please send your log."
        if not je.reported then
          je.reported = true
          Say(fmt("Best gear disagrees with itself: it just removed %s and now wants it back over %s. This is a GearScout bug; the numbers are in your log.",
            tostring(e.name), tostring(e.fromName)))
        end
        local Tr = ns.Tracker
        if Tr and Tr.AddLog then
          local function fxs(it)
            local inf = it and it.info
            if not inf then return "?" end
            return fmt("ilvl %s fx=%s src=%s check=%s reason=%s", tostring(it.ilvl), inf.fx and "yes" or "no",
              tostring(inf.fxSrc), tostring(inf.check), tostring(inf.fxReason))
          end
          pcall(Tr.AddLog, Tr, "sim", fmt("flip slot %d: %s (%s) back over %s (%s); pct %.2f; why: %s",
            e.slot, tostring(e.name), fxs(L[e.slot]), tostring(e.fromName), fxs(eq[e.slot]), e.pct or 0,
            tostring(WhyText(ctx, L[e.slot], eq[e.slot], tier0, tierFinal, L))))
        end
      end
    end
  end

  -- trinkets that looked better on paper but are too close, or rest on a guessed effect
  for _, pos in ipairs({ 13, 14 }) do
    local h = D.held[pos]
    if h and h.verdict ~= "worse" and (h.gain > 0.05 or h.step ~= 0 or h.verdict == "mixed" or h.verdict == "lower"
      or (h.verdict == "tie" and not ctx.simmed and Rated(ctx, h.it))) and not byPos[pos] then
      local e = SwapEntry(pos, h.it, eq[pos])
      e.check, e.pct = true, nil
      local rn, ro = Rated(ctx, h.it), Rated(ctx, eq[pos])
      e.tie = h.verdict == "tie" or nil
      e.blocked = h.verdict ~= "rough" or nil
      e.rough = not e.tie and true or nil
      if e.tie then e.reason = "about equal, keeping yours"
      elseif h.verdict == "rough" then e.reason = fmt("rough guess %+.1f%%", h.gain)
      elseif h.verdict == "lower" then e.reason = rn.tier .. " tier but lower item level; yours is " .. ro.tier
      elseif rn then e.reason = (rn.pct and fmt("sims: worth %+.1f%%", rn.pct) or rn.tier .. " tier") .. ", nothing on yours"
      else e.reason = "no sim or ranking for this one" end
      swaps[#swaps + 1] = e
      byPos[pos] = e
    end
  end

  -- special-effect items that could not be valued and did not win on base stats: listed, never counted
  local chosen = {}
  for _, it in pairs(L) do chosen[it] = true end
  local listed = {}
  for _, h in pairs(D.held) do listed[h.it] = true end
  for _, it in ipairs(bags.checks) do
    if not chosen[it] and not listed[it] and not PvPTrinket(it, ctx) and not Rated(ctx, it) then
      local pos, low
      for _, p in ipairs(Positions(it, ctx)) do
        if not byPos[p] then
          local e = L[p]
          local lv = e and e.ilvl or 0
          if not low or lv < low then pos, low = p, lv end
        end
      end
      if pos and (it.ilvl or 0) > low then
        local e = SwapEntry(pos, it, L[pos])
        e.check, e.pct = true, nil
        e.reason = it.info.fxReason
        swaps[#swaps + 1] = e
        byPos[pos] = e
      end
    end
  end

  -- slots held by a worn item whose effect can't be valued: point out the higher item you carry
  for _, pos in ipairs(POS_ORDER) do
    local e = eq[pos]
    if Locks(e) and not byPos[pos] then
      local best
      for _, it in ipairs(bags.all) do
        if not it.info.check and not it.info.pending and not chosen[it] and not PvPTrinket(it, ctx) and PosOK(it, pos, ctx)
          and (it.ilvl or 0) > (e.ilvl or 0) and (not best or it.ilvl > best.ilvl) then best = it end
      end
      if best then
        local s = SwapEntry(pos, best, e)
        s.check, s.blocked, s.pct = true, true, nil
        s.reason = "can't value the effect on your equipped " .. tostring(e.info.name or "item")
        swaps[#swaps + 1] = s
        byPos[pos] = s
      end
    end
  end

  table.sort(swaps, function(a, b)
    if (a.check and true or false) ~= (b.check and true or false) then return not a.check end
    local sa = (a.slot == 17 and a.withSlot) and 16.5 or a.slot
    local sb = (b.slot == 17 and b.withSlot) and 16.5 or b.slot
    local pa, pb = a.pct or 0, b.pct or 0
    if a.withSlot or b.withSlot or a.removed or b.removed then return sa < sb end
    if pa ~= pb then return pa > pb end
    return sa < sb
  end)

  res.swaps, res.total, res.ready = swaps, PctOf(L), true
  res.setID, res.tier = ctx.setID, tierFinal
  if ctx.tgt then
    res.targets = {}
    for _, s in ipairs(ST) do
      local t = ctx.tgt[s]
      if t then
        res.targets[#res.targets + 1] = { stat = s, at = t.at, now = floor(tot0[s] - tot0[FXK[s]] + 0.5),
          final = floor(totFinal[s] - totFinal[FXK[s]] + 0.5) }
      end
    end
  end
  if cache.incomplete then
    res.incomplete = true
    res.expires = (GetTime and GetTime() or 0) + 2
  end
  cache.best[key] = res
  cache.bestData[key] = D
  return res
end

function Sim:KeepsSlot(invSlot)
  if not self:Ready() then return true end
  local ok, res = pcall(self.BestGear, self)
  if not ok or not res then return true end
  for _, s in ipairs(res.swaps) do
    if s.slot == invSlot and not s.check then return false end
  end
  return true
end

-- Items Best gear takes out of your bags, with their upgrade track (for the crest planner).
function Sim:ChosenBagItems(profile)
  local out = {}
  if not self:Ready() then return out end
  local ok, res = pcall(self.BestGear, self, nil, profile)
  if not ok or not res then return out end
  for _, s in ipairs(res.swaps) do
    if s.to and not s.check and not s.removed then
      local info = ItemInfo(s.to)
      if info then
        out[#out + 1] = { slot = s.slot, link = s.to, name = s.name, ilvl = s.toIlvl, itemID = info.itemID, bag = s.bag,
          track = info.track, trackCur = info.trackCur, trackTop = info.trackTop, equipLoc = info.equipLoc }
      end
    end
  end
  return out
end

-- % change from raising the Best-gear item in `slot` from one item level to another (relative to the final set).
function Sim:ChosenUpgradeDelta(slot, fromIlvl, toIlvl, profile)
  if not self:Ready() then return 0 end
  local sid, planProf = self:PlanBuild()
  profile = Profile2(profile or planProf)
  local okB = pcall(self.BestGear, self, nil, profile)
  local D = okB and cache.bestData[tostring(sid) .. ":" .. profile]
  if not D then return 0 end
  local it = D.L[slot]
  fromIlvl, toIlvl = tonumber(fromIlvl) or (it and it.ilvl), tonumber(toIlvl)
  if not it or not toIlvl or toIlvl == fromIlvl then return 0 end
  local ctx = D.ctx
  local t1, tr1 = Eval(ctx, D.L)
  local L2 = Copy(D.L)
  L2[slot] = Scaled(it, ILVL_GROWTH ^ (toIlvl - fromIlvl))
  local t2, tr2 = Eval(ctx, L2)
  return Pct(ctx, t2, tr2, t1, tr1)
end

-- Carried items with an upgrade track that Best gear does NOT take (candidates for "upgrade this one instead").
function Sim:UpgradableBagItems()
  local out = {}
  if not self:Ready() then return out end
  local ok, res = pcall(self.BestGear, self)
  if not ok or not res then return out end
  local profile = res.profile
  local D = cache.bestData[tostring(res.specID) .. ":" .. profile]
  local chosen = {}
  if D then for _, it in pairs(D.L) do chosen[it] = true end end
  for _, it in ipairs(BagGear().all) do
    local info = it.info
    if not chosen[it] and info.track and info.trackCur and info.trackTop and info.trackCur < info.trackTop then
      out[#out + 1] = { link = it.link, name = info.name, ilvl = it.ilvl, itemID = info.itemID, track = info.track,
        trackCur = info.trackCur, trackTop = info.trackTop, equipLoc = info.equipLoc }
    end
  end
  return out
end

-- % you would gain by wearing this carried item upgraded to `toIlvl` in its best slot (vs what you wear now).
-- Returns pct, invSlot.
function Sim:BagUpgradeDelta(link, toIlvl, profile)
  if not self:Ready() then return nil end
  local sid, planProf = self:PlanBuild()
  profile = Profile2(profile or planProf)
  local ctx = GetCtx(sid, profile)
  if not ctx then return nil end
  local eq = Equipped()
  local bags = BagGear()
  local found
  for _, it in ipairs(bags.all) do if it.link == link then found = it; break end end
  if not found then return nil end
  ResolveSet(ctx, eq, bags.all)
  local tot0, tier0 = Eval(ctx, eq)
  toIlvl = tonumber(toIlvl) or found.ilvl
  local it = Scaled(found, ILVL_GROWTH ^ (toIlvl - (found.ilvl or toIlvl)))
  local pct, pos = BestPlacement(ctx, eq, tot0, tier0, it)
  return pct, pos
end

---------------------------------------------------------------------------
-- /gsc compare
---------------------------------------------------------------------------
local function ItemLabel(it)
  if not it then return "empty" end
  return fmt("%s (%d)", tostring(it.info.name or "?"), it.ilvl or 0)
end

function Sim:PrintCompare()
  if not self:Ready() then Say("gear sim isn't ready (no spec yet).") return end
  local sid, prof = CurrentSpecID(), self:Profile()
  local ok, res = pcall(self.BestGear, self, sid, prof)
  local D = ok and res and cache.bestData[tostring(sid) .. ":" .. prof]
  if not D then Say("nothing to compare yet.") return end
  local ctx, L, eq = D.ctx, D.L, D.eq
  local totF, trF = Eval(ctx, L)
  local scoreF = D.score(totF, trF)
  Say(fmt("%s, %s: final set %+.2f%% vs what you wear now (tier pieces %d -> %d)", self:SpecName(sid),
    PROFILE_LABEL[prof] or prof, scoreF - D.score0, D.tier0 or 0, trF))
  local n = 0
  for _, pos in ipairs(POS_ORDER) do
    if L[pos] ~= eq[pos] then
      n = n + 1
      Say(fmt("  vs now, %s: %s instead of %s: %s", SLOT_NAME[pos], ItemLabel(L[pos]), ItemLabel(eq[pos]),
        DiffText(ctx, L[pos], eq[pos], 5)))
    end
  end
  if n == 0 then Say("  the final set is what you wear now.") end

  -- best alternative differing from the final set in at most two slots
  local inL = {}
  for _, it in pairs(L) do inL[it] = true end
  local moves = {}
  for _, it in ipairs(D.pool) do
    if not inL[it] then
      for _, pos in ipairs(SearchPositions(it, ctx)) do
        local L2 = Apply(L, it, pos, ctx)
        if L2 then moves[#moves + 1] = { it = it, pos = pos, L = L2 } end
      end
    end
  end
  local function diffCount(L2)
    local c = 0
    for _, p in ipairs(ALLPOS) do if L2[p] ~= L[p] then c = c + 1 end end
    return c
  end
  local best, bestS
  local function consider(L2)
    if diffCount(L2) <= 2 and Valid(L2, ctx) then
      local t, tr = EvalFrom(ctx, L, totF, trF, L2)
      local sc = D.score(t, tr)
      if not bestS or sc > bestS then best, bestS = L2, sc end
    end
  end
  for i = 1, #moves do
    consider(moves[i].L)
    for j = i + 1, #moves do
      local m1, m2 = moves[i], moves[j]
      if m1.pos ~= m2.pos and m1.it ~= m2.it then
        local L3 = Apply(m1.L, m2.it, m2.pos, ctx)
        if L3 then consider(L3) end
      end
    end
  end
  if not best then
    Say("no alternative that differs in one or two slots.")
    return
  end
  local tA = select(2, Eval(ctx, best))
  Say(fmt("best alternative (%d slot%s differ): %+.2f%% vs now, %+.2f%% vs the final set (tier pieces %d)",
    diffCount(best), diffCount(best) == 1 and "" or "s", bestS - D.score0, bestS - scoreF, tA))
  for _, pos in ipairs(POS_ORDER) do
    if best[pos] ~= L[pos] then
      Say(fmt("  %s: %s instead of %s: %s", SLOT_NAME[pos], ItemLabel(best[pos]), ItemLabel(L[pos]),
        DiffText(ctx, best[pos], L[pos], 5)))
    end
  end
  Say(fmt("final set is %+.2f%% better than that alternative.", scoreF - bestS))
end

---------------------------------------------------------------------------
-- Equip all
---------------------------------------------------------------------------
local function InCombat()
  return InCombatLockdown and InCombatLockdown() and true or false
end

local function FindInBags(link)
  cache.bags = nil
  for _, b in ipairs(ScanBags()) do
    if b.link == link then return b.bag, b.slot end
  end
end

function Sim:EquipAll(result, opts)
  if InCombat() then
    Say("can't change gear in combat.")
    return false
  end
  if self.equipping then
    Say("already equipping, hang on.")
    return false
  end
  local db = DB()
  local includeCheck = (opts and opts.includeCheck ~= nil) and opts.includeCheck or (db and db.simIncludeCheck) or false
  local steps = {}
  for _, s in ipairs(result and result.swaps or {}) do
    if s.to and not s.removed and not s.flip and (not s.check or (includeCheck and not s.blocked)) then steps[#steps + 1] = s end
  end
  table.sort(steps, function(a, b)
    if (a.fromSlot and true or false) ~= (b.fromSlot and true or false) then return not a.fromSlot end
    return a.slot < b.slot
  end)
  for _, st in ipairs(steps) do st.retried = nil end
  if #steps == 0 then
    Say("nothing to equip.")
    return false
  end
  self.equipping = true
  local i, done = 0, 0
  local added, removed = {}, {}
  for _, st in ipairs(steps) do
    added[st.to] = true
    if st.from then removed[st.from] = true end
  end
  local function finish()
    Sim.justEquipped = { added = added, removed = removed, expires = (GetTime and GetTime() or 0) + 600 }
    self.equipping = false
    Say(fmt("equipped %d item%s.", done, done == 1 and "" or "s"))
    self:Invalidate()
  end
  local function nextStep()
    if InCombat() then
      self.equipping = false
      Say("stopped: you entered combat.")
      return
    end
    i = i + 1
    local s = steps[i]
    if not s then return finish() end
    local bag, slot = FindInBags(s.to)
    if not bag and not s.retried and i < #steps + 1 then
      -- it may be worn elsewhere until a later step frees it: try again at the end
      s.retried = true
      steps[#steps + 1] = s
    elseif not bag then
      Say("couldn't find " .. tostring(s.name or s.to) .. " in your bags, skipped.")
    else
      if C_Container then pcall(C_Container.PickupContainerItem, bag, slot) end
      pcall(EquipCursorItem, s.slot)
      if CursorHasItem and CursorHasItem() then
        pcall(PutItemInBackpack)
        if CursorHasItem() then pcall(ClearCursor) end
      end
      done = done + 1
    end
    if C_Timer and C_Timer.After then C_Timer.After(0.3, nextStep) else nextStep() end
  end
  nextStep()
  return true
end

---------------------------------------------------------------------------
-- Safe to vendor
---------------------------------------------------------------------------
local function GroupKey(info)
  local loc = info.equipLoc
  if info.classID == 2 then return "W:" .. tostring(loc) .. ":" .. tostring(info.subID) end
  local p = LOC_POS[loc]
  return "S:" .. (p and p[1] or loc)
end

local function GroupNeed(info, ctxDual)
  local loc = info.equipLoc
  if loc == "INVTYPE_FINGER" or loc == "INVTYPE_TRINKET" then return 2 end
  if loc == "INVTYPE_WEAPON" and ctxDual then return 2 end
  return 1
end

-- fresh look at the tooltip of a carried item: does it have any Equip/Use/Chance-on-hit text?
local function BagItemHasEffectText(it)
  local data
  if it.bag and it.bagSlot and C_TooltipInfo and C_TooltipInfo.GetBagItem then
    data = try(C_TooltipInfo.GetBagItem, it.bag, it.bagSlot)
  end
  if ScanLines(data).hasEffect then return true end
  if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
    data = try(C_TooltipInfo.GetHyperlink, it.link)
    if ScanLines(data).hasEffect then return true end
  end
  return false
end

local function Dominates(o, it)
  -- o is at least as good as it in every stat and item level
  if (o.ilvl or 0) < (it.ilvl or 0) then return false, false end
  local a, b = o.info.stats, it.info.stats
  if (o.info.sockets or 0) < (it.info.sockets or 0) then return false, false end
  local strict = (o.ilvl or 0) > (it.ilvl or 0) or (o.info.sockets or 0) > (it.info.sockets or 0)
  for _, k in ipairs({ "str", "agi", "int", "crit", "haste", "mastery", "vers", "dps" }) do
    if (a[k] or 0) < (b[k] or 0) then return false, false end
    if (a[k] or 0) > (b[k] or 0) then strict = true end
  end
  return true, strict
end

function Sim:VendorIgnoreCount()
  local ign = DB() and DB().vendorIgnore
  local n = 0
  for _, v in pairs(ign or {}) do if v then n = n + 1 end end
  return n
end

function Sim:IsVendorIgnored(itemID)
  local ign = DB() and DB().vendorIgnore
  return (ign and itemID and ign[itemID]) and true or false
end

function Sim:ToggleVendorIgnore(itemID)
  local db = DB()
  if not db or not itemID then return false end
  db.vendorIgnore = db.vendorIgnore or {}
  if db.vendorIgnore[itemID] then db.vendorIgnore[itemID] = nil else db.vendorIgnore[itemID] = true end
  cache.vendor = nil
  return db.vendorIgnore[itemID] and true or false
end

function Sim:ClearVendorIgnore()
  local db = DB()
  if db then db.vendorIgnore = {} end
  cache.vendor = nil
end

function Sim:VendorList()
  if cache.vendor then return cache.vendor end
  local out = {}
  cache.vendor = out
  if not self:Ready() then return out end
  local specs = ClassSpecs()
  local ctxs = {}
  for _, sp in ipairs(specs) do
    for _, prof in ipairs({ "st", "aoe" }) do
      -- your own order, the community order, and every hero talent's order: useless under all of them or it stays
      local variants = { false, "base" }
      local e = ns.Orders and ns.Orders:Entry(sp.id)
      for name in pairs(e and e.heroes or {}) do variants[#variants + 1] = "hero:" .. name end
      for i, v in ipairs(variants) do
        if i == 1 or ns.Orders then
          local c = GetCtx(sp.id, prof, v or nil)
          local dup = false
          for _, o in ipairs(ctxs) do
            if c and o.specID == c.specID and not c.tgt and not o.tgt then
              dup = true
              for k, x in pairs(c.w) do if o.w[k] ~= x then dup = false end end
              if dup then break end
            end
          end
          if c and not dup then ctxs[#ctxs + 1] = c end
        end
      end
    end
  end
  if #ctxs == 0 then return out end
  local eq = Equipped()
  local bags = BagGear()
  for _, c in ipairs(ctxs) do
    ResolveSet(c, eq, bags.all)
    if not c.v0 then c.v0 = Value(c, (Eval(c, eq))) end
  end

  local base = {}
  for _, c in ipairs(ctxs) do
    local t, tr = Eval(c, eq)
    base[c] = { t, tr }
  end
  local dual = ctxs[1].dual

  for _, it in ipairs(bags.all) do
    local info = it.info
    -- Items whose value rests on a special-effect estimate are never called safe to vendor
    -- (an assumed proc rate could undervalue them); they stay "check yourself" here.
    local skip = info.check or info.anySet or not info.gear or info.fx or info.hasEffect or info.hasUse
      or (it.ilvl or 0) < 200 or self:IsVendorIgnored(info.itemID)
    if not skip and BagItemHasEffectText(it) then skip = true end
    if not skip and IsPvP(info) then
      -- PvP gear: only listed when another PvP item for the slot is at least as good in every way
      local group, need, doms = GroupKey(info), GroupNeed(info, dual), 0
      local pool = {}
      for _, e in pairs(eq) do pool[#pool + 1] = e end
      for _, o in ipairs(bags.all) do pool[#pool + 1] = o end
      local domName
      for _, o in ipairs(pool) do
        if o ~= it and IsPvP(o.info) and GroupKey(o.info) == group and not o.info.check then
          local ok, strict = Dominates(o, it)
          if ok and (strict or o.pos0 or o.order < it.order) then doms = doms + 1; domName = o.info.name end
        end
      end
      if doms >= need then
        out[#out + 1] = { bag = it.bag, bagSlot = it.bagSlot, link = it.link, name = info.name, quality = info.quality,
          ilvl = it.ilvl, itemID = info.itemID, action = info.alt and "alt" or "vendor",
          reason = fmt("PvP item: your %s is at least as good in every way", tostring(domName or "other PvP item")) }
      end
      skip = true
    end
    if not skip then
      local group = GroupKey(info)
      local maxIl = MaxIlvl(info)
      local f = ILVL_GROWTH ^ max(0, maxIl - (it.ilvl or 0))
      local itMax = Scaled(it, f)
      local rank = TrackRank(info)
      local tierSlot = false
      for _, p in ipairs(LOC_POS[info.equipLoc] or {}) do if IS_TIER[p] then tierSlot = true end end

      -- others in the same slot group (equipped + bags), not special-effect
      local others = {}
      for _, e in pairs(eq) do
        if not e.info.check and GroupKey(e.info) == group then others[#others + 1] = e end
      end
      for _, o in ipairs(bags.list) do
        if o ~= it and GroupKey(o.info) == group then others[#others + 1] = o end
      end

      local reason
      -- (a) even fully upgraded it loses to what you wear, for every spec and both profiles
      local worse = true
      for _, c in ipairs(ctxs) do
        local pct = BestPlacement(c, eq, base[c][1], base[c][2], itMax)
        if pct == nil or pct > 0 then worse = false; break end
      end
      if worse then
        local pos, worn = WornLowest(eq, it, ctxs[1])
        reason = fmt("Max %d%s; you wear %d", maxIl, info.track and (" on " .. info.track .. " track") or "", worn or 0)
      end

      -- (b) another copy for the slot is at least as good now and at max, for every spec and profile
      if not reason then
        local need = GroupNeed(info, dual)
        local doms, domName, domIl = 0, nil, nil
        for _, o in ipairs(others) do
          local ok = TrackRank(o.info) >= rank
          if ok then
            local oMax = Scaled(o, ILVL_GROWTH ^ max(0, MaxIlvl(o.info) - (o.ilvl or 0)))
            local allEq = true
            for _, c in ipairs(ctxs) do
              local a, b = Lin(c, o), Lin(c, it)
              local am, bm = Lin(c, oMax), Lin(c, itMax)
              if a < b - 1e-9 or am < bm - 1e-9 then ok = false; break end
              if c.tgt and (Lin(c, o, true) < Lin(c, it, true) - 1e-9 or Lin(c, oMax, true) < Lin(c, itMax, true) - 1e-9) then
                ok = false; break
              end
              if a ~= b or am ~= bm then allEq = false end
            end
            if ok and allEq and TrackRank(o.info) == rank and o.order >= it.order then ok = false end
            if ok then doms = doms + 1; domName, domIl = o.info.name, o.ilvl end
          end
        end
        if doms >= need then
          reason = fmt("Your %s (%d) is better now and at max", tostring(domName or "other item"), domIl or 0)
        end
      end

      -- (c) tier slots are Catalyst material: only sell when a higher-track option exists for the slot
      if reason and tierSlot then
        local higher = false
        for _, o in ipairs(others) do
          if TrackRank(o.info) > rank then higher = true; break end
        end
        if not higher then reason = nil else reason = reason .. " (higher track kept for the Catalyst)" end
      end

      if reason then
        out[#out + 1] = { bag = it.bag, bagSlot = it.bagSlot, link = it.link, name = info.name, quality = info.quality,
          ilvl = it.ilvl, itemID = info.itemID, reason = reason, action = info.alt and "alt" or "vendor" }
      end
    end
  end
  table.sort(out, function(a, b) return (a.ilvl or 0) < (b.ilvl or 0) end)
  return out
end

---------------------------------------------------------------------------
-- Tooltip line
---------------------------------------------------------------------------
local EM = "\226\128\148"

-- tooltip of an item you are wearing: what its estimated effect is worth
local function EquippedLine(link)
  local eq = Equipped()
  local it
  for _, p in ipairs(POS_ORDER) do
    if eq[p] and eq[p].link == link then it = eq[p]; break end
  end
  if not it then return nil, false end
  local info = it.info
  if info.check then
    return { "GearScout: equipped " .. EM .. " effect can't be valued (" .. tostring(info.fxReason or "unknown reason") .. ")",
      1, 0.82, 0.3 }, true
  end
  if not info.fx then return nil, true end
  local sid = CurrentSpecID()
  local ctx = sid and GetCtx(sid, Sim:Profile())
  if not ctx then return nil, true end
  ResolveSet(ctx, eq, BagGear().all)
  local w = EffectWorth(ctx, eq, it)
  if not w then return nil, true end
  local fx = FxOf(it, ctx)
  local txt = fmt("GearScout: equipped %s effect worth about %+.1f%% (estimate", EM, w)
  if fx and #fx.reasons > 0 then txt = txt .. ": " .. table.concat(fx.reasons, ", ") end
  return { txt .. ")", 0.45, 0.9, 0.45 }, true
end

-- What a trinket is worth next to the ones you wear, for one spec + content: text, "up"
local function TrinketTip(link, specID, prof)
  local ctx = GetCtx(specID, prof)
  local it = NewItem(link, nil, nil, nil, 1)
  if not ctx or not it then return nil end
  local r = Rated(ctx, it)
  local eq, worn, best = Equipped(), {}, nil
  for _, p in ipairs({ 13, 14 }) do
    local e = eq[p]
    local ro = e and Rated(ctx, e)
    if e then worn[#worn + 1] = { e = e, r = ro } end
    if r and ro and (not best or (ro.pct or ro.rank) < (best.r.pct or best.r.rank)) then best = { e = e, r = ro } end
  end
  if not r then return IsPvP(it.info) and "PvP trinket, not rated" or (ctx.simmed and "no sim for this one" or "not ranked"), false end
  local wearing = false
  for _, w in ipairs(worn) do if w.e.link == link then wearing = true end end
  if r.pct then
    local own = fmt("%s%.1f%%", r.far and "about +" or "+", r.pct)
    if wearing then return own .. " over an empty slot", false end
    if not best then return own .. " over an empty slot" .. (#worn > 0 and ", no sim for yours" or ""), false end
    local d = r.pct - best.r.pct
    local than = tostring(best.e.info.name or "yours")
    if math.abs(d) < TRINKET_TIE and best.e.info.itemID ~= it.info.itemID then return "about equal to " .. than, false end
    return fmt("%+.1f%% vs %s", d, than), d > 0
  end
  if wearing or not best then return r.tier .. " tier", false end
  return fmt("%s tier (%s: %s)", r.tier, tostring(best.e.info.name or "yours"), best.r.tier), r.rank > best.r.rank and it.ilvl >= best.e.ilvl
end

-- Trinket lines for your builds (or raid and dungeons), when any of them has sims or a ranking.
local function TrinketLines(link)
  local T, cur = ns.Trinkets, CurrentSpecID()
  if not T or not cur or Sim.trinketRule == false then return nil end
  local list = ns.Orders and ns.Orders:Tracked() or {}
  if #list == 0 then list = { { specID = cur, prof = "st" }, { specID = cur, prof = "aoe" } } end
  local more, srcs, seen, any = {}, {}, {}, false
  for _, b in ipairs(list) do
    if SpecInfoByID(b.specID) then
      local text, up
      if T:Kind(b.specID, b.prof) then
        any = true
        text, up = TrinketTip(link, b.specID, b.prof)
        local src = T:Source(b.specID, b.prof)
        if src and not seen[src] then seen[src] = true; srcs[#srcs + 1] = src end
      else
        text = "no sims or ranking"
      end
      if text then
        more[#more + 1] = { fmt("  %s %s: %s", Sim:SpecName(b.specID), PROFILE_LABEL[b.prof], text), up and 0.45 or 0.6,
          up and 0.9 or 0.6, up and 0.45 or 0.6 }
      end
    end
  end
  if not any or #more == 0 then return nil end
  return { "GearScout", 1, 0.82, 0, more = more, note = { table.concat(srcs, "; "), 0.5, 0.5, 0.5 } }
end

local function TipFor(link)
  local key = link
  local c = cache.tip[key]
  if c ~= nil then return c or nil end
  local ti = ItemInfo(link)
  if ti and ti.equipLoc == "INVTYPE_TRINKET" and Usable(ti) then
    local l = TrinketLines(link)
    if l then cache.tip[key] = l; return l end
  end
  local eqLine, isEq = EquippedLine(link)
  if isEq then
    cache.tip[key] = eqLine or false
    return eqLine
  end
  local tInfo = ItemInfo(link)
  local trinket = tInfo and tInfo.equipLoc == "INVTYPE_TRINKET"
  if trinket and IsPvP(tInfo) and Usable(tInfo) then
    local l = { "GearScout: PvP trinket, not rated for raid or dungeons", 0.6, 0.6, 0.6 }
    cache.tip[key] = l
    return l
  end
  -- close trinkets are a tie, unless this is another copy of one you wear
  local copyOf = false
  for _, p in ipairs({ 13, 14 }) do
    local e = Equipped()[p]
    if e and tInfo and e.info.itemID == tInfo.itemID then copyOf = true end
  end
  local tieAt = trinket and not copyOf and TRINKET_TIE or 0
  local function Rate(p) return p ~= 0 and math.abs(p) < tieAt and "about equal" or fmt("%+.1f%%", p) end
  local st, slotName, check, est1 = Sim:ItemDelta(link, "st")
  local aoe, slot2, check2, est2 = Sim:ItemDelta(link, "aoe")
  local line
  local est = est1 or est2
  if check or check2 then
    local why = (est1 and est1.reason) or (est2 and est2.reason)
    local worn = (est1 and est1.worn) or (est2 and est2.worn)
    line = worn and { "GearScout: check yourself (can't value the effect on your equipped " .. worn .. ")", 1, 0.82, 0.3 }
      or { "GearScout: special effect, check yourself" .. (why and (" (" .. why .. ")") or ""), 1, 0.82, 0.3 }
  elseif st or aoe then
    local a, b = st or 0, aoe or 0
    if est and est.baseOnly then
      line = { fmt("GearScout: %+.1f%% (raid) / %+.1f%% (dungeons) from base stats: upgrade even before its effect",
        a, b), 0.45, 0.9, 0.45 }
      if est.reason then line.note = { "Effect not valued: " .. est.reason, 0.6, 0.6, 0.6 } end
    elseif max(a, b) < 0.05 and (tieAt == 0 or max(a, b) <= -tieAt) then
      line = { "GearScout: worse", 0.55, 0.55, 0.55 }
    else
      local up = max(a, b) >= max(tieAt, 0.05)
      line = { fmt("GearScout: %s (raid) / %s (dungeons)", Rate(a), Rate(b)), up and 0.45 or 0.6, up and 0.9 or 0.6, up and 0.45 or 0.6 }
    end
    if line and est and not est.baseOnly then
      local reasons, seen = {}, {}
      for _, e in ipairs({ est1 or false, est2 or false }) do
        for _, r in ipairs(e and e.reasons or {}) do
          if not seen[r] then seen[r] = true; reasons[#reasons + 1] = r end
        end
      end
      local txt = trinket and "Rough guess: trinket effects are read from the item text" or "Estimate: includes special effects"
      if #reasons > 0 then txt = txt .. " (" .. table.concat(reasons, ", ") .. ")" end
      line.note = { txt, 0.6, 0.6, 0.6 }
    end
  end
  -- with builds ticked in "My builds": one line per build instead of raid / dungeons for the current spec
  local list = ns.Orders and ns.Orders:Tracked() or {}
  if #list > 0 and not (check or check2) then
    local more, any = {}, false
    for _, b in ipairs(list) do
      if SpecInfoByID(b.specID) then
        local p, _, chk = Sim:ItemDelta(link, b.prof, b.specID)
        if p or chk then
          any = true
          local up = p and p >= max(tieAt, 0.05)
          more[#more + 1] = { fmt("  %s %s: %s", Sim:SpecName(b.specID), PROFILE_LABEL[b.prof],
            chk and "check yourself" or Rate(p)), up and 0.45 or 0.6, up and 0.9 or 0.6, up and 0.45 or 0.6 }
        end
      end
    end
    if any then line = { "GearScout", 1, 0.82, 0, more = more, note = line and line.note } end
  end
  cache.tip[key] = line or false
  return line
end

local function OnTooltip(tooltip, data)
  if InCombat() or not Sim:Ready() then return end
  local link
  if tooltip and tooltip.GetItem then
    local _, l = tooltip:GetItem()
    link = l
  end
  link = link or (data and data.hyperlink)
  if type(link) ~= "string" then return end
  local line = TipFor(link)
  if line then
    tooltip:AddLine(line[1], line[2], line[3], line[4])
    for _, m in ipairs(line.more or {}) do tooltip:AddLine(m[1], m[2], m[3], m[4]) end
    if line.note then tooltip:AddLine(line.note[1], line.note[2], line.note[3], line.note[4]) end
  end
end

local function HookTooltips()
  if not (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType) then return end
  pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, function(tooltip, data)
    pcall(OnTooltip, tooltip, data)
  end)
end

---------------------------------------------------------------------------
-- Reports (slash commands)
---------------------------------------------------------------------------
local function WeightsText(w)
  return fmt("primary %.2f, crit %.2f, haste %.2f, mastery %.2f, vers %.2f", w.primary, w.crit, w.haste, w.mastery, w.vers)
end

function Sim:PrintWeights()
  local sid = CurrentSpecID()
  for _, p in ipairs({ "st", "aoe" }) do
    Say(fmt("%s (%s): %s", self:SpecName(sid), PROFILE_LABEL[p], WeightsText((self:Weights(sid, p)))))
    if ns.Orders and sid then
      local info = SpecInfoByID(sid)
      local t, src = ns.Orders:Status(sid, p, info and info.primKey)
      Say("  " .. t .. ". " .. src)
    end
  end
  local sp = SpecInfoByID(sid)
  if not (sp and sp.data) then Say("no spec data for this spec; using generic weights (primary 1, secondaries 0.5).") end
end

function Sim:PrintSim()
  if not self:Ready() then Say("gear sim isn't ready (no spec yet).") return end
  local sid, prof = CurrentSpecID(), self:Profile()
  Say(fmt("%s, %s%s", self:SpecName(sid), PROFILE_LABEL[prof],
    ((DB() and DB().simProfile) or "auto") == "auto" and " (auto)" or ""))
  Say("weights: " .. WeightsText((self:Weights(sid, prof))))
  local res = self:BestGear(sid, prof)
  Say(fmt("best gear from what you carry: %+.1f%% (estimate)", res.total))
  if #res.swaps == 0 then Say("nothing in your bags beats what you wear.") end
  for _, s in ipairs(res.swaps) do
    local detail
    if s.removed then detail = "removed (two-hander)"
    elseif s.check then detail = (s.blocked and "check yourself (" or "special effect, check yourself (") .. tostring(s.reason or "effect can't be valued") .. ")"
    elseif s.baseOnly then detail = fmt("%+.1f%% upgrade even before its effect", s.pct or 0)
    else
      detail = fmt("%s%+.1f%%", s.estimate and "~" or "", s.pct or 0)
      if s.estimate and #(s.estimateReasons or {}) > 0 then detail = detail .. " (" .. table.concat(s.estimateReasons, ", ") .. ")" end
    end
    Say(fmt("  %s: %s (%s) -> %s (%s)  %s", s.slotName, s.fromName or "empty", s.fromIlvl or "-",
      s.name or "?", s.toIlvl or "-", detail))
    if s.why and s.why ~= "" then Say("      " .. s.why) end
    if s.redo then Say("      then " .. s.redo) end
  end
end

-- Hook for a later build: your own measured damage (or healing) per second for a role, learned from the probe.
-- nil means "unknown": Effects then falls back to the rough EffectData.dpsBaseline table.
function Sim:OwnDPS(role)
  -- The probe reads the damage meter, so it only knows damage: no healing numbers.
  if role == "HEALER" then return nil end
  local P = ns.Probe
  if not (P and P.OwnDPS) then return nil end
  local ok, v = pcall(P.OwnDPS, P, role)
  if ok and type(v) == "number" and v > 0 then return v end
  return nil
end

-- /gsc effects [itemlink]: what the estimator reads from your trinkets, weapons and the given item.
function Sim:PrintEffects(arg)
  if not (ns.Effects and ns.Effects.AnalyzeLink) then Say("the effect estimator isn't loaded") return end
  local links = {}
  for _, pos in ipairs({ 13, 14, 16, 17 }) do
    local l = try(GetInventoryItemLink, "player", pos)
    if l then links[#links + 1] = { l, SLOT_NAME[pos] } end
  end
  local given = type(arg) == "string" and (arg:match("|H(item:[^|]+)|h") and arg:match("(|c.-|h.-|h|r)") or arg:match("(item:%d[%d:]*)"))
  if given then links[#links + 1] = { given, "given" } end
  if #links == 0 then Say("no trinkets or weapons equipped.") return end
  local sid = CurrentSpecID()
  local ctx = sid and GetCtx(sid, self:Profile())
  for _, e in ipairs(links) do
    local okA, an = pcall(ns.Effects.AnalyzeLink, ns.Effects, e[1])
    local nm = tostring((e[1]:match("%[(.-)%]")) or e[1])
    Say(fmt("%s: %s", e[2], nm))
    if not okA or not an then
      Say("  could not read this item")
    else
      for _, line in ipairs(ns.Effects:Describe(an)) do Say("  " .. line) end
      if an.ok and not an.none and ctx then
        local okE, est = pcall(ns.Effects.Estimate, ns.Effects, an, { primKey = ctx.primKey, role = ctx.role, avgIlvl = ctx.avgIlvl })
        Say("  estimate: " .. ((okE and ns.Effects:DescribeEstimate(est)) or "none"))
      end
    end
  end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
do
  local ok = pcall(function()
    local f = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED",
      "TRAIT_CONFIG_UPDATED", "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED", "PLAYER_LOGIN" }) do
      pcall(f.RegisterEvent, f, e)
    end
    pcall(f.RegisterUnitEvent, f, "UNIT_INVENTORY_CHANGED", "player") -- a worn item was enchanted or gemmed
    local pending
    f:SetScript("OnEvent", function(_, event)
      if event == "GET_ITEM_INFO_RECEIVED" then
        if not cache.incomplete or pending then return end
        pending = true
        if C_Timer and C_Timer.After then
          C_Timer.After(1, function() pending = false; Sim:Invalidate() end)
        end
        return
      end
      Sim:Invalidate()
      if event == "PLAYER_LOGIN" then
        playerClass = select(2, try(UnitClass, "player")) or playerClass
        HookTooltips()
      end
    end)
  end)
  -- if the frame could not be made (test harness), still try to hook tooltips
  if not ok then pcall(HookTooltips) end
end
