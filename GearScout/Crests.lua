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
GS.ReadTrack = function(_, slot) return ReadTrack(slot) end

-- "of the Mist" achievement for a crest type: earned by anyone in the Warband, earned by this character.
-- Seen results are remembered, in case the game only reports it on the character that earned it.
function GS:MistEarned(key)
  local C = CrestData()
  local id = C and C.achievements and C.achievements[key]
  if not id then return false, false end
  local r = GetAchievementInfo and { pcall(GetAchievementInfo, id) } or {}
  -- r[1] = pcall ok, then: id, name, points, completed, ..., wasEarnedByMe (13th return)
  local completed, mine = r[1] and r[5] or false, r[1] and r[14] or false
  local db = self.db
  if db then
    db.mistEarned = db.mistEarned or {}
    if completed or mine then db.mistEarned[id] = true end
    completed = completed or db.mistEarned[id]
  end
  return (completed or mine) and true or false, mine and true or false
end

-- Crests one paid rank costs on this character: half once another character has the achievement.
function GS:RankCost(key)
  local C = CrestData()
  local base = C and C.costPerRank or 20
  local warband, mine = self:MistEarned(key)
  if warband and not mine then return C.discountCost or base end
  return base
end

-- Highest item level this character has had in the item's slot: ranks up to it are free.
local function Watermark(link)
  if not link or not C_ItemUpgrade or not C_ItemUpgrade.GetHighWatermarkForItem then return 0 end
  local ok, mine = pcall(C_ItemUpgrade.GetHighWatermarkForItem, link)
  return ok and type(mine) == "number" and mine or 0
end

function GS:ScanCrests()
  local C = CrestData()
  self.crest = { upgrades = {}, held = {}, room = {}, needs = {}, ready = {}, cost = {} }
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
    st.cost[ct.key] = self:RankCost(ct.key)
  end

  -- every remaining rank upgrade on equipped gear (slots Best gear replaces are skipped: see below)
  local S = ns.Sim
  local simOK = false
  if S and S.Ready and S.UpgradeDelta then
    local okR, ready = pcall(S.Ready, S)
    simOK = okR and ready and true or false
  end
  local function keeps(slot)
    if not simOK or not S.KeepsSlot then return true end
    local ok, r = pcall(S.KeepsSlot, S, slot)
    return not (ok and r == false)
  end
  local mh = GetInventoryItemLink("player", 16)
  local twoHand = mh and not GetInventoryItemLink("player", 17)
    and TWO_HAND[select(4, C_Item.GetItemInfoInstant(mh)) or ""]
  local function costOf(crest, mark, ilvl)
    if mark > 0 and (ilvl or math.huge) <= mark then return 0 end
    return st.cost[crest] or C.costPerRank or 20
  end
  local function addUp(up)
    st.upgrades[#st.upgrades + 1] = up
    table.insert(st.needs[up.crest], up)
  end
  for _, slot in ipairs(INV_SLOTS) do
    if keeps(slot) then
      local track, cur, top = ReadTrack(slot)
      local tdef = track and C.tracks[track]
      if tdef and cur and top and cur < top then
        local weight = (slot == 16 and twoHand) and 2 or 1
        local mark = Watermark(GetInventoryItemLink("player", slot))
        for r = cur + 1, top do
          local crest = tdef.crestForRank and tdef.crestForRank[r]
          local gain = (tdef.ilvls[r] or 0) - (tdef.ilvls[r - 1] or 0)
          if crest and st.needs[crest] and gain > 0 then
            local up = { slot = slot, rank = r, track = track, crest = crest, gain = gain * weight,
              cost = costOf(crest, mark, tdef.ilvls[r]) }
            if simOK then
              local ok, pct = pcall(S.UpgradeDelta, S, slot, tdef.ilvls[r - 1], tdef.ilvls[r])
              if ok and type(pct) == "number" then up.pct = pct end
            end
            addUp(up)
          end
        end
      end
    end
  end

  if simOK then
    -- (1) the item Best gear takes from your bags replaces the worn one: list ITS upgrades
    local okC, chosen = pcall(S.ChosenBagItems, S)
    for _, b in ipairs(okC and type(chosen) == "table" and chosen or {}) do
      local tdef = b.track and C.tracks[b.track]
      if tdef and b.trackCur and b.trackTop and b.trackCur < b.trackTop then
        local weight = TWO_HAND[b.equipLoc or ""] and 2 or 1
        local mark = Watermark(b.link)
        for r = b.trackCur + 1, b.trackTop do
          local crest = tdef.crestForRank and tdef.crestForRank[r]
          local gain = (tdef.ilvls[r] or 0) - (tdef.ilvls[r - 1] or 0)
          if crest and st.needs[crest] and gain > 0 then
            local up = { slot = b.slot, rank = r, track = b.track, crest = crest, gain = gain * weight,
              bagName = b.name, bagLink = b.link, cost = costOf(crest, mark, tdef.ilvls[r]) }
            local ok, pct = pcall(S.ChosenUpgradeDelta, S, b.slot, tdef.ilvls[r - 1], tdef.ilvls[r])
            if ok and type(pct) == "number" then up.pct = pct end
            addUp(up)
          end
        end
      end
    end
    -- (2) a carried item that beats the worn (kept) one once upgraded with crests you hold
    local okU, others = pcall(S.UpgradableBagItems, S)
    local bestFor = {}
    for _, b in ipairs(okU and type(others) == "table" and others or {}) do
      local tdef = b.track and C.tracks[b.track]
      if tdef then
        local left, reach, spent = {}, b.trackCur, 0
        local mark = Watermark(b.link)
        for k, v in pairs(st.held) do left[k] = v end
        for r = b.trackCur + 1, b.trackTop do
          local crest = tdef.crestForRank and tdef.crestForRank[r]
          local c = crest and costOf(crest, mark, tdef.ilvls[r])
          if c and (left[crest] or 0) >= c then
            left[crest] = (left[crest] or 0) - c
            reach, spent = r, spent + c
          else
            break
          end
        end
        if reach > b.trackCur then
          local okD, pct, pos = pcall(S.BagUpgradeDelta, S, b.link, tdef.ilvls[reach])
          if okD and type(pct) == "number" and pct > 0.05 and pos and keeps(pos)
            and (not bestFor[pos] or pct > bestFor[pos].total) then
            bestFor[pos] = { item = b, tdef = tdef, reach = reach, total = pct, crests = spent, pos = pos }
          end
        end
      end
    end
    for pos, o in pairs(bestFor) do
      -- compare with upgrading the worn item in that slot with the same number of ranks
      local ranks = o.reach - o.item.trackCur
      local eqUps = {}
      for _, up in ipairs(st.upgrades) do
        if up.slot == pos and not up.bagName then eqUps[#eqUps + 1] = up end
      end
      table.sort(eqUps, function(a, b) return a.rank < b.rank end)
      local eqSum = 0
      for i = 1, min(ranks, #eqUps) do eqSum = eqSum + (eqUps[i].pct or 0) end
      if o.total > eqSum then
        for _, up in ipairs(eqUps) do
          for i = #st.upgrades, 1, -1 do if st.upgrades[i] == up then table.remove(st.upgrades, i) end end
          local list = st.needs[up.crest]
          for i = #list, 1, -1 do if list[i] == up then table.remove(list, i) end end
        end
        local b, tdef = o.item, o.tdef
        local weight = TWO_HAND[b.equipLoc or ""] and 2 or 1
        local mark = Watermark(b.link)
        -- Total vs the worn item at each rank. The ranks it takes to start winning are one package: buying only
        -- part of it gains nothing, so they share its total. Later ranks count what they add.
        local prev, pack = 0, {}
        for r = b.trackCur + 1, b.trackTop do
          local crest = tdef.crestForRank and tdef.crestForRank[r]
          local gain = (tdef.ilvls[r] or 0) - (tdef.ilvls[r - 1] or 0)
          if crest and st.needs[crest] and gain > 0 then
            local up = { slot = pos, rank = r, track = b.track, crest = crest, gain = gain * weight,
              bagName = b.name, bagLink = b.link, instead = true, cost = costOf(crest, mark, tdef.ilvls[r]) }
            local okP, p = pcall(S.BagUpgradeDelta, S, b.link, tdef.ilvls[r])
            p = okP and type(p) == "number" and p or nil
            if pack then
              pack[#pack + 1] = up
              up.pack = pack
              if p and p > 0.05 then
                for _, u in ipairs(pack) do u.pct = p / #pack end
                prev, pack = p, nil
              end
            elseif p then
              up.pct, prev = p - prev, p
            end
            addUp(up)
          end
        end
      end
    end
  end

  for key, list in pairs(st.needs) do
    st.needs[key], st.ready[key] = self:OrderRanks(list, st.held[key] or 0)
  end
end

-- Buying order for one crest type. An item's ranks can only be bought in order, so each pick is the best NEXT
-- step among the items: free first, then most gain per crest. Steps the held crests can pay for come first.
-- Returns the ordered list and what the held crests fund: { n = ranks, gain }.
function GS:OrderRanks(list, held)
  local items, byKey = {}, {}
  for _, up in ipairs(list) do
    local k = up.slot .. "|" .. (up.bagLink or "")
    local it = byKey[k]
    if not it then it = { at = 1 }; byKey[k] = it; items[#items + 1] = it end
    it[#it + 1] = up
  end
  for _, it in ipairs(items) do table.sort(it, function(a, b) return a.rank < b.rank end) end

  local function nextStep(it)
    local first = it[it.at]
    if not first then return nil end
    local step = { it = it, n = first.pack and #first.pack or 1, cost = 0, gain = 0, pct = 0 }
    for i = it.at, it.at + step.n - 1 do
      local up = it[i]
      step.cost, step.gain = step.cost + up.cost, step.gain + up.gain
      step.pct = step.pct and up.pct and step.pct + up.pct or nil
    end
    return step
  end
  local function better(a, b, left)
    local fa, fb = a.cost <= left, b.cost <= left
    if fa ~= fb then return fa end
    if (a.cost == 0) ~= (b.cost == 0) then return a.cost == 0 end
    local ca, cb = max(a.cost, 1), max(b.cost, 1)
    if a.pct and b.pct and a.pct / ca ~= b.pct / cb then return a.pct / ca > b.pct / cb end
    return a.gain / ca > b.gain / cb
  end

  local out, ready, left, funding = {}, { n = 0, gain = 0 }, held, true
  while true do
    local best
    for _, it in ipairs(items) do
      local step = nextStep(it)
      if step and (not best or better(step, best, left)) then best = step end
    end
    if not best then break end
    if best.cost > left then funding, left = false, 0 end
    if funding then
      left = left - best.cost
      ready.n, ready.gain = ready.n + best.n, ready.gain + best.gain
    end
    for _ = 1, best.n do
      out[#out + 1] = best.it[best.it.at]
      best.it.at = best.it.at + 1
    end
  end
  return out, ready
end

-- Summed slot gain from earning `amount` more crests of a type (beyond what you hold),
-- limited by the remaining cap. Partial upgrades count proportionally.
function GS:CrestGain(key, amount)
  local st, C = self.crest, CrestData()
  if not st or not C or not st.needs[key] or not amount or amount <= 0 then return 0 end
  local cost = st.cost[key] or C.costPerRank or 20
  amount = min(amount, st.room[key] or amount)
  local list = st.needs[key]
  local start = (st.held[key] or 0) / cost -- upgrades already funded
  local stop = start + amount / cost
  local gain, i = 0, 0
  for _, up in ipairs(list) do
    if up.cost > 0 then -- free ranks need no crests
      i = i + 1
      local overlap = min(i, stop) - max(i - 1, start)
      if overlap > 0 then gain = gain + overlap * up.gain end
    end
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

local SLOT_NAME = {
  [1] = "Head", [2] = "Neck", [3] = "Shoulder", [5] = "Chest", [6] = "Waist", [7] = "Legs", [8] = "Feet",
  [9] = "Wrist", [10] = "Hands", [11] = "Ring 1", [12] = "Ring 2", [13] = "Trinket 1", [14] = "Trinket 2",
  [15] = "Back", [16] = "Main hand", [17] = "Off hand",
}
GS.SLOT_NAME = SLOT_NAME

-- Zero-travel task: crests already in your bags that can be spent right now, item by item.
function GS:AddSpendCrestTask(tasks)
  local st, C = self.crest, CrestData()
  if not st or not C then return end
  local n, gain, bySlot, order = 0, 0, {}, {}
  for _, ct in ipairs(C.types) do
    local r = st.ready[ct.key]
    if r and r.n > 0 then
      n, gain = n + r.n, gain + r.gain
      for i = 1, r.n do
        local up = st.needs[ct.key][i]
        local gkey = up.bagName and ("bag" .. up.slot) or up.slot
        local g = bySlot[gkey]
        if not g then
          g = { slot = up.slot, track = up.track, lo = up.rank - 1, hi = up.rank, gain = 0, crests = 0, name = ct.name or ct.key,
            bagName = up.bagName, instead = up.instead }
          bySlot[gkey] = g
          order[#order + 1] = g
        end
        g.lo, g.hi = min(g.lo, up.rank - 1), max(g.hi, up.rank)
        g.gain, g.crests = g.gain + up.gain, g.crests + up.cost
        if up.pct then g.pct = (g.pct or 0) + up.pct end
      end
    end
  end
  if n == 0 then return end
  table.sort(order, function(a, b)
    if a.pct and b.pct then return a.pct / max(a.crests, 1) > b.pct / max(b.crests, 1) end
    return a.gain > b.gain
  end)
  local steps = {}
  for _, g in ipairs(order) do
    local price = g.crests > 0 and fmt("%d %s", g.crests, g.name) or "free"
    if g.instead then
      steps[#steps + 1] = fmt("Upgrade %s instead (%s): %+.1f%% (%s %d/6 -> %d/6, replaces the worn %s)", g.bagName,
        g.crests > 0 and (g.crests .. " crests") or "free", g.pct or 0, g.track, g.lo, g.hi, (SLOT_NAME[g.slot] or "item"):lower())
    elseif g.bagName then
      steps[#steps + 1] = fmt("%s: in bags: %s %s %d/6 -> %d/6 (+%d ilvl%s, %s)", SLOT_NAME[g.slot] or ("slot " .. g.slot),
        g.bagName, g.track, g.lo, g.hi, g.gain, g.pct and fmt(", %+.1f%% damage", g.pct) or "", price)
    else
    steps[#steps + 1] = fmt("%s: %s %d/6 -> %d/6 (+%d ilvl%s, %s)", SLOT_NAME[g.slot] or ("slot " .. g.slot),
      g.track, g.lo, g.hi, g.gain, g.pct and fmt(", %+.1f%% damage", g.pct) or "", price)
    end
  end
  local half = {}
  for _, ct in ipairs(C.types) do
    if (st.cost[ct.key] or 0) > 0 and st.cost[ct.key] < (C.costPerRank or 20) then half[#half + 1] = ct.key end
  end
  local t = {
    id = "spend_crests", cat = "vault", title = fmt("Upgrade gear with crests: %d upgrades ready", n),
    mins = 3, value = gain / ns.Data.ilvlSlots, solo = true, steps = steps,
    detail = "At the item upgrade vendor. Best first: " .. (steps[1] or "")
      .. (#half > 0 and (". Warband half price: " .. table.concat(half, ", ")) or ""),
  }
  t.eff = t.value / (t.mins / 60)
  tasks[#tasks + 1] = t
end

-- Crests you can't use (nothing left to upgrade with them) traded up into a type you can use.
function GS:AddCrestTradeTasks(tasks)
  local st, C = self.crest, CrestData()
  if not st or not C or not C.tradeUp then return end
  for from, tr in pairs(C.tradeUp) do
    local held = st.held[from] or 0
    local useless = (#(st.needs[from] or {}) == 0)
    local size = tr.bundle or 1
    local got = floor(held / ((tr.ratio or 3) * size)) * size -- higher crests you'd receive
    local _, unlocked = self:MistEarned(from)
    if useless and unlocked and got > 0 then
      local g = self:CrestGain(tr.to, got)
      if g > 0 then
        local t = {
          id = "trade_" .. from, cat = "vault", mins = 3, solo = true, approx = tr.approx,
          title = fmt("Trade %d %s crests up into %d %s", got * (tr.ratio or 3), from, got, tr.to),
          value = g / ns.Data.ilvlSlots,
          detail = "At Vaskarn in Silvermoon. You have nothing left to upgrade with these; the higher crests fund real upgrades.",
        }
        t.eff = t.value / (t.mins / 60)
        tasks[#tasks + 1] = t
      end
    end
  end
end
