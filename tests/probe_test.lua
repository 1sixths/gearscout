local now = 0
local timers = {}
function GetTime() return now end
function time() return 1 end
C_Timer = { After = function(_, fn) timers[#timers+1] = fn end }
local handler
function CreateFrame() local f = {}; function f:RegisterEvent() end; function f:RegisterUnitEvent() end
  function f:SetScript(_, fn) handler = fn end; return f end
function UnitName() return "Sam" end
function GetRealmName() return "Realm" end
function UnitGUID() return "Player-1" end
function GetSpecialization() return 1 end
function GetSpecializationRole() return "DAMAGER" end
function IsInInstance() return false, "none" end
issecretvalue = function(v) return v == "SECRET" end
Enum = { DamageMeterSessionType = { Current = 1 }, DamageMeterType = { DamageDone = 0 } }
local amount = 100000
C_DamageMeter = { GetCombatSessionFromType = function()
  return { durationSeconds = 20, totalAmount = amount, combatSources = {
    { name = "Other", sourceGUID = "Player-2", totalAmount = 5, isLocalPlayer = false },
    { name = "Sam", sourceGUID = "Player-1", totalAmount = amount, isLocalPlayer = true, classFilename = "SECRET" } } } end }
local logs = {}
local ns = { GS = { db = {} }, Tracker = { IsLogging = function() return true end, AddLog = function(_, k, t) logs[#logs+1] = t end } }
assert(loadfile("../GearScout/Probe.lua"))("GearScout", ns)
local function fight(dps)
  amount = dps * 20
  handler(nil, "PLAYER_REGEN_DISABLED")
  for i = 1, 10 do now = now + 1.5; handler(nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "x", 100 + i) end
  now = now + 5
  handler(nil, "PLAYER_REGEN_ENABLED")
  for _, fn in ipairs(timers) do fn() end; timers = {}
end
fight(1000)
assert(ns.Probe:OwnDPS() == nil, "needs 3 fights")
fight(3000); fight(2000)
local d, n = ns.Probe:OwnDPS("DAMAGER")
assert(d == 2000 and n == 3, tostring(d))
print(logs[1])
assert(logs[1]:find("your dps 1000") and logs[1]:find("classFilename"), "log")
print("probe ok")
