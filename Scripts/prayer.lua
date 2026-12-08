-- Prayers (Dragonwilds game build 27119874, 2026-12-08). Everything here goes
-- through the game's own prayer component: what exists, what is unlocked,
-- equipped and active, the player's prayer points, and activation. Nothing is
-- granted or refused from an estimate: the wheel asks the game, and shows what
-- the game reports.
--
-- Native facts (verified on the client; see docs/PRAYER-VALIDATION.md):
--   UPrayerComponent (on the player controller or pawn) holds the prayer state.
--   A prayer is a UPrayerDataAsset (BP_PrayerDataAsset_C, PD_* assets).
--   The game's own flow: equip one prayer (Server_EquipPrayer through
--   EquipPrayer), then activate the equipped prayer (the same request the
--   "activate prayer" key makes). Only one prayer is active at a time.
local P = {}

function P.new(E)
    local A = {}
    local COMPONENT = '/Script/Dominion.PrayerComponent'
    local points, maxPoints
    local componentClass, classMissing

    local function alive(x) return E.valid(x) and (not E.alive or E.alive(x)) end
    -- The component is asked from the live controller and pawn each time
    -- (GetComponentByClass walks only their own components), never kept.
    function A.component(pc)
        if not alive(pc) then return nil end
        -- The class is looked up once: a game build without prayers (or a test
        -- double) must not repeat a failing object lookup every second.
        if classMissing then return nil end
        if not E.valid(componentClass) then
            local ok, c = pcall(E.class, COMPONENT)
            if not ok or not E.valid(c) then classMissing = true; return nil end
            componentClass = c
        end
        local found
        pcall(function()
            local class = componentClass
            for _, owner in ipairs({pc, pc.Pawn, pc.PlayerState}) do
                if alive(owner) then
                    local c = owner:GetComponentByClass(class)
                    if alive(c) then found = c; return end
                end
            end
        end)
        return found
    end

    local function text(x)
        local ok, s = pcall(function() return x:ToString() end)
        s = ok and type(s) == 'string' and s or ''
        return (s:gsub('<[^>]*>', ''):gsub('%s+', ' '):gsub('^%s+', ''):gsub('%s+$', ''))
    end
    local function field(obj, key)
        local ok, v = pcall(function() return obj[key] end)
        if ok then return v end
    end
    local function call(obj, fn, ...)
        local args = table.pack(...)
        local ok, v = pcall(function() return obj[fn](obj, table.unpack(args, 1, args.n)) end)
        if ok then return v end
    end

    -- One record per prayer data asset, read once per world (with the spell
    -- catalogue). Plain Lua values plus the opaque data handle.
    function A.records(pc)
        local comp = A.component(pc)
        if not comp then return {} end
        local records = {}
        for _, data in ipairs(FindAllOf('PrayerDataAsset') or {}) do
            local ok, name = pcall(function() return data:GetFullName() end)
            if ok and E.valid(data) and not name:find('Default__', 1, true) then
                local id = data:GetFName():ToString()
                local title = text(field(data, 'PrayerName'))
                if title ~= '' then
                    local cost = tonumber(field(data, 'PrayerPointsCost'))
                    local level = tonumber(field(data, 'RequiredLevel'))
                    records[#records + 1] = {
                        id = id, kind = 'prayer', skill = 'Prayer', name = title,
                        description = text(field(data, 'PrayerDescription')),
                        level = level, order = tonumber(field(data, 'PrayerBookOrderNumber')),
                        cost = cost, requirement = '', data = data,
                        unlocked = call(comp, 'IsPrayerUnlocked', data) == true,
                    }
                end
            end
        end
        return records
    end

    function A.unlocked(pc, record)
        local comp = A.component(pc)
        return comp ~= nil and E.valid(record.data) and call(comp, 'IsPrayerUnlocked', record.data) == true
    end

    -- Current points and each prayer's equipped/active state, from the game.
    function A.sync(pc, group)
        local comp = A.component(pc)
        if not comp then points, maxPoints = nil, nil; return end
        points = tonumber(call(comp, 'GetCurrentPrayerPoints'))
        maxPoints = tonumber(call(comp, 'GetMaxPrayerPoints'))
        local remaining = tonumber(field(comp, 'ActivePrayerRemainingTime'))
        for _, record in ipairs(group and group.spells or {}) do
            if record.kind == 'prayer' and E.valid(record.data) then
                record.active = call(comp, 'IsPrayerActive', record.data) == true
                record.equipped = call(comp, 'IsPrayerEquipped', record.data) == true
                record.activeRemaining = record.active and remaining or nil
            end
        end
    end
    function A.points() return points, maxPoints end

    -- Equip (if needed) and ask the game to activate. Returns true once the game
    -- has the request; its own checks (points, alignment, cooldown between
    -- attempts) and notifications still apply.
    function A.activate(pc, record)
        local comp = A.component(pc)
        if not comp or not E.valid(record.data) then return false, 'Prayers are not available here.' end
        if call(comp, 'IsPrayerEquipped', record.data) ~= true then
            call(comp, 'EquipPrayer', record.data)
            -- The game decides the equip. If it refused (locked, other god),
            -- activating now would start the previously equipped prayer.
            if call(comp, 'IsPrayerEquipped', record.data) ~= true then
                return false, 'The game did not equip this prayer.'
            end
        end
        local ok = pcall(function() comp:TryActivatePrayer() end)
        if not ok then return false, 'The game did not accept this prayer.' end
        return true
    end

    function A.reset() points, maxPoints = nil, nil end
    return A
end

return P
