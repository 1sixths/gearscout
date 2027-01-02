-- GearScout shared style kit: palette, Inter fonts, rounded panels, buttons, chips, bars.
-- Everything here is purely visual; there are no key bindings or global input handlers.
local ADDON, ns = ...
local S = {}
ns.Style = S

local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min
local MEDIA = "Interface\\AddOns\\GearScout\\Media\\"

---------------------------------------------------------------------------
-- Palette
---------------------------------------------------------------------------
local function hex(h)
  h = h:gsub("#", "")
  return {
    tonumber(h:sub(1, 2), 16) / 255,
    tonumber(h:sub(3, 4), 16) / 255,
    tonumber(h:sub(5, 6), 16) / 255,
  }
end
S.Hex = hex

local C = {
  bg         = hex("0b0d12"),
  panel      = hex("161a23"),
  row        = hex("12151d"),
  rowHover   = hex("1a1f2a"),
  ghost      = hex("10131a"),
  chipFill   = hex("151922"),
  border     = hex("262a33"),
  line       = hex("1f232c"),
  gold       = hex("ffd76a"),
  goldHi     = hex("fff0b8"),
  goldFill   = hex("2a2414"),
  goldHover  = hex("3a3220"),
  goldPress  = hex("1d190d"),
  goldBorder = hex("3a3424"),
  goldCard   = hex("2c2618"),
  goldCell   = hex("1c1910"),
  text       = hex("e9e6df"),
  sub        = hex("c9c6bd"),
  muted      = hex("8d8a82"),
  dim        = hex("5d5a53"),
  green      = hex("9fe39f"),
  greenBg    = hex("1f2a1f"),
  blue       = hex("a9c2ff"),
  blueBg     = hex("1d2333"),
  blue2      = hex("7fb4ff"),
  purple     = hex("c69bff"),
  purpleBg   = hex("251d33"),
  grayBg     = hex("22201a"),
  objText    = hex("f2eee4"),
  objSub     = hex("d9d3c4"),
  objTask    = hex("e9e2cc"),
  objHint    = hex("cfc8b6"),
}
S.C = C

function S.Code(c)
  return string.format("|cff%02x%02x%02x", floor(c[1] * 255 + 0.5), floor(c[2] * 255 + 0.5), floor(c[3] * 255 + 0.5))
end

function S.Color(fs, c, a)
  fs:SetTextColor(c[1], c[2], c[3], a or c[4] or 1)
end

local function TextWidth(fs)
  local ok, w = pcall(fs.GetStringWidth, fs)
  if ok and type(w) == "number" then return w end
  return 60
end
S.TextWidth = TextWidth

---------------------------------------------------------------------------
-- Fonts (Inter; falls back to the stock UI font if the files cannot be loaded)
---------------------------------------------------------------------------
local FILES = { r = "Inter-Regular.ttf", s = "Inter-SemiBold.ttf", b = "Inter-Bold.ttf" }
local WEIGHT = { regular = "r", semi = "s", bold = "b", r = "r", s = "s", b = "b" }
local cache = {}
S.F = {}
S.fontFailed = false

-- weight: "regular" | "semi" | "bold"; shadow: true for text drawn straight on the game world.
function S:Font(size, weight, shadow)
  local w = WEIGHT[weight or "regular"] or "r"
  local key = w .. size .. (shadow and "x" or "")
  if cache[key] then return cache[key] end
  local fo = CreateFont("GearScoutFont_" .. key)
  local ok, res = pcall(fo.SetFont, fo, MEDIA .. FILES[w], size, "")
  if not ok or res == false then
    S.fontFailed = true
    if GameFontNormal then pcall(fo.CopyFontObject, fo, GameFontNormal) end
    pcall(fo.SetFont, fo, STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "")
  end
  if shadow then
    pcall(fo.SetShadowOffset, fo, 1, -1)
    pcall(fo.SetShadowColor, fo, 0, 0, 0, 0.9)
  end
  cache[key] = fo
  return fo
end

for _, size in ipairs({ 11, 12, 13, 14, 16, 20 }) do
  for _, w in ipairs({ "r", "s", "b" }) do
    S.F[w .. size] = S:Font(size, w)
  end
end

-- Glyphs that Inter has; plain ASCII if we fell back to the stock font.
S.glyph = {
  arrow = S.fontFailed and ">" or "\226\150\182", -- U+25B6
  down = S.fontFailed and "v" or "\226\150\188", -- U+25BC (Inter has no U+25BE or U+25B8)
  check = S.fontFailed and "x" or "\226\156\147", -- U+2713
}

local function Font(f)
  if type(f) == "string" then return S.F[f] or S.F.r12 end
  return f or S.F.r12
end

---------------------------------------------------------------------------
-- Rounded textures
---------------------------------------------------------------------------
local function Round(tex, radius)
  local r = (radius or 8) > 5 and 8 or 4
  tex:SetTexture(MEDIA .. (r == 8 and "Round8.tga" or "Round4.tga"))
  local ok = false
  if Enum and Enum.UITextureSliceMode and tex.SetTextureSliceMargins and tex.SetTextureSliceMode then
    ok = pcall(function()
      tex:SetTextureSliceMargins(r, r, r, r)
      tex:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
    end)
  end
  tex._plain = not ok -- no slice API: paint flat squares instead
end

local function Paint(tex, c, a)
  a = a or c[4] or 1
  if tex._plain then
    tex:SetColorTexture(c[1], c[2], c[3], a)
  else
    tex:SetVertexColor(c[1], c[2], c[3], a)
  end
end
S.Paint = Paint

-- Adds a rounded fill + optional 1px border to any frame. Adds frame:SetFill / frame:SetBorder.
function S.Skin(frame, fill, radius, border)
  local b = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
  b:SetAllPoints(frame)
  Round(b, radius)
  local f = frame:CreateTexture(nil, "BACKGROUND", nil, 0)
  Round(f, radius)
  frame._skinBorder, frame._skinFill = b, f
  local function layout()
    f:ClearAllPoints()
    if frame._hasBorder then
      f:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
      f:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
    else
      f:SetAllPoints(frame)
    end
  end
  function frame:SetFill(c, a) Paint(f, c, a) end
  function frame:SetBorder(c, a)
    if c then
      frame._hasBorder = true
      b:Show()
      Paint(b, c, a)
    else
      frame._hasBorder = false
      b:Hide()
    end
    layout()
  end
  frame:SetBorder(border)
  frame:SetFill(fill or C.panel)
  return frame
end

function S.Panel(parent, color, radius, borderColor, name)
  local f = CreateFrame("Frame", name, parent)
  S.Skin(f, color or C.panel, radius or 8, borderColor)
  return f
end

function S.Label(parent, font, color)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Font(font))
  S.Color(fs, color or C.text)
  fs:SetJustifyH("LEFT")
  return fs
end

function S.Divider(parent, color, alpha)
  local t = parent:CreateTexture(nil, "ARTWORK")
  local c = color or C.line
  t:SetColorTexture(c[1], c[2], c[3], alpha or c[4] or 1)
  t:SetHeight(1)
  return t
end

---------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------
local SEL = { fill = C.goldFill, border = C.goldBorder, fg = C.gold, hover = C.goldHover }
local KINDS = {
  primary = { fill = C.goldFill, border = C.goldBorder, fg = C.gold, hover = C.goldHover, press = C.goldPress,
    font = "s13", pad = 16, h = 34 },
  ghost = { fill = C.ghost, border = C.border, fg = C.sub, hover = C.rowHover, press = C.bg,
    font = "r13", pad = 14, h = 34, sel = SEL },
  chip = { fill = C.chipFill, border = C.border, fg = C.sub, hover = hex("1c2230"), press = hex("0f1218"),
    font = "r13", selFont = "s13", h = 32, sel = SEL },
  tip = { fill = C.row, border = nil, fg = C.sub, hover = C.rowHover, press = C.bg,
    font = "r12", left = true, h = 34, sel = SEL },
  drop = { fill = C.ghost, border = C.border, fg = C.text, hover = C.rowHover, press = C.bg,
    font = "r13", left = true, h = 30 },
  tab = { skin = false, fg = C.muted, hoverFg = C.text, font = "r13", selFont = "s13", pad = 14, h = 34,
    underline = true, sel = { fg = C.gold } },
  link = { skin = false, fg = C.gold, hoverFg = C.goldHi, font = "r13", pad = 2, h = 24 },
}
S.KINDS = KINDS

local function Apply(b)
  local k = KINDS[b.kind]
  local sel = b.selected and k.sel
  local fill, border, fg = k.fill, k.border, k.fg
  if sel then
    fill, border, fg = sel.fill or fill, sel.border or border, sel.fg or fg
  end
  if b.disabled then
    fg = C.dim
  elseif b.pressed then
    fill = k.press or fill
  elseif b.hovered then
    fill = (sel and sel.hover) or k.hover or fill
    fg = (sel and sel.fg) or k.hoverFg or fg
  end
  if b._skinned then
    if fill then b:SetFill(fill) else b:SetFill(C.bg, 0) end
    b:SetBorder(border)
  end
  S.Color(b.text, fg)
  b.text:SetFontObject(Font((sel and k.selFont) or k.font))
  if b.underline then b.underline:SetShown(b.selected and true or false) end
end

-- kind: "primary" | "ghost" | "chip" (plus "tip", "tab", "link" used by the windows)
function S.Button(parent, text, kind, onClick, radius)
  kind = KINDS[kind] and kind or "ghost"
  local k = KINDS[kind]
  local b = CreateFrame("Button", nil, parent)
  b.kind, b.onClick = kind, onClick
  b:SetHeight(k.h or 30)
  if k.skin ~= false then
    S.Skin(b, k.fill, radius or 8, k.border)
    b._skinned = true
  end
  b.text = b:CreateFontString(nil, "OVERLAY")
  b.text:SetFontObject(Font(k.font))
  if k.left then
    b.text:SetPoint("LEFT", b, "LEFT", 12, 0)
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(false)
  else
    b.text:SetPoint("CENTER", b, "CENTER", 0, 0)
  end
  if k.underline then
    local u = b:CreateTexture(nil, "OVERLAY")
    u:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 1)
    u:SetHeight(2)
    u:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
    u:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
    u:Hide()
    b.underline = u
  end
  b.autoPad = k.pad

  function b:SetText(t)
    self.text:SetText(t or "")
    if self.autoPad then self:FitWidth(self.autoPad) end
  end
  function b:GetText() return self.text:GetText() end
  function b:FitWidth(pad)
    self:SetWidth(ceil(TextWidth(self.text)) + (pad or 14) * 2)
  end
  function b:SetSelected(v)
    v = v and true or false
    if self.selected ~= v then self.selected = v; Apply(self) end
  end
  function b:SetDisabledLook(v)
    self.disabled = v and true or false
    Apply(self)
  end

  b:SetScript("OnClick", function(self, btn)
    if self.disabled then return end
    if self.onClick then self.onClick(self, btn) end
  end)
  b:HookScript("OnEnter", function(self) self.hovered = true; Apply(self) end)
  b:HookScript("OnLeave", function(self) self.hovered, self.pressed = false, false; Apply(self) end)
  b:HookScript("OnMouseDown", function(self) self.pressed = true; Apply(self) end)
  b:HookScript("OnMouseUp", function(self) self.pressed = false; Apply(self) end)

  b:SetText(text)
  Apply(b)
  return b
end

---------------------------------------------------------------------------
-- Chip: small non-interactive pill
---------------------------------------------------------------------------
function S.Chip(parent, text, fg, bg)
  local c = CreateFrame("Frame", nil, parent)
  c:SetHeight(22)
  S.Skin(c, bg or C.grayBg, 4, nil)
  c.text = S.Label(c, "r12", fg or C.sub)
  c.text:SetPoint("CENTER", c, "CENTER", 0, 0)
  function c:SetText(t)
    self.text:SetText(t or "")
    self:SetWidth(ceil(TextWidth(self.text)) + 16)
  end
  function c:SetColors(f, b2)
    S.Color(self.text, f or C.sub)
    self:SetFill(b2 or C.grayBg)
  end
  c:SetText(text)
  return c
end

---------------------------------------------------------------------------
-- Bar: thin progress bar, :SetValue(0-1)
---------------------------------------------------------------------------
function S.Bar(parent, height)
  local b = CreateFrame("Frame", nil, parent)
  b:SetHeight(height or 8)
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints(b)
  Round(b.bg, 4)
  Paint(b.bg, { 0, 0, 0 }, 0.55)
  b.fill = b:CreateTexture(nil, "ARTWORK")
  b.fill:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
  b.fill:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
  b.fill:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 1)
  b.value = 0
  function b:Layout()
    local w = self:GetWidth()
    if type(w) ~= "number" then w = 0 end
    if self.value <= 0 or w <= 0 then
      self.fill:Hide()
    else
      self.fill:Show()
      self.fill:SetWidth(max(1, w * self.value))
    end
  end
  function b:SetValue(v)
    self.value = max(0, min(1, tonumber(v) or 0))
    self:Layout()
  end
  function b:SetFillColor(c) self.fill:SetColorTexture(c[1], c[2], c[3], 1) end
  b:SetScript("OnSizeChanged", function(self) self:Layout() end)
  return b
end

---------------------------------------------------------------------------
-- Checkbox with label; :SetChecked / :GetChecked; onClick(self) after the toggle
---------------------------------------------------------------------------
-- Pick-one list under a button. items = { { value, text } }; click outside or scroll to close.
local menu
function S.CloseMenu() if menu then menu:Hide() end end
function S.OpenMenu(owner, root, items, current, onPick)
  if menu and menu:IsShown() and menu.owner == owner then menu:Hide() return end
  if not menu then
    menu = CreateFrame("Button", nil, root) -- the click catcher; the list sits on it
    menu:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    menu:SetScript("OnClick", function(self) self:Hide() end)
    menu:EnableMouseWheel(true)
    menu:SetScript("OnMouseWheel", function(self) self:Hide() end)
    menu.list = S.Panel(menu, C.panel, 8, C.goldBorder)
    menu.list:EnableMouse(true)
    menu.rows = {}
  end
  menu.owner = owner
  menu:SetParent(root)
  menu:ClearAllPoints()
  menu:SetAllPoints(UIParent)
  menu:SetFrameStrata("FULLSCREEN_DIALOG")
  local w = max(owner:GetWidth(), 60)
  for i, it in ipairs(items) do
    local b = menu.rows[i]
    if not b then
      b = S.Button(menu.list, "", "tip", nil, 6)
      b:SetHeight(26)
      menu.rows[i] = b
    end
    b:SetText(it[2])
    b:SetSelected(it[1] == current)
    b.onClick = function() menu:Hide(); onPick(it[1]) end
    w = max(w, TextWidth(b.text) + 32)
    b:Show()
  end
  for i = #items + 1, #menu.rows do menu.rows[i]:Hide() end
  for i = 1, #items do
    menu.rows[i]:SetWidth(w - 8)
    menu.rows[i]:ClearAllPoints()
    menu.rows[i]:SetPoint("TOPLEFT", menu.list, "TOPLEFT", 4, -4 - (i - 1) * 26)
  end
  menu.list:SetSize(w, #items * 26 + 8)
  menu.list:ClearAllPoints()
  menu.list:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
  menu.list:SetClampedToScreen(true)
  menu:Show()
end

-- Dropdown button. items() returns { { value, text } }. d:SetValue(value, text) shows a choice.
function S.Dropdown(parent, width, root, items, onPick)
  local d
  d = S.Button(parent, "", "drop", function(self) S.OpenMenu(self, root, items(self), self.value, function(v) onPick(v, self) end) end)
  d:SetSize(width, 30)
  d.text:SetWidth(width - 34)
  d.arrow = d:CreateTexture(nil, "OVERLAY")
  d.arrow:SetSize(10, 10)
  d.arrow:SetPoint("RIGHT", d, "RIGHT", -10, 0)
  d.arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
  d.arrow:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], 1)
  function d:SetValue(v, text) self.value = v; self:SetText(text or "") end
  function d:SetOff(off) self:SetDisabledLook(off); self:SetAlpha(off and 0.45 or 1) end
  return d
end

-- One-line text box. onEnter(self, text) runs on Enter, onType(self, text) while typing.
function S.EditBox(parent, width, onEnter, onType)
  local e = CreateFrame("EditBox", nil, parent)
  e:SetSize(width or 240, 30)
  S.Skin(e, C.ghost, 8, C.border)
  e:SetFontObject(Font("r13"))
  e:SetTextColor(C.text[1], C.text[2], C.text[3])
  e:SetTextInsets(10, 10, 0, 0)
  e:SetAutoFocus(false)
  e:SetMaxLetters(200)
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  e:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
    if onEnter then onEnter(self, self:GetText()) end
  end)
  e:SetScript("OnTextChanged", function(self, user) if user and onType then onType(self, self:GetText()) end end)
  return e
end

function S.Checkbox(parent, text, onClick, width)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(width or 240, 24)
  local box = CreateFrame("Frame", nil, b)
  box:SetSize(18, 18)
  box:SetPoint("LEFT", b, "LEFT", 0, 0)
  S.Skin(box, C.ghost, 4, C.border)
  box.mark = box:CreateFontString(nil, "OVERLAY")
  box.mark:SetFontObject(Font("b13"))
  S.Color(box.mark, C.gold)
  box.mark:SetPoint("CENTER", box, "CENTER", 0, 0)
  box.mark:SetText(S.glyph.check)
  box.mark:Hide()
  b.box = box
  b.label = S.Label(b, "r13", C.text)
  b.label:SetPoint("LEFT", box, "RIGHT", 8, 0)
  b.label:SetText(text or "")
  b.checked = false
  local function paint(self)
    self.box.mark:SetShown(self.checked)
    if self.checked then
      self.box:SetFill(C.goldFill); self.box:SetBorder(C.goldBorder)
    else
      self.box:SetFill(C.ghost); self.box:SetBorder(self.hovered and C.muted or C.border)
    end
  end
  function b:SetChecked(v) self.checked = v and true or false; paint(self) end
  function b:GetChecked() return self.checked end
  b:SetScript("OnClick", function(self)
    self.checked = not self.checked
    paint(self)
    if onClick then onClick(self) end
  end)
  b:HookScript("OnEnter", function(self) self.hovered = true; paint(self) end)
  b:HookScript("OnLeave", function(self) self.hovered = false; paint(self) end)
  return b
end

---------------------------------------------------------------------------
-- Scroll area: ScrollFrame + slim draggable thumb. Returns { scroll, child, track }.
---------------------------------------------------------------------------
function S.ScrollArea(parent)
  local sf = CreateFrame("ScrollFrame", nil, parent)
  local child = CreateFrame("Frame", nil, sf)
  child:SetSize(100, 10)
  sf:SetScrollChild(child)
  sf:EnableMouseWheel(true)

  local track = CreateFrame("Frame", nil, parent)
  track:SetWidth(4)
  track:SetPoint("TOPLEFT", sf, "TOPRIGHT", 6, 0)
  track:SetPoint("BOTTOMLEFT", sf, "BOTTOMRIGHT", 6, 0)
  local tbg = track:CreateTexture(nil, "BACKGROUND")
  tbg:SetAllPoints(track)
  tbg:SetColorTexture(C.line[1], C.line[2], C.line[3], 1)
  local thumb = CreateFrame("Button", nil, track)
  thumb:SetWidth(4)
  thumb.tex = thumb:CreateTexture(nil, "ARTWORK")
  thumb.tex:SetAllPoints(thumb)
  thumb.tex:SetColorTexture(0.35, 0.37, 0.42, 1)
  thumb:SetHeight(30)
  thumb:SetPoint("TOP", track, "TOP", 0, 0)
  track:Hide()

  local area = { scroll = sf, child = child, track = track, thumb = thumb }

  local function range()
    local r = sf:GetVerticalScrollRange()
    return type(r) == "number" and r or 0
  end
  local function update()
    local r = range()
    local h = sf:GetHeight()
    if type(h) ~= "number" or h <= 0 then h = 100 end
    if r <= 0 then track:Hide(); return end
    track:Show()
    local th = max(24, h * h / (h + r))
    thumb:SetHeight(th)
    local pos = (sf:GetVerticalScroll() or 0) / r
    thumb:ClearAllPoints()
    thumb:SetPoint("TOP", track, "TOP", 0, -pos * (h - th))
  end
  area.Update = update
  sf:SetScript("OnVerticalScroll", update)
  sf:SetScript("OnScrollRangeChanged", update)
  sf:SetScript("OnSizeChanged", update)
  sf:SetScript("OnMouseWheel", function(_, delta)
    local v = (sf:GetVerticalScroll() or 0) - delta * 48
    sf:SetVerticalScroll(max(0, min(range(), v)))
  end)

  thumb:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
  thumb:SetScript("OnMouseDown", function(self)
    local _, cy = GetCursorPosition()
    self.dragY, self.dragScroll = cy, sf:GetVerticalScroll() or 0
    self:SetScript("OnUpdate", function(s)
      local _, y = GetCursorPosition()
      local scale = (sf.GetEffectiveScale and sf:GetEffectiveScale()) or 1
      local h = sf:GetHeight() or 100
      local r = range()
      local th = s:GetHeight() or 24
      local denom = max(1, h - th)
      local v = s.dragScroll + ((s.dragY - y) / scale) / denom * r
      sf:SetVerticalScroll(max(0, min(r, v)))
    end)
  end)
  thumb:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
  thumb:HookScript("OnEnter", function(self) self.tex:SetColorTexture(0.55, 0.57, 0.62, 1) end)
  thumb:HookScript("OnLeave", function(self) self.tex:SetColorTexture(0.35, 0.37, 0.42, 1) end)

  function area:ScrollToTop() sf:SetVerticalScroll(0); update() end
  return area
end
