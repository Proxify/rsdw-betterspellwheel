-- Keep raw engine key state available while blocking lower gameplay/native
-- wheel bindings. UIOnly would discard the controller input we need to read.
return function(E)
 local I={}
 local HOLD_TICKS=8 -- ticks all buttons must stay up before input is handed back
 local names={mx='MouseX',my='MouseY',x='Gamepad_LeftX',y='Gamepad_LeftY',rx='Gamepad_RightX',ry='Gamepad_RightY',
  accept='Gamepad_FaceButton_Bottom',back='Gamepad_FaceButton_Right',close='Gamepad_Special_Right',
  toggle='Gamepad_FaceButton_Top',previous='Gamepad_LeftShoulder',next='Gamepad_RightShoulder',
  up='Gamepad_DPad_Up',down='Gamepad_DPad_Down',left='Gamepad_DPad_Left',right='Gamepad_DPad_Right',
  open='Q',mouseLeft='LeftMouseButton',emote='Gamepad_FaceButton_Left'}
 local keys={}
 for k,n in pairs(names) do keys[k]={KeyName=FName(n)} end
 local analog={x=true,y=true,rx=true,ry=true,mx=true,my=true}
 -- The only buttons release() waits on (toggle also counts as close).
 local RELEASE_KEYS={'accept','back','close','toggle','mouseLeft'}
 function I.new(pc,shortcuts)
  local i={pc=pc,quiet=0}
  local extra,slotKeys={},{}
  -- Always capture outer spell number keys (1-0, -, =) while open so presses
  -- cast wheel spells instead of leaking to Dragonwilds' native 1-8 hotkeys.
  local numbers={'One','Two','Three','Four','Five','Six','Seven','Eight','Nine','Zero','Hyphen','Equals'}
  for n,name in ipairs(numbers) do extra['quick'..n]={KeyName=FName(name)} end
  if shortcuts then
   if shortcuts.quick then
    -- 13: [ picks Prayer (the 13th skill; P opens the game's spell book).
    extra.quick13={KeyName=FName('LeftBracket')}
   end
   if shortcuts.slots then for n,name in pairs(shortcuts.keys) do
    local k='slot'..n;extra[k]={KeyName=FName(name)};slotKeys[k]=extra[k]
   end end
  end
  local modifiers={}
  for _,name in ipairs({'LeftControl','RightControl','LeftShift','RightShift','LeftAlt','RightAlt'}) do
   modifiers[#modifiers+1]={KeyName=FName(name)}
  end
  function i.shortcuts(closed)
   local s={}
   for k,key in pairs(closed and slotKeys or extra) do s[k]=pc:IsInputKeyDown(key) end
   if next(s) then for _,key in ipairs(modifiers) do if pc:IsInputKeyDown(key) then s.shortcutModifier=true end end end
   return s
  end
  -- Each key query is a UFunction call (~10 us). 'only' limits the sample to
  -- the keys a caller reads (e.g. confirm/cancel while a cast is pending).
  -- The left stick is not queried: x/y are replaced by the right stick below.
  function i.sample(only)
   local s={}
   if only then
    for _,k in ipairs(only) do
     local key=keys[k]
     if analog[k] then s[k]=pc:GetInputAnalogKeyState(key) else s[k]=pc:IsInputKeyDown(key) end
    end
   else
    for k,key in pairs(keys) do
     if k=='x' or k=='y' then
     elseif analog[k] then s[k]=pc:GetInputAnalogKeyState(key)
     else s[k]=pc:IsInputKeyDown(key) end
    end
   end
   -- Use the physical right stick for spell-wheel navigation.
  -- Raw left-stick input remains untouched for character movement.
  s.x,s.y=s.rx,s.ry
  s.close=s.close or s.toggle
   return s
  end
  function i.device()
   local sub=E.localSubsystem and E.localSubsystem(pc,'/Script/CommonInput.CommonInputSubsystem') or FindFirstOf('CommonInputSubsystem')
   if not E.valid(sub) then return false,'xbox' end
   local name=sub:GetCurrentGamepadName():ToString():lower()
   return sub:GetCurrentInputType()==1,(name:find('ps') or name:find('playstation') or name:find('dualsense') or name:find('dualshock')) and 'playstation' or 'xbox'
  end
  function i.capture()
   if not E.valid(i.actor) then
    local gs=E.stats or StaticFindObject('/Script/Engine.Default__GameplayStatics')
    local tr={Rotation={X=0,Y=0,Z=0,W=1},Translation={X=0,Y=0,Z=0},Scale3D={X=1,Y=1,Z=1}}
    i.actor=gs:BeginDeferredActorSpawnFromClass(pc,E.class('/Script/Engine.Actor'),tr,1,pc,0)
    assert(E.valid(i.actor),'Could not create wheel input blocker')
    -- Do not block the whole lower-priority input stack: that also suppresses WASD.
    -- The high-priority Enhanced Input mapping below consumes only mapped wheel keys.
    i.actor.bBlockInput=false;i.actor.InputPriority=1000000
    i.actor=gs:FinishSpawningActor(i.actor,tr,0)
   end
   if not E.valid(i.mapping) then
    i.sub=E.localSubsystem and E.localSubsystem(pc,'/Script/EnhancedInput.EnhancedInputLocalPlayerSubsystem') or FindFirstOf('EnhancedInputLocalPlayerSubsystem')
    assert(E.valid(i.sub),'Missing local input subsystem')
    i.mapping=StaticConstructObject(E.class('/Script/EnhancedInput.InputMappingContext'),pc)
    i.action=StaticConstructObject(E.class('/Script/EnhancedInput.InputAction'),i.mapping)
    i.action.bConsumeInput=true
    -- Native UI actions (especially B/back) run ahead of the actor input stack.
    -- Consume their mappings while reading their raw keys ourselves.
    for k,key in pairs(keys) do
     -- The right stick (rx/ry) is consumed too, so it can't turn the camera
     -- while it drives the wheel. Left stick (movement) and mouse stay free.
     -- X / Square (emote) is deliberately NOT consumed: the game's own emote wheel binding must still see it.
     if k~='x' and k~='y' and k~='mx' and k~='my' and k~='emote'
       then
      i.mapping:MapKey(i.action,key)
     end
    end
    -- The game's look binding may use the combined 2D key rather than X/Y.
    i.mapping:MapKey(i.action,{KeyName=FName('Gamepad_Right2D')})
    for _,key in pairs(extra) do i.mapping:MapKey(i.action,key) end
   end
   if not i.captured then
    i.actor:EnableInput(pc);i.captured=true
    i.sub:AddMappingContext(i.mapping,1000000,{bIgnoreAllPressedKeysUntilRelease=true,bForceImmediately=true,bNotifyUserSettings=false})
   end
   i.draining=false;i.quiet=0
  end
  function i.release(force,passthrough)
   if not i.captured then return end
   if not force then
    local s=i.sample(RELEASE_KEYS)
    -- Do not leak the button that cast/closed the wheel into gameplay or the
    -- native spell-confirmation screen. Wait until it is released AND has
    -- stayed released for HOLD_TICKS, so a fast click can't reach the game.
    local held=s.accept or s.back or s.close or s.mouseLeft
    if not held then
     for _,key in pairs(extra) do if pc:IsInputKeyDown(key) then held=true;break end end
    end
    if held then i.draining=true;i.quiet=0;return end
    i.quiet=i.quiet+1
    if i.quiet<HOLD_TICKS then i.draining=true;return end
   end
   if E.valid(i.actor) and E.valid(pc) then i.actor:DisableInput(pc) end
   if E.valid(i.sub) and E.valid(i.mapping) then
    i.sub:RemoveMappingContext(i.mapping,{bIgnoreAllPressedKeysUntilRelease=not passthrough,bForceImmediately=true,bNotifyUserSettings=false})
   end
   i.captured=false;i.draining=false;i.quiet=0
  end
  function i.shutdown()
   i.release(true)
   if E.valid(i.actor) then i.actor:K2_DestroyActor() end
   i.actor=nil;i.mapping=nil;i.action=nil;i.sub=nil
  end
  return i
 end
 return I
end
