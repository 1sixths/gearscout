-- GearScout version gossip: tells other GearScout users in your guild/group which version you
-- run, and prints a one-time notice if someone has a newer one.
local ADDON, ns = ...
local PREFIX = "GearScout"
local GetMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
local MY = (GetMeta and GetMeta(ADDON, "Version")) or "0"

local function Parts(v)
  local t = {}
  for n in tostring(v):gmatch("%d+") do t[#t + 1] = tonumber(n) end
  return t
end

local function Newer(a, b) -- is a newer than b?
  local x, y = Parts(a), Parts(b)
  for i = 1, math.max(#x, #y) do
    local p, q = x[i] or 0, y[i] or 0
    if p ~= q then return p > q end
  end
  return false
end

local lastSend, told = 0, false

local function Send()
  if GetTime() - lastSend < 60 then return end
  lastSend = GetTime()
  local msg = "V:" .. MY
  local function Try(channel) pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, channel) end
  if IsInGuild() then Try("GUILD") end
  if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then Try("INSTANCE_CHAT")
  elseif IsInRaid() then Try("RAID")
  elseif IsInGroup() then Try("PARTY") end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("GROUP_ROSTER_UPDATE")
f:RegisterEvent("CHAT_MSG_ADDON")
f:SetScript("OnEvent", function(_, event, prefix, text)
  if event == "PLAYER_ENTERING_WORLD" then
    pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
    C_Timer.After(10, Send)
  elseif event == "GROUP_ROSTER_UPDATE" then
    C_Timer.After(5, Send)
  elseif prefix == PREFIX and type(text) == "string" then
    local v = text:match("^V:(.+)$")
    if v and not told and Newer(v, MY) then
      told = true
      print(("|cffffd100GearScout|r %s is out (you have %s). Run Sixths Scout Helper to update."):format(v, MY))
    end
  end
end)
