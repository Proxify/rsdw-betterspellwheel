local model=dofile(arg[1])
local C=dofile(arg[1]:gsub('model.lua$','controller.lua'))(model)
local records={}
-- Construction (4th) has six spells, the others fifteen (two pages of up to twelve).
for gi,g in ipairs(model.skills) do for i=1,(gi==4 and 6 or 15) do records[#records+1]={skill=g.id,id=g.id..i,name='Spell '..i,level=i,unlocked=i~=2} end end
local state=model.new(model.catalogue(records));local c=C.new();local t=0
local function step(s,dt)t=t+(dt or .016);return C.step(c,state,s or {},t)end
-- Drift cannot choose a skill; every sector has a stable directional target.
step({x=.1,y=.1});assert(not state.group)
for i=1,13 do local x,y=model.point(model.skillAngle(i,13),1);step({x=x,y=y});assert(state.group==i)end
-- Neutral does not lose the highlight, and release never casts.
step();assert(state.group==13 and not state.spell)
assert(step({accept=true})=='enter');assert(state.spell==1)
assert(step({accept=true},1)==nil and state.spell==1)
step();assert(step({accept=true})=='select');step()
-- Locked spells stay browsable; the native adapter still decides whether to cast.
-- In the spell fan the D-pad steps the other way round (fan order matches screen).
step({left=true});assert(state.spell==2);assert(model.selection(state)==nil)
step({left=true},.1);assert(state.spell==2)
step({left=true},.3);assert(state.spell==3)
step({left=true},.13);assert(state.spell==4)
step();step({right=true});assert(state.spell==3);step()
-- Page changes cannot retain an out-of-page spell.
step({next=true});assert(state.page==2 and state.spell==13)
step();step({right=true});assert(state.spell==15);step()
step({previous=true});assert(state.page==1 and state.spell==1);step()
-- Back returns to the same skill, without casting or re-entering from a held key.
assert(step({back=true})=='back');assert(c.stage=='skills' and not state.spell)
assert(step({back=true})==nil);step();assert(step({back=true})=='close');step()
-- Opening with A held must not consume it; requires a fresh press.
c=C.new();state=model.new(model.catalogue(records));model.setGroup(state,1)
C.prime(c,{accept=true});assert(step({accept=true})==nil and c.stage=='skills')
step();assert(step({accept=true})=='enter')
-- A held stick crossing from skills to spells must first return to neutral.
c=C.new();state=model.new(model.catalogue(records))
step({x=1});assert(state.group==4)
step({x=1,accept=true});assert(c.stage=='spells' and state.spell==1)
step({x=1},1);assert(state.spell==1)
-- After neutral, the stick angle picks a spell slice directly (centre of 6 = 4th).
step();step({x=1});assert(state.spell==4)
-- Widened slices (x1.6) with 5 degree hysteresis: 18 degrees right of centre is still the same slice (mouse would leave it).
local b=model.branch(state)
local ax,ay=model.point(b.center+b.step*0.5+math.rad(8),1);step({x=ax,y=ay});assert(state.spell==4)
ax,ay=model.point(b.center+b.step*1.6*1.4,1);step({x=ax,y=ay});assert(state.spell==5)
-- Pointing outside the fan selects nothing.
ax,ay=model.point(b.center+math.pi,1);step({x=ax,y=ay});assert(state.spell==nil);step()
-- A twelve-slice fan (240 degrees) maps onto the whole stick circle: 30 degrees a
-- slice, both ends reachable, the centre direction picks the 7th.
c=C.new();state=model.new(model.catalogue(records));model.setGroup(state,13);c.stage='spells';c.neutral=true
b=model.branch(state);assert(b.count==12)
step({x=0,y=-1});assert(state.spell==7,'straight up: centre of twelve')
ax,ay=model.point(b.center-math.rad(178),1);step();step({x=ax,y=ay});assert(state.spell==1,'far left end')
ax,ay=model.point(b.center+math.rad(178),1);step();step({x=ax,y=ay});assert(state.spell==12,'far right end')
ax,ay=model.point(b.center+math.rad(45),1);step();step({x=ax,y=ay});assert(state.spell==8,'30 degree slices')
-- Empty categories cannot enter/cast; D-pad wraps predictably.
c=C.new();state=model.new(model.catalogue({}));step({left=true});assert(state.group==13)
step();assert(step({accept=true})==nil and c.stage=='skills')
print('PASS: controller sectors, drift, neutral latch, stage transition, repeat, pagination, lock, empty group, back and held-confirm guards')
