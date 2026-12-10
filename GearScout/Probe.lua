-- GearScout playstyle probe. After each fight it reads what Midnight lets an addon see:
-- your casts (spell IDs and timing) and the built-in damage meter. Two uses:
--  * Your own damage per second from recent fights feeds damage-proc estimates in the sim.
--  * With the Testing log on, a detailed line per fight helps Sam see what is readable.
local ADDON, ns = ...
local fmt = string.format

local Probe = {}
ns.Probe = Probe

local MAX_FIGHTS = 15   -- recent fights kept per character
local MIN_FIGHT = 12    -- seconds; shorter fights are too noisy for DPS
local GAP_CAP = 2.5     -- a gap longer than this between casts counts as idle time beyond it

local function Logging() return ns.Tracker and ns.Tracker.IsLogging and ns.Tracker:IsLogging() end
local function Log(text) if ns.Tracker and ns.Tracker.AddLog then ns.Tracker:AddLog("probe", text) end end
local function Secret(v) return issecretvalue and v ~= nil and issecretvalue(v) or false end
local function Num(v) if v == nil or Secret(v) then return nil end return tonumber(v) end

local fight = nil -- { start, casts, secretCasts, spells = {}, times = {} }

local function CharKey()
  local n, r = UnitName("player"), GetRealmName and GetRealmName() or ""
  return (n or "?") .. "-" .. (r or "")
end

local function Role()
  local spec = GetSpecialization and GetSpecialization()
  local role = spec and GetSpecializationRole and GetSpecializationRole(spec)
  return role or "DAMAGER"
end

local function Store()
  local db = ns.GS and ns.GS.db
  if not db then return nil end
  db.probeByChar = db.probeByChar or {}
  local k = CharKey()
  db.probeByChar[k] = db.probeByChar[k] or {}
  return db.probeByChar[k]
end

-- Active time from cast timestamps: each gap counts up to GAP_CAP seconds.
local function ActiveFrac(times, dur)
  if #times == 0 or dur <= 0 then return 0 end
  local active = GAP_CAP -- the first cast's GCD
  for i = 2, #times do
    local gap = times[i] - times[i - 1]
    active = active + math.min(gap, GAP_CAP)
  end
  return math.min(1, active / dur)
end

local function MeterSession()
  local DM = C_DamageMeter
  if not DM or not DM.GetCombatSessionFromType then return nil, "no C_DamageMeter" end
  local okT, sessType = pcall(function() return Enum.DamageMeterSessionType.Current end)
  local okM, metric = pcall(function() return Enum.DamageMeterType.DamageDone end)
  if not (okT and okM and sessType and metric) then return nil, "damage meter enums missing" end
  local ok, session = pcall(DM.GetCombatSessionFromType, sessType, metric)
  if not ok then return nil, "GetCombatSessionFromType error: " .. tostring(session) end
  if type(session) ~= "table" then return nil, "session=" .. type(session) end
  return session, nil, sessType, metric
end

-- Lists field names, marking secret ones with *.
local function Fields(t)
  local names, secret = {}, {}
  for k, v in pairs(t) do
    if Secret(v) then secret[#secret + 1] = tostring(k) else names[#names + 1] = tostring(k) end
  end
  table.sort(names); table.sort(secret)
  return names, secret
end

local function IsMe(src)
  if Num(src.isLocalPlayer) == 1 or src.isLocalPlayer == true then return true end
  local guid = UnitGUID and UnitGUID("player")
  for _, k in ipairs({ "sourceGUID", "guid", "playerGUID" }) do
    local v = src[k]
    if v ~= nil and not Secret(v) and v == guid then return true end
  end
  local name = UnitName("player")
  local v = src.name
  if v ~= nil and not Secret(v) and (v == name or (type(v) == "string" and v:match("^[^-]+") == name)) then return true end
  return false
end

local function SourceAmount(src)
  for _, k in ipairs({ "totalAmount", "amount", "total" }) do
    local v = Num(src[k])
    if v then return v end
  end
end

-- Returns own damage and the session duration, plus a description for the log.
local function ReadMeter()
  local session, err, sessType, metric = MeterSession()
  if not session then return nil, nil, err end
  local parts = {}
  local names, secret = Fields(session)
  parts[#parts + 1] = fmt("session readable=[%s] secret=[%s]", table.concat(names, ","), table.concat(secret, ","))
  local dur = Num(session.durationSeconds) or Num(session.duration)
  local src = session.combatSources or session.sources
  local mine, myAmount
  if type(src) == "table" then
    for _, s in ipairs(src) do
      if type(s) == "table" and IsMe(s) then mine = s; break end
    end
    if not mine and #src == 1 and type(src[1]) == "table" then mine = src[1] end -- solo
  end
  if mine then
    local n2, s2 = Fields(mine)
    parts[#parts + 1] = fmt("me readable=[%s] secret=[%s]", table.concat(n2, ","), table.concat(s2, ","))
    myAmount = SourceAmount(mine)
    -- Per-spell breakdown: try the source-detail call if this client has it.
    local DM = C_DamageMeter
    local fn = DM and (DM.GetCombatSessionSourceFromType or DM.GetCombatSessionSource)
    if fn then
      local guid = mine.sourceGUID or (UnitGUID and UnitGUID("player"))
      local ok, detail = pcall(fn, sessType, metric, guid)
      if ok and type(detail) == "table" then
        local spells = detail.combatSpells or detail.spells
        local nsp, sec = 0, 0
        if type(spells) == "table" then
          for _, sp in pairs(spells) do
            nsp = nsp + 1
            if type(sp) == "table" then
              for _, v in pairs(sp) do if Secret(v) then sec = sec + 1; break end end
            end
          end
        end
        local dn, ds = Fields(detail)
        parts[#parts + 1] = fmt("spells=%d (secret in %d); detail readable=[%s] secret=[%s]",
          nsp, sec, table.concat(dn, ","), table.concat(ds, ","))
      else
        parts[#parts + 1] = "spell detail: " .. (ok and type(detail) or ("error " .. tostring(detail)))
      end
    else
      local fns = {}
      for k, v in pairs(DM or {}) do if type(v) == "function" then fns[#fns + 1] = k end end
      table.sort(fns)
      parts[#parts + 1] = "no spell-detail call; C_DamageMeter has: " .. table.concat(fns, ",")
    end
  else
    parts[#parts + 1] = "could not find you in the meter"
  end
  return myAmount, dur, table.concat(parts, "; ")
end

local function Record(dps, dur, itype)
  local st = Store()
  if not st then return end
  st.fights = st.fights or {}
  table.insert(st.fights, { dps = dps, dur = dur, role = Role(), spec = GetSpecialization and GetSpecialization() or 0,
    inst = itype or "none", t = time and time() or 0 })
  while #st.fights > MAX_FIGHTS do table.remove(st.fights, 1) end
end

-- Median of your recent damage per second for this spec (role kept for older callers).
-- Returns dps, number of fights used; nil if fewer than 3 usable fights.
function Probe:OwnDPS(role)
  local st = Store()
  if not (st and st.fights) then return nil, 0 end
  local spec = GetSpecialization and GetSpecialization() or 0
  local vals = {}
  for _, f in ipairs(st.fights) do
    if f.dps and f.dps > 0 and (f.spec == spec) and (not role or f.role == role) then vals[#vals + 1] = f.dps end
  end
  if #vals < 3 then return nil, #vals end
  table.sort(vals)
  local m = #vals
  local med = (m % 2 == 1) and vals[(m + 1) / 2] or (vals[m / 2] + vals[m / 2 + 1]) / 2
  return med, m
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
pcall(frame.RegisterUnitEvent, frame, "UNIT_SPELLCAST_SUCCEEDED", "player")

frame:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_REGEN_DISABLED" then
    fight = { start = GetTime(), casts = 0, secretCasts = 0, spells = {}, times = {} }
  elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
    if fight then
      local _, _, spellID = ...
      fight.casts = fight.casts + 1
      fight.times[#fight.times + 1] = GetTime()
      if Secret(spellID) then
        fight.secretCasts = fight.secretCasts + 1
      elseif spellID then
        fight.spells[spellID] = (fight.spells[spellID] or 0) + 1
      end
    end
  elseif event == "PLAYER_REGEN_ENABLED" then
    local f = fight
    fight = nil
    if not f then return end
    local dur = GetTime() - f.start
    if dur < 3 then return end
    local _, itype = IsInInstance()
    local active = ActiveFrac(f.times, dur)
    -- Read the meter a moment after combat, when values may no longer be secret.
    C_Timer.After(1, function()
      local ok, amount, mdur, desc = pcall(ReadMeter)
      if not ok then desc = "meter error: " .. tostring(amount); amount = nil end
      local useDur = (mdur and mdur > 0) and mdur or dur
      local dps = amount and useDur > 0 and amount / useDur or nil
      if dps and useDur >= MIN_FIGHT then Record(dps, useDur, itype) end
      if Logging() then
        local distinct = 0
        for _ in pairs(f.spells) do distinct = distinct + 1 end
        Log(fmt("fight %.0fs in %s: casts=%d (secret %d, %d spells), active %.0f%%, your dps %s; %s",
          dur, itype or "world", f.casts, f.secretCasts, distinct, active * 100,
          dps and fmt("%.0f", dps) or "?", desc or ""))
      end
    end)
  end
end)
