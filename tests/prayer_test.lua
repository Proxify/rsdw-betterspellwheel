-- Prayer adapter (Scripts/prayer.lua) against a fake native prayer component.
-- Checks: the game is asked for every state (nothing is estimated), class
-- lookups are not repeated, prayer data is read once per scan, activation goes
-- through the game's equip + activate path, and refusals reach the caller.
local root=arg[1]:gsub('/Scripts/model.lua$','')
local P=dofile(root..'/Scripts/prayer.lua')
local function obj(t) t=t or {}; t.IsValid=t.IsValid or function() return true end; return t end
local function text(s) return {ToString=function() return s end} end
local function fname(s) return {ToString=function() return s end} end
local function pd(id,name,cost,order,level)
 return obj({GetFullName=function() return 'BP_PrayerDataAsset_C /Prayer/Data/'..id..'.'..id end,GetFName=function() return fname(id) end,
  PrayerName=text(name),PrayerDescription=text('<b>'..name..'</>  restores   vigour'),PrayerPointsCost=cost,PrayerBookOrderNumber=order,RequiredLevel=level})
end
local vigor,rage=pd('PD_Vigor','Vigor',10,2,5),pd('PD_DivineRage','Divine Rage',25,1,30)
local default=pd('Default__BP_PrayerDataAsset_C','Default',0,0,0)
local nameless=pd('PD_Unused','',0,9,1)
local calls={}
local function count(k) calls[k]=(calls[k] or 0)+1 end
local unlocked={[vigor]=true}
local equipped,active,refuse
local comp=obj({
 IsPrayerUnlocked=function(_,d) count('unlocked');return unlocked[d]==true end,
 IsPrayerEquipped=function(_,d) count('equipped');return equipped==d end,
 IsPrayerActive=function(_,d) count('active');return active==d end,
 GetCurrentPrayerPoints=function() count('points');return 42 end,
 GetMaxPrayerPoints=function() count('max');return 60 end,
 ActivePrayerRemainingTime=7.5,
 EquipPrayer=function(_,d) count('equip');if unlocked[d] then equipped=d end end,
 TryActivatePrayer=function() count('activate');if refuse then error('refused') end;active=equipped end,
})
local classLookups=0
local E={valid=function(x) return x~=nil and x:IsValid() end,
 class=function(p) classLookups=classLookups+1;assert(p=='/Script/Dominion.PrayerComponent');return obj({path=p}) end}
local pawn=obj({GetComponentByClass=function(_,c) assert(c.path);return comp end})
local pc=obj({Pawn=pawn,GetComponentByClass=function() return nil end})
local oldFindAll=FindAllOf
local scans=0
FindAllOf=function(n) scans=scans+1;assert(n=='PrayerDataAsset');return {vigor,default,rage,nameless} end
local A=P.new(E)

-- Records: default objects and nameless data are skipped; texts are cleaned.
local records=A.records(pc)
assert(#records==2 and scans==1,'two prayers, one object scan')
local byId={};for _,r in ipairs(records) do byId[r.id]=r end
local v,r=byId.PD_Vigor,byId.PD_DivineRage
assert(v.kind=='prayer' and v.skill=='Prayer' and v.name=='Vigor' and v.cost==10 and v.order==2 and v.level==5)
assert(v.description=='Vigor restores vigour','description markup and spaces removed: '..v.description)
assert(v.unlocked==true and r.unlocked==false,'unlocked state comes from the game')
-- The component class is looked up once for any number of calls.
A.records(pc);A.unlocked(pc,v);A.sync(pc,{spells=records})
assert(classLookups==1,'class lookups '..classLookups)
assert(A.unlocked(pc,v)==true and A.unlocked(pc,r)==false)

-- Sync: points and states from the game only.
calls={}
A.sync(pc,{spells=records})
local p,m=A.points();assert(p==42 and m==60)
assert(v.active==false and v.equipped==false and v.activeRemaining==nil)
assert(calls.points==1 and calls.max==1 and calls.active==2 and calls.equipped==2,'one query per prayer and value')

-- Activation: equip through the game, then the game's own activate request.
calls={}
local ok=A.activate(pc,v);assert(ok and calls.equip==1 and calls.activate==1)
A.sync(pc,{spells=records})
assert(v.active and v.equipped and v.activeRemaining==7.5 and not r.active)
-- Already equipped: no second equip request.
calls={};assert(A.activate(pc,v) and calls.equip==nil and calls.activate==1)
-- Locked prayer: the game refuses the equip; the adapter still only asks it.
calls={};local okR,whyR=A.activate(pc,r)
assert(okR==false and whyR=='The game did not equip this prayer.' and calls.equip==1 and equipped==vigor and calls.activate==nil,'a refused equip never activates the previously equipped prayer')
-- A refusal is reported, nothing is marked active by the wheel.
refuse=true;active=nil
local ok2,why=A.activate(pc,v);assert(ok2==false and why=='The game did not accept this prayer.')
A.sync(pc,{spells=records});assert(v.active==false,'refusal leaves the game state')
refuse=false

-- No component (other game build, menu): nothing, and no errors.
local bare=obj({Pawn=obj({GetComponentByClass=function() return nil end}),GetComponentByClass=function() return nil end})
assert(#A.records(bare)==0 and A.unlocked(bare,v)==false)
A.sync(bare,{spells=records});assert(A.points()==nil)
local ok3,why3=A.activate(bare,v);assert(ok3==false and why3)
-- A dead controller is never asked.
assert(A.records(obj({IsValid=function() return false end}))[1]==nil)
-- A build without the prayer class: one failed lookup, never repeated.
local misses=0
local B=P.new({valid=E.valid,class=function() misses=misses+1;error('no class') end})
for _=1,5 do assert(B.component(pc)==nil) end
assert(misses==1,'missing class looked up once, got '..misses)
A.reset();assert(A.points()==nil)
FindAllOf=oldFindAll
print('PASS: prayer adapter: game-owned unlock/equip/active/points, one class lookup, one data scan, equip-then-activate, refusals reported, no component safe')
