-- GearScout crests: reads each equipped item's upgrade track, works out which crests you can
-- still use this week, and values crest rewards in avg-ilvl terms for YOUR remaining upgrades.
local ADDON, ns = ...
local GS = ns.GS
local max, min, floor, fmt = math.max, math.min, math.floor, string.format

local INV_SLOTS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17 }
local TWO_HAND = { INVTYPE_2HWEAPON = true, INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true }

-- "Upgrade Level: Champion 3/6" (uses the client's localized format when available)
local UPGRADE_PATTERN
do
  local f = ITEM_UPGRADE_TOOLTIP_FORMAT_STRING or "Upgrade Level: %s %d/%d"
  f = f:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
  UPGRADE_PATTERN = f:gsub("%%s", "(.-)"):gsub("%%d", "(%%d+)")
end

local function ReadTrack(slot)
  if not C_TooltipInfo or not C_TooltipInfo.GetInventoryItem then return nil end
  local ok, data = pcall(C_TooltipInfo.GetInventoryItem, "player", slot)
  if not ok or not data or not data.lines then return nil end
  for _, line in ipairs(data.lines) do
    local text = line.leftText
    if text then
      local track, cur, top = text:match(UPGRADE_PATTERN)
      if track then return track, tonumber(cur), tonumber(top) end
    end
  end
end

local function CrestData() return ns.Data.crests end

function GS:ScanCrests()
  local C = CrestData()
  self.crest = { upgrades = {}, held = {}, room = {}, needs = {}, ready = {} }
  if not C then return end
  local st = self.crest

  -- holdings and remaining earnable room per crest type
  for _, ct in ipairs(C.types) do
    local q, room = 0, math.huge
    local info = ct.currencyID and C_CurrencyInfo.GetCurrencyInfo(ct.currencyID)
    if not info and ct.name then
      local id = self:CurrencyID(ct.name)
      info = id and C_CurrencyInfo.GetCurrencyInfo(id)
    end
    if info then
      q = info.quantity or 0
      if (info.maxQuantity or 0) > 0 then
        local earned = info.useTotalEarnedForMaxQty and (info.totalEarned or 0) or q
        room = max(0, info.maxQuantity - earned)
      end
    end
    st.held[ct.key], st.room[ct.key], st.needs[ct.key] = q, room, {}
  end

  -- every remaining rank upgrade on equipped gear
  local mh = GetInventoryItemLink("player", 16)
  local twoHand = mh and not GetInventoryItemLink("player", 17)
    and TWO_HAND[select(4, C_Item.GetItemInfoInstant(mh)) or ""]
  for _, slot in ipairs(INV_SLOTS) do
    local track, cur, top = ReadTrack(slot)
    local tdef = track and C.tracks[track]
    if tdef and cur and top and cur < top then
      local weight = (slot == 16 and twoHand) and 2 or 1
      for r = cur + 1, top do
        local crest = tdef.crestForRank and tdef.crestForRank[r]
        local gain = (tdef.ilvls[r] or 0) - (tdef.ilvls[r - 1] or 0)
        if crest and st.needs[crest] and gain > 0 then
          local up = { slot = slot, rank = r, track = track, crest = crest, gain = gain * weight }
          st.upgrades[#st.upgrades + 1] = up
          table.insert(st.needs[crest], up)
        end
      end
    end
  end

  -- order each crest's needs by best gain first; held crests fund the first ones
  local cost = C.costPerRank or 20
  for key, list in pairs(st.needs) do
    table.sort(list, function(a, b) return a.gain > b.gain end)
    local affordable = floor((st.held[key] or 0) / cost)
    local ready = { n = 0, gain = 0 }
    for i = 1, min(affordable, #list) do
      ready.n = ready.n + 1
      ready.gain = ready.gain + list[i].gain
    end
    st.ready[key] = ready
  end
end

-- Summed slot gain from earning `amount` more crests of a type (beyond what you hold),
-- limited by the remaining cap. Partial upgrades count proportionally.
function GS:CrestGain(key, amount)
  local st, C = self.crest, CrestData()
  if not st or not C or not st.needs[key] or not amount or amount <= 0 then return 0 end
  local cost = C.costPerRank or 20
  amount = min(amount, st.room[key] or amount)
  local list = st.needs[key]
  local start = (st.held[key] or 0) / cost -- upgrades already funded
  local stop = start + amount / cost
  local gain = 0
  for i = 1, #list do
    local lo, hi = i - 1, i
    local overlap = min(hi, stop) - max(lo, start)
    if overlap > 0 then gain = gain + overlap * list[i].gain end
  end
  return gain
end

-- Look up the crest reward for a task source: kind = delve|prey|heroic|m0|keystone|raid|ritual
function GS:CrestReward(kind, id)
  local C = CrestData()
  local src = C and C.sources and C.sources[kind]
  if not src then return nil end
  if src.crest then return src end -- flat entry (heroic, m0)
  return id ~= nil and src[id] or nil
end

-- Add crest value to a task built by Core (task.src = { kind, id, runs }).
function GS:ApplyCrests(t)
  if not t.src then return end
  local rw = self:CrestReward(t.src.kind, t.src.id)
  if not rw or not rw.amount then return end
  local runs = t.src.runs or 1
  local g = self:CrestGain(rw.crest, rw.amount * runs * (t.src.per or 1))
  if g <= 0 then return end
  local avg = g / ns.Data.ilvlSlots
  t.crestPart = avg
  t.value = t.value + avg
  t.eff = t.value / (t.mins / 60)
  t.notes = t.notes or {}
  table.insert(t.notes, fmt("+%d %s crests (%s) worth +%.2f avg ilvl to you", rw.amount * runs,
    rw.crest, rw.approx and "approx" or "per run", avg))
end

-- Zero-travel task: crests already in your bags that can be spent right now.
function GS:AddSpendCrestTask(tasks)
  local st, C = self.crest, CrestData()
  if not st or not C then return end
  local n, gain, parts = 0, 0, {}
  for _, ct in ipairs(C.types) do
    local r = st.ready[ct.key]
    if r and r.n > 0 then
      n, gain = n + r.n, gain + r.gain
      parts[#parts + 1] = fmt("%d× %s", r.n, ct.name or ct.key)
    end
  end
  if n > 0 then
    local t = {
      id = "spend_crests", cat = "vault", title = fmt("Spend crests: %d upgrades ready", n),
      mins = 3, value = gain / ns.Data.ilvlSlots, solo = true,
      detail = "Visit the upgrade vendor: " .. table.concat(parts, ", ") .. ".",
    }
    t.eff = t.value / (t.mins / 60)
    tasks[#tasks + 1] = t
  end
end
