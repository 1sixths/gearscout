-- GearScout plan tracker: small movable/scalable frame showing today's plan (current + next tasks).
local ADDON, ns = ...
local GS = ns.GS
local fmt = string.format

local PT = {}
ns.PlanTracker = PT

local WIDTH, DEFAULT_H, PAD, STEPS_MAX = 260, 190, 8, 3
local MIN_W, MIN_H, MAX_W, MAX_H = 220, 120, 600, 800
local UNDO_SECS = 60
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
  if f.grip then f.grip:SetShown(not cfg.locked) end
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
  f:SetSize((cfg and cfg.w) or WIDTH, (cfg and cfg.h) or DEFAULT_H)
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
    GameTooltip:AddLine("Ctrl+mouse wheel: scale; drag the corner to resize", 0.8, 0.8, 0.8)
    GameTooltip:Show()
  end)
  lock:SetScript("OnLeave", GameTooltip_Hide)
  f.lockBtn = lock

  local inner = (cfg and cfg.w or WIDTH) - PAD * 2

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
  f.steps = {}
  for i = 1, STEPS_MAX do
    local s = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    s:SetJustifyH("LEFT")
    s:SetWordWrap(false)
    f.steps[i] = s
  end

  f.skipBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  f.skipBtn:SetSize(60, 20)
  f.skipBtn:SetText("Skip")
  f.skipBtn:SetScript("OnClick", function() PT:Skip() end)
  f.undoBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  f.undoBtn:SetSize(60, 20)
  f.undoBtn:SetText("Undo")
  f.undoBtn:SetScript("OnClick", function() PT:Undo() end)
  f.undoBtn:SetScript("OnEnter", function(b)
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Restore skipped task", 1, 1, 1)
    if PT.lastSkipTitle then GameTooltip:AddLine(PT.lastSkipTitle, 0.8, 0.8, 0.8, true) end
    GameTooltip:Show()
  end)
  f.undoBtn:SetScript("OnLeave", GameTooltip_Hide)

  -- next
  f.nextLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  f.nextLabel:SetText("Next:")
  f.nextRows = {}
  f.more = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.more:SetJustifyH("LEFT")

  f.footer = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.footer:SetWidth(inner)
  f.footer:SetJustifyH("LEFT")
  f.footer:SetWordWrap(false)
  f.extra = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.extra:SetWidth(inner)
  f.extra:SetJustifyH("LEFT")
  f.extra:SetWordWrap(false)
  f.empty = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  f.empty:SetWidth(inner)
  f.empty:SetJustifyH("LEFT")
  f.empty:SetText("Nothing planned. Open the planner (left-click the minimap button).")

  -- resizing
  f:SetResizable(true)
  if f.SetResizeBounds then
    f:SetResizeBounds(MIN_W, MIN_H, MAX_W, MAX_H)
  else
    if f.SetMinResize then f:SetMinResize(MIN_W, MIN_H) end
    if f.SetMaxResize then f:SetMaxResize(MAX_W, MAX_H) end
  end
  f:SetSize((cfg and cfg.w) or WIDTH, (cfg and cfg.h) or DEFAULT_H)
  local grip = CreateFrame("Button", nil, f)
  grip:SetSize(16, 16)
  grip:SetPoint("BOTTOMRIGHT", -2, 2)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetScript("OnMouseDown", function()
    local c = DB()
    if c and c.locked then return end
    f:StartSizing("BOTTOMRIGHT")
  end)
  grip:SetScript("OnMouseUp", function()
    f:StopMovingOrSizing()
    PT:SaveSize()
    PT:SavePoint()
    PT:Refresh(true)
  end)
  f.grip = grip
  f:SetScript("OnSizeChanged", function()
    PT:SaveSize()
    PT:Request()
  end)

  self:UpdateLock()
end

---------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------
function PT:SaveSize()
  local cfg, f = DB(), self.frame
  if not cfg or not f then return end
  local w, h = f:GetWidth(), f:GetHeight()
  if type(w) == "number" and w > 0 then cfg.w = math.max(MIN_W, math.min(MAX_W, math.floor(w + 0.5))) end
  if type(h) == "number" and h > 0 then cfg.h = math.max(MIN_H, math.min(MAX_H, math.floor(h + 0.5))) end
end

function PT:AfterAct()
  self:Refresh(true)
  if ns.UI and ns.UI.Refresh then pcall(ns.UI.Refresh, ns.UI) end
end

function PT:Skip()
  local cur = self.current
  if not (cur and cur.task and GS.TaskSkip) then return end
  local id = cur.task.id
  pcall(GS.TaskSkip, GS, id)
  self.lastSkipId, self.lastSkipTitle = id, cur.task.title
  local stamp = GetTime()
  self.lastSkipAt = stamp
  C_Timer.After(UNDO_SECS + 0.5, function()
    if PT.lastSkipAt == stamp then PT.lastSkipId = nil; PT:Refresh(true) end
  end)
  self:AfterAct()
end

function PT:Undo()
  local id = self.lastSkipId
  if not id then return end
  self.lastSkipId, self.lastSkipTitle, self.lastSkipAt = nil, nil, nil
  if GS.TaskUnskip then pcall(GS.TaskUnskip, GS, id) end
  self:AfterAct()
end

function PT:UndoAvailable()
  return self.lastSkipId and GS.TaskUnskip and self.lastSkipAt and (GetTime() - self.lastSkipAt) < UNDO_SECS
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
local function Place(fs, anchor, x, y, point)
  fs:ClearAllPoints()
  fs:SetPoint(point or "TOPLEFT", anchor, point or "TOPLEFT", x, y)
end

function PT:NextRow(i)
  local f = self.frame
  local r = f.nextRows[i]
  if r then return r end
  local l = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  l:SetJustifyH("LEFT")
  l:SetWordWrap(false)
  local rt = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  rt:SetJustifyH("RIGHT")
  r = { left = l, right = rt }
  f.nextRows[i] = r
  return r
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
        if e.task and not e.task.hidden and not e.task.skipped then order[#order + 1] = e end
      end
    end
  end

  local W, H = f:GetWidth(), f:GetHeight()
  if type(W) ~= "number" or W < MIN_W then W = MIN_W end
  if type(H) ~= "number" or H < MIN_H then H = MIN_H end
  local inner = W - PAD * 2

  local filler
  for _, task in ipairs(tasks) do
    if task.filler and not task.hidden and not task.skipped then filler = task; break end
  end
  -- bottom reserve: footer (+ extra line) + padding
  local reserve = PAD + 14 + (filler and 14 or 0) + 2

  local y = -PAD - 16
  local function Row(fs, h, gap)
    Place(fs, f, PAD, y)
    fs:Show()
    y = y - h - (gap or 0)
  end
  for _, w in ipairs({ f.curLabel, f.curMeta, f.curTitle, f.curDetail, f.skipBtn, f.undoBtn, f.nextLabel,
    f.footer, f.extra, f.empty, f.more }) do w:Hide() end
  for _, s in ipairs(f.steps) do s:Hide() end
  for _, r in ipairs(f.nextRows) do r.left:Hide(); r.right:Hide() end
  for _, w in ipairs({ f.curTitle, f.curDetail, f.footer, f.extra, f.empty }) do w:SetWidth(inner) end

  self.current = order[1]
  if not order[1] then
    Row(f.empty, f.empty:GetStringHeight() or 28, 6)
    -- still allow Undo when everything got skipped
    if self:UndoAvailable() then
      f.undoBtn:ClearAllPoints()
      f.undoBtn:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y)
      f.undoBtn:Show()
      y = y - 26
    end
  else
    local c = order[1]
    local tk = c.task
    Row(f.curLabel, 12, 2)
    f.curMeta:ClearAllPoints()
    f.curMeta:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, y + 14)
    f.curMeta:SetText(MinsText(tk.mins) .. TimesText(c.times) .. (tk.timingNote and (" (" .. tk.timingNote .. ")") or ""))
    f.curMeta:Show()
    f.curTitle:SetText(tk.title or "?")
    Row(f.curTitle, 14, 1)
    f.curDetail:SetText(tk.detail or "")
    Row(f.curDetail, 12, 2)

    local steps = type(tk.steps) == "table" and tk.steps or nil
    if steps then
      for i = 1, math.min(STEPS_MAX, #steps) do
        local s = f.steps[i]
        s:SetWidth(inner - 10)
        s:SetText(steps[i])
        Place(s, f, PAD + 10, y)
        s:Show()
        y = y - 11
      end
    end
    y = y - 2

    f.skipBtn:ClearAllPoints()
    f.skipBtn:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y)
    f.skipBtn:Show()
    if self:UndoAvailable() then
      f.undoBtn:ClearAllPoints()
      f.undoBtn:SetPoint("LEFT", f.skipBtn, "RIGHT", 6, 0)
      f.undoBtn:Show()
    end
    y = y - 20 - 6

    if order[2] then
      local total_next = #order - 1
      local avail = math.floor((H - reserve + y) / 13) - 1 -- minus the "Next:" label line
      if avail >= 1 then
        Row(f.nextLabel, 12, 2)
        local show = total_next
        local more = false
        if total_next > avail then
          show = math.max(0, avail - 1)
          more = true
        end
        for i = 1, show do
          local e, r = order[i + 1], self:NextRow(i)
          r.left:SetWidth(math.max(20, inner - 66))
          r.left:SetText(e.task.title or "?")
          r.right:SetText(MinsText(e.task.mins) .. TimesText(e.times))
          Place(r.left, f, PAD + 6, y)
          r.right:ClearAllPoints()
          r.right:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, y)
          r.left:Show(); r.right:Show()
          y = y - 13
        end
        if more then
          f.more:SetText(fmt("+%d more", total_next - show))
          Place(f.more, f, PAD + 6, y)
          f.more:Show()
        end
      end
    end

    f.footer:SetText(fmt("Planned %s · +%.2f avg ilvl", MinsText(total), gain))
    f.footer:ClearAllPoints()
    f.footer:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, PAD + (filler and 14 or 0) + 2)
    f.footer:Show()
    if filler then
      f.extra:SetText("|cff66ffccExtra time:|r " .. (filler.title or "?"))
      f.extra:ClearAllPoints()
      f.extra:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, PAD + 2)
      f.extra:Show()
    end
  end
  f.grip:SetShown(not (DB() or {}).locked)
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
  if cfg then cfg.point = nil; cfg.scale = 1; cfg.w = nil; cfg.h = nil end
  if self.frame then
    self.frame:SetScale(1)
    self.frame:SetSize(WIDTH, DEFAULT_H)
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
