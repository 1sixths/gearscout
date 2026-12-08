-- GearScout tracker: counts weekly loot-limited rewards the API doesn't expose
-- (Prey end-of-hunt gear, weekly pinnacle caches) and offers discovery logging to find
-- the quest / item IDs that identify them.
--
-- Data hooks (all optional, fill in after discovery):
--   ns.Data.trackFlagQuests = { prey_nightmare = { questID, ... }, caches = { ... } }
--   ns.Data.trackTriggers   = { quests = { [questID] = "prey_nightmare" }, items = { [itemID] = "caches" } }
local ADDON, ns = ...
local Tracker = {}
ns.Tracker = Tracker

local time, floor, fmt = time, math.floor, string.format

local PENDING_SECONDS = 10
local LOG_CAP = 300
local SNAP_THROTTLE = 2
local DEFAULT_LIMIT = 2
local PREFIX = "|cffffd100GearScout:|r "

local pending = {}      -- key -> token table while a gear window is open
local recentGear = {}   -- { { t = GetTime(), link = ... } } own equippable loot in the last few seconds
local itemSnap          -- itemID -> count for trigger items
local questSnap         -- set of completed quest IDs
local bagSnap           -- itemID -> { count, link } for container contents
local lastSnapAt = 0
local snapScheduled = false
local lastQuestReward   -- { questID, text } captured at QUEST_COMPLETE
local ready = false

local function Say(msg) print(PREFIX .. msg) end

local function Refresh()
  if ns.UI and ns.UI.Refresh then ns.UI:Refresh() end
end

---------------------------------------------------------------------------
-- Saved data / weekly reset
---------------------------------------------------------------------------
local function SecondsToReset()
  if C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset then
    local ok, s = pcall(C_DateAndTime.GetSecondsUntilWeeklyReset)
    if ok and type(s) == "number" and s > 0 then return s end
  end
  return nil
end

function Tracker:CheckReset()
  local w = self.weekly
  if not w then return end
  local now = time()
  if w.resetAt and w.resetAt > 0 and now >= w.resetAt then
    wipe(w.counts)
    wipe(w.done)
    wipe(pending)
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
  db.weekly = type(db.weekly) == "table" and db.weekly or {}
  local w = db.weekly
  w.resetAt = tonumber(w.resetAt) or 0
  w.counts = type(w.counts) == "table" and w.counts or {}
  w.done = type(w.done) == "table" and w.done or {}
  db.log = type(db.log) == "table" and db.log or {}
  self.db, self.weekly, self.log = db, w, db.log
  self:CheckReset()
  ready = true
  self:SnapshotItems()
  if self:IsLogging() then self:SnapshotAll(true) end
end

---------------------------------------------------------------------------
-- Counting API
---------------------------------------------------------------------------
local function LimitFor(key)
  local D = ns.Data
  if key == "caches" then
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
  local list = D and D.trackFlagQuests and D.trackFlagQuests[key]
  if type(list) ~= "table" or not C_QuestLog or not C_QuestLog.IsQuestFlaggedCompleted then return 0 end
  local n = 0
  for _, id in ipairs(list) do
    local ok, flagged = pcall(C_QuestLog.IsQuestFlaggedCompleted, id)
    if ok and flagged then n = n + 1 end
  end
  return n
end

function Tracker:Count(key)
  self:CheckReset()
  local logged = self.weekly and self.weekly.counts and self.weekly.counts[key] or 0
  return math.max(logged, FlaggedCount(key))
end

function Tracker:IsDone(key, limit)
  if self.weekly and self.weekly.done and self.weekly.done[key] then return true end
  return self:Count(key) >= (limit or LimitFor(key))
end

function Tracker:Remaining(key, limit)
  limit = limit or LimitFor(key)
  if self:IsDone(key, limit) then return 0 end
  return math.max(0, limit - self:Count(key))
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
    questSnap, bagSnap = nil, nil
  end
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
-- Snapshots (discovery)
---------------------------------------------------------------------------
local function BuildQuestSet()
  if not C_QuestLog or not C_QuestLog.GetAllCompletedQuestIDs then return nil end
  local ok, ids = pcall(C_QuestLog.GetAllCompletedQuestIDs)
  if not ok or type(ids) ~= "table" then return nil end
  local set = {}
  for _, id in ipairs(ids) do set[id] = true end
  return set
end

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

local function QuestTitle(id)
  if C_QuestLog and C_QuestLog.GetTitleForQuestID then
    local ok, t = pcall(C_QuestLog.GetTitleForQuestID, id)
    if ok and t then return t end
  end
  return "?"
end

-- Diff completed quests and container contents against the previous snapshot.
function Tracker:SnapshotAll(initial)
  if not self:IsLogging() then return end
  lastSnapAt = GetTime()
  local qs = BuildQuestSet()
  if qs then
    if questSnap and not initial then
      for id in pairs(qs) do
        if not questSnap[id] then
          self:AddLog("newquest", fmt("%d %s", id, QuestTitle(id)))
        end
      end
    end
    questSnap = qs
  end
  local bm = BuildBagMap()
  if bm then
    if bagSnap and not initial then
      for id, old in pairs(bagSnap) do
        local cur = bm[id] and bm[id].count or 0
        if cur < old.count then
          self:AddLog("bagdrop", fmt("%s x%d -> x%d (id %d)", old.link or "?", old.count, cur, id))
        end
      end
    end
    bagSnap = bm
  end
end

-- Throttled (>= 2s) snapshot; coalesces bursts into one trailing run.
function Tracker:ScheduleSnapshot()
  if not self:IsLogging() or snapScheduled then return end
  local wait = SNAP_THROTTLE - (GetTime() - lastSnapAt)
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
-- Trigger items (bag-count drops)
---------------------------------------------------------------------------
local function TriggerItems()
  local T = ns.Data and ns.Data.trackTriggers
  return T and type(T.items) == "table" and T.items or nil
end

local function ItemCount(id)
  if C_Item and C_Item.GetItemCount then
    local ok, n = pcall(C_Item.GetItemCount, id)
    if ok then return n or 0 end
  end
  return 0
end

function Tracker:SnapshotItems()
  local items = TriggerItems()
  if not items then itemSnap = nil; return end
  itemSnap = {}
  for id in pairs(items) do itemSnap[id] = ItemCount(id) end
end

local function VendorOrTradeOpen()
  return (MerchantFrame and MerchantFrame:IsShown()) or (MailFrame and MailFrame:IsShown())
    or (TradeFrame and TradeFrame:IsShown()) or (AuctionHouseFrame and AuctionHouseFrame:IsShown())
end

function Tracker:CheckItemDrops()
  local items = TriggerItems()
  if not items then itemSnap = nil; return end
  if not itemSnap then self:SnapshotItems(); return end
  local sold = VendorOrTradeOpen()
  for id, key in pairs(items) do
    local now = ItemCount(id)
    local before = itemSnap[id] or now
    itemSnap[id] = now
    if now < before and not sold then
      self:OpenPending(key, "item " .. id)
    end
  end
end

---------------------------------------------------------------------------
-- Pending windows / loot detection
---------------------------------------------------------------------------
local function GearLink(link)
  if not link or not C_Item or not C_Item.GetItemInfoInstant then return false end
  local ok, _, _, _, equipLoc = pcall(C_Item.GetItemInfoInstant, link)
  if not ok or not equipLoc or equipLoc == "" then return false end
  return equipLoc ~= "INVTYPE_NON_EQUIP_IGNORE" and equipLoc ~= "INVTYPE_BAG"
    and equipLoc ~= "INVTYPE_AMMO" and equipLoc ~= "INVTYPE_QUIVER"
end

function Tracker:Award(key)
  local w = self.weekly
  if not w then return end
  w.counts[key] = (w.counts[key] or 0) + 1
  pending[key] = nil
  Refresh()
end

function Tracker:OpenPending(key, why)
  if not ready then return end
  self:CheckReset()
  self:AddLog("trigger", fmt("%s via %s", key, why or "?"))
  -- gear that arrived just before the trigger fired counts too
  local now = GetTime()
  for i = #recentGear, 1, -1 do
    if now - recentGear[i].t <= 2 then
      table.remove(recentGear, i)
      self:Award(key)
      return
    end
  end
  local token = {}
  pending[key] = token
  C_Timer.After(PENDING_SECONDS, function()
    if pending[key] == token then
      pending[key] = nil
      if Tracker.weekly then
        Tracker.weekly.done[key] = true
        Tracker:AddLog("nogear", key .. " -> marked done")
        Refresh()
      end
    end
  end)
end

-- Turn the WoW loot format strings into Lua patterns (own loot only).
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
  -- Fallback for clients where the format globals differ: "You receive ..." prefix.
  if msg:match("^You receive") then
    return msg:match("|c%x+|Hitem:.-|h%[.-%]|h|r") or msg:match("|Hitem:.-|h%[.-%]|h")
  end
end

function Tracker:OnLoot(msg)
  if type(msg) ~= "string" then return end
  local link = OwnLootLink(msg)
  if not link then return end
  self:AddLog("loot", link)
  if not GearLink(link) then return end
  -- close the (single) open window, if any
  for key in pairs(pending) do
    self:Award(key)
    return
  end
  local now = GetTime()
  for i = #recentGear, 1, -1 do
    if now - recentGear[i].t > 5 then table.remove(recentGear, i) end
  end
  recentGear[#recentGear + 1] = { t = now, link = link }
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
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("QUEST_COMPLETE")
f:RegisterEvent("QUEST_TURNED_IN")
f:RegisterEvent("BAG_UPDATE_DELAYED")
f:RegisterEvent("CHAT_MSG_LOOT")
f:RegisterEvent("LOOT_CLOSED")
f:SetScript("OnEvent", function(_, event, ...)
  if not ready then return end
  if event == "PLAYER_ENTERING_WORLD" then
    Tracker:CheckReset()
    Tracker:SnapshotItems()
    if Tracker:IsLogging() then Tracker:SnapshotAll(true) end
  elseif event == "QUEST_COMPLETE" then
    if Tracker:IsLogging() then CaptureQuestReward() end
  elseif event == "QUEST_TURNED_IN" then
    local questID, xp, money = ...
    if Tracker:IsLogging() then
      local rw = (lastQuestReward and lastQuestReward.id == questID) and lastQuestReward.text or ""
      Tracker:AddLog("turnin", fmt("%s %s xp=%s copper=%s %s", tostring(questID), QuestTitle(questID),
        tostring(xp or 0), tostring(money or 0), rw))
      lastQuestReward = nil
      Tracker:ScheduleSnapshot()
    end
    local T = ns.Data and ns.Data.trackTriggers
    local key = T and type(T.quests) == "table" and T.quests[questID]
    if key then
      Tracker:OpenPending(key, "quest " .. questID)
      Refresh()
    end
  elseif event == "CHAT_MSG_LOOT" then
    Tracker:OnLoot((...))
  elseif event == "LOOT_CLOSED" then
    Tracker:ScheduleSnapshot()
  elseif event == "BAG_UPDATE_DELAYED" then
    Tracker:CheckItemDrops()
    Tracker:ScheduleSnapshot()
  end
end)

---------------------------------------------------------------------------
-- Slash helper: Tracker:HandleSlash(cmd, arg) -> true if handled
---------------------------------------------------------------------------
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
    add("prey_normal"); add("prey_hard"); add("prey_nightmare"); add("caches")
    for k in pairs(w.counts) do add(k) end
    for k in pairs(w.done) do add(k) end
    local flags = ns.Data and ns.Data.trackFlagQuests
    if flags then for k in pairs(flags) do add(k) end end
    table.sort(keys)
    local left = (w.resetAt or 0) - time()
    Say(fmt("weekly reset %s (in %dh %dm)", w.resetAt > 0 and date("%Y-%m-%d %H:%M", w.resetAt) or "unknown",
      left > 0 and floor(left / 3600) or 0, left > 0 and floor((left % 3600) / 60) or 0))
    for _, k in ipairs(keys) do
      print(fmt("  %-16s logged=%d flagged=%d count=%d/%d done=%s", k, w.counts[k] or 0, FlaggedCount(k),
        self:Count(k), LimitFor(k), tostring(w.done[k] and true or false)))
    end
    return true
  end
  return false
end
