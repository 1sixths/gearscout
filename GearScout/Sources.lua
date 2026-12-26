-- GearScout extra sources: Great Vault looting, world quest upgrades, tier sets, weekly events,
-- the Labyrinth, renown gear and fresh-90 catch-up. Hooked in through GS:AddExtraTasks().
local ADDON, ns = ...
local GS, D = ns.GS, ns.Data
local max, min, floor, ceil, fmt = math.max, math.min, math.floor, math.ceil, string.format

local function ToAvg(g) return g / D.ilvlSlots end
local function Eff(t) t.mins = max(1, t.mins or 1); t.eff = (t.value or 0) / (t.mins / 60); return t end
local function LinkIlvl(link)
  if not link or not C_Item or not C_Item.GetDetailedItemLevelInfo then return nil end
  return C_Item.GetDetailedItemLevelInfo(link)
end

---------------------------------------------------------------------------
-- Gain of one specific item for the slot it fits
---------------------------------------------------------------------------
local EQUIP_SLOTS = {
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CLOAK = { 15 },
  INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
  INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_FINGER = { 11, 12 },
  INVTYPE_TRINKET = { 13, 14 }, INVTYPE_WEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
  INVTYPE_2HWEAPON = { 16 }, INVTYPE_RANGED = { 16 }, INVTYPE_RANGEDRIGHT = { 16 },
  INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
}
local ARMOR_FOR_CLASS = {
  WARRIOR = 4, PALADIN = 4, DEATHKNIGHT = 4, HUNTER = 3, SHAMAN = 3, EVOKER = 3,
  ROGUE = 2, DRUID = 2, MONK = 2, DEMONHUNTER = 2, MAGE = 1, PRIEST = 1, WARLOCK = 1,
}

function GS:EquippedIlvl(inv)
  local link = GetInventoryItemLink("player", inv)
  return LinkIlvl(link) or (link and 0) or (self.avg - 30)
end

-- Returns gain (summed ilvl, 2H counts double), slot name; nil if the item doesn't fit you.
function GS:ItemSlotGain(link)
  if not link then return nil end
  local _, _, _, equipLoc, _, classID, subclassID = C_Item.GetItemInfoInstant(link)
  local slots = equipLoc and EQUIP_SLOTS[equipLoc]
  if not slots then return nil end
  if classID == 4 and equipLoc ~= "INVTYPE_CLOAK" and subclassID and subclassID >= 1 and subclassID <= 4 then
    local _, class = UnitClass("player")
    if ARMOR_FOR_CLASS[class] and ARMOR_FOR_CLASS[class] ~= subclassID then return nil end
  end
  local ilvl = LinkIlvl(link)
  if not ilvl then return nil end
  local cur
  for _, inv in ipairs(slots) do
    local c = self:EquippedIlvl(inv)
    if not cur or c < cur then cur = c end
  end
  local weight = equipLoc == "INVTYPE_2HWEAPON" and 2 or 1
  local name = (self.SLOT_NAME and self.SLOT_NAME[slots[1]]) or equipLoc
  if #slots == 2 then name = (slots[1] == 11) and "Ring" or "Trinket" end
  return max(0, ilvl - (cur or 0)) * weight, name, ilvl, classID == 2
end

---------------------------------------------------------------------------
-- Great Vault waiting to be opened
---------------------------------------------------------------------------
local function RowType(key)
  local E = Enum and Enum.WeeklyRewardChestThresholdType
  if key == "raid" then return E and E.Raid or 3 end
  if key == "dungeon" then return E and E.Activities or 1 end
  return E and E.World or 6
end

function GS:AddVaultLootTask(tasks)
  local W = C_WeeklyRewards
  if not (W and W.HasAvailableRewards and W.HasAvailableRewards()) then return end
  local best, bestName, steps, ilvls = 0, nil, {}, {}
  for _, key in ipairs({ "raid", "dungeon", "world" }) do
    for _, a in ipairs(W.GetActivities(RowType(key)) or {}) do
      for _, r in ipairs(a.rewards or {}) do
        local link = r.itemDBID and W.GetItemHyperlink and W.GetItemHyperlink(r.itemDBID)
        if link then
          local g, slot, ilvl = self:ItemSlotGain(link)
          ilvls[#ilvls + 1] = ilvl
          if g then
            local name = link:match("%[(.-)%]") or slot
            local sn = self:SimNote(link)
            steps[#steps + 1] = fmt("%s %s %d (+%d)%s", slot or "", name, ilvl or 0, g, sn and (", " .. sn) or "")
            if g > best then best, bestName = g, name end
          end
        end
      end
    end
  end
  table.sort(steps, function(a, b) return (tonumber(a:match("%(%+(%d+)%)")) or 0) > (tonumber(b:match("%(%+(%d+)%)")) or 0) end)
  tasks[#tasks + 1] = Eff({
    id = "vault_loot", cat = "vault", title = "Open your Great Vault", mins = 2, solo = true,
    value = max(ToAvg(best), 0.5), steps = steps,
    detail = bestName and fmt("Best pick by item level: %s (+%d).", bestName, best)
      or "Rewards are waiting. Pick the biggest upgrade for you.",
  })
end

---------------------------------------------------------------------------
-- World quest upgrades
---------------------------------------------------------------------------
local wqPending = false

function GS:WorldQuestMaps()
  local maps = {}
  if not C_Map then return maps end
  local id = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local info = id and C_Map.GetMapInfo(id)
  local cont = Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2
  local zone = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
  while info and info.mapType and info.mapType > cont and info.parentMapID and info.parentMapID > 0 do
    id = info.parentMapID
    info = C_Map.GetMapInfo(id)
  end
  if info and info.mapType == cont then
    for _, c in ipairs(C_Map.GetMapChildrenInfo(id, zone, true) or {}) do maps[c.mapID] = c.name end
  end
  for _, extra in ipairs(D.worldQuestMaps or {}) do
    local mi = C_Map.GetMapInfo(extra)
    maps[extra] = maps[extra] or (mi and mi.name) or "?"
  end
  return maps
end

function GS:AddWorldQuestTasks(tasks)
  if not C_TaskQuest or not C_QuestLog then return end
  local getQuests = C_TaskQuest.GetQuestsOnMap or C_TaskQuest.GetQuestsForPlayerByMapID
  if not getQuests then return end
  local seen, found, waiting = {}, {}, false
  for mapID, mapName in pairs(self:WorldQuestMaps()) do
    local ok, list = pcall(getQuests, mapID)
    for _, q in ipairs(ok and list or {}) do
      local qid = q.questID or q.questId
      if qid and not seen[qid] and C_QuestLog.IsWorldQuest and C_QuestLog.IsWorldQuest(qid) then
        seen[qid] = true
        if HaveQuestRewardData and not HaveQuestRewardData(qid) then
          waiting = true
          if C_TaskQuest.RequestPreloadRewardData then C_TaskQuest.RequestPreloadRewardData(qid) end
        else
          for i = 1, (GetNumQuestLogRewards and GetNumQuestLogRewards(qid) or 0) do
            local link = GetQuestLogItemLink and GetQuestLogItemLink("reward", i, qid)
            local g, slot, ilvl, isWeapon = self:ItemSlotGain(link)
            if g and g > 0 then
              local title = (C_TaskQuest.GetQuestInfoByQuestID and C_TaskQuest.GetQuestInfoByQuestID(qid))
                or (C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(qid)) or ("Quest " .. qid)
              found[#found + 1] = { qid = qid, title = title, zone = mapName, slot = slot, ilvl = ilvl, gain = g,
                weapon = isWeapon, item = link:match("%[(.-)%]"), sim = self:SimNote(link) }
            end
          end
        end
      end
    end
  end
  if waiting and not wqPending then
    wqPending = true
    C_Timer.After(3, function() wqPending = false; if ns.UI and ns.UI.Refresh then ns.UI:Refresh() end end)
  end
  table.sort(found, function(a, b) return a.gain > b.gain end)
  local wm, own = self:TimeOf("wq", D.worldQuestMins or 6)
  for i = 1, min(8, #found) do
    local f = found[i]
    tasks[#tasks + 1] = Eff({
      id = "wq_" .. f.qid, cat = "loot", solo = true, mins = wm, timingNote = own and "your avg" or nil,
      title = fmt("World quest: %s (%s %d)", f.title, f.slot or "?", f.ilvl or 0),
      value = ToAvg(f.gain),
      detail = fmt("%s. Rewards %s: +%d over your %s%s.%s", f.zone or "?", f.item or "an item", f.gain, f.slot or "slot",
        f.sim and (", " .. f.sim) or "", f.weapon and " Check the weapon type suits your spec." or ""),
    })
  end
end

---------------------------------------------------------------------------
-- Tier set
---------------------------------------------------------------------------
function GS:TierState()
  local T = D.tier
  if not T or not T.tokenSlots then return nil end
  local floorIlvl = T.minIlvl or 266
  local sets, slotSet, slotIlvl = {}, {}, {}
  for inv in pairs(T.tokenSlots) do
    local link = GetInventoryItemLink("player", inv)
    local ilvl = LinkIlvl(link) or 0
    local setID = link and select(16, C_Item.GetItemInfo(link))
    slotIlvl[inv] = ilvl
    if setID and setID > 0 and ilvl >= floorIlvl then
      slotSet[inv] = setID
      sets[setID] = (sets[setID] or 0) + 1
    end
  end
  local setID, have = nil, 0
  for id, c in pairs(sets) do if c > have then setID, have = id, c end end
  local missing = {}
  for inv in pairs(T.tokenSlots) do
    if not setID or slotSet[inv] ~= setID then missing[#missing + 1] = inv end
  end
  table.sort(missing)
  local b = T.setBonusIlvlEquiv or { [2] = 4, [4] = 10 }
  local per = 0
  if have < 2 then per = (b[2] or 0) / (2 - have)
  elseif have < 4 then per = ((b[4] or 0) - (b[2] or 0)) / (4 - have) end
  return { have = have, missing = missing, perPiece = per, slotIlvl = slotIlvl }
end

function GS:KilledBossesThisWeek()
  local out = {}
  if not GetNumSavedInstances or not GetSavedInstanceEncounterInfo then return out end
  for i = 1, GetNumSavedInstances() do
    local name, _, _, _, locked, _, _, isRaid, _, _, numEnc = GetSavedInstanceInfo(i)
    if isRaid and locked and name == (D.raid and D.raid.name) then
      for e = 1, numEnc or 0 do
        local boss, _, isKilled = GetSavedInstanceEncounterInfo(i, e)
        if boss and isKilled then out[boss] = true end
      end
    end
  end
  return out
end

-- "+1.2% damage" text for one item from the sim, or nil.
function GS:SimNote(link)
  local S = ns.Sim
  if not (S and S.Ready and S.ItemDelta) then return nil end
  local okR, ready = pcall(S.Ready, S)
  if not okR or not ready then return nil end
  local ok, pct, _, check = pcall(S.ItemDelta, S, link)
  if not ok then return nil end
  if check then return "special effect: check yourself" end
  if pct then return fmt("%+.1f%% damage (estimate)", pct), pct end
end

function GS:AddTierTasks(tasks)
  local T, st = D.tier, self:TierState()
  if not st then return end
  self.tier = st
  local SN = self.SLOT_NAME or {}
  local names = {}
  for _, inv in ipairs(st.missing) do names[#names + 1] = SN[inv] or tostring(inv) end
  if #st.missing == 0 or st.perPiece <= 0 then return end
  -- Catalyst: convert only enough pieces to reach 4, choosing your highest item-level pieces
  -- (the Catalyst keeps item level, so the best pieces make the strongest set; the lowest stays
  -- non-tier since it's the likeliest to be replaced by a drop).
  local cat = T.catalyst or {}
  local id = cat.currencyID or (cat.currencyName and self:CurrencyID(cat.currencyName))
  local info = id and C_CurrencyInfo.GetCurrencyInfo(id)
  local charges = info and info.quantity or 0
  local need = max(0, 4 - st.have)
  if charges > 0 and need > 0 then
    local cand = {}
    for _, inv in ipairs(st.missing) do
      if (st.slotIlvl[inv] or 0) >= (cat.minIlvl or 279) then cand[#cand + 1] = inv end
    end
    -- Order: pieces Best gear keeps, then higher track, then item level, then slots whose
    -- token boss you don't already kill this week (those may still come from a drop).
    local TRACK_RANK = { Adventurer = 1, Veteran = 2, Champion = 3, Hero = 4, Myth = 5 }
    local killed = self:KilledBossesThisWeek()
    local info = {}
    for _, inv in ipairs(cand) do
      local track = self.ReadTrack and self:ReadTrack(inv)
      local keeps = true
      if ns.Sim and ns.Sim.Ready and ns.Sim:Ready() and ns.Sim.KeepsSlot then
        local ok, k = pcall(ns.Sim.KeepsSlot, ns.Sim, inv)
        if ok and k == false then keeps = false end
      end
      local tokenKilled = false
      for _, boss in ipairs((T.bosses or {})[inv] or {}) do if killed[boss] then tokenKilled = true end end
      info[inv] = { keeps = keeps, track = TRACK_RANK[track or ""] or 0, trackName = track, tokenKilled = tokenKilled }
    end
    table.sort(cand, function(a, b)
      local x, y = info[a], info[b]
      if x.keeps ~= y.keeps then return x.keeps end
      if x.track ~= y.track then return x.track > y.track end
      if (st.slotIlvl[a] or 0) ~= (st.slotIlvl[b] or 0) then return (st.slotIlvl[a] or 0) > (st.slotIlvl[b] or 0) end
      if x.tokenKilled ~= y.tokenKilled then return not x.tokenKilled end
      return a < b
    end)
    -- don't spend a charge on a piece Best gear would replace
    local kept = {}
    for _, inv in ipairs(cand) do if info[inv].keeps then kept[#kept + 1] = inv end end
    cand = kept
    local k = min(need, charges, #cand)
    if k > 0 then
      local bonus = T.setBonusIlvlEquiv or { [2] = 4, [4] = 10 }
      local function At(n) return n >= 4 and (bonus[4] or 0) or (n >= 2 and (bonus[2] or 0) or 0) end
      local steps = {}
      for i = 1, k do
        local inv = cand[i]
        local tn = info[inv] and info[inv].trackName
        steps[#steps + 1] = fmt("%s (%s%d) -> tier", SN[inv] or inv, tn and (tn .. ", ") or "", st.slotIlvl[inv])
      end
      local leave = {}
      for i = k + 1, #cand do leave[#leave + 1] = fmt("%s (%d)", SN[cand[i]] or cand[i], st.slotIlvl[cand[i]]) end
      if #leave > 0 then steps[#steps + 1] = "Leave as is: " .. table.concat(leave, ", ") end
      local after = st.have + k
      tasks[#tasks + 1] = Eff({
        id = "tier_catalyst", cat = "vault", solo = true, mins = 3, steps = steps,
        title = fmt("Catalyst: make %d tier piece%s (%d/4 -> %d/4)", k, k == 1 and "" or "s", st.have, min(after, 4)),
        value = At(after) - At(st.have),
        detail = fmt("Uses %d of your %d charges at the Catalyst in Silvermoon. Converts the pieces you'll keep longest: highest track first, then item level.",
          k, charges),
        notes = { fmt("Set bonus counted as %d avg ilvl for 2-piece and %d for 4-piece (an estimate, no sim yet).",
          bonus[2] or 0, bonus[4] or 0) },
      })
    end
  end
  -- Info row: which slots and where they drop.
  local srcs = {}
  for _, inv in ipairs(st.missing) do
    local bosses = T.bosses and T.bosses[inv]
    if bosses and #bosses > 0 then srcs[#srcs + 1] = fmt("%s: %s", SN[inv] or inv, table.concat(bosses, " / ")) end
  end
  tasks[#tasks + 1] = {
    id = "tier_info", cat = "blocked", solo = true, mins = 1, value = 0, eff = 0, steps = srcs,
    title = fmt("Tier set: %d/4 — missing %s", min(st.have, 4), table.concat(names, ", ")),
    detail = "Tokens drop from the raid bosses listed; the Great Vault raid row and Catalyst charges also give tier.",
  }
end

-- Raid tasks mention tokens for your missing tier slots.
function GS:AnnotateTier(tasks)
  local st, T = self.tier, D.tier
  if not st or not T or not T.bosses then return end
  local wanted = {}
  for _, inv in ipairs(st.missing) do
    for _, boss in ipairs(T.bosses[inv] or {}) do
      wanted[boss] = wanted[boss] or {}
      table.insert(wanted[boss], (self.SLOT_NAME or {})[inv] or inv)
    end
  end
  local list = {}
  for boss, slots in pairs(wanted) do list[#list + 1] = fmt("%s (%s)", boss, table.concat(slots, ", ")) end
  if #list == 0 then return end
  table.sort(list)
  for _, t in ipairs(tasks) do
    if t.id and t.id:match("^raid_") and not t.hidden then
      t.notes = t.notes or {}
      table.insert(t.notes, "Your missing tier drops from: " .. table.concat(list, "; "))
    end
  end
end

---------------------------------------------------------------------------
-- Weekly events, Labyrinth, renown, catch-up
---------------------------------------------------------------------------
local function AnyFlagged(ids)
  if not ids or not C_QuestLog or not C_QuestLog.IsQuestFlaggedCompleted then return false end
  for _, id in ipairs(ids) do if C_QuestLog.IsQuestFlaggedCompleted(id) then return true end end
  return false
end

-- Avg-ilvl value of one Coffer Key Shard (a key = one Bountiful Delve's loot).
function GS:ShardValue()
  local tier = self:BestDelveTier(true)
  local loot = self:IlvlOf("delve_" .. tier.tier, tier.loot)
  return ToAvg(self:ItemGain(loot)) / D.keys.shardsPerKey
end

local function RewardValue(self, gearIlvl, shards, crests)
  local v, parts = 0, {}
  if gearIlvl and gearIlvl > 0 then
    local g = ToAvg(self:ItemGain(gearIlvl))
    v = v + g
    if g > 0 then parts[#parts + 1] = fmt("gear %d", gearIlvl) end
  end
  if shards and shards > 0 and self.keys and self.keys.shardRoom > 0 then
    v = v + min(shards, self.keys.shardRoom) * self:ShardValue()
    parts[#parts + 1] = fmt("%d key shards", shards)
  end
  if crests and crests.crest and crests.amount and self.CrestGain then
    local g = self:CrestGain(crests.crest, crests.amount)
    if g > 0 then v = v + ToAvg(g); parts[#parts + 1] = fmt("%d %s crests", crests.amount, crests.crest) end
  end
  return v, parts
end

function GS:AddEventTasks(tasks)
  -- Only the first two pinnacle caches each week hold gear: share that chance across the
  -- events still open this week instead of counting it once per event.
  local open = 0
  for _, e in ipairs(D.events or {}) do
    if e.gear and e.gear.firstTwoOnly and not AnyFlagged(e.questIDs) then open = open + 1 end
  end
  local gearLeft = self:WeeklyLeft("caches", 2)
  local share = open > 0 and min(1, gearLeft / open) or 0
  for _, e in ipairs(D.events or {}) do
    local id = "event_" .. (e.key or e.label)
    local t = { id = id, cat = "loot", title = e.label, mins = e.mins or 20, solo = not e.group, approx = e.approx }
    if AnyFlagged(e.questIDs) then
      t.hidden, t.reason, t.value, t.detail = true, "Done this week.", 0, "Done this week."
      t.eff = 0
      tasks[#tasks + 1] = t
    else
      local gear = e.gear and e.gear.ilvl
      local gl, learned = self:IlvlOf(id, gear)
      local cacheGear = e.gear and e.gear.firstTwoOnly
      local m, own = self:TimeOf(id, t.mins)
      t.mins, t.timingNote, t.learned = m, own and "your avg" or nil, learned
      local v, parts = RewardValue(self, (not cacheGear) and gl or nil, e.shards, e.crests)
      if cacheGear and gl and share > 0 then
        local g = ToAvg(self:ItemGain(gl)) * share
        if g > 0 then
          v = v + g
          table.insert(parts, 1, fmt("gear %d (first %d caches/week: %d left)", gl, 2, gearLeft))
        end
      end
      t.value = v
      t.detail = fmt("%s%s%s", e.zone and (e.zone .. ". ") or "",
        #parts > 0 and ("Rewards " .. table.concat(parts, ", ") .. ".") or "Rewards not modelled yet.",
        e.other and (" " .. e.other) or "")
      tasks[#tasks + 1] = Eff(t)
    end
  end
end

function GS:AddLabyrinthTask(tasks)
  local L = D.labyrinth
  if not L or not L.label then return end
  local loot = L.loot
  if type(loot) == "table" then
    local best
    for _, v in pairs(loot.perTier or loot) do if type(v) == "number" and (not best or v > best) then best = v end end
    loot = best
  end
  local gl, learned = self:IlvlOf("labyrinth", loot)
  local m, own = self:TimeOf("labyrinth", L.mins or 45)
  local v, parts = RewardValue(self, gl, 0, L.crests)
  tasks[#tasks + 1] = Eff({
    id = "labyrinth", cat = "loot", title = L.label, mins = m, solo = true, approx = L.approx and not learned,
    learned = learned, timingNote = own and "your avg" or nil, value = v,
    detail = fmt("%s%s%s", L.zone and (L.zone .. ". ") or "",
      #parts > 0 and ("Rewards " .. table.concat(parts, ", ") .. ".") or "Rewards not modelled yet.",
      L.note and (" " .. L.note) or ""),
  })
end

-- Wah'du's Mythical Soul Fragments: six per character, three buy one Myth item of your choice.
-- The game doesn't say how many you've had, so count them as they reach your bags.
function GS:FragmentsSeen(W)
  local n = C_Item and C_Item.GetItemCount and tonumber((C_Item.GetItemCount(W.itemID))) or 0
  self.db.wahduByChar = self.db.wahduByChar or {}
  local ck = self.CharKey()
  local p = self.db.wahduByChar[ck]
  if not p then p = { seen = n, last = n }; self.db.wahduByChar[ck] = p end
  if n > p.last then
    p.seen, p.last = min(W.total, p.seen + n - p.last), n
  elseif n < p.last and (p.last - n) % W.perItem == 0
    and not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerNumSlots(0) == 0) then
    p.last = n -- spent at the vendor (bags not loaded yet at login don't count as spending)
  end
  p.seen = max(p.seen, n)
  return n, p.seen
end

function GS:AddWahduTask(tasks)
  local W = D.labyrinth and D.labyrinth.wahdu
  if not W then return end
  local n, seen = self:FragmentsSeen(W)
  if n < W.perItem and seen >= W.total then return end -- both items bought
  local best = {}
  for _, inv in ipairs(W.slots) do
    local g = max(0, W.ilvl - self:EquippedIlvl(inv))
    if g > 0 then best[#best + 1] = { g = g, inv = inv } end
  end
  if #best == 0 then return end
  table.sort(best, function(a, b) if a.g ~= b.g then return a.g > b.g end return a.inv < b.inv end)
  local names = {}
  for i = 1, min(3, #best) do names[i] = fmt("%s +%d", (self.SLOT_NAME or {})[best[i].inv] or "item", best[i].g) end
  local pick = "Biggest item level gains: " .. table.concat(names, ", ") .. "."
  local value = ToAvg(best[1].g)
  if n >= W.perItem then
    tasks[#tasks + 1] = Eff({ id = "labyrinth_myth", cat = "loot", solo = true, mins = 5, value = value,
      title = fmt("Buy a Myth item from Wah'du (%d)", W.ilvl),
      detail = fmt("You have %d of %d Mythical Soul Fragments. %s", n, W.perItem, pick) })
    return
  end
  local t = { id = "labyrinth_myth", cat = "loot", solo = true, mins = W.mins, value = value / W.perItem, approx = true,
    title = fmt("Wah'du quest: Mythical Soul Fragment (%d/%d)", n, W.perItem), count = W.perItem - n,
    detail = fmt("One Labyrinth chamber on Tier 8+. %d fragments buy a Myth %d item in a slot you choose; six quests per character. %s Already bought both? Right-click: Never suggest this.",
      W.perItem, W.ilvl, pick) }
  if not self:Ok(W.minIlvl) and self.AddHidden then
    self.AddHidden(tasks, t, fmt("Needs Tier 8 Delves, usually ilvl %d+ (you're %.0f).", W.minIlvl, self.avg))
    return
  end
  tasks[#tasks + 1] = Eff(t)
end

-- Renown level with a faction, found by name; nil when the game doesn't list it.
function GS:RenownLevel(name)
  local M = C_MajorFactions
  if not M or not M.GetMajorFactionIDs or not M.GetMajorFactionData then return nil end
  for _, id in ipairs(M.GetMajorFactionIDs() or {}) do
    local fd = M.GetMajorFactionData(id)
    if fd and fd.name == name then return fd.renownLevel end
  end
end

-- Only once the renown is already there: there are faster ways to gear than farming it.
function GS:AddRenownTasks(tasks)
  local SN = self.SLOT_NAME or {}
  for i, r in ipairs(D.renownGear or {}) do
    local cur = self:EquippedIlvl(r.invSlot)
    if r.invSlot == 13 then cur = min(cur, self:EquippedIlvl(14)) end
    local g = max(0, r.ilvl - cur)
    local have = g > 0 and self:RenownLevel(r.faction)
    if have and have >= r.renown then
      tasks[#tasks + 1] = Eff({
        id = "renown_" .. i, cat = "loot", solo = true, mins = r.mins, value = ToAvg(g), approx = true,
        title = fmt("Renown gear: %s %d (%s)", r.invSlot == 13 and "Trinket" or SN[r.invSlot] or "item", r.ilvl, r.faction),
        detail = fmt("%s track. %s. One time only.", r.track, r.how),
      })
    end
  end
end

-- Voidlight Marl -> Agmera's Champion boxes: buy when you can afford one, else farm random Nightmare hunts.
function GS:AddAgmeraTasks(tasks)
  local A = D.agmera
  local info = A and C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo(A.currencyID)
  if not info then return end
  local marl = info.quantity or 0
  local gain = ToAvg(self:ItemGain(A.ilvl)) -- random slot, so this fades as slots pass 292
  if gain <= 0 then return end
  if marl >= A.cost then
    tasks[#tasks + 1] = Eff({ id = "agmera_buy", cat = "loot", solo = true, mins = 3, value = gain,
      count = floor(marl / A.cost), title = fmt("Buy Agmera's Champion box (%d)", A.ilvl),
      detail = fmt("You have %d Voidlight Marl; each box costs %d and holds one random Champion %d item. Warbound, so any of your characters can use it.",
        marl, A.cost, A.ilvl) })
    return
  end
  local p
  for _, x in ipairs(D.prey) do if x.key == "nightmare" then p = x end end
  if not p or not self:Ok(p.minIlvl) then return end
  local hunts = ceil((A.cost - marl) / A.perHunt)
  local m, own = self:PreyMins(p)
  local t = { id = "agmera_farm", cat = "loot", solo = true, approx = true, mins = m, timingNote = own and "your avg" or nil,
    value = gain * A.perHunt / A.cost, count = hunts, steps = D.preySteps, src = { kind = "prey", id = "nightmare" },
    title = "Random Nightmare hunt for Voidlight Marl",
    detail = fmt("%d of %d Marl for Agmera's Champion %d box: about %d more hunt%s at %d each. Ask Astalor for a random hunt and pick the Marl reward.",
      marl, A.cost, A.ilvl, hunts, hunts == 1 and "" or "s", A.perHunt) }
  if self:WeeklyLeft("prey_nightmare", p.lootLimit) > 0 and self.AddHidden then
    self.AddHidden(tasks, t, "Do this week's Nightmare hunts first: they give gear as well as Marl.")
    return
  end
  tasks[#tasks + 1] = Eff(t)
end

-- Earned by this character / by anyone in the Warband.
local function Achieved(id, name)
  if not GetAchievementInfo then return false, false end
  local r = { pcall(GetAchievementInfo, id) }
  if not r[1] or (name and r[3] ~= name) then return false, false end
  return r[14] and true or false, r[5] and true or false
end

function GS:AddAztarecTask(tasks)
  local A = D.aztarec
  if not A or not self.CrestGain or Achieved(A.hardID) then return end
  local easyDone = false
  for id = A.idFrom, A.idTo do if Achieved(id, A.anyName) then easyDone = true end end
  local hard = self:Ok(A.hard.minIlvl)
  local v = hard and A.hard or A.easy
  if not hard and easyDone then return end
  local value = ToAvg(self:CrestGain("hero", v.hero) + (v.myth and self:CrestGain("myth", v.myth) or 0))
  local t = { id = "aztarec", cat = "loot", solo = true, mins = v.mins, value = value, approx = true,
    title = fmt("Azta'rec (%s): %d Hero%s crests", hard and "??" or "?", v.hero, v.myth and fmt(" + %d Myth", v.myth) or ""),
    detail = "One time per character, in Venomfall Deeps on the north side of the Coiled Isle. "
      .. (hard and "Opens after a Tier 10 Delve with a life left." or "Opens after a Tier 7 Delve with a life left.")
      .. " Group kills count." }
  if not self:Ok(v.minIlvl) and self.AddHidden then
    self.AddHidden(tasks, t, fmt("Usually needs ilvl %d+ (you're %.0f).", v.minIlvl, self.avg))
    return
  end
  tasks[#tasks + 1] = Eff(t)
end

-- Information only, never planned: it means playing a separate game mode.
function GS:AddTaleboundNote(tasks)
  local steps = {}
  for _, c in ipairs(D.talebound or {}) do
    local _, warband = Achieved(c.id)
    if not warband and self:ItemGain(c.ilvl) > 0 then steps[#steps + 1] = c.text end
  end
  if #steps == 0 or not GetAchievementInfo then return end
  tasks[#tasks + 1] = { id = "info_talebound", cat = "blocked", solo = true, mins = 1, value = 0, eff = 0, steps = steps,
    title = fmt("Optional: %d Talebound gear cache%s", #steps, #steps == 1 and "" or "s"),
    detail = "Once per Warband, from the separate Talebound mode. Collect them from the Traveling Raven near the Great Vault in Silvermoon." }
end

function GS:AddCatchUpTasks(tasks)
  if not self:IsFresh() then return end
  for i, c in ipairs(D.catchUp or {}) do
    if c.ilvl then
      local g = ToAvg(self:ItemGain(c.ilvl))
      if g > 0 then
        tasks[#tasks + 1] = Eff({
          id = "catchup_" .. i, cat = "loot", solo = true, mins = c.mins or 15, value = g, approx = true,
          title = "Catch-up: " .. (c.label or "gear"), detail = c.how or "",
        })
      end
    end
  end
end

-- One line per session in the testing log: what the game reported for discounts, renown and currencies.
function GS:LogSeason()
  local T = ns.Tracker
  if self.seasonLogged or not T or not T.AddLog or not T.log or not T.IsLogging or not T:IsLogging() then return end
  self.seasonLogged = true
  local out = {}
  for _, ct in ipairs((D.crests and D.crests.types) or {}) do
    local warband, mine = self:MistEarned(ct.key)
    out[#out + 1] = fmt("%s cost=%s held=%s warband=%s mine=%s", ct.key, tostring(self.crest and self.crest.cost[ct.key]),
      tostring(self.crest and self.crest.held[ct.key]), tostring(warband), tostring(mine))
  end
  local free = 0
  for _, up in ipairs((self.crest and self.crest.upgrades) or {}) do if up.cost == 0 then free = free + 1 end end
  out[#out + 1] = "free ranks=" .. free
  for _, r in ipairs(D.renownGear or {}) do out[#out + 1] = r.faction .. "=" .. tostring((self:RenownLevel(r.faction))) end
  local w = self.db.wahduByChar and self.db.wahduByChar[self.CharKey()]
  if w then out[#out + 1] = fmt("fragments=%d seen=%d", w.last, w.seen) end
  local marl = D.agmera and C_CurrencyInfo.GetCurrencyInfo(D.agmera.currencyID)
  out[#out + 1] = "marl=" .. tostring(marl and marl.quantity)
  T:AddLog("season", table.concat(out, "; "))
end

---------------------------------------------------------------------------
function GS:AddExtraTasks(tasks)
  local function Try(f)
    local ok, err = pcall(f, self, tasks)
    if not ok and self.db and self.db.debug then print("|cffff6060GearScout:|r " .. tostring(err)) end
  end
  Try(self.AddVaultLootTask)
  Try(self.AddWorldQuestTasks)
  Try(self.AddTierTasks)
  Try(self.AddEventTasks)
  Try(self.AddLabyrinthTask)
  Try(self.AddWahduTask)
  Try(self.AddRenownTasks)
  Try(self.AddAgmeraTasks)
  Try(self.AddAztarecTask)
  Try(self.AddTaleboundNote)
  Try(self.AddCatchUpTasks)
  if self.AddCrestTradeTasks then Try(self.AddCrestTradeTasks) end
  Try(self.LogSeason)
end

-- World quest list changes as reward data loads.
local ev = CreateFrame("Frame")
ev:RegisterEvent("QUEST_LOG_UPDATE")
ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
local pend
ev:SetScript("OnEvent", function()
  if pend then return end
  pend = true
  C_Timer.After(2, function() pend = false; if ns.UI and ns.UI.Refresh then ns.UI:Refresh() end end)
end)
