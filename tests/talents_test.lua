-- Offline test for Talents.lua and TalentsUI.lua: texlua talents_test.lua  (run from tests/)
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
Enum = { UITextureSliceMode = { Stretched = 1 }, TraitNodeType = { Single = 0, Tiered = 1, Selection = 2, SubTreeSelection = 3 } }
UIParent = new(); UISpecialFrames = {}
Minimap = new(); Minimap._w = 140
GameTooltip = new(); GameTooltip_Hide = function() end
tinsert = table.insert
C_Timer = { After = function(t, fn) timers[#timers + 1] = fn end }
local now = 100
GetTime = function() return now end
local ctrl = true
IsControlKeyDown = function() return ctrl end
IsShiftKeyDown = function() return false end
GetCursorPosition = function() return 700, 400 end
GetLocale = function() return "enUS" end
date = os.date
function UnitName() return "Skum" end
C_DateAndTime = { GetSecondsUntilWeeklyReset = function() return 3 * 86400 end }
SlashCmdList = {}
print = function() end
local rawprint = io.write

---------------------------------------------------------------------------
-- Specs and classes
---------------------------------------------------------------------------
local CLASSES = {
  { name = "Priest", file = "PRIEST", id = 5, specs = { { 256, "Discipline" }, { 257, "Holy" } } },
  { name = "Mage", file = "MAGE", id = 8, specs = { { 62, "Arcane" }, { 63, "Fire" } } },
}
function GetSpecializationInfoByID(id)
  for _, c in ipairs(CLASSES) do
    for _, s in ipairs(c.specs) do
      if s[1] == id then return id, s[2], "desc", 134400, "DAMAGER", c.file, c.name end
    end
  end
  return nil
end
function GetNumClasses() return #CLASSES end
function GetClassInfo(i) local c = CLASSES[i]; if c then return c.name, c.file, c.id end end
local function classByID(id) for _, c in ipairs(CLASSES) do if c.id == id then return c end end end
function GetNumSpecializationsForClassID(id) local c = classByID(id); return c and #c.specs or 0 end
function GetSpecializationInfoForClassID(id, i)
  local c = classByID(id)
  local s = c and c.specs[i]
  if s then return s[1], s[2], "desc", 134400, "DAMAGER" end
end
local currentSpec = 256

---------------------------------------------------------------------------
-- Fake talent tree
---------------------------------------------------------------------------
local TREE, CFG = 790, 5001
local ORDER = { 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21 }
local NAMES = { [101] = "Alpha", [102] = "Beta", [103] = "Gamma", [104] = "Delta", [105] = "Epsilon", [106] = "Granted",
  [107] = "Oracle Gift", [108] = "Void Gift", [109] = "Zeta", [110] = "Eta", [111] = "Theta" }
local function node(id, entries, extra)
  local n = { ID = id, type = 0, maxRanks = 1, entryIDs = entries, ranksPurchased = 0, activeRank = 0 }
  for k, v in pairs(extra or {}) do n[k] = v end
  return n
end
local NODES = {
  [11] = node(11, { 101 }),
  [12] = node(12, { 102 }),
  [13] = node(13, { 103 }, { maxRanks = 3 }),
  [14] = node(14, { 104, 105 }, { type = 2 }),
  [15] = node(15, { 106 }),
  [16] = node(16, { 201, 202 }, { type = 3 }),
  [17] = node(17, { 107 }, { subTreeID = 50 }),
  [18] = node(18, { 108 }, { subTreeID = 51 }),
  [19] = node(19, { 109 }),
  [20] = node(20, { 110 }),
  [21] = node(21, { 111 }),
}
local function have(id, rank, entry)
  local n = NODES[id]
  n.ranksPurchased, n.activeRank = rank, rank
  n.activeEntry = entry and { entryID = entry, rank = rank } or nil
end
have(11, 1, 101); have(13, 2, 103); have(14, 1, 104); have(16, 1, 201); have(17, 1, 107)
have(18, 1, 108) -- points left in the inactive hero tree
have(20, 1, 110); have(21, 1, 111)
NODES[15].activeRank, NODES[15].activeEntry = 1, { entryID = 106, rank = 1 } -- granted: not purchased
local HASH = { 12, 200, 3, 4, 255, 0, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16 }
local activeHero = 50

C_ClassTalents = {
  GetActiveConfigID = function() return CFG end,
  GetActiveHeroTalentSpec = function() return activeHero end,
}
C_Traits = {
  GetConfigInfo = function(id) if id == CFG then return { ID = CFG, treeIDs = { TREE }, name = "Loadout" } end end,
  GetTreeNodes = function(id) if id == TREE then return ORDER end return {} end,
  GetTreeHash = function() local t = {}; for i = 1, 16 do t[i] = HASH[i] end; return t end,
  GetLoadoutSerializationVersion = function() return 2 end,
  GetNodeInfo = function(_, n) return NODES[n] end,
  GetEntryInfo = function(_, e)
    if e == 201 then return { subTreeID = 50, type = 5 } end
    if e == 202 then return { subTreeID = 51, type = 5 } end
    return { definitionID = e + 1000, maxRanks = 1 }
  end,
  GetDefinitionInfo = function(d)
    if d == 1105 then return { overrideName = "Epsilon", spellID = 1 } end
    return { spellID = d + 5000 }
  end,
  GetSubTreeInfo = function(_, id)
    if id == 50 then return { ID = 50, name = "Oracle" } end
    if id == 51 then return { ID = 51, name = "Voidweaver" } end
  end,
}
C_Spell = { GetSpellName = function(id) return NAMES[id - 6000] end }
C_ChallengeMode = {
  GetMapTable = function() return { 2, 1 } end,
  GetMapUIInfo = function(id)
    local n = ({ [1] = "Ara Vault", [2] = "Zul Keep" })[id]
    return n, id, 1800, 134400, 0
  end,
}

---------------------------------------------------------------------------
-- Independent import string encoder
---------------------------------------------------------------------------
local ABC = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
-- picks[node] = { bought = bool (default true), ranks = partial ranks, choice = 0-based index }; nil = not selected
local function encode(picks, o)
  o = o or {}
  local bits = {}
  local function put(v, n)
    for _ = 1, n do bits[#bits + 1] = v % 2; v = math.floor(v / 2) end
  end
  put(o.version or 2, 8)
  put(o.spec or 256, 16)
  local hash = o.hash or HASH
  for i = 1, 16 do put(hash[i], 8) end
  for _, id in ipairs(ORDER) do
    local p = picks[id]
    if not p then
      put(0, 1)
    else
      put(1, 1)
      if p.bought == false then
        put(0, 1)
      else
        put(1, 1)
        if p.ranks then put(1, 1); put(p.ranks, 6) else put(0, 1) end
        if p.choice then put(1, 1); put(p.choice, 2) else put(0, 1) end
      end
    end
  end
  local out = {}
  for i = 1, #bits, 6 do
    local v, mul = 0, 1
    for j = 0, 5 do v = v + (bits[i + j] or 0) * mul; mul = mul * 2 end
    out[#out + 1] = ABC:sub(v + 1, v + 1)
  end
  return table.concat(out)
end

-- the player's build, with changes (false removes a node)
local function picks(changes)
  local p = { [11] = {}, [13] = { ranks = 2 }, [14] = { choice = 0 }, [15] = { bought = false },
    [16] = { choice = 0 }, [17] = {}, [20] = {}, [21] = {} }
  for k, v in pairs(changes or {}) do p[k] = v or nil end
  return p
end

local SAME = encode(picks())
local ADDDROP = encode(picks({ [12] = {}, [11] = false }))
local CHOICE = encode(picks({ [14] = { choice = 1 } }))
local RANK = encode(picks({ [13] = {} }))
local HERO = encode(picks({ [16] = { choice = 1 }, [17] = false, [18] = {} }))
local BIG = encode(picks({ [11] = false, [20] = false, [21] = false, [13] = false, [14] = false, [12] = {}, [19] = {} }))
local badHash = {}; for i = 1, 16 do badHash[i] = HASH[i] end; badHash[5] = 1
local OLDHASH = encode(picks(), { hash = badHash })
local OLDVER = encode(picks(), { version = 1 })
local ZERO = {}; for i = 1, 16 do ZERO[i] = 0 end
local BLANK = encode(picks(), { hash = ZERO })
local TRUNC = SAME:sub(1, #SAME - 2)
local ARCANE = encode(picks(), { spec = 62, hash = ZERO })

---------------------------------------------------------------------------
-- Fake QFX Talent Data
---------------------------------------------------------------------------
local MANIFEST = {
  seasonName = "Midnight Season 2", generatedAt = "2026-12-31T04:00:00Z",
  dungeons = {
    { id = 1, slug = "ara-vault", names = { enUS = "Ara Vault" } },
    { id = 2, slug = "zul-keep", names = { enUS = "Zul Keep" } },
    { id = 3, slug = "empty-hall", names = { enUS = "Empty Hall" } },
  },
  raids = { { id = 9, slug = "spire", names = { enUS = "The Spire" },
    bosses = { { id = 91, slug = "warden", names = { enUS = "Warden" } }, { id = 92, slug = "queen", names = { enUS = "Queen" } } } } },
}
local DATA = {
  [256] = { d = { [1] = SAME, [2] = CHOICE }, r = { ["91:4"] = HERO, ["91:5"] = OLDHASH, ["92:4"] = BIG } },
  [62] = { d = { [1] = ARCANE }, r = {} },
}
-- API 2, as QFX 2026.12.31 ships it: load-on-demand modules, the code alone, and details in Get*Data
local qfx = { apiVersion = 2, active = 256, reads = 0, loaded = {}, broken = {} }
function qfx:GetManifest() assert(self == qfx, "colon call"); return MANIFEST end
function qfx:EnsureContentModule(kind)
  assert(self == qfx)
  assert(kind == "mythicplus" or kind == "raidHeroic" or kind == "raidMythic", "known module: " .. tostring(kind))
  if self.broken[kind] then return false, "DISABLED" end
  self.loaded[kind] = true; return true
end
local function rec(n, hero) return { sampleCount = n, heroRecommendations = hero and { { name = hero, sampleCount = n - 1 }, { name = "Other", sampleCount = 1 } } } end
function qfx:GetRecommendedDungeonTalent(dungeon, spec)
  assert(self == qfx and self.loaded.mythicplus)
  self.reads = self.reads + 1
  return DATA[spec] and DATA[spec].d[dungeon]
end
function qfx:GetDungeonData(dungeon, spec) assert(self == qfx); return rec(dungeon == 1 and 25 or 1) end
function qfx:GetRecommendedRaidTalent(raid, boss, diff, spec)
  assert(self == qfx and raid == 9 and self.loaded[diff == 4 and "raidHeroic" or "raidMythic"])
  return DATA[spec] and DATA[spec].r[boss .. ":" .. diff]
end
function qfx:GetRaidData(raid, boss, diff, spec) assert(self == qfx); return rec(10, "Oracle") end
-- API 1, as its web page describes it
local old = { apiVersion = 1, active = 256 }
function old:GetManifest() return MANIFEST end
function old:ActivateSpec(spec) if not DATA[spec] then return false end self.active = spec; return true end
function old:ActivateCurrentSpec() self.active = currentSpec; return true end
function old:GetRecommendedDungeonTalent(dungeon, spec)
  if spec ~= self.active then return nil end
  local c = DATA[spec].d[dungeon]; if c then return c, { sampleCount = 25 } end
end
function old:GetRecommendedRaidTalent() return nil end
local addonThere = false
C_AddOns = { DoesAddOnExist = function(name) return name == "QFXTalentData" and addonThere end }

---------------------------------------------------------------------------
-- Load the addon
---------------------------------------------------------------------------
local ns = { Data = { season = "S1" } }
local GS = { keys = { found = true, keys = 1, shards = 0, shardRoom = 10 }, avg = 250, ROLE_LABEL = { TANK = "Tank", HEALER = "Healer", DAMAGER = "DPS" } }
ns.GS = GS
ns.Sim = { CurrentSpecID = function() return currentSpec end }
function GS:InitDB() GearScoutDB = GearScoutDB or { budget = 60, sort = "recommended" }; self.db = GearScoutDB end
function GS:BuildTasks() return {} end
function GS:Plan(_, budget) self.planOrder = {}; return 0, 0, budget end
GS.SORTS = {}
function GS:Sort() end
function GS:AvailableRoles() return { "TANK", "DAMAGER" } end
function GS:TaskTab() return "week" end
local function load(f) local fn = assert(loadfile("../GearScout/" .. f)); fn("GearScout", ns) end
load("Style.lua"); load("UI.lua"); load("Talents.lua"); load("TalentsUI.lua")

local function runTimers() local t = timers; timers = {}; for _, fn in ipairs(t) do fn() end end
local npass = 0
local function ok(c, m) if not c then error("FAIL: " .. m, 2) end npass = npass + 1; rawprint("ok  " .. m .. "\n") end
local function click(o, btn) o._scripts.OnClick(o, btn or "LeftButton") end
local function has(s, sub) return tostring(s):find(sub, 1, true) ~= nil end

for _, f in ipairs(frames) do
  if f._scripts.OnEvent then f._scripts.OnEvent(f, "ADDON_LOADED", "GearScout") end
end
local t0 = timers; timers = {}; for _, fn in ipairs(t0) do fn() end
local UI, T = ns.UI, ns.Talents
ok(T and UI.LayoutTalents and GS.db, "addon files loaded")

---------------------------------------------------------------------------
-- Compare
---------------------------------------------------------------------------
local function cmp(code) return T:Compare(code) end
local r = cmp(SAME)
ok(r.state == "same" and r.n == 0 and #r.take == 0 and #r.drop == 0, "same build decodes as same")
ok(r.hero == "Oracle" and r.newHero == false, "hero tree read from the selection node")
r = cmp(ADDDROP)
ok(r.state == "diff" and r.n == 1 and r.take[1] == "Beta" and r.drop[1] == "Alpha", "added and dropped talent")
r = cmp(CHOICE)
ok(r.state == "diff" and r.n == 1 and r.take[1] == "Epsilon" and r.drop[1] == "Delta", "choice node swap (override name used)")
r = cmp(RANK)
ok(r.state == "diff" and r.take[1] == "Gamma (1 point)" and #r.drop == 0, "rank up")
r = cmp(encode(picks({ [13] = false })))
ok(r.drop[1] == "Gamma" and #r.take == 0, "multi-rank talent dropped entirely")
r = cmp(encode(picks({ [15] = false })))
ok(r.state == "same", "granted node absent from the string is ignored")
r = cmp(encode(picks({ [19] = { bought = false } })))
ok(r.state == "same", "granted node (selected, not purchased) is ignored")
r = cmp(HERO)
ok(r.state == "diff" and r.newHero == true and r.hero == "Voidweaver", "different hero tree reported by name")
ok(r.n == 0 and #r.take == 0 and #r.drop == 0, "hero nodes ignored when the hero tree differs")
r = cmp(encode(picks({ [18] = false })))
ok(r.state == "same", "points in the inactive hero tree are ignored")
r = cmp(encode(picks({ [17] = false })))
ok(r.state == "diff" and r.drop[1] == "Oracle Gift", "active hero tree talents are compared")
ok(cmp(BLANK).state == "same", "zero hash accepted")
ok(cmp(OLDHASH).state == "outdated", "wrong hash is outdated")
ok(cmp(OLDVER).state == "outdated", "wrong version is outdated")
ok(#TRUNC >= 27 and cmp(TRUNC).state == "bad", "truncated string is bad")
ok(cmp(ARCANE).state == "unknown", "other spec is unknown")
activeHero = nil; T:Invalidate()
r = cmp(HERO)
ok(r.state ~= "same", "no hero tree chosen: a build with hero talents is not 'Same as your current build'")
activeHero = 50; T:Invalidate()
ok(cmp(HERO).newHero, "compare redone after Invalidate")

---------------------------------------------------------------------------
-- Places and Builds without QFX
---------------------------------------------------------------------------
local data, why = T:Builds(256, "mplus")
ok(data == nil and why == "missing", "missing addon")
local p = T:Places("mplus", 256)
ok(#p == 1 and p[1].items[1].name == "Ara Vault" and p[1].items[2].name == "Zul Keep", "mplus without QFX: game dungeons, sorted")
p = T:Places("raid", 256)
ok(#p == 1 and p[1].title == "Any raid" and p[1].items[1].key == "all:raid", "raid without QFX: Any raid")
p = T:Places("delves", 256)
ok(#p == 1 and p[1].items[1].key == "delves", "delves without QFX")
ok(T:SaveList("mplus")[1][1] == "all:mplus" and #T:SaveList("mplus") == 3, "save list without QFX")

---------------------------------------------------------------------------
-- UI with no QFX
---------------------------------------------------------------------------
UI:Open("talents")
local b = UI.talBox
ok(b and b._shown and GS.db.uiTab == "talents", "talents tab opens")
ok(has(b.info._text, "Install it from CurseForge"), "no QFX: install text")
ok(b.class:GetText() == "Priest" and b.spec:GetText() == "Discipline", "header shows current class and spec")

---------------------------------------------------------------------------
-- Builds states
---------------------------------------------------------------------------
addonThere = true; now = now + 11
data, why = T:Builds(256, "mplus")
ok(data == nil and why == "disabled", "installed but off: disabled")
_G.QFXTalentData = { apiVersion = 3, GetManifest = function() return MANIFEST end }; now = now + 11
data, why = T:Builds(256, "mplus")
ok(data == nil and why == "version", "an API without the calls we need")
_G.QFXTalentData = old; now = now + 11
data = T:Builds(256, "mplus")
ok(data and data["d:ara vault"].count == 25, "API 1 still works")
data = T:Builds(62, "mplus")
ok(data and data["d:ara vault"].code == ARCANE and old.active == 256, "API 1: own spec re-activated after reading another")
_G.QFXTalentData = qfx; local m2 = {}; for k, v in pairs(MANIFEST) do m2[k] = v end; MANIFEST = m2
qfx.broken.mythicplus = true; T.Source:Manifest()
data, why = T:Builds(256, "mplus")
ok(data == nil and why == "module", "a switched-off QFX module")
qfx.broken.mythicplus = nil
data, why = T:Builds(256, "mplus")
ok(why == "module", "errors are cached for a moment")
now = now + 11
data, why = T:Builds(256, "mplus")
ok(data and why == nil, "builds for current spec")
ok(data["d:ara vault"].code == SAME and data["d:ara vault"].count == 25, "dungeon build and sample count")
local h4, m5 = T:Builds(256, 4), T:Builds(256, 5)
ok(h4["b:warden"].code == HERO and m5["b:warden"].code == OLDHASH, "heroic and mythic boss builds")
ok(h4["b:warden"].hero == "Oracle" and h4["b:warden"].count == 9 and h4["b:warden"].of == 10, "hero tree and its share")
qfx.apiVersion = 7; ok(T.Source:Read(256, "mplus"), "a new version number alone doesn't matter"); qfx.apiVersion = 2
ok(data["d:empty hall"] == nil, "no entry for a dungeon without a build")
local reads = qfx.reads
T:Builds(256, "mplus")
ok(qfx.reads == reads, "builds are cached")
data = T:Builds(62, "mplus")
ok(data and data["d:ara vault"].code == ARCANE, "builds for another spec")
data, why = T:Builds(63, "mplus")
ok(data == nil and why == "nospec", "spec with no builds")
data, why = T:Builds(nil, "mplus")
ok(data == nil and why == "nospec", "no spec")

p = T:Places("mplus", 256)
ok(p[1].title == "Mythic+ dungeons" and #p[1].items == 3 and p[1].items[3].name == "Empty Hall", "mplus places from QFX")
p = T:Places("raid", 256)
ok(#p == 1 and p[1].title == "The Spire" and p[1].items[2].name == "Queen", "raid places from QFX")
p = T:Places("delves", 256)
ok(#p == 1 and p[1].items[1].name == "Any Delve", "delves places with QFX")
ok(#T:SaveList("raid") == 3 and #T:SaveList("delves") == 1, "save lists")

---------------------------------------------------------------------------
-- SaveOwn / RemoveOwn
---------------------------------------------------------------------------
local function save(text, name, place, mode)
  return T:SaveOwn(mode or "mplus", place or "d:ara vault", "Ara Vault", name, text)
end
local s, err = save(ADDDROP, "Mine")
ok(s == 256 and err == nil and #T:Own(256, "d:ara vault") == 1, "save works")
s, err = save("hello there", "x")
ok(not s and has(err, "isn't a talent import string"), "junk text rejected")
s, err = save("https://www.wowhead.com/talent-calc/priest/discipline", "x")
ok(not s and has(err, "isn't a talent import string"), "URL rejected")
s, err = save(string.rep("/", 40), "x")
ok(not s and has(err, "isn't a talent import string"), "long base64 junk rejected")
s, err = save("  \n ", "x")
ok(not s and has(err, "Paste"), "whitespace only")
s, err = save(TRUNC, "x")
ok(not s and has(err, "missing"), "truncated code rejected")
s, err = save(OLDHASH, "x")
ok(not s and has(err, "last talent change"), "outdated code rejected")
s, err = save(OLDVER, "x")
ok(not s and has(err, "older patch"), "old version rejected")
ok(#T:OwnList(256) == 1, "failed saves added nothing")
s = save("  " .. SAME:sub(1, 10) .. "\n" .. SAME:sub(11) .. " ", "Spaced")
ok(s == 256 and T:Own(256, "d:ara vault")[2].code == SAME, "whitespace stripped from the code")
s = save(ARCANE, "Mage one")
ok(s == 62 and #T:OwnList(62) == 1 and #T:OwnList(256) == 2, "saved under the code's own spec")
save(CHOICE, "Mine")
ok(#T:OwnList(256) == 2 and T:Own(256, "d:ara vault")[1].code == CHOICE, "same name replaces")
save(CHOICE, "  |cffff0000Red|r  ")
ok(T:OwnList(256)[3].name == "cffff0000Redr", "pipes stripped and name trimmed")
save(CHOICE, "   ")
ok(T:OwnList(256)[4].name == "My build", "blank name gets a default")
ok(T:RemoveOwn(256, T:OwnList(256)[4]) and T:RemoveOwn(256, T:OwnList(256)[3]) and T:RemoveOwn(256, T:OwnList(256)[2]), "RemoveOwn")
ok(not T:RemoveOwn(256, {}) and #T:OwnList(256) == 1, "RemoveOwn unknown build does nothing")
save(CHOICE, "Gone", "d:old dungeon")
p = T:Places("mplus", 256)
ok(p[#p].title == "Other saved builds" and p[#p].items[1].key == "d:old dungeon", "unlisted place kept under Other saved builds")
T:RemoveOwn(256, T:Own(256, "d:old dungeon")[1])
save(CHOICE, "Raid any", "all:raid", "raid")
p = T:Places("raid", 256)
ok(p[1].title == "Any raid" and p[2].title == "The Spire" and #p == 2, "own any-raid build adds its group first")
T:RemoveOwn(256, T:Own(256, "all:raid")[1])

---------------------------------------------------------------------------
-- UI with builds
---------------------------------------------------------------------------
local function entries()
  local out = {}
  for _, e in ipairs(b.entries) do if e._shown then out[#out + 1] = e end end
  return out
end
UI:Refresh()
ok(has(b.info._text, "QFX Talent Data") and has(b.info._text, "Midnight Season 2") and has(b.info._text, "updated Dec 31"), "info line: " .. b.info._text)
ok(b.groups[1]._shown and b.groups[1].title._text == "Mythic+ dungeons", "dungeon group")
ok(b.groups[1].places[1]._text == "Ara Vault" and b.groups[1].places[3]._text == "Empty Hall", "dungeon rows")
local es = entries()
ok(#es == 3, "own build + two recommended")
ok(es[1].tag.text._text == "Yours" and es[1].from._text == "Mine" and es[1].del._shown, "own build first, removable")
ok(es[2].tag.text._text == "Recommended" and es[2].from._text == "25 top players" and not es[2].del._shown, "recommended row")
ok(es[2].state._text == "Same as your current build" and not es[2].talents._shown, "same status")
ok(es[3].from._text == "1 top player" and es[3].state._text == "1 talent to change", "diff status")
ok(has(es[3].talents._text, "Take") and has(es[3].talents._text, "Epsilon") and has(es[3].talents._text, "Delta"), "take and drop lines")
ok(b.groups[1].none[3]._shown and b.groups[1].none[3]._text == "No recommended build yet.", "dungeon with no build says so")
ok(not b.diffs[1]._shown and not b.diffs[2]._shown, "no difficulty chips on mplus")

click(b.modes[2])
ok(GS.db.talentMode == "raid" and b.modes[2].selected and b.diffs[1]._shown and b.diffs[1].selected, "raid mode shows Heroic selected")
es = entries()
ok(b.groups[1].title._text == "The Spire" and #es == 2, "heroic boss builds")
ok(es[1].code == HERO and es[1].state._text == "Different hero talents: Voidweaver" and has(es[1].talents._text, "rest matches"), "hero status")
ok(es[2].code == BIG and has(es[2].state._text, "talents to change") and has(es[2].talents._text, "more"), "long change list is shortened")
click(b.diffs[2])
es = entries()
ok(GS.db.talentDiff == 5 and b.diffs[2].selected and not b.diffs[1].selected, "Mythic chip")
ok(#es == 1 and es[1].code == OLDHASH and es[1].state._text == "Out of date", "mythic outdated build")
ok(has(es[1].talents._text, "Update QFX Talent Data"), "outdated advice")
ok(es[1].copy.disabled, "outdated build's Copy disabled")
click(es[1].copy)
ok(not UI.copyBox, "disabled Copy does nothing")
click(b.diffs[1])
ok(GS.db.talentDiff == 4, "back to Heroic")
click(b.modes[3])
ok(has(b.info._text, "Delves") and #entries() == 0 and b.groups[1].none[1]._text == "No build saved.", "delves page")
ok(not (b.groups[2] and b.groups[2]._shown), "extra groups hidden")
click(b.modes[1])
ok(#entries() == 3 and b.groups[1].places[3]._shown, "back to mplus")

-- dropdowns
local function pick(drop, text)
  click(drop)
  for _, f in ipairs(frames) do
    if f.kind == "tip" and f._shown and f:GetText() == text then click(f); return true end
  end
  return false
end
ok(pick(b.class, "Mage"), "class dropdown lists Mage")
ok(UI.tal.spec == 62 and b.class:GetText() == "Mage" and b.spec:GetText() == "Arcane", "class pick takes first spec")
ok(b.mine._shown and has(b.info._text, "Switch to this spec"), "other spec hint and My spec link")
es = entries()
ok(#es == 2 and es[2].code == ARCANE and es[2].state._text == "", "other spec: no difference shown")
ok(qfx.active == 256, "QFX left on own spec")
ok(pick(b.spec, "Fire"), "spec dropdown lists Fire")
ok(UI.tal.spec == 63 and has(b.info._text, "no builds for this spec"), "spec with no data")
ok(pick(b.class, "Priest") and UI.tal.spec == 256, "own class picks own spec")
pick(b.class, "Mage")
click(b.mine)
ok(UI.tal.spec == 256 and not b.mine._shown, "My spec returns")

-- copy box
es = entries()
click(es[2].copy)
local box = UI.copyBox
ok(box and box._shown and box.edit:GetText() == SAME, "copy box shows the exact code")
ok(box.title._text == "Ara Vault", "copy box title")
box.edit:SetText("oops")
box.edit._scripts.OnTextChanged(box.edit, true)
ok(box.edit:GetText() == SAME, "typing restores the code")
timers = {}
ctrl = false
box.edit._scripts.OnKeyDown(box.edit, "C")
ok(#timers == 0 and box.hint._text == "Press Ctrl+C to copy", "C without Ctrl does nothing")
ctrl = true
box.edit._scripts.OnKeyDown(box.edit, "C")
ok(box.hint._text == "Copied!" and box._shown, "Ctrl+C says Copied")
runTimers()
ok(not box._shown, "Ctrl+C hides after the timer")
click(es[1].copy)
ok(box._shown and box.edit:GetText() == CHOICE and box.title._text == "Ara Vault: Mine", "own build copy")
box.edit._scripts.OnKeyDown(box.edit, "C")
click(es[2].copy)
runTimers()
ok(box._shown, "old copy timer doesn't close a newly opened box")
box.edit._scripts.OnEscapePressed(box.edit)
ok(not box._shown, "Escape closes the box")

-- save flow
b.code:SetText("not a code")
b.name:SetText("Bad")
click(b.save)
ok(has(b.msg._text, "isn't a talent import string"), "Save shows the error")
ok(b.code:GetText() == "not a code" and b.name:GetText() == "Bad", "inputs kept after an error")
ok(b.place:GetText() == "Any dungeon", "default place")
ok(pick(b.place, "Zul Keep") and UI.tal.place == "d:zul keep", "place dropdown")
b.code:SetText(RANK)
b.name:SetText("Keys")
click(b.save)
ok(b.msg._text == "Saved for Discipline, Zul Keep.", "Save message: " .. b.msg._text)
ok(b.code:GetText() == "" and b.name:GetText() == "" and #T:Own(256, "d:zul keep") == 1, "saved and fields cleared")
ok(#entries() == 4, "saved build appears")
b.code:SetText(ARCANE)
b.code._scripts.OnEnterPressed(b.code)
ok(UI.tal.spec == 62 and b.spec:GetText() == "Arcane" and has(b.msg._text, "Saved for Arcane"), "Enter saves and switches to the code's spec")
click(b.mine)

-- remove needs two clicks
local function find(name)
  for _, e in ipairs(entries()) do if e.build and e.build.name == name then return e end end
end
local e = find("Keys")
click(e.del)
ok(e.del:GetText() == "Remove?" and #T:Own(256, "d:zul keep") == 1, "first click only asks")
click(e.del)
ok(#T:Own(256, "d:zul keep") == 0 and not find("Keys") and #entries() == 3, "second click removes")

-- talent change event redraws the page
have(14, 1, 105)
for _, f in ipairs(frames) do
  if f._scripts.OnEvent then
    local src = debug.getinfo(f._scripts.OnEvent, "S").source
    if src:find("/Talents.lua", 1, true) then f._scripts.OnEvent(f, "TRAIT_CONFIG_UPDATED") end
  end
end
runTimers()
local recs = {}
for _, x in ipairs(entries()) do if not x.build then recs[#recs + 1] = x end end
ok(recs[2].state._text == "Same as your current build" and recs[1].state._text == "1 talent to change", "talent change recompares")
have(14, 1, 104); T:Invalidate()

rawprint("all passed (" .. npass .. ")\n")
