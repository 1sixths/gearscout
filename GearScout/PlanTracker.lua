-- GearScout objective tracker: quest-tracker style text (no window) showing the plan, current task first.
local ADDON, ns = ...
local GS, S = ns.GS, ns.Style
local C = S.C
local fmt, floor, max, min = string.format, math.floor, math.max, math.min

local PT = {}
ns.PlanTracker = PT

local WIDTH, DEFAULT_H, PAD = 270, 340, 10
local MIN_W, MIN_H, MAX_W, MAX_H = 220, 120, 500, 900
local UNDO_SECS = 60
local THROTTLE = 0.5
local NEXT_MAX = 4
local VAULT_H = 74

-- text sits on the game world, so every font here carries a shadow
local FT = {
  hdr   = S:Font(14, "bold", true),
  cur   = S:Font(13, "bold", true),
  task  = S:Font(13, "semi", true),
  line  = S:Font(12, "regular", true),
  small = S:Font(11, "regular", true),
}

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
  m = floor((m or 0) + 0.5)
  if m >= 60 then
    local h, mm = floor(m / 60), m % 60
    return mm == 0 and (h .. "h") or fmt("%dh %02dm", h, mm)
  end
  return m .. " min"
end

local function Height(fs)
  local h = fs:GetStringHeight()
  return (type(h) == "number" and h > 0) and h or 14
end

local function MaxLines(fs, n)
  if fs.SetMaxLines then pcall(fs.SetMaxLines, fs, n) end
end

---------------------------------------------------------------------------
-- Position / scale / lock
---------------------------------------------------------------------------
function PT:SavePoint()
  local cfg, f = DB(), self.frame
  if not cfg or not f then return end
  local ok, p, _, rp, x, y = pcall(f.GetPoint, f)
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
    f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -16, -220)
  end
end

function PT:UpdateLock()
  local cfg, f = DB(), self.frame
  if not f or not cfg then return end
  f.grip:SetShown(not cfg.locked)
end

function PT:ToggleLock()
  local cfg = DB()
  if not cfg then return end
  cfg.locked = not cfg.locked
  self:UpdateLock()
  print("|cffffd100GearScout:|r tracker " .. (cfg.locked and "locked" or "unlocked (drag the header to move it)"))
end

function PT:SetScaleKeepPos(new)
  local cfg, f = DB(), self.frame
  new = max(0.6, min(2.0, floor(new * 10 + 0.5) / 10))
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

function PT:SaveSize()
  local cfg, f = DB(), self.frame
  if not cfg or not f then return end
  local w, h = f:GetWidth(), f:GetHeight()
  if type(w) == "number" and w > 0 then cfg.w = max(MIN_W, min(MAX_W, floor(w + 0.5))) end
  if type(h) == "number" and h > 0 then cfg.h = max(MIN_H, min(MAX_H, floor(h + 0.5))) end
end

---------------------------------------------------------------------------
-- Frame
---------------------------------------------------------------------------
local function Wheel(fr, delta)
  if not IsControlKeyDown() then return end
  local c = DB()
  PT:SetScaleKeepPos(((c and c.scale) or 1) + (delta > 0 and 0.1 or -0.1))
end

function PT:ApplyHover()
  local f = self.frame
  if not f then return end
  local over = f.hover
  f:SetFill(C.bg, over and 0.55 or 0)
  f:SetBorder(C.border, over and 0.9 or 0)
  f.grip:SetAlpha(over and 1 or 0.25)
end

function PT:Create()
  if self.frame then return end
  local cfg = DB()
  local f = CreateFrame("Frame", "GearScoutTrackerFrame", UIParent)
  f:SetSize((cfg and cfg.w) or WIDTH, (cfg and cfg.h) or DEFAULT_H)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:EnableMouseWheel(true)
  S.Skin(f, C.bg, 8, C.border)
  f:SetFill(C.bg, 0)
  f:SetBorder(C.border, 0)
  f:SetScale((cfg and cfg.scale) or 1)
  self.frame = f
  self:ApplyPoint()

  f:SetScript("OnMouseWheel", Wheel)
  f:SetScript("OnShow", function() PT:Refresh(true) end)
  f:SetScript("OnUpdate", function(fr, elapsed)
    fr.acc = (fr.acc or 0) + (elapsed or 0)
    if fr.acc < 0.1 then return end
    fr.acc = 0
    local over = fr:IsMouseOver() and true or false
    if over ~= fr.hover then fr.hover = over; PT:ApplyHover() end
  end)

  -- header: drag to move (unlocked), right-click to lock, shift+right-click to hide
  local hdr = CreateFrame("Button", nil, f)
  hdr:SetHeight(20)
  hdr:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -PAD)
  hdr:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -PAD)
  hdr:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  hdr:RegisterForDrag("LeftButton")
  hdr:EnableMouseWheel(true)
  hdr:SetScript("OnMouseWheel", Wheel)
  hdr:SetScript("OnDragStart", function()
    local c = DB()
    if c and c.locked then return end
    f:StartMoving()
  end)
  hdr:SetScript("OnDragStop", function()
    f:StopMovingOrSizing()
    PT:SavePoint()
  end)
  hdr:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
      if IsShiftKeyDown() then PT:Hide() else PT:ToggleLock() end
    end
  end)
  hdr:SetScript("OnEnter", function(b)
    local c = DB()
    GameTooltip:SetOwner(b, "ANCHOR_LEFT")
    GameTooltip:AddLine("GearScout", 1, 0.84, 0.42)
    GameTooltip:AddLine(c and c.locked and "Locked" or "Unlocked: drag to move", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("Right-click: lock / unlock", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("Shift+right-click: hide", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("Ctrl+mouse wheel: scale", 0.8, 0.8, 0.8)
    GameTooltip:Show()
  end)
  hdr:SetScript("OnLeave", GameTooltip_Hide)
  f.hdr = hdr
  f.title = hdr:CreateFontString(nil, "OVERLAY")
  f.title:SetFontObject(FT.hdr)
  S.Color(f.title, C.gold)
  f.title:SetPoint("LEFT", hdr, "LEFT", 0, 0)
  f.title:SetText("GearScout")
  -- Planner button next to the title
  local pb = CreateFrame("Button", nil, hdr)
  pb:SetHeight(16)
  pb.text = pb:CreateFontString(nil, "OVERLAY")
  pb.text:SetFontObject(FT.line)
  S.Color(pb.text, C.objSub)
  pb.text:SetPoint("CENTER")
  pb.text:SetText("Planner")
  pb:SetWidth((pb.text:GetStringWidth() or 40) + 12)
  pb:SetPoint("LEFT", f.title, "RIGHT", 8, 0)
  S.Skin(pb, C.bg, 4, C.border)
  pb:SetScript("OnClick", function() if ns.UI and ns.UI.Open then ns.UI:Open("plan") end end)
  pb:SetScript("OnEnter", function(b)
    S.Color(b.text, C.goldHi)
    GameTooltip:SetOwner(b, "ANCHOR_LEFT")
    GameTooltip:AddLine("Open the planner", 1, 1, 1)
    GameTooltip:Show()
  end)
  pb:SetScript("OnLeave", function(b) S.Color(b.text, C.objSub); GameTooltip:Hide() end)
  f.plannerBtn = pb
  f.meta = hdr:CreateFontString(nil, "OVERLAY")
  f.meta:SetFontObject(FT.line)
  S.Color(f.meta, C.objSub)
  f.meta:SetJustifyH("RIGHT")
  f.meta:SetPoint("RIGHT", hdr, "RIGHT", 0, 0)
  f.rule = S.Divider(f, C.gold, 0.4)
  f.rule:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(PAD + 23))
  f.rule:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -(PAD + 23))

  f.blocks = {}
  f.empty = CreateFrame("Frame", nil, f)
  f.empty.text = f.empty:CreateFontString(nil, "OVERLAY")
  f.empty.text:SetFontObject(FT.line)
  S.Color(f.empty.text, C.objText)
  f.empty.text:SetPoint("TOPLEFT", f.empty, "TOPLEFT", 0, 0)
  f.empty.text:SetJustifyH("LEFT")
  f.empty.text:SetWordWrap(true)
  f.empty.text:SetText("Nothing planned right now. Use the Planner button to see everything.")

  f.undo = CreateFrame("Button", nil, f)
  f.undo:SetHeight(16)
  f.undo.text = f.undo:CreateFontString(nil, "OVERLAY")
  f.undo.text:SetFontObject(FT.line)
  S.Color(f.undo.text, C.gold)
  f.undo.text:SetPoint("LEFT", f.undo, "LEFT", 0, 0)
  f.undo:SetScript("OnClick", function() PT:Undo() end)
  f.undo:SetScript("OnEnter", function(b)
    S.Color(b.text, C.goldHi)
    GameTooltip:SetOwner(b, "ANCHOR_LEFT")
    GameTooltip:AddLine("Restore skipped task", 1, 1, 1)
    if PT.lastSkipTitle then GameTooltip:AddLine(PT.lastSkipTitle, 0.8, 0.8, 0.8, true) end
    GameTooltip:Show()
  end)
  f.undo:SetScript("OnLeave", function(b) S.Color(b.text, C.gold); GameTooltip:Hide() end)

  -- Great Vault section
  f.vaultTitle = f:CreateFontString(nil, "OVERLAY")
  f.vaultTitle:SetFontObject(FT.cur)
  S.Color(f.vaultTitle, C.gold)
  f.vaultTitle:SetText("Great Vault")
  f.vault = {}
  for i = 1, 3 do
    local r = {}
    r.name = f:CreateFontString(nil, "OVERLAY")
    r.name:SetFontObject(FT.line)
    S.Color(r.name, C.objText)
    r.name:SetJustifyH("LEFT")
    r.name:SetWidth(70)
    r.bar = S.Bar(f, 8)
    r.label = f:CreateFontString(nil, "OVERLAY")
    r.label:SetFontObject(FT.line)
    S.Color(r.label, C.objSub)
    r.label:SetJustifyH("RIGHT")
    r.label:SetWidth(40)
    f.vault[i] = r
  end

  -- Section toggles (Next / Great Vault)
  local function Toggle(key, label)
    local tb = CreateFrame("Button", nil, f)
    tb:SetHeight(18)
    tb.text = tb:CreateFontString(nil, "OVERLAY")
    tb.text:SetFontObject(FT.cur)
    S.Color(tb.text, C.gold)
    tb.text:SetPoint("LEFT", tb, "LEFT", 0, 0)
    tb.label = label
    tb:SetScript("OnClick", function()
      local c = DB()
      if c then
        local cur = c[key]
        if cur == nil then cur = (key == "showNext") end
        c[key] = not cur
      end
      PT:Refresh(true)
    end)
    tb:SetScript("OnEnter", function(b) S.Color(b.text, C.goldHi) end)
    tb:SetScript("OnLeave", function(b) S.Color(b.text, C.gold) end)
    return tb
  end
  f.nextToggle = Toggle("showNext", "Next")
  f.vaultToggle = Toggle("showVault", "Great Vault")

  f.hint = f:CreateFontString(nil, "OVERLAY")
  f.hint:SetFontObject(FT.small)
  S.Color(f.hint, C.objHint)
  f.hint:SetJustifyH("LEFT")
  f.hint:SetWordWrap(false)
  f.hint:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, PAD)
  f.hint:SetText("Click: details \194\183 Right-click: options")

  -- resizing (corner grip; hidden when locked)
  f:SetResizable(true)
  if f.SetResizeBounds then
    f:SetResizeBounds(MIN_W, MIN_H, MAX_W, MAX_H)
  else
    if f.SetMinResize then f:SetMinResize(MIN_W, MIN_H) end
    if f.SetMaxResize then f:SetMaxResize(MAX_W, MAX_H) end
  end
  f:SetSize((cfg and cfg.w) or WIDTH, (cfg and cfg.h) or DEFAULT_H)
  local grip = CreateFrame("Button", nil, f)
  grip:SetSize(14, 14)
  grip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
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
  self:ApplyHover()
end

---------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------
function PT:AfterAct()
  self:Refresh(true)
  if ns.UI and ns.UI.Refresh then pcall(ns.UI.Refresh, ns.UI) end
end

function PT:Skip()
  local cur = self.current
  if not (cur and cur.task and GS.TaskSkip) then return end
  local id = cur.task.id
  pcall(GS.TaskSkip, GS, id)
  self:NoteSkip(id, cur.task.title)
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

function PT:BlockClick(b, button)
  local t = b.task
  if not t then return end
  local UI = ns.UI
  if button == "RightButton" then
    if UI and UI.TaskMenu then UI:TaskMenu(b, t) elseif b.current then self:Skip() end
    return
  end
  if UI and UI.ShowTaskInfo then UI:ShowTaskInfo(t)
  elseif UI and UI.Open then UI:Open("plan") end
end

-- Called by the shared task menu so undo works for skips made anywhere.
function PT:NoteSkip(id, title)
  self.lastSkipId, self.lastSkipTitle = id, title
  local stamp = GetTime()
  self.lastSkipAt = stamp
  C_Timer.After(UNDO_SECS + 0.5, function()
    if PT.lastSkipAt == stamp then PT.lastSkipId = nil; PT:Refresh(true) end
  end)
end

---------------------------------------------------------------------------
-- Task blocks
---------------------------------------------------------------------------
function PT:Block(i)
  local f = self.frame
  local b = f.blocks[i]
  if b then return b end
  b = CreateFrame("Button", nil, f)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:EnableMouseWheel(true)
  b:SetScript("OnMouseWheel", Wheel)
  b:SetScript("OnClick", function(self, button) PT:BlockClick(self, button) end)
  b.title = b:CreateFontString(nil, "OVERLAY")
  b.title:SetJustifyH("LEFT")
  b.lines = {}
  for k = 1, 3 do
    local l = b:CreateFontString(nil, "OVERLAY")
    l:SetFontObject(FT.line)
    S.Color(l, C.objText)
    l:SetJustifyH("LEFT")
    b.lines[k] = l
  end
  -- waypoint pin (current task only)
  if i == 1 then
    local w = CreateFrame("Button", nil, b)
    w:SetSize(18, 18)
    w:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, 0)
    local atlas = "Waypoint-MapPin-Untracked"
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
      w.icon = w:CreateTexture(nil, "ARTWORK")
      w.icon:SetAllPoints(w)
      w.icon:SetAtlas(atlas)
    else
      w:SetWidth(34)
      w.text = w:CreateFontString(nil, "OVERLAY")
      w.text:SetFontObject(FT.small)
      S.Color(w.text, C.gold)
      w.text:SetPoint("CENTER")
      w.text:SetText("Map")
      S.Skin(w, C.bg, 4, C.border)
    end
    w:SetScript("OnClick", function() if b.task and GS.SetWaypoint then GS:SetWaypoint(b.task) end end)
    w:SetScript("OnEnter", function(btn)
      GameTooltip:SetOwner(btn, "ANCHOR_LEFT")
      GameTooltip:AddLine("Set a waypoint", 1, 1, 1)
      local way = b.task and GS.WayFor and GS:WayFor(b.task)
      if way and way.title then GameTooltip:AddLine(way.title, 0.8, 0.8, 0.8, true) end
      GameTooltip:Show()
    end)
    w:SetScript("OnLeave", GameTooltip_Hide)
    b.way = w
  end
  f.blocks[i] = b
  return b
end

-- Lays out one task block at vertical offset y; returns its height.
function PT:FillBlock(b, e, current, y, inner)
  local t = e.task
  b.task, b.current = t, current
  b:ClearAllPoints()
  b:SetPoint("TOPLEFT", self.frame, "TOPLEFT", PAD, -y)
  b:SetWidth(inner)

  local suffix = " " .. S.Code(C.objSub) .. "\194\183 " .. MinsText(t.mins)
  if e.times and e.times > 1 then suffix = suffix .. " \195\151" .. e.times end
  suffix = suffix .. "|r"
  b.title:SetFontObject(current and FT.cur or FT.task)
  S.Color(b.title, current and C.gold or C.objTask)
  local pin = false
  if b.way then
    local ok, way = pcall(function() return GS.WayFor and GS:WayFor(t) end)
    pin = current and ok and way and true or false
    b.way:SetShown(pin)
  end
  b.title:SetWidth(inner - (pin and ((b.way:GetWidth() or 18) + 6) or 0))
  b.title:SetWordWrap(true)
  MaxLines(b.title, 2)
  b.title:SetText((current and (S.glyph.arrow .. " ") or "") .. (t.title or "?") .. suffix)
  b.title:ClearAllPoints()
  b.title:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
  local h = Height(b.title) + 3

  local lines = {}
  if current then
    local steps = type(t.steps) == "table" and t.steps or nil
    if steps and #steps > 0 then
      for i = 1, min(3, #steps) do lines[#lines + 1] = steps[i] end
    elseif t.detail and t.detail ~= "" then
      lines[1] = t.detail
    end
  elseif t.detail and t.detail ~= "" then
    lines[1] = t.detail
  end
  for k, l in ipairs(b.lines) do
    local text = lines[k]
    if not text then
      l:Hide()
    else
      l:SetWidth(inner - 14)
      l:SetWordWrap(current)
      MaxLines(l, current and 2 or 1)
      l:SetText("- " .. text)
      l:ClearAllPoints()
      l:SetPoint("TOPLEFT", b, "TOPLEFT", 14, -h)
      l:Show()
      h = h + (current and Height(l) or 14) + 1
    end
  end
  b:SetHeight(h)
  b:Show()
  return h
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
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
  self.current = order[1]

  local W, H = f:GetWidth(), f:GetHeight()
  if type(W) ~= "number" or W < MIN_W then W = MIN_W end
  if type(H) ~= "number" or H < MIN_H then H = MIN_H end
  local inner = W - PAD * 2

  local budget = GS.db.budget or 60
  f.meta:SetText(fmt("%s \194\183 +%.1f", budget >= 10080 and "This week" or MinsText(budget), gain))

  for _, b in ipairs(f.blocks) do b:Hide() end
  f.empty:Hide()
  f.undo:Hide()
  f.vaultTitle:Hide()
  f.nextToggle:Hide()
  f.vaultToggle:Hide()
  for _, r in ipairs(f.vault) do r.name:Hide(); r.bar:Hide(); r.label:Hide() end

  local y = PAD + 31
  local bottom = PAD + 14 + 6 -- hint line
  local function undoLine()
    if self:UndoAvailable() then
      f.undo.text:SetText("Undo skip: " .. (self.lastSkipTitle or ""))
      f.undo.text:SetWidth(inner)
      f.undo:ClearAllPoints()
      f.undo:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
      f.undo:SetSize(inner, 16)
      f.undo:Show()
      y = y + 20
    end
  end

  if not order[1] then
    f.empty.text:SetWidth(inner)
    f.empty:ClearAllPoints()
    f.empty:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
    local h = Height(f.empty.text)
    f.empty:SetSize(inner, h)
    f.empty:Show()
    y = y + h + 8
    undoLine()
  else
    undoLine()
    local ch = self:FillBlock(self:Block(1), order[1], true, y, inner)
    y = y + ch + 8

    -- vault section is worth its space if there's room for it beside at least one next task
    local rows
    do
      local ok, res = pcall(GS.VaultGrid, GS, tasks)
      if ok and type(res) == "table" and #res > 0 then rows = res end
    end
    local cfg = DB() or {}
    local nextOpen = cfg.showNext ~= false
    local vaultOpen = cfg.showVault == true
    local function header(tb, open, extra)
      tb.text:SetText((open and S.glyph.down or S.glyph.arrow) .. " " .. tb.label .. (extra or ""))
      tb:ClearAllPoints()
      tb:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
      tb:SetSize(inner, 18)
      tb:Show()
      y = y + 20
    end
    local room = H - y - bottom
    local vaultHead = rows and room >= 20 + (order[2] and 20 or 0)
    local showVault = vaultHead and vaultOpen and room >= VAULT_H + (order[2] and 40 or 0)
    local nextRoom = room - (vaultHead and 24 or 0) - (showVault and (VAULT_H - 16) or 0)

    if order[2] then
      header(f.nextToggle, nextOpen, nextOpen and "" or fmt("  (%d)", #order - 1))
      nextRoom = nextRoom - 20
    end
    local used, shown = 0, 0
    for i = 2, nextOpen and min(#order, NEXT_MAX + 1) or 1 do
      local b = self:Block(i)
      local h = self:FillBlock(b, order[i], false, y + used, inner)
      if used + h > nextRoom then
        b:Hide()
        break
      end
      used = used + h + 8
      shown = shown + 1
    end
    y = y + used + 4

    if vaultHead then
      header(f.vaultToggle, showVault)
    end
    if showVault then
      for i = 1, 3 do
        local row, r = rows[i], f.vault[i]
        if row then
          r.name:ClearAllPoints(); r.name:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(y + 1))
          r.name:SetText(row.name or row.key)
          r.label:ClearAllPoints(); r.label:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -(y + 1))
          r.label:SetText(fmt("%d/%d", row.progress or 0, row.max or 0))
          r.bar:ClearAllPoints()
          r.bar:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + 76, -(y + 4))
          r.bar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -(PAD + 46), -(y + 4))
          local full = (row.max or 0) > 0 and (row.progress or 0) >= row.max
          r.bar:SetFillColor(full and C.green or C.gold)
          r.bar:SetValue((row.max or 0) > 0 and (row.progress or 0) / row.max or 0)
          r.name:Show(); r.label:Show(); r.bar:Show()
          y = y + 16
        end
      end
    end
  end
  -- the hint sits at the bottom edge, or under the text when long steps run past a small window
  f.hint:ClearAllPoints()
  f.hint:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, min(PAD, H - (y - 6) - 14))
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
    self:Refresh(true)
  end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
ev:RegisterEvent("WEEKLY_REWARDS_UPDATE")
pcall(ev.RegisterUnitEvent, ev, "UNIT_INVENTORY_CHANGED", "player")
ev:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:RegisterEvent("QUEST_ACCEPTED")
ev:RegisterEvent("QUEST_TURNED_IN")
ev:RegisterEvent("QUEST_REMOVED")
ev:RegisterEvent("GOSSIP_CLOSED")
ev:SetScript("OnEvent", function(_, event)
  if not GS.db then return end
  if event == "PLAYER_LOGIN" then
    local cfg = DB()
    if cfg and cfg.shown then PT:Show() end
  elseif PT.frame and PT.frame:IsShown() then
    PT:Request()
  end
end)
