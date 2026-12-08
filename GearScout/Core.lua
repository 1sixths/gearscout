-- GearScout core: scans gear / vault / currencies, builds and scores the task list.
local ADDON, ns = ...
local D = ns.Data
local GS = {}
ns.GS = GS

local max, min, floor, fmt = math.max, math.min, math.floor, string.format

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
function GS:MaxKey()
  if self.db.soloOnly then return nil end
  if self.db.maxKey then return self.db.maxKey end
  local best
  for _, k in ipairs(D.keystones) do
    if self.avg >= k.minIlvl then best = k.level end
  end
  return best
end

local RAID_ORDER = { none = 0, lfr = 1, normal = 2, heroic = 3, mythic = 4 }

function GS:RaidAllowed(diff, index)
  if self.db.soloOnly then return false end
  if self.db.raidMax then return index <= (RAID_ORDER[self.db.raidMax] or 0) end
  return self.avg >= diff.minIlvl
end

function GS:BestDelveTier(capAt8)
  local best = D.delves[1]
  for _, t in ipairs(D.delves) do
    if self.avg >= t.minIlvl and (not capAt8 or t.tier <= 8) then best = t end
  end
  return best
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
  local value = ToAvg(self:ItemGain(tier.loot))
  local k = self.keys
  local title = fmt("Bountiful Delve T%d", tier.tier)
  if k.available > 0 then
    Add(tasks, {
      id = "delve", cat = "loot", title = title, mins = tier.mins, value = value,
      count = k.available, solo = true, src = { kind = "delve", id = tier.tier },
      detail = fmt("Loot %d. Uses 1 Restored Coffer Key (%d available).", tier.loot, k.available),
    })
  elseif k.shardRoom >= D.keys.shardsPerKey and k.minsPerKey then
    local need = D.keys.shardsPerKey - (k.shards % D.keys.shardsPerKey)
    local keyMins = need / k.best.rate
    Add(tasks, {
      id = "delve", cat = "prereq", title = title .. " (earn a key first)",
      mins = tier.mins + keyMins, value = value, solo = true, src = { kind = "delve", id = tier.tier },
      detail = fmt("Step 1: %d more shards — fastest is %s (~%d min). Step 2: T%d Bountiful for %d loot.",
        need, k.best.src.label:lower(), floor(keyMins + 0.5), tier.tier, tier.loot),
      notes = { D.keys.vendorNote, "Prey hunts also give " .. D.preyShards .. " shards." },
    })
  else
    Add(tasks, {
      id = "delve", cat = "blocked", title = title .. " (no keys left this week)",
      mins = tier.mins, value = 0, solo = true,
      detail = "Shard cap reached and no keys in bags.", notes = { D.keys.vendorNote },
    })
  end
  local t11 = D.delves[#D.delves]
  if self.avg >= t11.minIlvl and t11.note then
    tasks[#tasks].notes = tasks[#tasks].notes or {}
    table.insert(tasks[#tasks].notes, t11.note)
  end
end

function GS:AddPreyTasks(tasks)
  for _, p in ipairs(D.prey) do
    if self.avg >= p.minIlvl then
      local left = self:WeeklyLeft("prey_" .. p.key, p.lootLimit)
      Add(tasks, {
        id = "prey_" .. p.key, cat = "loot", title = p.label, mins = p.mins, solo = true,
        value = left > 0 and ToAvg(self:ItemGain(p.loot)) or 0, count = math.max(1, left),
        src = { kind = "prey", id = p.key },
        detail = left > 0
          and fmt("Loot %d (%d/%d gear left this week). +%d key shards. World vault %d.",
            p.loot, left, p.lootLimit, D.preyShards, p.vault)
          or fmt("Gear capped this week — still crests, %d key shards, World vault %d.", D.preyShards, p.vault),
      })
    end
  end
end

function GS:AddDungeonTasks(tasks)
  if self.db.soloOnly then return end
  for _, d in ipairs(D.dungeons) do
    if self.avg >= d.minIlvl then
      Add(tasks, {
        id = "dng_" .. d.key, cat = "loot", title = d.label, mins = d.mins, src = { kind = d.key },
        value = ToAvg(d.drops * self:ItemGain(d.loot)),
        detail = fmt("Loot %d. Counts for Dungeon vault (%d).%s", d.loot, d.vault,
          d.note and (" " .. d.note) or ""),
        approx = d.approx,
      })
    end
  end
  local mk = self:MaxKey()
  if mk then
    local key
    for _, k in ipairs(D.keystones) do if k.level <= mk then key = k end end
    if key then
      Add(tasks, {
        id = "mplus", cat = "loot", title = fmt("Mythic+ %d", key.level), mins = key.mins,
        src = { kind = "keystone", id = key.level },
        value = ToAvg(D.keystoneDrops * self:ItemGain(key.loot)),
        detail = fmt("End-of-run loot %d. Vault %d.", key.loot, key.vault),
        notes = key.note and { key.note } or nil,
      })
    end
  end
end

function GS:AddRaidTasks(tasks)
  for i, diff in ipairs(D.raid.difficulties) do
    if self:RaidAllowed(diff, i) then
      local killed = self:RaidKills(diff.diffID)
      if killed < D.raid.bosses then
        local tier = D.raid.bossTier[killed + 1]
        local ilvl = diff.loot[tier]
        Add(tasks, {
          id = "raid_" .. diff.key, cat = "loot", title = diff.label .. ": next boss",
          mins = diff.minsPerBoss, value = ToAvg(diff.drops * self:ItemGain(ilvl)),
          src = { kind = "raid", id = diff.key },
          count = D.raid.bosses - killed,
          detail = fmt("Boss %d of %d drops %d. %d left this lockout.", killed + 1, D.raid.bosses, ilvl,
            D.raid.bosses - killed),
        })
      end
    end
  end
end

function GS:AddCacheTasks(tasks)
  local c = D.caches
  local left = self:WeeklyLeft("caches", c.count)
  local value = ToAvg(self:ItemGain(c.loot))
  if value > 0 and left > 0 then
    Add(tasks, {
      id = "caches", cat = "loot", title = c.label, mins = c.mins, value = value, solo = true,
      count = left, approx = c.approx,
      detail = fmt("%d of the first %d gear caches left this week (Veteran %d).", left, c.count, c.loot),
    })
  end
end

-- Options that progress each vault row, filtered by capability.
function GS:VaultOptions(key)
  local opts = {}
  if key == "world" then
    local t = self:BestDelveTier(true)
    opts[#opts + 1] = { label = fmt("T%d Delve (regular)", t.tier), vault = t.vault, mins = t.mins, solo = true,
      src = { kind = "delve", id = t.tier },
      note = "Regular delves count — save keys for Bountiful runs." }
    if self.keys.available > 0 then
      opts[#opts + 1] = { label = fmt("T%d Bountiful Delve", t.tier), vault = t.vault, mins = t.mins, solo = true,
        src = { kind = "delve", id = t.tier },
        loot = t.loot, drops = 1, lootLimit = self.keys.available }
    end
    for _, p in ipairs(D.prey) do
      if self.avg >= p.minIlvl then
        opts[#opts + 1] = { label = p.label, vault = p.vault, mins = p.mins, solo = true,
          loot = p.loot, drops = 1, lootLimit = self:WeeklyLeft("prey_" .. p.key, p.lootLimit),
          src = { kind = "prey", id = p.key } }
      end
    end
    local rs
    for _, r in ipairs(D.ritualSites) do if self.avg >= r.minIlvl then rs = r end end
    if rs then
      opts[#opts + 1] = { label = fmt("Ritual Site T%d", rs.tier), vault = rs.vault, mins = rs.mins,
        solo = true, approx = rs.approx, src = { kind = "ritual", id = rs.tier } }
    end
  elseif key == "dungeon" and not self.db.soloOnly then
    for _, d in ipairs(D.dungeons) do
      if self.avg >= d.minIlvl then
        opts[#opts + 1] = { label = d.label, vault = d.vault, mins = d.mins, loot = d.loot, drops = d.drops,
          approx = d.approx, src = { kind = d.key } }
      end
    end
    local mk = self:MaxKey()
    for _, k in ipairs(D.keystones) do
      if mk and k.level <= mk then
        opts[#opts + 1] = { label = fmt("Mythic+ %d", k.level), vault = k.vault, mins = k.mins,
          loot = k.loot, drops = D.keystoneDrops, src = { kind = "keystone", id = k.level } }
      end
    end
  elseif key == "raid" then
    for i, diff in ipairs(D.raid.difficulties) do
      if self:RaidAllowed(diff, i) then
        opts[#opts + 1] = { label = diff.label .. " bosses", vault = diff.vault, mins = diff.minsPerBoss,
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
            notes = opt.note and { opt.note } or nil,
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
  self:AddVaultTasks(tasks)
  self:AddDelveTasks(tasks)
  self:AddPreyTasks(tasks)
  self:AddDungeonTasks(tasks)
  self:AddRaidTasks(tasks)
  self:AddCacheTasks(tasks)
  if self.AddSpendCrestTask then self:AddSpendCrestTask(tasks) end
  for _, t in ipairs(tasks) do
    if not t.crestApplied and self.ApplyCrests then self:ApplyCrests(t); t.crestApplied = true end
  end
  if self.db.soloOnly then
    local solo = {}
    for _, t in ipairs(tasks) do if t.solo then solo[#solo + 1] = t end end
    tasks = solo
  end
  -- hide tasks that can't improve anything
  local shown = {}
  for _, t in ipairs(tasks) do
    if t.value > 0.005 or t.cat == "blocked" then shown[#shown + 1] = t end
  end
  return shown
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

-- Greedy: fill the time budget with the most efficient tasks.
-- Only one option per vault row; repeatable tasks can be taken up to their count.
function GS:Plan(tasks, budget)
  local order = {}
  for i, t in ipairs(tasks) do order[i] = t; t.planned = nil end
  table.sort(order, self.SORTS.efficiency)
  local left, usedGroup, total, gain = budget, {}, 0, 0
  for _, t in ipairs(order) do
    if t.cat ~= "blocked" and t.value > 0 and not (t.group and usedGroup[t.group]) then
      local times = 0
      local maxTimes = t.group and 1 or (t.count or 1)
      while times < maxTimes and t.mins <= left do
        times = times + 1
        left = left - t.mins
      end
      if times > 0 then
        t.planned = times
        if t.group then usedGroup[t.group] = true end
        total = total + times * t.mins
        gain = gain + times * t.value
      end
    end
  end
  -- "Extra time": best crest farms per hour that weren't planned
  local spare, filler = budget - total, {}
  for _, t in ipairs(tasks) do
    t.filler = nil
    if t.cat ~= "vault" and (t.crestPart or 0) > 0 and (t.planned or 0) < (t.count or 1) then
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
