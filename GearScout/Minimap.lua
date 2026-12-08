-- GearScout minimap button (no libraries): round button dragged around the minimap edge.
local ADDON, ns = ...
local GS = ns.GS

local Minimap_ = {}
ns.Minimap = Minimap_

local ICON = "Interface\\Icons\\INV_Misc_Spyglass_03"
local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end

local function DB()
  local db = GS and GS.db
  if not db then return nil end
  if type(db.minimap) ~= "table" then db.minimap = { hide = false, angle = 220 } end
  if db.minimap.hide == nil then db.minimap.hide = false end
  if db.minimap.angle == nil then db.minimap.angle = 220 end
  return db.minimap
end

function Minimap_:Reposition()
  local b, mm = self.button, _G.Minimap
  local cfg = DB()
  if not b or not mm or not cfg then return end
  local rad = math.rad(cfg.angle or 220)
  local r = (mm:GetWidth() / 2) + 5
  b:ClearAllPoints()
  b:SetPoint("CENTER", mm, "CENTER", math.cos(rad) * r, math.sin(rad) * r)
end

local function OnDragUpdate(b)
  local mm, cfg = _G.Minimap, DB()
  if not mm or not cfg then return end
  local mx, my = mm:GetCenter()
  local cx, cy = GetCursorPosition()
  local s = mm:GetEffectiveScale()
  cx, cy = cx / s, cy / s
  cfg.angle = math.deg(atan2(cy - my, cx - mx)) % 360
  Minimap_:Reposition()
end

function Minimap_:Create()
  if self.button or not _G.Minimap then return end
  local b = CreateFrame("Button", "GearScoutMinimapButton", _G.Minimap)
  b:SetSize(31, 31)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(8)
  b:SetClampedToScreen(true)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

  local bg = b:CreateTexture(nil, "BACKGROUND")
  bg:SetSize(20, 20)
  bg:SetPoint("TOPLEFT", 7, -5)
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

  local icon = b:CreateTexture(nil, "ARTWORK")
  icon:SetSize(17, 17)
  icon:SetPoint("TOPLEFT", 7, -6)
  icon:SetTexture(ICON)
  icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
  b.icon = icon

  local border = b:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

  b:SetScript("OnClick", function(_, button) Minimap_:Click(button) end)
  b:SetScript("OnDragStart", function(btn)
    btn.dragging = true
    GameTooltip:Hide()
    btn:SetScript("OnUpdate", OnDragUpdate)
  end)
  b:SetScript("OnDragStop", function(btn)
    btn.dragging = nil
    btn:SetScript("OnUpdate", nil)
  end)
  b:SetScript("OnEnter", function(btn)
    if btn.dragging then return end
    GameTooltip:SetOwner(btn, "ANCHOR_LEFT")
    GameTooltip:AddLine("GearScout")
    GameTooltip:AddLine("Left-click: planner", 1, 1, 1)
    GameTooltip:AddLine("Right-click: plan tracker", 1, 1, 1)
    GameTooltip:AddLine("Drag: move", 0.8, 0.8, 0.8)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", GameTooltip_Hide)

  self.button = b
  self:Reposition()
end

-- Shared click behaviour for the button and the addon compartment entry.
function Minimap_:Click(button)
  if button == "RightButton" then
    if ns.PlanTracker and ns.PlanTracker.Toggle then ns.PlanTracker:Toggle() end
  else
    if ns.UI and ns.UI.Toggle then ns.UI:Toggle() end
  end
end

function Minimap_:Update()
  local cfg = DB()
  if not cfg then return end
  if not self.button then self:Create() end
  if not self.button then return end
  if cfg.hide then self.button:Hide() else self.button:Show(); self:Reposition() end
end

function GearScout_OnAddonCompartmentClick(addonName, buttonName)
  Minimap_:Click(buttonName)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function() pcall(Minimap_.Update, Minimap_) end)
