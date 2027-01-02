-- GearScout enchants and gems (ns.Enchants): what a worn piece is missing and what to put on it.
-- Gems and ring enchants follow the stat order in use. Weapon enchants, diamonds and special rings come from
-- EnchantData.lua.
local ADDON, ns = ...
local GS = ns.GS
local E = {}
ns.Enchants = E
local max, fmt = math.max, string.format

local STATS = { "crit", "haste", "mastery", "vers" }
local LABEL = { crit = "crit", haste = "haste", mastery = "mastery", vers = "vers" }
local ORDER = { 16, 17, 5, 7, 11, 12, 1, 3, 8, 2, 15, 9, 10, 6, 13, 14 } -- biggest gains first
local KIND = { [1] = "helm", [3] = "shoulder", [5] = "chest", [7] = "legs", [8] = "boots", [11] = "ring", [12] = "ring",
  [16] = "weapon", [17] = "weapon" }
-- rough worth of each enchant next to a ring enchant; helm, shoulder and boots are mostly leech, speed or avoidance
local SHARE = { weapon = 2, chest = 1, legs = 1.5, ring = 1, helm = 0.25, shoulder = 0.25, boots = 0.25 }

local function Data() return ns.EnchantData or {} end

---------------------------------------------------------------------------
-- Reading item links: "item:itemID:enchantID:gem1:gem2:gem3:gem4:..."
---------------------------------------------------------------------------
-- { enchant = id or nil, gems = { itemID, ... } (filled sockets only) }
function E:Read(link)
  local out = { gems = {} }
  local body = type(link) == "string" and link:match("item:([%-%d:]+)")
  if not body then return out end
  local i = 0
  for v in (body .. ":"):gmatch("([^:]*):") do
    i = i + 1
    local n = tonumber(v)
    if i == 2 and n and n > 0 then out.enchant = n end
    if i >= 3 and i <= 6 and n and n > 0 then out.gems[#out.gems + 1] = n end
    if i >= 6 then break end
  end
  return out
end

-- Sockets on an item (filled or empty), and how many are filled.
function E:Sockets(link)
  local filled = #self:Read(link).gems
  local n
  if C_Item and C_Item.GetItemNumSockets then
    local ok, r = pcall(C_Item.GetItemNumSockets, link)
    if ok and type(r) == "number" then n = r end
  end
  if not n and C_Item and C_Item.GetItemStats then
    local ok, st = pcall(C_Item.GetItemStats, link)
    n = 0
    for k, v in pairs(ok and type(st) == "table" and st or {}) do
      if type(k) == "string" and k:find("^EMPTY_SOCKET_") and type(v) == "number" then n = n + v end
    end
  end
  return max(n or 0, filled), filled
end

-- Can this item take an enchant in this slot? Shields and held off hands can't.
function E:Kind(slot, link)
  local kind = KIND[slot]
  if slot == 17 and kind then
    local ok, _, _, _, _, _, classID = pcall(C_Item.GetItemInfoInstant, link)
    if not ok or classID ~= 2 then return nil end
  end
  return kind
end

---------------------------------------------------------------------------
-- Picks
---------------------------------------------------------------------------
-- What one more point of each stat is worth: a target's weight applies until you reach it.
local function Weights(w, tgt, rating)
  local out = {}
  for _, s in ipairs(STATS) do
    local t = tgt and tgt[s]
    out[s] = t and (rating and rating[s] or 0) < t.at and t.w or w[s] or 0
  end
  return out
end

-- Best ordinary gem for these weights, with its stats: { name, id, stats = { haste = 16, crit = 7 }, text }
function E:Gem(w, tgt, rating)
  local W = Weights(w, tgt, rating)
  local best, bv
  for _, g in ipairs(Data().gems or {}) do
    local v = (W[g.main] or 0) * (g.a or 0) + (g.second and (W[g.second] or 0) * (g.b or 0) or 0)
    if not best or v > bv then best, bv = g, v end
  end
  if not best then return nil end
  local st = { [best.main] = best.a or 0 }
  if best.second then st[best.second] = (st[best.second] or 0) + (best.b or 0) end
  return { name = best.name, id = best.id, stats = st,
    text = fmt("%s (%s%s)", best.name, LABEL[best.main], best.second and " and " .. LABEL[best.second] or "") }
end

function E:Ring(w, tgt, rating)
  local W = Weights(w, tgt, rating)
  local best, bv
  for _, s in ipairs(STATS) do
    local r = Data().rings and Data().rings[s]
    local v = r and (r.amt or 0) * W[s]
    if r and (not best or v > bv) then best, bv = { name = r.name, stats = { [s] = r.amt or 0 }, text = fmt("%s (%s)", r.name, LABEL[s]) }, v end
  end
  return best
end

local function ByProfile(v, prof)
  if type(v) ~= "table" then return v end
  return v[prof] or v.st or v.aoe
end

-- Enchant to put on a slot kind: text or nil.
-- twoHand: the weapon is a two-hander (Frost Death Knight runes depend on it).
function E:Pick(kind, slot, specID, prof, primKey, ring, twoHand)
  local D = Data()
  local sp = D.specs and D.specs[specID] or {}
  if kind == "weapon" then
    if twoHand and sp.weapon and sp.weapon.two then return sp.weapon.two end
    return slot == 17 and sp.weapon and ByProfile(sp.weapon.off, prof) or ByProfile(sp.weapon, prof)
  elseif kind == "ring" then
    local special = ByProfile(sp.ring, prof)
    if special then return special .. " (guide pick)" end
    return ring and ring.text
  elseif kind == "chest" or kind == "legs" then
    return ByProfile(sp[kind], prof) or D[kind] and D[kind][primKey]
  end
  return D[kind]
end

---------------------------------------------------------------------------
-- What's missing
---------------------------------------------------------------------------
-- Does a swap lose an enchant or gems? "re-enchant", "re-gem", "re-enchant and re-gem" or nil.
function E:Redo(slot, from, to)
  if not from or not to then return nil end
  local a, b = self:Read(from), self:Read(to)
  local ench = a.enchant and not b.enchant and self:Kind(slot, to)
  local total, filled = self:Sockets(to)
  local gem = #a.gems > 0 and total > filled
  return ench and gem and "re-enchant and re-gem" or ench and "re-enchant" or gem and "re-gem" or nil
end

-- Pieces with no enchant or an empty socket. A worn piece Best gear replaces is skipped; its replacement is listed.
-- { { slot, name, inBags, kind (enchant missing), sockets (empty) }, ... }
function E:Missing()
  local S = ns.Sim
  local out, swap = {}, {}
  for _, b in ipairs(S:ChosenBagItems()) do swap[b.slot] = b end
  local diamond = false
  for _, slot in ipairs(ORDER) do
    local b = swap[slot]
    local link = b and b.link or (S:KeepsSlot(slot) and GetInventoryItemLink("player", slot)) or nil
    if link then
      local r = self:Read(link)
      for _, id in ipairs(r.gems) do if (Data().diamonds or {})[id] then diamond = true end end
      local kind = not r.enchant and self:Kind(slot, link) or nil
      local total, filled = self:Sockets(link)
      if kind or total > filled then
        out[#out + 1] = { slot = slot, link = link, name = b and b.name, inBags = b and b.bag ~= nil or false, kind = kind,
          sockets = total - filled }
      end
    end
  end
  return out, diamond
end

local function TwoHand(link)
  local ok, _, _, _, loc = pcall(C_Item.GetItemInfoInstant, link)
  return ok and loc == "INVTYPE_2HWEAPON"
end

function GS:AddFinishGearTask(tasks)
  local S = ns.Sim
  if not S or not S.Ready or not S:Ready() or not ns.EnchantData then return end
  local list, diamond = E:Missing()
  if #list == 0 then return end
  local specID, prof = S:PlanBuild()
  local gem, ring = S:GemAndRing(specID, prof)
  local sp = Data().specs and Data().specs[specID] or {}
  local steps, pct, nE, nG = {}, 0, 0, 0
  local ringPct = ring and S:StatsPct(ring.stats, specID, prof) or 0
  local gemPct = gem and S:StatsPct(gem.stats, specID, prof) or 0
  for _, m in ipairs(list) do
    local where = (S.SLOT_NAME[m.slot] or "Item") .. (m.inBags and m.name and fmt(" (%s, in bags)", m.name) or "")
    if m.kind then
      nE = nE + 1
      pct = pct + ringPct * (SHARE[m.kind] or 1)
      local pick = E:Pick(m.kind, m.slot, specID, prof, S:PrimKey(specID), ring, TwoHand(m.link))
      steps[#steps + 1] = fmt("%s: no enchant. %s", where, pick and "Use " .. pick or "Any current enchant helps")
    end
    if m.sockets > 0 then
      nG = nG + m.sockets
      pct = pct + gemPct * m.sockets
      local left, use = m.sockets, {}
      if not diamond and sp.diamond then
        use[1], diamond, left = sp.diamond .. " (only one)", true, left - 1
      end
      if left > 0 and gem then use[#use + 1] = (left > 1 and left .. "x " or "") .. gem.text end
      steps[#steps + 1] = fmt("%s: %s. %s", where, m.sockets > 1 and m.sockets .. " empty sockets" or "empty socket",
        #use > 0 and "Use " .. table.concat(use, " and ") or "Any gem helps")
    end
  end
  steps[#steps + 1] = "To save gold, use the cheaper quality of the same enchant or gem."
  local what = {}
  if nE > 0 then what[1] = fmt("%d enchant%s", nE, nE == 1 and "" or "s") end
  if nG > 0 then what[#what + 1] = fmt("%d gem%s", nG, nG == 1 and "" or "s") end
  local per = S:IlvlPct(specID, prof)
  local t = { id = "finish_gear", cat = "vault", title = "Finish your gear: add " .. table.concat(what, " and "),
    mins = 5, value = max(0.01, per > 0 and pct / per or 0), solo = true, approx = true, steps = steps, detail = steps[1],
    notes = { "The gain is the stats shown as average item levels (estimate). It doesn't raise your item level." } }
  t.eff = t.value / (t.mins / 60)
  tasks[#tasks + 1] = t
end
