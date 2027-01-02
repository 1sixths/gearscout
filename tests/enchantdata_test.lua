-- Checks every entry in EnchantData.lua, and that picks follow the stat orders for all specs.
local pass, bad = 0, 0
local function ok(c, m) if c then pass = pass + 1 else bad = bad + 1; print("FAIL " .. m) end end
local ns = { GS = {} }
C_Item = { GetItemInfoInstant = function() return 1, "", "", "INVTYPE_WEAPON", 0, 2, 7 end }
for _, f in ipairs({ "StatData", "EnchantData", "Enchants" }) do assert(loadfile("../GearScout/" .. f .. ".lua"))("GearScout", ns) end
local D, E = ns.EnchantData, ns.Enchants
local STAT = { crit = true, haste = true, mastery = true, vers = true }
local function str(s) return type(s) == "string" and #s > 3 and not s:find("^Enchant ") end
local function names(v) if type(v) == "table" then return str(v.st or v.aoe) and (not v.off or str(v.off)) end return v == nil or str(v) end
ok(D.updated:match("^%d%d%d%d%-%d%d%-%d%d$"), "date")
local ids, pairsSeen = {}, {}
for _, g in ipairs(D.gems) do
  ok(type(g.id) == "number" and not ids[g.id] and str(g.name), "gem id and name " .. tostring(g.name)); ids[g.id] = true
  ok(STAT[g.main] and g.a > 0 and (g.second == nil) == (g.b == nil) and (not g.second or STAT[g.second] and g.second ~= g.main), "gem stats " .. g.name)
  local k = g.main .. ">" .. (g.second or "-"); ok(not pairsSeen[k], "one gem per pair " .. k); pairsSeen[k] = true
end
local dia = {}; for id, n in pairs(D.diamonds) do ok(not ids[id] and n:find("Diamond$"), "diamond " .. id); dia[n] = true end
for s in pairs(STAT) do
  ok(D.rings[s] and str(D.rings[s].name) and D.rings[s].amt > 0, "ring " .. s)
  for s2 in pairs(STAT) do ok(s == s2 or pairsSeen[s .. ">" .. s2], "gem for " .. s .. " and " .. s2) end
end
for _, k in ipairs({ "str", "agi", "int" }) do ok(str(D.chest[k]) and str(D.legs[k]), "chest and legs " .. k) end
ok(str(D.helm) and str(D.shoulder) and str(D.boots), "helm, shoulder, boots")
for id, s in pairs(ns.StatData.specs) do
  local e = D.specs[id]
  ok(e, "spec " .. id)
  if e then
    ok(e.weapon and names(e.weapon) and dia[e.diamond], "weapon and diamond " .. id)
    ok(names(e.ring) and names(e.chest) and names(e.legs), "other picks " .. id)
    ok(not e.ring or D.specialRings[e.ring.st], "special ring described " .. id)
    ok(e.src and e.src:find("^https://") and e.checked, "source " .. id)
    ok(s.class ~= "DEATHKNIGHT" or e.weapon.st:find("^Rune of"), "runes for Death Knights " .. id)
  end
end
for id in pairs(D.specs) do ok(ns.StatData.specs[id], "known spec " .. id) end
-- picks
local g = E:Gem({ haste = 0.6, crit = 0.52, vers = 0.45, mastery = 0.38 })
ok(g.name == "Flawless Deadly Peridot" and g.stats.haste == 16 and g.stats.crit == 7, "haste > crit: " .. g.name)
ok(E:Pick("weapon", 16, 251, "st", "str", nil, false) == "Rune of Razorice" and E:Pick("weapon", 17, 251, "st", "str", nil, false) == "Rune of the Fallen Crusader", "Frost DK, two weapons")
ok(E:Pick("weapon", 16, 251, "st", "str", nil, true) == "Rune of the Fallen Crusader", "Frost DK, two-hander")
ok(E:Pick("ring", 11, 71, "st", "str", { text = "x" }):find("Eyes of the Eagle") and E:Pick("ring", 11, 73, "st", "str", { text = "x" }) == "x", "special ring or stat ring")
if bad > 0 then os.exit(1) end
print("all passed (" .. pass .. ")")
