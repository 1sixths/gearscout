-- Checks TrinketData.lua (made by tools/update_trinkets.py) and TrinketTiers.lua (edited by hand / weekly).
local ns = {}
local function load(f) assert(loadfile("../GearScout/" .. f .. ".lua"))("GearScout", ns) end
load("StatData"); load("TrinketData"); load("TrinketTiers"); load("Trinkets")
local n = 0
local function ok(c, m) if not c then error("FAIL: " .. m, 2) end n = n + 1 end
local T, D, G = ns.Trinkets, ns.TrinketData, ns.TrinketTiers
for _, u in ipairs({ D.updated, G.updated }) do ok(u:match("^20%d%d%-[01]%d%-[0-3]%d$"), "date") end
local sims, tiers = 0, 0
for id, s in pairs(ns.StatData.specs) do
  for _, p in ipairs({ "st", "aoe" }) do
    local k = T:Kind(id, p)
    ok(k, s.class .. " " .. s.name .. " " .. p .. ": has sims or a ranking")
    ok(T:Source(id, p), "source")
    if k == "sim" then sims = sims + 1 else tiers = tiers + 1 end
  end
end
for id, s in pairs(D.specs) do
  ok(ns.StatData.specs[id], "sim spec exists: " .. id)
  for _, p in ipairs({ "st", "aoe" }) do
    if s[p] then
      local c = 0
      for item, pts in s[p]:gmatch("(%d+):([^;]+)") do
        c = c + 1
        local last = 0
        for il, pct in pts:gmatch("(%d+)=(%-?[%d%.]+)") do
          ok(tonumber(il) > last and tonumber(pct) > -3 and tonumber(pct) < 40, id .. " " .. item .. " " .. il)
          last = tonumber(il)
        end
      end
      ok(c >= 40, id .. " " .. p .. ": enough trinkets (" .. c .. ")")
      ok(T:Average(300, id, p) > 0.5, "average")
    end
  end
end
for id, s in pairs(G.specs) do
  ok(ns.StatData.specs[id] and s.src:match("^https://"), "tier spec and source " .. id)
  for _, p in ipairs({ "st", "aoe" }) do
    local seen = {}
    for tier, ids in pairs(s[p] or {}) do
      ok(T.RANK[tier], "tier letter " .. tier)
      for _, i in ipairs(ids) do ok(type(i) == "number" and not seen[i], id .. ": " .. i .. " listed once"); seen[i] = true end
    end
  end
  ok(s.st, "raid list")
end
-- reading: known numbers from the chart of 2026-12-30 would go stale, so only shapes are checked here
local a, b = T:Rate(250214, nil, 292, 262, "st"), T:Rate(250214, nil, 330, 262, "st")
ok(a and b and b.pct > a.pct and not a.far, "higher item level is worth more")
local g, asp = T:Rate(270603, nil, 315, 262, "st"), T:Rate(1, "Venomous Aspirant's Insignia of Alacrity", 259, 262, "st")
ok(g and asp and asp.pct < g.pct and asp.far, "Aspirant's uses the Gladiator's sim, scaled down and marked approximate")
ok(T:Rate(1, "Unknown Rock", 300, 262, "st") == nil and T:Rate(250214, nil, 292, 264, "st").tier, "unknown trinket: nil; healer: a tier")
print("all passed (" .. n .. "), sims " .. sims .. ", rankings " .. tiers)
