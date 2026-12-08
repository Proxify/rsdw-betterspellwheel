-- Prayer adapter (Scripts/prayer.lua) against fakes of the game's prayer
-- objects, modelled on build 27123512: PrayerUIAPI.AllPrayerDisplayInfo and
-- TryActivatePrayer(entry), ProgressComponent:IsPrayerUnlocked(data) and the
-- PrayerComponent on the player controller.
-- Checks: every state comes from the game (nothing is estimated), one object
-- search per world (a miss is remembered; a respawn searches nothing),
-- activation is the prayer menu's own request with the game's own entry, and
-- refusals reach the caller.
local root=arg[1]:gsub('/Scripts/model.lua$','')
local P=dofile(root..'/Scripts/prayer.lua')
local function obj(t) t=t or {}; t.IsValid=t.IsValid or function() return true end; return t end
local function text(s) return {ToString=function() return s end} end
local function fname(s) return {ToString=function() return s end} end
local god=obj({GetFName=function() return fname('GDA_Zamorak') end})
local perk=function(level) return obj({PerkUnlockInfo={RequiredSkillLevel=level}}) end
local function pd(id,name,cost,order,level,withGod)
 return obj({GetFName=function() return fname(id) end,PrayerName=text(name),
  PrayerDescription=text('<b>'..name..'</>  restores   vigour'),PrayerPointsCost=cost,PrayerBookOrderNumber=order,
  OwningPerk=level and perk(level) or nil,AssociatedGod=withGod and god or nil})
end
local vigor,rage,wrath=pd('PD_Vigor','Vigor',1,5,38),pd('PD_DivineRage','Divine Rage',1,8,65),pd('PD_ZamorakPrayer',"Zamorak's Wrath",2,2,nil,true)
local nameless=pd('PD_Unused','',0,9,1)
local calls={}
local function count(k) calls[k]=(calls[k] or 0)+1 end
local unlocked={[vigor]=true}
local equipped,active
local list={{PrayerData=wrath},{PrayerData=vigor},{PrayerData=rage},{PrayerData=nameless}}
local api=obj({GetFullName=function() return 'PrayerUIAPI /Game/Maps/World/L_World.L_World:HUDUISubsystem_1.PrayerUIAPI_1' end,
 AllPrayerDisplayInfo=list,
 -- As measured on 27123512: the menu request activates the prayer and sets
 -- bIsActive on its entry; the equipped (G-key) prayer changes only when
 -- nothing was equipped.
 TryActivatePrayer=function(_,entry) count('try');calls.entry=entry;if unlocked[entry.PrayerData] then
  equipped=equipped or entry.PrayerData;active=true;for _,e in ipairs(list) do e.bIsActive=(e==entry) end end end})
local default=obj({GetFullName=function() return 'PrayerUIAPI /Script/Dominion.Default__PrayerUIAPI' end})
local progress=obj({IsPrayerUnlocked=function(_,d) count('unlocked');return unlocked[d]==true end})
local comp=obj({
 GetCurrentPrayerPoints=function() count('points');return 1 end,
 GetMaxPrayerPoints=function() count('max');return 3 end,
 HasActivePrayer=function() count('hasActive');return active==true end,
})
setmetatable(comp,{__index=function(_,k) if k=='EquippedPrayer' then count('equippedRead');return equipped end end})
local classLookups=0
local E={valid=function(x) return x~=nil and type(x)=='table' and x.IsValid~=nil and x:IsValid() end,
 class=function(p) classLookups=classLookups+1;assert(p=='/Script/Dominion.PrayerComponent');return obj({path=p}) end}
local pc=obj({GetProgressComponent=function() return progress end,GetComponentByClass=function(_,c) assert(c.path);return comp end})
local oldFindAll=FindAllOf
local scans=0
FindAllOf=function(n) scans=scans+1;assert(n=='PrayerUIAPI');return {default,api} end
local A=P.new(E)

-- Records: the game's list, nameless entries skipped, texts cleaned, levels
-- from the unlocking perk, god prayers carry their requirement, no level.
local records=A.records(pc)
assert(#records==3 and scans==1,'three prayers, one object search')
local byId={};for _,r in ipairs(records) do byId[r.id]=r end
local v,r,z=byId.PD_Vigor,byId.PD_DivineRage,byId.PD_ZamorakPrayer
assert(v.kind=='prayer' and v.skill=='Prayer' and v.name=='Vigor' and v.cost==1 and v.order==5 and v.level==38)
assert(v.description=='Vigor restores vigour','description markup and spaces removed: '..v.description)
assert(z.god=='Zamorak' and z.requirement=='Aligned with Zamorak' and z.level==nil and z.cost==2)
assert(v.requirement=='' and v.god==nil)
assert(v.unlocked==true and r.unlocked==false and z.unlocked==false,'unlocked state comes from the game')
-- The API is kept: no second search on the next scan.
A.records(pc);assert(scans==1,'UI API reused')
assert(A.unlocked(pc,v)==true and A.unlocked(pc,r)==false)
unlocked[rage]=true;assert(A.unlocked(pc,r)==true,'unlock seen at once (asked, not cached)');unlocked[rage]=nil

-- Sync: points, equipped and active prayer from the prayer component only.
calls={}
local group={spells=records}
A.sync(pc,group)
local p,m=A.points();assert(p==1 and m==3)
assert(v.active==false and v.equipped==false)
assert(calls.points==1 and calls.max==1 and calls.hasActive==1 and calls.equippedRead==1 and calls.unlocked==nil,
 'four component reads per sync and no display-list walk while nothing is active')
-- A stale bIsActive while the component reports no active prayer is ignored.
list[3].bIsActive=true;A.sync(pc,group);assert(r.active==false);list[3].bIsActive=nil
assert(classLookups==1)

-- Activation: the menu's request with the game's own entry for that prayer.
calls={}
local ok=A.activate(pc,v);assert(ok and calls.try==1 and calls.entry==list[2])
A.sync(pc,group)
assert(v.active and v.equipped and not r.active and not z.equipped)
-- Another prayer activated while Vigor stays equipped (the native case): the
-- active mark follows the game's display entry, not the equipped slot.
unlocked[rage]=true;assert(A.activate(pc,r));A.sync(pc,group)
assert(r.active and not r.equipped and v.equipped and not v.active,'active from the entry, equipped from the component')
unlocked[rage]=nil;active=false;for _,e in ipairs(list) do e.bIsActive=nil end;equipped=vigor
-- Locked: the game says so; the request is not sent.
calls={};local okR,whyR=A.activate(pc,r)
assert(okR==false and whyR=='This prayer has not been unlocked yet.' and calls.try==nil)
-- The game's own checks (points, alignment, cooldown) stay with the game: a
-- request it ignores is not marked active by the wheel.
active=false;equipped=nil;unlocked[wrath]=true;for _,e in ipairs(list) do e.bIsActive=nil end
local tryFn=api.TryActivatePrayer;api.TryActivatePrayer=function() count('try') end
calls={};assert(A.activate(pc,z)==true and calls.try==1)
A.sync(pc,group);assert(z.active==false and z.equipped==false,'the wheel shows what the game reports')
-- A failing call is reported.
api.TryActivatePrayer=function() error('bad struct') end
local ok2,why2=A.activate(pc,z);assert(ok2==false and why2=='The game did not accept this prayer.')
api.TryActivatePrayer=tryFn
-- A prayer the game no longer lists.
local ghost={id='PD_Ghost',data=obj({GetFName=function() return fname('PD_Ghost') end})};unlocked[ghost.data]=true
local ok3,why3=A.activate(pc,ghost);assert(ok3==false and why3=='The game does not list this prayer.')

-- Respawn (reset without world): API kept, no search. World change: one search.
A.reset();assert(A.points()==nil);A.records(pc);assert(scans==1,'respawn searches nothing')
A.reset(true);A.records(pc);assert(scans==2,'new world: one search')

-- No prayer UI (other game build, menu): one search per world, then nothing.
FindAllOf=function() scans=scans+1;return {default} end
local B=P.new(E);scans=0
for _=1,5 do assert(#B.records(pc)==0) end
assert(scans==1,'a missing UI API is searched once per world, got '..scans)
local ok4,why4=B.activate(pc,v);assert(ok4==false and why4=='Prayers are not available here.' and scans==1)
-- No prayer component class: one failed lookup, never repeated.
local misses=0
local C=P.new({valid=E.valid,class=function() misses=misses+1;error('no class') end})
for _=1,5 do C.sync(pc,group) end
assert(misses==1 and C.points()==nil,'missing class looked up once, got '..misses)
-- A dead controller is never asked.
assert(#A.records(obj({IsValid=function() return false end}))==0)
FindAllOf=oldFindAll
print('PASS: prayer adapter: game list/unlock/equip/active/points, god requirements, one search per world, menu TryActivatePrayer with the game entry, refusals reported, missing API/class safe')
