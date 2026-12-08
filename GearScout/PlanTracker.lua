-- GearScout plan tracker: small movable/scalable frame showing today's plan (current + next tasks).
local ADDON, ns = ...
local GS = ns.GS
local fmt = string.format

local PT = {}
ns.PlanTracker = PT

local WIDTH, PAD, NEXT_MAX = 260, 8, 4
local THROTTLE = 0.5

local function DB()
  local db = GS and GS.db
  if not db then return nil end
  if type(db.tracker) ~= "table" then db.tracker = {} end
  local t = db.tracker
  if t.shown == nil then t.shown = false end
  if t.scale == nil then t.scale = 1 end
  if t.locked == nil then t.locked = false end
  return t
end

local function MinsText(m)
  m = math.floor((m or 0) + 0.5)
  if m >= 60 then return fmt("%dh %02dm", math.floor(m / 60), m % 60) end
  return m .. "m"
end

local function TimesText(n)
  return (n and n > 1) and fmt(" ×%d", n) or ""
end

---------------------------------------------------------------------------
-- Frame
---------------------------------------------------------------------------
function PT:SavePoint()
  local cfg, f = DB(), self.frame
  if not cfg or not f then return end
  local ok, p, rel, rp, x, y = pcall(f.GetPoint, f)
  if ok and p then cfg.point = { p, "UIParent", rp or p, x or 0, y or 0 } end
end

function PT:ApplyPoint()
  local cfg, f = DB(), self.frame
  if not f then return end
  f:ClearAllPoints()
  local p = cfg and cfg.point
  if type(p) == "table" and p[1] then
    f:SetPoint(p[1], UIParent, p[3] or p[1], p[4] or 0, p[5] or 0)
  else
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  end
end

function PT:UpdateLock()
  local cfg, f = DB(), self.frame
  if not f or not cfg then return end
  local lk = f.lockBtn
  if lk.tex.SetDesaturated then lk.tex:SetDesaturated(not cfg.locked) end
  lk.tex:SetAlpha(cfg.locked and 1 or 0.5)
end

function PT:SetScaleKeepPos(new)
  local cfg, f = DB(), self.frame
  new = math.max(0.6, math.min(2.0, math.floor(new * 10 + 0.5) / 10))
  if cfg then cfg.scale = new end
  if not f then return end
  local old = f:GetScale() or 1
  local l, t = f:GetLeft(), f:GetTop()
  f:SetScale(new)
  if l and t then
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * old / new, t * old / new)
    self:SavePoint()
  end
end

function PT:Create()
  if self.frame then return end
  local cfg = DB()
  local f = CreateFrame("Frame", "GearScoutTrackerFrame", UIParent, "BackdropTemplate")
  f:SetSize(WIDTH, 80)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:EnableMouseWheel(true)
  f:RegisterForDrag("LeftButton")
  if f.SetBackdrop then
    f:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    f:SetBackdropColor(0, 0, 0, 0.75)
    f:SetBackdropBorderColor(0.6, 0.6, 0.6, 0.9)
  end
  f:SetScale((cfg and cfg.scale) or 1)
  self.frame = f
  self:ApplyPoint()

  f:SetScript("OnDragStart", function(fr)
    local c = DB()
    if c and c.locked then return end
    fr:StartMoving()
  end)
  f:SetScript("OnDragStop", function(fr)
    fr:StopMovingOrSizing()
    PT:SavePoint()
  end)
  f:SetScript("OnMouseWheel", function(fr, delta)
    if not IsControlKeyDown() then return end
    local c = DB()
    PT:SetScaleKeepPos(((c and c.scale) or 1) + (delta > 0 and 0.1 or -0.1))
  end)
  f:SetScript("OnShow", function() PT:Refresh(true) end)

  -- header
  f.header = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  f.header:SetPoint("TOPLEFT", PAD, -PAD)
  f.header:SetText("GearScout plan")

  local close = CreateFrame("Button", nil, f)
  close:SetSize(16, 16)
  close:SetPoint("TOPRIGHT", -4, -4)
  close.text = close:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  close.text:SetPoint("CENTER", 0, 1)
  close.text:SetText("x")
  close:SetScript("OnEnter", function(b) b.text:SetTextColor(1, 1, 1) end)
  close:SetScript("OnLeave", function(b) b.text:SetTextColor(1, 0.82, 0) end)
  close:SetScript("OnClick", function() PT:Hide() end)

  local lock = CreateFrame("Button", nil, f)
  lock:SetSize(14, 14)
  lock:SetPoint("RIGHT", close, "LEFT", -2, 0)
  lock.tex = lock:CreateTexture(nil, "ARTWORK")
  lock.tex:SetAllPoints()
  lock.tex:SetTexture("Interface\\PetBattles\\PetBattle-LockIcon")
  lock:SetScript("OnClick", function()
    local c = DB()
    if c then c.locked = not c.locked end
    PT:UpdateLock()
  end)
  lock:SetScript("OnEnter", function(b)
    local c = DB()
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    GameTooltip:AddLine(c and c.locked and "Locked (click to unlock)" or "Unlocked (click to lock)", 1, 1, 1)
    GameTooltip:AddLine("Ctrl+mouse wheel: scale", 0.8, 0.8, 0.8)
    GameTooltip:Show()
  end)
  lock:SetScript("OnLeave", GameTooltip_Hide)
  f.lockBtn = lock

  local inner = WIDTH - PAD * 2

  -- current
  f.curLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  f.curLabel:SetText("Current:")
  f.curMeta = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  f.curMeta:SetJustifyH("RIGHT")
  f.curTitle = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  f.curTitle:SetWidth(inner)
  f.curTitle:SetJustifyH("LEFT")
  f.curTitle:SetWordWrap(false)
  f.curDetail = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.curDetail:SetWidth(inner)
  f.curDetail:SetJustifyH("LEFT")
  f.curDetail:SetWordWrap(false)

  f.doneBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  f.doneBtn:SetSize(60, 20)
  f.doneBtn:SetText("Done")
  f.doneBtn:SetScript("OnClick", function() PT:Act("TaskDone") end)
  f.skipBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  f.skipBtn:SetSize(60, 20)
  f.skipBtn:SetText("Skip")
  f.skipBtn:SetScript("OnClick", function() PT:Act("TaskSkip") end)

  -- next
  f.nextLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  f.nextLabel:SetText("Next:")
  f.nextRows = {}
  for i = 1, NEXT_MAX do
    local l = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    l:SetWidth(inner - 60)
    l:SetJustifyH("LEFT")
    l:SetWordWrap(false)
    local r = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    r:SetJustifyH("RIGHT")
    f.nextRows[i] = { left = l, right = r }
  end

  f.footer = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.footer:SetWidth(inner)
  f.footer:SetJustifyH("LEFT")
  f.extra = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.extra:SetWidth(inner)
  f.extra:SetJustifyH("LEFT")
  f.extra:SetWordWrap(false)
  f.empty = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  f.empty:SetWidth(inner)
  f.empty:SetJustifyH("LEFT")
  f.empty:SetText("Nothing planned. Open the planner (left-click the minimap button).")

  self:UpdateLock()
end

---------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------
function PT:Act(method)
  local cur = self.current
  if cur and cur.task and GS[method] then pcall(GS[method], GS, cur.task.id) end
  self:Refresh(true)
  if ns.UI and ns.UI.Refresh then pcall(ns.UI.Refresh, ns.UI) end
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
local function Place(fs, anchor, x, y, point)
  fs:ClearAllPoints()
  fs:SetPoint(point or "TOPLEFT", anchor, point or "TOPLEFT", x, y)
end

function PT:Refresh(now)
  local f = self.frame
  if not f or not f:IsShown() or not GS or not GS.db then return end
  local t = GetTime()
  if not now and self.last and t - self.last < THROTTLE then
    self:Request()
    return
  end
  self.last = t

  local order, tasks, total, gain = {}, {}, 0, 0
  if GS.BuildTasks and GS.Plan then
    local ok, res = pcall(GS.BuildTasks, GS)
    if ok and type(res) == "table" then
      tasks = res
      local ok2, tot, g = pcall(GS.Plan, GS, tasks, GS.db.budget or 60)
      if ok2 then total, gain = tot or 0, g or 0 end
      for _, e in ipairs(GS.planOrder or {}) do
        if e.task and not e.task.hidden then order[#order + 1] = e end
      end
    end
  end

  local y = -PAD - 16
  local function Row(fs, h, gap)
    Place(fs, f, PAD, y)
    fs:Show()
    y = y - h - (gap or 0)
  end
  for _, w in ipairs({ f.curLabel, f.curMeta, f.curTitle, f.curDetail, f.doneBtn, f.skipBtn, f.nextLabel,
    f.footer, f.extra, f.empty }) do w:Hide() end
  for _, r in ipairs(f.nextRows) do r.left:Hide(); r.right:Hide() end

  self.current = order[1]
  if not order[1] then
    Row(f.empty, f.empty:GetStringHeight() or 28, 6)
  else
    local c = order[1]
    Row(f.curLabel, 12, 2)
    f.curMeta:ClearAllPoints()
    f.curMeta:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, y + 14)
    f.curMeta:SetText(MinsText(c.task.mins) .. TimesText(c.times))
    f.curMeta:Show()
    f.curTitle:SetText(c.task.title or "?")
    Row(f.curTitle, 14, 1)
    f.curDetail:SetText(c.task.detail or "")
    Row(f.curDetail, 12, 4)
    f.doneBtn:ClearAllPoints()
    f.doneBtn:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y)
    f.doneBtn:Show()
    f.skipBtn:ClearAllPoints()
    f.skipBtn:SetPoint("LEFT", f.doneBtn, "RIGHT", 6, 0)
    f.skipBtn:Show()
    y = y - 20 - 6

    if order[2] then
      Row(f.nextLabel, 12, 2)
      for i = 1, NEXT_MAX do
        local e, r = order[i + 1], f.nextRows[i]
        if not e then break end
        r.left:SetText(e.task.title or "?")
        r.right:SetText(MinsText(e.task.mins) .. TimesText(e.times))
        Place(r.left, f, PAD + 6, y)
        r.right:ClearAllPoints()
        r.right:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, y)
        r.left:Show(); r.right:Show()
        y = y - 13
      end
      y = y - 4
    end

    f.footer:SetText(fmt("Planned %s · +%.2f avg ilvl", MinsText(total), gain))
    Row(f.footer, 13, 1)
    local filler
    for _, task in ipairs(tasks) do
      if task.filler and not task.hidden then filler = task; break end
    end
    if filler then
      f.extra:SetText("|cff66ffccExtra time:|r " .. (filler.title or "?"))
      Row(f.extra, 13)
    end
  end
  f:SetHeight(-y + PAD)
end

-- Throttled refresh request (trailing edge).
function PT:Request()
  if self.pending then return end
  self.pending = true
  C_Timer.After(THROTTLE, function()
    PT.pending = false
    PT:Refresh(true)
  end)
end

---------------------------------------------------------------------------
-- Show / hide
---------------------------------------------------------------------------
function PT:Show()
  if not GS.db then return end
  self:Create()
  local cfg = DB()
  if cfg then cfg.shown = true end
  self.frame:Show()
  self:Refresh(true)
end

function PT:Hide()
  local cfg = DB()
  if cfg then cfg.shown = false end
  if self.frame then self.frame:Hide() end
end

function PT:Toggle()
  if self.frame and self.frame:IsShown() then self:Hide() else self:Show() end
end

function PT:Reset()
  local cfg = DB()
  if cfg then cfg.point = nil; cfg.scale = 1 end
  if self.frame then
    self.frame:SetScale(1)
    self:ApplyPoint()
  end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
ev:RegisterEvent("WEEKLY_REWARDS_UPDATE")
ev:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:SetScript("OnEvent", function(_, event)
  if not GS.db then return end
  if event == "PLAYER_LOGIN" then
    local cfg = DB()
    if cfg and cfg.shown then PT:Show() end
  elseif PT.frame and PT.frame:IsShown() then
    PT:Request()
  end
end)
