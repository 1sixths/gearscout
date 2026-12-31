-- GearScout special-effect estimator: reads the Equip:/Use: lines of an item tooltip, merges them with
-- ns.EffectData (rppm, icd, duration, cooldown, kind...), and turns them into an AVERAGE stat gain and an
-- extra "% of your output". An ESTIMATE only. Every WoW API call is wrapped; nothing here should throw.
local ADDON, ns = ...
local Effects = {}
ns.Effects = Effects

local min, max, floor, fmt = math.min, math.max, math.floor, string.format

local DEFAULT_RPPM, DEFAULT_ONUSE_EFF = 2.0, 0.85

local function try(fn, ...)
  if type(fn) ~= "function" then return nil end
  local r = { pcall(fn, ...) }
  if not r[1] then return nil end
  return unpack(r, 2)
end

local function Strip(s)
  s = tostring(s or "")
  s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[%w_:]+:", ""):gsub("|r", ""):gsub("|n", " ")
  return s
end

local function StartsWith(s, prefix)
  if not prefix or prefix == "" then return false end
  return s:sub(1, #prefix):lower() == prefix:lower()
end

local function Data() return type(ns.EffectData) == "table" and ns.EffectData or nil end

---------------------------------------------------------------------------
-- Text parsing
---------------------------------------------------------------------------
-- (longest first so "primary stat" and "critical strike" win over shorter words)
local STAT_WORDS = {
  { "primary stat", "primary" }, { "critical strike", "crit" }, { "intellect", "int" }, { "agility", "agi" },
  { "strength", "str" }, { "versatility", "vers" }, { "mastery", "mastery" }, { "haste", "haste" }, { "crit", "crit" },
}
local TIME_WORDS = { sec = true, secs = true, second = true, seconds = true, min = true, mins = true, minute = true,
  minutes = true, yd = true, yds = true, yard = true, yards = true, times = true, stacks = true, charges = true,
  target = true, targets = true, ["hr"] = true }

-- "1,234,567" -> "1234567"
local function Decomma(text)
  local prev
  repeat
    prev = text
    text = text:gsub("(%d),(%d%d%d)", "%1%2")
  until text == prev
  return text
end

local function Num(s) return tonumber(s) end

local function FirstWord(s)
  return s:match("^%s*(%a+)")
end

-- every "<number> <stat word>" or "<stat word> [rating] by <number>" in `lower`
local function FindStats(lower)
  local out = {}
  local i = 1
  while true do
    local s, e, n = lower:find("(%d+%.?%d*)", i)
    if not s then break end
    i = e + 1
    local after = lower:sub(e + 1, e + 40)
    if after:sub(1, 1) ~= "%" then
      for _, w in ipairs(STAT_WORDS) do
        if after:find("^%s*" .. w[1]) then
          out[#out + 1] = { stat = w[2], amount = Num(n) }
          break
        end
      end
    end
  end
  if #out == 0 then
    local seen = {}
    for _, w in ipairs(STAT_WORDS) do
      local n = lower:match(w[1] .. "%s+[%a ]-by%s+(%d+%.?%d*)") or lower:match(w[1] .. "%s+by%s+(%d+%.?%d*)")
      if n and not seen[w[2]] then
        seen[w[2]] = true
        out[#out + 1] = { stat = w[2], amount = Num(n) }
      end
    end
  end
  return out
end

-- "... increasing your Intellect by 59 and your ally's Primary Stat by 15 for 12 sec": drop the ally half
-- (we only value what you get yourself), keeping a trailing "for N sec" duration.
local ALLY_MARKS = { "and your ally", "and your allies", "and an ally's", "and allies'", "and your party", "and their " }
local function StripAlly(lower)
  for _, m in ipairs(ALLY_MARKS) do
    local s = lower:find(m, 1, true)
    if s then
      local rest = lower:sub(s)
      local cut = #rest + 1
      local f = rest:find("%sfor%s+%d")
      if f and f < cut then cut = f end
      local d = rest:find("%.%s") or rest:find("%.$")
      if d and d < cut then cut = d end
      lower = lower:sub(1, s - 1) .. rest:sub(cut)
    end
  end
  return lower
end

local function FindDamage(lower, from)
  local i = from or 1
  while true do
    local s, e, n = lower:find("(%d+%.?%d*)", i)
    if not s then return nil end
    i = e + 1
    local after = lower:sub(e + 1, e + 50)
    if after:sub(1, 1) ~= "%" then
      local mid = after:match("^%s*([%a ]-)damage")
      if mid and #mid <= 28 and not TIME_WORDS[FirstWord(mid) or ""] then return Num(n), e + 1 end
    end
  end
end

local function FindHeal(lower)
  local i = 1
  while true do
    local s, e, n = lower:find("(%d+%.?%d*)", i)
    if not s then break end
    i = e + 1
    local after = lower:sub(e + 1, e + 40)
    if after:sub(1, 1) ~= "%" then
      local mid = after:match("^%s*([%a ]-)healing") or after:match("^%s*([%a ]-)health")
      if mid and #mid <= 20 and not TIME_WORDS[FirstWord(mid) or ""] then return Num(n) end
    end
  end
  local n, unit = lower:match("heal%a*[%a ]-for%s+(%d+%.?%d*)%s*(%a*)")
  if n and not TIME_WORDS[unit or ""] then return Num(n) end
  return nil
end

-- first plain number that is not a percentage, duration or count (used when data overrides the kind)
local function FindAnyAmount(lower)
  local i = 1
  while true do
    local s, e, n = lower:find("(%d+%.?%d*)", i)
    if not s then return nil end
    i = e + 1
    local after = lower:sub(e + 1, e + 12)
    local w = FirstWord(after)
    if after:sub(1, 1) ~= "%" and not (w and TIME_WORDS[w]) and tonumber(n) >= 10 then return Num(n) end
  end
end

local function FindAbsorb(lower)
  if not lower:find("absorb") then return nil end
  return Num(lower:match("(%d+%.?%d*)%s+[%a ]-absorb") or lower:match("absorb%a*[%a ]-(%d+%.?%d*)")) or 0
end

local function ToSeconds(n, unit)
  n = tonumber(n)
  if not n then return nil end
  unit = (unit or ""):lower()
  if unit:find("^min") then return n * 60 end
  if unit:find("^h") then return n * 3600 end
  return n
end

local function FindDuration(lower)
  local n, unit = lower:match("for%s+(%d+%.?%d*)%s+(%a+)")
  if n and (unit:find("^sec") or unit:find("^min") or unit:find("^hr")) then return ToSeconds(n, unit) end
  n, unit = lower:match("lasts?%s+(%d+%.?%d*)%s+(%a+)")
  if n and (unit:find("^sec") or unit:find("^min")) then return ToSeconds(n, unit) end
  return nil
end

local function ParseCooldownText(cap)
  local total
  local m = cap:match("([%d%.]+)%s*min")
  local s = cap:match("([%d%.]+)%s*sec")
  local h = cap:match("([%d%.]+)%s*h")
  if h then total = (total or 0) + tonumber(h) * 3600 end
  if m then total = (total or 0) + tonumber(m) * 60 end
  if s then total = (total or 0) + tonumber(s) end
  return total
end

local function FindCooldown(lower)
  local cap = lower:match("%(([^%)]-)cooldown%)")
  return cap and ParseCooldownText(cap) or nil
end

local function FindStacks(lower)
  if not lower:find("stack") then return nil end
  local n = lower:match("stack%a*[^%d]-(%d+)") or lower:match("(%d+)%s+stacks") or lower:match("maximum of (%d+)")
  n = tonumber(n)
  if n and n > 1 then return n end
  return nil
end

-- "You are embraced by the Light, increasing Mastery by 95. Your spells can call a beam ... 166 Mastery": the first
-- sentence is always on, the rest is a proc. Returns the always-on stats and the text that is left.
local CONDITIONS = { "chance", "for %d", "while", "when", "%f[%a]can%f[%A]", "each", "every", "stack", "up to", "after",
  "until", "%f[%a]if%f[%A]", "during", "damage", "heal", "absorb", "ally", "allies" }
local function SplitAlwaysOn(text)
  local rest, stats = {}, {}
  for sentence in (text:gsub("[\r\n]+", "\1"):gsub("%.%s+", ".\1") .. "\1"):gmatch("([^\1]*)\1") do
    local lower = Decomma(sentence:lower())
    local plain = lower:find("%d") ~= nil
    for _, c in ipairs(CONDITIONS) do if lower:find(c) then plain = false end end
    local found = plain and FindStats(lower) or {}
    if #found > 0 then for _, st in ipairs(found) do stats[#stats + 1] = st end
    elseif sentence:find("%S") then rest[#rest + 1] = sentence end
  end
  return stats, table.concat(rest, " ")
end

-- one tooltip paragraph -> zero or more effects
local function ParseText(trigger, text)
  local always = {}
  if trigger == "equip" then
    local stats, rest = SplitAlwaysOn(text)
    if #stats > 0 and rest:find("%d") then
      for _, st in ipairs(stats) do
        always[#always + 1] = { trigger = trigger, kind = "stat_proc", stat = st.stat, amount = st.amount, always = true, text = text }
      end
      text = rest
    end
  end
  local lower = StripAlly(Decomma(text:lower()))
  local common = {
    trigger = trigger, duration = FindDuration(lower), cooldown = FindCooldown(lower), stacks = FindStacks(lower),
    chance = lower:find("chance") and true or false, text = text, altAmount = FindAnyAmount(lower),
  }
  local function mk(t)
    local e = {}
    for k, v in pairs(common) do e[k] = v end
    for k, v in pairs(t) do e[k] = v end
    return e
  end
  local list = {}
  local dmg, dmgEnd = FindDamage(lower)
  local heal = FindHeal(lower)
  common.dmg2 = dmg and FindDamage(lower, dmgEnd) or nil
  local absorb = FindAbsorb(lower)
  for _, st in ipairs(FindStats(lower)) do
    list[#list + 1] = mk({ kind = (trigger == "use") and "stat_use" or "stat_proc", stat = st.stat, amount = st.amount })
  end
  if dmg then list[#list + 1] = mk({ kind = (trigger == "use") and "damage_use" or "damage_proc", amount = dmg }) end
  if heal then list[#list + 1] = mk({ kind = (trigger == "use") and "heal_use" or "heal_proc", amount = heal }) end
  if absorb then list[#list + 1] = mk({ kind = "defensive", amount = absorb }) end
  if #list == 0 then
    local kind = "defensive"
    if lower:find("damage taken") or lower:find("armor") or lower:find("avoidance") or lower:find("stamina") then
      list[1] = mk({ kind = kind })
    else
      list[1] = mk({ kind = "unknown", unparsed = true })
    end
  end
  for _, e in ipairs(always) do list[#list + 1] = e end
  return list
end

-- Parse tooltip data ({ lines = { { leftText = ... } } }) into a list of effects.
function Effects:ParseData(data)
  local out = {}
  if type(data) ~= "table" or type(data.lines) ~= "table" then return out end
  local fEquip = ITEM_SPELL_TRIGGER_ONEQUIP or "Equip:"
  local fUse = ITEM_SPELL_TRIGGER_ONUSE or "Use:"
  local fProc = ITEM_SPELL_TRIGGER_ONPROC or "Chance on hit:"
  local lastUse
  for _, line in ipairs(data.lines) do
    local text = line and Strip(line.leftText)
    if text and ns.Sim and ns.Sim.IsPvPLine and ns.Sim.IsPvPLine(text) then text = nil end -- PvP only
    if text and text ~= "" then
      local trigger, body
      if StartsWith(text, fEquip) then trigger, body = "equip", text:sub(#fEquip + 1)
      elseif StartsWith(text, fUse) then trigger, body = "use", text:sub(#fUse + 1)
      elseif StartsWith(text, fProc) then trigger, body = "equip", "chance " .. text:sub(#fProc + 1) end
      if trigger then
        local effs = ParseText(trigger, (body:gsub("^%s+", "")))
        for _, e in ipairs(effs) do out[#out + 1] = e end
        lastUse = (trigger == "use") and effs or nil
      elseif lastUse and text:sub(1, 1) == "(" and text:lower():find("cooldown") then
        local cd = FindCooldown(text:lower())
        for _, e in ipairs(lastUse) do e.cooldown = e.cooldown or cd end
        lastUse = nil
      else
        lastUse = nil
      end
    end
  end
  return out
end

-- Parse an item link by reading its tooltip.
function Effects:Parse(link)
  if type(link) ~= "string" then return {} end
  local data
  if C_TooltipInfo and C_TooltipInfo.GetHyperlink then data = try(C_TooltipInfo.GetHyperlink, link) end
  return self:ParseData(data)
end

---------------------------------------------------------------------------
-- Merge with ns.EffectData
---------------------------------------------------------------------------
function Effects:Lookup(itemID, name)
  local D = Data()
  local items = D and D.items
  if type(items) ~= "table" then return nil end
  local d = (itemID and items[itemID]) or (name and items[name]) or nil
  if not d and name then
    for _, f in ipairs(D.families or {}) do if name:find(f.match, 1, true) then return f end end
  end
  return d
end

local function KindCategory(kind)
  return type(kind) == "string" and kind:match("^(%a+)_") or kind
end

local function ApplyEntry(e, d)
  if e.always then return end
  if d.kind and d.kind ~= "mixed" then
    local cat0, cat1 = KindCategory(e.kind), KindCategory(d.kind)
    e.kind = d.kind
    if d.kind:find("_use$") then e.trigger = "use" elseif d.kind:find("_proc$") then e.trigger = "equip" end
    if cat0 ~= cat1 then
      e.amount = e.amount or e.altAmount
      e.unparsed = nil
    end
  end
  if d.hits2 and e.dmg2 and e.amount and not e.counted2 then
    e.amount, e.counted2 = e.amount + e.dmg2 * d.hits2, true
  end
  if d.stat then e.stat = d.stat; e.unparsed = nil end
  for _, k in ipairs({ "rppm", "icd", "duration", "cooldown", "stacks" }) do
    if d[k] ~= nil then e[k] = d[k] end
  end
  if d.rppm or d.icd then e.chance = true end
  e.dataNote = d.note
end

local ASSUMED_DURATION = 10

-- Why an effect cannot be valued (nil = it can). Reasons are short and shown to the player.
local function Incomplete(e)
  local D = Data()
  local cat = KindCategory(e.kind)
  if e.unparsed or e.kind == "unknown" then return "unrecognised effect text" end
  if cat == "defensive" then return nil end
  if not e.amount or e.amount <= 0 then return "effect size not shown" end
  if cat == "stat" then
    if not e.stat then return "effect stat not shown" end
    if e.trigger == "use" and not ((e.cooldown or 0) > 0) then return "cooldown not shown" end
    return nil
  elseif cat == "damage" or cat == "heal" then
    if e.trigger == "use" and not ((e.cooldown or 0) > 0) then return "cooldown not shown" end
    if not (D ~= nil and type(D.dpsBaseline) == "table") then return "no damage baseline data" end
    return nil
  end
  return "unrecognised effect text"
end
Effects.Incomplete = function(_, e) return Incomplete(e) end

local function Complete(e) return Incomplete(e) == nil end

-- Analyse tooltip lines (+ data entry) for one item. input = { lines|data, itemID, name }
-- Returns { effects, entry, ok } where ok means every effect can be valued.
function Effects:Analyze(input)
  input = input or {}
  local data = input.data or (input.lines and { lines = input.lines }) or nil
  local effs = self:ParseData(data)
  local entry = self:Lookup(input.itemID, input.name)
  if entry then
    local used
    for _, e in ipairs(effs) do
      local k = entry.kind
      local match = (k == nil) or k == "mixed" or k == "defensive" or (e.trigger == "use") == (k:find("_use$") ~= nil)
      if match then ApplyEntry(e, entry); used = true end
    end
    if not used and effs[1] then ApplyEntry(effs[1], entry) end
  end
  for _, e in ipairs(effs) do
    e.passive = e.always or e.trigger == "equip" and not e.chance and not e.duration and KindCategory(e.kind) == "stat" and not e.rppm
      and not e.icd and true or false
  end
  -- no Equip/Use/Chance-on-hit text at all: a normal item, nothing to value
  local ok, issues, seen = true, {}, {}
  for _, e in ipairs(effs) do
    local why = Incomplete(e)
    if why then
      ok = false
      if not seen[why] then seen[why] = true; issues[#issues + 1] = why end
    end
  end
  return { effects = effs, entry = entry, ok = ok, none = (#effs == 0), issues = issues, itemID = input.itemID,
    name = input.name }
end

-- Convenience: analyse a link (reads its tooltip).
function Effects:AnalyzeLink(link)
  if type(link) ~= "string" then return nil end
  local data = C_TooltipInfo and C_TooltipInfo.GetHyperlink and try(C_TooltipInfo.GetHyperlink, link)
  local ok, id = pcall(C_Item.GetItemInfoInstant, link)
  local name = link:match("%[(.-)%]")
  return self:Analyze({ data = data, itemID = ok and id or nil, name = name })
end

---------------------------------------------------------------------------
-- Estimation
---------------------------------------------------------------------------
-- Hook for a later build: the player's own measured damage/healing per second (nil for now).
function Effects:OwnOutput(role)
  local Sim = ns.Sim
  if Sim and type(Sim.OwnDPS) == "function" then
    local v = try(Sim.OwnDPS, Sim, role)
    if type(v) == "number" and v > 0 then return v end
  end
  return nil
end

-- baseline output per second for a role at an item level: own measurement, else the data table
function Effects:Baseline(role, avgIlvl)
  local own = self:OwnOutput(role)
  if own then return own, false end
  local D = Data()
  local t = D and type(D.dpsBaseline) == "table" and D.dpsBaseline[role or "DAMAGER"]
  if type(t) ~= "table" then return nil end
  local pts = {}
  for k, v in pairs(t) do
    if type(k) == "number" and type(v) == "number" then pts[#pts + 1] = { k, v } end
  end
  if #pts == 0 then return nil end
  table.sort(pts, function(a, b) return a[1] < b[1] end)
  local x = tonumber(avgIlvl) or pts[1][1]
  if x <= pts[1][1] then return pts[1][2], true end
  if x >= pts[#pts][1] then return pts[#pts][2], true end
  for i = 2, #pts do
    local a, b = pts[i - 1], pts[i]
    if x <= b[1] then
      return a[2] + (b[2] - a[2]) * (x - a[1]) / (b[1] - a[1]), true
    end
  end
  return pts[#pts][2], true
end

local CONF_RANK = { low = 1, medium = 2, high = 3 }
local CONF_NAME = { "low", "medium", "high" }

-- an = result of Analyze; opts = { primKey = "int", role = "DAMAGER", avgIlvl = 300 }
-- Returns { statAvg = { int=.., haste=.. }, extraPct = n, reasons = { ... }, confidence = "low" } or nil.
function Effects:Estimate(an, opts)
  if type(an) ~= "table" or not an.ok then return nil end
  opts = opts or {}
  local D = Data() or {}
  local primKey = opts.primKey or "int"
  local role = opts.role or "DAMAGER"
  local defRppm = tonumber(D.defaultRppm) or DEFAULT_RPPM
  local useEff = tonumber(D.onUseEfficiency) or DEFAULT_ONUSE_EFF
  local statAvg, extra = {}, 0
  local reasons, seen = {}, {}
  local rank = 3
  local function reason(r, r2)
    if not seen[r] then seen[r] = true; reasons[#reasons + 1] = r end
    if r2 then rank = min(rank, r2) end
  end
  local entryRank = an.entry and CONF_RANK[an.entry.confidence or ""] or nil
  if entryRank then rank = min(rank, entryRank) else rank = min(rank, 2) end

  for _, e in ipairs(an.effects) do
    local cat = KindCategory(e.kind)
    if cat == "defensive" then
      reason("defensive effect not counted")
    elseif cat == "stat" then
      local uptime
      local dur = e.duration
      if not e.passive and not (dur and dur > 0) then dur = ASSUMED_DURATION; reason("assumed duration", 1) end
      if e.trigger == "use" then
        uptime = min(1, dur / e.cooldown) * useEff
      elseif e.passive then
        uptime = 1
      else
        local ppm = e.rppm
        if not ppm then ppm = defRppm; reason("assumed proc rate", 1) end
        if e.icd and e.icd > 0 then ppm = min(ppm, 60 / e.icd) end
        if e.icd and e.icd >= dur then uptime = min(1, ppm / 60 * dur) -- can't overlap itself
        else uptime = 1 - math.exp(-ppm / 60 * dur) end -- a proc while it's already up only refreshes it
      end
      local factor = 1
      if e.stacks and e.stacks > 1 then
        factor = (e.stacks + 1) / 2
        reason("assumed stack average", 2)
      end
      local stat = e.stat
      if stat == "primary" then stat = primKey end
      statAvg[stat] = (statAvg[stat] or 0) + e.amount * uptime * factor
    elseif cat == "damage" or cat == "heal" then
      local wantRole = (cat == "heal") and "HEALER" or nil
      if cat == "heal" and role ~= "HEALER" then
        reason("healing effect not counted for this role")
      elseif cat == "damage" and role == "HEALER" then
        reason("damage effect not counted for healers")
      else
        local ppm
        if e.trigger == "use" then
          ppm = 60 / e.cooldown * useEff
        else
          ppm = e.rppm
          if not ppm then ppm = defRppm; reason("assumed proc rate", 1) end
          if e.icd and e.icd > 0 then ppm = min(ppm, 60 / e.icd) end
        end
        local base, rough = self:Baseline(wantRole or role, opts.avgIlvl)
        if not base or base <= 0 then return nil end
        if rough then
          reason(cat == "heal" and "rough healing baseline" or "rough damage baseline", 2)
        else
          reason(cat == "heal" and "your healing from recent fights" or "your damage from recent fights")
        end
        extra = extra + e.amount * ppm / 60 / base * 100
      end
    else
      return nil
    end
  end
  return { statAvg = statAvg, extraPct = extra, reasons = reasons, confidence = CONF_NAME[rank] or "low" }
end

---------------------------------------------------------------------------
-- Printing (/gsc effects)
---------------------------------------------------------------------------
local function Dur(s)
  if not s then return "?" end
  if s >= 60 and s % 60 == 0 then return fmt("%dm", s / 60) end
  return fmt("%gs", floor(s * 10 + 0.5) / 10)
end

function Effects:Describe(an)
  local out = {}
  if not an then return { "no tooltip data" } end
  if #an.effects == 0 then out[1] = "no Equip:/Use: effects found: a normal item, valued by its stats" end
  for _, e in ipairs(an.effects) do
    local bits = { e.trigger, e.kind or "?" }
    if e.stat then bits[#bits + 1] = e.stat end
    if e.amount then bits[#bits + 1] = fmt("%g", e.amount) end
    if e.duration then bits[#bits + 1] = "for " .. Dur(e.duration) end
    if e.cooldown then bits[#bits + 1] = "cd " .. Dur(e.cooldown) end
    if e.rppm then bits[#bits + 1] = "rppm " .. e.rppm end
    if e.icd then bits[#bits + 1] = "icd " .. Dur(e.icd) end
    if e.stacks then bits[#bits + 1] = "stacks " .. e.stacks end
    if e.chance then bits[#bits + 1] = "chance" end
    if e.passive then bits[#bits + 1] = "passive" end
    if e.unparsed or not Complete(e) then bits[#bits + 1] = "(incomplete)" end
    out[#out + 1] = table.concat(bits, " ")
  end
  if an.none then
    out[#out + 1] = "nothing to value (no special effect)"
  elseif an.ok then
    out[#out + 1] = "valued as an estimate"
  else
    out[#out + 1] = "cannot be valued: check yourself (" .. table.concat(an.issues or { "unknown reason" }, ", ") .. ")"
  end
  if an.entry then out[#out + 1] = "data: " .. tostring(an.entry.name or an.name or "?") .. " (" .. tostring(an.entry.confidence or "?") .. ")" end
  return out
end

function Effects:DescribeEstimate(est)
  if not est then return "no estimate" end
  local parts = {}
  for _, k in ipairs({ "int", "agi", "str", "crit", "haste", "mastery", "vers" }) do
    if est.statAvg[k] and est.statAvg[k] > 0 then parts[#parts + 1] = fmt("%s +%.0f", k, est.statAvg[k]) end
  end
  parts[#parts + 1] = fmt("extra %+.2f%%", est.extraPct or 0)
  return table.concat(parts, ", ") .. " [" .. table.concat(est.reasons, ", ") .. "] confidence " .. tostring(est.confidence)
end
