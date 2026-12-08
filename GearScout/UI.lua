-- GearScout UI: sortable task list with a "minutes today" session planner.
local ADDON, ns = ...
local GS, D = ns.GS, ns.Data
local fmt = string.format

local UI = {}
ns.UI = UI

local W, H, ROW_H = 620, 500, 38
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

  -- column headers
  local function Header(text, xOff, anchor)
    local h = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    h:SetPoint(anchor, f, "TOP" .. anchor, xOff, -90)
    h:SetText(text)
    return h
  end
  Header("Task", 16, "LEFT")
  Header("Time", COL_TIME - 30, "RIGHT")
  Header("+avg ilvl", COL_GAIN - 18, "RIGHT")
  Header("per hour", COL_EFF - 18, "RIGHT")

  -- scroll list
  local sf = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 8, -104)
  sf:SetPoint("BOTTOMRIGHT", -30, 34)
  local child = CreateFrame("Frame", nil, sf)
  child:SetSize(W - 40, 10)
  sf:SetScrollChild(child)
  self.scroll, self.child, self.rows = sf, child, {}

  f.footer = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.footer:SetPoint("BOTTOMLEFT", 14, 12)
  f.footer:SetPoint("BOTTOMRIGHT", -14, 12)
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
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", GameTooltip_Hide)

  self.rows[i] = r
  return r
end

function UI:Refresh()
  if not self.frame or not self.frame:IsShown() then return end
  local db = GS.db
  local tasks = GS:BuildTasks()
  local planMins, planGain, leftover = GS:Plan(tasks, db.budget)
  GS:Sort(tasks, db.sort)

  self.frame.title:SetText(fmt("GearScout — %.1f equipped ilvl", GS.avg))
  self.budgetBox:SetText(tostring(db.budget))
  self.soloCheck:SetChecked(db.soloOnly)
  for _, b in ipairs(self.sortButtons) do
    if b.key == db.sort then b:LockHighlight() else b:UnlockHighlight() end
  end

  for i, t in ipairs(tasks) do
    local r = self:GetRow(i)
    r.task = t
    local star = t.planned and (t.planned > 1 and fmt("|cffffd100★×%d|r ", t.planned) or "|cffffd100★|r ")
      or (t.filler and "|cff66ffcc◆|r ") or ""
    r.title:SetText(star .. (CAT_COLOR[t.cat] or "") .. t.title .. "|r")
    r.detail:SetText(t.detail or "")
    r.time:SetText(MinsText(t.mins))
    r.gain:SetText(t.value > 0 and fmt("+%.2f", t.value) or "—")
    r.eff:SetText(t.value > 0 and fmt("%.2f", t.eff) or "—")
    if t.planned then r.bg:Show() else r.bg:Hide() end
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
  if cmd == "key" then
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
    print("  /gsc solo — toggle solo-only   /gsc time <minutes> — today's budget")
    print("  /gsc log — toggle discovery log   /gsc dumplog   /gsc weekly — this week's Prey/cache counts")
    return
  else
    UI:Toggle()
    return
  end
  UI:Refresh()
end
