-- GearScout trinket ratings: Bloodmallet sims first (TrinketData.lua), guide rankings for specs without sims
-- (TrinketTiers.lua). Sim.lua falls back to its own rough guess when neither knows a trinket.
local ADDON, ns = ...
local T = {}
ns.Trinkets = T

local ILVL_GROWTH = 1.0105
local FAR = 15 -- item levels past the simmed range before a number is called approximate
local RANK = { S = 6, A = 5, B = 4, C = 3, D = 2, F = 1 }
T.RANK = RANK

local simCache, tierCache = {}, {}

-- "250214:292=5.63,341=8.12;..." -> { [250214] = { { 292, 5.63 }, { 341, 8.12 } } }
local function ParseSims(text)
  local out = {}
  for id, pts in tostring(text or ""):gmatch("(%d+):([^;]+)") do
    local list = {}
    for il, pct in pts:gmatch("(%d+)=(%-?[%d%.]+)") do list[#list + 1] = { tonumber(il), tonumber(pct) } end
    if #list > 0 then out[tonumber(id)] = list end
  end
  return out
end

-- sims for a spec + content; second result true when dungeons only have the one-target chart
local function Sims(specID, prof)
  local D = ns.TrinketData
  local s = D and D.specs and D.specs[specID]
  if not s then return nil end
  local one = prof ~= "st" and not s.aoe
  local key = specID .. ((prof == "st" or one) and ":st" or ":aoe")
  if not simCache[key] then simCache[key] = ParseSims((prof == "st" or one) and s.st or s.aoe) end
  return simCache[key], one
end

local function Tiers(specID, prof)
  local D = ns.TrinketTiers
  local s = D and D.specs and D.specs[specID]
  if not s then return nil end
  local use = (prof ~= "st" and s.aoe) and "aoe" or "st"
  local key = specID .. ":" .. use
  if not tierCache[key] then
    local out = {}
    for tier, ids in pairs(s[use]) do for _, id in ipairs(ids) do out[id] = tier end end
    tierCache[key] = out
  end
  return tierCache[key]
end

local function At(points, ilvl)
  local a, b = points[1], points[#points]
  if ilvl <= a[1] then return a[2] * ILVL_GROWTH ^ (ilvl - a[1]), a[1] - ilvl > FAR end
  if ilvl >= b[1] then return b[2] * ILVL_GROWTH ^ (ilvl - b[1]), ilvl - b[1] > FAR end
  for i = 2, #points do
    local p, q = points[i - 1], points[i]
    if ilvl <= q[1] then return p[2] + (q[2] - p[2]) * (ilvl - p[1]) / (q[1] - p[1]), false end
  end
  return b[2], false
end

-- "sim", "tier" or nil: what this spec has ratings from
function T:Kind(specID, prof)
  if Sims(specID, prof) then return "sim" end
  if Tiers(specID, prof) then return "tier" end
  return nil
end

-- Aspirant's PvP trinkets use the sims of the Gladiator's one with the same ending.
local function IdOf(itemID, name)
  local D = ns.TrinketData
  local tail = name and (name:match("Aspirant's (.+)$") or name:match("Combatant's (.+)$"))
  return tail and D and D.pvp and D.pvp[tail] or itemID
end

-- { pct, far, oneTarget } from sims, { tier, rank } from a guide, or nil when this trinket isn't in either.
function T:Rate(itemID, name, ilvl, specID, prof)
  local id = IdOf(itemID, name)
  local sims, one = Sims(specID, prof)
  if sims then
    local p = sims[id]
    if not p then return nil end
    local pct, far = At(p, ilvl or p[1][1])
    return { pct = pct, far = far, oneTarget = one }
  end
  local tiers = Tiers(specID, prof)
  local t = tiers and tiers[id]
  return t and { tier = t, rank = RANK[t] } or nil
end

-- What a middling trinket of this item level is worth to a simmed spec: stands in for trinkets without a sim, so
-- totals stay on one scale. Never used to pick a trinket.
local avg = {}
function T:Average(ilvl, specID, prof)
  local sims = Sims(specID, prof)
  if not sims then return nil end
  local key = specID .. ":" .. tostring(prof) .. ":" .. math.floor(ilvl + 0.5)
  if not avg[key] then
    local sum, n = 0, 0
    for _, p in pairs(sims) do sum = sum + At(p, ilvl); n = n + 1 end
    avg[key] = n > 0 and sum / n or 0
  end
  return avg[key]
end

-- "Bloodmallet sims, 2026-12-30" / "Icy Veins ranking"
function T:Source(specID, prof)
  local kind = self:Kind(specID, prof)
  if kind == "sim" then
    local _, one = Sims(specID, prof)
    return "Bloodmallet sims, " .. tostring(ns.TrinketData.specs[specID].date) .. (one and " (one target only)" or "")
  elseif kind == "tier" then
    local u = ns.TrinketTiers.specs[specID].src or ""
    return (u:find("method.gg", 1, true) and "Method" or "Icy Veins") .. " ranking"
  end
end

function T:Reset() simCache, tierCache, avg = {}, {}, {} end
