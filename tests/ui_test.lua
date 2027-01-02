-- Stub harness for the v0.5 UI: texlua ui_test.lua  (run from /home/claude/test)
local frames, timers = {}, {}
local Obj = {}
-- Unknown CamelCase keys are WoW API methods (no-ops); unknown lowercase keys are plain nil fields.
Obj.__index = function(t, k)
  if Obj[k] then return Obj[k] end
  if type(k) == "string" and k:match("^%u") then return function(self) return self end end
  return nil
end
local function new(name)
  local o = setmetatable({ _scripts = {}, _hooks = {}, _shown = true, _text = "", _scale = 1, _w = 100, _h = 20,
    _alpha = 1, _scroll = 0 }, Obj)
  if name then _G[name] = o end
  return o
end
function Obj:SetScript(k, fn) self._scripts[k] = fn end
function Obj:SetValue(v) self._value = v end
function Obj:GetValue() return self._value or 0 end
function Obj:GetMinMaxValues() return self._min or 0, self._max or 1 end
function Obj:SetMinMaxValues(a, b) self._min, self._max = a, b end
function Obj:GetScript(k) return self._scripts[k] end
function Obj:HookScript(k, fn) self._hooks[k] = self._hooks[k] or {}; table.insert(self._hooks[k], fn) end
function Obj:Show() self._shown = true; if self._scripts.OnShow then self._scripts.OnShow(self) end end
function Obj:Hide() local was = self._shown; self._shown = false; if was and self._scripts.OnHide then self._scripts.OnHide(self) end end
function Obj:IsShown() return self._shown end
function Obj:SetShown(v) if v then self:Show() else self:Hide() end end
function Obj:SetText(t) self._text = t or "" end
function Obj:GetText() return self._text end
function Obj:GetStringWidth() return #tostring(self._text) * 7 end
function Obj:GetStringHeight()
  local _, n = tostring(self._text):gsub("\n", "")
  return 14 * (n + 1)
end
function Obj:SetScale(s) self._scale = s end
function Obj:GetScale() return self._scale end
function Obj:GetWidth() return self._w end
function Obj:SetWidth(w) self._w = w end
function Obj:GetHeight() return self._h end
function Obj:SetHeight(h) self._h = h end
function Obj:SetSize(w, h) self._w, self._h = w, h end
function Obj:GetLeft() return 100 end
function Obj:GetTop() return 500 end
function Obj:GetCenter() return 500, 400 end
function Obj:GetPoint() return "TOPLEFT", UIParent, "BOTTOMLEFT", 10, -20 end
function Obj:SetPoint(...) self._pt = { ... } end
function Obj:GetEffectiveScale() return 1 end
function Obj:IsMouseOver() return false end
function Obj:SetFont() return true end
function Obj:SetAlpha(a) self._alpha = a end
function Obj:GetVerticalScrollRange() return 0 end
function Obj:GetVerticalScroll() return self._scroll end
function Obj:SetVerticalScroll(v) self._scroll = v end
function Obj:GetName() return nil end
function Obj:CreateFontString() return new() end
function Obj:CreateTexture() return new() end
function CreateFrame(kind, name) local o = new(name); o._kind = kind; frames[#frames + 1] = o; return o end
function CreateFont(name) return new(name) end
GameFontNormal = new()
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
Enum = { UITextureSliceMode = { Stretched = 1 } }
UIParent = new(); UISpecialFrames = {}
Minimap = new(); Minimap._w = 140
GameTooltip = new(); GameTooltip_Hide = function() end
tinsert = table.insert
C_Timer = { After = function(t, fn) timers[#timers + 1] = fn end }
local now = 0
GetTime = function() return now end
local ctrl, shift = true, false
IsControlKeyDown = function() return ctrl end
IsShiftKeyDown = function() return shift end
GetCursorPosition = function() return 700, 400 end
function GetAverageItemLevel() return 0, 250 end
function RequestRaidInfo() end
function UnitName() return "Skum" end
C_DateAndTime = { GetSecondsUntilWeeklyReset = function() return 3 * 86400 + 14 * 3600 end }
SlashCmdList = {}
local printed = {}
print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end
local rawprint = io.write

local ns = { Data = { season = "S1" } }
local GS = { keys = { found = true, keys = 1, shards = 0, shardRoom = 10 }, avg = 250, ROLE_LABEL = { TANK = "Tank", HEALER = "Healer", DAMAGER = "DPS" } }
ns.GS = GS
function GS:InitDB() GearScoutDB = GearScoutDB or { budget = 60, sort = "recommended" }; self.db = GearScoutDB end
local function mk(id, mins, v, extra)
  local t = { id = id, title = "Task " .. id, detail = "detail " .. id, mins = mins, value = v, eff = v / (mins / 60), cat = "loot" }
  for k, x in pairs(extra or {}) do t[k] = x end
  return t
end
local done, skipped = {}, {}
local gearOn = true
local function allTasks()
  local ts = {
    mk("vault_dungeon_m6", 40, 1.25, { cat = "vault", group = "vault_dungeon", vaultPart = 1.0, crestPart = 0.2, title = "Vault Dungeons: 1x Mythic+ 6",
      detail = "slot 1 -> 311 (have 0/8). Vault item arrives next reset.", timingNote = "your avg", learned = true }),
    mk("delve", 21, 0.25, { steps = { "s1", "s2", "s3", "s4" } }),
    mk("prey_normal", 20, 0.17, { count = 2 }),
    mk("dng_heroic", 10, 0, { hidden = true, reason = "needs ilvl 280" }),
    mk("c", 15, 0.1, { filler = true }),
  }
  if gearOn then
    ts[#ts + 1] = mk("spend_crests", 3, 0.04, { cat = "vault", title = "Upgrade gear with crests: 2 upgrades ready",
      steps = { "Shoulder 3/6 -> 4/6", "Ring 2/6 -> 3/6", "a", "b", "c", "d", "e", "f", "g", "h" } })
    ts[#ts + 1] = mk("wq_1", 6, 0.09, { title = "World quest: Bog Bugs", detail = "Eversong - Head 306 (+6)" })
    ts[#ts + 1] = mk("tier_info", 1, 0, { cat = "blocked", title = "Tier set", steps = { "Raid boss 3", "Dungeon M+" } })
    ts[#ts + 1] = mk("trade_hero", 3, 0.02, { cat = "vault", title = "Trade crests" })
  end
  return ts
end
function GS:BuildTasks()
  local out = {}
  for _, t in ipairs(allTasks()) do
    t.skipped = skipped[t.id] or nil
    if not done[t.id] and (not t.hidden or self.db.showHidden) then out[#out + 1] = t end
  end
  return out
end
function GS:Plan(tasks, budget)
  self.planOrder = {}
  local tot, g = 0, 0
  local list = {}
  for _, t in ipairs(tasks) do list[#list + 1] = t end
  table.sort(list, function(a, b) return a.eff > b.eff end)
  for _, t in ipairs(list) do
    if t.value > 0 and not t.skipped and not t.hidden then
      local n = t.count or 1
      self.planOrder[#self.planOrder + 1] = { task = t, times = n }
      t.planned = n; tot = tot + n * t.mins; g = g + n * t.value
    end
  end
  return tot, g, budget - tot
end
GS.SORTS = {}
function GS:Sort(tasks, mode) table.sort(tasks, function(a, b) return a.eff > b.eff end) end
function GS:AvailableRoles() return { "TANK", "DAMAGER" } end
function GS:TaskDone(id) done[id] = true end
function GS:TaskSkip(id) skipped[id] = true end
function GS:TaskUnskip(id) skipped[id] = nil end
function GS:IsSkipped(id) return skipped[id] end
function GS:TaskTab(t)
  local id = t.id or ""
  if t.cat == "vault" and id:match("^vault_") then return "vault" end
  if id == "spend_crests" or id:match("^trade_") or id:match("^tier_") or id:match("^wq_") or id == "vault_loot" then return "gear" end
  return "week"
end
function GS:VaultGrid(tasks)
  local tip
  for _, t in ipairs(tasks) do if t.group == "vault_dungeon" and not t.skipped then tip = t end end
  return {
    { key = "raid", name = "Raid", progress = 0, max = 6, unit = "bosses", slots = { { need = 2 }, { need = 4 }, { need = 6 } } },
    { key = "dungeon", name = "Dungeons", progress = 1, max = 8, unit = "runs", tip = tip,
      slots = { { unlocked = true, ilvl = 292, need = 0 }, { need = 3 }, { need = 7 } } },
    { key = "world", name = "World", progress = 3, max = 8, unit = "activities", slots = { { unlocked = true, ilvl = 292, need = 0 }, { need = 1 }, { need = 5 } } },
  }
end
function GS:WhyText(t) return { "+1.25 avg ilvl in 40 min.", "Because reasons." } end

local lastMenu
MenuUtil = { CreateContextMenu = function(owner, gen)
  local root = { items = {}, order = {} }
  function root:CreateTitle(t) self.title = t end
  function root:CreateButton(l, fn) self.items[l] = fn; self.order[#self.order + 1] = l end
  gen(owner, root); lastMenu = root
end }
local function load(f) local fn = assert(loadfile("../GearScout/" .. f)); fn("GearScout", ns) end
load("HelpData.lua"); load("Style.lua"); load("UI.lua"); load("Help.lua"); load("Minimap.lua"); load("PlanTracker.lua")

local function runTimers() local t = timers; timers = {}; for _, fn in ipairs(t) do fn() end end
local npass = 0
local function ok(c, m) if not c then error("FAIL: " .. m, 2) end npass = npass + 1; rawprint("ok  " .. m .. "\n") end
local function click(o, btn) o._scripts.OnClick(o, btn or "LeftButton") end
local function hover(o) if o._scripts.OnEnter then o._scripts.OnEnter(o) end for _, h in ipairs(o._hooks.OnEnter or {}) do h(o) end end
local function unhover(o) if o._scripts.OnLeave then o._scripts.OnLeave(o) end for _, h in ipairs(o._hooks.OnLeave or {}) do h(o) end end

ok(ns.Style and ns.Style.C.gold[1] > 0.99, "Style loaded with palette")
ok(ns.Style.F.b16 and ns.Style.F.r11, "font objects exist")
ok(ns.Style.glyph.arrow ~= nil, "glyphs defined")

for _, f in ipairs(frames) do
  if f._scripts.OnEvent then
    f._scripts.OnEvent(f, "ADDON_LOADED", "GearScout")
    f._scripts.OnEvent(f, "PLAYER_LOGIN")
  end
end
ok(GS.db.minimap and GS.db.minimap.angle == 220, "minimap defaults")
ok(GS.db.uiTab == "plan", "uiTab default plan")
ok(ns.Minimap.button and ns.Minimap.button._shown, "minimap button created and shown")
ns.Minimap.button._scripts.OnDragStart(ns.Minimap.button)
ns.Minimap.button._scripts.OnUpdate(ns.Minimap.button)
ok(math.abs(GS.db.minimap.angle) < 1e-6, "drag updates angle")
GS.db.minimap.hide = true; ns.Minimap:Update()
ok(not ns.Minimap.button._shown, "hide works")

-- main window ---------------------------------------------------------
GearScout_OnAddonCompartmentClick("GearScout", "LeftButton")
local UI = ns.UI
ok(UI.frame and UI.frame._shown, "compartment left toggles planner")
ok(UISpecialFrames[1] == "GearScoutFrame", "ESC closes (UISpecialFrames)")
ok(UI.frame.sub._text:find("Skum") and UI.frame.sub._text:find("250.0 ilvl") and UI.frame.sub._text:find("3d 14h to reset"), "header subtitle: " .. UI.frame.sub._text)
ok(UI.now._shown and UI.now.title._text == "Vault Dungeons: 1x Mythic+ 6", "DO THIS NOW card shows best task")
ok(UI.now.meta._text:find("your avg"), "card minutes note (your avg): " .. UI.now.meta._text)
local nchips = 0
for _, c in ipairs(UI.now.chips) do if c._shown then nchips = nchips + 1 end end
ok(nchips == 4, "chips: gain, vault, crests, learned (" .. nchips .. ")")
ok(not UI.now.whyBox._shown, "why box closed")
click(UI.now.why)
ok(UI.now.whyBox._shown and UI.now.whyText._text:find("Because reasons"), "why this toggles reasons")
click(UI.now.why)
ok(not UI.now.whyBox._shown, "why this toggles off")
local nrows = #GS.planOrder - 1
ok(UI.pools.row.n == nrows, "THEN rows = plan - 1 (" .. UI.pools.row.n .. "/" .. nrows .. ")")
ok(UI.frame.footer._text:find("Plan: "), "plan footer: " .. UI.frame.footer._text)
ok(UI.seeAll._shown, "See everything visible on Plan")

-- time slider
local sl = UI.slider
sl:SetValue(7); sl._scripts.OnValueChanged(sl, 7, true)
ok(GS.db.budget == 105 and UI.sliderValue._text == "1h 45m", "slider 7 = 1h 45m: " .. tostring(UI.sliderValue._text))
sl:SetValue(13); sl._scripts.OnValueChanged(sl, 13, true)
ok(GS.db.budget >= 100000 and UI.sliderValue._text == "Week (no limit)", "slider max = week")
sl._scripts.OnMouseWheel(sl, -1)
ok(GS.db.budget == 180, "wheel down from week = 3 hours")
GS.db.budget = 45; UI:Refresh()
ok(math.floor(sl:GetValue() + 0.5) == 3, "budget 45 -> slider 3")

-- skip / undo on the card
local first = UI.now.task.id
ok(not UI.now.undo._shown, "no undo before skip")
click(UI.now.skip)
ok(skipped[first] and UI.now.task.id ~= first, "skip advances card")
ok(UI.now.undo._shown, "undo shown after skip")
click(UI.now.undo)
ok(not skipped[first] and UI.now.task.id == first, "undo restores")
click(UI.now.skip)
now = now + 61; runTimers()
ok(not UI.now.undo._shown, "undo expires after 60s")
skipped = {}; UI:Refresh()

-- everything view
click(UI.seeAll)
ok(UI.view == "all" and UI.allBar._shown and not UI.planBar._shown and not UI.seeAll._shown, "See everything switches view")
local fullRows = UI.pools.row.n
ok(fullRows == 8, "everything view lists all visible tasks (" .. fullRows .. ")")
click(UI.sortButtons[2]); ok(GS.db.sort == "time" and UI.sortButtons[2].selected, "sort button sets mode")
local r1 = UI.pools.row.items[1]
local r1id = r1.task.id
r1._scripts.OnClick(r1, "RightButton")
ok(lastMenu and lastMenu.items["Skip for now"] and lastMenu.items["Never suggest this"] and lastMenu.items["More info"], "right-click opens task menu")
lastMenu.items["Skip for now"]()
ok(skipped[r1id], "menu skips row")
local sk
for i = 1, UI.pools.row.n do local r = UI.pools.row.items[i]; if r.task.skipped then sk = r end end
ok(sk and sk.title._text:find("%(skipped"), "skipped suffix")
hover(sk); unhover(sk)
sk._scripts.OnClick(sk, "RightButton")
ok(lastMenu.items["Restore"], "menu offers restore")
lastMenu.items["Restore"]()
ok(not skipped[sk.task.id], "menu restores row")
sk._scripts.OnClick(sk, "LeftButton")
ok(_G.GearScoutTaskInfo or UI.taskInfo, "left-click opens details")
skipped = {}
GS.db.showHidden = true; UI:Refresh()
local hid
for i = 1, UI.pools.row.n do local r = UI.pools.row.items[i]; if r.task.hidden then hid = r end end
ok(hid and hid.detail._text == "needs ilvl 280", "hidden row shows reason")
local last = UI.pools.row.items[UI.pools.row.n]
ok(last.task.hidden, "hidden tasks last")
GS.db.showHidden = false
UI:SetView("plan")
ok(UI.view == "plan" and UI.planBar._shown, "back to plan view")

-- Great Vault tab
UI:SetTab("vault")
ok(GS.db.uiTab == "vault" and UI.tabButtons[2].selected and not UI.tabButtons[1].selected, "vault tab selected + remembered")
ok(UI.pools.group.n == 3, "three vault rows")
local g2 = UI.pools.group.items[2]
ok(g2.name._text == "Dungeons" and g2.prog._text == "1 / 8 runs", "vault row header: " .. g2.prog._text)
ok(g2.cells[1].note._text == "unlocked" and g2.cells[1].ilvl._text == "292", "unlocked cell")
ok(g2.cells[2].note._text == "3 more" and g2.cells[2].ilvl._text == "\226\128\148", "locked cell")
ok(g2.tip.text._text:find("Best next: Vault Dungeons") and g2.tip.text._text:find("~40 min") and g2.tip.text._text:find("%+1.25"), "tip text: " .. g2.tip.text._text)
ok(not UI.pools.group.items[1].tip.taskId, "row without tip not clickable")
click(g2.tip)
ok(GS.db.pinned == "vault_dungeon_m6" and g2.tip.selected, "tip click pins + highlights")
click(g2.tip)
ok(GS.db.pinned == nil and not g2.tip.selected, "tip click again unpins")
ok(UI.frame.footer._text:find("Click a tip"), "vault footer")

-- Gear tab
UI:SetTab("gear")
ok(UI.pools.row.n == 4, "gear rows: crests, trade, tier, wq (" .. UI.pools.row.n .. ")")
local heads = {}
for i = 1, UI.pools.text.n do heads[#heads + 1] = UI.pools.text.items[i]._text end
ok(table.concat(heads, "|") == "Upgrade with crests|Trade crests|Tier set|World quest upgrades", "gear sections: " .. table.concat(heads, "|"))
local card = UI.pools.row.items[1]
ok(card.steps._shown and card.steps._text:find("%.%.%.and 2 more"), "crest steps listed (capped)")
gearOn = false; UI:Refresh()
ok(UI.pools.row.n == 0 and UI.pools.text.items[1]._text:find("Nothing to do"), "gear empty state")
gearOn = true

-- This week tab
UI:SetTab("week")
ok(UI.pools.row.n == 3, "week rows: delve, prey, c (" .. UI.pools.row.n .. ")")
local prey
for i = 1, UI.pools.row.n do local r = UI.pools.row.items[i]; if r.task.id == "prey_normal" then prey = r end end
ok(prey and prey.time._text:find("\195\151" .. "2"), "count shown as x2")
GS.db.showHidden = true; UI:Refresh()
ok(UI.pools.row.n == 4 and UI.pools.row.items[4].task.hidden, "hidden task last when enabled")
GS.db.showHidden = false

-- Plan empty state
UI:SetTab("plan")
for _, t in ipairs(allTasks()) do skipped[t.id] = true end
UI:Refresh()
ok(not UI.now._shown and UI.pools.text.items[1]._text:find("Nothing to plan"), "empty plan state")
skipped = {}; UI:Refresh()

-- settings popover
click(UI.gearBtn)
ok(UI.settings._shown and UI.catcher._shown, "settings opens")
ok(UI.minimapCheck:GetChecked() == false, "minimap check reflects hidden")
click(UI.minimapCheck); ok(GS.db.minimap.hide == false and ns.Minimap.button._shown, "minimap check shows button")
click(UI.soloCheck); ok(GS.db.soloOnly == true, "solo check")
click(UI.soloCheck)
click(UI.hiddenCheck); ok(GS.db.showHidden, "show hidden check"); click(UI.hiddenCheck)
ok(not GS.db.showHidden, "show hidden off")
UI.roleButton._scripts.OnClick(UI.roleButton)
ok(GS.db.dungeonRole == "TANK" and UI.roleButton.text._text == "Dungeon role: Tank", "role cycles to Tank: " .. UI.roleButton.text._text)
UI.roleButton._scripts.OnClick(UI.roleButton); UI.roleButton._scripts.OnClick(UI.roleButton)
ok(GS.db.dungeonRole == "auto", "role cycles back to auto")
ok(UI.logCheck and UI.logCheck.SetChecked, "logCheck kept")
ok(UI.tipsCheck:GetChecked() == true, "tips on by default")
click(UI.tipsCheck); ok(GS.db.showTips == false, "tips toggle off"); click(UI.tipsCheck)
ok(UI.neverButton, "never-list button exists")
UI.catcher._scripts.OnClick(UI.catcher)
ok(not UI.settings._shown and not UI.catcher._shown, "click outside closes settings")

-- objective tracker ----------------------------------------------------
GearScout_OnAddonCompartmentClick("GearScout", "RightButton")
local T = ns.PlanTracker
ok(T.frame and T.frame._shown and GS.db.tracker.shown, "right click opens tracker")
ok(T.current.task.id == "vault_dungeon_m6", "tracker current: " .. T.current.task.id)
local b1 = T.frame.blocks[1]
ok(b1._shown and b1.current and b1.title._text:find("Vault Dungeons") and b1.title._text:find("40 min"), "current block title: " .. b1.title._text)
ok(b1.lines[1]._shown and b1.lines[1]._text:find("^%- slot 1"), "current block detail line")
ok(b1.way and not b1.way._shown, "no pin without a location")
GS.WayFor = function(_, x) return x and { map = 1, x = 0.1, y = 0.2, title = "Spot" } end
local wayTo; GS.SetWaypoint = function(_, x) wayTo = x.id end
T:Refresh(true); ok(b1.way._shown, "pin shown for a task with a location")
click(b1.way); ok(wayTo == T.current.task.id, "pin sets a waypoint to the current task")
ok(not T.frame.blocks[2].way, "only the current task has a pin")
do local b = GS.db.budget; GS.db.budget = 100000; T:Refresh(true); ok(T.frame.meta._text:find("^This week"), "all-week budget label"); GS.db.budget = b; T:Refresh(true) end
ok(T.frame.meta._text:find("45 min") and T.frame.meta._text:find("%+"), "header meta: " .. T.frame.meta._text)
local shownNext = 0
for i = 2, #T.frame.blocks do if T.frame.blocks[i]._shown then shownNext = shownNext + 1 end end
ok(shownNext >= 2 and shownNext <= 4, "next tasks shown: " .. shownNext)
ok(T.frame.nextToggle._shown and T.frame.nextToggle.text._text:find("Next"), "Next toggle shown")
ok(T.frame.vaultToggle._shown and not T.frame.vault[3].bar._shown, "vault collapsed by default")
click(T.frame.vaultToggle)
ok(GS.db.tracker.showVault and T.frame.vault[3].bar._shown and T.frame.vault[3].label._text == "3/8", "vault expands")
ok(T.frame.vault[2].bar.value == 1 / 8, "vault bar value")
click(T.frame.nextToggle)
local nx = 0
for i = 2, #T.frame.blocks do if T.frame.blocks[i]._shown then nx = nx + 1 end end
ok(GS.db.tracker.showNext == false and nx == 0 and T.frame.nextToggle.text._text:find("%(%d"), "Next collapses with count")
click(T.frame.nextToggle)
-- header no longer opens planner; Planner button does
UI.frame:Hide(); GS.db.uiTab = "week"
T.frame.hdr._scripts.OnClick(T.frame.hdr, "LeftButton")
ok(not UI.frame._shown, "header click does nothing")
click(T.frame.plannerBtn)
ok(UI.frame._shown and GS.db.uiTab == "plan", "Planner button opens planner on Plan tab")
-- left-click a task opens details
click(b1)
ok(_G.GearScoutTaskInfo and _G.GearScoutTaskInfo._shown, "left click opens task details")
-- right-click any task opens the shared menu
lastMenu = nil
click(T.frame.blocks[2], "RightButton")
ok(lastMenu and lastMenu.items["Do this now"] and lastMenu.title == T.frame.blocks[2].task.title, "right-click next task opens menu")
lastMenu = nil
click(b1, "RightButton")
lastMenu.items["Skip for now"]()
ok(skipped.vault_dungeon_m6 and T.current.task.id ~= "vault_dungeon_m6", "menu skips current")
ok(T.frame.undo._shown and T.frame.undo.text._text:find("Undo skip"), "undo text button shown")
local uy = T.frame.undo._pt[5]
local by = T.frame.blocks[1]._pt[5]
ok(uy and by and uy > by, "undo sits above the new current task")
click(T.frame.undo)
ok(not skipped.vault_dungeon_m6 and not T.frame.undo._shown, "undo restores")
T:Skip()
now = now + 61; runTimers(); T:Refresh(true)
ok(not T.frame.undo._shown, "undo expires after 60s")
skipped = {}; T:Refresh(true)
-- sync with main window
UI:Refresh()
ok(UI.now.task.id == T.current.task.id, "planner and tracker agree on current task")
-- resize / reflow
T.frame:SetSize(270, 140); T:SaveSize(); T:Refresh(true)
ok(GS.db.tracker.w == 270 and GS.db.tracker.h == 140, "size saved")
local small = 0
for i = 2, #T.frame.blocks do if T.frame.blocks[i]._shown then small = small + 1 end end
ok(not T.frame.vault[1].bar._shown and small < shownNext, "small frame drops vault + some next tasks (" .. small .. ")")
ok(T.frame.hint._pt[5] == T.frame.hint._pt[4], "hint at the bottom edge when the text fits")
do -- long wrapped steps in a small window: the hint goes under them
  local old = Obj.GetStringHeight
  Obj.GetStringHeight = function() return 60 end
  T:Refresh(true)
  local b = T.frame.blocks[1]
  local hintTop = T.frame._h - T.frame.hint._pt[5] - 14
  ok(hintTop >= -b._pt[5] + b._h, "hint is below the steps (" .. hintTop .. ")")
  Obj.GetStringHeight = old
end
T.frame:SetSize(270, 600); T:Refresh(true)
local big = 0
for i = 2, #T.frame.blocks do if T.frame.blocks[i]._shown then big = big + 1 end end
ok(big > small and T.frame.vault[1].bar._shown, "tall frame shows more (" .. big .. ")")
T.frame.grip._scripts.OnMouseDown(); T.frame.grip._scripts.OnMouseUp()
-- lock / grip
ok(T.frame.grip._shown, "grip visible when unlocked")
T.frame.hdr._scripts.OnClick(T.frame.hdr, "RightButton")
ok(GS.db.tracker.locked and not T.frame.grip._shown, "right-click header locks, hides grip")
T.frame.hdr._scripts.OnDragStart()
T.frame.hdr._scripts.OnClick(T.frame.hdr, "RightButton")
ok(not GS.db.tracker.locked and T.frame.grip._shown, "unlock again")
T.frame.hdr._scripts.OnDragStart(); T.frame.hdr._scripts.OnDragStop()
ok(GS.db.tracker.point and GS.db.tracker.point[1] == "TOPLEFT", "position saved after drag")
-- hover panel
T.frame.hover = true; T:ApplyHover(); T.frame.hover = false; T:ApplyHover()
T.frame._scripts.OnUpdate(T.frame, 0.2)
-- ctrl wheel
T.frame._scripts.OnMouseWheel(T.frame, 1)
ok(math.abs(GS.db.tracker.scale - 1.1) < 1e-9, "ctrl wheel scales")
for _ = 1, 30 do T.frame._scripts.OnMouseWheel(T.frame, 1) end
ok(GS.db.tracker.scale == 2.0, "scale capped at 2.0")
for _ = 1, 40 do T.frame._scripts.OnMouseWheel(T.frame, -1) end
ok(GS.db.tracker.scale == 0.6, "scale floor 0.6")
ctrl = false; T.frame._scripts.OnMouseWheel(T.frame, 1); ctrl = true
ok(GS.db.tracker.scale == 0.6, "wheel without ctrl ignored")
-- throttle
now = 100; T:Refresh(); T:Refresh(); runTimers()
ok(T.pending == false or T.pending == nil, "throttled refresh ok")
T:Reset(); ok(GS.db.tracker.scale == 1 and GS.db.tracker.point == nil, "reset")
-- empty state
for _, t in ipairs(allTasks()) do skipped[t.id] = true end
T:Refresh(true)
ok(T.current == nil and T.frame.empty._shown, "tracker empty state")
skipped = {}
-- shift+right-click hides
shift = true; T.frame.hdr._scripts.OnClick(T.frame.hdr, "RightButton"); shift = false
ok(not T.frame._shown and not GS.db.tracker.shown, "shift+right-click hides tracker")

-- fonts fall back when files fail
do
  local calls = 0
  local oldSetFont = Obj.SetFont
  Obj.SetFont = function(self, path) calls = calls + 1; if path:find("Media") then return false end return true end
  local fo = ns.Style:Font(15, "bold")
  ok(ns.Style.fontFailed and fo, "font fallback survives failed SetFont")
  Obj.SetFont = oldSetFont
end

-- slash commands -------------------------------------------------------
SlashCmdList.GEARSCOUT("tracker"); ok(GS.db.tracker.shown, "slash tracker toggles on")
SlashCmdList.GEARSCOUT("tracker"); ok(not GS.db.tracker.shown, "slash tracker toggles off")
SlashCmdList.GEARSCOUT("minimap"); ok(GS.db.minimap.hide == true, "slash minimap toggles")
SlashCmdList.GEARSCOUT("trackerreset"); SlashCmdList.GEARSCOUT("help")
SlashCmdList.GEARSCOUT("time 90"); ok(GS.db.budget == 90, "slash time")
SlashCmdList.GEARSCOUT("solo"); ok(GS.db.soloOnly, "slash solo"); SlashCmdList.GEARSCOUT("solo")
SlashCmdList.GEARSCOUT("key 12"); ok(GS.db.maxKey == 12, "slash key")
SlashCmdList.GEARSCOUT("raid heroic"); ok(GS.db.raidMax == "heroic", "slash raid")
SlashCmdList.GEARSCOUT("slack 5"); ok(GS.db.ilvlSlack == 5, "slash slack")
UI.frame:Hide(); SlashCmdList.GEARSCOUT(""); ok(UI.frame._shown, "bare /gsc toggles window")
UI:SetTab("week"); UI.frame:Hide(); UI.frame:Show(); ok(GS.db.uiTab == "week" and UI.pools.row.n > 0, "last tab remembered on reopen")
print = nil
rawprint("all passed (" .. npass .. ")\n")
