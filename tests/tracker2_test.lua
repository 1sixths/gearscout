local now, gt = 1000, 0
function time() return math.floor(now) end
function GetTime() return gt end
function date(...) return os.date(...) end
function wipe(t) for k in pairs(t) do t[k]=nil end return t end
LOOT_ITEM_SELF="You receive loot: %s."; LOOT_ITEM_PUSHED_SELF="You receive item: %s."
local timers = {}
C_Timer = { After=function(s,fn) timers[#timers+1]={at=gt+s,fn=fn} end }
local function advance(s) gt=gt+s; now=now+s
  for i=#timers,1,-1 do local t=timers[i]; if t and t.at<=gt then table.remove(timers,i); t.fn() end end end
C_DateAndTime = { GetSecondsUntilWeeklyReset=function() return 5000 end }
local titles, flagged = {}, {}
C_QuestLog = { IsQuestFlaggedCompleted=function(i) return flagged[i] end,
  GetAllCompletedQuestIDs=function() return {} end, GetTitleForQuestID=function(i) return titles[i] end }
local ilvls = {}
C_Item = { GetItemInfoInstant=function(l) if l:find("gear") then return 1,"a","b","INVTYPE_HEAD" end return 2,"a","b","" end,
  GetDetailedItemLevelInfo=function(l) return ilvls[l] end }
-- bags
local bag = {}
C_Container = { GetContainerNumSlots=function(b) return b==0 and 20 or 0 end,
  GetContainerItemInfo=function(b,s) local e=bag[s]; if e then return {itemID=e.id, stackCount=e.n, hyperlink=e.link} end end }
local function setbag(list) bag = {} for i,e in ipairs(list) do bag[i]=e end end
local function chest(name,id) return {id=id,n=1,link="|cff|Hitem:"..id.."|h["..name.."]|h|r"} end
local frame
function CreateFrame() frame={ RegisterEvent=function() end, SetScript=function(s,_,fn) s.fn=fn end } return frame end
function UnitName() return "Sam" end
function GetNormalizedRealmName() return "Bundok" end
local inst = {"x","none",0,"",0,0,false,0}
function GetInstanceInfo() return table.unpack(inst) end
local function ev(...) frame.fn(frame, ...) end
local ns = { Data = { prey={{key="normal",lootLimit=2}}, caches={count=2},
  events={ {key="harvest", cacheNames={"Harvest Stash"}, cacheItemIDs={999}} },
  trackFlagQuests={}, trackTriggers={ quests={}, items={} } } }
local refreshes=0
ns.UI = { Refresh=function() refreshes=refreshes+1 end }
assert(loadfile("../GearScout/Tracker.lua"))("GearScout", ns)
local T = ns.Tracker
-- migration of old weekly
GearScoutDB = { weekly={counts={prey_normal=1,caches=1},done={},resetAt=1000+5000} }
T:Init()
assert(GearScoutDB.weekly==nil and GearScoutDB.chars["Sam-Bundok"].weekly.counts.prey_normal==1)
assert(T:Count("caches")==1 and T:Count("cache_pinnacle")==1)
GearScoutDB.chars["Sam-Bundok"].weekly.counts={}
T:SetLogging(true)
ev("PLAYER_ENTERING_WORLD", false, false)
local gear="|cffa335ee|Hitem:gear1|h[Capelet]|h|r"
local function loot(l) ev("CHAT_MSG_LOOT","You receive loot: "..l..".") end

-- Prey: accept -> turn in
titles[91108]="Prey: Lieutenant Blazewing (Normal)"
ev("QUEST_ACCEPTED", 91108)
advance(600)
ev("QUEST_TURNED_IN", 91108, 0, 0)
assert(T:Hunts("prey_normal")==1)
advance(0); ev("QUEST_ACCEPTED",91108); advance(0)
assert(T.db.timings.prey_normal==nil or #T.db.timings.prey_normal==1)
assert(math.abs(T.db.timings.prey_normal[1]-10)<0.01, T.db.timings.prey_normal[1])
assert(T:Count("prey_normal")==0) -- turn-in alone gives no gear count

-- Prey chest opened: gear first then bag drop (real order), looted gear ilvl uncached then cached
local pc = chest("Preyhunter's Adventurer Chest", 275918)
setbag({pc}); ev("BAG_UPDATE_DELAYED")
ilvls[gear]=nil
advance(780)
loot(gear)
setbag({}); ev("BAG_UPDATE_DELAYED")
assert(T:Count("prey_normal")==1)
ilvls[gear]=266; advance(1.1)
assert(T:LearnedIlvl("prey_normal")==266)
-- bag drop first then gear
setbag({pc}); ev("BAG_UPDATE_DELAYED"); setbag({}); ev("BAG_UPDATE_DELAYED")
advance(2); loot(gear); assert(T:Count("prey_normal")==2)
assert(T:IsDone("prey_normal") and T:Remaining("prey_normal")==0)
-- no gear -> done for pinnacle
local pin = chest("Pinnacle Cache", 5)
setbag({pin}); ev("BAG_UPDATE_DELAYED"); setbag({}); ev("BAG_UPDATE_DELAYED")
advance(5); assert(T.weekly.done.cache_pinnacle and T:IsDone("caches"))
-- special cache with gear, no done flag on no-gear
local sp = chest("Fabled Veteran's Cache", 279520)
setbag({sp}); ev("BAG_UPDATE_DELAYED"); setbag({}); ev("BAG_UPDATE_DELAYED"); advance(2); ilvls[gear]=270; loot(gear)
assert(T:Count("cache_special")==1 and T:LearnedIlvl("cache_special")==270)
-- event cache by name / unrelated: gear item equip must not open window; Chestguard excluded
local cg = chest("Stained Chestguard",1); setbag({cg}); ev("BAG_UPDATE_DELAYED"); setbag({}); ev("BAG_UPDATE_DELAYED")
local key = chest("Restored Coffer Key",2); setbag({key}); ev("BAG_UPDATE_DELAYED"); setbag({}); ev("BAG_UPDATE_DELAYED")
local ev1 = chest("Harvest Stash",3); setbag({ev1}); ev("BAG_UPDATE_DELAYED"); setbag({}); ev("BAG_UPDATE_DELAYED"); advance(1); loot(gear)
assert(T:Count("event_harvest")==1 and T:Count("cache_other")==0)
assert(T:SourceFor(1,"Preyhunter's Champion Chest")=="prey_nightmare" and T:SourceFor(1,"Preyhunter's Hero Chest")=="prey_nightmare")
assert(T:SourceFor(1,"Bag of Party Favors")=="cache_other" and T:SourceFor(1,"Elder's Satchel")=="cache_other")
assert(T:SourceFor(1,"Bounty of the Deep")==nil and T:SourceFor(1,"Crate Bounty")=="cache_other")
-- vendor open skip
MerchantFrame={IsShown=function() return true end}
setbag({pc}); ev("BAG_UPDATE_DELAYED"); setbag({}); ev("BAG_UPDATE_DELAYED"); advance(5)
MerchantFrame=nil

-- Delve
inst={"Delve","scenario",208,"Tier 8",5,0,false,2000}
ev("ZONE_CHANGED_NEW_AREA"); ilvls[gear]=295
advance(600); loot(gear); assert(T:LearnedIlvl("delve_8")==295)
ev("SCENARIO_COMPLETED"); assert(T:Delves(8)==1)
assert(math.abs(T.db.timings.delve_8[1]-10)<0.1, T.db.timings.delve_8[1])
inst={"x","none",0,"",0,0,false,0}; ev("ZONE_CHANGED_NEW_AREA")
inst={"Delve","scenario",208,"Tier 8",5,0,false,2000}; ev("ZONE_CHANGED_NEW_AREA"); advance(660); ev("SCENARIO_COMPLETED")
assert(T:AvgMins("delve_8") and math.abs(T:AvgMins("delve_8")-10.5)<0.1, T:AvgMins("delve_8"))
-- outlier discard
inst={"x","none",0,"",0,0,false,0}; ev("ZONE_CHANGED_NEW_AREA")
for i=1,2 do inst={"Delve","scenario",208,"Tier 8",5,0,false,2000+i}; ev("ZONE_CHANGED_NEW_AREA"); advance(630); ev("SCENARIO_COMPLETED"); inst={"x","none"}; ev("ZONE_CHANGED_NEW_AREA") end
local n=#T.db.timings.delve_8
inst={"Delve","scenario",208,"Tier 8",5,0,false,3000}; ev("ZONE_CHANGED_NEW_AREA"); advance(60*60); ev("SCENARIO_COMPLETED")
assert(#T.db.timings.delve_8==n)

-- M+
C_ChallengeMode={GetActiveKeystoneInfo=function() return 10,{},false end}
ev("CHALLENGE_MODE_START"); advance(1800); ev("CHALLENGE_MODE_COMPLETED")
assert(math.abs(T.db.timings.mplus_10[1]-30)<0.01)

-- Dungeon / raid
inst={"Dng","party",2,"Heroic",5,0,false,10}; ev("ZONE_CHANGED_NEW_AREA"); advance(900); ev("LFG_COMPLETION_REWARD")
assert(math.abs(T.db.timings.dng_heroic[1]-15)<0.01)
inst={"Raid","raid",15,"Heroic",20,0,false,11}; ev("ZONE_CHANGED_NEW_AREA"); advance(300); ev("ENCOUNTER_END",1,"a",15,20,1)
advance(600); ev("ENCOUNTER_END",2,"b",15,20,0); advance(60); ev("ENCOUNTER_END",2,"b",15,20,1)
local r=T.db.timings.raid_heroic_boss; assert(#r==2 and r[1]==5 and r[2]==11, #r)
assert(T:AvgMins("raid_heroic_boss")==8)
inst={"Lab","scenario",1,"Labyrinth",1,0,false,12}; ev("ZONE_CHANGED_NEW_AREA"); advance(1200); ev("SCENARIO_COMPLETED")
assert(T.db.timings.labyrinth)

-- Queue
GetLFGMode=function() return "queued" end
GetLFGQueueStats=function() return true,0,0,0,0,0,0,0,"x","y","n",0,0,0,0,0,gt-120 end
GetLFGRoles=function() return false,false,false,true end
ev("LFG_UPDATE"); GetLFGMode=function() return "proposal" end; ev("LFG_UPDATE"); ev("LFG_PROPOSAL_SHOW")
assert(math.abs(T.db.timings.queue_finder_DAMAGER[1]-2)<0.1)
GetLFGMode=function() return "queued" end; ev("LFG_UPDATE"); advance(240); GetLFGMode=function() return "proposal" end; ev("LFG_PROPOSAL_SHOW")
assert(T:QueueMins("finder","DAMAGER")>1 and T:QueueMins("TANK")==nil)

-- Vault
Enum={WeeklyRewardChestThresholdType={Activities=1,Raid=3}}
C_WeeklyRewards={GetActivities=function(t) if t==1 then return {{id=7,threshold=1,progress=1,level=10},{id=8,threshold=4,progress=1,level=0}} end return {} end,
  GetExampleRewardItemHyperlinks=function(id) ilvls["v"..id]=318 return "v"..id end}
assert(T:LearnVault()==1 and T:LearnedVault(1,10)==318)

-- reset
now=now+6000; assert(T:CheckReset()); assert(T:Count("prey_normal")==0 and T:Hunts("prey_normal")==0)
T:HandleSlash("weekly"); T:HandleSlash("learned"); T:HandleSlash("dumplog","5"); assert(not T:HandleSlash("zzz"))
advance(1); assert(refreshes>0)
for i=1,1200 do T:AddLog("x","y") end assert(#T.log==1000)
print("ok")
