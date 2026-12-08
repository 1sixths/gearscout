-- GearScout UI: sortable task list with a "minutes today" session planner.
local ADDON, ns = ...
local GS, D = ns.GS, ns.Data
local fmt = string.format

local UI = {}
ns.UI = UI

local W, H, ROW_H = 620, 530, 38
local COL_TIME, COL_GAIN, COL_EFF = -150, -88, -16

local SORT_BUTTONS = {
  { key = "recommended", label = "Recommended" },
  { key = "time",        label = "Time" },
  { key = "upgrade",     label = "Biggest upgrade" },
  { key = "efficiency",  label = "Upgrade / hour" },
}

local CAT_COLOR = {
  vault = "|cffa335ee", prereq = "|cffffd100", loot = "|cffffffff", blocked = "|cff808080",
}

local ROLE_LABEL = { TANK = "Tank", HEALER = "Healer", DAMAGER = "DPS" }

-- Ensure the UI-owned SavedVariables keys exist (safe to call repeatedly).
function UI:EnsureDefaults()
  local db = GS.db
  if not db then return end
  if type(db.minimap) ~= "table" then db.minimap = { hide = false, angle = 220 } end
  if db.minimap.hide == nil then db.minimap.hide = false end
  if db.minimap.angle == nil then db.minimap.angle = 220 end
  if db.showHidden == nil then db.showHidden = false end
  if db.dungeonRole == nil then db.dungeonRole = "auto" end
end

-- Options for the dungeon-role cycle button: auto first, then each role the class can fill.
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
  m = math.floor(m + 0.5)
  if m >= 60 then return fmt("%dh %02dm", math.floor(m / 60), m % 60) end
  return m .. "m"
end

function UI:Create()
  local f = CreateFrame("Frame", "GearScoutFrame", UIParent, "BasicFrameTemplateWithInset")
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

  f.title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  f.title:SetPoint("TOP", 0, -6)

  -- sort buttons
  self.sortButtons = {}
  local x = 12
  for _, s in ipairs(SORT_BUTTONS) do
    local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    b:SetSize(s.key == "recommended" and 110 or 124, 22)
    if s.key == "time" then b:SetWidth(70) end
    b:SetPoint("TOPLEFT", x, -30)
    b:SetText(s.label)
    b:SetScript("OnClick", function()
      GS.db.sort = s.key
      UI:Refresh()
    end)
    b.key = s.key
    x = x + b:GetWidth() + 4
    self.sortButtons[#self.sortButtons + 1] = b
  end

  -- time budget + plan
  local lbl = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  lbl:SetPoint("TOPLEFT", 14, -62)
  lbl:SetText("Minutes I have today:")
  local eb = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
  eb:SetSize(44, 20)
  eb:SetPoint("LEFT", lbl, "RIGHT", 10, 0)
  eb:SetAutoFocus(false)
  eb:SetNumeric(true)
  eb:SetMaxLetters(4)
  eb:SetScript("OnEnterPressed", function(e)
    GS.db.budget = tonumber(e:GetText()) or GS.db.budget
    e:ClearFocus()
    UI:Refresh()
  end)
  eb:SetScript("OnEscapePressed", function(e) e:ClearFocus() end)
  self.budgetBox = eb

  local plan = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  plan:SetSize(80, 22)
  plan:SetPoint("LEFT", eb, "RIGHT", 8, 0)
  plan:SetText("Plan it")
  plan:SetScript("OnClick", function()
    GS.db.budget = tonumber(eb:GetText()) or GS.db.budget
    eb:ClearFocus()
    UI:Refresh()
  end)

  local solo = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
  solo:SetSize(24, 24)
  solo:SetPoint("LEFT", plan, "RIGHT", 16, 0)
  solo:SetScript("OnClick", function(c)
    GS.db.soloOnly = c:GetChecked() and true or false
    UI:Refresh()
  end)
  local soloText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  soloText:SetPoint("LEFT", solo, "RIGHT", 2, 0)
  soloText:SetText("Solo content only")
  self.soloCheck = solo

  -- second control row: minimap, hidden tasks, dungeon role, tracker
  local function Check(text, x, onClick)
    local c = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    c:SetSize(24, 24)
    c:SetPoint("TOPLEFT", x, -86)
    c:SetScript("OnClick", onClick)
    local fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("LEFT", c, "RIGHT", 2, 0)
    fs:SetText(text)
    return c, fs
  end
  local mm, mmText = Check("Minimap button", 10, function(c)
    UI:EnsureDefaults()
    GS.db.minimap.hide = not c:GetChecked()
    if ns.Minimap and ns.Minimap.Update then ns.Minimap:Update() end
  end)
  self.minimapCheck = mm
  local hid = Check("Show hidden tasks", 128, function(c)
    GS.db.showHidden = c:GetChecked() and true or false
    UI:Refresh()
  end)
  self.hiddenCheck = hid

  local roleLbl = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  roleLbl:SetPoint("TOPLEFT", 270, -91)
  roleLbl:SetText("Dungeon role:")
  local role = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  role:SetSize(130, 22)
  role:SetPoint("LEFT", roleLbl, "RIGHT", 6, 0)
  role:SetScript("OnClick", function()
    UI:EnsureDefaults()
    local opts = UI:RoleOptions()
    local cur = 1
    for i, o in ipairs(opts) do if o == GS.db.dungeonRole then cur = i end end
    GS.db.dungeonRole = opts[(cur % #opts) + 1]
    UI:Refresh()
  end)
  role:SetScript("OnEnter", function(b)
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Dungeon role", 1, 1, 1)
    GameTooltip:AddLine("Click to cycle: Auto, then each role your class can fill.", 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  role:SetScript("OnLeave", GameTooltip_Hide)
  self.roleButton = role

  local trk = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  trk:SetSize(80, 22)
  trk:SetPoint("TOPRIGHT", -14, -87)
  trk:SetText("Tracker")
  trk:SetScript("OnClick", function()
    if ns.PlanTracker and ns.PlanTracker.Toggle then ns.PlanTracker:Toggle() end
  end)

  -- column headers
  local function Header(text, xOff, anchor)
    local h = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    h:SetPoint(anchor, f, "TOP" .. anchor, xOff, -116)
    h:SetText(text)
    return h
  end
  Header("Task", 16, "LEFT")
  Header("Time", COL_TIME - 30, "RIGHT")
  Header("+avg ilvl", COL_GAIN - 18, "RIGHT")
  Header("per hour", COL_EFF - 18, "RIGHT")

  -- scroll list
  local sf = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 8, -130)
  sf:SetPoint("BOTTOMRIGHT", -30, 34)
  local child = CreateFrame("Frame", nil, sf)
  child:SetSize(W - 40, 10)
  sf:SetScrollChild(child)
  self.scroll, self.child, self.rows = sf, child, {}

  f.footer = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.footer:SetPoint("BOTTOMLEFT", 14, 12)
  f.footer:SetPoint("BOTTOMRIGHT", -150, 12)

  -- Testing log: same setting as /gsc log, saved between sessions.
  local lg = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
  lg:SetSize(22, 22)
  lg:SetPoint("BOTTOMRIGHT", -112, 6)
  lg:SetScript("OnClick", function(c)
    if ns.Tracker and ns.Tracker.SetLogging then ns.Tracker:SetLogging(c:GetChecked() and true or false) end
  end)
  lg:SetScript("OnEnter", function(b)
    GameTooltip:SetOwner(b, "ANCHOR_TOPRIGHT")
    GameTooltip:AddLine("Testing log", 1, 1, 1)
    GameTooltip:AddLine("Records quests and loot so Sam can improve GearScout. Safe to leave on; it stays on until you untick it. Send it with Sixths Scout Helper, option 4.", 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  lg:SetScript("OnLeave", GameTooltip_Hide)
  local lgText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  lgText:SetPoint("LEFT", lg, "RIGHT", 1, 0)
  lgText:SetText("Testing log")
  self.logCheck = lg
  f.footer:SetJustifyH("LEFT")

  f:SetScript("OnShow", function() UI:Refresh() end)
end

function UI:GetRow(i)
  local r = self.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, self.child)
  r:SetHeight(ROW_H)
  r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
  r:SetPoint("RIGHT", self.child, "RIGHT", 0, 0)
  r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")

  r.bg = r:CreateTexture(nil, "BACKGROUND")
  r.bg:SetAllPoints()
  r.bg:SetColorTexture(1, 0.82, 0, 0.08)

  r.title = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  r.title:SetPoint("TOPLEFT", 8, -4)
  r.title:SetPoint("RIGHT", r, "RIGHT", -190, 0)
  r.title:SetJustifyH("LEFT")
  r.title:SetWordWrap(false)

  r.detail = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  r.detail:SetPoint("TOPLEFT", 8, -20)
  r.detail:SetPoint("RIGHT", r, "RIGHT", -190, 0)
  r.detail:SetJustifyH("LEFT")
  r.detail:SetWordWrap(false)

  local function Col(x)
    local fs = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetPoint("RIGHT", r, "RIGHT", x, 0)
    fs:SetJustifyH("RIGHT")
    return fs
  end
  r.time, r.gain, r.eff = Col(COL_TIME), Col(COL_GAIN), Col(COL_EFF)

  r:SetScript("OnEnter", function(row)
    local t = row.task
    if not t then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:AddLine(t.title, 1, 1, 1)
    GameTooltip:AddLine(t.detail, 0.8, 0.8, 0.8, true)
    if t.hidden and t.reason then GameTooltip:AddLine("Hidden: " .. t.reason, 1, 0.6, 0.3, true) end
    if type(t.steps) == "table" and #t.steps > 0 then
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
    if t.approx then GameTooltip:AddLine("Item levels approximate — verify in game.", 1, 0.4, 0.4, true) end
    if not t.hidden then GameTooltip:AddLine("Right-click: skip / restore", 0.6, 0.6, 0.6) end
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", GameTooltip_Hide)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r:SetScript("OnClick", function(row, button)
    local t = row.task
    if button ~= "RightButton" or not t or t.hidden then return end
    if t.skipped then
      if GS.TaskUnskip then GS:TaskUnskip(t.id) end
    elseif GS.TaskSkip then
      GS:TaskSkip(t.id)
    end
    UI:Refresh()
    GameTooltip:Hide()
  end)

  self.rows[i] = r
  return r
end

function UI:Refresh()
  if not self.frame or not self.frame:IsShown() then return end
  local db = GS.db
  self:EnsureDefaults()
  local tasks = GS:BuildTasks()
  local planMins, planGain, leftover = GS:Plan(tasks, db.budget)
  GS:Sort(tasks, db.sort)
  -- stable partition: hidden tasks go last regardless of sort mode
  do
    local vis, skp, hid = {}, {}, {}
    for _, t in ipairs(tasks) do
      if t.hidden then
        if db.showHidden then hid[#hid + 1] = t end
      elseif t.skipped then
        skp[#skp + 1] = t
      else
        vis[#vis + 1] = t
      end
    end
    for _, t in ipairs(skp) do vis[#vis + 1] = t end
    for _, t in ipairs(hid) do vis[#vis + 1] = t end
    tasks = vis
  end

  self.frame.title:SetText(fmt("GearScout — %.1f equipped ilvl", GS.avg))
  self.budgetBox:SetText(tostring(db.budget))
  self.soloCheck:SetChecked(db.soloOnly)
  self.minimapCheck:SetChecked(not db.minimap.hide)
  self.hiddenCheck:SetChecked(db.showHidden)
  if self.logCheck then
    self.logCheck:SetChecked(ns.Tracker and ns.Tracker.IsLogging and ns.Tracker:IsLogging() or false)
  end
  do
    local opts, valid = self:RoleOptions(), false
    for _, o in ipairs(opts) do if o == db.dungeonRole then valid = true end end
    self.roleButton:SetText(RoleText(valid and db.dungeonRole or "auto"))
  end
  for _, b in ipairs(self.sortButtons) do
    if b.key == db.sort then b:LockHighlight() else b:UnlockHighlight() end
  end

  for i, t in ipairs(tasks) do
    local r = self:GetRow(i)
    r.task = t
    local star = (not t.hidden) and t.planned and (t.planned > 1 and fmt("|cffffd100★×%d|r ", t.planned) or "|cffffd100★|r ")
      or (t.filler and "|cff66ffcc◆|r ") or ""
    if t.hidden then
      r.title:SetText("|cff808080" .. t.title .. "|r")
      r.detail:SetText(t.reason or t.detail or "")
      r.time:SetText("|cff808080" .. MinsText(t.mins) .. "|r")
      r.gain:SetText("|cff808080—|r")
      r.eff:SetText("|cff808080—|r")
      r.bg:Hide()
    elseif t.skipped then
      r.title:SetText("|cff808080" .. t.title .. " (skipped)|r")
      r.detail:SetText(t.detail or "")
      r.time:SetText("|cff808080" .. MinsText(t.mins) .. "|r")
      r.gain:SetText("|cff808080" .. (t.value > 0 and fmt("+%.2f", t.value) or "—") .. "|r")
      r.eff:SetText("|cff808080" .. (t.value > 0 and fmt("%.2f", t.eff) or "—") .. "|r")
      r.bg:Hide()
    else
      r.title:SetText(star .. (CAT_COLOR[t.cat] or "") .. t.title .. "|r")
      r.detail:SetText(t.detail or "")
      r.time:SetText(MinsText(t.mins))
      r.gain:SetText(t.value > 0 and fmt("+%.2f", t.value) or "—")
      r.eff:SetText(t.value > 0 and fmt("%.2f", t.eff) or "—")
      if t.planned then r.bg:Show() else r.bg:Hide() end
    end
    r:Show()
  end
  for i = #tasks + 1, #self.rows do self.rows[i]:Hide(); self.rows[i].task = nil end
  self.child:SetHeight(math.max(10, #tasks * ROW_H))

  local keyText = GS.keys.found
    and fmt("Keys: %d (+%d shards, %d shard room)", GS.keys.keys, GS.keys.shards, GS.keys.shardRoom)
    or "Keys: currency not found (open your currency tab once)"
  local extra = (leftover or 0) >= 5 and fmt("  |cff66ffcc◆ %s spare: crest filler|r", MinsText(leftover)) or ""
  self.frame.footer:SetText(fmt("|cffffd100★ Plan:|r %s for +%.2f avg ilvl%s    %s    |cff808080%s|r",
    MinsText(planMins), planGain, extra, keyText, D.season))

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
    print("|cffffd100GearScout:|r plan tracker reset (scale 1, centered)")
    return
  elseif cmd == "minimap" then
    UI:EnsureDefaults()
    db.minimap.hide = not db.minimap.hide
    if ns.Minimap and ns.Minimap.Update then ns.Minimap:Update() end
    print("|cffffd100GearScout:|r minimap button " .. (db.minimap.hide and "hidden" or "shown"))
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
    print("  /gsc slack <n> — suggest content n ilvls below its usual level   /gsc resetweek — clear progress/skips")
    print("  /gsc log — toggle discovery log   /gsc dumplog   /gsc weekly — this week's Prey/cache counts")
    return
  else
    UI:Toggle()
    return
  end
  UI:Refresh()
end
