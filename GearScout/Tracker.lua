-- GearScout tracker.
--
-- Tracks weekly loot-limited rewards the API does not expose (Prey hunt gear, pinnacle caches), learns real
-- item levels and real activity durations from your own play, and keeps the discovery log.
--
-- Observed event order (from in-game discovery logs):
--   * A turn-in (Prey hunt, Special Assignment) hands out a CONTAINER (e.g. "Preyhunter's Adventurer Chest").
--   * Gear arrives only when the container is OPENED (minutes later). The CHAT_MSG_LOOT line for the gear
--     usually lands in the same second as (and sometimes just BEFORE) the bag-count drop of the container.
--   So: a bag-count drop of a container-named item opens a short window; gear loot inside the window (or in a
--   short look-back before it) is attributed to that container's source key.
--
-- Optional data hooks (Data.lua may provide, all nil-safe):
--   ns.Data.events[i] = { key, cacheNames = { ... } | "name", cacheItemIDs = { ... } }  -> source "event_<key>"
--   ns.Data.trackTriggers.items = { [itemID] = sourceKey }   -> extra container items
--   ns.Data.trackFlagQuests = { [sourceKey] = { questID, ... } } -> hidden quests that flag a reward as taken
local ADDON, ns = ...
local Tracker = {}
ns.Tracker = Tracker

local time, floor, fmt = time, math.floor, string.format

local LOG_CAP = 1000
local SNAP_THROTTLE = 2
local DEFAULT_LIMIT = 2
local WINDOW_SECONDS = 4        -- forward window after a container opens
local LOOKBACK_SECONDS = 4      -- gear looted this long before the bag drop still counts
local MAX_SAMPLES = 9           -- samples stored per key
local TIMING_USE = 5            -- samples used for AvgMins
local DNG_MIN_KILLS = 3         -- leaving a dungeon after this many boss kills counts as a finished run
local PREFIX = "|cffffd100GearScout:|r "

local CACHE_ALIAS = { caches = "cache_pinnacle" }
local PREY_DIFF = { normal = "prey_normal", hard = "prey_hard", nightmare = "prey_nightmare" }
local PREY_TRACK = { Adventurer = "normal", Veteran = "hard", Champion = "nightmare", Hero = "nightmare" }
local RAID_DIFF = { [17] = "lfr", [14] = "normal", [15] = "heroic", [16] = "mythic" }
-- sources that get done=true when a container opens with no gear (gear cap reached)
local CAP_DETECT = { prey_normal = true, prey_hard = true, prey_nightmare = true, cache_pinnacle = true }

-- Item-name patterns that mark a reward container (frontier patterns avoid "Chestguard", "Favored" ...).
local CONTAINER_PATTERNS = {
  "%f[%a]Chests?%f[%A]", "%f[%a]Caches?%f[%A]", "%f[%a]Satchels?%f[%A]", "%f[%a]Supply Packs?%f[%A]",
  "%f[%a]Bag of Party Favors%f[%A]", "%f[%a]Favors?%f[%A]", "%f[%a]Coffers?%f[%A]", "%f[%a]Stash%f[%A]",
  "%f[%a]Bounty$",
}
-- Names that look like containers but are not.
local CONTAINER_EXCLUDE = { "%f[%a]Keys?%f[%A]", "%f[%a]Shards?%f[%A]", "%f[%a]Fragments?%f[%A]" }

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
local ready = false
local recentGear = {}   -- { { t, link } } own gear looted recently with no open window
local windows = {}      -- open container windows { t, source, name, done }
local bagSnap           -- itemID -> { count, link }
local questSnap         -- set of completed quest IDs (discovery log)
local lastSnapAt = 0
local snapScheduled = false
local lastQuestReward
local act               -- current instance activity
local mplus             -- current M+ run { level, start }
local queue             -- current finder queue { start, role }
local refreshScheduled = false

local function Say(msg) print(PREFIX .. msg) end

local function Now() return GetTime and GetTime() or 0 end

local function Refresh()
  if refreshScheduled then return end
  refreshScheduled = true
  C_Timer.After(0.5, function()
    refreshScheduled = false
    if ns.UI and ns.UI.Refresh then pcall(ns.UI.Refresh, ns.UI) end
  end)
end

local function Canon(key) return CACHE_ALIAS[key] or key end

local function Median(list, last)
  local n = #list
  if n == 0 then return nil end
  local t = {}
  for i = math.max(1, n - (last or n) + 1), n do t[#t + 1] = list[i] end
  table.sort(t)
  local m = #t
  if m % 2 == 1 then return t[(m + 1) / 2] end
  return (t[m / 2] + t[m / 2 + 1]) / 2
end

local function PushSample(list, v, cap)
  list[#list + 1] = v
  while #list > (cap or MAX_SAMPLES) do table.remove(list, 1) end
end

---------------------------------------------------------------------------
-- Saved data
---------------------------------------------------------------------------
local function SecondsToReset()
  if C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset then
    local ok, s = pcall(C_DateAndTime.GetSecondsUntilWeeklyReset)
    if ok and type(s) == "number" and s > 0 then return s end
  end
  return nil
end

local function CharKey()
  local name = UnitName and UnitName("player") or "Unknown"
  local realm
  if GetNormalizedRealmName then realm = GetNormalizedRealmName() end
  if (not realm or realm == "") and GetRealmName then realm = (GetRealmName() or ""):gsub("%s", "") end
  if not realm or realm == "" then realm = "Unknown" end
  return name .. "-" .. realm
end

local function EnsureWeekly(c)
  local w = type(c.weekly) == "table" and c.weekly or {}
  c.weekly = w
  w.resetAt = tonumber(w.resetAt) or 0
  for _, k in ipairs({ "counts", "done", "hunts", "delves" }) do
    if type(w[k]) ~= "table" then w[k] = {} end
  end
  -- fold the old "caches" key into its canonical name
  if w.counts.caches then
    w.counts.cache_pinnacle = (w.counts.cache_pinnacle or 0) + w.counts.caches
    w.counts.caches = nil
  end
  if w.done.caches then w.done.cache_pinnacle = true; w.done.caches = nil end
  return w
end

function Tracker:BindChar()
  local db = self.db
  if not db then return end
  db.chars = type(db.chars) == "table" and db.chars or {}
  local key = CharKey()
  if self.charKey and self.charKey ~= key then
    local old = db.chars[self.charKey]
    if old and not db.chars[key] then db.chars[key] = old end
    db.chars[self.charKey] = nil
  end
  local c = db.chars[key]
  if type(c) ~= "table" then c = {}; db.chars[key] = c end
  c.preyStart = type(c.preyStart) == "table" and c.preyStart or {}
  self.charKey, self.char = key, c
  self.weekly = EnsureWeekly(c)
end

function Tracker:CheckReset()
  local w = self.weekly
  if not w then return end
  local now = time()
  if w.resetAt and w.resetAt > 0 and now >= w.resetAt then
    wipe(w.counts); wipe(w.done); wipe(w.hunts); wipe(w.delves)
    wipe(windows)
    w.resetAt = 0
    local s = SecondsToReset()
    if s then w.resetAt = now + s end
    return true
  elseif not w.resetAt or w.resetAt <= 0 then
    local s = SecondsToReset()
    if s then w.resetAt = now + s end
  end
end

function Tracker:Init()
  GearScoutDB = GearScoutDB or {}
  local db = GearScoutDB
  db.log = type(db.log) == "table" and db.log or {}
  db.learned = type(db.learned) == "table" and db.learned or {}
  db.learned.vault = type(db.learned.vault) == "table" and db.learned.vault or {}
  db.timings = type(db.timings) == "table" and db.timings or {}
  self.db, self.log = db, db.log
  self:BindChar()
  -- migrate the pre-2.0 account-wide weekly table into the first character that loads
  local old = db.weekly
  if not db.weeklyMigrated then
    if type(old) == "table" and (next(old.counts or {}) or next(old.done or {})) then
      local w = self.weekly
      if not next(w.counts) and not next(w.done) then
        w.counts = type(old.counts) == "table" and old.counts or {}
        w.done = type(old.done) == "table" and old.done or {}
        if tonumber(old.resetAt) then w.resetAt = old.resetAt end
        EnsureWeekly(self.char)
      end
    end
    db.weeklyMigrated = true
    db.weekly = nil
  end
  self:CheckReset()
  ready = true
  if self:IsLogging() then self:SnapshotAll(true) end
end

---------------------------------------------------------------------------
-- Counting API
---------------------------------------------------------------------------
local function LimitFor(key)
  local D = ns.Data
  key = Canon(key)
  if key == "cache_pinnacle" then
    return D and D.caches and D.caches.count or DEFAULT_LIMIT
  end
  local sub = key:match("^prey_(.+)$")
  if sub and D and D.prey then
    for _, p in ipairs(D.prey) do
      if p.key == sub then return p.lootLimit or DEFAULT_LIMIT end
    end
  end
  return DEFAULT_LIMIT
end

local function FlaggedCount(key)
  local D = ns.Data
  local flags = D and D.trackFlagQuests
  if type(flags) ~= "table" or not C_QuestLog or not C_QuestLog.IsQuestFlaggedCompleted then return 0 end
  local list = flags[key] or flags[Canon(key)] or (Canon(key) == "cache_pinnacle" and flags.caches)
  if type(list) ~= "table" then return 0 end
  local n = 0
  for _, id in ipairs(list) do
    local ok, flagged = pcall(C_QuestLog.IsQuestFlaggedCompleted, id)
    if ok and flagged then n = n + 1 end
  end
  return n
end

-- Gear-bearing rewards received this week from `key` (number). "caches" is an alias of "cache_pinnacle".
function Tracker:Count(key)
  self:CheckReset()
  key = Canon(key)
  local logged = self.weekly and self.weekly.counts and self.weekly.counts[key] or 0
  return math.max(logged, FlaggedCount(key))
end

function Tracker:IsDone(key, limit)
  key = Canon(key)
  if self.weekly and self.weekly.done and self.weekly.done[key] then return true end
  return self:Count(key) >= (limit or LimitFor(key))
end

function Tracker:Remaining(key, limit)
  limit = limit or LimitFor(key)
  if self:IsDone(key, limit) then return 0 end
  return math.max(0, limit - self:Count(key))
end

-- Completed hunts / delves this week (separate from gear counts).
function Tracker:Hunts(key)
  self:CheckReset()
  return self.weekly and self.weekly.hunts[key] or 0
end

function Tracker:Delves(tier)
  self:CheckReset()
  return self.weekly and self.weekly.delves[tier] or 0
end

---------------------------------------------------------------------------
-- Logging
---------------------------------------------------------------------------
function Tracker:IsLogging()
  return GearScoutDB and GearScoutDB.logging and true or false
end

function Tracker:SetLogging(on)
  if not GearScoutDB then return end
  GearScoutDB.logging = on and true or false
  if on then
    self:SnapshotAll(true)
  else
    questSnap = nil
  end
  if ns.UI and ns.UI.logCheck then ns.UI.logCheck:SetChecked(GearScoutDB.logging) end
end

function Tracker:AddLog(kind, text)
  if not self.log or not self:IsLogging() then return end
  local log = self.log
  log[#log + 1] = { t = time(), k = kind, s = text }
  while #log > LOG_CAP do table.remove(log, 1) end
end

function Tracker:ClearLog()
  if self.log then wipe(self.log) end
end

function Tracker:PrintLog(n)
  local log = self.log or {}
  n = tonumber(n) or 40
  local first = math.max(1, #log - n + 1)
  Say(fmt("log: %d entries (showing %d), logging %s", #log, #log - first + 1,
    self:IsLogging() and "ON" or "off"))
  for i = first, #log do
    local e = log[i]
    print(fmt("  %s [%s] %s", date("%m-%d %H:%M:%S", e.t or 0), e.k or "?", e.s or ""))
  end
end

---------------------------------------------------------------------------
-- Learned item levels / vault
---------------------------------------------------------------------------
local function ItemLevelOf(link)
  if not link then return nil end
  local fn = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
  if not fn then return nil end
  local ok, lvl = pcall(fn, link)
  if ok and type(lvl) == "number" and lvl > 0 then return lvl end
  return nil
end

-- Calls fn(ilvl) now, or once after 1s if the item was not cached yet.
local function WithIlvl(link, fn)
  local v = ItemLevelOf(link)
  if v then return fn(v) end
  C_Timer.After(1, function()
    local v2 = ItemLevelOf(link)
    if v2 then fn(v2) end
  end)
end

function Tracker:Learn(sourceKey, ilvl)
  ilvl = tonumber(ilvl)
  if not self.db or not sourceKey or not ilvl or ilvl <= 0 then return end
  sourceKey = Canon(sourceKey)
  if sourceKey == "vault" then return end
  local l = self.db.learned
  l[sourceKey] = type(l[sourceKey]) == "table" and l[sourceKey] or {}
  PushSample(l[sourceKey], ilvl, MAX_SAMPLES)
  self:AddLog("learn", fmt("%s ilvl %d (n=%d)", sourceKey, ilvl, #l[sourceKey]))
  Refresh()
end

-- Median learned item level for a source key (integer) or nil.
function Tracker:LearnedIlvl(key)
  local l = self.db and self.db.learned
  local s = l and key and l[Canon(key)]
  if key == "vault" or type(s) ~= "table" then return nil end
  local m = Median(s)
  return m and floor(m + 0.5) or nil
end

local VAULT_TYPES_FALLBACK = { 1, 2, 3, 6 }

function Tracker:LearnVault()
  local W = C_WeeklyRewards
  if not W or not W.GetActivities or not W.GetExampleRewardItemHyperlinks or not self.db then return 0 end
  local types, seen = {}, {}
  local E = Enum and Enum.WeeklyRewardChestThresholdType
  if type(E) == "table" then
    for _, v in pairs(E) do if type(v) == "number" and not seen[v] then seen[v] = true; types[#types + 1] = v end end
  end
  if #types == 0 then types = VAULT_TYPES_FALLBACK end
  local n = 0
  for _, typeId in ipairs(types) do
    local ok, acts = pcall(W.GetActivities, typeId)
    if ok and type(acts) == "table" then
      for _, a in ipairs(acts) do
        local unlocked = a.threshold and a.progress and a.progress >= a.threshold
        if unlocked and a.id then
          local ok2, cur = pcall(W.GetExampleRewardItemHyperlinks, a.id)
          local lvl = ok2 and ItemLevelOf(cur)
          if lvl then
            local k = typeId .. ":" .. tostring(a.level or 0)
            if self.db.learned.vault[k] ~= lvl then
              self.db.learned.vault[k] = lvl
              self:AddLog("learn", fmt("vault %s ilvl %d", k, lvl))
            end
            n = n + 1
          end
        end
      end
    end
  end
  if n > 0 then Refresh() end
  return n
end

-- Learned Great Vault item level for a row type and activity level (number) or nil.
function Tracker:LearnedVault(typeId, level)
  local v = self.db and self.db.learned and self.db.learned.vault
  return v and v[tostring(typeId) .. ":" .. tostring(level or 0)] or nil
end

---------------------------------------------------------------------------
-- Timings
---------------------------------------------------------------------------
-- Record a duration sample in minutes. Returns true if kept.
function Tracker:RecordTime(key, mins, opts)
  if not self.db or not key or type(mins) ~= "number" then return false end
  local floorMins = opts and opts.min or 0.2
  local capMins = opts and opts.max or 240
  if mins < floorMins or mins > capMins then
    self:AddLog("activity", fmt("%s %.1f min rejected (range)", key, mins))
    return false
  end
  local t = self.db.timings
  t[key] = type(t[key]) == "table" and t[key] or {}
  local list = t[key]
  if #list >= 3 then
    local m = Median(list, TIMING_USE)
    if m and (mins < 0.3 * m or mins > 3 * m) then
      self:AddLog("activity", fmt("%s %.1f min discarded (median %.1f)", key, mins, m))
      return false
    end
  end
  PushSample(list, mins, MAX_SAMPLES)
  self:AddLog("activity", fmt("%s %.1f min (n=%d)", key, mins, #list))
  Refresh()
  return true
end

-- Median of the last 5 samples (minutes) when at least 2 exist, else nil.
function Tracker:AvgMins(key)
  local list = self.db and self.db.timings and key and self.db.timings[key]
  if type(list) ~= "table" or #list < 2 then return nil end
  return Median(list, TIMING_USE)
end

-- QueueMins("finder", role) or QueueMins(role). Median minutes in the Dungeon/Raid Finder queue or nil.
function Tracker:QueueMins(kind, role)
  if role == nil and (kind == "TANK" or kind == "HEALER" or kind == "DAMAGER") then
    kind, role = "finder", kind
  end
  if kind ~= "finder" or not role then return nil end
  return self:AvgMins("queue_finder_" .. role)
end

---------------------------------------------------------------------------
-- Snapshots (discovery log of newly completed quests)
---------------------------------------------------------------------------
local function BuildQuestSet()
  if not C_QuestLog or not C_QuestLog.GetAllCompletedQuestIDs then return nil end
  local ok, ids = pcall(C_QuestLog.GetAllCompletedQuestIDs)
  if not ok or type(ids) ~= "table" then return nil end
  local set = {}
  for _, id in ipairs(ids) do set[id] = true end
  return set
end

-- Quest title or nil.
local function TitleFor(id)
  if C_QuestLog and C_QuestLog.GetTitleForQuestID then
    local ok, t = pcall(C_QuestLog.GetTitleForQuestID, id)
    if ok and type(t) == "string" and t ~= "" then return t end
  end
  if GetQuestLogIndexForQuestID and GetQuestLogTitle then
    local ok, idx = pcall(GetQuestLogIndexForQuestID, id)
    if ok and idx and idx > 0 then
      local ok2, t = pcall(GetQuestLogTitle, idx)
      if ok2 and type(t) == "string" and t ~= "" then return t end
    end
  end
  return nil
end

function Tracker:SnapshotAll(initial)
  if not self:IsLogging() then return end
  lastSnapAt = Now()
  local qs = BuildQuestSet()
  if qs then
    if questSnap and not initial then
      for id in pairs(qs) do
        if not questSnap[id] then
          self:AddLog("newquest", fmt("%d %s", id, TitleFor(id) or "?"))
        end
      end
    end
    questSnap = qs
  end
end

function Tracker:ScheduleSnapshot()
  if not self:IsLogging() or snapScheduled then return end
  local wait = SNAP_THROTTLE - (Now() - lastSnapAt)
  if wait <= 0 then
    self:SnapshotAll()
  else
    snapScheduled = true
    C_Timer.After(wait, function()
      snapScheduled = false
      Tracker:SnapshotAll()
    end)
  end
end

---------------------------------------------------------------------------
-- Bags / container windows
---------------------------------------------------------------------------
local function BuildBagMap()
  if not C_Container or not C_Container.GetContainerNumSlots then return nil end
  local map = {}
  local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS or ((NUM_BAG_SLOTS or 4) + 1)
  for bag = 0, last do
    local slots = C_Container.GetContainerNumSlots(bag) or 0
    for slot = 1, slots do
      local info = C_Container.GetContainerItemInfo(bag, slot)
      if info and info.itemID then
        local e = map[info.itemID]
        if not e then
          e = { count = 0, link = info.hyperlink }
          map[info.itemID] = e
        end
        e.count = e.count + (info.stackCount or 1)
      end
    end
  end
  return map
end

local BUSY_FRAMES = { "MerchantFrame", "MailFrame", "TradeFrame", "AuctionHouseFrame", "BankFrame",
  "AccountBankPanel", "BankPanel", "GuildBankFrame", "VoidStorageFrame", "ScrappingMachineFrame" }
local function VendorOrTradeOpen()
  for _, name in ipairs(BUSY_FRAMES) do
    local f = _G[name]
    if f and f.IsShown and f:IsShown() then return true end
  end
  return false
end

local function GearLink(link)
  if not link or not C_Item or not C_Item.GetItemInfoInstant then return false end
  local ok, _, _, _, equipLoc = pcall(C_Item.GetItemInfoInstant, link)
  if not ok or not equipLoc or equipLoc == "" then return false end
  return equipLoc ~= "INVTYPE_NON_EQUIP_IGNORE" and equipLoc ~= "INVTYPE_BAG"
    and equipLoc ~= "INVTYPE_AMMO" and equipLoc ~= "INVTYPE_QUIVER"
end

local function LinkName(link)
  return link and link:match("%[(.-)%]") or nil
end

local function IsContainerName(name)
  if not name then return false end
  for _, p in ipairs(CONTAINER_EXCLUDE) do
    if name:find(p) then return false end
  end
  for _, p in ipairs(CONTAINER_PATTERNS) do
    if name:find(p) then return true end
  end
  return false
end

local function ListHas(list, v)
  if type(list) == "string" then return list == v end
  if type(list) ~= "table" then return false end
  for k, x in pairs(list) do
    if x == v or (k == v and x == true) then return true end
  end
  return false
end

-- Map a container (item id + name) to a weekly source key, or nil if it is not a tracked container.
function Tracker:SourceFor(itemID, name)
  local T = ns.Data and ns.Data.trackTriggers
  local extra = T and type(T.items) == "table" and T.items[itemID]
  if extra then return Canon(extra) end
  if not name then return nil end
  local track = name:match("^Preyhunter's (%a+) Chest")
  if track and PREY_TRACK[track] then return "prey_" .. PREY_TRACK[track] end
  local events = ns.Data and ns.Data.events
  if type(events) == "table" then
    for _, e in ipairs(events) do
      if type(e) == "table" and e.key and (ListHas(e.cacheNames, name) or ListHas(e.cacheItemIDs, itemID)) then
        return "event_" .. tostring(e.key)
      end
    end
  end
  if name:find("Pinnacle") then return "cache_pinnacle" end
  if name == "Fabled Veteran's Cache" then return "cache_special" end
  if IsContainerName(name) then return "cache_other" end
  return nil
end

function Tracker:Award(key)
  local w = self.weekly
  if not w or not key then return end
  key = Canon(key)
  w.counts[key] = (w.counts[key] or 0) + 1
  Refresh()
end

local function ResolveGear(source, link)
  Tracker:CheckReset()
  Tracker:Award(source)
  Tracker:AddLog("gear", fmt("%s <- %s", source, link))
  WithIlvl(link, function(v) Tracker:Learn(source, v) end)
end

local function ExpireWindow(win)
  for i, w in ipairs(windows) do
    if w == win then table.remove(windows, i); break end
  end
  if win.done or not Tracker.weekly then return end
  if CAP_DETECT[win.source] then
    Tracker.weekly.done[win.source] = true
    Tracker:AddLog("nogear", win.source .. " -> marked done (no gear)")
    Refresh()
  else
    Tracker:AddLog("nogear", win.source .. " (no gear, not marked)")
  end
end

function Tracker:OpenWindow(source, name)
  if self:IsLogging() then self:ScheduleSnapshot() end
  if not ready then return end
  self:CheckReset()
  self:AddLog("container", fmt("%s opened (%s)", source, name or "?"))
  -- gear that landed just before the bag update
  local now = Now()
  for i = 1, #recentGear do
    local g = recentGear[i]
    if now - g.t <= LOOKBACK_SECONDS then
      table.remove(recentGear, i)
      ResolveGear(source, g.link)
      return
    end
  end
  local win = { t = now, source = source, name = name }
  windows[#windows + 1] = win
  C_Timer.After(WINDOW_SECONDS, function() ExpireWindow(win) end)
end

function Tracker:ScanBags()
  local bm = BuildBagMap()
  if not bm then return end
  local old = bagSnap
  bagSnap = bm
  if not old then return end
  local busy = VendorOrTradeOpen()
  for id, e in pairs(old) do
    local cur = bm[id] and bm[id].count or 0
    if cur < e.count then
      local name = LinkName(e.link)
      self:AddLog("bagdrop", fmt("%s x%d -> x%d (id %d)%s", e.link or "?", e.count, cur, id, busy and " [busy]" or ""))
      if not busy and not GearLink(e.link) then
        local src = self:SourceFor(id, name)
        if src then
          for _ = 1, math.min(e.count - cur, 5) do self:OpenWindow(src, name) end
        end
      end
    end
  end
end

---------------------------------------------------------------------------
-- Loot parsing
---------------------------------------------------------------------------
local selfPatterns
local function BuildSelfPatterns()
  selfPatterns = {}
  local names = { "LOOT_ITEM_SELF", "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF",
    "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "LOOT_ITEM_CREATED_SELF", "LOOT_ITEM_CREATED_SELF_MULTIPLE" }
  for _, name in ipairs(names) do
    local s = _G[name]
    if type(s) == "string" then
      local p = s:gsub("([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1")
      p = p:gsub("%%%d%$s", "(.+)"):gsub("%%s", "(.+)")
      p = p:gsub("%%%d%$d", "%%d+"):gsub("%%d", "%%d+")
      selfPatterns[#selfPatterns + 1] = "^" .. p
    end
  end
end

local function OwnLootLink(msg)
  if not selfPatterns then BuildSelfPatterns() end
  for _, p in ipairs(selfPatterns) do
    local cap = msg:match(p)
    if cap then
      return cap:match("|c%x+|Hitem:.-|h%[.-%]|h|r") or cap:match("|Hitem:.-|h%[.-%]|h")
    end
  end
  if msg:match("^You receive") then
    return msg:match("|c%x+|Hitem:.-|h%[.-%]|h|r") or msg:match("|Hitem:.-|h%[.-%]|h")
  end
end

-- key under which gear looted right now is learned (current activity), or nil
local ActKey

local function CurrentLootKey()
  if mplus then return "mplus_" .. tostring(mplus.level) end
  if act then return ActKey(act) end
  return nil
end

function Tracker:OnLoot(msg)
  if type(msg) ~= "string" then return end
  local link = OwnLootLink(msg)
  if not link then return end
  self:AddLog("loot", link)
  if not GearLink(link) then return end
  -- an open container window gets the gear first
  local win = windows[1]
  if win then
    win.done = true
    table.remove(windows, 1)
    ResolveGear(win.source, link)
    return
  end
  local now = Now()
  for i = #recentGear, 1, -1 do
    if now - recentGear[i].t > LOOKBACK_SECONDS + 2 then table.remove(recentGear, i) end
  end
  recentGear[#recentGear + 1] = { t = now, link = link }
  local key = CurrentLootKey()
  if key then WithIlvl(link, function(v) Tracker:Learn(key, v) end) end
end

---------------------------------------------------------------------------
-- Prey hunts
---------------------------------------------------------------------------
-- Returns hunt name, source key ("prey_normal" ...) or nil.
local function ParsePrey(title)
  if type(title) ~= "string" then return nil end
  local name, diff = title:match("^Prey: (.+) %((%a+)%)$")
  if not name then return nil end
  local key = PREY_DIFF[diff:lower()]
  if not key then return nil end
  return name, key
end

function Tracker:OnQuestAccepted(questID, retried)
  if not questID or not self.char then return end
  local title = TitleFor(questID)
  if not title then
    if not retried then C_Timer.After(1, function() Tracker:OnQuestAccepted(questID, true) end) end
    return
  end
  local name, key = ParsePrey(title)
  if not key then return end
  self.char.preyStart[questID] = { t = time(), key = key }
  self:AddLog("prey", fmt("accepted %d %s", questID, title))
end

function Tracker:OnQuestTurnedIn(questID)
  if not questID or not self.weekly then return end
  local title = TitleFor(questID)
  local _, key = ParsePrey(title)
  local ps = self.char and self.char.preyStart
  local start = ps and ps[questID]
  if not key and start then key = start.key end
  if not key then return end
  self:CheckReset()
  local w = self.weekly
  w.hunts[key] = (w.hunts[key] or 0) + 1
  if not start and ps then -- accepted before the addon saw it: fall back to the latest same-difficulty start
    for id, s in pairs(ps) do
      if s.key == key and time() - s.t < 10800 and (not start or s.t > start.t) then start = s end
    end
  end
  if ps then ps[questID] = nil end
  self:AddLog("prey", fmt("completed %d %s (%s hunts=%d)", questID, title or "?", key, w.hunts[key]))
  if start then
    self:RecordTime(key, (time() - start.t) / 60, { min = 0.5, max = 120 })
  end
  Refresh()
end

---------------------------------------------------------------------------
-- Instance activities
---------------------------------------------------------------------------
local function DelveTier(diffName)
  local d = type(diffName) == "string" and diffName:match("(%d+)")
  if d then return tonumber(d) end
  if C_DelvesUI then
    for _, fn in ipairs({ "GetCurrentDelveTier", "GetCurrentTier", "GetDelveTier" }) do
      if type(C_DelvesUI[fn]) == "function" then
        local ok, v = pcall(C_DelvesUI[fn])
        if ok and type(v) == "number" and v > 0 then return v end
      end
    end
  end
  return nil
end

-- Returns timing key (may be nil for delves whose tier is unknown yet) and kind, or nil if not tracked.
local function ClassifyInstance(name, diffID, diffName)
  local lname, ldiff = (name or ""):lower(), (diffName or ""):lower()
  if lname:find("labyrinth") or ldiff:find("labyrinth") then return "labyrinth", "scenario" end
  if diffID == 208 then
    local tier = DelveTier(diffName)
    return tier and ("delve_" .. tier) or nil, "delve", tier
  elseif diffID == 2 then return "dng_heroic", "dungeon"
  elseif diffID == 23 then return "dng_m0", "dungeon"
  elseif RAID_DIFF[diffID] then return "raid_" .. RAID_DIFF[diffID] .. "_boss", "raid"
  end
  return nil
end

ActKey = function(a)
  if a.key then return a.key end
  if a.kind == "delve" then
    local diffName
    if GetInstanceInfo then
      local ok, _, _, _, dn = pcall(GetInstanceInfo)
      if ok then diffName = dn end
    end
    local tier = DelveTier(diffName)
    if tier then a.tier = tier; a.key = "delve_" .. tier end
  end
  return a.key
end

local function CurrentInstance()
  if not GetInstanceInfo then return nil end
  local ok, name, itype, diffID, diffName, _, _, _, instID = pcall(GetInstanceInfo)
  if not ok or not itype or itype == "none" then return nil end
  return name, itype, diffID, diffName, instID
end

function Tracker:EndActivity(reason)
  local a = act
  act = nil
  if not a then return end
  if a.kind == "dungeon" and not a.recorded and not a.partial and a.kills >= DNG_MIN_KILLS and a.lastKill then
    a.recorded = true
    local key = ActKey(a)
    if key then self:RecordTime(key, (a.lastKill - a.start) / 60) end
  end
  self:AddLog("instance", fmt("left %s (%s)", tostring(a.key or a.kind), reason or "?"))
end

function Tracker:StartActivity(name, diffID, diffName, instID, partial)
  local key, kind, tier = ClassifyInstance(name, diffID, diffName)
  if not kind then return end
  act = { key = key, kind = kind, tier = tier, instID = instID, diffID = diffID, start = Now(),
    lastBoss = Now(), kills = 0, partial = partial and true or false }
  self:AddLog("instance", fmt("entered %s (%s) key=%s diff=%s%s", tostring(name), kind, tostring(key),
    tostring(diffID), partial and " [partial]" or ""))
end

function Tracker:OnInstanceChange(isLogin, isReload)
  if not ready then return end
  local name, itype, diffID, diffName, instID = CurrentInstance()
  if not name then
    if act then self:EndActivity("left") end
    mplus = nil
    return
  end
  local key, kind = ClassifyInstance(name, diffID, diffName)
  if act then
    if act.instID == instID and act.diffID == diffID then return end
    -- delve floors may hand out a new instance id: keep timing the same run
    if kind == "delve" and act.kind == "delve" and not act.recorded and key == act.key then
      act.instID = instID
      return
    end
    self:EndActivity("moved")
  end
  if kind then self:StartActivity(name, diffID, diffName, instID, isLogin or isReload) end
end

function Tracker:CompleteActivity()
  local a = act
  if not a or a.recorded then return end
  local key = ActKey(a)
  a.recorded = true
  if a.kind == "delve" and a.tier then
    local w = self.weekly
    if w then
      self:CheckReset()
      w.delves[a.tier] = (w.delves[a.tier] or 0) + 1
    end
  end
  if key and not a.partial and a.kind ~= "raid" then
    self:RecordTime(key, (Now() - a.start) / 60)
  end
  Refresh()
end

function Tracker:OnEncounterEnd(success)
  local a = act
  if not a or success ~= 1 then return end
  local now = Now()
  a.kills = a.kills + 1
  if a.kind == "raid" then
    if not (a.partial and a.kills == 1) then
      self:RecordTime(ActKey(a), (now - a.lastBoss) / 60, { min = 0.3, max = 90 })
    end
    a.lastBoss = now
  elseif a.kind == "dungeon" then
    a.lastKill = now
  end
end

function Tracker:OnChallengeStart()
  local level
  if C_ChallengeMode and C_ChallengeMode.GetActiveKeystoneInfo then
    local ok, lvl = pcall(C_ChallengeMode.GetActiveKeystoneInfo)
    if ok and type(lvl) == "number" and lvl > 0 then level = lvl end
  end
  if not level then mplus = nil; return end
  mplus = { level = level, start = Now() }
  self:AddLog("instance", "mythic+ started level " .. level)
end

function Tracker:OnChallengeComplete()
  local m = mplus
  mplus = nil
  local level = m and m.level
  local mins = m and (Now() - m.start) / 60
  if C_ChallengeMode and C_ChallengeMode.GetCompletionInfo then
    local ok, _, lvl, ms = pcall(C_ChallengeMode.GetCompletionInfo)
    if ok then
      level = level or (type(lvl) == "number" and lvl or nil)
      if not mins and type(ms) == "number" and ms > 0 then mins = ms / 60000 end
    end
  end
  if level and mins then
    self:RecordTime("mplus_" .. level, mins)
  end
end

---------------------------------------------------------------------------
-- Dungeon / raid finder queue
---------------------------------------------------------------------------
local function QueueRole()
  if GetLFGRoles then
    local ok, _, tank, healer, dps = pcall(GetLFGRoles)
    if ok then
      local n = (tank and 1 or 0) + (healer and 1 or 0) + (dps and 1 or 0)
      if n == 1 then return tank and "TANK" or healer and "HEALER" or "DAMAGER" end
    end
  end
  if GetSpecialization and GetSpecializationRole then
    local ok, spec = pcall(GetSpecialization)
    if ok and spec then
      local ok2, role = pcall(GetSpecializationRole, spec)
      if ok2 and role then return role end
    end
  end
  return "DAMAGER"
end

local function LFGState()
  if not GetLFGMode then return nil end
  for _, cat in ipairs({ LE_LFG_CATEGORY_LFD or 1, LE_LFG_CATEGORY_RF or 3 }) do
    local ok, mode = pcall(GetLFGMode, cat)
    if ok and mode then
      local qt
      if mode == "queued" and GetLFGQueueStats then
        local ok2, v = pcall(function() return (select(17, GetLFGQueueStats(cat))) end)
        if ok2 and type(v) == "number" and v > 0 then qt = v end
      end
      return mode, qt
    end
  end
  return nil
end

function Tracker:OnLFGUpdate()
  local mode, qt = LFGState()
  if mode == "queued" then
    if not queue then
      queue = { start = qt or Now(), role = QueueRole() }
    end
  elseif mode == "proposal" or mode == "rolecheck" then
    -- keep waiting for LFG_PROPOSAL_SHOW
  else
    queue = nil
  end
end

function Tracker:OnLFGProposal()
  if not queue then self:OnLFGUpdate() end
  local q = queue
  queue = nil
  if not q then return end
  self:RecordTime("queue_finder_" .. q.role, (Now() - q.start) / 60, { min = 0.02, max = 90 })
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local function CaptureQuestReward()
  local id = GetQuestID and GetQuestID()
  if not id then return end
  local parts = {}
  local choices = GetNumQuestChoices and GetNumQuestChoices() or 0
  for i = 1, choices do
    local l = GetQuestItemLink and GetQuestItemLink("choice", i)
    if l then parts[#parts + 1] = "choice:" .. l end
  end
  local rewards = GetNumQuestRewards and GetNumQuestRewards() or 0
  for i = 1, rewards do
    local l = GetQuestItemLink and GetQuestItemLink("reward", i)
    if l then parts[#parts + 1] = "reward:" .. l end
  end
  lastQuestReward = { id = id, text = table.concat(parts, " ") }
end

local f = CreateFrame("Frame")
for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "QUEST_COMPLETE", "QUEST_ACCEPTED",
  "QUEST_TURNED_IN", "BAG_UPDATE_DELAYED", "CHAT_MSG_LOOT", "LOOT_CLOSED", "SCENARIO_COMPLETED",
  "CHALLENGE_MODE_START", "CHALLENGE_MODE_COMPLETED", "CHALLENGE_MODE_RESET", "ENCOUNTER_END",
  "LFG_COMPLETION_REWARD", "LFG_UPDATE", "LFG_QUEUE_STATUS_UPDATE", "LFG_PROPOSAL_SHOW",
  "LFG_PROPOSAL_FAILED", "WEEKLY_REWARDS_UPDATE" }) do
  pcall(f.RegisterEvent, f, ev)
end

f:SetScript("OnEvent", function(_, event, ...)
  if not ready then return end
  if event == "PLAYER_ENTERING_WORLD" then
    local isLogin, isReload = ...
    Tracker:BindChar()
    Tracker:CheckReset()
    bagSnap = nil
    Tracker:ScanBags()
    wipe(windows)
    wipe(recentGear)
    Tracker:OnInstanceChange(isLogin, isReload)
    if Tracker:IsLogging() then Tracker:SnapshotAll(true) end
    C_Timer.After(5, function() Tracker:LearnVault() end)
  elseif event == "ZONE_CHANGED_NEW_AREA" then
    Tracker:OnInstanceChange(false, false)
  elseif event == "QUEST_COMPLETE" then
    if Tracker:IsLogging() then CaptureQuestReward() end
  elseif event == "QUEST_ACCEPTED" then
    local questID = ...
    if type(questID) ~= "number" then questID = select(2, ...) end
    Tracker:OnQuestAccepted(questID)
  elseif event == "QUEST_TURNED_IN" then
    local questID, xp, money = ...
    if Tracker:IsLogging() then
      local rw = (lastQuestReward and lastQuestReward.id == questID) and lastQuestReward.text or ""
      Tracker:AddLog("turnin", fmt("%s %s xp=%s copper=%s %s", tostring(questID), TitleFor(questID) or "?",
        tostring(xp or 0), tostring(money or 0), rw))
      lastQuestReward = nil
      Tracker:ScheduleSnapshot()
    end
    Tracker:OnQuestTurnedIn(questID)
  elseif event == "CHAT_MSG_LOOT" then
    Tracker:OnLoot((...))
  elseif event == "BAG_UPDATE_DELAYED" then
    Tracker:ScanBags() -- full quest snapshot only after turn-ins / container opens (lighter)
  elseif event == "SCENARIO_COMPLETED" or event == "LFG_COMPLETION_REWARD" then
    Tracker:CompleteActivity()
  elseif event == "CHALLENGE_MODE_START" then
    Tracker:OnChallengeStart()
  elseif event == "CHALLENGE_MODE_COMPLETED" then
    Tracker:OnChallengeComplete()
  elseif event == "CHALLENGE_MODE_RESET" then
    mplus = nil
  elseif event == "ENCOUNTER_END" then
    local _, _, _, _, success = ...
    Tracker:OnEncounterEnd(success)
  elseif event == "LFG_UPDATE" or event == "LFG_QUEUE_STATUS_UPDATE" then
    Tracker:OnLFGUpdate()
  elseif event == "LFG_PROPOSAL_SHOW" then
    Tracker:OnLFGProposal()
  elseif event == "LFG_PROPOSAL_FAILED" then
    queue = nil
  elseif event == "WEEKLY_REWARDS_UPDATE" then
    Tracker:LearnVault()
  end
end)

---------------------------------------------------------------------------
-- Slash helper: Tracker:HandleSlash(cmd, arg) -> true if handled
---------------------------------------------------------------------------
local function SortedKeys(t)
  local keys = {}
  for k in pairs(t) do keys[#keys + 1] = tostring(k) end
  table.sort(keys)
  return keys
end

function Tracker:HandleSlash(cmd, arg)
  if cmd == "log" then
    local on
    if arg == "on" then on = true elseif arg == "off" then on = false else on = not self:IsLogging() end
    self:SetLogging(on)
    Say("discovery logging " .. (on and "ON" or "off") ..
      (on and " (turn in quests / open caches, then /gsc dumplog)" or ""))
    return true
  elseif cmd == "dumplog" then
    self:PrintLog(tonumber(arg) or 40)
    return true
  elseif cmd == "clearlog" then
    self:ClearLog()
    Say("log cleared")
    return true
  elseif cmd == "weekly" then
    self:CheckReset()
    local w = self.weekly
    if not w then Say("tracker not initialised"); return true end
    local seen, keys = {}, {}
    local function add(k) if not seen[k] then seen[k] = true; keys[#keys + 1] = k end end
    add("prey_normal"); add("prey_hard"); add("prey_nightmare"); add("cache_pinnacle")
    for k in pairs(w.counts) do add(k) end
    for k in pairs(w.done) do add(k) end
    local flags = ns.Data and ns.Data.trackFlagQuests
    if flags then for k in pairs(flags) do add(Canon(k)) end end
    table.sort(keys)
    local left = (w.resetAt or 0) - time()
    Say(fmt("weekly reset %s (in %dh %dm) char %s", w.resetAt > 0 and date("%Y-%m-%d %H:%M", w.resetAt) or "unknown",
      left > 0 and floor(left / 3600) or 0, left > 0 and floor((left % 3600) / 60) or 0, tostring(self.charKey)))
    for _, k in ipairs(keys) do
      print(fmt("  %-16s gear=%d flagged=%d count=%d/%d done=%s", k, w.counts[k] or 0, FlaggedCount(k),
        self:Count(k), LimitFor(k), tostring(w.done[k] and true or false)))
    end
    for _, k in ipairs(SortedKeys(w.hunts)) do print(fmt("  hunts %-12s %d", k, w.hunts[k])) end
    for _, k in ipairs(SortedKeys(w.delves)) do print(fmt("  delves tier %-5s %d", k, w.delves[k])) end
    return true
  elseif cmd == "learned" then
    local db = self.db
    if not db then Say("tracker not initialised"); return true end
    Say("learned item levels (median of last " .. MAX_SAMPLES .. ")")
    for _, k in ipairs(SortedKeys(db.learned)) do
      if k ~= "vault" then
        print(fmt("  %-18s ilvl %s (n=%d)", k, tostring(self:LearnedIlvl(k)), #db.learned[k]))
      end
    end
    for _, k in ipairs(SortedKeys(db.learned.vault)) do
      print(fmt("  vault %-12s ilvl %d", k, db.learned.vault[k]))
    end
    Say("average minutes (median of last " .. TIMING_USE .. ", needs 2+ samples)")
    for _, k in ipairs(SortedKeys(db.timings)) do
      local avg = self:AvgMins(k)
      print(fmt("  %-22s %s (n=%d)", k, avg and fmt("%.1f", avg) or "-", #db.timings[k]))
    end
    return true
  end
  return false
end
