-- GearScout main window: tabbed planner (Plan / Great Vault / Gear & crests / This week).
local ADDON, ns = ...
local GS, D, S = ns.GS, ns.Data, ns.Style
local C, F = S.C, S.F
local fmt, floor, max, min = string.format, math.floor, math.max, math.min

local UI = {}
ns.UI = UI

local W, H = 560, 700
local CW = 522          -- content width inside the scroll area
local ROW_H, ROW_GAP = 52, 6
local UNDO_SECS = 60

local TABS = {
  { key = "plan",  label = "Plan" },
  { key = "vault", label = "Great Vault" },
  { key = "gear",  label = "Gear & crests" },
  { key = "week",  label = "This week" },
}
local TAB_OK = { plan = true, vault = true, gear = true, week = true }

-- Time slider positions: 1..12 = 15..180 minutes, 13 = Week (no limit).
local SLIDER_STEPS, WEEK_MINS = 13, 100000
local function SliderToMins(v) return (v >= SLIDER_STEPS) and WEEK_MINS or v * 15 end
local function MinsToSlider(m)
  m = m or 60
  if m > 180 then return SLIDER_STEPS end
  return math.max(1, math.min(12, math.floor(m / 15 + 0.5)))
end
local function SliderText(v)
  if v >= SLIDER_STEPS then return "Week (no limit)" end
  local m = v * 15
  if m < 60 then return m .. " min" end
  if m % 60 == 0 then return (m / 60) .. (m == 60 and " hour" or " hours") end
  return string.format("%dh %02dm", math.floor(m / 60), m % 60)
end

local SORT_BUTTONS = {
  { key = "recommended", label = "Recommended" },
  { key = "time",        label = "Shortest" },
  { key = "upgrade",     label = "Biggest" },
  { key = "efficiency",  label = "Per hour" },
}

local COLS = { eff = -12, gain = -68, time = -126 } -- right edges in "everything" rows
local GREY = S.Hex("77746d")
local F18 = S:Font(18, "bold")

local ROLE_LABEL = GS.ROLE_LABEL or { TANK = "Tank", HEALER = "Healer", DAMAGER = "DPS" }

---------------------------------------------------------------------------
-- Defaults and small helpers
---------------------------------------------------------------------------
function UI:EnsureDefaults()
  local db = GS.db
  if not db then return end
  if type(db.minimap) ~= "table" then db.minimap = { hide = false, angle = 220 } end
  if db.minimap.hide == nil then db.minimap.hide = false end
  if db.minimap.angle == nil then db.minimap.angle = 220 end
  if db.showHidden == nil then db.showHidden = false end
  if db.dungeonRole == nil then db.dungeonRole = "auto" end
  if not TAB_OK[db.uiTab or ""] then db.uiTab = "plan" end
  if db.simProfile ~= "st" and db.simProfile ~= "aoe" then db.simProfile = "auto" end
  if db.simIncludeCheck == nil then db.simIncludeCheck = false end
end

function UI:RoleOptions()
  local opts = { "auto" }
  if GS.AvailableRoles then
    local ok, roles = pcall(GS.AvailableRoles, GS)
    if ok and type(roles) == "table" then
      for _, r in ipairs(roles) do opts[#opts + 1] = r end
    end
  end
  return opts
end

local function RoleText(role)
  if role == "auto" or not ROLE_LABEL[role] then return "Auto (current spec)" end
  return ROLE_LABEL[role]
end

local function MinsText(m)
  m = floor((m or 0) + 0.5)
  if m >= 60 then return fmt("%dh %02dm", floor(m / 60), m % 60) end
  return m .. " min"
end

local function ResetText()
  if not (C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset) then return nil end
  local ok, secs = pcall(C_DateAndTime.GetSecondsUntilWeeklyReset)
  if not ok or type(secs) ~= "number" then return nil end
  local d, h, m = floor(secs / 86400), floor(secs % 86400 / 3600), floor(secs % 3600 / 60)
  if d > 0 then return fmt("%dd %dh to reset", d, h) end
  if h > 0 then return fmt("%dh %dm to reset", h, m) end
  return fmt("%dm to reset", m)
end

-- stripe / accent colour: vault purple, gear blue, loot green
local function CatColor(t)
  if t.cat == "vault" then return C.purple end
  if t.cat == "blocked" then return GREY end
  local ok, tab = pcall(GS.TaskTab, GS, t)
  if ok and tab == "gear" then return C.blue2 end
  return C.green
end

local function TabOf(t)
  local ok, tab = pcall(GS.TaskTab, GS, t)
  return ok and tab or "week"
end

local function MaxLines(fs, n)
  if fs.SetMaxLines then pcall(fs.SetMaxLines, fs, n) end
end

local function TextHeight(fs, empty)
  if empty then return 0 end
  local h = fs:GetStringHeight()
  return (type(h) == "number" and h > 0) and h or 14
end

-- hidden tasks last, skipped just before them, everything else in the given order
local function OrderList(list, showHidden)
  local vis, skp, hid = {}, {}, {}
  for _, t in ipairs(list) do
    if t.hidden then
      if showHidden then hid[#hid + 1] = t end
    elseif t.skipped then
      skp[#skp + 1] = t
    else
      vis[#vis + 1] = t
    end
  end
  for _, t in ipairs(skp) do vis[#vis + 1] = t end
  for _, t in ipairs(hid) do vis[#vis + 1] = t end
  return vis
end

---------------------------------------------------------------------------
-- Tooltip (steps / why)
---------------------------------------------------------------------------
local function ShowTaskTip(owner, t, noSteps)
  if not t then return end
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:AddLine(t.title or "?", 1, 1, 1)
  if t.detail then GameTooltip:AddLine(t.detail, 0.8, 0.8, 0.8, true) end
  if t.hidden and t.reason then GameTooltip:AddLine("Hidden: " .. t.reason, 1, 0.6, 0.3, true) end
  if not noSteps and type(t.steps) == "table" and #t.steps > 0 then
    GameTooltip:AddLine("Steps:", 1, 0.82, 0)
    for i, s in ipairs(t.steps) do GameTooltip:AddLine(i .. ". " .. s, 1, 1, 1, true) end
  end
  if t.learned then GameTooltip:AddLine("Item level learned from your loot", 0.5, 1, 0.5, true) end
  if t.timingNote then GameTooltip:AddLine("Time from your own runs", 0.5, 1, 0.5, true) end
  if t.crestPart then
    GameTooltip:AddLine(fmt("Crest share of value: +%.2f avg ilvl", t.crestPart), 0.4, 0.8, 1)
  end
  if t.filler then GameTooltip:AddLine("Good filler if you have extra time.", 0.4, 1, 0.8) end
  if t.vaultPart then
    GameTooltip:AddLine(fmt("Vault share of value: +%.2f avg ilvl", t.vaultPart), 0.64, 0.21, 0.93)
  end
  if t.count and t.count > 1 then
    GameTooltip:AddLine(fmt("Repeatable: up to %d this week", t.count), 0.6, 0.8, 1)
  end
  for _, n in ipairs(t.notes or {}) do GameTooltip:AddLine(n, 1, 0.82, 0, true) end
  if t.approx then GameTooltip:AddLine("Item levels approximate - verify in game.", 1, 0.4, 0.4, true) end
  local help = GS.HelpFor and GS:HelpFor(t)
  if help and help.what and GS.db and GS.db.showTips ~= false then
    GameTooltip:AddLine("What is this? " .. help.what, 0.6, 0.8, 1, true)
  end
  GameTooltip:AddLine("Click: details   Right-click: options", 0.6, 0.6, 0.6)
  GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Skip / undo
---------------------------------------------------------------------------
function UI:UndoAvailable()
  return self.lastSkipId and GS.TaskUnskip and self.lastSkipAt and (GetTime() - self.lastSkipAt) < UNDO_SECS
end

function UI:SkipTask(t, kind)
  if not (t and GS.TaskSkip) then return end
  GS:TaskSkip(t.id, kind, t.title)
  self.lastSkipId, self.lastSkipTitle = t.id, t.title
  local stamp = GetTime()
  self.lastSkipAt = stamp
  C_Timer.After(UNDO_SECS + 0.5, function()
    if UI.lastSkipAt == stamp then UI.lastSkipId = nil; UI:Refresh() end
  end)
  self:Refresh()
end

function UI:Undo()
  local id = self.lastSkipId
  if not id then return end
  self.lastSkipId, self.lastSkipTitle, self.lastSkipAt = nil, nil, nil
  if GS.TaskUnskip then GS:TaskUnskip(id) end
  self:Refresh()
end

function UI:ToggleSkip(t)
  if not t or t.hidden then return end
  if t.skipped then
    if GS.TaskUnskip then GS:TaskUnskip(t.id) end
    self:Refresh()
  else
    self:SkipTask(t)
  end
end

---------------------------------------------------------------------------
-- Pools and layout cursor
---------------------------------------------------------------------------
local function NewPool(create) return { items = {}, n = 0, create = create } end

local function Take(pool, parent)
  pool.n = pool.n + 1
  local it = pool.items[pool.n]
  if not it then
    it = pool.create(parent)
    pool.items[pool.n] = it
  end
  it:Show()
  return it
end

local function HideUnused(pool)
  for i = pool.n + 1, #pool.items do pool.items[i]:Hide() end
end

function UI:Place(obj, h, gap, x)
  obj:ClearAllPoints()
  obj:SetPoint("TOPLEFT", self.child, "TOPLEFT", x or 0, -self.y)
  if h then obj:SetHeight(h) end
  self.y = self.y + (h or 0) + (gap or 0)
end

-- text line from the pool: font key, colour, wrap?
function UI:Text(text, font, color, h, gap, wrap)
  local fs = Take(self.pools.text, self.child)
  fs:SetFontObject(F[font] or font)
  S.Color(fs, color or C.text)
  fs:SetWidth(CW)
  fs:SetWordWrap(wrap and true or false)
  fs:SetJustifyH("LEFT")
  fs:SetText(text)
  if wrap then
    MaxLines(fs, 0)
    h = TextHeight(fs, text == "")
  end
  self:Place(fs, h, gap)
  return fs
end

function UI:Caption(text) return self:Text(text, "s11", C.muted, 14, 8) end
function UI:Heading(text) return self:Text(text, "s14", C.text, 18, 8) end
function UI:Note(text) return self:Text(text, "r13", C.muted, nil, 10, true) end

---------------------------------------------------------------------------
-- Task row (compact rows and full-width cards)
---------------------------------------------------------------------------
local function CreateRow(parent)
  local r = CreateFrame("Button", nil, parent)
  r:SetWidth(CW)
  S.Skin(r, C.row, 8, nil)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r.stripe = r:CreateTexture(nil, "ARTWORK")
  r.stripe:SetWidth(4)
  r.title = S.Label(r, "s14", C.text)
  r.title:SetWordWrap(false)
  r.detail = S.Label(r, "r12", C.muted)
  r.detail:SetWordWrap(false)
  r.gain = S.Label(r, "r13", C.green)
  r.gain:SetJustifyH("RIGHT")
  r.time = S.Label(r, "r12", C.muted)
  r.time:SetJustifyH("RIGHT")
  r.eff = S.Label(r, "r12", C.muted)
  r.eff:SetJustifyH("RIGHT")
  r.steps = S.Label(r, "r12", C.sub)
  r.steps:SetWordWrap(true)

  r:SetScript("OnEnter", function(row)
    row:SetFill(C.rowHover)
    ShowTaskTip(row, row.task, row.mode == "card")
  end)
  r:SetScript("OnLeave", function(row)
    row:SetFill(C.row)
    GameTooltip:Hide()
  end)
  r:SetScript("OnClick", function(row, button)
    GameTooltip:Hide()
    if not row.task then return end
    if button == "RightButton" then UI:TaskMenu(row, row.task) else UI:ShowTaskInfo(row.task) end
  end)
  return r
end

-- mode: "plan" | "week" (two-line rows), "full" (table row), "card" (wrapped, with steps).
-- Returns the row height.
local function FillRow(r, t, mode, times)
  r.task, r.mode = t, mode
  local grey = t.hidden or t.skipped
  local full, card = mode == "full", mode == "card"
  local sc = grey and GREY or CatColor(t)
  r.stripe:SetColorTexture(sc[1], sc[2], sc[3], 1)
  r:SetFill(C.row)
  r:SetBorder((mode == "full" and not grey and t.planned) and C.goldCard or nil)

  -- title
  local prefix = ""
  if full and not t.hidden then
    if t.planned then
      prefix = S.Code(C.gold) .. ((t.planned > 1) and fmt("\226\152\133\195\151%d|r ", t.planned) or "\226\152\133|r ")
    elseif t.filler then
      prefix = "|cff66ffcc\226\151\134|r "
    end
  end
  local skipTxt = t.skipKind == "week" and " (skipped this week)" or " (skipped for now)"
  local title = (t.title or "?") .. (t.skipped and not t.hidden and skipTxt or "")
  r.title:SetText(prefix .. title)
  S.Color(r.title, grey and GREY or C.text)

  -- right-hand columns
  local gainTxt = (not t.hidden and (t.value or 0) > 0) and fmt("+%.2f", t.value) or "\226\128\148"
  local timeTxt = MinsText(t.mins)
  if times and times > 1 then timeTxt = timeTxt .. " \195\151" .. times end
  r.gain:SetText(gainTxt)
  r.time:SetText(timeTxt)
  S.Color(r.gain, (grey or gainTxt == "\226\128\148") and GREY or C.green)
  S.Color(r.time, grey and GREY or C.muted)
  r.gain:ClearAllPoints(); r.time:ClearAllPoints(); r.eff:ClearAllPoints()
  r.title:ClearAllPoints(); r.detail:ClearAllPoints(); r.steps:ClearAllPoints()

  local textW
  if full then
    textW = CW - 26 - 190
    r.gain:SetPoint("RIGHT", r, "RIGHT", COLS.gain, 0); r.gain:SetWidth(54)
    r.time:SetPoint("RIGHT", r, "RIGHT", COLS.time, 0); r.time:SetWidth(54)
    r.eff:SetPoint("RIGHT", r, "RIGHT", COLS.eff, 0); r.eff:SetWidth(54)
    local effTxt = (not t.hidden and (t.value or 0) > 0) and fmt("%.2f", t.eff or 0) or "\226\128\148"
    r.eff:SetText(effTxt)
    S.Color(r.eff, grey and GREY or C.muted)
    r.eff:Show()
  else
    r.eff:Hide()
    if card then
      textW = CW - 26 - 140
      r.time:SetPoint("TOPRIGHT", r, "TOPRIGHT", -12, -13); r.time:SetWidth(64)
      r.gain:SetPoint("TOPRIGHT", r, "TOPRIGHT", -80, -12); r.gain:SetWidth(56)
    else
      textW = CW - 26 - 90
      r.gain:SetPoint("TOPRIGHT", r, "TOPRIGHT", -12, -9); r.gain:SetWidth(76)
      r.time:SetPoint("TOPRIGHT", r, "TOPRIGHT", -12, -29); r.time:SetWidth(76)
    end
  end
  r.title:SetWidth(textW)
  r.detail:SetWidth(textW)

  local detail = t.hidden and (t.reason or t.detail) or t.detail or ""
  r.detail:SetText(detail)
  S.Color(r.detail, grey and GREY or C.muted)

  local h = ROW_H
  if card then
    r.title:SetPoint("TOPLEFT", r, "TOPLEFT", 26, -11)
    r.detail:SetWidth(CW - 26 - 14)
    r.detail:SetWordWrap(true)
    MaxLines(r.detail, 4)
    r.detail:SetPoint("TOPLEFT", r, "TOPLEFT", 26, -34)
    local dh = TextHeight(r.detail, detail == "")
    h = 34 + dh + 12
    local steps = (not t.hidden) and type(t.steps) == "table" and t.steps or nil
    if steps and #steps > 0 then
      local lines = {}
      for i = 1, min(8, #steps) do lines[#lines + 1] = "- " .. steps[i] end
      if #steps > 8 then lines[#lines + 1] = fmt("...and %d more", #steps - 8) end
      r.steps:SetWidth(CW - 26 - 14)
      r.steps:SetText(table.concat(lines, "\n"))
      MaxLines(r.steps, 0)
      r.steps:SetPoint("TOPLEFT", r, "TOPLEFT", 26, -(34 + dh + 8))
      r.steps:Show()
      h = 34 + dh + 8 + TextHeight(r.steps) + 12
    else
      r.steps:Hide()
    end
    if h < ROW_H then h = ROW_H end
  else
    r.detail:SetWordWrap(false)
    MaxLines(r.detail, 1)
    r.steps:Hide()
    if full then
      r.title:SetPoint("TOPLEFT", r, "TOPLEFT", 26, -9)
      r.detail:SetPoint("TOPLEFT", r, "TOPLEFT", 26, -29)
    else
      r.title:SetPoint("TOPLEFT", r, "TOPLEFT", 26, -9)
      r.detail:SetPoint("TOPLEFT", r, "TOPLEFT", 26, -29)
    end
  end
  r:SetHeight(h)
  r.stripe:ClearAllPoints()
  r.stripe:SetPoint("LEFT", r, "LEFT", 12, 0)
  r.stripe:SetHeight(h - 24)
  return h
end

---------------------------------------------------------------------------
-- Great Vault group (header, 3-cell grid, tip)
---------------------------------------------------------------------------
local GROUP_H = 138

local function CreateGroup(parent)
  local g = CreateFrame("Frame", nil, parent)
  g:SetWidth(CW)
  g.name = S.Label(g, "s14", C.text)
  g.name:SetPoint("TOPLEFT", g, "TOPLEFT", 0, 0)
  g.prog = S.Label(g, "r12", C.muted)
  g.prog:SetJustifyH("RIGHT")
  g.prog:SetWidth(240)
  g.prog:SetPoint("TOPRIGHT", g, "TOPRIGHT", 0, -2)
  g.cells = {}
  local cw = floor((CW - 16) / 3)
  for i = 1, 3 do
    local cell = S.Panel(g, C.ghost, 8, C.border)
    cell:SetSize(cw, 68)
    cell:SetPoint("TOPLEFT", g, "TOPLEFT", (i - 1) * (cw + 8), -28)
    cell.ilvl = S.Label(cell, F18, C.gold)
    cell.ilvl:SetPoint("CENTER", cell, "CENTER", 0, 9)
    cell.note = S.Label(cell, "r11", C.muted)
    cell.note:SetPoint("CENTER", cell, "CENTER", 0, -12)
    g.cells[i] = cell
  end
  g.tip = S.Button(g, "", "tip", function(b)
    local id = b.taskId
    if not id then return end
    if GS.db.pinned == id then GS.db.pinned = nil else GS.db.pinned = id end
    UI:Refresh()
  end)
  g.tip:SetSize(CW, 34)
  g.tip:SetPoint("TOPLEFT", g, "TOPLEFT", 0, -104)
  g.tip.text:SetWidth(CW - 24)
  return g
end

local function FillGroup(g, row)
  g.name:SetText(row.name or row.key)
  g.prog:SetText(fmt("%d / %d %s", row.progress or 0, row.max or 0, row.unit or ""))
  for i, cell in ipairs(g.cells) do
    local s = row.slots and row.slots[i]
    if not s then
      cell:Hide()
    else
      cell:Show()
      if s.unlocked then
        cell:SetFill(C.goldCell); cell:SetBorder(C.goldBorder)
        cell.ilvl:SetText(tostring(s.ilvl or "?")); S.Color(cell.ilvl, C.gold)
        cell.note:SetText("unlocked")
      else
        cell:SetFill(C.ghost); cell:SetBorder(C.border)
        cell.ilvl:SetText("\226\128\148"); S.Color(cell.ilvl, C.dim)
        cell.note:SetText(fmt("%d more", s.need or 0))
      end
    end
  end
  local tip = row.tip
  local b = g.tip
  if tip then
    local pinned = GS.db.pinned == tip.id
    b.taskId = tip.id
    b:SetDisabledLook(false)
    b:SetSelected(pinned)
    b:SetText(fmt("Best next: %s (~%d min) \194\183 +%.2f%s", tip.title or "?", floor((tip.mins or 0) + 0.5),
      tip.value or 0, pinned and "  \194\183  added to plan" or ""))
  else
    b.taskId = nil
    b:SetSelected(false)
    if GS.db.soloOnly and row.key ~= "world" then
      b:SetText("Group content is hidden (Solo content only is on).")
    else
      b:SetText("Nothing here would improve your gear right now.")
    end
    b:SetDisabledLook(true)
  end
end

---------------------------------------------------------------------------
-- Window construction
---------------------------------------------------------------------------
function UI:Create()
  if self.frame then return end
  local f = S.Panel(UIParent, C.bg, 8, C.border, "GearScoutFrame")
  f:SetSize(W, H)
  f:SetPoint("CENTER")
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetClampedToScreen(true)
  f:SetFrameStrata("HIGH")
  f:Hide()
  tinsert(UISpecialFrames, "GearScoutFrame")
  self.frame = f

  -- header
  local icon = f:CreateTexture(nil, "ARTWORK")
  icon:SetSize(22, 22)
  icon:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -17)
  icon:SetTexture("Interface\\Icons\\INV_Misc_Spyglass_03")
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  f.title = S.Label(f, "b16", C.text)
  f.title:SetPoint("LEFT", icon, "RIGHT", 10, 0)
  f.title:SetText("GearScout")

  local close = S.Button(f, "\195\151", "ghost", function() f:Hide() end, 8)
  close.autoPad = nil
  close:SetSize(28, 28)
  close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -14)
  self.closeBtn = close

  local gear = S.Button(f, "", "ghost", function() UI:ToggleSettings() end, 8)
  gear.autoPad = nil
  gear:SetSize(28, 28)
  gear:SetPoint("RIGHT", close, "LEFT", -6, 0)
  gear.icon = gear:CreateTexture(nil, "ARTWORK")
  gear.icon:SetSize(16, 16)
  gear.icon:SetPoint("CENTER", gear, "CENTER", 0, 0)
  gear.icon:SetTexture("Interface\\Icons\\Trade_Engineering")
  gear.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  gear:HookScript("OnEnter", function(b)
    GameTooltip:SetOwner(b, "ANCHOR_BOTTOMLEFT")
    GameTooltip:AddLine("Settings", 1, 1, 1)
    GameTooltip:Show()
  end)
  gear:HookScript("OnLeave", GameTooltip_Hide)
  self.gearBtn = gear

  f.sub = S.Label(f, "r12", C.muted)
  f.sub:SetJustifyH("RIGHT")
  local help = S.Button(f, "?", "ghost", function() UI:ToggleGuide() end, 8)
  help.autoPad = nil
  help:SetSize(28, 28)
  help:SetPoint("RIGHT", gear, "LEFT", -6, 0)
  help:HookScript("OnEnter", function(b)
    GameTooltip:SetOwner(b, "ANCHOR_BOTTOMLEFT")
    GameTooltip:AddLine("How GearScout works", 1, 1, 1)
    GameTooltip:Show()
  end)
  help:HookScript("OnLeave", GameTooltip_Hide)
  self.helpBtn = help
  f.sub:SetPoint("RIGHT", help, "LEFT", -12, 0)

  -- tabs
  self.tabButtons = {}
  local x = 14
  for _, tab in ipairs(TABS) do
    local b = S.Button(f, tab.label, "tab", function() UI:SetTab(tab.key) end)
    b:SetPoint("TOPLEFT", f, "TOPLEFT", x, -56)
    b.key = tab.key
    x = x + b:GetWidth() + 4
    self.tabButtons[#self.tabButtons + 1] = b
  end
  local line = S.Divider(f, C.line)
  line:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -90)
  line:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -90)

  self:CreateBars()

  -- scroll area
  local area = S.ScrollArea(f)
  self.area, self.scroll, self.child = area, area.scroll, area.child
  area.child:SetWidth(CW)
  self.y = 0
  self.pools = {
    row = NewPool(CreateRow),
    group = NewPool(CreateGroup),
    text = NewPool(function(parent) return parent:CreateFontString(nil, "OVERLAY") end),
    tip = NewPool(function(parent)
      local b = CreateFrame("Button", nil, parent)
      b:SetScript("OnEnter", function(btn)
        if not btn.tipLines then return end
        GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
        for i, l in ipairs(btn.tipLines) do
          if i == 1 then GameTooltip:AddLine(l, 1, 1, 1) else GameTooltip:AddLine(l, 0.8, 0.8, 0.8, true) end
        end
        GameTooltip:Show()
      end)
      b:SetScript("OnLeave", function() GameTooltip_Hide() end)
      return b
    end),
  }

  self:CreateNowCard()

  self.emptyUndo = S.Button(self.child, "", "primary", function() UI:Undo() end)
  self.emptyUndo:SetSize(CW, 34)
  self.emptyUndo:Hide()

  -- footer
  local fd = S.Divider(f, C.line)
  fd:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 44)
  fd:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 44)
  f.footer = S.Label(f, "r12", C.muted)
  f.footer:SetWordWrap(false)
  f.footer:SetWidth(380)
  f.footer:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 20, 15)
  self.seeAll = S.Button(f, "See everything", "link", function() UI:SetView("all") end)
  self.seeAll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -18, 10)

  self:CreateSettings()
  self:SetBars("plan")

  f:SetScript("OnShow", function() UI:Refresh() end)
  f:SetScript("OnHide", function()
    UI:CloseSettings()
    if UI.customBox then UI.customBox:ClearFocus() end
  end)
end

-- sticky bars under the tabs: time chips (Plan) and Back + sort chips (everything view)
function UI:CreateBars()
  local f = self.frame
  local plan = CreateFrame("Frame", nil, f)
  plan:SetSize(CW, 44)
  plan:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -98)
  self.planBar = plan
  -- Time slider: 15-minute steps up to 3 hours, then "Week (no limit)".
  local lbl = S.Label(plan, "s13", C.text)
  lbl:SetPoint("LEFT", plan, "LEFT", 0, -2)
  lbl:SetText("Time today")
  local val = S.Label(plan, "b14", C.gold)
  val:SetPoint("RIGHT", plan, "RIGHT", 0, -2)
  val:SetWidth(110)
  val:SetJustifyH("RIGHT")
  self.sliderValue = val

  local sl = CreateFrame("Slider", nil, plan)
  sl:SetOrientation("HORIZONTAL")
  sl:SetHeight(24)
  sl:SetPoint("LEFT", plan, "LEFT", 92, -2)
  sl:SetPoint("RIGHT", plan, "RIGHT", -120, -2)
  sl:SetMinMaxValues(1, SLIDER_STEPS)
  sl:SetValueStep(1)
  if sl.SetObeyStepOnDrag then sl:SetObeyStepOnDrag(true) end
  local track = sl:CreateTexture(nil, "BACKGROUND")
  track:SetHeight(6)
  track:SetPoint("LEFT", sl, "LEFT", 0, 0)
  track:SetPoint("RIGHT", sl, "RIGHT", 0, 0)
  track:SetColorTexture(C.border[1], C.border[2], C.border[3], 1)
  local fill = sl:CreateTexture(nil, "ARTWORK")
  fill:SetHeight(6)
  fill:SetPoint("LEFT", sl, "LEFT", 0, 0)
  fill:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 0.6)
  local thumb = sl:CreateTexture(nil, "OVERLAY")
  thumb:SetSize(16, 16)
  thumb:SetTexture("Interface\\AddOns\\GearScout\\Media\\Round8.tga")
  thumb:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
  sl:SetThumbTexture(thumb)
  sl:EnableMouseWheel(true)
  local function paint(v)
    local lo, hi = sl:GetMinMaxValues()
    local w = sl:GetWidth() or 0
    fill:SetWidth(math.max(1, w * (v - lo) / math.max(1, hi - lo)))
    val:SetText(SliderText(v))
  end
  sl:SetScript("OnValueChanged", function(_, v, user)
    v = floor(v + 0.5)
    paint(v)
    if user then
      GS.db.budget = SliderToMins(v)
      UI:RefreshSoon()
    end
  end)
  sl:SetScript("OnMouseWheel", function(_, d)
    local v = floor(sl:GetValue() + 0.5) + (d > 0 and 1 or -1)
    v = math.max(1, math.min(SLIDER_STEPS, v))
    sl:SetValue(v)
    GS.db.budget = SliderToMins(v)
    UI:RefreshSoon()
  end)
  sl:SetScript("OnSizeChanged", function() paint(floor(sl:GetValue() + 0.5)) end)
  self.slider, self.sliderPaint = sl, paint

  local all = CreateFrame("Frame", nil, f)
  all:SetSize(CW, 66)
  all:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -98)
  all:Hide()
  self.allBar = all
  local back = S.Button(all, "Back", "ghost", function() UI:SetView("plan") end)
  back:SetHeight(28)
  back:SetPoint("TOPLEFT", all, "TOPLEFT", 0, -4)
  self.sortButtons = {}
  local sx = back:GetWidth() + 8
  local bw = math.floor((CW - sx - 6 * (#SORT_BUTTONS - 1)) / #SORT_BUTTONS)
  local SORT_TIPS = {
    recommended = "Great Vault goals first, then the best upgrade per hour.",
    time = "Shortest tasks first.",
    upgrade = "Biggest upgrade first, however long it takes.",
    efficiency = "Most upgrade per hour of play first.",
  }
  for _, s in ipairs(SORT_BUTTONS) do
    local b = S.Button(all, s.label, "chip", function()
      GS.db.sort = s.key
      UI:Refresh()
    end)
    b:SetHeight(28)
    b.autoPad = nil
    b:SetWidth(bw)
    b:HookScript("OnEnter", function(btn)
      GameTooltip:SetOwner(btn, "ANCHOR_BOTTOM")
      GameTooltip:AddLine(s.label, 1, 1, 1)
      GameTooltip:AddLine(SORT_TIPS[s.key], 0.8, 0.8, 0.8, true)
      GameTooltip:Show()
    end)
    b:HookScript("OnLeave", GameTooltip_Hide)
    b:SetPoint("TOPLEFT", all, "TOPLEFT", sx, -4)
    sx = sx + b:GetWidth() + 6
    b.key = s.key
    self.sortButtons[#self.sortButtons + 1] = b
  end
  local function Head(text, x)
    local fs = S.Label(all, "r11", C.muted)
    fs:SetJustifyH("RIGHT")
    fs:SetWidth(56)
    fs:SetPoint("TOPRIGHT", all, "TOPRIGHT", x, -42)
    fs:SetText(text)
  end
  Head("per hour", COLS.eff)
  Head("+avg ilvl", COLS.gain)
  Head("time", COLS.time)
  local th = S.Label(all, "r11", C.muted)
  th:SetPoint("TOPLEFT", all, "TOPLEFT", 26, -42)
  th:SetText("Task")
end

function UI:SetBars(view)
  local f = self.frame
  local barH = (view == "plan") and 44 or (view == "all" and 66 or 0)
  self.planBar:SetShown(view == "plan")
  self.allBar:SetShown(view == "all")
  local sf = self.scroll
  sf:ClearAllPoints()
  sf:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -(98 + barH))
  sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -22, 50)
  self.seeAll:SetShown(view == "plan")
end

---------------------------------------------------------------------------
-- "Do this now" card
---------------------------------------------------------------------------
function UI:CreateNowCard()
  local n = S.Panel(self.child, C.panel, 8, C.goldCard)
  n:SetWidth(CW)
  n:Hide()
  n.label = S.Label(n, "s11", C.gold)
  n.label:SetText("DO THIS NOW")
  n.title = S.Label(n, "b20", C.text)
  n.title:SetWordWrap(false)
  n.meta = S.Label(n, "r13", C.muted)
  n.meta:SetJustifyH("RIGHT")
  n.meta:SetWidth(120)
  n.detail = S.Label(n, "r13", C.sub)
  n.detail:SetWordWrap(true)
  n.chips = {}
  for i = 1, 5 do n.chips[i] = S.Chip(n, "", C.sub, C.grayBg) end
  n.steps = S.Label(n, "r12", C.sub)
  n.steps:SetWordWrap(true)
  n.skip = S.Button(n, "Skip", "ghost", function() UI:SkipTask(n.task) end)
  n.skip:SetWidth(80)
  n.why = S.Button(n, "Why this?", "ghost", function()
    UI.whyOpen = not UI.whyOpen
    UI:Refresh()
  end)
  n.why:SetWidth(112)
  n.undo = S.Button(n, "Undo skip", "primary", function() UI:Undo() end)
  n.undo:SetWidth(104)
  n.undo:HookScript("OnEnter", function(b)
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Restore skipped task", 1, 1, 1)
    if UI.lastSkipTitle then GameTooltip:AddLine(UI.lastSkipTitle, 0.8, 0.8, 0.8, true) end
    GameTooltip:Show()
  end)
  n.undo:HookScript("OnLeave", GameTooltip_Hide)
  n.whyBox = S.Panel(n, C.row, 8, nil)
  n.whyText = S.Label(n.whyBox, "r12", C.sub)
  n.whyText:SetWordWrap(true)
  n.whyText:SetPoint("TOPLEFT", n.whyBox, "TOPLEFT", 12, -10)
  self.now = n
end

function UI:LayoutNow(cur)
  local n, t = self.now, cur.task
  local inner = CW - 32
  n.task = t
  n:Show()
  local y = 16
  n.label:ClearAllPoints(); n.label:SetPoint("TOPLEFT", n, "TOPLEFT", 16, -y)
  y = y + 20

  n.title:SetWidth(inner - 110)
  n.title:SetText(t.title or "?")
  n.title:ClearAllPoints(); n.title:SetPoint("TOPLEFT", n, "TOPLEFT", 16, -y)
  local meta = "~" .. MinsText(t.mins)
  if cur.times and cur.times > 1 then meta = meta .. " \195\151" .. cur.times end
  if t.timingNote then meta = meta .. " (" .. t.timingNote .. ")" end
  n.meta:SetText(meta)
  n.meta:ClearAllPoints(); n.meta:SetPoint("TOPRIGHT", n, "TOPRIGHT", -16, -(y + 6))
  y = y + 32

  local detail = t.detail or ""
  n.detail:SetWidth(inner)
  n.detail:SetText(detail)
  MaxLines(n.detail, 4)
  n.detail:ClearAllPoints(); n.detail:SetPoint("TOPLEFT", n, "TOPLEFT", 16, -y)
  n.detail:SetShown(detail ~= "")
  y = y + (detail ~= "" and (TextHeight(n.detail) + 12) or 0)

  -- chips
  local specs = {}
  if (t.value or 0) > 0 then specs[#specs + 1] = { fmt("+%.2f avg ilvl", t.value), C.green, C.greenBg } end
  if (t.vaultPart or 0) > 0 then specs[#specs + 1] = { fmt("Vault +%.2f", t.vaultPart), C.blue, C.blueBg } end
  if (t.crestPart or 0) > 0 then specs[#specs + 1] = { fmt("Crests +%.2f", t.crestPart), C.purple, C.purpleBg } end
  if t.learned then specs[#specs + 1] = { "ilvl from your loot", C.sub, C.grayBg } end
  if t.approx then specs[#specs + 1] = { "estimate", C.sub, C.grayBg } end
  local cx, row = 0, 0
  for i, chip in ipairs(n.chips) do
    local s = specs[i]
    if not s then
      chip:Hide()
    else
      chip:SetText(s[1]); chip:SetColors(s[2], s[3]); chip:Show()
      local w = chip:GetWidth()
      if type(w) ~= "number" then w = 80 end
      if cx > 0 and cx + w > inner then cx = 0; row = row + 1 end
      chip:ClearAllPoints()
      chip:SetPoint("TOPLEFT", n, "TOPLEFT", 16 + cx, -(y + row * 30))
      cx = cx + w + 8
    end
  end
  if #specs > 0 then y = y + (row + 1) * 22 + row * 8 + 12 end

  -- steps (up to 3)
  local steps = type(t.steps) == "table" and t.steps or nil
  if steps and #steps > 0 then
    local lines = {}
    for i = 1, min(4, #steps) do lines[#lines + 1] = "- " .. steps[i] end
    n.steps:SetWidth(inner)
    n.steps:SetText(table.concat(lines, "\n"))
    MaxLines(n.steps, 6)
    n.steps:ClearAllPoints(); n.steps:SetPoint("TOPLEFT", n, "TOPLEFT", 16, -y)
    n.steps:Show()
    y = y + TextHeight(n.steps) + 12
  else
    n.steps:Hide()
  end

  -- buttons
  n.skip:ClearAllPoints(); n.skip:SetPoint("TOPLEFT", n, "TOPLEFT", 16, -y)
  n.why:ClearAllPoints(); n.why:SetPoint("LEFT", n.skip, "RIGHT", 8, 0)
  n.why:SetSelected(self.whyOpen)
  n.undo:ClearAllPoints(); n.undo:SetPoint("LEFT", n.why, "RIGHT", 8, 0)
  n.undo:SetShown(self:UndoAvailable() and true or false)
  y = y + 34

  -- why box
  if self.whyOpen then
    local ok, lines = pcall(GS.WhyText, GS, t)
    if not ok or type(lines) ~= "table" then lines = {} end
    n.whyText:SetWidth(inner - 24)
    n.whyText:SetText(table.concat(lines, "\n"))
    MaxLines(n.whyText, 0)
    local bh = TextHeight(n.whyText) + 20
    n.whyBox:ClearAllPoints()
    n.whyBox:SetPoint("TOPLEFT", n, "TOPLEFT", 16, -(y + 10))
    n.whyBox:SetSize(inner, bh)
    n.whyBox:Show()
    y = y + 10 + bh
  else
    n.whyBox:Hide()
  end
  y = y + 16
  self:Place(n, y, 18)
end

---------------------------------------------------------------------------
-- Views
---------------------------------------------------------------------------
function UI:LayoutPlan(d)
  local cur = d.order[1]
  if cur then
    self:LayoutNow(cur)
  else
    self.now:Hide()
    local first = d.tasks[1]
    if first and first.id == "level" then
      self:Heading(first.title)
      self:Note(first.detail or "")
    else
      self:Heading("Nothing to plan right now")
      self:Note("Nothing in your list fits in this much time, or everything is done or skipped. "
        .. "Try a longer time budget, or open \"See everything\" to browse every task.")
    end
    if self:UndoAvailable() then
      local b = self.emptyUndo
      b:SetText("Undo skip: " .. (self.lastSkipTitle or ""))
      b:Show()
      self:Place(b, 34, 12)
    end
  end
  if #d.order > 1 then
    self:Caption("THEN")
    for i = 2, #d.order do
      local e = d.order[i]
      local row = Take(self.pools.row, self.child)
      local h = FillRow(row, e.task, "plan", e.times)
      self:Place(row, h, ROW_GAP)
    end
  end
end

function UI:LayoutAll(d)
  local list = {}
  for _, t in ipairs(d.tasks) do list[#list + 1] = t end
  GS:Sort(list, GS.db.sort)
  list = OrderList(list, GS.db.showHidden)
  if #list == 0 then self:Note("No tasks to show.") end
  for _, t in ipairs(list) do
    local row = Take(self.pools.row, self.child)
    local h = FillRow(row, t, "full")
    self:Place(row, h, 4)
  end
end

function UI:LayoutVault(d)
  local ok, rows = pcall(GS.VaultGrid, GS, d.tasks)
  if not ok or type(rows) ~= "table" or #rows == 0 then
    self:Note("No Great Vault information yet. Open the Great Vault once, or come back at max level.")
    return
  end
  for _, row in ipairs(rows) do
    local g = Take(self.pools.group, self.child)
    FillGroup(g, row)
    self:Place(g, GROUP_H, 18)
  end
end

local GEAR_SECTIONS = {
  { title = "Upgrade with crests", test = function(id) return id == "spend_crests" end },
  { title = "Trade crests",        test = function(id) return id:match("^trade_") ~= nil end },
  { title = "Tier set",            test = function(id) return id:match("^tier_") ~= nil end },
  { title = "World quest upgrades", test = function(id) return id:match("^wq_") ~= nil end },
  { title = "Great Vault rewards", test = function(id) return id == "vault_loot" end },
}


---------------------------------------------------------------------------
-- Gear sim sections: "Best gear" (top of Gear & crests) and "Safe to vendor" (bottom)
---------------------------------------------------------------------------
local QUALITY_HEX = { [0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00", [3] = "0070dd", [4] = "a335ee", [5] = "ff8000",
  [6] = "e6cc80", [7] = "00ccff", [8] = "00ccff" }
local PROFILE_CYCLE = { "auto", "st", "aoe" }
local PROFILE_NAME = { auto = "Auto", st = "Raid", aoe = "Dungeons" }

local function ItemText(name, quality, maxLen)
  name = tostring(name or "?")
  if #name > (maxLen or 24) then name = name:sub(1, (maxLen or 24) - 1) .. "." end
  return "|cff" .. (QUALITY_HEX[quality or 1] or "ffffff") .. name .. "|r"
end

function UI:SimSpecID()
  local Sim = ns.Sim
  local cur = Sim and Sim.CurrentSpecID and Sim:CurrentSpecID()
  local want = GS.db and GS.db.simSpec
  if want and Sim then
    for _, sp in ipairs(Sim:SpecList()) do
      if sp.id == want then return want, cur end
    end
  end
  return cur, cur
end

function UI:CycleSimSpec()
  local Sim = ns.Sim
  if not Sim or not GS.db then return end
  local list = Sim:SpecList()
  if #list == 0 then return end
  local shown = self:SimSpecID()
  local idx = 0
  for i, sp in ipairs(list) do if sp.id == shown then idx = i end end
  local nxt = list[(idx % #list) + 1]
  GS.db.simSpec = (not nxt.current) and nxt.id or nil
  self:Refresh()
end

function UI:CycleSimProfile()
  if not GS.db then return end
  local cur = 1
  for i, p in ipairs(PROFILE_CYCLE) do if p == GS.db.simProfile then cur = i end end
  GS.db.simProfile = PROFILE_CYCLE[(cur % #PROFILE_CYCLE) + 1]
  if ns.Sim and ns.Sim.Invalidate then ns.Sim:Invalidate() end
  self:Refresh()
end

-- "My builds", hero talent and stat priority controls inside the Best gear box
local BOX_TIP = {
  hero = { "Hero talent", "Picks which community order to use. Automatic follows the hero talent you have active, and remembers the last one you used in raids and in dungeons. Click to choose one yourself." },
  track = { "My builds", "Tick every spec and content you gear for. Item tooltips then show a line for each, and you can switch between them here." },
  main = { "Main build", "The weekly plan, crest advice and gear tasks follow your main build. Without one they follow the spec you're playing." },
  scope = { "Who uses this order", "This character: only this character, for this spec and content.\nAll characters: every character with this spec, unless it has its own order." },
  edit = { "Stat priority", "Type your own order or weights for this spec and content." },
  reset = { "Reset", "Removes this character's order first, then the one for all characters. After that the community order is used." },
}
local function BoxTip(b, key)
  b:HookScript("OnEnter", function(btn)
    GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
    GameTooltip:AddLine(BOX_TIP[key][1], 1, 1, 1)
    GameTooltip:AddLine(BOX_TIP[key][2], 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  b:HookScript("OnLeave", GameTooltip_Hide)
end

function UI:BuildShown()
  local id = self:SimSpecID()
  return id, ns.Sim:Profile(), ns.Sim:PrimKey(id)
end

function UI:ShowBuild(specID, prof)
  if not GS.db then return end
  GS.db.simSpec = (specID ~= ns.Sim:CurrentSpecID()) and specID or nil
  GS.db.simProfile = prof
  ns.Sim:Invalidate()
  self.statDraft = nil
  self:Refresh()
end

function UI:SaveOrder(text)
  local id, prof, prim = self:BuildShown()
  if (text or ""):match("^%s*$") then
    self.statError = nil
    ns.Orders:Reset(id, prof)
  else
    local P, err = ns.Orders:Save(id, prof, text, self.statScope or "char", prim)
    self.statError = not P and err or nil
    if not P then self:Refresh() return end
  end
  self.statDraft = nil
  self:Refresh()
end

function UI:CreateStatBox(b)
  local O = ns.Orders
  local function Btn(key, w, fn, kind)
    local x = S.Button(b, "", kind or "ghost", fn)
    x.autoPad = nil
    x:SetSize(w, 30)
    BoxTip(x, key)
    b[key] = x
    return x
  end
  Btn("hero", 254, function() local id, p = UI:BuildShown(); O:CycleHero(id, p); UI:Refresh() end)
  b.track = S.Checkbox(b, "In My builds", function(c)
    local id, p = UI:BuildShown()
    O:Track(id, p, c:GetChecked())
    UI:Refresh()
  end, 124)
  BoxTip(b.track, "track")
  Btn("main", 128, function() local id, p = UI:BuildShown(); O:SetMain(id, p); UI:Refresh() end)
  b.status = S.Label(b, "r12", C.sub)
  b.status:SetWidth(CW - 120)
  b.status:SetWordWrap(true)
  if b.status.SetJustifyV then b.status:SetJustifyV("TOP") end
  Btn("edit", 108, function()
    GS.db.statEdit = not GS.db.statEdit
    UI.statDraft, UI.statError = nil, nil
    UI:Refresh()
  end)
  b.input = S.EditBox(b, CW, function(_, text) UI:SaveOrder(text) end, function(_, text)
    UI.statDraft, UI.statError = text, nil
    UI:PaintStatHint()
  end)
  b.hint = S.Label(b, "r12", C.muted)
  b.hint:SetWidth(CW)
  b.hint:SetWordWrap(true)
  Btn("scope", 190, function() UI.statScope = (UI.statScope == "shared") and "char" or "shared"; UI:Refresh() end)
  Btn("save", 100, function() b.input:ClearFocus(); UI:SaveOrder(b.input:GetText()) end, "primary")
  b.save:SetText("Save")
  Btn("reset", 100, function()
    local id, p = UI:BuildShown()
    O:Reset(id, p)
    UI.statDraft, UI.statError = nil, nil
    b.input:ClearFocus()
    UI:Refresh()
  end)
  b.reset:SetText("Reset")
  b.chips = {}
end
BOX_TIP.save = { "Save", "Saves this order for the spec and content shown above." }

-- While typing: what GearScout understands, or what it can't read.
function UI:PaintStatHint()
  local b = self.simBox
  if not b or not b.hint then return end
  local _, _, prim = self:BuildShown()
  local text = self.statDraft
  if self.statError then
    b.hint:SetText("|cffff8f6b" .. self.statError .. "|r")
  elseif text and not text:match("^%s*$") then
    local P, err = ns.Orders:Parse(text, prim)
    if P then
      b.hint:SetText("|cff9fe39f" .. P.text .. "|r" .. (#P.notes > 0 and ("\n" .. table.concat(P.notes, ". ") .. ".") or ""))
    else
      b.hint:SetText("|cffff8f6b" .. err .. "|r")
    end
  else
    b.hint:SetText("Order: mastery > haste = crit > vers     Target: mastery 1200 > int > haste = crit > vers = mastery\nExact weights: mastery 0.6, haste 0.52, crit 0.5, vers 0.4")
  end
end

-- Fills and positions the box. Returns its height.
function UI:LayoutStatBox(box)
  local O, Sim, db = ns.Orders, ns.Sim, GS.db
  local specID, prof, prim = self:BuildShown()
  local y = 0
  local function At(w, x, dy) w:ClearAllPoints(); w:SetPoint("TOPLEFT", box, "TOPLEFT", x, -(y + (dy or 0))); w:Show() end

  -- chips for the builds you ticked
  local list = {}
  for _, t in ipairs(O:Tracked()) do if Sim:PrimKey(t.specID) then list[#list + 1] = t end end
  for i, t in ipairs(list) do
    local c = box.chips[i]
    if not c then
      c = S.Button(box, "", "ghost", function(btn) UI:ShowBuild(btn.build.specID, btn.build.prof) end)
      c.autoPad = nil
      c:SetSize(258, 26)
      box.chips[i] = c
    end
    c.build = t
    c:SetText((t.main and "|cffffd76aMain:|r " or "") .. Sim:SpecName(t.specID) .. ", " .. Sim:ProfileLabel(t.prof))
    c:SetSelected(t.specID == specID and t.prof == prof)
    At(c, ((i - 1) % 2) * 264)
    if i % 2 == 0 or i == #list then y = y + 32 end
  end
  for i = #list + 1, #box.chips do box.chips[i]:Hide() end
  if #list > 0 then y = y + 4 end

  At(box.spec, 0); At(box.prof, 262)
  y = y + 38
  local id, how = O:HeroFor(specID, prof)
  local label = O:HeroName(id) or "not seen yet"
  if how == "chosen" then label = label .. " (chosen)"
  elseif id then label = label .. " (auto)" end
  box.hero:SetText("Hero: " .. label)
  At(box.hero, 0)
  box.track:SetChecked(O:IsTracked(specID, prof))
  At(box.track, 266, 3)
  local isMain = O:Main() == O.Key(specID, prof)
  box.main:SetText(isMain and "Main build" or "Make main")
  box.main:SetSelected(isMain)
  At(box.main, 394)
  y = y + 40

  local text, src = O:Status(specID, prof, prim)
  box.status:SetText("|cffe8e4da" .. text .. "|r\n|cff8d8a82" .. src .. "|r")
  At(box.status, 0)
  box.edit:SetText(db.statEdit and "Close" or "Edit stats")
  At(box.edit, CW - 108)
  y = y + max(36, (box.status:GetStringHeight() or 28) + 6)

  local parts = { box.input, box.hint, box.scope, box.save, box.reset }
  if db.statEdit then
    local saved, savedScope = O:Saved(specID, prof)
    local key = O.Key(specID, prof)
    if self.statFor ~= key then self.statFor, self.statDraft, self.statError, self.statScope = key, nil, nil, savedScope or "char" end
    if self.statDraft == nil then box.input:SetText(saved or "") end
    At(box.input, 0)
    y = y + 36
    self:PaintStatHint()
    At(box.hint, 0)
    y = y + 36
    box.scope:SetText(self.statScope == "shared" and "For: all my characters" or "For: this character")
    At(box.scope, 0); At(box.save, 198); At(box.reset, 306)
    y = y + 42
  else
    self.statFor = nil
    for _, w in ipairs(parts) do w:Hide() end
  end
  At(box.check, 0, 3)
  box.equip:ClearAllPoints()
  box.equip:SetPoint("TOPRIGHT", box, "TOPRIGHT", 0, -y)
  y = y + 34
  box:SetHeight(y)
  return y
end

function UI:CreateSimBox()
  local b = CreateFrame("Frame", nil, self.child)
  b:SetSize(CW, 72)
  b.spec = S.Button(b, "", "ghost", function() UI:CycleSimSpec() end)
  b.spec.autoPad = nil
  b.spec:SetSize(254, 30)
  b.spec:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
  b.spec:HookScript("OnEnter", function(btn)
    GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Spec to compare gear for", 1, 1, 1)
    GameTooltip:AddLine("Click to cycle through your class's specs. Other specs are a what-if using the gear you carry.", 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  b.spec:HookScript("OnLeave", GameTooltip_Hide)
  b.prof = S.Button(b, "", "ghost", function() UI:CycleSimProfile() end)
  b.prof.autoPad = nil
  b.prof:SetSize(260, 30)
  b.prof:SetPoint("TOPLEFT", b, "TOPLEFT", 262, 0)
  b.prof:HookScript("OnEnter", function(btn)
    GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Content type", 1, 1, 1)
    GameTooltip:AddLine("Auto picks Raid (single target) when today's plan is mostly raid bosses and Prey hunts, otherwise Dungeons (multi-target).", 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  b.prof:HookScript("OnLeave", GameTooltip_Hide)
  b.check = S.Checkbox(b, "Include special-effect items", function(c)
    GS.db.simIncludeCheck = c:GetChecked() and true or false
    UI:Refresh()
  end, 250)
  b.check:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -40)
  b.equip = S.Button(b, "Equip all", "primary", function() UI:EquipAllSim() end)
  b.equip.autoPad = nil
  b.equip:SetSize(130, 30)
  b.equip:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, -36)
  b.equip:HookScript("OnEnter", function(btn)
    GameTooltip:SetOwner(btn, "ANCHOR_LEFT")
    GameTooltip:AddLine("Equip all", 1, 1, 1)
    GameTooltip:AddLine("Swaps in every item listed below, one every 0.3 seconds. Special-effect items are only equipped if the box is ticked.", 0.8, 0.8, 0.8, true)
    if btn.whyDisabled then GameTooltip:AddLine(btn.whyDisabled, 1, 0.6, 0.3, true) end
    GameTooltip:Show()
  end)
  b.equip:HookScript("OnLeave", GameTooltip_Hide)
  if ns.Orders then self:CreateStatBox(b) end
  b:Hide()
  self.simBox = b
end

function UI:EquipAllSim()
  local Sim = ns.Sim
  if not Sim or not self.simResult then return end
  Sim:EquipAll(self.simResult, { includeCheck = GS.db and GS.db.simIncludeCheck })
  C_Timer.After(1.5, function() UI:Refresh() end)
end

function UI:LayoutBestGear()
  local Sim = ns.Sim
  if not Sim then
    if self.simBox then self.simBox:Hide() end
    return
  end
  if not self.simBox then self:CreateSimBox() end
  local box = self.simBox
  self:Heading("Best gear")
  box:Show()
  self:Place(box, ns.Orders and self:LayoutStatBox(box) or 72, 6)

  local specID, curID = self:SimSpecID()
  local profile = Sim:Profile()
  local db = GS.db or {}
  local specName = Sim:SpecName(specID)
  box.spec:SetText(fmt("Spec: %s%s", specName, specID == curID and " (current)" or ""))
  local pname = PROFILE_NAME[db.simProfile or "auto"] or "Auto"
  if (db.simProfile or "auto") == "auto" then pname = "Auto: " .. Sim:ProfileLabel(profile) end
  box.prof:SetText("Content: " .. pname)
  box.check:SetChecked(db.simIncludeCheck)

  self.simResult = nil
  if not Sim:Ready() then
    box.equip:SetDisabledLook(true)
    box.equip.whyDisabled = "The gear sim needs your spec to load first."
    self:Note("The gear sim isn't ready yet. Try again in a moment.")
    return
  end
  local ok, res = pcall(Sim.BestGear, Sim, specID, profile)
  if not ok or type(res) ~= "table" then res = { swaps = {}, total = 0 } end
  self.simResult = res

  local actionable = 0
  for _, sw in ipairs(res.swaps) do
    if sw.to and not sw.removed and (not sw.check or (db.simIncludeCheck and not sw.blocked)) then actionable = actionable + 1 end
  end
  local why
  if InCombatLockdown and InCombatLockdown() then why = "You can't change gear in combat."
  elseif specID ~= curID then why = "Switch to " .. specName .. " first; this list is a what-if."
  elseif actionable == 0 then why = "Nothing to equip." end
  box.equip.whyDisabled = why
  box.equip:SetDisabledLook(why ~= nil)

  if #res.swaps == 0 then
    self:Note("Nothing you carry beats what you wear for " .. specName .. " (" .. Sim:ProfileLabel(profile) .. ").")
  else
    for _, sw in ipairs(res.swaps) do
      local line
      if sw.removed then
        line = fmt("%s: %s removed (two-hander)", sw.slotName or "?", tostring(sw.fromName or "item"))
        self:Text(line, "r12", C.dim, 16, 2)
      elseif sw.check then
        line = fmt("%s: %s %s > %s %s   " .. (sw.blocked and "check yourself" or "special effect, check yourself") .. "%s", sw.slotName or "?",
          tostring(sw.fromName or "empty"):sub(1, 22), sw.fromIlvl and ("(" .. sw.fromIlvl .. ")") or "",
          tostring(sw.name or "?"):sub(1, 22), "(" .. tostring(sw.toIlvl or "?") .. ")",
          sw.reason and (" (" .. sw.reason .. ")") or "")
        self:Text(line, "r12", C.dim, 16, 2)
      elseif sw.withSlot then
        line = fmt("%s: %s (%s)   with the main hand", sw.slotName or "?", ItemText(sw.name, sw.quality, 22), tostring(sw.toIlvl or "?"))
        self:Text(line, "r12", C.sub, 16, 2)
      else
        local pct = sw.pct or 0
        local col = pct > 0.05 and "|cff9fe39f" or "|cff8d8a82"
        line = fmt("%s: %s (%s) > %s (%s)   %s%s%+.1f%%|r", sw.slotName or "?",
          sw.from and ItemText(sw.fromName, 1, 20) or "empty", tostring(sw.fromIlvl or "-"),
          ItemText(sw.name, sw.quality, 20), tostring(sw.toIlvl or "?"), col, sw.estimate and "~" or "", pct)
        if sw.baseOnly then line = line .. "  |cff8d8a82upgrade even before its effect|r" end
        local hasWhy = sw.why and sw.why ~= ""
        if hasWhy then line = line .. "\n|cff8d8a82" .. sw.why .. "|r" end
        local fs = self:Text(line, "r12", C.sub, hasWhy and 30 or 16, 2, hasWhy)
        if sw.estimate then
          local tip = Take(self.pools.tip, self.child)
          tip:ClearAllPoints()
          tip:SetPoint("TOPLEFT", fs, "TOPLEFT", 0, 0)
          tip:SetSize(CW, hasWhy and 30 or 16)
          tip:SetScript("OnClick", nil)
          if tip.label then tip.label:SetText("") end
          local rs = sw.estimateReasons or {}
          tip.tipLines = { "Estimate: includes special effects",
            #rs > 0 and table.concat(rs, ", ") or "Effect values are averaged from the item text." }
        end
      end
    end
  end
  for _, t in ipairs(res.targets or {}) do
    local met = t.final >= t.at
    self:Text(fmt("%s target: %s now, %s with this gear, of %s%s", ns.Orders.LABEL[t.stat], ns.Orders.Comma(t.now),
      ns.Orders.Comma(t.final), ns.Orders.Comma(t.at), met and " (reached)" or ""), "r12", met and C.green or C.sub, 16, 2)
  end
  local tl = fmt("Total: %+.1f%% damage (estimate, %s)", res.total or 0, Sim:ProfileLabel(profile))
  self:Text(tl, "s13", (res.total or 0) > 0.05 and C.green or C.muted, 18, 4)
  local ps, pp = Sim:PlanBuild()
  if ps ~= specID or pp ~= profile then
    self:Note("The weekly plan and crest advice below follow " .. Sim:SpecName(ps) .. ", " .. Sim:ProfileLabel(pp) .. ".")
  end
  self:Note("An estimate from stat weights, not a full sim. ~ marks values that include estimated special effects (hover for assumptions); effects that can't be read are marked check yourself.")
  self.y = self.y + 6
end

function UI:LayoutVendor()
  local Sim = ns.Sim
  if not Sim or not Sim.VendorList then return end
  local ok, list = pcall(Sim.VendorList, Sim)
  if not ok or type(list) ~= "table" then return end
  self:Heading("Safe to vendor")
  if #list == 0 then
    self:Note("Nothing in your bags is clearly useless for your class.")
  end
  for _, v in ipairs(list) do
    local tag = (v.action == "alt") and "|cff7fb4ffSell / send to alt|r" or "|cffffd76aVendor|r"
    local line = fmt("%s (%s)  %s\n|cff8d8a82%s|r", ItemText(v.name, v.quality, 40), tostring(v.ilvl or "?"), tag, v.reason or "")
    local fs = self:Text(line, "r12", C.sub, 32, 4, true)
    if v.itemID then
      local tip = Take(self.pools.tip, self.child)
      tip:ClearAllPoints()
      tip:SetPoint("TOPLEFT", fs, "TOPLEFT", 0, 0)
      tip:SetSize(CW, 32)
      if tip.label then tip.label:SetText("") end
      tip.tipLines = { "Right-click: never suggest vendoring this" }
      if tip.RegisterForClicks then tip:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
      local id = v.itemID
      tip:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" and Sim.ToggleVendorIgnore then
          Sim:ToggleVendorIgnore(id)
          UI:Refresh()
        end
      end)
    end
  end
  local ignored = Sim.VendorIgnoreCount and Sim:VendorIgnoreCount() or 0
  if ignored > 0 then
    self:Text(fmt("%d item%s ignored (never suggested for vendoring).", ignored, ignored == 1 and "" or "s"), "r12", C.muted, 16, 0)
    local btn = Take(self.pools.tip, self.child)
    btn:ClearAllPoints()
    self:Place(btn, 18, 4)
    btn:SetSize(120, 18)
    if not btn.label then
      btn.label = btn:CreateFontString(nil, "OVERLAY")
      btn.label:SetPoint("LEFT", btn, "LEFT", 0, 0)
    end
    btn.label:SetFontObject(F["r12"] or "GameFontNormal")
    S.Color(btn.label, C.gold or C.text)
    btn.label:SetText("Clear ignored")
    btn.tipLines = { "Clear ignored", "Start suggesting every ignored item for vendoring again." }
    btn:SetScript("OnClick", function()
      Sim:ClearVendorIgnore()
      UI:Refresh()
    end)
  end
  if #list > 0 then self:Note("Double-check before selling: GearScout compares stat weights only. Right-click a row to never suggest an item.") end
end

function UI:LayoutGear(d)
  self:LayoutBestGear()
  local list = {}
  for _, t in ipairs(d.tasks) do
    if TabOf(t) == "gear" then list[#list + 1] = t end
  end
  GS:Sort(list, "efficiency")
  list = OrderList(list, GS.db.showHidden)
  if #list == 0 then
    self:Heading("Nothing to do for gear right now")
    self:Note("No crest upgrades, trades, tier pieces, world quest upgrades or vault rewards are worth doing at the moment.")
    self:LayoutVendor()
    return
  end
  local used = {}
  local function Section(title, items)
    if #items == 0 then return end
    self:Heading(title)
    for _, t in ipairs(items) do
      local row = Take(self.pools.row, self.child)
      local h = FillRow(row, t, "card")
      self:Place(row, h, ROW_GAP)
    end
    self.y = self.y + 12
  end
  for _, sec in ipairs(GEAR_SECTIONS) do
    local items = {}
    for _, t in ipairs(list) do
      if not used[t] and sec.test(t.id or "") then items[#items + 1] = t; used[t] = true end
    end
    Section(sec.title, items)
  end
  local rest = {}
  for _, t in ipairs(list) do if not used[t] then rest[#rest + 1] = t end end
  Section("More", rest)
  self:LayoutVendor()
end

function UI:LayoutWeek(d)
  local k = GS.keys
  if k and k.found then
    self:Text(fmt("Keys: %d (+%d shards, %d shard room)", k.keys or 0, k.shards or 0, k.shardRoom or 0),
      "r12", C.muted, 14, 10)
  end
  local list = {}
  for _, t in ipairs(d.tasks) do
    if TabOf(t) == "week" then list[#list + 1] = t end
  end
  GS:Sort(list, "efficiency")
  list = OrderList(list, GS.db.showHidden)
  if #list == 0 then
    self:Heading("Nothing else this week")
    self:Note("No events, hunts, caches, delves, dungeons or raid bosses would improve your gear right now.")
    return
  end
  for _, t in ipairs(list) do
    local row = Take(self.pools.row, self.child)
    local h = FillRow(row, t, "week", (t.count and t.count > 1) and t.count or nil)
    self:Place(row, h, ROW_GAP)
  end
end

---------------------------------------------------------------------------
-- Tabs / views
---------------------------------------------------------------------------
function UI:SetTab(key)
  if not TAB_OK[key] then key = "plan" end
  GS.db.uiTab = key
  self.view = "plan"
  self:CloseSettings()
  if self.area then self.area:ScrollToTop() end
  self:Refresh()
end

function UI:SetView(v)
  self.view = (v == "all") and "all" or "plan"
  if self.area then self.area:ScrollToTop() end
  self:Refresh()
end

-- Open the window on a tab (used by the objective tracker).
function UI:Open(tab)
  if not GS.db then return end
  if not self.frame then self:Create() end
  self:EnsureDefaults()
  if tab and TAB_OK[tab] then GS.db.uiTab = tab end
  self.view = "plan"
  if self.area then self.area:ScrollToTop() end
  if self.frame:IsShown() then self:Refresh() else self.frame:Show() end
end

---------------------------------------------------------------------------
-- Settings popover
---------------------------------------------------------------------------
function UI:CreateSettings()
  local f = self.frame
  local pop = S.Panel(f, C.panel, 8, C.border)
  pop:SetSize(294, 376)
  pop:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -48)
  pop:SetFrameStrata("DIALOG")
  pop:SetFrameLevel(120)
  pop:EnableMouse(true)
  pop:Hide()
  local catcher = CreateFrame("Button", nil, f)
  catcher:SetAllPoints(f)
  catcher:SetFrameStrata("DIALOG")
  catcher:SetFrameLevel(100)
  catcher:SetScript("OnClick", function() UI:CloseSettings() end)
  catcher:Hide()
  pop:SetScript("OnShow", function() catcher:Show() end)
  pop:SetScript("OnHide", function() catcher:Hide() end)
  self.settings, self.catcher = pop, catcher

  local title = S.Label(pop, "s14", C.text)
  title:SetPoint("TOPLEFT", pop, "TOPLEFT", 18, -16)
  title:SetText("Settings")

  local function Check(text, y, onClick)
    local c = S.Checkbox(pop, text, onClick, 258)
    c:SetPoint("TOPLEFT", pop, "TOPLEFT", 18, -y)
    return c
  end
  self.minimapCheck = Check("Minimap button", 46, function(c)
    UI:EnsureDefaults()
    GS.db.minimap.hide = not c:GetChecked()
    if ns.Minimap and ns.Minimap.Update then ns.Minimap:Update() end
  end)
  self.soloCheck = Check("Solo content only", 74, function(c)
    GS.db.soloOnly = c:GetChecked() and true or false
    UI:Refresh()
  end)
  self.hiddenCheck = Check("Show hidden tasks", 102, function(c)
    GS.db.showHidden = c:GetChecked() and true or false
    UI:Refresh()
  end)
  self.tipsCheck = Check("Show tips for new players", 130, function(c)
    GS.db.showTips = c:GetChecked() and true or false
    UI:Refresh()
  end)
  self.logCheck = Check("Testing log", 158, function(c)
    if ns.Tracker and ns.Tracker.SetLogging then ns.Tracker:SetLogging(c:GetChecked() and true or false) end
  end)
  local note = S.Label(pop, "r11", C.muted)
  note:SetWidth(250)
  note:SetWordWrap(true)
  note:SetPoint("TOPLEFT", pop, "TOPLEFT", 44, -182)
  note:SetText("Records quests and loot so Sam can improve GearScout")

  local role = S.Button(pop, "", "ghost", function()
    UI:EnsureDefaults()
    local opts = UI:RoleOptions()
    local cur = 1
    for i, o in ipairs(opts) do if o == GS.db.dungeonRole then cur = i end end
    GS.db.dungeonRole = opts[(cur % #opts) + 1]
    UI:Refresh()
  end)
  role.autoPad = nil
  role:SetSize(258, 32)
  role:SetPoint("TOPLEFT", pop, "TOPLEFT", 18, -224)
  role:HookScript("OnEnter", function(b)
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Dungeon role", 1, 1, 1)
    GameTooltip:AddLine("Click to cycle: Auto, then each role your class can fill.", 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  role:HookScript("OnLeave", GameTooltip_Hide)
  self.roleButton = role

  local trk = S.Button(pop, "Open tracker", "ghost", function()
    if ns.PlanTracker and ns.PlanTracker.Toggle then ns.PlanTracker:Toggle() end
    UI:UpdateTrackerButton()
  end)
  trk.autoPad = nil
  trk:SetSize(258, 32)
  trk:SetPoint("TOPLEFT", pop, "TOPLEFT", 18, -268)
  self.trackerButton = trk

  local nv = S.Button(pop, "Clear \"Never suggest\" list", "ghost", function()
    if GS.ClearNever then GS:ClearNever() end
    UI:Refresh()
    UI:UpdateNeverButton()
  end)
  nv.autoPad = nil
  nv:SetSize(258, 32)
  nv:SetPoint("TOPLEFT", pop, "TOPLEFT", 18, -312)
  nv:HookScript("OnEnter", function(b)
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Never suggest list", 1, 1, 1)
    local list, any = GS.NeverList and GS:NeverList() or {}, false
    for id, v in pairs(list) do
      any = true
      GameTooltip:AddLine(type(v) == "string" and v or tostring(id), 0.8, 0.8, 0.8)
    end
    if not any then
      GameTooltip:AddLine("Empty.", 0.8, 0.8, 0.8)
    else
      GameTooltip:AddLine("Click to suggest all of these again.", 0.8, 0.8, 0.8, true)
    end
    GameTooltip:Show()
  end)
  nv:HookScript("OnLeave", GameTooltip_Hide)
  self.neverButton = nv
end

function UI:RefreshSoon()
  if self.refreshPending then return end
  self.refreshPending = true
  C_Timer.After(0.15, function() UI.refreshPending = false; UI:Refresh() end)
end

function UI:UpdateNeverButton()
  if not self.neverButton then return end
  local n = 0
  if GS.NeverList then for _ in pairs(GS:NeverList()) do n = n + 1 end end
  self.neverButton:SetText(n > 0 and ("Clear \"Never suggest\" list (" .. n .. ")") or "\"Never suggest\" list is empty")
end

function UI:UpdateTrackerButton()
  if not self.trackerButton then return end
  local shown = ns.PlanTracker and ns.PlanTracker.frame and ns.PlanTracker.frame:IsShown()
  self.trackerButton:SetText(shown and "Hide tracker" or "Open tracker")
end

function UI:ToggleSettings()
  if not self.settings then return end
  if self.settings:IsShown() then self:CloseSettings() else self.settings:Show() end
end

function UI:CloseSettings()
  if self.settings then self.settings:Hide() end
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
function UI:Refresh()
  if not self.frame or not self.frame:IsShown() or not GS.db then return end
  self:EnsureDefaults()
  local db = GS.db
  local tasks = GS:BuildTasks()
  local planMins, planGain, leftover = GS:Plan(tasks, db.budget)
  local order = {}
  for _, e in ipairs(GS.planOrder or {}) do
    if e.task and not e.task.hidden and not e.task.skipped then order[#order + 1] = e end
  end
  local d = { tasks = tasks, order = order, mins = planMins or 0, gain = planGain or 0, leftover = leftover or 0 }

  -- header
  local who = (UnitName and UnitName("player")) or "?"
  local parts = { who, fmt("%.1f ilvl", GS.avg or 0) }
  local reset = ResetText()
  if reset then parts[#parts + 1] = reset end
  self.frame.sub:SetText(table.concat(parts, " \194\183 "))

  -- tabs
  local tab = db.uiTab
  for _, b in ipairs(self.tabButtons) do b:SetSelected(b.key == tab) end
  local view = (tab == "plan" and self.view == "all") and "all" or tab
  self:SetBars(view)

  -- time slider
  do
    local v = MinsToSlider(db.budget)
    if floor(self.slider:GetValue() + 0.5) ~= v then self.slider:SetValue(v) end
    self.sliderPaint(v)
  end
  for _, b in ipairs(self.sortButtons) do b:SetSelected(b.key == db.sort) end

  -- settings popover state
  self:UpdateTrackerButton()
  self.minimapCheck:SetChecked(not db.minimap.hide)
  self.soloCheck:SetChecked(db.soloOnly)
  self.hiddenCheck:SetChecked(db.showHidden)
  self.tipsCheck:SetChecked(db.showTips ~= false)
  self:UpdateNeverButton()
  self.logCheck:SetChecked(ns.Tracker and ns.Tracker.IsLogging and ns.Tracker:IsLogging() or false)
  do
    local valid = false
    for _, o in ipairs(self:RoleOptions()) do if o == db.dungeonRole then valid = true end end
    self.roleButton:SetText("Dungeon role: " .. RoleText(valid and db.dungeonRole or "auto"))
  end

  -- reset why box when the current task changes
  local cur = order[1] and order[1].task
  local curId = cur and cur.id
  if self.whyFor ~= curId then self.whyFor, self.whyOpen = curId, false end

  -- layout
  for _, p in pairs(self.pools) do p.n = 0 end
  self.now:Hide()
  self.emptyUndo:Hide()
  if self.simBox then self.simBox:Hide() end
  self.y = 0
  if view == "plan" then self:LayoutPlan(d)
  elseif view == "all" then self:LayoutAll(d)
  elseif view == "vault" then self:LayoutVault(d)
  elseif view == "gear" then self:LayoutGear(d)
  else self:LayoutWeek(d) end
  for _, p in pairs(self.pools) do HideUnused(p) end
  self.child:SetHeight(max(10, self.y))
  if self.area.Update then self.area.Update() end

  -- footer
  local foot
  if view == "plan" or view == "all" then
    foot = fmt("Plan: %s \194\183 +%.2f avg ilvl", MinsText(d.mins), d.gain)
    if d.leftover >= 5 and #order > 0 then foot = foot .. fmt(" \194\183 %s spare", MinsText(d.leftover)) end
  elseif view == "vault" then
    foot = "Locked slots show what unlocks them. Click a tip to add it to today's plan."
  elseif view == "gear" then
    foot = "Click a task for details, right-click for options."
  else
    foot = (D and D.season) and tostring(D.season) or "Click a task for details, right-click for options."
  end
  self.frame.footer:SetText(foot)

  if ns.PlanTracker and ns.PlanTracker.Refresh then ns.PlanTracker:Refresh() end
end

function UI:Toggle()
  if not self.frame then self:Create() end
  self.frame:SetShown(not self.frame:IsShown())
end

---------------------------------------------------------------------------
-- Events and slash commands
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
ev:RegisterEvent("WEEKLY_REWARDS_UPDATE")
ev:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
ev:RegisterEvent("UPDATE_INSTANCE_INFO")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
ev:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
local pending
ev:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 == ADDON then
      GS:InitDB()
      UI:EnsureDefaults()
      if ns.Tracker and ns.Tracker.Init then ns.Tracker:Init() end
      if RequestRaidInfo then RequestRaidInfo() end
    end
    return
  end
  if pending or not GS.db then return end
  pending = true
  C_Timer.After(0.5, function() pending = false; UI:Refresh() end)
end)

local RAID_KEYS = { none = true, lfr = true, normal = true, heroic = true, mythic = true }

SLASH_GEARSCOUT1, SLASH_GEARSCOUT2 = "/gearscout", "/gsc"
SlashCmdList.GEARSCOUT = function(msg)
  local cmd, arg = (msg or ""):lower():match("^(%S*)%s*(.-)$")
  local db = GS.db
  if ns.Tracker and ns.Tracker.HandleSlash and ns.Tracker:HandleSlash(cmd, arg) then return end
  if cmd == "tracker" then
    if ns.PlanTracker then ns.PlanTracker:Toggle() end
    return
  elseif cmd == "trackerreset" then
    if ns.PlanTracker then ns.PlanTracker:Reset() end
    print("|cffffd100GearScout:|r plan tracker reset (scale 1, default position)")
    return
  elseif cmd == "minimap" then
    UI:EnsureDefaults()
    db.minimap.hide = not db.minimap.hide
    if ns.Minimap and ns.Minimap.Update then ns.Minimap:Update() end
    print("|cffffd100GearScout:|r minimap button " .. (db.minimap.hide and "hidden" or "shown"))
  elseif cmd == "sim" then
    if ns.Sim then ns.Sim:PrintSim() else print("|cffffd100GearScout:|r the gear sim isn't loaded") end
    return
  elseif cmd == "effects" then
    if ns.Sim and ns.Sim.PrintEffects then ns.Sim:PrintEffects((msg or ""):match("^%S+%s*(.-)$"))
    else print("|cffffd100GearScout:|r the gear sim isn't loaded") end
    return
  elseif cmd == "compare" then
    if ns.Sim and ns.Sim.PrintCompare then ns.Sim:PrintCompare() else print("|cffffd100GearScout:|r the gear sim isn't loaded") end
    return
  elseif cmd == "weights" then
    if ns.Sim then ns.Sim:PrintWeights() else print("|cffffd100GearScout:|r the gear sim isn't loaded") end
    return
  elseif cmd == "stats" then
    local function say(t) print("|cffffd100GearScout:|r " .. t) end
    if not (ns.Sim and ns.Orders and ns.Sim:Ready()) then say("your spec hasn't loaded yet") return end
    local id, prof, prim = UI:BuildShown()
    local where = ns.Sim:SpecName(id) .. ", " .. ns.Sim:ProfileLabel(prof)
    local scope, text = "char", arg
    if arg == "all" or arg:sub(1, 4) == "all " then scope, text = "shared", arg:sub(5) end
    if text == "reset" then
      local what = ns.Orders:Reset(id, prof)
      say(what and ("removed your order for " .. where .. (what == "shared" and " (all characters)" or " (this character)"))
        or ("no saved order for " .. where))
    elseif text ~= "" then
      local P, err = ns.Orders:Save(id, prof, text, scope, prim)
      if not P then say(err) return end
    end
    local t, src = ns.Orders:Status(id, prof, prim)
    say(where .. ": " .. t .. ". " .. src)
    UI.statDraft, UI.statError = nil, nil
  elseif cmd == "slack" then
    db.ilvlSlack = tonumber(arg)
    print("|cffffd100GearScout:|r ilvl slack " .. (db.ilvlSlack or "default"))
  elseif cmd == "resetweek" then
    GS:ResetProgress()
    print("|cffffd100GearScout:|r cleared this week's progress and skip marks")
  elseif cmd == "key" then
    db.maxKey = (arg == "auto") and nil or tonumber(arg)
    print("|cffffd100GearScout:|r max key " .. (db.maxKey or "auto"))
  elseif cmd == "raid" then
    db.raidMax = (arg == "auto" or not RAID_KEYS[arg]) and nil or arg
    print("|cffffd100GearScout:|r raid difficulty " .. (db.raidMax or "auto"))
  elseif cmd == "solo" then
    db.soloOnly = not db.soloOnly
    print("|cffffd100GearScout:|r solo only " .. tostring(db.soloOnly))
  elseif cmd == "time" then
    db.budget = tonumber(arg) or db.budget
  elseif cmd == "help" then
    print("|cffffd100GearScout|r /gsc — toggle window")
    print("  /gsc key <n|auto> — highest Mythic+ level you'll run")
    print("  /gsc raid <none|lfr|normal|heroic|mythic|auto> — highest raid difficulty")
    print("  /gsc tracker — toggle the plan tracker   /gsc trackerreset — reset its scale and position")
    print("  /gsc minimap — toggle the minimap button")
    print("  /gsc solo — toggle solo-only   /gsc time <minutes> — today's budget")
    print("  /gsc sim — best gear from your bags (stat estimate)   /gsc weights — stat weights for your spec")
    print("  /gsc stats — the stat order in use   /gsc stats <order> — set yours, e.g. mastery 1200 > haste = crit > vers")
    print("  /gsc stats all <order> — for every character with this spec   /gsc stats reset")
    print("  /gsc effects [item link] — what the estimator reads from your trinkets and weapons")
    print("  /gsc compare — Best gear's final set vs the best alternative that differs in one or two slots")
    print("  /gsc slack <n> — suggest content n ilvls below its usual level   /gsc resetweek — clear progress/skips")
    print("  /gsc log — toggle discovery log   /gsc dumplog   /gsc weekly — this week's Prey/cache counts")
    return
  else
    UI:Toggle()
    return
  end
  UI:Refresh()
end
