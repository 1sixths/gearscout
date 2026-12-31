-- Checks every community stat order in StatData.lua. The weekly update must keep this green.
local ns = {}
local function load(f) assert(loadfile("../GearScout/" .. f .. ".lua"))("GearScout", ns) end
load("SpecData1"); load("SpecData2"); load("SpecData3"); load("StatData"); load("StatOrders")
local n = 0
local function ok(c, m) if not c then error("FAIL: " .. m, 2) end n = n + 1 end
local SD, O = ns.StatData, ns.Orders
local function date(s, m) ok(type(s) == "string" and s:match("^20%d%d%-[01]%d%-[0-3]%d$"), m .. ": date YYYY-MM-DD") end
date(SD.updated, "updated")
ok(type(SD.patch) == "string" and SD.patch:match("^%d+%.%d+"), "patch")
local names, count = {}, 0
for id, name in pairs(SD.heroNames) do ok(type(id) == "number" and not names[name], "hero name used once: " .. tostring(name)); names[name] = true end
local PRIM = {}
for _, d in pairs(ns.SpecData) do PRIM[d.class .. ":" .. d.name] = d.primary end
local function check(where, text, prim)
  ok(type(text) == "string", where .. ": is text")
  local P, err = O:Parse(text, prim)
  ok(P, where .. ": " .. tostring(err))
  ok(not P.exact, where .. ": an order, not weights")
  ok(text:sub(1, 3) == prim, where .. ": starts with the main stat")
  for _, s in ipairs({ "crit", "haste", "mastery", "vers" }) do
    local plain = 0
    for part in text:gmatch("[^>=]+") do if part:match("^%s*(.-)%s*$") == s then plain = plain + 1 end end
    ok(plain == 1, where .. ": " .. s .. " listed once without a target")
  end
  for s, t in pairs(P.tgt) do ok(t.at >= 200 and t.at <= 5000, where .. ": " .. s .. " target looks like rating") end
end
for id, e in pairs(SD.specs) do
  count = count + 1
  local w = tostring(e.class) .. " " .. tostring(e.name)
  local prim = PRIM[tostring(e.class) .. ":" .. tostring(e.name)]
  ok(type(id) == "number" and prim, w .. ": known spec")
  if ns.SpecData[id] then ok(ns.SpecData[id].name == e.name and ns.SpecData[id].class == e.class, w .. ": spec ID matches") end
  date(e.checked, w)
  ok(e.checked <= SD.updated, w .. ": checked after updated")
  ok(type(e.agree) == "boolean", w .. ": agree")
  ok(type(e.sources) == "table" and #e.sources >= 1, w .. ": has a source")
  for _, u in ipairs(e.sources) do ok(u:match("^https://"), w .. ": source is a link") end
  if e.rec then
    ok(e.rec.st or e.rec.aoe, w .. ": rec names a hero talent")
    for _, k in ipairs({ "st", "aoe" }) do ok(e.rec[k] == nil or names[e.rec[k]], w .. ": rec " .. k .. " is a hero talent name") end
    date(e.rec.checked, w .. " rec"); ok(type(e.rec.src) == "string" and e.rec.src:match("^https://"), w .. ": rec source")
  end
  check(w .. " default st", e.default.st, prim); check(w .. " default aoe", e.default.aoe, prim)
  for h, o in pairs(e.heroes or {}) do
    ok(names[h], w .. ": hero talent name " .. tostring(h))
    check(w .. " " .. h .. " st", o.st, prim); check(w .. " " .. h .. " aoe", o.aoe, prim)
  end
end
ok(count == 40, "all 40 specs present (" .. count .. ")")
print("all passed (" .. n .. ")")
