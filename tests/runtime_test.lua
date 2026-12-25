-- Run the real adapter against a small native-UI simulation. Native rendering and
-- spell behavior are separately checked in-game; this protects slot ownership.
local realDofile=dofile
local root=arg[1]:gsub('/Scripts/model.lua$','')
local model=realDofile(root..'/Scripts/model.lua')
local clock,book,native,aim,denied,instant=0,0,false,false,false,false
local realClock=os.clock
os.clock=function() return clock end
local x,y=0,0
local padSample,usingPad={},false
local captured=false
local function obj(id)
 return {IsValid=function() return true end,GetAddress=function()return id end,GetFName=function()return {ToString=function()return id end}end}
end
local empty={IsValid=function()return false end}
local original=obj('original');local spell=obj('spell');local newer=obj('server-update')
spell.GetModulesOfType=function()return{}end
local record={id='USD_Test',name='Test Spell',skill='Woodcutting',level=1,unlocked=true,data=spell,cooldown=0,description='Test'}
local unlockChecks=0
local pc=obj('pc');pc.Pawn=obj('pawn');pc.PlayerState=obj('state');pc.CurrentInputMode=obj('DIM_Gameplay')
pc.EmotesInputMode=obj('DIM_EmoteMenu')
-- gameUnlocked/perkUnlocked: the game's state when it differs from the cached catalogue record
local gameUnlocked,perkUnlocked=nil,false
function pc:GetSkillPerkComponent()local p=obj("perks");p.IsPerkUnlocked=function()return perkUnlocked end;return p end
function pc:GetProgressComponent()return {IsSpellUnlocked=function()unlockChecks=unlockChecks+1;if gameUnlocked~=nil then return gameUnlocked end;return record.unlocked end}end
function pc:RefreshInputMode()end
local function classNamed(name)return {GetFName=function()return {ToString=function()return name end}end}end
function pc:GetClass()return classNamed('BP_PlayerController_C')end
-- The engine's local player (0.4.7 controller check). pc.Player stays nil until
-- the perf section: the earlier sections cover the path-lookup fallback.
local localPlayer=obj('local-player');localPlayer.PlayerController=pc
function pc:SetMouseLocation()end
local calls=0
local component=obj('component');component.SelectedSpells={};component.NumSpellSlotsPerRadial=12
for i=1,48 do component.SelectedSpells[i]=original end
function component:Client_NotifySelectedSpell(d,slot) calls=calls+1;self.SelectedSpells[book*12+slot+1]=d or empty end
function component:CancelSpellcasting()pc.CurrentInputMode=obj('DIM_Gameplay')end
function pc:GetSpellcastingComponent()return component end
local panel=obj('panel');local panelAlive,panelWrites,opacityWrites,translationWrites,visibilityWrites=true,0,0,0,0
local sharedWrites=0
function panel:SetRenderOpacity(v)sharedWrites=sharedWrites+1;self.opacity=v end
function panel:SetVisibility(v)sharedWrites=sharedWrites+1;self.visibility=v end
function panel:SetRenderTranslation(v)sharedWrites=sharedWrites+1;self.offset=v end
function panel:GetClass()return {GetFName=function()return {ToString=function()return 'WBP_Spellcasting_MainPanel_C' end}end}end
function panel:GetFullName()return 'WBP_Spellcasting_MainPanel_C /Engine/Transient.Panel_0' end
local radial=obj('radial');radial.Slices={GetArrayNum=function()return 12 end};radial.RadialSlice_0={SpellSlotNum=0}
-- Build 27268064: the native switcher displays one of two children of this panel.
panel.SpellRadialWidget=radial
panel.EmoteRadialWidget=obj('emotes')
function radial:SetRenderOpacity(v)self.opacity=v;panelWrites=panelWrites+1;opacityWrites=opacityWrites+1 end
function radial:SetVisibility(v)self.visibility=v;panelWrites=panelWrites+1;visibilityWrites=visibilityWrites+1 end
function radial:GetVisibility()return self.visibility or 4 end
function radial:SetRenderTranslation(v)self.offset=v;panelWrites=panelWrites+1;translationWrites=translationWrites+1 end
radial.SpellbookSelector={RadioGroup={GetSelectedValue=function()return book end}}
radial.RequirementText={GetText=function()return {ToString=function()return '-'end}end}
function radial:GetOuter()return {GetOuter=function()return panel end}end
function radial:GetFullName()return 'WBP_SurvivalSorcery_RadialSelector_C /Engine/Transient.GameEngine_0.Radial_0' end
function radial:StopRadialSelection()end
function radial:HighlightSlice()end
function radial:InvalidSelectAudioTrigger()end
function radial:SelectSlice()
 if denied then return end
 native=false
 if instant then return end
 pc.CurrentInputMode=obj(aim and 'DIM_SpellPlacementMode' or 'DIM_SpellcastingMode')
end
local isOpenCalls=0
local input=obj('input');function input:IsOpen()isOpenCalls=isOpenCalls+1;return native end
function input:GetFullName()return 'InputManagerUIAPI /Engine/Transient.GameEngine_0.InputManagerUIAPI_1' end
-- (0.4.5) the class default object and an archetype radial come first in FindAllOf: never bound
local defaultInput=obj('default-input');function defaultInput:GetFullName()return 'InputManagerUIAPI /Script/Dominion.Default__InputManagerUIAPI' end
function defaultInput:IsOpen()error('IsOpen on the class default object') end
local archRadial=obj('arch-radial');archRadial.Slices={GetArrayNum=function()return 12 end}
function archRadial:GetFullName()return 'WBP_SurvivalSorcery_RadialSelector_C /Game/UI/HUD/WBP_X.WBP_X_C:WidgetTree.Radial' end
function archRadial:GetOuter()error('archetype radial read') end
function input:CloseWidgetIfOpen()native=false;pc.CurrentInputMode=obj('DIM_Gameplay')end
function input:OpenWidgetIfClosed()native=true end
local lib=obj('lib');function lib:SetInputMode_UIOnlyEx()end;function lib:SetInputMode_GameOnly()end
function lib:SetInputMode_GameAndUIEx()end
function lib:GetGameTimeInSeconds()return clock end
function lib:GetViewportScale()return 1 end
-- Long-lived objects are re-resolved by object path (hash lookup), as in game.
local PC_PATH,MAGIC_PATH='/Game/Maps/W.W:PersistentLevel.BP_PlayerController_C_0','/Game/Maps/W.W:PersistentLevel.Char_0.Magic'
local pcAtPath -- nil: the controller itself; false: gone; or a replacement object
local panelPathLookups=0
function pc:GetFullName()return 'BP_PlayerController_C '..PC_PATH end
local magicComponentLookups=0
function StaticFindObject(path)
 if path=='/Script/Engine.KismetSystemLibrary:IsValid' then return function(_,o)return o and o:IsValid() and not o.retired end end
 if path=='/Engine/Transient.Panel_0' then panelPathLookups=panelPathLookups+1;return panelAlive and panel or nil end
 if path==PC_PATH then if pcAtPath==nil then return pc end;return pcAtPath or nil end
 if path==MAGIC_PATH then return magicAtPath end
 return lib
end
function LoadAsset()return lib end
function FindFirstOf(name)if name=='BP_PlayerController_C' then return pc else return input end end
local castTimes={}
local magic=obj('magic');function magic:GetOwner()return pc.Pawn end
function magic:GetFullName()return 'PlayerUtilityMagicComponent '..MAGIC_PATH end
magicAtPath=magic
pc.Pawn.GetComponentByClass=function()magicComponentLookups=magicComponentLookups+1;return magic end
magic.LastCastTimeBySpellData={ForEach=function(_,fn)for d,t in pairs(castTimes)do fn({get=function()return d end},{get=function()return t end})end end}
function FindAllOf(name)if name=='PlayerUtilityMagicComponent' then return {magic} end;if name=='InputManagerUIAPI' then return {defaultInput,input} end;return {archRadial,radial}end
local failView=false
local callback,keys
keys={};function RegisterKeyBind(key,fn)keys[key]=fn end
function LoopInGameThreadWithDelay(_,fn)callback=fn;return 1 end
function CancelDelayedAction()end
local catalogueScans=0
local shortcutTestConfig,shortcutSample,closedShortcutQueries,extraRecords=nil,{},0,nil
local recastTestConfig
function dofile(path)
 if path:find('/recast.lua',1,true) and recastTestConfig then
  local R=realDofile(path);R.load=function()return R.parse(recastTestConfig)end;return R
 end
 if path:find('/shortcuts.lua',1,true) and shortcutTestConfig then
  local S=realDofile(path);S.load=function()return S.parse(shortcutTestConfig)end;return S
 end
 if path:find('/input.lua',1,true)then return function()return {new=function()return {
  sample=function()local s={x=0,y=0};for k,v in pairs(padSample)do s[k]=v end;return s end, device=function()return usingPad,'xbox' end,
  shortcuts=function(closed)if closed then closedShortcutQueries=closedShortcutQueries+1 end;return shortcutSample end,
  capture=function()captured=true end,release=function()captured=false end,shutdown=function()captured=false end,
 }end}end end
 if path:find('/catalogue.lua',1,true)then return function()return {
    scan=function(isUnlocked)
     catalogueScans=catalogueScans+1
     record.unlocked=isUnlocked(nil,record.data)==true
     local list={record}
     for _,extra in ipairs(extraRecords or {}) do
      extra.unlocked=isUnlocked(nil,extra.data)==true
      list[#list+1]=extra
     end
     return model.catalogue(list),{}
    end,
  refresh=function(groups,isUnlocked)
   for _,group in ipairs(groups)do
    group.available=0
    for _,spell in ipairs(group.spells)do
     spell.unlocked=isUnlocked(spell)==true
     if spell.unlocked then group.available=group.available+1 end
    end
   end
   return groups
  end,
 }end end
 if path:find('/view.lua',1,true)then return function()return {new=function()
  assert(not failView,'test missing artwork')
  local sized=false
  return {root=obj("root"),width=1920,height=1080,scale=1,offsetY=0,
   show=function()sized=true end,hide=function()end,resize=function()sized=true end,
   pointer=function()assert(sized,'first-use pointer needs viewport layout');return x,y end,draw=function()end}
 end}end end
 return realDofile(path)
end
local mod=realDofile(root..'/Scripts/main.lua')
local function ticks(n)for _=1,n or 1 do clock=clock+.016;callback();assert(not mod.disabled,'adapter disabled')end end
-- (0.4.5) world entry settle: nothing is called on the world in the first 5 s after the player's pawn appears
native=true;ticks(300);assert(not mod.open and isOpenCalls==0 and panelWrites==0,'no world calls during the settle');native=false
ticks(30);assert(isOpenCalls>0,'bound after the settle, through the live input API (not the class default)')
assert(mod.radial==radial,'the live radial, not the archetype')
print('PASS: 0.4.5 settle: no world calls in the first 5 s; binds the live input API and radial, never Default__/archetypes')
local function open()
 native=true;x,y=0,0;ticks(4);assert(mod.open)
 x,y=0,-202;ticks(20);x,y=0,-344;ticks(2)
end
local function select()keys[1]();ticks(1)end
local function finish()pc.CurrentInputMode=obj('DIM_Gameplay');ticks(25)end
local function sameSlots(expectedIndex,expected)
 for i=1,48 do assert(component.SelectedSpells[i]==(i==expectedIndex and expected or original),'unexpected slot '..i)end
end
assert(sharedWrites==0,'H: binding must not hide or move the shared emote panel')
assert(radial.opacity==0 and radial.offset.X<0,'the stock spell selector stays parked')
-- Denied cast retains the UI and all slots.
local scansBeforeOpen=catalogueScans
denied=true;local opacityBeforeOpen,translationBeforeOpen,visibilityBeforeOpen=opacityWrites,translationWrites,visibilityWrites
local panelChecksBeforeOpen=panelPathLookups
open();assert(opacityWrites==opacityBeforeOpen and translationWrites==translationBeforeOpen and visibilityWrites==visibilityBeforeOpen,'offscreen mode avoids redundant native panel writes');assert(panelPathLookups==panelChecksBeforeOpen+1,'offscreen mode: one parent-panel liveness check (kept guard), no re-hide')
assert(catalogueScans>scansBeforeOpen,'first open scans the world catalogue');local scansAfterOpen=catalogueScans;local checksAfterFirstOpen=unlockChecks;select();assert(unlockChecks==checksAfterFirstOpen+1,'cast revalidates the selected spell');assert(mod.open);sameSlots();keys[0x1B]();ticks();assert(not mod.open)
-- Book two uses array index 13, while the native notification takes relative 0.
denied=false;aim=true;book=1;mod.cfg.KeepNativeHidden=false;local opacityBeforeOpen,translationBeforeOpen,visibilityBeforeOpen=opacityWrites,translationWrites,visibilityWrites;local checksBeforeReopen,panelChecksBeforeReopen=unlockChecks,panelPathLookups
open();assert(opacityWrites>opacityBeforeOpen and translationWrites==translationBeforeOpen and visibilityWrites>visibilityBeforeOpen,'visible native panel mode hides by visibility and opacity, no translation');assert(panelPathLookups>panelChecksBeforeReopen,'visible native panel mode validates the parent before hiding');assert(catalogueScans==scansAfterOpen,'reopen refreshes unlocks without rescanning');assert(unlockChecks==checksBeforeReopen,'reopen does not sweep unlock state');select();assert(not mod.open);sameSlots(13,spell)
ticks(50);sameSlots(13,spell);finish();sameSlots()
-- Cancelling native placement restores the book, too.
open();select();component:CancelSpellcasting();ticks(25);sameSlots()
-- Empty slots round-trip correctly (including the fourth book).
book=3;component.SelectedSpells[37]=empty;open();select();sameSlots(37,spell);finish();sameSlots(37,empty)
component.SelectedSpells[37]=original
-- A newer server update wins over our saved slot.
book=0;open();assert(panel.opacity==0 and panel.offset.X<0);select();assert(panel.opacity==1 and panel.offset.X==0,'accepted cast restores parent panel');component.SelectedSpells[1]=newer;finish();sameSlots(1,newer);component.SelectedSpells[1]=original
-- Changing books during targeting must restore the old book, not clobber the new one.
book=1;open();select();sameSlots(13,spell);book=2;finish();sameSlots();book=0
-- Locked entries and non-target areas never start a temporary selection.
record.unlocked=false;open();local before=calls;select();assert(calls==before and mod.open)
record.unlocked=true;x,y=0,0;ticks();select();assert(calls==before)
padSample={open=true};ticks();assert(not mod.open);padSample={}
-- Reload/shutdown during targeting cancels and restores before stopping.
open();select();sameSlots(1,spell);mod.shutdown();sameSlots()
-- Cooldown timers: only a confirmed aimed cast or an instant cast starts one;
-- a cancelled aim does not. The timer is display-only and never blocks a cast.
mod=realDofile(root..'/Scripts/main.lua');ticks(340)
record.cooldown=30;aim=true;book=0
local function cd()return mod.cooldowns:remaining(record,clock)end
open();select();ticks(3);component:CancelSpellcasting();ticks(25);assert(cd()==0,'cancelled aim starts no cooldown');sameSlots()
open();select();ticks(3);padSample={mouseLeft=true};ticks(2);padSample={};finish();assert(cd()>25,'confirmed aim starts cooldown');sameSlots()
mod.cooldowns:clear(record);aim=false;instant=true
open();select();ticks(25);assert(cd()>25,'instant cast starts cooldown');sameSlots()
-- Instant spells can spend their animation in SpellcastingMode, without a
-- second confirmation or a replicated cast-time entry on a joined client.
mod.cooldowns:clear(record);instant=false;spell.CastType=0
open();select();ticks(3);finish()
assert(cd()>25,'instant animation starts timer without another click or native stamp');sameSlots()
mod.cooldowns:clear(record);spell.CastType=3
open();select();ticks(3);finish()
assert(cd()==0,'movement-then-cast still requires confirmation')
spell.CastType=nil;instant=true
open();select();ticks(25)
-- The game decides: a spell the estimate shows on cooldown is still attempted.
-- When the game refuses it, the wheel stays open and says when it's ready.
denied=true;before=calls;open();select();assert(calls>before and mod.open,'the native attempt is made, not blocked by the estimate')
assert(mod.message:find('On cooldown'),'cooldown message after the game refused');assert(cd()>20,'a refusal keeps the timer');keys[0x1B]();ticks();denied=false
-- Native sync: a cast stamped in the game's LastCastTimeBySpellData (e.g. before
-- loading in) shows its remaining time when the wheel opens; expired ones clear.
mod.cooldowns:clear(record);castTimes[spell]=clock-10
open();assert(math.abs(cd()-20)<1,'synced from the native cast time');keys[0x1B]();ticks()
castTimes[spell]=clock-40;open();assert(cd()==0,'expired native cooldown is clear');keys[0x1B]();ticks()
castTimes={};instant=false;record.cooldown=0;mod.shutdown()
-- A cast may complete without a second sampled click (animation or native
-- input). The game's timestamp must reach the timer with the wheel CLOSED.
mod=realDofile(root..'/Scripts/main.lua');ticks(340)
record.cooldown=30;aim=false;instant=false
open();select();ticks(3);castTimes[spell]=clock;finish();ticks(70)
assert(not mod.open and cd()>27,'closed wheel observes completed native cast')
-- Server cooldown notices can arrive after the wheel closes, too.
mod.cooldowns:clear(record);castTimes={}
mod.cooldownNotices[#mod.cooldownNotices+1]={address='spell',since=10};ticks()
assert(not mod.open and math.abs(cd()-20)<.1,'closed wheel applies server notice')
mod.shutdown();record.cooldown=0
-- 0.4.2 (report: cooldowns shown and casts refused with UtilitySpellsNoCooldown on
-- a client). That mod rewrites LastCastTimeBySpellData to -1e9 every 500 ms, so the
-- game accepts every cast; on a joined client the map may hold no entry at all.
mod=realDofile(root..'/Scripts/main.lua');ticks(340)
record.cooldown=30;instant=true;aim=false;book=0
-- (a) No native entry (joined client): the first cast starts the estimate...
open();select();ticks(25);assert(cd()>25,'first cast starts the estimate')
-- ...but the game accepts the next cast: it must be attempted, and the estimate dropped.
before=calls;open();select();assert(calls>before and not mod.open,'game-accepted cast goes through');ticks(25)
assert(cd()==0,'accepted while the estimate ran: estimate dropped, no new timer')
open();assert(cd()==0,'still nothing shown on the next open');select();ticks(25);assert(cd()==0,'no timer on later casts');sameSlots()
-- (b) A real refusal from the game (its cooldown notice) shows the game's time again.
denied=true;open();select();assert(mod.open)
mod.cooldownNotices[#mod.cooldownNotices+1]={address='spell',since=10};ticks()
assert(math.abs(cd()-20)<1,'the notice sets the remaining time');assert(mod.message:find('On cooldown'),'notice message');keys[0x1B]();ticks();denied=false
mod.cooldowns:clear(record);open();select();ticks(25);assert(cd()>25,'after a refusal the estimate is trusted again')
-- (b2) Once waived, the game's own cast times don't bring the timer back (Creative
-- worlds and no-cooldown setups record casts but don't enforce them)...
mod.cooldowns:waive(record);castTimes[spell]=clock-1;open();assert(cd()==0,'waived: native stamp ignored');keys[0x1B]();ticks()
-- ...until the game refuses the spell: then its cast time shows again.
denied=true;open();select();assert(mod.open and cd()>25,'refusal: native time trusted again');assert(mod.message:find('On cooldown'),'refusal message with time')
keys[0x1B]();ticks();denied=false;castTimes={};mod.cooldowns:clear(record)
-- (c) Solo/host with the mod: the native stamp is rewritten to -1e9: nothing shown.
castTimes[spell]=-1e9;open();assert(cd()==0,'rewritten native stamp clears the estimate');select();assert(not mod.open);ticks(25)
castTimes={};mod.cooldowns:clear(record)
-- (d) The duration is read live from the data asset: zero (another mod) = no cooldown.
spell.CooldownDuration=0;open();select();ticks(25);assert(cd()==0,'live duration 0 starts no timer')
castTimes[spell]=clock-1;open();assert(cd()==0,'live duration 0 ignores native stamps');keys[0x1B]();ticks();castTimes={}
spell.CooldownDuration=40;open();select();ticks(25);assert(cd()>35 and cd()<=40,'live duration used, not the catalogue value')
spell.CooldownDuration=nil;mod.cooldowns:clear(record)
-- (e) ShowCooldowns=false: no timers, no cooldown text; casts still go to the game.
mod.cfg.ShowCooldowns=false;open();select();ticks(25);assert(cd()==0,'overlay off: no timer')
castTimes[spell]=clock-1;open();assert(cd()==0,'overlay off: no native sync');keys[0x1B]();ticks();castTimes={}
denied=true;open();select();mod.cooldownNotices[#mod.cooldownNotices+1]={address='spell',since=1};ticks()
assert(cd()==0 and not (mod.message or ''):find('Ready in'),'overlay off: no countdown text');keys[0x1B]();ticks();denied=false
mod.cfg.ShowCooldowns=true
castTimes={};instant=false;record.cooldown=0;mod.shutdown()
-- A destroyed native panel is never written to again (native fault, 0.4.0
-- crash dump 2026-10-12), the mod stays enabled, and a live panel is used again.
mod=realDofile(root..'/Scripts/main.lua');ticks(340)
open();assert(mod.open)
panelAlive=false;local writes=panelWrites
ticks(60);assert(panelWrites==writes,'no writes to a dead panel');assert(not mod.disabled)
select();assert(panelWrites==writes and not mod.disabled,'selecting with a dead panel is safe')
native=false;ticks(30)
panelAlive=true;native=true;ticks(30);assert(mod.open,'reopens once the panel is live again');keys[0x1B]();ticks();mod.shutdown()
-- A live parent can already own a different selector after a HUD rebuild.
for _,retired in ipairs({false,true}) do
 mod=realDofile(root..'/Scripts/main.lua');ticks(340);open()
 local before=panelWrites
 if retired then radial.retired=true else panel.SpellRadialWidget=obj('new child') end
 mod.close()
 assert(not mod.radial and panelWrites==before,'no writes to a retired or detached spell selector')
 radial.retired=nil;panel.SpellRadialWidget=radial
 ticks(30);assert(mod.radial==radial);mod.shutdown()
end
do
 local castCount=calls
 for _,park in ipairs({true,false}) do
  mod=realDofile(root..'/Scripts/main.lua');mod.cfg.KeepNativeHidden=park
  native=false;pc.CurrentInputMode=obj('DIM_Gameplay');ticks(340)
  -- Direct H, including a build where the shared panel reports spellcasting open.
  local sharedBeforeDirectH=sharedWrites
  for _,both in ipairs({false,true}) do
   pc.CurrentInputMode=pc.EmotesInputMode;native=both;ticks(12)
   assert(not mod.open and not captured and pc.CurrentInputMode==pc.EmotesInputMode)
   keys[1]();keys[0x1B]();ticks()
   assert(not mod.open and calls==castCount and sharedWrites==sharedBeforeDirectH)
   native=false;pc.CurrentInputMode=obj('DIM_Gameplay');ticks(3)
  end
  -- H while browsing spells: parent panel is parked while open to block native
  -- Border_35 click interception, then immediately restored on H without leaking clicks.
  open();assert(panel.opacity==0 and panel.offset.X<0,'open parks parent panel offscreen')
  keys[1]();pc.CurrentInputMode=pc.EmotesInputMode;ticks(12)
  assert(not mod.open and not captured and calls==castCount and #mod.queue==0)
  assert(pc.CurrentInputMode==pc.EmotesInputMode and panel.opacity==1 and panel.offset.X==0,'H restores parent panel')
  -- Q can switch back without the parent ever closing.
  pc.CurrentInputMode=obj('DIM_Gameplay');ticks(3);assert(mod.open and captured and panel.opacity==0 and panel.offset.X<0)
  padSample={emote=true};ticks(3);assert(not mod.open and not captured and panel.opacity==1 and panel.offset.X==0)
  pc.CurrentInputMode=pc.EmotesInputMode;ticks(4);padSample={};ticks()
  native=false;pc.CurrentInputMode=obj('DIM_Gameplay');padSample={emote=true};ticks(3)
  assert(not mod.open and not captured,'a gameplay X after emotes must not open spells')
  padSample={};ticks();open()
  -- A switch that did not open emotes must not leave the player captured.
  padSample={emote=true};ticks();native=false;padSample={};ticks(50)
  assert(not mod.open and not captured and not pc.bShowMouseCursor and panel.opacity==1 and panel.offset.X==0)
  open();assert(panel.opacity==0 and panel.offset.X<0);keys[0x1B]();ticks();sameSlots()
  assert(not mod.open and calls==castCount and panel.opacity==1 and panel.offset.X==0,'Esc restores parent panel')
  mod.shutdown()
  assert(panel.opacity==1 and panel.offset.X==0,'shutdown restores parent panel')
  assert(radial.opacity==1 and radial.offset.X==0 and radial:GetVisibility()==4)
 end
 print('PASS: native H, Q to H and back, controller handoff and gameplay X in both suppression modes')
end
do
 local gameOnlyCalls,closeWidgetCalls=0,0
 local origGameOnly,origClose=lib.SetInputMode_GameOnly,input.CloseWidgetIfOpen
 function lib:SetInputMode_GameOnly(...) gameOnlyCalls=gameOnlyCalls+1;return origGameOnly(self,...) end
 function input:CloseWidgetIfOpen(...) closeWidgetCalls=closeWidgetCalls+1;return origClose(self,...) end
 mod=realDofile(root..'/Scripts/main.lua');ticks(340)
 -- Native spell hotkey casts while the wheel is open: placement/casting modes
 -- must dismiss BetterSpellWheel without GameOnly, CloseWidget, or cursor lock.
 for _,modeId in ipairs({'DIM_SpellPlacementMode','DIM_SpellcastingMode'}) do
  for _,staleNative in ipairs({false,true}) do
   pc.CurrentInputMode=obj('DIM_RadialMenu');open();assert(mod.open and captured)
   gameOnlyCalls,closeWidgetCalls=0,0
   pc.bShowMouseCursor=false;native=staleNative;pc.CurrentInputMode=obj(modeId)
   ticks(15)
   assert(not mod.open and not captured,'native hotkey ('..modeId..') yields custom wheel')
   assert(panel.opacity==1 and panel.offset.X==0,'native hotkey yield restores parent panel')
   assert(pc.CurrentInputMode:GetFName():ToString()==modeId,'native casting mode stays intact')
   assert(not pc.bShowMouseCursor,'custom wheel must not re-enable cursor during native cast')
   assert(gameOnlyCalls==0 and closeWidgetCalls==0,'yield must not call GameOnly or CloseWidget')
   native=false;pc.CurrentInputMode=obj('DIM_Gameplay');ticks(3)
  end
 end
 -- Native radial closes straight back to gameplay after DIM_RadialMenu was seen.
 pc.CurrentInputMode=obj('DIM_RadialMenu');open();assert(mod.open and captured)
 gameOnlyCalls,closeWidgetCalls=0,0
 pc.bShowMouseCursor=false;native=false;pc.CurrentInputMode=obj('DIM_Gameplay')
 ticks(15)
 assert(not mod.open and not captured and not pc.bShowMouseCursor,'leaving DIM_RadialMenu closes wheel')
 assert(gameOnlyCalls==0 and closeWidgetCalls==0,'leaving DIM_RadialMenu yields without forcing GameOnly')
 -- Reopening works cleanly after a native hotkey yield.
 pc.CurrentInputMode=obj('DIM_RadialMenu');open();assert(mod.open and captured)
 keys[0x1B]();ticks();assert(not mod.open)
 pc.CurrentInputMode=obj('DIM_Gameplay');mod.shutdown()
 lib.SetInputMode_GameOnly,input.CloseWidgetIfOpen=origGameOnly,origClose
 print('PASS: native hotkey yield (SpellPlacement/Spellcasting/leaving DIM_RadialMenu) closes wheel cleanly')
end
-- The optional TEST console probe must report an invisible shared panel or
-- an empty selector without changing any widget, even during a rebuild.
do
 local originalFind=FindAllOf
 function FindAllOf(name)
  if name=='WBP_Spellcasting_MainPanel_C' then return {panel} end
  return originalFind(name)
 end
 mod=realDofile(root..'/Scripts/main.lua');ticks(340)
 local probe=root..'/tests/probe_emotes.lua'
 local emotes=panel.EmoteRadialWidget
 panel.WidgetSwitcher=obj('switcher')
 panel.WidgetSwitcher.GetActiveWidgetIndex=function()return 1 end
 local slices=6
 emotes.Slices={GetArrayNum=function()return slices end}
 for _,o in ipairs({panel,radial,emotes}) do
  o.RenderTransform={Translation=o.offset or {X=0,Y=0}}
  o.GetVisibility=o.GetVisibility or function()return 4 end
  o.GetRenderOpacity=function(self)return self.opacity or 1 end
 end
 local before,sharedBefore=panelWrites,sharedWrites
 local status=realDofile(probe)
 assert(status:find('custom=false switch=1 slices=6',1,true))
 assert(status:find('spells visibility=4 opacity=0.00 offset=-20000,-20000',1,true))
 panel.opacity=0;slices=0
 status=realDofile(probe)
 assert(status:find('slices=0',1,true) and status:find('panel visibility=4 opacity=0.00',1,true))
 panel.opacity=nil;emotes.retired=true
 assert(not pcall(realDofile,probe) and before==panelWrites and sharedWrites==sharedBefore)
 emotes.retired=nil;FindAllOf=originalFind;mod.shutdown()
end
-- Controller opens via native wheel, selects a skill, enters, and casts once.
mod=realDofile(root..'/Scripts/main.lua');usingPad=true;padSample={};ticks(320);native=true;x,y=0,0;ticks(20)
assert(mod.open and captured and mod.state.input=='controller')
padSample={x=0,y=-1};ticks(2);assert(mod.state.group==1 and not mod.state.spell)
padSample={accept=true};ticks();assert(mod.open and mod.state.spell==1)
ticks(20);sameSlots() -- a held A must not cast the highlighted first spell
padSample={};ticks();padSample={accept=true};ticks();assert(not mod.open);sameSlots(1,spell)
padSample={};finish();sameSlots()
-- B first backs out of spells, then closes; held B cannot do both.
native=true;ticks(20);padSample={x=0,y=-1};ticks();padSample={accept=true};ticks()
padSample={};ticks();padSample={back=true};ticks();assert(mod.open and not mod.state.spell)
ticks(20);assert(mod.open);padSample={};ticks();padSample={back=true};ticks();assert(not mod.open)
-- Mouse takes over only after real movement, not its stationary cached location.
padSample={};native=true;ticks(20);padSample={x=0,y=-1};ticks();padSample={};ticks()
assert(mod.state.input=='controller');x,y=0,-202;ticks(20);assert(mod.state.input=='mouse')
x,y=0,-344;ticks();select();assert(not mod.open);padSample={};finish();sameSlots()
-- Hidden-cursor handoff also works from raw MouseX without position change.
usingPad=true;padSample={};native=true;ticks(20);assert(mod.state.input=='controller')
padSample={mx=4};ticks();assert(mod.state.input=='mouse')
usingPad=false;padSample={};mod.shutdown()
-- 0.4.3 review: an instant spell's animation can't be cancelled, so a back/Esc
-- press during it does not stop its timer.
mod=realDofile(root..'/Scripts/main.lua');ticks(340)
record.cooldown=30;aim=false;instant=false;spell.CastType=0
open();select();ticks(3);padSample={back=true};ticks(2);padSample={};finish()
assert(cd()>25,'instant cast ignores cancel input');sameSlots()
spell.CastType=nil;mod.cooldowns:clear(record)
-- Perf: a closed wheel scans no objects, reads no game time and samples no input.
local counts={}
local function counted(name,fn) return function(...) counts[name]=(counts[name] or 0)+1;return fn(...) end end
local findAll,findFirst,findStatic,gameTimeFn,isOpen=FindAllOf,FindFirstOf,StaticFindObject,lib.GetGameTimeInSeconds,input.IsOpen
FindAllOf=counted('FindAllOf',findAll);FindFirstOf=counted('FindFirstOf',findFirst)
StaticFindObject=counted('StaticFindObject',findStatic)
lib.GetGameTimeInSeconds=counted('GetGameTimeInSeconds',gameTimeFn);input.IsOpen=counted('IsOpen',isOpen)
-- (a) Path-lookup fallback (no verified local player): the 0.4.6 behaviour.
mod.shutdown();mod=realDofile(root..'/Scripts/main.lua');ticks(340)
open();keys[0x1B]();ticks();assert(not mod.open and mod.state)
ticks(700) -- past the post-activity cooldown watch window
counts={}
ticks(625) -- ten seconds
assert((counts.FindAllOf or 0)==0,'fallback, closed wheel: no FindAllOf')
assert((counts.FindFirstOf or 0)<=5,'fallback, closed wheel: controller re-verified at most every 2 s, got '..tostring(counts.FindFirstOf))
assert((counts.GetGameTimeInSeconds or 0)==0,'closed wheel: no game-time reads without a notice or a recent cast')
assert(counts.IsOpen==625,'closed wheel: one native open check per tick')
-- The controller is checked by path every tick: a replacement or removal at
-- that path is noticed on the next tick, not after the 2 s verification.
counts={};pcAtPath=obj('pc-replacement');ticks();assert(counts.FindFirstOf==1,'fallback: replaced controller: rescan at once')
pcAtPath=nil;ticks(130);counts={};pcAtPath=false;ticks();assert(counts.FindFirstOf==1,'fallback: controller path gone: rescan at once')
pcAtPath=nil;ticks(130);mod.shutdown()
print('PASS: path-lookup fallback keeps the 0.4.6 controller checks')
-- (b) 0.4.7: the controller is checked through the engine's local player. A
-- closed wheel makes no object lookups at all: on pre-September-2026 UE4SS each one walks
-- every object (about 12 ms on a reporter's PC, every tick in 0.4.2-0.4.6).
pc.Player=localPlayer
mod=realDofile(root..'/Scripts/main.lua');ticks(340)
open();keys[0x1B]();ticks();assert(not mod.open and mod.state)
ticks(700)
counts={}
ticks(625)
assert((counts.FindAllOf or 0)==0 and (counts.FindFirstOf or 0)==0 and (counts.StaticFindObject or 0)==0,
 'closed wheel: no FindAllOf/FindFirstOf/StaticFindObject, got '..tostring(counts.FindAllOf)..'/'..tostring(counts.FindFirstOf)..'/'..tostring(counts.StaticFindObject))
assert((counts.GetGameTimeInSeconds or 0)==0,'closed wheel: no game-time reads without a notice or a recent cast')
assert(counts.IsOpen==625,'closed wheel: one native open check per tick')
-- A replaced controller is noticed on the next tick and never called again; the
-- new one is taken from the local player (no scan) once its pawn has settled.
local other=obj('pc-replacement');other.GetClass=pc.GetClass
other.Pawn=empty -- (a fresh controller before its pawn is possessed)
counts={};isOpenCalls=0;localPlayer.PlayerController=other;ticks()
assert(mod.radial==nil and isOpenCalls==0,'replaced controller: unbound at once, old one not called')
assert((counts.FindFirstOf or 0)==0,'replaced controller: no scan, the local player names the new one')
localPlayer.PlayerController=nil;ticks(5);assert(mod.radial==nil,'no controller: stays unbound')
localPlayer.PlayerController=pc;ticks(340);assert(mod.radial==radial,'rebinds the current controller after the settle')
assert((counts.FindFirstOf or 0)==0,'rebind without a FindFirstOf scan')
-- A menu controller (another class) is never bound.
local menu=obj('menu-pc');menu.GetClass=function()return classNamed('BP_MenuPlayerController_C')end;menu.Pawn=obj('menu-pawn')
localPlayer.PlayerController=menu;ticks(340);assert(mod.radial==nil,'menu controller class: not bound')
localPlayer.PlayerController=pc;ticks(340);assert(mod.radial==radial)
-- A new pawn (respawn) is noticed on the next tick: the catalogue is rescanned.
local scansBeforeRespawn=catalogueScans
local pawnBefore=pc.Pawn;pc.Pawn=obj('pawn-respawn');pc.Pawn.GetComponentByClass=pawnBefore.GetComponentByClass;ticks()
native=true;ticks(4);assert(mod.open,'still opens after a respawn');keys[0x1B]();ticks()
assert(catalogueScans==scansBeforeRespawn+1,'respawn: catalogue rescanned')
pc.Pawn=pawnBefore;ticks(2)
-- ...but a notice arriving while closed is still applied, and opening syncs at once.
record.cooldown=30
mod.cooldownNotices[#mod.cooldownNotices+1]={address='spell',since=10};ticks()
assert(math.abs(cd()-20)<.1,'closed: queued notice applied')
mod.cooldowns:clear(record);castTimes[spell]=clock-5;counts={}
open();assert(math.abs(cd()-25)<1,'open syncs immediately');keys[0x1B]();ticks()
castTimes={};mod.cooldowns:clear(record);record.cooldown=0
-- The magic component comes from the live pawn on each sync, never from an
-- object-path lookup; a new pawn (respawn) is asked, too. No FindAllOf.
counts={};magicComponentLookups=0;record.cooldown=30;aim=false;instant=true;local panelBefore=panelPathLookups
open();select();ticks(25);keys[0x1B]();ticks(130)
assert((counts.FindAllOf or 0)==0 and magicComponentLookups>=1,'magic component resolved by the pawn')
assert((counts.StaticFindObject or 0)==panelPathLookups-panelBefore,'only the native panel guard looks objects up (open/cast/close), got '..tostring(counts.StaticFindObject)..' vs '..(panelPathLookups-panelBefore))
assert(panelPathLookups-panelBefore<=3,'panel guard: at most one lookup per open, cast and close, got '..(panelPathLookups-panelBefore))
local lookups=magicComponentLookups
local oldPawn=pc.Pawn;pc.Pawn=obj('pawn-2');pc.Pawn.GetComponentByClass=oldPawn.GetComponentByClass
open();keys[0x1B]();ticks()
assert(magicComponentLookups>lookups and (counts.FindAllOf or 0)==0,'new pawn: component asked from it')
pc.Pawn=oldPawn;ticks(2);instant=false;record.cooldown=0;mod.cooldowns:clear(record)
-- One parent-panel check per tick at most: open, cast and close each cost one.
counts={};native=true;x,y=0,0;ticks(4);assert(mod.open);local checksOpen=counts.StaticFindObject or 0
keys[0x1B]();ticks();assert((counts.StaticFindObject or 0)-checksOpen<=1,'close: one panel check')
assert(checksOpen<=1,'open: one panel check, got '..checksOpen)
-- Unbound (menu/loading): no scans at all once the local player is known.
local pawn=pc.Pawn;pc.Pawn=nil;ticks(5);counts={}
ticks(125)
assert((counts.FindFirstOf or 0)==0 and (counts.FindAllOf or 0)==0,'unbound: no scans, got '..tostring(counts.FindFirstOf))
pc.Pawn=pawn;ticks(340);native=true;ticks(4);assert(mod.open,'rebinds after the pawn returns (after the 5 s settle)');keys[0x1B]();ticks()
-- The local player itself gone: back to the FindFirstOf scan, throttled.
local lpValid=localPlayer.IsValid;localPlayer.IsValid=function()return false end
pc.Pawn=nil;ticks(5);counts={};ticks(125)
assert((counts.FindFirstOf or 0)>=1 and counts.FindFirstOf<=9,'no local player: throttled scans, got '..tostring(counts.FindFirstOf))
localPlayer.IsValid=lpValid;pc.Pawn=pawn;ticks(340);native=true;ticks(4);assert(mod.open);keys[0x1B]();ticks()
mod.shutdown();pc.Player=nil
print('PASS: 0.4.7 closed wheel: no object lookups per tick; local-player controller check notices replacement/removal/respawn at once; magic component and panel checks without per-call lookups')
FindAllOf,FindFirstOf,StaticFindObject,lib.GetGameTimeInSeconds,input.IsOpen=findAll,findFirst,findStatic,gameTimeFn,isOpen
-- PR6 port: the catalogue is cached per world; unlocks and cooldowns stay fresh.
mod=realDofile(root..'/Scripts/main.lua');ticks(340);aim=false;instant=true;denied=false;book=0;record.cooldown=0;record.unlocked=true
local scans=catalogueScans
open();keys[0x1B]();ticks();open();keys[0x1B]();ticks()
assert(catalogueScans==scans+1,'one catalogue scan per world, not per open')
local pawnBack=pc.Pawn;pc.Pawn=nil;ticks(20);pc.Pawn=pawnBack;ticks(340)
open();keys[0x1B]();ticks();assert(catalogueScans==scans+2,'unbind/rebind clears the cached catalogue')
local oldPawn=pc.Pawn;pc.Pawn=obj('pawn-respawned');pc.Pawn.GetComponentByClass=oldPawn.GetComponentByClass;ticks(340)
open();keys[0x1B]();ticks();assert(catalogueScans==scans+3,'same controller, new pawn: catalogue scanned again')
pc.Pawn=oldPawn;ticks(340);open();keys[0x1B]();ticks();assert(catalogueScans==scans+4)
-- Closing with the native panel gone never asks the native wheel whether it is open.
open();panelAlive=false;local isOpenBefore=isOpenCalls;mod.close();assert(isOpenCalls==isOpenBefore and not mod.open,'close: panel guard before IsOpen')
panelAlive=true;ticks(30)
open();keys[0x1B]();ticks();assert(catalogueScans==scans+5,'a rebuilt native panel rebinds and rescans')
-- Hover refresh: at most once per 10 s per skill.
local checks=unlockChecks
open();keys[0x1B]();ticks();assert(unlockChecks==checks,'no unlock sweep within 10 s of the scan')
ticks(700);checks=unlockChecks;open();assert(unlockChecks==checks+1,'hovering a skill after 10 s refreshes its spells');keys[0x1B]();ticks()
checks=unlockChecks;open();keys[0x1B]();ticks();assert(unlockChecks==checks,'throttled again')
-- A controller that fails its path check is never used for the refresh.
ticks(700);pcAtPath=false;checks=unlockChecks;open();assert(unlockChecks==checks,'no refresh through an unverified controller');keys[0x1B]();ticks();pcAtPath=nil;ticks(130)
-- Unlock state changed in the game since the last refresh: selection decides.
gameUnlocked=false;ticks(700);open();keys[0x1B]();ticks();assert(record.unlocked==false,'refresh cached the locked state')
gameUnlocked=true;local before=calls;open();select();assert(not mod.open and calls>before,'unlocked since the last refresh: cast at selection');finish();sameSlots()
gameUnlocked=false;before=calls;open();select();assert(mod.open and calls==before and mod.message:find('not been unlocked',1,true),'locked since: refused at selection');keys[0x1B]();ticks()
gameUnlocked=nil;record.unlocked=true
-- Cooldown durations are read live on each open, not from the cached catalogue:
-- a cooldown perk unlocked after the scan shortens the next cast's timer.
scans=catalogueScans
spell.CooldownDuration=30;spell.CooldownModifierPerk={CooldownPerk=obj('cd-perk'),ModifiedCooldown=10};record.cooldown=30
local function remaining() return mod.cooldowns:remaining(record,clock) end
open();select();ticks(25);assert(remaining()>25,'base cooldown');mod.cooldowns:clear(record)
perkUnlocked=true;open();select();ticks(25);assert(remaining()>5 and remaining()<=10,'perk unlocked after the scan: modified cooldown')
assert(catalogueScans==scans,'no rescan needed for fresh durations')
spell.CooldownDuration=nil;spell.CooldownModifierPerk=nil;record.cooldown=0;mod.cooldowns:clear(record);perkUnlocked=false
mod.shutdown()
print('PASS: PR6 catalogue cache: one scan per world, cleared on unbind and new pawn; close guards the panel before IsOpen; 10 s hover unlock refresh only through a verified controller; selection revalidates; live perk cooldowns')
-- Run the new entry points through the real adapter, not a second casting model.
shortcutTestConfig='QuickPick=true\nSlotHotkeys=true\nSlot1Key=Z\nSlot2Key=X\nSlot1Spell=USD_Test'
native=false;pc.bShowMouseCursor=false;pc.CurrentInputMode=obj('DIM_Gameplay')
shortcutSample={};mod=realDofile(root..'/Scripts/main.lua');ticks(340)
before=calls;shortcutSample={slot1=true};ticks();assert(calls>before and not mod.open,'hotkey uses native selection');finish();sameSlots()
before=calls;ticks(30);assert(calls==before,'held shortcut never repeats')
shortcutSample={};ticks();pc.CurrentInputMode=obj('DIM_Inventory');shortcutSample={slot1=true};ticks()
pc.CurrentInputMode=obj('DIM_Gameplay');ticks();assert(calls==before,'menu-held key cannot cast on return')
shortcutSample={};ticks();pc.bShowMouseCursor=true;shortcutSample={slot1=true};ticks();assert(calls==before,'cursor/menu guard')
pc.bShowMouseCursor=false;shortcutSample={};ticks();denied=true;shortcutSample={slot1=true};ticks()
assert(mod.open and mod.message and captured,'native refusal displays normal feedback and owns input');sameSlots()
mod.close();denied=false;shortcutSample={};ticks()
gameUnlocked=false;before=calls;shortcutSample={slot1=true};ticks();assert(mod.open and calls==before and mod.message:find('not been unlocked',1,true),'native unlock revalidation')
mod.close();gameUnlocked=true;shortcutSample={};ticks()
native=true;x,y=0,0;ticks(15);before=calls
shortcutSample={quick1=true};ticks();assert(mod.state.group==1 and calls==before)
ticks(15);assert(calls==before,'held skill key cannot cast')
shortcutSample={};ticks();shortcutSample={quick1=true};ticks();assert(calls>before and not mod.open,'second press casts');finish();sameSlots()
-- New generation reads the new configuration; no callback closes over old keys.
shortcutTestConfig='SlotHotkeys=true\nSlot1Key=X\nSlot2Key=Z\nSlot2Spell=USD_Test'
shortcutSample={slot2=true};mod=realDofile(root..'/Scripts/main.lua');ticks(340);before=calls
ticks(3);assert(calls==before,'reload-held key primes')
shortcutSample={};ticks();shortcutSample={slot1=true};ticks();assert(calls==before,'old slot assignment is gone')
shortcutSample={};ticks();shortcutSample={slot2=true};ticks();assert(calls>before,'current slot resolves after reload');finish();sameSlots()
mod.shutdown();shortcutTestConfig=nil;shortcutSample={};gameUnlocked=nil
print('PASS: shortcut native cast/refusal/unlock, slots restored, held/menu/cursor guards, two-stage quick pick and fresh reload configuration')
-- Default config (QuickPick=false, SlotHotkeys=false): open-wheel number keys cast
-- the hovered skill's numbered spell directly, with zero closed-wheel shortcut polling.
do
 shortcutTestConfig='';shortcutSample={};closedShortcutQueries=0;gameUnlocked=nil
 local spell2=obj('spell2');spell2.GetModulesOfType=function()return{}end
 local record2={id='USD_Test2',name='Test Spell 2',skill='Woodcutting',level=2,unlocked=true,data=spell2,cooldown=0,description='Second'}
 extraRecords={record2}
 native=false;pc.bShowMouseCursor=false;pc.CurrentInputMode=obj('DIM_Gameplay');aim=false;instant=true;denied=false;book=0;record.unlocked=true
 mod=realDofile(root..'/Scripts/main.lua');ticks(340)
 -- Closed wheel with default config must never poll shortcuts.
 closedShortcutQueries=0;shortcutSample={quick1=true};ticks(30)
 assert(closedShortcutQueries==0 and not mod.open,'default closed wheel never polls shortcuts')
 -- Holding 1 across opening primes it so hovering a skill does not auto-cast.
 before=calls;native=true;x,y=0,0;ticks(15);assert(mod.open)
 x,y=0,-202;ticks(5);assert(mod.state.group==1 and mod.state.zone=='skill' and calls==before,'held 1 across open does not cast')
 -- Modifier combo is ignored and releasing modifier while holding 1 does not cast.
 shortcutSample={};ticks();shortcutSample={quick1=true,shortcutModifier=true};ticks()
 assert(mod.open and calls==before,'modifier combo ignored while open')
 shortcutSample={quick1=true};ticks();assert(mod.open and calls==before,'releasing modifier does not fire held 1')
 -- Out-of-range number does nothing and stays open.
 shortcutSample={};ticks();shortcutSample={quick5=true};ticks()
 assert(mod.open and calls==before,'out-of-range number stays open without casting')
 -- Pressing 2 while hovering skill (even with slight mouse motion on the same frame) casts spell 2.
 shortcutSample={};ticks();x,y=4,-202;shortcutSample={quick2=true};ticks()
 assert(not mod.open and calls>before,'hovered skill + 2 casts second spell even with same-frame pointer movement')
 sameSlots(1,spell2);shortcutSample={};finish();sameSlots()
 -- Center deadzone before hovering any skill: pressing 1 does nothing and stays open.
 before=calls;native=true;x,y=0,0;ticks(15);assert(mod.open and mod.state.group==nil)
 shortcutSample={quick1=true};ticks()
 assert(mod.open and calls==before and mod.state.group==nil,'center deadzone + 1 does nothing and stays open')
 -- Hovering a spell directly in the outer ring and pressing 1 casts spell 1.
 shortcutSample={};ticks();x,y=0,-202;ticks(2);x,y=0,-344;ticks(2);assert(mod.state.zone=='spell')
 shortcutSample={quick1=true};ticks()
 assert(not mod.open and calls>before,'hovered spell zone + 1 casts first spell')
 sameSlots(1,spell);shortcutSample={};finish();sameSlots()
 -- Locked spell via number key shows locked message and keeps it visible until mouse moves.
 gameUnlocked=false;before=calls;native=true;x,y=0,0;ticks(15)
 x,y=0,-202;ticks(2);shortcutSample={quick1=true};ticks()
 assert(mod.open and calls==before and mod.message and mod.message:find('not been unlocked',1,true),'locked spell shows locked message')
 shortcutSample={};ticks(5)
 assert(mod.open and mod.message and mod.message:find('not been unlocked',1,true),'locked message persists while pointer is stationary')
 x,y=15,-202;ticks(2);assert(mod.state.input=='mouse','moving mouse returns to mouse navigation')
 keys[0x1B]();ticks();assert(not mod.open)
 mod.shutdown();extraRecords=nil;shortcutTestConfig=nil;shortcutSample={};gameUnlocked=nil
 print('PASS: default open-wheel number keys cast hovered skill/spell directly, zero closed polling, deadzone/out-of-range/modifier/locked/same-frame-move guards')
end
-- Double-tap recast through the real adapter and native casting handoff.
recastTestConfig='DoubleTapRecast=true\nDoubleTapWindowMs=400'
aim=false;instant=true;denied=false;book=0;record.cooldown=0;record.unlocked=true;usingPad=false
padSample={};mod=realDofile(root..'/Scripts/main.lua');ticks(340)
assert(mod.recast.last=='USD_Test','the previous generation passes on its last spell');mod.recast.last=nil
local function nativeOpen()native=true;x,y=0,0;ticks(2);assert(mod.open)end
local function tap(key)padSample={[key]=true};ticks();padSample={};ticks()end
before=calls;nativeOpen();tap('toggle')
assert(mod.open and calls==before and mod.message:find('Cast a spell first',1,true),'nothing cast yet: wheel stays open')
keys[0x1B]();ticks()
open();select();finish();sameSlots()
before=calls;nativeOpen();padSample={open=true};ticks()
assert(calls>before and not mod.open,'Q double tap recasts the last spell natively');padSample={};finish();sameSlots()
before=calls;nativeOpen();tap('toggle');assert(calls>before and not mod.open,'Y / Triangle double tap recasts');finish();sameSlots()
before=calls;nativeOpen();ticks(30);padSample={open=true};ticks()
assert(calls==before and not mod.open,'a tap after the window closes the wheel');padSample={};ticks()
before=calls;padSample={toggle=true};native=true;ticks(4);assert(mod.open and calls==before,'a button held through opening is not a tap')
padSample={};ticks();keys[0x1B]();ticks()
denied=true;before=calls;nativeOpen();tap('open')
assert(mod.open and calls>before and mod.message,'native refusal keeps the wheel open with its reason');sameSlots()
padSample={open=true};ticks();assert(not mod.open,'a third tap closes');padSample={};ticks();denied=false
-- A development reload keeps the last spell.
mod=realDofile(root..'/Scripts/main.lua');ticks(340)
before=calls;nativeOpen();tap('open');assert(calls>before and not mod.open,'last spell survives reload');finish();sameSlots()
-- A configured spell that is missing reports it; the default config keeps double tap OFF.
recastTestConfig='DoubleTapRecast=true\nDoubleTapSpell=USD_Missing'
mod=realDofile(root..'/Scripts/main.lua');ticks(340)
before=calls;nativeOpen();tap('open');assert(mod.open and calls==before and mod.message:find('unavailable',1,true));keys[0x1B]();ticks()
recastTestConfig=''
mod=realDofile(root..'/Scripts/main.lua');ticks(340)
before=calls;nativeOpen();padSample={open=true};ticks();assert(not mod.open and calls==before,'disabled: second tap closes as before')
padSample={};ticks();mod.shutdown();recastTestConfig=nil
print('PASS: double-tap recast: Q and Y within the window, late/held taps, refusal then third-tap close, reload keeps the spell, missing spell, default off')
-- Stale cooldowns across world relogs and backwards world-clock jumps.
do
 local origGameTime=lib.GetGameTimeInSeconds
 local worldTime=0
 function lib:GetGameTimeInSeconds() return worldTime end
 local function wcd() return mod.cooldowns:remaining(record,worldTime) end
 local savedPawn=pc.Pawn
 pc.Player=localPlayer;localPlayer.PlayerController=pc
 mod=realDofile(root..'/Scripts/main.lua');ticks(340)
 record.cooldown=900;aim=false;instant=true;denied=false;book=0;record.unlocked=true
 -- (1) Cast a 15-minute spell, advance to 4 minutes left, then disconnect and rejoin
 -- a world whose GetGameTimeInSeconds resets to 0.
 open();select();ticks(25)
 assert(wcd()==900,'15m cooldown starts on cast')
 worldTime=660
 assert(wcd()==240 and mod.cooldowns:format(wcd())=='4m 00s','4m remaining before relog')
 local otherSpell={id='USD_Other'}
 mod.cooldowns:waive(otherSpell)
 mod.cooldownNotices[#mod.cooldownNotices+1]={address='spell',since=10}
 pc.Pawn=nil;ticks(20)
 assert(mod.cooldowns:remaining(record,19)==0,'disconnect clears stale cooldown timers')
 assert(not mod.cooldowns:isWaived(otherSpell),'disconnect clears waived state')
 assert(#mod.cooldownNotices==0,'disconnect clears queued cooldown notices')
 worldTime=19 -- without reset, 900 - 19 = 881 s would display as 14m 41s
 pc.Pawn=savedPawn;ticks(340)
 open()
 assert(wcd()==0,'relog with reset world clock does not display stale 14m 41s cooldown')
 keys[0x1B]();ticks()
 -- Waived state on the cast spell itself clears across relog so new casts track again.
 mod.cooldowns:waive(record);assert(mod.cooldowns:isWaived(record))
 pc.Pawn=nil;ticks(20);worldTime=10;pc.Pawn=savedPawn;ticks(340)
 assert(not mod.cooldowns:isWaived(record),'relog clears spell waiver')
 open();select();ticks(25);assert(wcd()==900,'new world tracks cooldowns after prior waiver')
 -- Same-world respawn (same controller, new pawn, advancing clock) keeps the cooldown.
 worldTime=40
 local respawnPawn=obj('pawn-relog-respawn');respawnPawn.GetComponentByClass=savedPawn.GetComponentByClass
 pc.Pawn=respawnPawn;ticks(2)
 open();assert(wcd()==870,'same-world respawn preserves active cooldown');keys[0x1B]();ticks()
 pc.Pawn=savedPawn;ticks(2)
 -- Direct controller replacement (rebind without an observed menu frame) resets state
 -- even if worldTime has not moved backwards yet.
 mod.cooldowns:waive(otherSpell)
 mod.cooldownNotices[#mod.cooldownNotices+1]={address='spell',since=10}
 local pc2=obj('pc-rebind');pc2.Pawn=obj('pawn-rebind');pc2.Player=localPlayer
 pc2.CurrentInputMode=obj('DIM_Gameplay');pc2.EmotesInputMode=pc.EmotesInputMode
 pc2.GetClass=pc.GetClass;pc2.GetSpellcastingComponent=pc.GetSpellcastingComponent
 pc2.GetProgressComponent=pc.GetProgressComponent;pc2.GetSkillPerkComponent=pc.GetSkillPerkComponent
 pc2.GetFullName=function() return 'BP_PlayerController_C /Game/Maps/W2.W2:PersistentLevel.BP_PlayerController_C_0' end
 pc2.SetMouseLocation=pc.SetMouseLocation;pc2.RefreshInputMode=pc.RefreshInputMode
 pc2.Pawn.GetComponentByClass=function() return nil end
 localPlayer.PlayerController=pc2;worldTime=50;ticks(340)
 assert(mod.cooldowns:remaining(record,worldTime)==0,'direct rebind clears stale cooldown timers')
 assert(not mod.cooldowns:isWaived(otherSpell),'direct rebind clears waived state')
 assert(#mod.cooldownNotices==0,'direct rebind clears queued cooldown notices')
 localPlayer.PlayerController=pc;worldTime=100;ticks(340)
 -- (2) World clock jump backwards without a menu disconnect or rebind frame also resets
 -- stale timers and waivers; small jitter (<= 5 s) does not.
 open();select();ticks(25);assert(wcd()==900,'cooldown starts at worldTime=100')
 worldTime=760;open();assert(wcd()==240,'4m remaining before backwards jump');keys[0x1B]();ticks()
 mod.cooldowns:waive(otherSpell)
 worldTime=19 -- clock jumped backwards > 5 s with the same controller and pawn
 open()
 assert(wcd()==0,'backwards gameTime jump resets stale cooldown timer')
 assert(not mod.cooldowns:isWaived(otherSpell),'backwards gameTime jump resets waived state')
 keys[0x1B]();ticks()
 -- After a backwards jump, valid native cast times in the new world still sync cleanly.
 worldTime=50;open();select();ticks(25);assert(wcd()==900,'new cooldown after backwards jump')
 worldTime=48;open();assert(wcd()==902,'small backwards jitter (<= 5 s) keeps active cooldown');keys[0x1B]();ticks()
 worldTime=20;castTimes[spell]=10
 open();assert(wcd()==890,'native cast time in new world syncs after backwards jump');keys[0x1B]();ticks()
 castTimes={};record.cooldown=0;instant=false;pc.Pawn=savedPawn;pc.Player=nil;localPlayer.PlayerController=pc
 lib.GetGameTimeInSeconds=origGameTime;mod.shutdown()
 print('PASS: world disconnect/rebind and backwards gameTime jump clear stale cooldowns, waivers and notices; respawn and <=5s jitter preserve them')
end
failView=true;mod=realDofile(root..'/Scripts/main.lua');native=true
for _=1,300 do clock=clock+.02;callback() end
assert(mod.disabled and native and not mod.open,'view failure must leave native wheel available')
print('PASS: native adapter denial, four-book offsets, pending aim/cancel, empty slot, concurrent update, lock, deadzone, shutdown and native fallback checks')

os.clock=realClock
