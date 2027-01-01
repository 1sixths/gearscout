local ADDON, ns = ...

-- Talents tab: recommended builds per dungeon and boss, your own builds, and a Copy build box.
-- Same look as the Stats page (UI.lua, LayoutStats). The logic is in Talents.lua.
local GS, S, UI, T = ns.GS, ns.Style, ns.UI, ns.Talents
local C = S.C
local fmt, max = string.format, math.max

local CW, PAD = 522, 14
local BTN_W = 104
local TEXT_W = CW - PAD * 2 - BTN_W - 14
local MODES = { { "mplus", "Mythic+" }, { "raid", "Raid" }, { "delves", "Delves" } }
local DIFFS = { { 4, "Heroic" }, { 5, "Mythic" } }
local SHOW = 4 -- talents named per line before "and N more"

local WHY = {
  missing = "Recommended builds come from QFX Talent Data, a free addon.\nInstall it from CurseForge (search for \"QFX Talent Data\"), then restart WoW. You can save your own builds below without it.",
  disabled = "QFX Talent Data is installed but turned off.\nTurn it on in the AddOns list on the character screen.",
  module = "Part of QFX Talent Data is turned off or missing.\nTurn on all four QFX Talent Data entries in the AddOns list on the character screen.",
  version = "QFX Talent Data changed how it shares builds, so GearScout can't read this version yet.\nYour own builds still work.",
  empty = "QFX Talent Data didn't return anything. Try /reload, or update it.",
  nospec = "QFX Talent Data has no builds for this spec yet.",
}

local function Tip(w, title, lines)
  w:HookScript("OnEnter", function(self)
    local t, l = title, lines
    if type(title) == "function" then t, l = title(self) end
    if not t then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(t, 1, 1, 1)
    for _, x in ipairs(l or {}) do GameTooltip:AddLine(x, 0.8, 0.8, 0.8, true) end
    GameTooltip:Show()
  end)
  w:HookScript("OnLeave", GameTooltip_Hide)
end

local function At(w, parent, x, y)
  w:ClearAllPoints()
  w:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
  w:Show()
end

-- What the page shows. Starts on the spec you're playing, every session.
function UI:TalentState()
  local st = self.tal or {}
  self.tal = st
  if not st.spec then
    st.spec = T:CurrentSpec()
    local _, file = T:SpecInfo(st.spec)
    st.class = file
  end
  local m = GS.db.talentMode
  st.mode = (m == "raid" or m == "delves") and m or "mplus"
  st.diff = GS.db.talentDiff == 5 and 5 or 4
  return st
end

---------------------------------------------------------------------------
-- Copy box. Addons can't reach the clipboard, so the code is selected and the player presses Ctrl+C.
---------------------------------------------------------------------------
function UI:ShowCopy(title, code)
  local box = self.copyBox
  if not box then
    box = CreateFrame("Button", nil, self.frame) -- click outside to close
    self.copyBox = box
    box:SetAllPoints(self.frame)
    box:SetFrameStrata("FULLSCREEN_DIALOG")
    box:SetScript("OnClick", function(b) b:Hide() end)
    local shade = box:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints(box)
    shade:SetColorTexture(0, 0, 0, 0.6)
    local p = S.Panel(box, C.panel, 8, C.goldBorder)
    p:EnableMouse(true)
    p:SetSize(440, 156)
    p:SetPoint("CENTER", box, "CENTER", 0, 40)
    box.title = S.Label(p, "s14", C.text)
    box.title:SetPoint("TOPLEFT", p, "TOPLEFT", PAD, -14)
    box.title:SetWidth(440 - PAD * 2 - 30)
    box.title:SetWordWrap(false)
    local x = S.Button(p, "\195\151", "ghost", function() box:Hide() end)
    x.autoPad = nil
    x:SetSize(24, 24)
    x:SetPoint("TOPRIGHT", p, "TOPRIGHT", -10, -10)
    box.edit = S.EditBox(p, 440 - PAD * 2)
    box.edit:SetMaxLetters(0)
    box.edit:SetPoint("TOPLEFT", p, "TOPLEFT", PAD, -46)
    box.hint = S.Label(p, "s13", C.gold)
    box.hint:SetPoint("TOPLEFT", p, "TOPLEFT", PAD, -88)
    box.how = S.Label(p, "r12", C.muted)
    box.how:SetPoint("TOPLEFT", p, "TOPLEFT", PAD, -110)
    box.how:SetWidth(440 - PAD * 2)
    box.how:SetWordWrap(true)
    box.how:SetText("Then open your talents, click the loadout list, choose Import and paste with Ctrl+V.")
    local function select() box.edit:SetFocus(); box.edit:HighlightText() end
    box.Select = select
    box.edit:SetScript("OnTextChanged", function(e, user) if user then e:SetText(box.code); select() end end)
    box.edit:SetScript("OnMouseUp", select)
    box.edit:SetScript("OnEscapePressed", function() box:Hide() end)
    box.edit:SetScript("OnEnterPressed", function() box:Hide() end)
    box.edit:SetScript("OnKeyDown", function(_, key)
      if key == "C" and (IsControlKeyDown() or (IsMetaKeyDown and IsMetaKeyDown())) then
        box.hint:SetText("Copied!")
        S.Color(box.hint, C.green)
        local id = box.id
        C_Timer.After(0.8, function() if box.id == id then box:Hide() end end)
      end
    end)
    box:SetScript("OnHide", function(b) b.id = (b.id or 0) + 1; b.edit:ClearFocus() end)
  end
  box.id = (box.id or 0) + 1
  box.code = code
  box.title:SetText(title)
  box.hint:SetText("Press Ctrl+C to copy")
  S.Color(box.hint, C.gold)
  box.edit:SetText(code)
  box:Show()
  box.Select()
end

---------------------------------------------------------------------------
-- Page
---------------------------------------------------------------------------
function UI:CreateTalents()
  local root = self.frame
  local b = CreateFrame("Frame", nil, self.child)
  b:SetSize(CW, 100)
  self.talBox = b

  local p = S.Panel(b, C.panel, 8, C.border)
  b.top = p
  p:SetWidth(CW)
  p:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
  b.title = S.Label(p, "s14", C.text)
  b.title:SetText("Talent builds")
  At(b.title, p, PAD, 14)
  b.class = S.Dropdown(p, 170, root, function()
    local list = {}
    for _, c in ipairs(T:Classes()) do list[#list + 1] = { c.file, c.name } end
    return list
  end, function(file)
    local _, mine = T:SpecInfo(T:CurrentSpec())
    local specs = T:Specs(file)
    local id = file == mine and T:CurrentSpec() or specs[1] and specs[1][1]
    if id then UI.tal.class, UI.tal.spec = file, id end
    UI:Refresh()
  end)
  At(b.class, p, PAD, 40)
  b.spec = S.Dropdown(p, 170, root, function() return T:Specs(UI.tal.class) end, function(id) UI.tal.spec = id; UI:Refresh() end)
  At(b.spec, p, PAD + 178, 40)
  b.mine = S.Button(p, "My spec", "link", function() UI.tal = nil; UI:Refresh() end)
  b.mine:ClearAllPoints()
  b.mine:SetPoint("TOPRIGHT", p, "TOPRIGHT", -PAD, -43)
  b.modes, b.diffs = {}, {}
  local x = PAD
  for i, m in ipairs(MODES) do
    local c = S.Button(p, m[2], "chip", function() GS.db.talentMode = m[1]; UI.tal.place = nil; UI:Refresh() end)
    c.autoPad = nil
    c:SetSize(92, 30)
    At(c, p, x, 80)
    x = x + 98
    b.modes[i] = c
  end
  for i, d in ipairs(DIFFS) do
    local c = S.Button(p, d[2], "chip", function() GS.db.talentDiff = d[1]; UI:Refresh() end)
    c.autoPad = nil
    c:SetSize(80, 30)
    At(c, p, CW - PAD - 166 + (i - 1) * 86, 80)
    b.diffs[i] = c
  end
  b.info = S.Label(p, "r12", C.muted)
  b.info:SetWidth(CW - PAD * 2)
  b.info:SetWordWrap(true)
  At(b.info, p, PAD, 122)

  b.groups, b.entries = {}, {}

  -- your own build
  local q = S.Panel(b, C.panel, 8, C.border)
  b.own = q
  q:SetWidth(CW)
  local function Lab(text, font, color, lx, ly)
    local l = S.Label(q, font, color)
    l:SetText(text)
    At(l, q, lx, ly)
    return l
  end
  Lab("Save your own build", "s14", C.text, PAD, 14)
  Lab("For", "r12", C.muted, PAD, 42)
  Lab("Name", "r12", C.muted, PAD + 252, 42)
  b.place = S.Dropdown(q, 240, root, function() return T:SaveList(UI:TalentState().mode) end,
    function(v) UI.tal.place = v; UI:Refresh() end)
  At(b.place, q, PAD, 60)
  b.name = S.EditBox(q, CW - PAD * 2 - 252)
  b.name:SetMaxLetters(40)
  At(b.name, q, PAD + 252, 60)
  Lab("Import string", "r12", C.muted, PAD, 100)
  b.code = S.EditBox(q, CW - PAD * 2 - BTN_W - 12, function() UI:SaveTalent() end)
  b.code:SetMaxLetters(0)
  At(b.code, q, PAD, 118)
  b.save = S.Button(q, "Save", "primary", function() UI:SaveTalent() end)
  b.save.autoPad = nil
  b.save:SetSize(BTN_W, 30)
  At(b.save, q, CW - PAD - BTN_W, 118)
  b.msg = S.Label(q, "r12", C.muted)
  b.msg:SetWidth(CW - PAD * 2)
  b.msg:SetWordWrap(true)
  At(b.msg, q, PAD, 158)
end

function UI:SaveTalent()
  local b, st = self.talBox, self:TalentState()
  local key, label = st.place, nil
  for _, x in ipairs(T:SaveList(st.mode)) do if x[1] == key then label = x[2] end end
  local spec, err = T:SaveOwn(st.mode, key, label, b.name:GetText(), b.code:GetText())
  if spec then
    local name, file = T:SpecInfo(spec)
    st.spec, st.class = spec, file
    b.name:SetText("")
    b.code:SetText("")
    st.msg, st.bad = fmt("Saved for %s, %s.", name, label or "this content"), false
  else
    st.msg, st.bad = err, true
  end
  b.name:ClearFocus()
  b.code:ClearFocus()
  self:Refresh()
end

local function Group(b, i)
  local g = b.groups[i]
  if g then return g end
  g = S.Panel(b, C.panel, 8, C.border)
  g:SetWidth(CW)
  g.title = S.Label(g, "s14", C.text)
  g.places, g.lines = {}, {}
  b.groups[i] = g
  return g
end

-- One build: who it's from, what differs, and its Copy button.
local function Entry(b, i)
  local e = b.entries[i]
  if e then return e end
  e = CreateFrame("Button", nil, b)
  e:SetWidth(CW - PAD * 2)
  e.tag = S.Chip(e, "", C.green, C.greenBg)
  e.from = S.Label(e, "r12", C.muted)
  e.state = S.Label(e, "s13", C.text)
  e.talents = S.Label(e, "r12", C.sub)
  e.from:SetWordWrap(false)
  for _, l in ipairs({ e.state, e.talents }) do l:SetWidth(TEXT_W); l:SetWordWrap(true) end
  e.copy = S.Button(e, "Copy build", "primary", function() UI:ShowCopy(e.copyTitle, e.code) end)
  e.copy.autoPad = nil
  e.copy:SetSize(BTN_W, 30)
  e.del = S.Button(e, "Remove", "link", function()
    if e.sure ~= e.build then
      e.sure = e.build
      e.del:SetText("Remove?")
      return
    end
    T:RemoveOwn(e.specID, e.build)
    UI:Refresh()
  end)
  Tip(e, function()
    local d = e.diff
    if not d or #d.take + #d.drop <= SHOW then return nil end
    local lines = {}
    if #d.take > 0 then lines[#lines + 1] = "Take: " .. table.concat(d.take, ", ") end
    if #d.drop > 0 then lines[#lines + 1] = "Drop: " .. table.concat(d.drop, ", ") end
    return "All the changes", lines
  end)
  b.entries[i] = e
  return e
end

local function List(names)
  local t = {}
  for i = 1, math.min(SHOW, #names) do t[i] = names[i] end
  local s = table.concat(t, ", ")
  if #names > SHOW then s = s .. fmt(" and %d more", #names - SHOW) end
  return s
end

-- status text, colour, talent lines
local function Describe(d, mine, own)
  if d.state == "same" then return "Same as your current build", C.green, "" end
  if d.state == "outdated" then
    return "Out of date", C.muted, own and "Made before the last talent change, so the game won't import it. Save a new one."
      or "Made before the last talent change, so the game won't import it. Update QFX Talent Data."
  end
  if d.state == "bad" then return "This code can't be read", C.muted, "Part of it may be missing." end
  if d.state == "unknown" then return mine and "Your talents haven't loaded yet" or "", C.muted, "" end
  local lines = {}
  if #d.take > 0 then lines[#lines + 1] = S.Code(C.green) .. "Take|r  " .. List(d.take) end
  if #d.drop > 0 then lines[#lines + 1] = S.Code(C.muted) .. "Drop|r  " .. List(d.drop) end
  local n = fmt("%d talent%s to change", d.n, d.n == 1 and "" or "s")
  if d.newHero then
    return "Different hero talents: " .. (d.hero or "unknown"), C.purple,
      (d.n > 0 and ("Plus " .. n .. ":\n" .. table.concat(lines, "\n")) or "The rest matches your build.")
  end
  return n, C.gold, table.concat(lines, "\n")
end

local function FillEntry(e, o)
  local d = T:Compare(o.code)
  e.code, e.build, e.specID, e.diff = o.code, o.build, o.specID, d
  e.copyTitle = o.place .. (o.build and (": " .. o.build.name) or "")
  e.sure = nil
  e.tag:SetText(o.build and "Yours" or "Recommended")
  e.tag:SetColors(o.build and C.blue or C.green, o.build and C.blueBg or C.greenBg)
  At(e.tag, e, 0, 0)
  local from = o.build and o.build.name or ""
  if not o.build and o.count then
    from = (o.count == o.of and fmt("%d top player%s", o.count, o.count == 1 and "" or "s"))
      or fmt("%d of %d top players", o.count, o.of or 0)
    if o.hero then from = o.hero .. " \194\183 " .. from end
  end
  e.from:SetText(from)
  e.from:SetWidth(max(40, TEXT_W - e.tag:GetWidth() - 8))
  At(e.from, e, e.tag:GetWidth() + 8, 4)
  local state, col, talents = Describe(d, o.mine, o.build)
  local y = 28
  e.state:SetText(state)
  S.Color(e.state, col)
  e.state:SetShown(state ~= "")
  if state ~= "" then At(e.state, e, 0, y); y = y + max(16, e.state:GetStringHeight() or 0) + 3 end
  e.talents:SetText(talents)
  e.talents:SetShown(talents ~= "")
  if talents ~= "" then At(e.talents, e, 0, y); y = y + max(14, e.talents:GetStringHeight() or 0) + 3 end
  e.copy:SetDisabledLook(d.state == "outdated" or d.state == "bad")
  At(e.copy, e, CW - PAD * 2 - BTN_W, 0)
  e.del:SetShown(o.build ~= nil)
  if o.build then
    e.del:SetText("Remove")
    e.del:ClearAllPoints()
    e.del:SetPoint("TOPRIGHT", e, "TOPRIGHT", 0, -32)
    y = max(y, 56)
  end
  y = max(y, 32)
  e:SetHeight(y)
  return y
end

function UI:LayoutTalents()
  if not self.talBox then self:CreateTalents() end
  local b, st = self.talBox, self:TalentState()
  b:Show()
  local cur = T:CurrentSpec()
  local specName, file, className = T:SpecInfo(st.spec)
  local mine = st.spec ~= nil and st.spec == cur

  -- header
  b.class:SetValue(file, className or "Class")
  b.spec:SetValue(st.spec, specName or "Spec")
  b.mine:SetShown(not mine and cur ~= nil)
  for i, m in ipairs(MODES) do b.modes[i]:SetSelected(st.mode == m[1]) end
  for i, d in ipairs(DIFFS) do
    b.diffs[i]:SetShown(st.mode == "raid")
    b.diffs[i]:SetSelected(st.diff == d[1])
  end
  local builds, why = T:Builds(st.spec, st.mode == "raid" and st.diff or "mplus")
  local info
  if not st.spec then info = "Your spec hasn't loaded yet. Try again in a moment."
  elseif st.mode == "delves" then info = "No source covers Delves, so this page shows only the builds you save."
  elseif not builds then info = WHY[why] or WHY.empty
  else
    local man = T.Source:Manifest()
    info = "From top-ranked players, by QFX Talent Data"
    if man and man.season then info = info .. " \194\183 " .. tostring(man.season) end
    if man and man.date then info = info .. " \194\183 updated " .. man.date end
  end
  if st.spec and not mine then info = info .. "\nSwitch to this spec in game to see what differs from your talents." end
  b.info:SetText(info)
  local h = 122 + max(14, b.info:GetStringHeight() or 0) + 14
  b.top:SetHeight(h)
  local total = h + 12

  -- places
  local ng, ne = 0, 0
  for _, group in ipairs(T:Places(st.mode, st.spec)) do
    ng = ng + 1
    local g = Group(b, ng)
    At(g, b, 0, total)
    g.title:SetText(group.title)
    At(g.title, g, PAD, 14)
    local y = 42
    for i, it in ipairs(group.items) do
      local line, name = g.lines[i], g.places[i]
      if not name then
        line, name = S.Divider(g, C.border), S.Label(g, "s13", C.text)
        g.lines[i], g.places[i] = line, name
      end
      line:ClearAllPoints()
      line:SetPoint("TOPLEFT", g, "TOPLEFT", PAD, -y)
      line:SetPoint("TOPRIGHT", g, "TOPRIGHT", -PAD, -y)
      line:Show()
      y = y + 12
      name:SetText(it.name)
      At(name, g, PAD, y)
      y = y + 24
      local any = false
      local function add(o)
        ne, any = ne + 1, true
        local e = Entry(b, ne)
        o.place, o.specID, o.mine = it.name, st.spec, mine
        e:SetParent(g)
        At(e, g, PAD, y)
        y = y + FillEntry(e, o) + 10
      end
      for _, own in ipairs(T:Own(st.spec, it.key)) do add({ code = own.code, build = own }) end
      local r = st.mode ~= "delves" and builds and builds[it.key]
      if r then add({ code = r.code, count = r.count, of = r.of, hero = r.hero }) end
      g.none = g.none or {}
      local none = g.none[i]
      if not none then none = S.Label(g, "r12", C.muted); g.none[i] = none end
      none:SetShown(not any)
      if not any then
        none:SetText((builds and st.mode ~= "delves" and it.key:sub(1, 4) ~= "all:") and "No recommended build yet." or "No build saved.")
        At(none, g, PAD, y - 2)
        y = y + 22
      end
    end
    for i = #group.items + 1, #g.places do
      g.places[i]:Hide(); g.lines[i]:Hide()
      if g.none and g.none[i] then g.none[i]:Hide() end
    end
    y = y + 4
    g:SetHeight(y)
    total = total + y + 12
  end
  for i = ng + 1, #b.groups do b.groups[i]:Hide() end
  for i = ne + 1, #b.entries do b.entries[i]:Hide() end

  -- your own build
  local list, ok = T:SaveList(st.mode), nil
  for _, x in ipairs(list) do if x[1] == st.place then ok = x end end
  ok = ok or list[1]
  st.place = ok[1]
  b.place:SetValue(ok[1], ok[2])
  At(b.own, b, 0, total)
  b.msg:SetText(st.msg or "Paste a code from a guide, or export one from your talent window. The spec is read from the code.")
  S.Color(b.msg, st.msg and (st.bad and S.Hex("ff8f6b") or C.green) or C.muted)
  local oh = 158 + max(14, b.msg:GetStringHeight() or 0) + 14
  b.own:SetHeight(oh)
  self:Place(b, total + oh, 8)
end
