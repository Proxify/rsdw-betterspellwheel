-- Read-only native probe for the prayer system and the spell catalogue on a new
-- game build. Run through the BetterSpellWheel development console in a test
-- world (test character only). It calls only getters and reflection walks; it
-- never equips, selects or activates anything. Output: <mod>/prayer-probe.txt.
-- Stages (global PROBE_STAGES, e.g. 'ABCDE'; default all): A enum/skills/perks,
-- B class reflection, C live component getters, D prayer data and per-prayer
-- queries, E catalogue and utility spells. Each line is written and flushed at
-- once, so after a crash the file shows the last step that ran.
local stages = rawget(_G, 'PROBE_STAGES') or 'ABCDE'
local function on(x) return stages:find(x, 1, true) ~= nil end
local path = BetterSpellWheel.folder .. '/prayer-probe.txt'
local file = assert(io.open(path, rawget(_G, 'PROBE_APPEND') and 'a' or 'w'))
local lines = 0
local function w(...)
    local t = {} for i = 1, select('#', ...) do t[#t + 1] = tostring((select(i, ...))) end
    file:write(table.concat(t, ' '), '\n'); file:flush(); lines = lines + 1
end
w('== stages', stages)
local function valid(o) local ok, v = pcall(function() return o ~= nil and o:IsValid() end) return ok and v end
local function name(o) local ok, n = pcall(function() return o:GetFName():ToString() end) return ok and n or '?' end
local function full(o) local ok, n = pcall(function() return o:GetFullName() end) return ok and n or '?' end
local function live(list)
    for _, o in ipairs(list or {}) do
        local n = full(o)
        if valid(o) and not n:find('Default__', 1, true) and not n:find('/Script/', 1, true) then return o end
    end
end

local function propType(p)
    local t = name(p:GetClass())
    pcall(function() local s = p:GetStruct(); if valid(s) then t = t .. '<' .. name(s) .. '>' end end)
    pcall(function() local c = p:GetPropertyClass(); if valid(c) then t = t .. '<' .. name(c) .. '>' end end)
    pcall(function() local e = p:GetEnum(); if valid(e) then t = t .. '<' .. name(e) .. '>' end end)
    pcall(function() local i = p:GetInner(); if valid(i) then t = t .. '[' .. name(i:GetClass()) .. ']' end end)
    return t
end
local function dumpClass(path)
    local c = StaticFindObject(path)
    if not valid(c) then w('CLASS', path, 'MISSING') return end
    w('CLASS', path, 'super', pcall(function() return name(c:GetSuperStruct()) end))
    pcall(function() c:ForEachProperty(function(p) w('  prop', name(p), propType(p)) end) end)
    pcall(function() c:ForEachFunction(function(f)
        local params = {}
        pcall(function() f:ForEachProperty(function(p)
            local flags = ''
            pcall(function() if p:HasAnyPropertyFlags(0x400) then flags = 'return ' elseif p:HasAnyPropertyFlags(0x100) then flags = 'out ' end end)
            params[#params + 1] = flags .. name(p) .. ':' .. propType(p)
        end) end)
        local fl = ''
        pcall(function() fl = string.format('0x%x', f:GetFunctionFlags()) end)
        w('  func', name(f), fl, '(' .. table.concat(params, ', ') .. ')')
    end) end)
end

-- 1. The ESkill enum, by name and value.
if on('A') then pcall(function()
    local e = StaticFindObject('/Script/Dominion.ESkill')
    w('ENUM ESkill valid', valid(e))
    e:ForEachName(function(n, v) w('  ESkill', n:ToString(), v) end)
end) end

-- 2. Skills and the Prayer skill's perks.
local pc = FindFirstOf('BP_PlayerController_C')
w('PC', full(pc), 'player', pcall(function() return pc.PlayerState:GetPlayerName():ToString() end))
local perks = pc:GetSkillPerkComponent()
if on('A') then for _, skill in ipairs(FindAllOf('SkillData') or {}) do
    if valid(skill) then
        local okT, t = pcall(function() return skill.SkillType end)
        local okN, n = pcall(function() return skill.Name:ToString() end)
        w('SKILL', name(skill), 'type', t, 'name', n, 'max', pcall(function() return skill.MaxLevel end))
        if okN and n == 'Prayer' then
            w('  -- perks for', name(skill))
            local ok, list = pcall(function() return perks:GetPerksUnlockedAtLevelForSkill(skill, skill.MaxLevel, 0) end)
            for _, v in ipairs(ok and list or {}) do
                local perk = v:get()
                w('  PERK', full(perk), 'level', pcall(function() return perk.PerkUnlockInfo.RequiredSkillLevel end),
                    'unlocked', pcall(function() return perks:IsPerkUnlocked(perk) end))
            end
        end
    end
end end

-- 3. Native classes of the prayer system. Classes only: a ForEachFunction on a
-- script struct (PrayerDisplayInfo) crashed the game on build 27123512.
if on('B') then for _, path in ipairs({'/Script/Dominion.PrayerComponent', '/Script/Dominion.PrayerUIAPI', '/Script/Dominion.PrayerDataAsset',
    '/Script/Dominion.PrayerBlueprintLibrary', '/Script/Dominion.PrayerDataSubsystem', '/Script/Dominion.SkillPerkModule_Prayer',
    '/Script/Dominion.AbilityModule_ActivateEquippedPrayer', '/Script/Dominion.ActivateEquippedPrayerDataAsset',
    '/Script/Dominion.EPrayerEquipResponse', '/Script/Dominion.AbilityModule_CostItems',
    '/Script/Dominion.UtilitySpellData', '/Script/Dominion.PlayerUtilityMagicComponent', '/Script/Dominion.SpellcastingComponent'}) do
    w('-- class', path); dumpClass(path)
end end

-- 4. Live instances and getter results.
local comp = live(FindAllOf('PrayerComponent'))
w('PrayerComponent instance', full(comp))
local api = live(FindAllOf('PrayerUIAPI'))
w('PrayerUIAPI instance', full(api))
if on('C') then for _, f in ipairs({'GetCurrentPrayerPoints', 'GetMaxPrayerPoints', 'HasActivePrayer'}) do
    w('-- call', f)
    if comp then w('  comp.' .. f, pcall(function() return comp[f](comp) end)) end
end end
if on('D') then for _, pd in ipairs(FindAllOf('PrayerDataAsset') or {}) do
    if valid(pd) and not full(pd):find('Default__', 1, true) then
        w('PRAYER', full(pd))
        -- Soft references are never converted (a soft-reference Get() crashed this
        -- game twice); only plain values, texts, names and hard object references.
        local function props(cls)
            pcall(function() cls:ForEachProperty(function(p)
                local kind = name(p:GetClass())
                local ok, v = pcall(function()
                    local x = pd[name(p)]
                    if kind == 'TextProperty' or kind == 'NameProperty' or kind == 'StrProperty' then return x:ToString() end
                    if kind == 'ObjectProperty' then return valid(x) and full(x) or 'nil' end
                    if type(x) ~= 'userdata' then return x end
                    return '<' .. kind .. '>'
                end)
                w('    ', name(p), propType(p), ok and tostring(v) or 'ERR')
            end) end)
        end
        local cls = pd:GetClass()
        while not rawget(_G, 'PROBE_NO_PROPS') and valid(cls) and name(cls) ~= 'Object' do props(cls); local ok, s = pcall(function() return cls:GetSuperStruct() end); cls = ok and s or nil end
        if comp and rawget(_G, 'PROBE_CALLS') then
            for _, f in ipairs({'IsPrayerUnlocked', 'IsPrayerEquipped', 'IsPrayerActive', 'IsPrayerSelected', 'IsPrayerAvailable'}) do
                w('    -- call', f)
                w('    comp.' .. f, pcall(function() return comp[f](comp, pd) end))
            end
        end
    end
end end
-- The display list is read from the AllPrayerDisplayInfo property. Never call
-- the struct-returning getters (GetActivePrayerDisplayInfo and the like) or
-- read PrayerComponent.LoadedActivePrayer: each crashed the game on 27123512.
if api and on('C') then
    local list = api.AllPrayerDisplayInfo
    for i = 1, #list do
        local e = list[i]
        w('  entry', i, name(e.PrayerData), 'state', pcall(function() return e.State.TagName:ToString() end))
    end
end

-- 5. The spell catalogue as BetterSpellWheel resolves it (no player unlock queries).
if on('E') then pcall(function()
    local root = BetterSpellWheel.folder
    local model = dofile(root .. '/Scripts/model.lua')
    local catalogue = dofile(root .. '/Scripts/catalogue.lua')(model)
    local groups, errors = catalogue.scan(nil, perks)
    for _, g in ipairs(groups) do
        local ids = {}
        for _, s in ipairs(g.spells) do ids[#ids + 1] = s.id .. '@' .. tostring(s.level) end
        w('GROUP', g.id, #g.spells, table.concat(ids, ' '))
    end
    w('catalogue errors', #errors, table.concat(errors, ' | '))
end) end
if on('E') then for _, data in ipairs(FindAllOf('UtilitySpellData') or {}) do
    if valid(data) and not full(data):find('Default__', 1, true) then
        w('USD', name(data), 'name', pcall(function() return data.SpellDisplayName:ToString() end),
            'perk', pcall(function() return full(data.OwningPerk) end), 'cast', pcall(function() return data.CastType end),
            'cd', pcall(function() return data.CooldownDuration end))
    end
end end
w('== done')
file:close()
return 'wrote ' .. lines .. ' lines to ' .. path
