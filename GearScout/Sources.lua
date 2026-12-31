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

-- World quests seen this session: { [questID] = { link, title, zone, mapID, x, y, ends } }. A quest that
-- briefly drops out of the game's lists (zone change, reward data still loading) is kept until it's
-- completed or its time runs out.
local wqSeen = {}
local WQ_HOLD = 600 -- seconds to hold a quest whose end time is unknown

local function QuestSpot(q, qid, mapID)
  local on = q.mapID or mapID
  if C_TaskQuest.GetQuestLocation then
    local ok, x, y = pcall(C_TaskQuest.GetQuestLocation, qid, on)
    if ok and x and y and x > 0 then return on, x, y end
  end
  if q.x and q.y then return mapID, q.x, q.y end
end

function GS:AddWorldQuestTasks(tasks)
  if not C_TaskQuest or not C_QuestLog then return end
  local getQuests = C_TaskQuest.GetQuestsOnMap or C_TaskQuest.GetQuestsForPlayerByMapID
  if not getQuests then return end
  local maps, ids = self:WorldQuestMaps(), {}
  for id in pairs(maps) do ids[#ids + 1] = id end
  table.sort(ids)
  local seen, found, waiting = {}, {}, false
  self.preySpot = nil
  local now = time()
  for _, mapID in ipairs(ids) do
    local ok, list = pcall(getQuests, mapID)
    for _, q in ipairs(ok and type(list) == "table" and list or {}) do
      local qid = q.questID or q.questId
      if qid and not seen[qid] and C_QuestLog.IsWorldQuest and C_QuestLog.IsWorldQuest(qid) then
        seen[qid] = true
        local title = (C_TaskQuest.GetQuestInfoByQuestID and C_TaskQuest.GetQuestInfoByQuestID(qid))
          or (C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(qid)) or ("Quest " .. qid)
        local m, x, y = QuestSpot(q, qid, mapID)
        if title:find("^Prey:") and m then self.preySpot = { map = m, x = x, y = y, title = title } end
        if HaveQuestRewardData and not HaveQuestRewardData(qid) then
          waiting = true
          if C_TaskQuest.RequestPreloadRewardData then C_TaskQuest.RequestPreloadRewardData(qid) end
        else
          for i = 1, (GetNumQuestLogRewards and GetNumQuestLogRewards(qid) or 0) do
            local link = GetQuestLogItemLink and GetQuestLogItemLink("reward", i, qid)
            if link and self:ItemSlotGain(link) then
              local left = C_TaskQuest.GetQuestTimeLeftSeconds and tonumber((C_TaskQuest.GetQuestTimeLeftSeconds(qid)))
              wqSeen[qid] = { link = link, title = title, zone = maps[q.mapID] or maps[mapID], mapID = m, x = x, y = y,
                ends = now + (left and left > 0 and left or WQ_HOLD) }
            end
          end
        end
      end
    end
  end
  for qid, w in pairs(wqSeen) do
    if now >= w.ends or (C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(qid)) then
      wqSeen[qid] = nil
    else
      local g, slot, ilvl, isWeapon = self:ItemSlotGain(w.link)
      if g and g > 0 then
        found[#found + 1] = { qid = qid, title = w.title, zone = w.zone, slot = slot, ilvl = ilvl, gain = g,
          weapon = isWeapon, item = w.link:match("%[(.-)%]"), sim = self:SimNote(w.link), spot = w }
      end
    end
  end
  if waiting and not wqPending then
    wqPending = true
    C_Timer.After(3, function() wqPending = false; if ns.UI and ns.UI.Refresh then ns.UI:Refresh() end end)
  end
  table.sort(found, function(a, b) if a.gain ~= b.gain then return a.gain > b.gain end return a.qid < b.qid end)
  local wm, own = self:TimeOf("wq", D.worldQuestMins or 6)
  for i = 1, min(8, #found) do
    local f = found[i]
    tasks[#tasks + 1] = Eff({
      id = "wq_" .. f.qid, cat = "loot", solo = true, mins = wm, timingNote = own and "your avg" or nil,
      title = fmt("World quest: %s (%s %d)", f.title, f.slot or "?", f.ilvl or 0),
      value = ToAvg(f.gain),
      way = f.spot.mapID and { map = f.spot.mapID, x = f.spot.x, y = f.spot.y, title = f.title } or nil,
      detail = fmt("%s. Rewards %s: +%d over your %s%s.%s", f.zone or "?", f.item or "an item", f.gain, f.slot or "slot",
        f.sim and (", " .. f.sim) or "", f.weapon and " Check the weapon type suits your spec." or ""),
    })
  end
end

---------------------------------------------------------------------------
-- Tier set
---------------------------------------------------------------------------
local function Plain(s) return (s:lower():gsub("[^%a]", "")) end
function GS:SetName(setID)
  local f = (C_Item and C_Item.GetItemSetInfo) or GetItemSetInfo
  local ok, name = pcall(f or function() end, setID)
  return ok and type(name) == "string" and name ~= "" and name or nil
end

-- True when an item set is this season's class tier. Old tier and other sets also have a set ID, so
-- having one is not enough.
function GS:IsSeasonTier(setID)
  setID = tonumber(setID)
  if not setID or setID == 0 then return false end
  local T = D.tier
  if not T or not T.setNames then return true end -- no list for this season: accept any set
  local loc = GetLocale and GetLocale() or "enUS"
  if loc ~= "enUS" and loc ~= "enGB" then return true end -- names are English only
  local name = self:SetName(setID)
  if not name then return true end
  if not self.tierNames then
    self.tierNames = {}
    for _, n in ipairs(T.setNames) do self.tierNames[Plain(n)] = true end
  end
  return self.tierNames[Plain(name)] or false
end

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
    if self:IsSeasonTier(setID) and ilvl >= floorIlvl then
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
    -- Only convert when it completes a bonus. Without the Catalyst Unbound feat, charges are slow, so
    -- weaker pieces wait until the whole 4-set is ready (finishing it earns the feat and faster charges).
    local ready = min(charges, #cand)
    local mine = false
    if cat.unboundID and GetAchievementInfo then
      local r = { pcall(GetAchievementInfo, cat.unboundID) }
      mine = r[1] and r[14] and true or false
    end
    local k = 0
    if ready >= need then
      k = need
    elseif st.have < 2 and ready >= 2 - st.have then
      local good = true
      for i = 1, 2 - st.have do if info[cand[i]].track < TRACK_RANK.Hero then good = false end end
      if good or mine then k = 2 - st.have end
    end
    if k == 0 then
      tasks[#tasks + 1] = { id = "tier_catalyst_wait", cat = "blocked", solo = true, mins = 1, value = 0, eff = 0,
        title = fmt("Catalyst: wait, %d/4 tier", st.have),
        detail = fmt("You have %d charge%s and %d piece%s worth converting; finishing the 4-set takes %d of each. %s",
          charges, charges == 1 and "" or "s", #cand, #cand == 1 and "" or "s", need,
          mine and "Converting fewer wouldn't complete a set bonus."
            or "Two Hero or Myth pieces are worth converting early for the 2-set. Otherwise do all four at once: that also makes extra charges start dropping.") }
    end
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
      local W = D.labyrinth and D.labyrinth.wahdu
      if W and self:Ok(W.minIlvl) then
        local n, seenF = self:FragmentsSeen(W)
        if n >= W.perItem or (n > 0 and seenF < W.total) then
          steps[#steps + 1] = fmt("Wait? You have %d of %d Wah'du fragments: his Myth item could replace one of these", min(n, W.perItem), W.perItem)
        end
      end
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

-- Avg-ilvl value of one Coffer Key Shard (a key = one Tier 8 Bountiful chest, now or once you can do it).
function GS:ShardValue()
  local tier = self:KeyTier()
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
    if e.viaWeekly then e = nil end -- shown by the weekly quest tasks
    local id = e and "event_" .. (e.key or e.label)
    local t = e and { id = id, cat = "loot", title = e.label, mins = e.mins or 20, solo = not e.group, approx = e.approx }
    if not e then -- skip
    elseif AnyFlagged(e.questIDs) then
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
  local t = {
    id = "labyrinth", cat = "loot", title = L.label, mins = m, solo = true, approx = L.approx and not learned,
    learned = learned, timingNote = own and "your avg" or nil, value = v,
    detail = fmt("%s%s%s", L.zone and (L.zone .. ". ") or "",
      #parts > 0 and ("Rewards " .. table.concat(parts, ", ") .. ".") or "Rewards not modelled yet.",
      L.note and (" " .. L.note) or ""),
  }
  if L.keyRequired and not self:KeysWorthIt() and self.AddHidden then
    local kt, at = self:KeyTier()
    self.AddHidden(tasks, t, fmt("Its chests need Coffer Keys: save them for Tier %d (item level %d+).", kt.tier, at))
    return
  end
  tasks[#tasks + 1] = Eff(t)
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

-- A box is a random slot. Once few slots can still use one it's a gamble (Sam's rule: keep the task, but say so
-- and name better uses for the Marl). Returns the short step and the full note, or nil.
function GS:MarlGamble()
  local A = D.agmera
  local use, all = 0, #self.slots
  for _, lv in ipairs(self.slots) do if lv < A.ilvl then use = use + 1 end end
  if use == 0 or use * 2 > all then return nil end
  return fmt("GAMBLE: only %d of your %d slots can still use a %d item", use, all, A.ilvl),
    fmt("This is a gamble: a box is a random slot, and only %d of your %d can still use a %d. Only do this if you have no other purpose for Voidlight Marl, like gearing alts or buying your weekly Nebulous Voidcore bonus roll (%s Marl from Orin Straylight).",
      use, all, A.ilvl, "2,000")
end

-- Voidlight Marl -> Agmera's Champion boxes: buy when you can afford one, else farm random Nightmare hunts.
function GS:AddAgmeraTasks(tasks)
  local A = D.agmera
  local info = A and C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo(A.currencyID)
  if not info then return end
  local marl = info.quantity or 0
  local gain = ToAvg(self:ItemGain(A.ilvl)) -- random slot, so this fades as slots pass 292
  if gain <= 0 then return end
  local short, long = self:MarlGamble()
  if marl >= A.cost then
    tasks[#tasks + 1] = Eff({ id = "agmera_buy", cat = "loot", solo = true, mins = 3, value = gain,
      count = floor(marl / A.cost), title = fmt("Buy Agmera's Champion box (%d)", A.ilvl),
      detail = fmt("You have %d Voidlight Marl; each box costs %d and holds one random Champion %d item. Warbound, so any of your characters can use it.",
        marl, A.cost, A.ilvl), steps = short and { short } or nil, notes = long and { long } or nil })
    return
  end
  local p
  for _, x in ipairs(D.prey) do if x.key == "nightmare" then p = x end end
  if not p or not self:PreyOk(p) then return end
  local hunts = ceil((A.cost - marl) / A.perHunt)
  local m, own = self:PreyMins(p)
  local steps = {}
  for i, s in ipairs(D.preySteps or {}) do steps[i] = s end
  if short then table.insert(steps, 1, short) end
  local t = { id = "agmera_farm", notes = long and { long } or nil, cat = "loot", solo = true, approx = true, mins = m, timingNote = own and "your avg" or nil,
    value = gain * A.perHunt / A.cost, count = hunts, steps = steps, src = { kind = "prey", id = "nightmare" },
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
      .. (hard and "Opens after a Tier 10 Delve with a life left." or "Opens after a Tier 7 Delve with a life left (non-bountiful, or DON'T USE YOUR KEY).")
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

---------------------------------------------------------------------------
-- Weekly meta quests: pick up, credit for matching tasks, turn in
---------------------------------------------------------------------------
local function Flagged(id) return C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(id) or false end
local function OnQuest(id) return C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(id) or false end

-- Is the quest offered on the Silvermoon map right now? true, or nil when the game doesn't say.
local askedOffers
local function Offered(id)
  local Q = C_QuestLine
  if not Q or not Q.GetAvailableQuestLines then return nil end
  if not askedOffers and Q.RequestQuestLinesForMap then askedOffers = true; pcall(Q.RequestQuestLinesForMap, 2393) end
  local ok, list = pcall(Q.GetAvailableQuestLines, 2393)
  for _, q in ipairs(ok and type(list) == "table" and list or {}) do if q.questID == id then return true end end
end

-- state: "done" | "ready" (turn in) | "on" | "open" | "absent" (its NPC didn't offer it this week).
-- Also returns the quest in your log (for Unity, the option you chose) and its remaining count and text.
function GS:WeeklyState(w)
  local list = w.options or { w }
  local done = Flagged(w.id)
  for _, o in ipairs(list) do
    if OnQuest(o.id) then
      local have, need, text = 0, 0, nil
      local ok, objs = pcall(C_QuestLog.GetQuestObjectives or function() end, o.id)
      for _, ob in ipairs(ok and type(objs) == "table" and objs or {}) do
        have, need = have + (ob.numFulfilled or 0), need + (ob.numRequired or 0)
      end
      if need > 0 then text = fmt("%d/%d", have, need) end
      local ready = C_QuestLog.ReadyForTurnIn and C_QuestLog.ReadyForTurnIn(o.id) or (need > 0 and have >= need)
      return ready and "ready" or "on", o, max(1, need - have), text
    end
    if Flagged(o.id) then done = true end
  end
  if done then return "done" end
  if (self:Progress().absent or {})[w.key] and not Offered(w.id) then return "absent" end
  return "open"
end

-- Avg-ilvl worth of an Apex Cache (its share of the first two gear caches, plus crests).
function GS:ApexValue()
  local open = 0
  for _, e in ipairs(D.events or {}) do
    if e.gear and e.gear.firstTwoOnly and not AnyFlagged(e.questIDs) then open = open + 1 end
  end
  local v = open > 0 and ToAvg(self:ItemGain(279)) * min(1, self:WeeklyLeft("caches", 2) / open) or 0
  return max(0.02, v + ToAvg(self.CrestGain and self:CrestGain("veteran", 20) or 0))
end

-- Best Unity option for this character, then a fallback (the game offers a different four each week).
function GS:UnityPicks()
  local out = {}
  local p = self:BestPrey()
  local hunts = p and self:WeeklyLeft("prey_" .. p.key, p.lootLimit) or 0
  local keysOk = self:KeysWorthIt()
  local keys = keysOk and self.keys and self.keys.available or 0
  local row = self.vault and self.vault.world
  local slotsLeft = false
  for _, s in ipairs(row and row.slots or {}) do if not s.unlocked then slotsLeft = true end end
  local prey = p and { "Prey", hunts > 0 and fmt("%d %s hunt%s still give gear", hunts, p.key, hunts == 1 and "" or "s") or "counts for the World vault" }
  local delves = { "Delves", keys > 0 and fmt("you have %d key%s", keys, keys == 1 and "" or "s") or slotsLeft and "fills your World vault" or "quick to do solo" }
  if not keysOk then delves[1] = "Delves (non-bountiful, or DON'T USE YOUR KEY)" end
  if prey and (hunts > 0 or keys == 0) then out = { prey, delves } else out = { delves, prey or nil } end
  if not self.db.soloOnly then out[#out + 1] = { "Dungeons" } end
  return out
end

function GS:AddWeeklyTasks(tasks)
  local pick, turn, value = {}, {}, 0
  for _, w in ipairs(D.weeklies or {}) do
    local state, q = self:WeeklyState(w)
    if state == "open" then
      value = value + self:ApexValue()
      local sure = Offered(w.id)
      if w.options then
        local o = self:UnityPicks()
        pick[#pick + 1] = fmt("%s (%s): choose %s%s. Not offered? %s", w.name, w.npc, o[1][1],
          o[1][2] and (", " .. o[1][2]) or "", o[2] and o[2][1] or "World Quests")
      else
        pick[#pick + 1] = fmt("%s (%s)%s: %s. Gives %s", w.name, w.npc, sure and "" or ", if offered", w.how, w.reward)
          .. (self:KeysWorthIt() and "" or fmt(". Delves under Tier %d: non-bountiful, or DON'T USE YOUR KEY", D.keys.minTier))
      end
    elseif state == "ready" then
      turn[#turn + 1] = fmt("%s to %s: %s", w.options and (w.name .. " (" .. (q.name or "?") .. ")") or w.name, w.npc, w.reward)
    end
  end
  if #turn > 0 then
    tasks[#tasks + 1] = Eff({ id = "weekly_turnin", cat = "loot", solo = true, mins = 3, first = true, steps = turn,
      value = #turn * self:ApexValue(), title = "Turn in your weekly quest" .. (#turn > 1 and "s" or ""),
      detail = "Both quest givers are by the Great Vault in Silvermoon." })
  end
  if #pick > 0 then
    tasks[#tasks + 1] = Eff({ id = "weekly_pickup", cat = "loot", solo = true, mins = 3, first = #turn == 0, steps = pick,
      value = value, approx = true, title = "Pick up your weekly quest" .. (#pick > 1 and "s" or ""),
      detail = "Do this first: your other tasks then count toward them. By the Great Vault in Silvermoon." })
  end
end

-- Below the key tier the Bountiful task is only a note. If a weekly quest wants Delves and the World vault
-- doesn't already ask for one, add a regular Delve so the quest still has a task.
function GS:AddWeeklyDelve(tasks)
  if self:KeysWorthIt() then return end
  for _, t in ipairs(tasks) do
    if t.id:find("^vault_world") and (t.title or ""):find("Delve", 1, true) then return end
  end
  for _, w in ipairs(D.weeklies or {}) do
    local state, q = self:WeeklyState(w)
    for _, m in ipairs(state == "on" and q.match or {}) do
      if m[1] == "^delve_regular$" then
        local tier = self:BestDelveTier(true)
        local mins, own = self:DelveMins(tier)
        tasks[#tasks + 1] = Eff({ id = "delve_regular", cat = "loot", solo = true, mins = mins, value = 0,
          timingNote = own and "your avg" or nil, title = fmt("T%d Delve (non-bountiful)", tier.tier),
          steps = { GS.NO_KEY, self:DelveWhy(tier) } })
        return
      end
    end
  end
end

-- Tasks that advance a weekly quest in your log get a share of its reward.
function GS:ApplyWeeklies(tasks)
  self:AddWeeklyDelve(tasks)
  for _, w in ipairs(D.weeklies or {}) do
    local state, q, left, text = self:WeeklyState(w)
    if state == "on" and q.match then
      local total = self:ApexValue()
      local need = w.runs or left
      for _, t in ipairs(tasks) do
        local hit = false
        for _, m in ipairs(q.match) do
          if (t.id or ""):find(m[1]) and (not m[2] or (t.title or ""):find(m[2], 1, true)) then hit = true end
        end
        if hit and not t.hidden and t.cat ~= "blocked" then
          local runs = tonumber((t.id:match("^vault_.*_(%d+)$"))) or 1
          t.value = (t.value or 0) + total * min(runs, need) / need
          t.eff = t.value / (max(1, t.mins or 1) / 60)
          t.detail = fmt("Also counts for %s%s. %s", w.name:match("^(Unity)") or w.name, text and (" (" .. text .. ")") or "", t.detail or "")
        end
      end
    end
  end
end

-- Standing at a quest giver who doesn't offer the quest: stop suggesting it until the weekly reset.
local talk = CreateFrame("Frame")
talk:RegisterEvent("GOSSIP_SHOW")
talk:SetScript("OnEvent", function()
  if not GS.db or not C_GossipInfo or not C_GossipInfo.GetAvailableQuests then return end
  local name = UnitName and UnitName("npc")
  local guid = UnitGUID and UnitGUID("npc")
  if issecretvalue and (issecretvalue(name) or issecretvalue(guid)) then return end
  local npc = guid and tonumber((guid:match("%-(%d+)%-%x+$")))
  for _, w in ipairs(D.weeklies or {}) do
    if name == w.npc or (npc and npc == w.npcID) then
      local offered = false
      for _, q in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do if q.questID == w.id then offered = true end end
      local p = GS:Progress()
      p.absent = p.absent or {}
      p.absent[w.key] = not offered or nil
    end
  end
end)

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
  for _, w in ipairs(D.weeklies or {}) do
    local state, q, _, text = self:WeeklyState(w)
    out[#out + 1] = fmt("%s=%s %s %s offered=%s", w.key, state, q and tostring(q.name) or "", text or "", tostring((Offered(w.id))))
  end
  for _, inv in ipairs({ 1, 3, 5, 7, 10 }) do
    local link = GetInventoryItemLink("player", inv)
    local id = link and select(16, C_Item.GetItemInfo(link))
    if id and id > 0 then
      out[#out + 1] = fmt("set slot %d: %d %s %s", inv, id, tostring((self:SetName(id))), self:IsSeasonTier(id) and "tier" or "NOT this season's tier")
    end
  end
  local marl = D.agmera and C_CurrencyInfo.GetCurrencyInfo(D.agmera.currencyID)
  out[#out + 1] = "marl=" .. tostring(marl and marl.quantity)
  T:AddLog("season", table.concat(out, "; "))
end

---------------------------------------------------------------------------
-- Waypoints
---------------------------------------------------------------------------
-- Nearest Bountiful Delve the map lists: your own zone first, then by distance, then any.
function GS:BountifulSpot()
  local P = C_AreaPoiInfo
  if not (P and P.GetDelvesForMap and P.GetAreaPOIInfo) then return nil end
  local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local function World(map, x, y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x, y))
    if ok and cont and pos and pos.GetXY then local wx, wy = pos:GetXY(); return cont, wx, wy end
  end
  local pc, px, py
  local mine = here and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(here, "player")
  if mine and mine.GetXY then pc, px, py = World(here, mine:GetXY()) end
  local ids = {}
  for id in pairs(self:WorldQuestMaps()) do ids[#ids + 1] = id end
  table.sort(ids)
  local best, bestScore
  for _, map in ipairs(ids) do
    local ok, list = pcall(P.GetDelvesForMap, map)
    for _, poi in ipairs(ok and type(list) == "table" and list or {}) do
      local ok2, i = pcall(P.GetAreaPOIInfo, map, poi)
      if ok2 and i and i.position and i.position.GetXY and (i.atlasName or ""):find("bountiful") then
        local x, y = i.position:GetXY()
        local score = map == here and 1e9 or 2e9
        local c, wx, wy = World(map, x, y)
        if c and c == pc and wx and px then score = ((wx - px) ^ 2 + (wy - py) ^ 2) ^ 0.5 end
        if not bestScore or score < bestScore then best, bestScore = { map = map, x = x, y = y, title = i.name }, score end
      end
    end
  end
  return best
end

-- Where a task happens: { map, x (0-1), y (0-1), title }, or nil when there's nowhere useful to point.
function GS:WayFor(t)
  if not t then return nil end
  if t.way then return t.way end
  local id, title = t.id or "", t.title or ""
  local key
  local isPrey = id:find("^prey_") or id == "agmera_farm" or (id:find("^vault_world") and title:find("Prey", 1, true))
  if isPrey then
    if self.preySpot then return self.preySpot end
    key = "prey"
  elseif id == "delve" or (id:find("^vault_world") and title:find("Bountiful", 1, true)) then
    return self:BountifulSpot()
  end
  local W, best = D.waypoints or {}, nil
  if key then best = W[key]
  elseif W[id] then best = W[id]
  else
    local len = 0
    for k, w in pairs(W) do if #k > len and k:sub(-1) == "_" and id:sub(1, #k) == k then best, len = w, #k end end
  end
  return best and { map = best[1], x = best[2] / 100, y = best[3] / 100, title = best[4] } or nil
end

-- Set it in TomTom, or with the game's own map pin and arrow. Only GearScout's previous TomTom waypoint is
-- replaced. (The game itself allows a single map pin, so without TomTom that one is moved.)
function GS:SetWaypoint(t)
  local w = self:WayFor(t)
  local how
  if w then
    local label = "GearScout: " .. (w.title or t.title or "task")
    local TT = _G.TomTom
    if TT and TT.AddWaypoint then
      if self.wayUID and TT.RemoveWaypoint then pcall(TT.RemoveWaypoint, TT, self.wayUID) end
      self.wayUID = nil
      local ok, uid = pcall(TT.AddWaypoint, TT, w.map, w.x, w.y,
        { title = label, from = "GearScout", persistent = false, minimap = true, world = true, crazy = true })
      if ok and uid then self.wayUID, how = uid, "TomTom" end
    end
    if not how and C_Map and C_Map.SetUserWaypoint and UiMapPoint
      and (not C_Map.CanSetUserWaypointOnMap or C_Map.CanSetUserWaypointOnMap(w.map)) then
      local ok = pcall(function() C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(w.map, w.x, w.y)) end)
      if ok then
        how = "map pin"
        if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
      end
    end
  end
  print("|cffffd100GearScout:|r " .. (how and fmt("waypoint set: %s (%.1f, %.1f)", w.title or t.title or "task", w.x * 100, w.y * 100)
    or "couldn't set a waypoint for this task."))
  local T = ns.Tracker
  if T and T.AddLog then
    pcall(T.AddLog, T, "way", fmt("%s | %s | %s", t.id or "?", w and fmt("map %s %.1f %.1f %s", tostring(w.map), w.x * 100, w.y * 100, w.title or "") or "none", how or "failed"))
  end
  return how
end

---------------------------------------------------------------------------
function GS:AddExtraTasks(tasks)
  local function Try(f)
    local ok, err = pcall(f, self, tasks)
    if not ok and self.db and self.db.debug then print("|cffff6060GearScout:|r " .. tostring(err)) end
  end
  Try(self.AddWeeklyTasks)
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
