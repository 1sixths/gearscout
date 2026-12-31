-- GearScout stat orders: reads "mastery 1200 > int > haste = crit > vers = mastery" (or exact weights), remembers
-- orders per character and account-wide per spec + content, picks the community default (StatData.lua) for your
-- hero talent, and keeps the "My builds" list. Sim.lua asks this file which weights to use.
local ADDON, ns = ...
local O = {}
ns.Orders = O

local fmt, max, min = string.format, math.max, math.min

local ST = { "crit", "haste", "mastery", "vers" }
local LADDER = { 0.60, 0.52, 0.45, 0.38, 0.32, 0.28 } -- secondaries after the main stat, best first
local ABOVE_MAIN = 1.10    -- listed before the main stat (for a target: until it is reached)
local TARGET_PUSH = 0.85   -- a target listed first among the secondaries, until it is reached
local MAX_LEN = 200
O.LADDER, O.ABOVE_MAIN, O.TARGET_PUSH = LADDER, ABOVE_MAIN, TARGET_PUSH

local LABEL = { crit = "Crit", haste = "Haste", mastery = "Mastery", vers = "Vers", str = "Str", agi = "Agi", int = "Int",
  primary = "Main stat" }
O.LABEL = LABEL
local PRIM_LONG = { str = "Strength", agi = "Agility", int = "Intellect" }
local ALIAS = {
  crit = "crit", c = "crit", critical = "crit", ["critical strike"] = "crit", ["crit chance"] = "crit",
  haste = "haste", h = "haste",
  mastery = "mastery", mast = "mastery", m = "mastery",
  vers = "vers", v = "vers", versatility = "vers", versa = "vers",
  str = "str", strength = "str", agi = "agi", agility = "agi", int = "int", intellect = "int", intel = "int",
  main = "primary", ["main stat"] = "primary", primary = "primary", ["primary stat"] = "primary",
}
local PRIM = { str = true, agi = true, int = true }

local function Trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

function O.Comma(n)
  local s = fmt("%d", n)
  local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (out:gsub("^,", ""))
end

---------------------------------------------------------------------------
-- Reading an order. Returns { w = {primary, crit, haste, mastery, vers}, tgt = {stat = {at, w}}, text, notes }
-- or nil and a sentence saying what is wrong.
---------------------------------------------------------------------------
local function StatOf(word, primKey)
  local s = ALIAS[Trim(word):gsub("%s+", " ")]
  if not s then
    local shown = Trim(word)
    if shown == "" then return nil, "There's an empty spot in the order." end
    return nil, fmt("I don't know the stat \"%s\". Use mastery, haste, crit, vers and your main stat.", shown:sub(1, 24))
  end
  if PRIM[s] then
    if primKey and s ~= primKey then
      return nil, fmt("%s isn't this spec's main stat (%s is).", PRIM_LONG[s], PRIM_LONG[primKey] or primKey)
    end
    s = "primary"
  end
  return s
end

local function ParseExact(text, primKey)
  local w, n = {}, 0
  local rest = text:gsub("([%a][%a ]*)%s*[:=]?%s*(%d*%.?%d+)%s*[,;/]?", function(word, num)
    n = n + 1
    w[n] = { word, tonumber(num) }
    return " "
  end)
  if Trim(rest) ~= "" or n == 0 then
    return nil, "I couldn't read that. Try: mastery > haste = crit > vers, or mastery 0.6, haste 0.52, crit 0.5, vers 0.4"
  end
  local out, prim = {}, nil
  for _, e in ipairs(w) do
    local s, err = StatOf(e[1], primKey)
    if not s then return nil, err end
    if out[s] or (s == "primary" and prim) then return nil, fmt("%s is listed twice.", LABEL[s]) end
    if s == "primary" then prim = e[2] else out[s] = e[2] end
  end
  if prim and prim <= 0 then return nil, "Your main stat's weight has to be above 0." end
  local notes, low, any = {}, nil, false
  for _, s in ipairs(ST) do
    if out[s] then
      if out[s] > 10 and not prim then
        return nil, fmt("%s %s looks like a target. Write it with >, like: %s %s > haste > crit > vers", LABEL[s], tostring(out[s]),
          s, tostring(out[s]))
      end
      out[s] = out[s] / (prim or 1)
      if out[s] > 3 then return nil, fmt("%s is more than 3 times your main stat. Weights are compared with main stat = 1.", LABEL[s]) end
      low, any = min(low or out[s], out[s]), true
    end
  end
  if not any then return nil, "List at least one of mastery, haste, crit or vers." end
  local miss, parts = {}, {}
  for _, s in ipairs(ST) do
    if not out[s] then out[s] = low; miss[#miss + 1] = LABEL[s] end
  end
  if #miss > 0 then notes[#notes + 1] = table.concat(miss, " and ") .. " not listed: counted as your lowest" end
  local order = { "crit", "haste", "mastery", "vers" }
  table.sort(order, function(a, b) if out[a] ~= out[b] then return out[a] > out[b] end return a < b end)
  for _, s in ipairs(order) do parts[#parts + 1] = fmt("%s %.2f", LABEL[s], out[s]) end
  out.primary = 1
  return { w = out, tgt = {}, exact = true, text = "Main stat 1.00, " .. table.concat(parts, ", "), notes = notes }
end

function O:Parse(raw, primKey)
  local text = Trim(raw)
  if text == "" then return nil, "Type an order first." end
  if #text > MAX_LEN then return nil, "That's too long." end
  text = text:lower():gsub("|", ""):gsub("\226\137\165", ">"):gsub("\226\137\136", "="):gsub("~", "=")
  text = text:gsub("(%d),(%d%d%d)%f[%D]", "%1%2")
  if text:find("%%") then return nil, "Targets use rating, not %. Example: mastery 1200 > haste > crit > vers" end
  text = text:gsub(">%s*=", ">"):gsub("=%s*>", ">"):gsub(">[>%s]*>", ">")
  if not text:find(">", 1, true) and text:find("%d") then return ParseExact(text, primKey) end

  -- groups of { stat, at }
  local groups, seenPlain, seenTgt, primAt = {}, {}, {}, nil
  for part in (text .. ">"):gmatch("([^>]*)>") do
    local g = {}
    for tok in (part .. "="):gmatch("([^=]*)=") do
      local at
      local word = tok:gsub("[%(%)]", " "):gsub("%d+%.?%d*", function(n) at = at or tonumber(n); return " " end)
      if at then word = (" " .. word .. " "):gsub(" to ", " "):gsub(" until ", " "):gsub(" rating ", " "):gsub(" at ", " ") end
      local s, err = StatOf(word, primKey)
      if not s then return nil, err end
      if s == "primary" then
        if at then return nil, "Your main stat can't have a target." end
        if primAt then return nil, "Your main stat is listed twice." end
        primAt = #groups + 1
      elseif at then
        if at ~= math.floor(at) or at < 50 or at > 20000 then
          return nil, fmt("%s %s isn't a usable target. Targets are rating from your character sheet, like 1200.", LABEL[s], tostring(at))
        end
        if seenTgt[s] then return nil, fmt("%s has two targets.", LABEL[s]) end
        if seenPlain[s] then return nil, fmt("%s is listed before its own target. Put the target first.", LABEL[s]) end
        seenTgt[s] = true
      else
        if seenPlain[s] then return nil, fmt("%s is listed twice. Only a stat with a target can appear again.", LABEL[s]) end
        seenPlain[s] = true
      end
      g[#g + 1] = { s = s, at = at }
    end
    groups[#groups + 1] = g
  end
  local anySec = next(seenPlain) or next(seenTgt)
  if not anySec then return nil, "List at least one of mastery, haste, crit or vers." end

  local w, tgt, level, notes = { primary = 1 }, {}, 0, {}
  local low
  for i, g in ipairs(groups) do
    local allTgt = true
    for _, e in ipairs(g) do if not e.at then allTgt = false end end
    local v
    if primAt and i < primAt then v = ABOVE_MAIN
    elseif primAt and i == primAt then v = 1
    elseif allTgt and level == 0 then v = TARGET_PUSH
    else level = level + 1; v = LADDER[level] or LADDER[#LADDER] end
    for _, e in ipairs(g) do
      if e.at then tgt[e.s] = { at = e.at, w = v }
      elseif e.s ~= "primary" then w[e.s] = v; low = min(low or v, v) end
    end
  end
  local miss = {}
  for _, s in ipairs(ST) do if not w[s] and not tgt[s] then miss[#miss + 1] = s end end
  if #miss > 0 then
    local v = LADDER[level + 1] or LADDER[#LADDER]
    local names = {}
    for i, s in ipairs(miss) do w[s] = v; names[i] = LABEL[s] end
    low = min(low or v, v)
    notes[#notes + 1] = table.concat(names, " and ") .. " not listed: counted last"
  end
  for _, s in ipairs(ST) do
    if tgt[s] and not w[s] then
      w[s] = low or LADDER[1]
      notes[#notes + 1] = LABEL[s] .. " counts as your lowest stat once it's reached"
    end
  end
  local out = {}
  for i, g in ipairs(groups) do
    local t = {}
    for j, e in ipairs(g) do
      local name = (e.s == "primary" and primKey and LABEL[primKey]) or LABEL[e.s]
      t[j] = e.at and (name .. " to " .. O.Comma(e.at)) or name
    end
    out[i] = table.concat(t, " = ")
  end
  return { w = w, tgt = tgt, text = table.concat(out, " > "), notes = notes }
end

---------------------------------------------------------------------------
-- Storage. Keys are "<specID>:st" (raid) and "<specID>:aoe" (dungeons).
---------------------------------------------------------------------------
local function DB() return ns.GS and ns.GS.db or nil end
local function Char()
  local GS = ns.GS
  if GS and type(GS.CharKey) == "function" then return GS.CharKey() end
  return (UnitName and UnitName("player") or "?") .. "-" .. (GetRealmName and GetRealmName() or "?")
end
function O.Key(specID, prof) return tostring(specID) .. ":" .. ((prof == "st") and "st" or "aoe") end
function O.Split(key)
  local id, p = tostring(key or ""):match("^(%d+):(%a+)$")
  return tonumber(id), p
end

local function Store()
  local db = DB()
  if not db then return nil end
  if type(db.statOrders) ~= "table" then db.statOrders = {} end
  local s = db.statOrders
  s.shared = type(s.shared) == "table" and s.shared or {}
  s.chars = type(s.chars) == "table" and s.chars or {}
  return s
end

local function Mine()
  local db = DB()
  if not db then return { on = {}, hero = {}, seen = {} } end
  if type(db.myBuilds) ~= "table" then db.myBuilds = {} end
  local ck = Char()
  local m = db.myBuilds[ck]
  if type(m) ~= "table" then m = {}; db.myBuilds[ck] = m end
  m.on, m.hero, m.seen = m.on or {}, m.hero or {}, m.seen or {}
  return m
end

local function Changed()
  if ns.Sim and ns.Sim.Invalidate then ns.Sim:Invalidate() end
end

-- scope: "char" (this character) or "shared" (every character with this spec)
function O:Saved(specID, prof)
  local s = Store()
  if not s then return nil end
  local key = O.Key(specID, prof)
  local c = s.chars[Char()]
  if c and c[key] then return c[key], "char", s.shared[key] end
  if s.shared[key] then return s.shared[key], "shared" end
  return nil
end

function O:Save(specID, prof, text, scope, primKey)
  local P, err = self:Parse(text, primKey)
  if not P then return nil, err end
  local s = Store()
  if not s or not specID then return nil, "Your spec hasn't loaded yet. Try again in a moment." end
  local key = O.Key(specID, prof)
  text = Trim(text):gsub("|", "")
  if scope == "shared" then
    s.shared[key] = text
    local c = s.chars[Char()]
    if c then c[key] = nil end -- otherwise this character would keep using its older order
  else
    local ck = Char()
    s.chars[ck] = s.chars[ck] or {}
    s.chars[ck][key] = text
  end
  Changed()
  if ns.Tracker and ns.Tracker.AddLog then
    pcall(ns.Tracker.AddLog, ns.Tracker, "stats", fmt("saved %s (%s): %s", key, scope or "char", text))
  end
  return P
end

-- Removes this character's order first; if there is none, the shared one. Returns what was removed.
function O:Reset(specID, prof)
  local s = Store()
  if not s then return nil end
  local key = O.Key(specID, prof)
  local c = s.chars[Char()]
  local what
  if c and c[key] then c[key] = nil; what = "char"
  elseif s.shared[key] then s.shared[key] = nil; what = "shared" end
  if what then Changed() end
  return what
end

---------------------------------------------------------------------------
-- Hero talents
---------------------------------------------------------------------------
local function Entry(specID)
  local SD = ns.StatData
  return SD and SD.specs and SD.specs[specID] or nil
end
O.Entry = function(_, id) return Entry(id) end

local function HeroNames() return ns.StatData and ns.StatData.heroNames or {} end

function O:HeroName(id) return id and HeroNames()[id] or nil end

-- Remember the active hero talent: for the spec, and for raid or dungeon builds when you're inside one.
function O:NoteHero()
  if not DB() then return false end
  local spec = ns.Sim and ns.Sim.CurrentSpecID and ns.Sim:CurrentSpecID()
  if not spec or not (C_ClassTalents and C_ClassTalents.GetActiveHeroTalentSpec) then return false end
  local okH, id = pcall(C_ClassTalents.GetActiveHeroTalentSpec)
  if not okH or type(id) ~= "number" or id == 0 then return false end
  local m, changed = Mine(), false
  local function put(k) if m.seen[k] ~= id then m.seen[k] = id; changed = true end end
  put(tostring(spec))
  if GetInstanceInfo then
    local okI, _, kind = pcall(GetInstanceInfo)
    if okI and kind == "raid" then put(O.Key(spec, "st"))
    elseif okI and (kind == "party" or kind == "scenario") then put(O.Key(spec, "aoe")) end
  end
  return changed
end

-- hero tree id for a build, and how we know: "chosen", "seen here" (in a raid / dungeon), "seen" (last used)
function O:HeroFor(specID, prof)
  local m = Mine()
  local key = O.Key(specID, prof)
  if m.hero[key] then return m.hero[key], "chosen" end
  if m.seen[key] then return m.seen[key], "seen here" end
  if m.seen[tostring(specID)] then return m.seen[tostring(specID)], "seen" end
  return nil
end

-- { id, name } this spec can choose from: the game's list, or the ones the community table names.
function O:HeroList(specID)
  local out, seen = {}, {}
  local function add(id)
    if id and not seen[id] and HeroNames()[id] then seen[id] = true; out[#out + 1] = { id = id, name = HeroNames()[id] } end
  end
  if C_ClassTalents and C_ClassTalents.GetHeroTalentSpecsForClassSpec then
    local ok, ids = pcall(C_ClassTalents.GetHeroTalentSpecsForClassSpec, nil, specID)
    if ok and type(ids) == "table" then for _, id in ipairs(ids) do add(id) end end
  end
  if #out == 0 then
    local e = Entry(specID)
    for id, name in pairs(HeroNames()) do if e and e.heroes and e.heroes[name] then add(id) end end
  end
  table.sort(out, function(a, b) return a.id < b.id end)
  return out
end

function O:SetHero(specID, prof, id)
  Mine().hero[O.Key(specID, prof)] = id
  Changed()
end

function O:CycleHero(specID, prof)
  local list = self:HeroList(specID)
  if #list == 0 then return end
  local cur, idx = Mine().hero[O.Key(specID, prof)], 0
  for i, h in ipairs(list) do if h.id == cur then idx = i end end
  local nxt = list[idx + 1]
  self:SetHero(specID, prof, nxt and nxt.id or nil) -- past the last one = automatic again
end

---------------------------------------------------------------------------
-- Which weights to use
---------------------------------------------------------------------------
local parsed = {}
local function Cached(text, primKey)
  local k = tostring(primKey) .. "|" .. text
  if parsed[k] == nil then parsed[k] = O:Parse(text, primKey) or false end
  return parsed[k] or nil
end

-- variant nil = what you use; "base" = ignore your own orders; "hero:<Name>" = that hero's community order.
-- Returns { P, src = "char" | "shared" | "community", raw, hero, heroId, heroHow, heroOrder }, or nil (use SpecData).
function O:Resolve(specID, prof, primKey, variant)
  if not specID then return nil end
  prof = (prof == "st") and "st" or "aoe"
  if not variant then
    local text, scope = self:Saved(specID, prof)
    local P = text and Cached(text, primKey)
    if P then return { P = P, src = scope, raw = text } end
  end
  local e = Entry(specID)
  if not e then return nil end
  local id, how, name
  if variant and variant:sub(1, 5) == "hero:" then name = variant:sub(6)
  else
    id, how = self:HeroFor(specID, prof)
    name = self:HeroName(id)
  end
  local h = name and e.heroes and e.heroes[name]
  local set = h or e.default
  local text = set and (set[prof] or set.st or set.aoe)
  local P = text and Cached(text, primKey)
  if not P then return nil end
  return { P = P, src = "community", raw = text, hero = name, heroId = id, heroHow = how, heroOrder = h and true or false }
end

-- One or two lines for the planner: what is in use and where it comes from.
function O:Status(specID, prof, primKey)
  local r = self:Resolve(specID, prof, primKey)
  if not r then return "Built-in weights", "No community order for this spec yet." end
  local tail
  if r.src == "char" then tail = "Your order, saved for this character."
  elseif r.src == "shared" then tail = "Your order, saved for all your characters."
  else
    local e = Entry(specID)
    local names, seen = {}, {}
    for _, u in ipairs(e.sources or {}) do
      local n = u:find("method.gg", 1, true) and "Method" or u:find("icy%-veins") and "Icy Veins" or u:find("archon.gg", 1, true) and "Archon"
      if n and not seen[n] then seen[n] = true; names[#names + 1] = n end
    end
    tail = "Community order" .. (r.heroOrder and (" for " .. r.hero) or "") .. (#names > 0 and (" from " .. table.concat(names, " and ")) or "")
      .. (e.checked and (", checked " .. e.checked) or "") .. "." .. (e.agree == false and " Sources differ on this one." or "")
  end
  if #r.P.notes > 0 and r.src ~= "community" then tail = tail .. " " .. table.concat(r.P.notes, ". ") .. "." end
  return r.P.text, tail
end

---------------------------------------------------------------------------
-- My builds
---------------------------------------------------------------------------
function O:IsTracked(specID, prof) return Mine().on[O.Key(specID, prof)] and true or false end
function O:Track(specID, prof, on)
  local m, key = Mine(), O.Key(specID, prof)
  m.on[key] = on and true or nil
  if not on and m.main == key then m.main = nil end
  if on and not m.main then m.main = key end -- the first build you tick is your main one
  Changed()
end
function O:Main() return Mine().main end
function O:SetMain(specID, prof)
  local m, key = Mine(), O.Key(specID, prof)
  if m.main == key then m.main = nil else m.main = key; m.on[key] = true end
  Changed()
end
-- sorted list of { key, specID, prof, main }
function O:Tracked()
  local m, out = Mine(), {}
  for key in pairs(m.on) do
    local id, p = O.Split(key)
    if id and p then out[#out + 1] = { key = key, specID = id, prof = p, main = m.main == key } end
  end
  table.sort(out, function(a, b)
    if a.main ~= b.main then return a.main end
    if a.specID ~= b.specID then return a.specID < b.specID end
    return a.prof > b.prof -- raid first
  end)
  return out
end

---------------------------------------------------------------------------
-- Events: notice hero talent changes
---------------------------------------------------------------------------
pcall(function()
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "TRAIT_CONFIG_UPDATED", "ACTIVE_TALENT_GROUP_CHANGED",
    "PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_COMBAT_CONFIG_CHANGED" }) do pcall(f.RegisterEvent, f, e) end
  local wait
  f:SetScript("OnEvent", function()
    if wait then return end
    wait = true
    C_Timer.After(1.5, function()
      wait = false
      local ok, changed = pcall(O.NoteHero, O)
      if ok and changed then Changed() end
    end)
  end)
end)
