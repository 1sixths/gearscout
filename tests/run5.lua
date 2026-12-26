-- minimal WoW API stubs to exercise Core logic
ROLE=ROLE
local gear = setmetatable({}, {__index=function() return 162 end})
function GetAverageItemLevel() return 162,162 end
local gear0 = {[1]=300,[2]=296,[3]=292,[15]=305,[5]=289,[9]=295,[10]=298,[6]=284,[7]=301,[8]=290,[11]=293,[12]=299,[13]=288,[14]=302,[16]=304,[17]=300}
function GetAverageItemLevel() return 296, 295.4 end
function GetInventoryItemLink(_, s) return gear[s] and ("item:"..s) end
C_Item = { GetDetailedItemLevelInfo=function(l) local s=tonumber(l:match("item:(%d+)")) return gear[s] or tonumber(l:match("vault:(%d+)")) end,
  GetItemInfoInstant=function() return 1,nil,nil,"INVTYPE_WEAPON" end }
Enum = { WeeklyRewardChestThresholdType = { Raid=3, Activities=1, World=6 } }
C_WeeklyRewards = { GetActivities=function(t)
  if t==6 then return {{index=1,threshold=2,progress=3,id=1},{index=2,threshold=4,progress=3,id=2},{index=3,threshold=8,progress=3,id=3}} end
  if t==1 then return {{index=1,threshold=1,progress=0,id=4},{index=2,threshold=4,progress=0,id=5},{index=3,threshold=8,progress=0,id=6}} end
  return {{index=1,threshold=2,progress=0,id=7},{index=2,threshold=4,progress=0,id=8},{index=3,threshold=6,progress=0,id=9}} end,
  GetExampleRewardItemHyperlinks=function(id) return "vault:292" end }
local tracks={[1]="Hero 2/6",[2]="Champion 4/6",[3]="Champion 1/6",[5]="Champion 6/6",[15]="Hero 1/6"}
C_TooltipInfo={GetInventoryItem=function(_,s) local t=tracks[s] return t and {lines={{leftText="Upgrade Level: "..t}}} or {lines={}} end}
C_CurrencyInfo = { GetCurrencyListSize=function() return 2 end,
  GetCurrencyListInfo=function(i) return {name = i==1 and "Coffer Key Shards" or "Restored Coffer Key", isHeader=false} end,
  GetCurrencyListLink=function(i) return "c"..i end, GetCurrencyIDFromLink=function(l) return tonumber(l:sub(2)) end,
  GetCurrencyInfo=function(id) if id==3444 then return {quantity=45,maxQuantity=0} end if id==3445 then return {quantity=5} end if id==1 then return {quantity=40, quantityEarnedThisWeek=240, maxWeeklyQuantity=600} end return {quantity=0} end }
function GetNumSavedInstances() return 0 end
function GetNumSpecializations() return 3 end
function GetSpecializationInfo(i) return i,nil,nil,nil,({"DAMAGER","HEALER","DAMAGER"})[i] end
function GetSpecialization() return 1 end
function GetSpecializationRole(i) return ({"DAMAGER","HEALER","DAMAGER"})[i] end
function time() return 1000 end
C_DateAndTime={GetSecondsUntilWeeklyReset=function() return 5000 end}
local ns = {}
local function load(f) assert(loadfile("../GearScout/"..f))("GearScout", ns) end
function UnitLevel() return 90 end
function UnitClass() return "Evoker","EVOKER" end
function UnitName() return "Skum" end
function GetRealmName() return "Realm" end
C_Timer={After=function() end}
function CreateFrame() return {RegisterEvent=function() end, SetScript=function() end} end
C_Map={GetBestMapForUnit=function() return 2393 end, GetMapInfo=function(id) if id==2393 then return {mapType=3,parentMapID=2537,name="Silvermoon"} elseif id==2537 then return {mapType=2,name="Quel'Thalas"} end return {mapType=3,name="Zone"..id} end,
  GetMapChildrenInfo=function() return {{mapID=2395,name="Eversong"},{mapID=2437,name="Zul'Aman"}} end}
C_TaskQuest={GetQuestsOnMap=function(m) if m==2395 then return {{questID=1}} end return {{questID=2}} end, GetQuestInfoByQuestID=function(q) return "WQ"..q end}
C_QuestLog={IsWorldQuest=function() return true end, IsQuestFlaggedCompleted=function() return false end}
function HaveQuestRewardData() return true end
function GetNumQuestLogRewards() return 1 end
function GetQuestLogItemLink(_,_,q) if q==1 then return "|Hitem:9:wq:306:HEAD|h[Shiny Helm]|h" end return "|Hitem:9:wq:310:CLOTHCHEST|h[Robe]|h" end
C_Item.GetItemInfoInstant=function(l) if l:find("HEAD") then return 1,nil,nil,"INVTYPE_HEAD",nil,4,3 end if l:find("CLOTHCHEST") then return 1,nil,nil,"INVTYPE_CHEST",nil,4,1 end return 1,nil,nil,"INVTYPE_WEAPON",nil,2,1 end
local oldGD=C_Item.GetDetailedItemLevelInfo
C_Item.GetDetailedItemLevelInfo=function(l) local w=l:match("wq:(%d+)") if w then return tonumber(w) end return oldGD(l) end
C_Item.GetItemInfo=function() return nil end
C_WeeklyRewards.HasAvailableRewards=function() return false end
load("Data.lua"); load("EventsData.lua"); load("CrestData.lua"); load("Core.lua"); load("Crests.lua"); load("Sources.lua")
local GS = ns.GS
GearScoutDB = nil; GS:InitDB(); GS.db.showHidden = true; GS.db.debug = true; GS.db.dungeonRole = ROLE or "auto"
local tasks = GS:BuildTasks()
for _, mode in ipairs({"efficiency"}) do
  GS:Sort(tasks, mode); print("== "..mode)
  for _, t in ipairs(tasks) do print((t.hidden and "[H] " or "")..string.format("%-45s %5.0fm  +%.2f  %.2f/h  | %s", t.title, t.mins, t.value, t.eff, t.detail)..(t.crestPart and string.format(" [crest +%.2f]",t.crestPart) or "")..(t.filler and " FILLER" or "")) end
end
local m,g,l = GS:Plan(tasks, 45); print("leftover",l); print("plan", m, g)
for _, t in ipairs(tasks) do if t.planned then print(" *", t.planned, t.title) end end
for _, t in ipairs(tasks) do if t.filler then print("FILLER", t.title) end end
