-- GearScout playstyle probe: while the Testing log is on, records after each fight what Midnight
-- lets an addon read (your casts, active time, the built-in damage meter). Nothing here changes
-- recommendations yet; it tells us whether "simulate how you play" is possible.
local ADDON, ns = ...
local fmt = string.format

local function Logging() return ns.Tracker and ns.Tracker.IsLogging and ns.Tracker:IsLogging() end
local function Log(text) if ns.Tracker and ns.Tracker.AddLog then ns.Tracker:AddLog("probe", text) end end
local function Secret(v) return issecretvalue and v ~= nil and issecretvalue(v) or false end

local fight = nil -- { start, casts, secretCasts, spells = {} }

local function DamageMeterCheck()
  local DM = C_DamageMeter
  if not DM then return "no C_DamageMeter" end
  local parts = {}
  local okT, sessType = pcall(function() return Enum.DamageMeterSessionType.Current end)
  local okM, metric = pcall(function() return Enum.DamageMeterType.DamageDone end)
  if not (okT and okM) then return "damage meter enums missing" end
  local ok, session = pcall(DM.GetCombatSessionFromType, sessType, metric)
  if not ok then return "GetCombatSessionFromType error: " .. tostring(session) end
  if type(session) ~= "table" then return "session=" .. type(session) end
  local n, secret, keys = 0, 0, {}
  for k, v in pairs(session) do
    n = n + 1
    if Secret(v) then secret = secret + 1 end
    if #keys < 8 then keys[#keys + 1] = tostring(k) end
  end
  parts[#parts + 1] = fmt("session fields=%d secret=%d keys=%s", n, secret, table.concat(keys, ","))
  local src = session.combatSources or session.sources
  if type(src) == "table" and src[1] then
    local me = src[1]
    local f, s = 0, 0
    for _, v in pairs(me) do f = f + 1; if Secret(v) then s = s + 1 end end
    parts[#parts + 1] = fmt("source1 fields=%d secret=%d", f, s)
  end
  return table.concat(parts, "; ")
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
pcall(frame.RegisterUnitEvent, frame, "UNIT_SPELLCAST_SUCCEEDED", "player")

frame:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_REGEN_DISABLED" then
    if Logging() then fight = { start = GetTime(), casts = 0, secretCasts = 0, spells = {} } end
  elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
    if fight then
      local _, _, spellID = ...
      fight.casts = fight.casts + 1
      if Secret(spellID) then
        fight.secretCasts = fight.secretCasts + 1
      elseif spellID then
        fight.spells[spellID] = (fight.spells[spellID] or 0) + 1
      end
    end
  elseif event == "PLAYER_REGEN_ENABLED" then
    local f = fight
    fight = nil
    if not f or not Logging() then return end
    local dur = GetTime() - f.start
    if dur < 3 then return end
    local _, itype = IsInInstance()
    local distinct = 0
    for _ in pairs(f.spells) do distinct = distinct + 1 end
    local active = math.min(1, f.casts * 1.2 / dur) -- rough: ~1.2s per cast incl. GCD
    -- Read the meter a moment after combat, when values may no longer be secret.
    C_Timer.After(1, function()
      Log(fmt("fight %.0fs in %s: casts=%d (secret %d, %d spells), est. active %.0f%%; meter: %s",
        dur, itype or "world", f.casts, f.secretCasts, distinct, active * 100, DamageMeterCheck()))
    end)
  end
end)
