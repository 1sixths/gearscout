-- GearScout help and task actions: "What is this?" text, the right-click task menu, the task
-- details popup ("More info"), and the "?" guide.
local ADDON, ns = ...
local GS, UI, S = ns.GS, ns.UI, ns.Style
local C = S.C
local fmt = string.format

---------------------------------------------------------------------------
-- Help lookup
---------------------------------------------------------------------------
function GS:HelpFor(t)
  local H = ns.HelpData
  if not H or not t then return nil end
  local id = t.id or ""
  local tasks = H.tasks or {}
  if tasks[id] then return tasks[id] end
  local best, bestLen
  for key, h in pairs(tasks) do
    if #key > 0 and id:sub(1, #key) == key and (not bestLen or #key > bestLen) then best, bestLen = h, #key end
  end
  if best then return best end
  -- vault tasks name the activity in their title ("2x Ritual Site T5")
  for key, h in pairs(H.topics or {}) do
    if (t.title or ""):find(key, 1, true) then return h end
  end
end

---------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------
local function DoNow(t)
  GS.db.pinned = t.id
  if GS.TaskUnskip then GS:TaskUnskip(t.id) end
  UI:Refresh()
  if ns.PlanTracker and ns.PlanTracker.Refresh then ns.PlanTracker:Refresh(true) end
end

local function Skip(t, kind)
  if UI.SkipTask then UI:SkipTask(t, kind) else GS:TaskSkip(t.id, kind, t.title); UI:Refresh() end
  local PT = ns.PlanTracker
  if kind ~= "never" and PT and PT.NoteSkip then PT:NoteSkip(t.id, t.title) end
  if PT and PT.Refresh then PT:Refresh(true) end
end

local function Restore(t)
  if GS.TaskUnskip then GS:TaskUnskip(t.id) end
  UI:Refresh()
end

-- Right-click menu, same everywhere (planner rows, tracker tasks).
function UI:TaskMenu(owner, t)
  if not t then return end
  local restorable = t.skipped or t.never
  local items = {}
  if not t.hidden then items[#items + 1] = { "Do this now", function() DoNow(t) end } end
  if GS.WayFor and GS.SetWaypoint and GS:WayFor(t) then
    items[#items + 1] = { "Set waypoint", function() GS:SetWaypoint(t) end }
  end
  if restorable then
    items[#items + 1] = { "Restore", function() Restore(t) end }
  elseif not t.hidden then
    items[#items + 1] = { "Skip for now", function() Skip(t, "now") end }
    items[#items + 1] = { "Skip for this week", function() Skip(t, "week") end }
  end
  items[#items + 1] = { "More info", function() UI:ShowTaskInfo(t) end }
  if not t.never then items[#items + 1] = { "Never suggest this", function() Skip(t, "never") end } end

  if MenuUtil and MenuUtil.CreateContextMenu then
    local ok = pcall(MenuUtil.CreateContextMenu, owner, function(_, root)
      if root.CreateTitle then root:CreateTitle(t.title or "Task") end
      for _, it in ipairs(items) do root:CreateButton(it[1], it[2]) end
    end)
    if ok then return end
  end
  -- Fallback without the menu API: open the details popup, which has the same buttons.
  self:ShowTaskInfo(t)
end

---------------------------------------------------------------------------
-- Task details popup
---------------------------------------------------------------------------
local POP_W = 380

local function Popup(name)
  local p = S.Panel(UIParent, C.panel, 10, C.goldBorder, name)
  p:SetWidth(POP_W)
  p:SetFrameStrata("DIALOG")
  p:SetClampedToScreen(true)
  p:EnableMouse(true)
  p:SetMovable(true)
  p:RegisterForDrag("LeftButton")
  p:SetScript("OnDragStart", p.StartMoving)
  p:SetScript("OnDragStop", p.StopMovingOrSizing)
  tinsert(UISpecialFrames, name)
  p.title = S.Label(p, "b16", C.gold)
  p.title:SetPoint("TOPLEFT", p, "TOPLEFT", 16, -14)
  p.title:SetPoint("RIGHT", p, "RIGHT", -44, 0)
  p.title:SetWordWrap(true)
  local x = S.Button(p, "\195\151", "ghost", function() p:Hide() end, 8)
  x.autoPad = nil
  x:SetSize(26, 26)
  x:SetPoint("TOPRIGHT", p, "TOPRIGHT", -10, -10)
  p.body = S.Label(p, "r12", C.text)
  p.body:SetPoint("TOPLEFT", p.title, "BOTTOMLEFT", 0, -10)
  p.body:SetWidth(POP_W - 32)
  p.body:SetJustifyH("LEFT")
  p.body:SetJustifyV("TOP")
  p.body:SetWordWrap(true)
  p.body:SetSpacing(3)
  p:Hide()
  return p
end

local function Section(lines, head, text)
  if text and text ~= "" then
    lines[#lines + 1] = S.Code(C.gold) .. head .. "|r"
    lines[#lines + 1] = text
    lines[#lines + 1] = " "
  end
end

function UI:ShowTaskInfo(t)
  if not t then return end
  local p = self.infoPopup
  if not p then
    p = Popup("GearScoutTaskInfo")
    p.buttons = {}
    local labels = { "Do this now", "Skip for now", "Skip this week", "Restore" }
    for i, lbl in ipairs(labels) do
      local b = S.Button(p, lbl, "ghost", function()
        local task = p.task
        if not task then return end
        if i == 1 then DoNow(task) elseif i == 2 then Skip(task, "now")
        elseif i == 3 then Skip(task, "week") else Restore(task) end
        p:Hide()
      end)
      b:SetHeight(28)
      p.buttons[i] = b
    end
    self.infoPopup = p
  end
  p.task = t
  p.title:SetText(t.title or "Task")

  local lines = {}
  local help = GS:HelpFor(t)
  if help then
    Section(lines, "What is this?", help.what)
    Section(lines, "Where", help.where)
    Section(lines, "Good to know", help.tip)
  end
  local why = GS.WhyText and GS:WhyText(t) or {}
  if #why > 0 then Section(lines, "Why GearScout suggests it", table.concat(why, "\n")) end
  if type(t.steps) == "table" and #t.steps > 0 then
    local st = {}
    for i, s in ipairs(t.steps) do st[#st + 1] = i .. ". " .. s end
    Section(lines, "Steps", table.concat(st, "\n"))
  end
  if t.hidden and t.reason then Section(lines, "Not suggested because", t.reason) end
  p.body:SetText(table.concat(lines, "\n"))

  -- buttons: Do this now / Skip now / Skip week, or Restore for skipped and never tasks
  local restorable = t.skipped or t.never
  local shown = {}
  for i, b in ipairs(p.buttons) do
    local on
    if i == 4 then on = restorable else on = not restorable and not t.hidden end
    b:SetShown(on and true or false)
    if on then shown[#shown + 1] = b end
  end
  local bh = 0
  if #shown > 0 then
    local gap = 8
    local w = math.floor((POP_W - 32 - gap * (#shown - 1)) / #shown)
    for i, b in ipairs(shown) do
      b.autoPad = nil
      b:SetWidth(w)
      b:ClearAllPoints()
      b:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 16 + (i - 1) * (w + gap), 14)
    end
    bh = 28 + 14
  end
  local textH = (p.body.GetStringHeight and p.body:GetStringHeight()) or 200
  local titleH = (p.title.GetStringHeight and p.title:GetStringHeight()) or 20
  p:SetHeight(math.max(140, 14 + titleH + 10 + textH + 16 + bh))
  if not p:IsShown() then
    p:ClearAllPoints()
    local anchor = (self.frame and self.frame:IsShown()) and self.frame or UIParent
    p:SetPoint("CENTER", anchor, "CENTER", 0, 40)
  end
  p:Show()
  p:Raise()
end

---------------------------------------------------------------------------
-- "?" guide
---------------------------------------------------------------------------
function UI:ToggleGuide()
  local p = self.guidePopup
  if p and p:IsShown() then p:Hide(); return end
  if not p then
    p = Popup("GearScoutGuide")
    p:SetWidth(POP_W + 40)
    p.body:SetWidth(POP_W + 8)
    p.title:SetText("How GearScout works")
    self.guidePopup = p
  end
  local lines = {}
  local H = ns.HelpData
  for _, g in ipairs((H and H.guide) or {}) do Section(lines, g.title, g.text) end
  if #lines == 0 then lines[1] = "Help text isn't loaded." end
  p.body:SetText(table.concat(lines, "\n"))
  local textH = (p.body.GetStringHeight and p.body:GetStringHeight()) or 400
  p:SetHeight(math.min(700, 14 + 24 + 10 + textH + 20))
  p:ClearAllPoints()
  local anchor = (self.frame and self.frame:IsShown()) and self.frame or UIParent
  p:SetPoint("CENTER", anchor, "CENTER", 0, 0)
  p:Show()
  p:Raise()
end
