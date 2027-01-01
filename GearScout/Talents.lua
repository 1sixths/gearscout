local ADDON, ns = ...

-- ns.Talents: recommended talent builds per dungeon and raid boss, your own saved builds, and what differs from the
-- talents you have now. GearScout ships no build data: it reads QFX Talent Data (a separate addon with a public API)
-- through the small adapter below, so another source can be swapped in. No UI here; see TalentsUI.lua.
local GS = ns.GS
local T = {}
ns.Talents = T
local fmt, floor = string.format, math.floor

local function Call(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c, d = pcall(fn, ...)
  if ok then return a, b, c, d end
  return nil
end

---------------------------------------------------------------------------
-- Source adapter: QFX Talent Data
---------------------------------------------------------------------------
local Source = { name = "QFX Talent Data", addon = "QFXTalentData" }
T.Source = Source

-- The API table, or nil plus why: "missing", "disabled" (installed, not loaded) or "version".
function Source:API()
  local api = _G.QFXTalentData
  if type(api) ~= "table" or type(api.GetManifest) ~= "function" then
    local there = C_AddOns and Call(C_AddOns.DoesAddOnExist, self.addon)
    return nil, there and "disabled" or "missing"
  end
  if type(api.GetRecommendedDungeonTalent) ~= "function" or type(api.GetRecommendedRaidTalent) ~= "function" then
    return nil, "version"
  end
  return api
end

local function PlaceKey(kind, name) return kind .. ":" .. tostring(name):lower() end

local function Names(e)
  local n = type(e.names) == "table" and e.names or {}
  local en = n.enUS or e.slug or tostring(e.id)
  return n[GetLocale and GetLocale() or "enUS"] or en, en
end

local function DateText(v)
  if type(v) == "number" and date then return Call(date, "%b %d", v > 1e11 and floor(v / 1000) or v) end
  local y, m, d = tostring(v or ""):match("(%d%d%d%d)%-(%d%d)%-(%d%d)")
  if not y then return nil end
  local M = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
  return M[tonumber(m)] and (M[tonumber(m)] .. " " .. tonumber(d)) or nil
end

-- { season, date, dungeons = { { key, id, name } }, raids = { { id, name, bosses = { { key, id, name } } } } }
function Source:Manifest()
  local api, why = self:API()
  if not api then return nil, why end
  local m = Call(api.GetManifest, api)
  if type(m) ~= "table" then return nil, "empty" end
  if self.raw == m then return self.man end
  local out = { season = m.seasonName, date = DateText(m.generatedAt), dungeons = {}, raids = {} }
  for _, d in ipairs(type(m.dungeons) == "table" and m.dungeons or {}) do
    local name, en = Names(d)
    out.dungeons[#out.dungeons + 1] = { key = PlaceKey("d", en), id = d.id, name = name }
  end
  for _, r in ipairs(type(m.raids) == "table" and m.raids or {}) do
    local raid = { id = r.id, name = (Names(r)), bosses = {} }
    for _, b in ipairs(type(r.bosses) == "table" and r.bosses or {}) do
      local name, en = Names(b)
      raid.bosses[#raid.bosses + 1] = { key = PlaceKey("b", en), id = b.id, name = name }
    end
    out.raids[#out.raids + 1] = raid
  end
  self.raw, self.man = m, out
  return out
end

-- { [place key] = { code, count, of, hero } }. kind = "mplus", 4 (Heroic raid) or 5 (Mythic raid).
-- API 2 keeps each kind in its own load-on-demand addon and names the hero tree. API 1 (still what its web page
-- describes) had one addon, kept one spec unpacked at a time, and returned the record with the code. Both are read by
-- what they offer, not by version number, so a new number alone doesn't switch the page off.
local MODULE = { mplus = "mythicplus", [4] = "raidHeroic", [5] = "raidMythic" }
function Source:Read(specID, kind)
  local man, why = self:Manifest()
  if not man then return nil, why end
  local api = self:API()
  local lazy = type(api.EnsureContentModule) == "function"
  if lazy then
    if not Call(api.EnsureContentModule, api, MODULE[kind]) then return nil, "module" end
  elseif not Call(api.ActivateSpec, api, specID) then
    return nil, "nospec"
  end
  local out, n = {}, 0
  local function put(key, code, data, record, ...)
    if type(code) ~= "string" or #code < 27 or code:find("[^%w+/=]") then return end
    if type(data) ~= "table" then data = Call(record, api, ...) end
    data = type(data) == "table" and data or {}
    local of = tonumber(data.sampleCount)
    local top = type(data.heroRecommendations) == "table" and data.heroRecommendations[1]
    top = type(top) == "table" and top or {}
    out[key] = { code = code, of = of, count = tonumber(top.sampleCount) or of, hero = top.name }
    n = n + 1
  end
  if kind == "mplus" then
    for _, d in ipairs(man.dungeons) do
      local code, data = Call(api.GetRecommendedDungeonTalent, api, d.id, specID)
      put(d.key, code, data, api.GetDungeonData, d.id, specID)
    end
  else
    for _, r in ipairs(man.raids) do
      for _, b in ipairs(r.bosses) do
        local code, data = Call(api.GetRecommendedRaidTalent, api, r.id, b.id, kind, specID)
        put(b.key, code, data, api.GetRaidData, r.id, b.id, kind, specID)
      end
    end
  end
  if not lazy and specID ~= T:CurrentSpec() then Call(api.ActivateCurrentSpec, api) end
  if n == 0 then return nil, (api.apiVersion == 1 or api.apiVersion == 2) and "nospec" or "version" end
  return out, nil, n
end

---------------------------------------------------------------------------
-- Specs
---------------------------------------------------------------------------
function T:CurrentSpec()
  return ns.Sim and ns.Sim.CurrentSpecID and ns.Sim:CurrentSpecID() or nil
end

-- name, class file ("PRIEST"), class name
function T:SpecInfo(specID)
  if not (GetSpecializationInfoByID and specID) then return nil end
  local ok, id, name, _, _, _, file, class = pcall(GetSpecializationInfoByID, specID)
  if ok and id and name then return name, file, class end
  return nil
end

-- { { file, name, id } } in the game's order
function T:Classes()
  if self.classes then return self.classes end
  local out = {}
  for i = 1, (GetNumClasses and GetNumClasses()) or 0 do
    local name, file, id = GetClassInfo(i)
    if name and file then out[#out + 1] = { file = file, name = name, id = id } end
  end
  if #out > 0 then self.classes = out end
  return out
end

-- { { specID, name } } for a class file
function T:Specs(file)
  local out = {}
  for _, c in ipairs(self:Classes()) do
    if c.file == file then
      local count = C_SpecializationInfo and C_SpecializationInfo.GetNumSpecializationsForClassID
        or GetNumSpecializationsForClassID
      for i = 1, Call(count, c.id) or 0 do
        local id, name = Call(GetSpecializationInfoForClassID, c.id, i)
        if id and name then out[#out + 1] = { id, name } end
      end
    end
  end
  return out
end

---------------------------------------------------------------------------
-- Recommended builds (cached per spec and kind)
---------------------------------------------------------------------------
local cache, RETRY = {}, 10

-- builds table, or nil and why: missing / disabled / module / version / empty / nospec
function T:Builds(specID, kind)
  if not specID then return nil, "nospec" end
  local now = GetTime and GetTime() or 0
  local raw = Source.raw
  local key = specID .. ":" .. tostring(kind)
  local c = cache[key]
  if c and (c.data and c.raw == raw or c.err and now - c.at < RETRY) then return c.data, c.err end
  local data, err, n = Source:Read(specID, kind)
  cache[key] = { data = data, err = err, at = now, raw = Source.raw }
  if ns.Tracker and ns.Tracker.AddLog then
    local man = Source.man
    pcall(ns.Tracker.AddLog, ns.Tracker, "talents", data
      and fmt("%s: %d builds, api %s, %s, %s, %d dungeons, %d raids", key, n or 0,
        tostring((Source:API() or {}).apiVersion), tostring(man.season),
        tostring(man.date), #man.dungeons, #man.raids)
      or fmt("%s: no builds (%s, api %s, %s)", key, tostring(err),
        tostring(type(_G.QFXTalentData) == "table" and _G.QFXTalentData.apiVersion),
        tostring(type(_G.QFXTalentData) == "table" and _G.QFXTalentData.lastError)))
  end
  return data, err
end

-- Rows for a page: { { title, items = { { key, name } } } }. mode = "mplus" | "raid" | "delves".
-- Your own builds for places that aren't listed come last, so a saved build can always be found.
function T:Places(mode, specID)
  local out, have = {}, {}
  local function group(title, items)
    if #items == 0 then return end
    for _, it in ipairs(items) do have[it.key] = true end
    out[#out + 1] = { title = title, items = items }
  end
  local man = Source:Manifest()
  if mode == "delves" then
    group("Delves", { { key = "delves", name = "Any Delve" } })
  elseif mode == "raid" then
    for _, r in ipairs(man and man.raids or {}) do group(r.name, r.bosses) end
    if self:HasOwn(specID, "all:raid") or #out == 0 then
      table.insert(out, 1, { title = "Any raid", items = { { key = "all:raid", name = "Any boss" } } })
    end
    have["all:raid"] = true
  else
    local list = {}
    for _, d in ipairs(man and man.dungeons or self:GameDungeons()) do list[#list + 1] = d end
    if self:HasOwn(specID, "all:mplus") or #list == 0 then
      table.insert(list, 1, { key = "all:mplus", name = "Any dungeon" })
    end
    have["all:mplus"] = true
    group("Mythic+ dungeons", list)
  end
  local extra = {}
  for _, b in ipairs(self:OwnList(specID)) do
    if b.mode == mode and not have[b.place] then
      have[b.place] = true
      extra[#extra + 1] = { key = b.place, name = b.label or "Saved build" }
    end
  end
  group("Other saved builds", extra)
  return out
end

-- This season's Mythic+ dungeons from the game, for when no data addon is installed.
function T:GameDungeons()
  local out = {}
  for _, id in ipairs(C_ChallengeMode and Call(C_ChallengeMode.GetMapTable) or {}) do
    local name = Call(C_ChallengeMode.GetMapUIInfo, id)
    if name then out[#out + 1] = { key = PlaceKey("d", name), name = name } end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

-- Places you can save your own build for: { { key, name } }
function T:SaveList(mode)
  if mode == "delves" then return { { "delves", "Any Delve" } } end
  local man, out = Source:Manifest(), {}
  if mode == "raid" then
    out[1] = { "all:raid", "Any boss" }
    for _, r in ipairs(man and man.raids or {}) do
      for _, b in ipairs(r.bosses) do out[#out + 1] = { b.key, b.name } end
    end
  else
    out[1] = { "all:mplus", "Any dungeon" }
    for _, d in ipairs(man and man.dungeons or self:GameDungeons()) do out[#out + 1] = { d.key, d.name } end
  end
  return out
end

---------------------------------------------------------------------------
-- Import strings: base64, 6 bits a character, lowest bit first
---------------------------------------------------------------------------
local B64 = {}
do
  local abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
  for i = 1, #abc do B64[abc:byte(i)] = i - 1 end
end

local function Reader(code)
  local pos, total = 0, #code * 6
  return function(n)
    if pos + n > total then return nil end
    local v, mul = 0, 1
    for _ = 1, n do
      local ch = B64[code:byte(floor(pos / 6) + 1)]
      if floor(ch / 2 ^ (pos % 6)) % 2 == 1 then v = v + mul end
      mul, pos = mul * 2, pos + 1
    end
    return v
  end
end

-- Cleaned string, or nil and a reason a player can act on.
function T:Clean(text)
  local code = tostring(text or ""):gsub("%s", ""):gsub("=+$", "")
  if code == "" then return nil, "Paste a talent import string first." end
  if code:find("[^%w+/]") or #code < 27 then
    return nil, "That isn't a talent import string. Copy the long code, not the page link."
  end
  return code
end

-- { version, spec, hash = { 16 bytes }, blank = hash is all zero }, and the reader placed after the header
function T:Header(code)
  local get = Reader(code)
  local h = { version = get(8), spec = get(16), hash = {}, blank = true }
  for i = 1, 16 do
    h.hash[i] = get(8)
    if not h.hash[i] then return nil end
    if h.hash[i] ~= 0 then h.blank = false end
  end
  return h, get
end

---------------------------------------------------------------------------
-- What differs from the talents you have now (your active spec only: the game loads no other tree)
---------------------------------------------------------------------------
local tree, compared, entryNames = nil, {}, {}
function T:Invalidate() tree, compared = nil, {} end

local function Tree()
  if tree then return tree end
  if not (C_Traits and C_ClassTalents) then return nil end
  local cfg = Call(C_ClassTalents.GetActiveConfigID)
  local info = cfg and Call(C_Traits.GetConfigInfo, cfg)
  local id = info and info.treeIDs and info.treeIDs[1]
  local nodes = id and Call(C_Traits.GetTreeNodes, id)
  if not nodes or #nodes == 0 then return nil end
  local t = { cfg = cfg, nodes = nodes, info = {}, hash = Call(C_Traits.GetTreeHash, id),
    version = Call(C_Traits.GetLoadoutSerializationVersion), spec = T:CurrentSpec(),
    hero = Call(C_ClassTalents.GetActiveHeroTalentSpec) }
  if not t.spec then return nil end
  for _, n in ipairs(nodes) do t.info[n] = Call(C_Traits.GetNodeInfo, cfg, n) end
  tree = t
  return t
end

local function EntryName(cfg, entryID)
  if not entryID then return nil end
  if entryNames[entryID] then return entryNames[entryID] end
  local e = Call(C_Traits.GetEntryInfo, cfg, entryID)
  local def = e and e.definitionID and Call(C_Traits.GetDefinitionInfo, e.definitionID)
  local name = def and def.overrideName
  if (not name or name == "") and def and def.spellID then
    name = C_Spell and Call(C_Spell.GetSpellName, def.spellID)
  end
  entryNames[entryID] = name
  return name
end

local function HeroName(t, id)
  local st = id and Call(C_Traits.GetSubTreeInfo, t.cfg, id)
  return st and st.name or (ns.Orders and ns.Orders:HeroName(id)) or nil
end

local SUBTREE = Enum and Enum.TraitNodeType and Enum.TraitNodeType.SubTreeSelection or 3

-- { [nodeID] = { rank, entry } } of bought talents and the hero tree, or nil when the string doesn't fit the tree
local function ReadPicks(t, get)
  local picks, hero = {}, nil
  for _, n in ipairs(t.nodes) do
    local sel = get(1)
    if not sel then return nil end
    if sel == 1 then
      local bought = get(1)
      if not bought then return nil end
      if bought == 1 then
        local info = t.info[n] or {}
        local rank, idx = info.maxRanks or 1, 1
        local part = get(1)
        if part == 1 then rank = get(6) end
        local choice = get(1)
        if choice == 1 then idx = (get(2) or -1) + 1 end
        if not (part and rank and choice) or idx == 0 then return nil end
        local entry = info.entryIDs and info.entryIDs[idx]
        if info.type == SUBTREE then
          local e = entry and Call(C_Traits.GetEntryInfo, t.cfg, entry)
          hero = e and e.subTreeID or hero
        else
          picks[n] = { rank = rank, entry = entry }
        end
      end
    end
  end
  return picks, hero
end

-- { state, take = {}, drop = {}, n, hero }. state: "same", "diff", "outdated", "bad", or "unknown" (not your active
-- spec, or talents not loaded). hero is the build's hero talent name, newHero = it isn't the one you use.
function T:Compare(code)
  local t = Tree()
  if not t then return { state = "unknown" } end
  if compared[code] then return compared[code] end
  local r = { state = "bad", take = {}, drop = {}, n = 0 }
  compared[code] = r
  local h, get = self:Header(code)
  if not h then return r end
  if h.spec ~= t.spec then r.state = "unknown"; return r end
  if t.version and h.version ~= t.version then r.state = "outdated"; return r end
  if not h.blank and type(t.hash) == "table" then
    for i = 1, 16 do if t.hash[i] and t.hash[i] ~= h.hash[i] then r.state = "outdated"; return r end end
  end
  local picks, hero = ReadPicks(t, get)
  if not picks then return r end
  r.hero = HeroName(t, hero)
  r.newHero = (hero and hero ~= t.hero) and true or false -- also when you have picked none yet
  for _, n in ipairs(t.nodes) do
    local info = t.info[n] or {}
    local sub = info.subTreeID
    -- hero talents count only when both builds use the same hero tree, and only that tree's
    if info.type ~= SUBTREE and (not sub or (not r.newHero and sub == t.hero)) then
      local want = picks[n]
      local have = (info.ranksPurchased or 0) > 0
        and { rank = info.ranksPurchased, entry = info.activeEntry and info.activeEntry.entryID } or nil
      local function name(p) return EntryName(t.cfg, p.entry) or "Unknown talent" end
      if want and not have then r.take[#r.take + 1] = name(want)
      elseif have and not want then r.drop[#r.drop + 1] = name(have)
      elseif want and have then
        if want.entry and have.entry and want.entry ~= have.entry and #(info.entryIDs or {}) > 1 and info.maxRanks == 1 then
          r.take[#r.take + 1], r.drop[#r.drop + 1] = name(want), name(have)
        elseif want.rank ~= have.rank then
          local list, d = want.rank > have.rank and r.take or r.drop, math.abs(want.rank - have.rank)
          list[#list + 1] = name(want) .. " (" .. d .. (d == 1 and " point)" or " points)")
        end
      end
    end
  end
  r.n = math.max(#r.take, #r.drop)
  r.state = (r.n == 0 and not r.newHero) and "same" or "diff"
  return r
end

---------------------------------------------------------------------------
-- Your own builds: db.talentBuilds[specID] = { { place, label, mode, name, code } }, shared by your characters
---------------------------------------------------------------------------
function T:OwnList(specID)
  local db = GS and GS.db
  local all = db and type(db.talentBuilds) == "table" and db.talentBuilds or {}
  return all[specID or 0] or {}
end

function T:Own(specID, place)
  local out = {}
  for _, b in ipairs(self:OwnList(specID)) do if b.place == place then out[#out + 1] = b end end
  return out
end

function T:HasOwn(specID, place) return #self:Own(specID, place) > 0 end

-- Saves under the spec the string is for. Returns that spec, or nil and a reason.
function T:SaveOwn(mode, place, label, name, text)
  if not (GS and GS.db) then return nil, "Not ready yet. Try again in a moment." end
  local code, err = self:Clean(text)
  if not code then return nil, err end
  local h = self:Header(code)
  if not h or not self:SpecInfo(h.spec) then
    return nil, "That isn't a talent import string. Copy the long code, not the page link."
  end
  local v = C_Traits and Call(C_Traits.GetLoadoutSerializationVersion)
  if v and h.version ~= v then return nil, "That string is from an older patch. Copy a current one." end
  if h.spec == self:CurrentSpec() then
    local st = self:Compare(code).state
    if st == "outdated" then return nil, "That string is from before the last talent change. Copy a current one." end
    if st == "bad" then return nil, "Part of that string is missing. Copy the whole code." end
  end
  name = tostring(name or ""):gsub("|", ""):gsub("^%s+", ""):gsub("%s+$", "")
  if name == "" then name = "My build" end
  local db = GS.db
  if type(db.talentBuilds) ~= "table" then db.talentBuilds = {} end
  local list = db.talentBuilds[h.spec] or {}
  db.talentBuilds[h.spec] = list
  local new = { place = place, label = label, mode = mode, name = name, code = code }
  for i, b in ipairs(list) do
    if b.place == place and b.name == name then list[i] = new; return h.spec end
  end
  list[#list + 1] = new
  return h.spec
end

function T:RemoveOwn(specID, build)
  local list = self:OwnList(specID)
  for i, b in ipairs(list) do if b == build then table.remove(list, i) return true end end
  return false
end

---------------------------------------------------------------------------
-- Your talents changed: compare again
---------------------------------------------------------------------------
pcall(function()
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "TRAIT_CONFIG_UPDATED", "ACTIVE_COMBAT_CONFIG_CHANGED", "PLAYER_TALENT_UPDATE",
    "PLAYER_SPECIALIZATION_CHANGED", "PLAYER_ENTERING_WORLD" }) do pcall(f.RegisterEvent, f, e) end
  local wait
  f:SetScript("OnEvent", function()
    T:Invalidate()
    if wait then return end
    wait = true
    C_Timer.After(0.6, function()
      wait = false
      T:Invalidate()
      if GS and GS.db and GS.db.uiTab == "talents" and ns.UI and ns.UI.Refresh then pcall(ns.UI.Refresh, ns.UI) end
    end)
  end)
end)
