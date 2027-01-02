-- GearScout core: scans gear / vault / currencies, builds and scores the task list.
local ADDON, ns = ...
local D = ns.Data
local GS = {}
ns.GS = GS

local max, min, floor, fmt = math.max, math.min, math.floor, string.format
local unpack = unpack or table.unpack

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------
local DEFAULTS = {
  sort = "recommended", -- recommended | time | upgrade | efficiency
  budget = 60,          -- minutes available today
  soloOnly = false,
  maxKey = nil,         -- nil = auto from item level
  raidMax = nil,        -- nil = auto; or "none" | "lfr" | "normal" | "heroic" | "mythic"
  currencyIDs = {},
  dungeonRole = "auto",
  showHidden = false,
}

function GS:InitDB()
  GearScoutDB = GearScoutDB or {}
  for k, v in pairs(DEFAULTS) do
    if GearScoutDB[k] == nil then
      GearScoutDB[k] = type(v) == "table" and {} or v
    end
  end
  self.db = GearScoutDB
end

---------------------------------------------------------------------------
-- Gear scan
---------------------------------------------------------------------------
-- One entry per loot "slot type"; rings and trinkets use the weaker of the pair.
local SLOT_TYPES = {
  { 1 }, { 2 }, { 3 }, { 15 }, { 5 }, { 9 }, { 10 }, { 6 }, { 7 }, { 8 },
  { 11, 12 }, { 13, 14 }, { 16 }, { 17 },
}
local TWO_HAND = { INVTYPE_2HWEAPON = true, INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true }

local function LinkIlvl(link)
  if not link or not C_Item or not C_Item.GetDetailedItemLevelInfo then return nil end
  return C_Item.GetDetailedItemLevelInfo(link)
end

function GS:ScanGear()
  local _, equipped = GetAverageItemLevel()
  self.avg = equipped or 0
  local floorIlvl = self.avg - 30
  local slots = {}
  for _, group in ipairs(SLOT_TYPES) do
    local worst, skip
    for _, inv in ipairs(group) do
      local link = GetInventoryItemLink("player", inv)
      if inv == 17 and not link then
        local mh = GetInventoryItemLink("player", 16)
        if mh then
          local equipLoc = select(4, C_Item.GetItemInfoInstant(mh))
          if TWO_HAND[equipLoc] then skip = true end
        end
      end
      local lvl = LinkIlvl(link) or floorIlvl
      if not worst or lvl < worst then worst = lvl end
    end
    if not skip then slots[#slots + 1] = worst end
  end
  self.slots = slots
end

-- Expected ilvl gain (summed over the slot that upgrades) for one random item at ilvl r.
function GS:ItemGain(r)
  local sum = 0
  for _, s in ipairs(self.slots) do sum = sum + max(0, r - s) end
  return sum / #self.slots
end

-- Expected best gain when choosing one of several random items (Great Vault pick).
function GS:BestOf(ilvls)
  if #ilvls == 0 then return 0 end
  local n = #self.slots
  local dists, seen, values = {}, { [0] = true }, { 0 }
  for i, r in ipairs(ilvls) do
    local d = {}
    for j, s in ipairs(self.slots) do
      local g = max(0, r - s)
      d[j] = g
      if not seen[g] then seen[g] = true; values[#values + 1] = g end
    end
    dists[i] = d
  end
  table.sort(values)
  local e = 0
  for j = 2, #values do
    local prev, p = values[j - 1], 1
    for _, d in ipairs(dists) do
      local c = 0
      for _, g in ipairs(d) do if g <= prev then c = c + 1 end end
      p = p * (c / n)
    end
    e = e + (values[j] - prev) * (1 - p)
  end
  return e
end

-- Convert summed slot gain to change in average equipped item level.
local function ToAvg(g) return g / D.ilvlSlots end

---------------------------------------------------------------------------
-- Great Vault scan
---------------------------------------------------------------------------
local function RowType(key)
  local E = Enum and Enum.WeeklyRewardChestThresholdType
  if key == "raid" then return E and E.Raid or 3 end
  if key == "dungeon" then return E and E.Activities or 1 end
  return E and E.World or 6
end

function GS:ScanVault()
  self.vault = {}
  for _, key in ipairs({ "raid", "dungeon", "world" }) do
    local acts = (C_WeeklyRewards and C_WeeklyRewards.GetActivities(RowType(key))) or {}
    table.sort(acts, function(a, b) return (a.index or 0) < (b.index or 0) end)
    local row = { key = key, progress = 0, slots = {} }
    for _, a in ipairs(acts) do
      row.progress = max(row.progress, a.progress or 0)
      local unlocked = (a.progress or 0) >= (a.threshold or 1)
      local ilvl
      if unlocked then
        local link = C_WeeklyRewards.GetExampleRewardItemHyperlinks(a.id)
        ilvl = LinkIlvl(link) or D.vaultFallbackIlvl[key]
      end
      row.slots[#row.slots + 1] = { threshold = a.threshold, unlocked = unlocked, ilvl = ilvl }
    end
    if #row.slots == 0 then
      for _, t in ipairs(D.vaultThresholds[key]) do
        row.slots[#row.slots + 1] = { threshold = t, unlocked = false }
      end
    end
    self.vault[key] = row
  end
end

---------------------------------------------------------------------------
-- Currencies (looked up by name, IDs cached)
---------------------------------------------------------------------------
function GS:CurrencyID(name)
  local ids = self.db.currencyIDs
  if ids[name] then return ids[name] end
  if not C_CurrencyInfo or not C_CurrencyInfo.GetCurrencyListSize then return nil end
  for i = 1, C_CurrencyInfo.GetCurrencyListSize() do
    local info = C_CurrencyInfo.GetCurrencyListInfo(i)
    if info and not info.isHeader and info.name and info.name:find(name, 1, true) then
      local link = C_CurrencyInfo.GetCurrencyListLink(i)
      local id = link and C_CurrencyInfo.GetCurrencyIDFromLink(link)
      if id then ids[name] = id; return id end
    end
  end
end

function GS:CurrencyInfo(name)
  local id = self:CurrencyID(name)
  local info = id and C_CurrencyInfo.GetCurrencyInfo(id)
  if not info then return { quantity = 0, earned = 0, cap = 0, found = false } end
  return {
    quantity = info.quantity or 0,
    earned = info.quantityEarnedThisWeek or 0,
    cap = info.maxWeeklyQuantity or 0,
    found = true,
  }
end

function GS:ScanKeys()
  local K = D.keys
  local shards = self:CurrencyInfo(K.shardCurrencyName)
  local keys = self:CurrencyInfo(K.keyCurrencyName)
  local cap = (shards.cap > 0) and shards.cap or K.weeklyShardCap
  self.keys = {
    keys = keys.quantity,
    shards = shards.quantity,
    shardRoom = max(0, cap - shards.earned),
    found = shards.found or keys.found,
  }
  self.keys.available = self.keys.keys + floor(self.keys.shards / K.shardsPerKey)
  -- fastest shard source
  local best
  for _, s in ipairs(K.sources) do
    local rate = s.shards / s.mins
    if not best or rate > best.rate then best = { rate = rate, src = s } end
  end
  self.keys.best = best
  self.keys.minsPerKey = best and (K.shardsPerKey / best.rate) or nil
end

---------------------------------------------------------------------------
-- Raid lockout
---------------------------------------------------------------------------
function GS:RaidKills(diffID)
  for i = 1, (GetNumSavedInstances and GetNumSavedInstances() or 0) do
    local name, _, _, difficulty, locked, _, _, _, _, _, numEnc, encProgress = GetSavedInstanceInfo(i)
    if name == D.raid.name and difficulty == diffID and locked then
      return encProgress or 0, numEnc
    end
  end
  return 0
end

---------------------------------------------------------------------------
-- Capability
---------------------------------------------------------------------------
-- Suggested once you're within `slack` item levels of the comfortable ilvl.
function GS:Ok(minIlvl)
  local slack = self.db.ilvlSlack or D.ilvlSlack or 0
  return self.avg >= (minIlvl or 0) - slack
end

function GS:IsFresh() return self.avg < (D.freshIlvl or 250) end

local ROLE_LABEL = { TANK = "Tank", HEALER = "Healer", DAMAGER = "DPS" }
GS.ROLE_LABEL = ROLE_LABEL

function GS:AvailableRoles()
  local have, out = {}, {}
  local n = GetNumSpecializations and GetNumSpecializations() or 0
  for i = 1, n do
    local role = select(5, GetSpecializationInfo(i))
    if role then have[role] = true end
  end
  for _, r in ipairs({ "TANK", "HEALER", "DAMAGER" }) do if have[r] then out[#out + 1] = r end end
  if #out == 0 then out[1] = "DAMAGER" end
  return out
end

-- Role you'll queue as for group content: the saved choice, or your current spec's role.
function GS:DungeonRole()
  local r = self.db.dungeonRole
  if r and r ~= "auto" then return r end
  local spec = GetSpecialization and GetSpecialization()
  local role = spec and GetSpecializationRole and GetSpecializationRole(spec)
  return role or "DAMAGER"
end

-- Learned data from Tracker.lua (your own runs / loot); nil when not enough samples yet.
local function TrackerCall(name, ...)
  local T = ns.Tracker
  if T and T[name] then
    local ok, v = pcall(T[name], T, ...)
    if ok then return v end
  end
end

-- Minutes for an activity: your own median when known, else the data default.
function GS:TimeOf(key, default)
  local avg = key and TrackerCall("AvgMins", key)
  if avg and avg > 0 then
    return avg, true
  end
  return default, false
end

-- Item level for a source: learned from your loot when known, else the data default.
function GS:IlvlOf(key, default)
  local v = key and TrackerCall("LearnedIlvl", key)
  if v and v > 0 then return v, true end
  return default, false
end

function GS:QueueMins(kind, share)
  if not kind then return 0 end
  local role = self:DungeonRole()
  local learned = kind == "finder" and TrackerCall("QueueMins", "finder", role)
  local q = D.queueMins[kind]
  return (learned or (q and q[role]) or 0) * (share or 1)
end

-- Each returns minutes, and true when based on your own runs.
function GS:DungeonMins(d)
  local m, own = self:TimeOf("dng_" .. d.key, d.mins)
  return m + self:QueueMins(d.queue), own
end
function GS:KeyMins(k)
  local m, own = self:TimeOf("mplus_" .. k.level, k.mins)
  return m + self:QueueMins(D.keystoneQueue), own
end
function GS:BossMins(diff)
  local m, own = self:TimeOf("raid_" .. diff.key .. "_boss", diff.minsPerBoss)
  return m + self:QueueMins(diff.queue, diff.queueShare), own
end
function GS:DelveMins(t) return self:TimeOf("delve_" .. t.tier, t.mins) end
function GS:PreyMins(p) return self:TimeOf("prey_" .. p.key, p.mins) end
local function Own(flag) return flag and "your avg" or nil end
GS.OwnNote = Own

function GS:MaxKey()
  if self.db.soloOnly then return nil end
  if self.db.maxKey then return self.db.maxKey end
  local best
  for _, k in ipairs(D.keystones) do
    if self:Ok(k.minIlvl) then best = k.level end
  end
  return best
end

local RAID_ORDER = { none = 0, lfr = 1, normal = 2, heroic = 3, mythic = 4 }

function GS:RaidAllowed(diff, index)
  if self.db.soloOnly then return false end
  if self.db.raidMax then return index <= (RAID_ORDER[self.db.raidMax] or 0) end
  return self:Ok(diff.minIlvl)
end

-- Highest delve tier finished this week (0 if none).
function GS:ClearedDelve()
  local T, best = ns.Tracker, 0
  if T and T.Delves then
    for tier = 1, D.delves[#D.delves].tier do
      local ok, n = pcall(T.Delves, T, tier)
      if ok and (n or 0) > 0 then best = tier end
    end
  end
  return best
end

-- Highest tier your item level supports, or that you've already finished this week.
function GS:BestDelveTier(capAt8)
  local best, cleared = D.delves[1], self:ClearedDelve()
  for _, t in ipairs(D.delves) do
    if (self:Ok(t.minIlvl) or t.tier <= cleared) and (not capAt8 or t.tier <= 8) then best = t end
  end
  return best
end

-- The tier where Coffer Keys are worth spending, and the item level it opens at for you.
function GS:KeyTier()
  for _, t in ipairs(D.delves) do
    if t.tier == D.keys.minTier then return t, t.minIlvl - (self.db.ilvlSlack or D.ilvlSlack or 0) end
  end
end

function GS:KeysWorthIt() return self:BestDelveTier(true).tier >= D.keys.minTier end

GS.NO_KEY = fmt("In a Bountiful one? DON'T USE YOUR KEY: save it for Tier %d", D.keys.minTier)

-- Why this tier: nil once you're at the key tier.
function GS:DelveWhy(tier)
  if tier.tier >= D.keys.minTier then return nil end
  local kt, at = self:KeyTier()
  return fmt("T%d for now: your item level is %d, T%d opens at %d. Go higher if it feels easy",
    tier.tier, floor(self.avg), kt.tier, at)
end

-- Notes for delves at the key tier: the goal, and what T11 adds.
function GS:DelveNotes()
  local out = { fmt("T%d already gives the best Delve gear and Vault reward. Too hard? Do the highest tier you're comfortable with, but under T%d DON'T USE YOUR KEY.",
    D.keys.minTier, D.keys.minTier) }
  local top = D.delves[#D.delves]
  if self:Ok(top.minIlvl) and top.note then out[#out + 1] = top.note end
  return out
end

---------------------------------------------------------------------------
-- Task building
---------------------------------------------------------------------------
local function Add(tasks, t)
  t.value = t.value or 0
  t.mins = max(1, t.mins or 1)
  t.eff = t.value / (t.mins / 60)
  tasks[#tasks + 1] = t
  return t
end

function GS:WeeklyLeft(key, limit)
  local T = ns.Tracker
  if T and T.Remaining then
    local ok, n = pcall(T.Remaining, T, key, limit)
    if ok and n then return n end
  end
  return limit
end

function GS:AddDelveTasks(tasks)
  local tier = self:BestDelveTier(true)
  local loot, learned = self:IlvlOf("delve_" .. tier.tier, tier.loot)
  local dmins, downs = self:DelveMins(tier)
  local value = ToAvg(self:ItemGain(loot))
  local k = self.keys
  if not self:KeysWorthIt() then
    local kt, at = self:KeyTier()
    Add(tasks, {
      id = "delve", cat = "blocked", mins = dmins, value = 0, solo = true,
      title = fmt("Save your Coffer Keys for Tier %d (item level %d+)", kt.tier, at),
      detail = fmt("%s A Tier %d chest gives %d gear; Tier %d gives only %d.",
        k.available > 0 and fmt("You have %d key%s: hold on to %s.", k.available, k.available == 1 and "" or "s",
          k.available == 1 and "it" or "them") or "No keys yet, and no rush.", kt.tier, kt.loot, tier.tier, tier.loot),
      notes = { self:DelveWhy(tier) .. "." },
    })
    return
  end
  local title = fmt("Bountiful Delve T%d", tier.tier)
  if k.available > 0 then
    Add(tasks, {
      id = "delve", cat = "loot", title = title, mins = dmins, value = value, learned = learned, timingNote = Own(downs),
      count = k.available, solo = true, src = { kind = "delve", id = tier.tier },
      detail = fmt("Loot %d. Uses 1 Restored Coffer Key (%d available).", loot, k.available),
    })
  elseif k.shardRoom >= D.keys.shardsPerKey and k.minsPerKey then
    local need = D.keys.shardsPerKey - (k.shards % D.keys.shardsPerKey)
    local keyMins = need / k.best.rate
    Add(tasks, {
      id = "delve", cat = "prereq", title = title .. " (earn a key first)",
      mins = dmins + keyMins, value = value, solo = true, src = { kind = "delve", id = tier.tier },
      learned = learned, timingNote = Own(downs),
      detail = fmt("Step 1: %d more shards — fastest is %s (~%d min). Step 2: T%d Bountiful for %d loot.",
        need, k.best.src.label:lower(), floor(keyMins + 0.5), tier.tier, loot),
      notes = { D.keys.vendorNote, "Prey hunts also give " .. D.preyShards .. " shards." },
    })
  else
    Add(tasks, {
      id = "delve", cat = "blocked", title = title .. " (no keys left this week)",
      mins = dmins, value = 0, solo = true,
      detail = "Shard cap reached and no keys in bags.", notes = { D.keys.vendorNote },
    })
  end
  local last = tasks[#tasks]
  last.notes = last.notes or {}
  for _, n in ipairs(self:DelveNotes()) do table.insert(last.notes, n) end
end

function GS:PreyOk(p)
  return self:Ok(self:DungeonRole() == "TANK" and p.tankIlvl or p.minIlvl)
end

-- Highest Prey difficulty worth trying at your gear and role (D.prey runs easy to hard).
function GS:BestPrey()
  local best
  for _, p in ipairs(D.prey) do if self:PreyOk(p) then best = p end end
  return best
end

-- One Prey task at a time: the hardest difficulty you should try; once its two gear hunts are done, the
-- next one down if its gear would still help you, else the hardest again for crests and Vault credit.
function GS:AddPreyTasks(tasks)
  local best, pick = self:BestPrey(), nil
  if not best then return end
  local lefts, easier = {}, nil
  local reached = false
  for i = #D.prey, 1, -1 do
    local p = D.prey[i]
    if p == best then reached = true end
    if reached then
      lefts[p.key] = self:WeeklyLeft("prey_" .. p.key, p.lootLimit)
      if not pick and lefts[p.key] > 0 and self:ItemGain((self:IlvlOf("prey_" .. p.key, p.loot))) > 0 then pick = p end
      if i == 1 or p ~= best then easier = easier or p.label end
    end
  end
  pick = pick or best
  local p, left = pick, lefts[pick.key]
  local loot, learned = self:IlvlOf("prey_" .. p.key, p.loot)
  local pm, own = self:PreyMins(p)
  local tip = ""
  if p == best and p.key ~= "normal" then
    tip = fmt(" Go for the hardest you can: if it's going badly, drop to %s.%s", easier,
      p.key == "nightmare" and " Nightmare unlocks at Prey rank 4." or "")
  elseif p ~= best then
    tip = fmt(" Your %s gear is done for the week.", best.label)
  end
  local notes
  if p.key == "nightmare" and not (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
    and C_QuestLog.IsQuestFlaggedCompleted(D.nightmarishTask or 0)) then
    notes = { "If Astalor offers \"A Nightmarish Task\", take it: it gives a Scalebound Herald's Flute, said to summon Azta'rec inside a Delve for a Hero item." }
  end
  Add(tasks, {
    id = "prey_" .. p.key, cat = "loot", title = p.label, mins = pm, solo = true,
    learned = learned, timingNote = Own(own), notes = notes,
    value = left > 0 and ToAvg(self:ItemGain(loot)) or 0, count = math.max(1, left),
    src = { kind = "prey", id = p.key }, steps = p.key ~= "normal" and D.preySteps or nil,
    detail = (left > 0
      and fmt("Loot %d (%d/%d gear left this week). +%d key shards. World vault %d.",
        loot, left, p.lootLimit, D.preyShards, p.vault)
      or fmt("Gear capped this week \226\128\148 still crests, %d key shards, World vault %d.", D.preyShards, p.vault)) .. tip,
  })
end

local function Hidden(tasks, t, reason)
  t.hidden, t.reason, t.detail, t.value, t.mins = true, reason, reason, 0, t.mins or 1
  t.eff = 0
  tasks[#tasks + 1] = t
end
GS.AddHidden = Hidden

function GS:RoleNote(kind)
  if not kind then return "" end
  return fmt(" Queue as %s: ~%d min.", ROLE_LABEL[self:DungeonRole()] or "DPS", floor(self:QueueMins(kind) + 0.5))
end

function GS:AddDungeonTasks(tasks)
  if self.db.soloOnly then return end
  local req = D.queueRequirements or {}
  for _, d in ipairs(D.dungeons) do
    local hardReq = d.key == "heroic" and req.heroicDungeonIlvl or (d.key == "m0" and req.m0Ilvl) or nil
    -- Fresh characters: show finder content whenever the game lets you queue.
    local ok = self:Ok(d.minIlvl) or (self:IsFresh() and d.queue == "finder" and (not hardReq or self.avg >= hardReq))
    local dm, own = self:DungeonMins(d)
    if hardReq and self.avg < hardReq then
      Hidden(tasks, { id = "dng_" .. d.key, cat = "loot", title = d.label, mins = dm },
        fmt("The game requires ilvl %d to queue (you're %.0f).", hardReq, self.avg))
    elseif not ok then
      Hidden(tasks, { id = "dng_" .. d.key, cat = "loot", title = d.label, mins = dm },
        fmt("Usually needs ilvl %d+ (you're %.0f).", d.minIlvl, self.avg))
    else
      local loot, learned = self:IlvlOf("dng_" .. d.key, d.loot)
      Add(tasks, {
        id = "dng_" .. d.key, cat = "loot", title = d.label, mins = dm, src = { kind = d.key },
        value = ToAvg(d.drops * self:ItemGain(loot)), learned = learned, timingNote = Own(own),
        detail = fmt("Loot %d. Counts for Dungeon vault (%d).%s%s", loot, d.vault,
          self:RoleNote(d.queue), d.note and (" " .. d.note) or ""),
        approx = d.approx and not learned,
      })
    end
  end
  local mk = self:MaxKey()
  if mk then
    local key
    for _, k in ipairs(D.keystones) do if k.level <= mk then key = k end end
    if key then
      Add(tasks, {
        id = "mplus", cat = "loot", title = fmt("Mythic+ %d", key.level), mins = (self:KeyMins(key)),
        timingNote = Own(select(2, self:KeyMins(key))),
        src = { kind = "keystone", id = key.level },
        value = ToAvg(D.keystoneDrops * self:ItemGain(key.loot)),
        detail = fmt("End-of-run loot %d. Vault %d.%s", key.loot, key.vault, self:RoleNote(D.keystoneQueue)),
        notes = key.note and { key.note } or nil,
      })
    end
  else
    local k = D.keystones[1]
    Hidden(tasks, { id = "mplus", cat = "loot", title = fmt("Mythic+ %d", k.level), mins = self:KeyMins(k) },
      fmt("Usually needs ilvl %d+ (you're %.0f). /gsc key %d to show it anyway.", k.minIlvl, self.avg, k.level))
  end
end

function GS:AddRaidTasks(tasks)
  local shownNext = false
  for i, diff in ipairs(D.raid.difficulties) do
    local lfrReq = diff.key == "lfr" and (D.queueRequirements or {}).lfrIlvl
    if lfrReq and self.avg < lfrReq and not self.db.soloOnly then
      shownNext = true
      Hidden(tasks, { id = "raid_" .. diff.key, cat = "loot", title = diff.label .. ": next boss",
        mins = self:BossMins(diff) }, fmt("The game requires ilvl %d to queue (you're %.0f).", lfrReq, self.avg))
    elseif not self:RaidAllowed(diff, i) then
      if not shownNext and not self.db.soloOnly and not self.db.raidMax then
        shownNext = true
        Hidden(tasks, { id = "raid_" .. diff.key, cat = "loot", title = diff.label .. ": next boss",
          mins = self:BossMins(diff) }, fmt("Usually needs ilvl %d+ (you're %.0f).", diff.minIlvl, self.avg))
      end
    else
      local killed = self:RaidKills(diff.diffID)
      if killed < D.raid.bosses then
        local tier = D.raid.bossTier[killed + 1]
        local ilvl = diff.loot[tier]
        Add(tasks, {
          id = "raid_" .. diff.key, cat = "loot", title = diff.label .. ": next boss",
          mins = (self:BossMins(diff)), value = ToAvg(diff.drops * self:ItemGain(ilvl)),
          timingNote = Own(select(2, self:BossMins(diff))),
          src = { kind = "raid", id = diff.key },
          count = D.raid.bosses - killed,
          detail = fmt("Boss %d of %d drops %d. %d left this lockout.%s", killed + 1, D.raid.bosses, ilvl,
            D.raid.bosses - killed, diff.queue == "finder" and self:RoleNote("finder") or ""),
        })
      end
    end
  end
end

function GS:AddCacheTasks(tasks)
  local c = D.caches
  if D.events and #D.events > 0 then return end -- the weekly events list covers caches
  local left = self:WeeklyLeft("caches", c.count)
  local cl, learned = self:IlvlOf("caches", c.loot)
  local value = ToAvg(self:ItemGain(cl))
  if value > 0 and left > 0 then
    Add(tasks, {
      id = "caches", cat = "loot", title = c.label, mins = c.mins, value = value, solo = true,
      count = left, approx = c.approx and not learned,
      detail = fmt("%d of the first %d gear caches left this week (gear %d).", left, c.count, cl),
      learned = learned,
    })
  end
end

-- Options that progress each vault row, filtered by capability.
function GS:VaultOptions(key)
  local opts = {}
  if key == "world" then
    local t = self:BestDelveTier(true)
    local keysOk = self:KeysWorthIt()
    local notes = keysOk and self:DelveNotes() or {}
    if keysOk then table.insert(notes, 1, "Regular delves count \226\128\148 save keys for Bountiful runs.") end
    opts[#opts + 1] = { label = fmt(keysOk and "T%d Delve (regular)" or "T%d Delve (non-bountiful)", t.tier), vault = t.vault, mins = (self:DelveMins(t)), solo = true,
      src = { kind = "delve", id = t.tier },
      notes = notes, steps = not keysOk and { GS.NO_KEY, self:DelveWhy(t) } or nil }
    if keysOk and self.keys.available > 0 then
      opts[#opts + 1] = { label = fmt("T%d Bountiful Delve", t.tier), vault = t.vault, mins = (self:DelveMins(t)), solo = true,
        src = { kind = "delve", id = t.tier },
        loot = t.loot, drops = 1, lootLimit = self.keys.available }
    end
    do -- only the hardest hunt you should try
      local p = self:BestPrey()
      if p then
        opts[#opts + 1] = { label = p.label, vault = p.vault, mins = (self:PreyMins(p)), solo = true,
          loot = p.loot, drops = 1, lootLimit = self:WeeklyLeft("prey_" .. p.key, p.lootLimit),
          src = { kind = "prey", id = p.key } }
      end
    end
    local rs
    for _, r in ipairs(D.ritualSites) do if self:Ok(r.minIlvl) then rs = r end end
    if rs then
      opts[#opts + 1] = { label = fmt("Ritual Site T%d", rs.tier), vault = rs.vault, mins = rs.mins,
        solo = true, approx = rs.approx, src = { kind = "ritual", id = rs.tier } }
    end
  elseif key == "dungeon" and not self.db.soloOnly then
    for _, d in ipairs(D.dungeons) do
      if self:Ok(d.minIlvl) then
        opts[#opts + 1] = { label = d.label, vault = d.vault, mins = self:DungeonMins(d), loot = d.loot, drops = d.drops,
          approx = d.approx, src = { kind = d.key } }
      end
    end
    local mk = self:MaxKey()
    for _, k in ipairs(D.keystones) do
      if mk and k.level <= mk then
        opts[#opts + 1] = { label = fmt("Mythic+ %d", k.level), vault = k.vault, mins = self:KeyMins(k),
          loot = k.loot, drops = D.keystoneDrops, src = { kind = "keystone", id = k.level } }
      end
    end
  elseif key == "raid" then
    for i, diff in ipairs(D.raid.difficulties) do
      if self:RaidAllowed(diff, i) then
        opts[#opts + 1] = { label = diff.label .. " bosses", vault = diff.vault, mins = self:BossMins(diff),
          loot = diff.loot[2], drops = diff.drops, approx = diff.approxVault, src = { kind = "raid", id = diff.key } }
      end
    end
  end
  return opts
end

local ROW_LABEL = { raid = "Raid", dungeon = "Dungeons", world = "World" }

function GS:AddVaultTasks(tasks)
  local base = {}
  for _, row in pairs(self.vault) do
    for _, s in ipairs(row.slots) do if s.unlocked then base[#base + 1] = s.ilvl end end
  end
  local baseBest = self:BestOf(base)

  for key, row in pairs(self.vault) do
    local rowTasks = {}
    local rowLow
    for _, s in ipairs(row.slots) do
      if s.unlocked and (not rowLow or s.ilvl < rowLow) then rowLow = s.ilvl end
    end
    for _, opt in ipairs(self:VaultOptions(key)) do
      -- candidate run counts: unlock the next slot, or fully re-grade a slot at this level
      local cands = {}
      for _, s in ipairs(row.slots) do
        local unlockN = s.threshold - row.progress
        if unlockN > 0 then cands[unlockN] = true end
        cands[s.threshold] = true
      end
      for n in pairs(cands) do
        local list, changed = {}, {}
        for other, r2 in pairs(self.vault) do
          if other ~= key then
            for _, s in ipairs(r2.slots) do if s.unlocked then list[#list + 1] = s.ilvl end end
          end
        end
        for i, s in ipairs(row.slots) do
          local new
          if n >= s.threshold then
            new = max(s.ilvl or 0, opt.vault)
          elseif row.progress + n >= s.threshold then
            new = s.unlocked and s.ilvl or min(opt.vault, rowLow or opt.vault)
          end
          if new then
            list[#list + 1] = new
            if new ~= s.ilvl then changed[#changed + 1] = fmt("slot %d → %d", i, new) end
          end
        end
        local vaultValue = self:BestOf(list) - baseBest
        local lootValue = 0
        if opt.loot then
          local runs = min(n, opt.lootLimit or n)
          lootValue = runs * opt.drops * self:ItemGain(opt.loot)
        end
        local value = ToAvg(vaultValue + lootValue)
        if #changed > 0 and vaultValue > 0.01 then
          rowTasks[#rowTasks + 1] = {
            id = fmt("vault_%s_%s_%d", key, opt.label, n), group = "vault_" .. key, cat = "vault",
            title = fmt("Vault %s: %d× %s", ROW_LABEL[key], n, opt.label),
            mins = n * opt.mins, value = value, solo = opt.solo, approx = opt.approx,
            vaultPart = ToAvg(vaultValue),
            src = opt.src and { kind = opt.src.kind, id = opt.src.id, runs = n } or nil,
            detail = fmt("%s (have %d/%d). Vault item arrives next reset.",
              table.concat(changed, ", "), row.progress, row.slots[#row.slots].threshold),
            notes = opt.notes and { unpack(opt.notes) } or nil, steps = opt.steps, -- copied: ApplyCrests adds to notes
          }
        end
      end
    end
    -- drop dominated alternatives (another option is both faster and at least as good),
    -- then keep the 4 most efficient per row so the list stays readable
    local kept = {}
    for _, t in ipairs(rowTasks) do
      t.mins = max(1, t.mins)
      self:ApplyCrests(t)
      t.crestApplied = true
    end
    for _, t in ipairs(rowTasks) do
      local dominated = false
      for _, o in ipairs(rowTasks) do
        if o ~= t and o.mins <= t.mins and o.value >= t.value and (o.mins < t.mins or o.value > t.value) then
          dominated = true; break
        end
      end
      if not dominated then
        t.eff = t.value / (t.mins / 60)
        kept[#kept + 1] = t
      end
    end
    table.sort(kept, function(a, b) return a.eff > b.eff end)
    for i = 1, math.min(4, #kept) do Add(tasks, kept[i]) end
  end
end

function GS:Scan()
  self:ScanGear()
  self:ScanVault()
  self:ScanKeys()
  if self.ScanCrests then self:ScanCrests() end
end

function GS:BuildTasks()
  self:Scan()
  local tasks = {}
  local maxLevel = D.maxLevel or 90
  if UnitLevel and UnitLevel("player") < maxLevel then
    return { { id = "level", cat = "blocked", title = "GearScout is for level " .. maxLevel .. " characters",
      detail = "Come back once you hit " .. maxLevel .. ". Until then, leveling gear changes too fast to plan around.",
      mins = 1, value = 0, eff = 0 } }
  end
  if self.AddExtraTasks then self:AddExtraTasks(tasks) end
  self:AddVaultTasks(tasks)
  self:AddDelveTasks(tasks)
  self:AddPreyTasks(tasks)
  self:AddDungeonTasks(tasks)
  self:AddRaidTasks(tasks)
  if self.AnnotateTier then pcall(self.AnnotateTier, self, tasks) end
  self:AddCacheTasks(tasks)
  if self.AddSpendCrestTask then self:AddSpendCrestTask(tasks) end
  if self.AddFinishGearTask then pcall(self.AddFinishGearTask, self, tasks) end
  for _, t in ipairs(tasks) do
    if not t.hidden and not t.crestApplied and self.ApplyCrests then self:ApplyCrests(t); t.crestApplied = true end
  end
  if self.ApplyWeeklies then pcall(self.ApplyWeeklies, self, tasks) end
  if self.db.soloOnly then
    local solo = {}
    for _, t in ipairs(tasks) do if t.solo then solo[#solo + 1] = t end end
    tasks = solo
  end
  -- tasks that can't improve anything are hidden (shown greyed with a reason if asked)
  local shown, showHidden = {}, self.db.showHidden
  for _, t in ipairs(tasks) do
    if not t.hidden and t.value <= 0.005 and t.cat ~= "blocked" then
      t.hidden = true
      t.reason = t.cat == "vault" and "No vault upgrade for your current gear."
        or "No upgrade for your current gear (loot and crests are at or below what you wear)."
    end
    local done = self:ProgressCount(t.id)
    if not t.hidden and done > 0 and (t.group or done >= (t.count or 1)) then
      t.hidden, t.reason = true, "Marked done this week (plan tracker)."
    end
    if not t.hidden then
      local kind = self:SkipKind(t.id)
      if kind == "never" then
        t.hidden, t.reason, t.never = true, "You chose: never suggest this (right-click to restore).", true
      elseif kind then
        t.skipped, t.skipKind = true, kind
      end
    end
    if not t.hidden or showHidden then shown[#shown + 1] = t end
  end
  return shown
end

---------------------------------------------------------------------------
-- Weekly progress from the plan tracker (Done / Skip)
---------------------------------------------------------------------------
local function CharKey()
  local name, realm = UnitName and UnitName("player"), GetRealmName and GetRealmName()
  return (name or "?") .. "-" .. (realm or "?")
end
GS.CharKey = CharKey

function GS:Progress()
  local db = self.db
  db.progressByChar = db.progressByChar or {}
  local key = CharKey()
  if db.progress and not db.progressByChar[key] then db.progressByChar[key] = db.progress end
  db.progress = nil
  db.progressByChar[key] = db.progressByChar[key] or { resetAt = 0, done = {}, skip = {} }
  local p = db.progressByChar[key]
  local now = time()
  if p.resetAt == 0 or now >= p.resetAt then
    p.done, p.skip, p.absent = {}, {}, nil
    local secs = C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset and C_DateAndTime.GetSecondsUntilWeeklyReset()
    p.resetAt = secs and (now + secs) or 0
  end
  return p
end
function GS:ProgressCount(id) return (id and self:Progress().done[id]) or 0 end
function GS:TaskDone(id) local p = self:Progress(); p.done[id] = (p.done[id] or 0) + 1 end
-- Skip kinds: "now" (until you log out; a /reload keeps it), "week" (until the weekly reset),
-- "never" (until you clear it in settings). TaskSkip(id) with no kind = "now".
local function CharTable(self, key)
  local db = self.db
  db[key] = db[key] or {}
  local ck = CharKey()
  db[key][ck] = db[key][ck] or {}
  return db[key][ck]
end
function GS:TaskSkip(id, kind, title)
  if not id then return end
  kind = kind or "now"
  if kind == "week" then self:Progress().skip[id] = true
  elseif kind == "never" then CharTable(self, "neverByChar")[id] = title or true
  else CharTable(self, "sessionSkipByChar")[id] = true end
end
function GS:TaskUnskip(id)
  if not id then return end
  self:Progress().skip[id] = nil
  CharTable(self, "sessionSkipByChar")[id] = nil
  CharTable(self, "neverByChar")[id] = nil
end
function GS:SkipKind(id)
  if not id then return nil end
  if CharTable(self, "neverByChar")[id] then return "never" end
  if self:Progress().skip[id] then return "week" end
  if CharTable(self, "sessionSkipByChar")[id] then return "now" end
end
function GS:IsSkipped(id) return self:SkipKind(id) ~= nil end
function GS:NeverList() return CharTable(self, "neverByChar") end
function GS:ClearNever() local t = CharTable(self, "neverByChar"); for k in pairs(t) do t[k] = nil end end
-- Called on a fresh login (not a /reload): "Skip for now" ends.
function GS:ClearSessionSkips() local t = CharTable(self, "sessionSkipByChar"); for k in pairs(t) do t[k] = nil end end
function GS:ResetProgress()
  self.db.progress = nil
  if self.db.progressByChar then self.db.progressByChar[CharKey()] = nil end
end

---------------------------------------------------------------------------
-- Sorting and session planning
---------------------------------------------------------------------------
local CAT_RANK = { vault = 1, prereq = 2, loot = 2, blocked = 9 }

GS.SORTS = {
  recommended = function(a, b)
    local ra, rb = CAT_RANK[a.cat] or 5, CAT_RANK[b.cat] or 5
    if ra ~= rb then return ra < rb end
    return a.eff > b.eff
  end,
  time = function(a, b)
    if a.mins ~= b.mins then return a.mins < b.mins end
    return a.value > b.value
  end,
  upgrade = function(a, b)
    if a.value ~= b.value then return a.value > b.value end
    return a.mins < b.mins
  end,
  efficiency = function(a, b)
    if a.eff ~= b.eff then return a.eff > b.eff end
    return a.mins < b.mins
  end,
}

function GS:Sort(tasks, mode)
  table.sort(tasks, self.SORTS[mode] or self.SORTS.recommended)
end

-- The active task stays first until it's done, skipped, replaced with "Do this now", or stops being an
-- upgrade. Better tasks that turn up meanwhile go under Next. Remembered per character for 4 hours, so a
-- /reload doesn't change it. Returns the old record and, when it could not be kept, the reason.
local ACTIVE_SECS = 4 * 3600
local function BaseId(id) return id:match("^vault_") and id:gsub("_%d+$", "") or id end -- run counts shrink as you go

function GS:KeepActive(order)
  local all = self.db.activeByChar or {}
  self.db.activeByChar = all
  local a = all[CharKey()]
  if not a or not a.id then return nil, "first pick" end
  if time() - (a.t or 0) > ACTIVE_SECS then return a, "older than 4 hours" end
  local at
  for i, t in ipairs(order) do
    if t.id == a.id then at = i; break end
    if not at and t.id and BaseId(t.id) == BaseId(a.id) then at = i end
  end
  if not at then return a, "no longer offered" end
  local t = order[at]
  if t.hidden then return a, "hidden: " .. (t.reason or "?") end
  if t.skipped then return a, "skipped" end
  if t.cat == "blocked" or (t.value or 0) <= 0 then return a, "not an upgrade any more" end
  if (order[1] or {}).pinned and at ~= 1 then return a, "Do this now chosen" end
  if at ~= 1 then table.remove(order, at); table.insert(order, 1, t) end
  return a, "did not fit the time left"
end

local LOGIN_GRACE = 20 -- quest and currency data arrive over the first seconds after a login or /reload
function GS:NoteActive(old, why)
  self.planStart = self.planStart or time()
  if old and why == "no longer offered" and time() - self.planStart < LOGIN_GRACE then return end
  local first = self.planOrder and self.planOrder[1]
  local t = first and first.task
  if not t then return end -- nothing planned: keep the record, the task may come back
  local rec = self.db.activeByChar[CharKey()]
  if rec and rec.id == t.id then rec.t = time(); return end
  self.db.activeByChar[CharKey()] = { id = t.id, title = t.title, t = time() }
  local T = ns.Tracker
  if T and T.AddLog then
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local info = map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
    pcall(T.AddLog, T, "task", fmt("%s -> %s | %s | %s (map %s, type %s, parent %s)", old and old.title or "none",
      t.title or t.id, why or "?", info and info.name or "?", tostring(map), tostring(info and info.mapType),
      tostring(info and info.parentMapID)))
  end
end

-- Greedy: fill the time budget with the most efficient tasks.
-- Only one option per vault row; repeatable tasks can be taken up to their count.
function GS:Plan(tasks, budget)
  local order = {}
  for i, t in ipairs(tasks) do order[i] = t; t.planned = nil end
  table.sort(order, self.SORTS.efficiency)
  -- Weekly pickups and turn-ins come before anything new (a pinned or already active task still wins).
  for i = #order, 2, -1 do
    if order[i].first and not order[1].first then table.insert(order, 1, table.remove(order, i)); break end
  end
  -- A task pinned from the Great Vault tab goes first.
  local pin = self.db.pinned
  if pin then
    for i, t in ipairs(order) do
      if t.id == pin and not t.hidden and not t.skipped then
        table.remove(order, i); table.insert(order, 1, t); t.pinned = true
        pin = nil
        break
      end
    end
    if pin then self.db.pinned = nil end -- done, skipped or no longer offered
  end
  local old, why = self:KeepActive(order)
  local left, usedGroup, total, gain = budget, {}, 0, 0
  local prog = self:Progress()
  self.planOrder = {}
  for _, t in ipairs(order) do
    if t.cat ~= "blocked" and not t.hidden and not t.skipped and t.value > 0
      and not (t.group and usedGroup[t.group]) then
      local times = 0
      local maxTimes = t.group and 1 or max(0, (t.count or 1) - (prog.done[t.id] or 0))
      while times < maxTimes and t.mins <= left do
        times = times + 1
        left = left - t.mins
      end
      if times > 0 then
        t.planned = times
        self.planOrder[#self.planOrder + 1] = { task = t, times = times }
        if t.group then usedGroup[t.group] = true end
        total = total + times * t.mins
        gain = gain + times * t.value
      end
    end
  end
  self:NoteActive(old, why)
  -- "Extra time": best crest farms per hour that weren't planned
  local spare, filler = budget - total, {}
  for _, t in ipairs(tasks) do
    t.filler = nil
    if t.cat ~= "vault" and not t.hidden and not t.skipped and (t.crestPart or 0) > 0 and (t.planned or 0) < (t.count or 1) then
      filler[#filler + 1] = t
    end
  end
  table.sort(filler, function(a, b)
    local fa, fb = a.mins <= spare, b.mins <= spare -- prefer what fits the spare time
    if fa ~= fb then return fa end
    return a.crestPart / a.mins > b.crestPart / b.mins
  end)
  for i = 1, math.min(2, #filler) do filler[i].filler = true end
  return total, gain, budget - total
end

---------------------------------------------------------------------------
-- Data for the v0.5 UI (tabs, vault grid, "why this")
---------------------------------------------------------------------------
-- Which tab a task belongs on besides Plan: "vault" | "gear" | "week".
function GS:TaskTab(t)
  local id = t.id or ""
  if t.cat == "vault" and id:match("^vault_") then return "vault" end
  if id == "spend_crests" or id == "finish_gear" or id:match("^trade_") or id:match("^tier_") or id:match("^wq_")
    or id == "vault_loot" then return "gear" end
  return "week"
end

-- rows = { { key, name, progress, max, slots = { { unlocked, ilvl, need } x3 }, tip = task|nil } }
function GS:VaultGrid(tasks)
  local names = { raid = "Raid", dungeon = "Dungeons", world = "World" }
  local units = { raid = "bosses", dungeon = "runs", world = "activities" }
  local out = {}
  for _, key in ipairs({ "raid", "dungeon", "world" }) do
    local row = self.vault and self.vault[key]
    if row then
      local r = { key = key, name = names[key], progress = row.progress, unit = units[key], slots = {} }
      r.max = row.slots[#row.slots] and row.slots[#row.slots].threshold or 0
      for i, s in ipairs(row.slots) do
        r.slots[i] = { unlocked = s.unlocked, ilvl = s.ilvl, threshold = s.threshold,
          need = math.max(0, (s.threshold or 0) - row.progress) }
      end
      local best
      for _, t in ipairs(tasks or {}) do
        if t.group == "vault_" .. key and not t.hidden and not t.skipped and (not best or t.eff > best.eff) then best = t end
      end
      r.tip = best
      out[#out + 1] = r
    end
  end
  return out
end

-- Short reasoning for the "Why this?" button.
function GS:WhyText(t)
  local lines = {}
  lines[#lines + 1] = fmt("+%.2f avg ilvl in %d min (%.2f per hour).", t.value or 0, floor((t.mins or 0) + 0.5), t.eff or 0)
  if t.vaultPart and t.vaultPart > 0 then lines[#lines + 1] = fmt("%.2f of that is Great Vault value (arrives next reset).", t.vaultPart) end
  if t.crestPart and t.crestPart > 0 then lines[#lines + 1] = fmt("%.2f of that is crests you can spend on your gear.", t.crestPart) end
  if t.detail then lines[#lines + 1] = t.detail end
  for _, n in ipairs(t.notes or {}) do lines[#lines + 1] = n end
  if t.timingNote then lines[#lines + 1] = "Time is from your own recent runs." end
  if t.learned then lines[#lines + 1] = "Item level is learned from your loot." end
  if t.approx then lines[#lines + 1] = "Some numbers are estimates." end
  return lines
end

-- "Skip for now" lasts until you log out: clear it on a fresh login, keep it through /reload.
do
  local f = CreateFrame("Frame")
  f:RegisterEvent("PLAYER_ENTERING_WORLD")
  f:SetScript("OnEvent", function(_, _, isInitialLogin)
    if isInitialLogin and GS.db then GS:ClearSessionSkips() end
  end)
end
