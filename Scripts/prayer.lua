-- Prayers (Dragonwilds game build 27123512, 2026-12-08). Everything here goes
-- through the game's own prayer objects: what exists, what is unlocked,
-- equipped and active, the player's prayer points, and activation. Nothing is
-- granted or refused from an estimate: the wheel asks the game, and shows what
-- the game reports.
--
-- Native facts (read on the client; see docs/PRAYER-VALIDATION.md):
--   PrayerUIAPI (HUD UI subsystem) is what the game's prayer menu uses. Its
--     AllPrayerDisplayInfo array holds one PrayerDisplayInfo per prayer
--     (PrayerData, State gameplay tag, bIs* flags), and
--     TryActivatePrayer(PrayerDisplayInfo) is the menu's activate request: the
--     game selects and equips the prayer and activates it if it allows it.
--   ProgressComponent:IsPrayerUnlocked(PrayerData) is the unlock authority
--     (the same component that answers IsSpellUnlocked).
--   PrayerComponent (on the player controller) holds the prayer points,
--     EquippedPrayer (the G-key slot) and HasActivePrayer(). The active
--     prayer itself is the display entry with bIsActive (see A.sync).
--   PrayerDataAsset: PrayerName, PrayerDescription, PrayerPointsCost,
--     PrayerBookOrderNumber, AssociatedGod (god prayers), OwningPerk (the perk
--     that unlocks it at a Prayer level). Icon/LockedIcon are soft references
--     and are never read here (converting soft references crashed this game).
local P = {}

function P.new(E)
    local A = {}
    local COMPONENT = '/Script/Dominion.PrayerComponent'
    local api, apiMissing, comp, componentClass, classMissing
    local points, maxPoints

    local function alive(x) return E.valid(x) and (not E.alive or E.alive(x)) end
    local function field(obj, key)
        local ok, v = pcall(function() return obj[key] end)
        if ok then return v end
    end
    local function call(obj, fn, ...)
        local args = table.pack(...)
        local ok, v = pcall(function() return obj[fn](obj, table.unpack(args, 1, args.n)) end)
        if ok then return v end
    end
    local function text(x)
        local ok, s = pcall(function() return x:ToString() end)
        s = ok and type(s) == 'string' and s or ''
        return (s:gsub('<[^>]*>', ''):gsub('%s+', ' '):gsub('^%s+', ''):gsub('%s+$', ''))
    end
    local function id(obj)
        local ok, s = pcall(function() return obj:GetFName():ToString() end)
        return ok and type(s) == 'string' and s or nil
    end

    -- The UI API is looked up with the catalogue (one object search per world,
    -- a miss is remembered until the world changes) and kept while it stays
    -- valid; nothing searches per tick or per respawn.
    local function findApi()
        if alive(api) then return api end
        api = nil
        if apiMissing then return nil end
        apiMissing = true
        for _, o in ipairs(FindAllOf('PrayerUIAPI') or {}) do
            local ok, n = pcall(function() return o:GetFullName() end)
            if ok and alive(o) and not n:find('Default__', 1, true) then api = o; apiMissing = false; break end
        end
        return api
    end
    -- The prayer component is a component of the player controller; its class
    -- is looked up once (a build without prayers must not repeat a failing
    -- lookup), the component once per world.
    function A.component(pc)
        if alive(comp) then return comp end
        comp = nil
        if classMissing or not alive(pc) then return nil end
        if not E.valid(componentClass) then
            local ok, c = pcall(E.class, COMPONENT)
            if not ok or c == nil then classMissing = true; return nil end
            componentClass = c
        end
        local ok, c = pcall(function() return pc:GetComponentByClass(componentClass) end)
        if ok and alive(c) then comp = c end
        return comp
    end
    local function progress(pc)
        local ok, p = pcall(function() return pc:GetProgressComponent() end)
        if ok and alive(p) then return p end
    end
    local function unlockedData(pc, data)
        local p = progress(pc)
        return p ~= nil and E.valid(data) and call(p, 'IsPrayerUnlocked', data) == true
    end
    local function entries()
        local list = field(api, 'AllPrayerDisplayInfo')
        local count = 0
        pcall(function() count = #list end)
        return list, count
    end

    -- One record per prayer the game lists, read once per world (with the spell
    -- catalogue). Plain Lua values plus the opaque data handle.
    function A.records(pc)
        if not alive(pc) or not findApi() then return {} end
        local records = {}
        local list, count = entries()
        for i = 1, count do
            local data = field(list[i], 'PrayerData')
            local key = E.valid(data) and id(data)
            local title = key and text(field(data, 'PrayerName')) or ''
            if title ~= '' then
                local god = field(data, 'AssociatedGod')
                god = E.valid(god) and id(god) or nil
                god = god and god:gsub('^GDA_', '') or nil
                -- God prayers have no unlocking perk level; a non-number is ignored.
                local perk = field(data, 'OwningPerk')
                local info = E.valid(perk) and field(perk, 'PerkUnlockInfo')
                local level = info and tonumber(field(info, 'RequiredSkillLevel')) or nil
                records[#records + 1] = {
                    id = key, kind = 'prayer', skill = 'Prayer', name = title,
                    description = text(field(data, 'PrayerDescription')),
                    level = level, order = tonumber(field(data, 'PrayerBookOrderNumber')),
                    cost = tonumber(field(data, 'PrayerPointsCost')), god = god,
                    requirement = god and ('Aligned with ' .. god) or '',
                    data = data, unlocked = unlockedData(pc, data),
                }
            end
        end
        return records
    end

    function A.unlocked(pc, record)
        return unlockedData(pc, record.data)
    end

    -- Points and the equipped/active prayer, from the game's prayer objects: a
    -- handful of calls, once a second while the wheel is open.
    -- Measured on 27123512: the menu's TryActivatePrayer activates the chosen
    -- prayer without changing EquippedPrayer (the G-key slot). While it is
    -- active, HasActivePrayer() is true and only that prayer's display entry
    -- has bIsActive. So the active prayer is read from the display list, and
    -- only while the component reports one. (Never read LoadedActivePrayer or
    -- call the struct-returning Get*PrayerDisplayInfo getters: each crashed the
    -- game on that build.)
    function A.sync(pc, group)
        local c = A.component(pc)
        if not c then points, maxPoints = nil, nil; return end
        points = tonumber(call(c, 'GetCurrentPrayerPoints'))
        maxPoints = tonumber(call(c, 'GetMaxPrayerPoints'))
        local hasActive = call(c, 'HasActivePrayer') == true
        local equippedData = field(c, 'EquippedPrayer')
        local equipped = E.valid(equippedData) and id(equippedData) or nil
        local active = {}
        if hasActive and findApi() then
            local list, count = entries()
            for i = 1, count do
                local entry = list[i]
                if field(entry, 'bIsActive') == true then
                    local data = field(entry, 'PrayerData')
                    local key = E.valid(data) and id(data)
                    if key then active[key] = true end
                end
            end
        end
        for _, record in ipairs(group and group.spells or {}) do
            if record.kind == 'prayer' then
                record.equipped = record.id == equipped
                record.active = active[record.id] == true
                record.activeRemaining = nil
            end
        end
    end
    function A.points() return points, maxPoints end

    -- The prayer menu's own request: TryActivatePrayer with the game's display
    -- entry for this prayer. The game activates it (and equips it only when no
    -- prayer is equipped yet), and applies its own checks (points, god
    -- alignment, cooldown between attempts) and notifications, for example
    -- 'Not enough prayer points'. Returns true once the game has the request.
    function A.activate(pc, record)
        if not findApi() or not E.valid(record.data) then return false, 'Prayers are not available here.' end
        if not unlockedData(pc, record.data) then return false, 'This prayer has not been unlocked yet.' end
        local list, count = entries()
        for i = 1, count do
            local entry = list[i]
            local data = field(entry, 'PrayerData')
            if E.valid(data) and id(data) == record.id then
                local ok = pcall(function() api:TryActivatePrayer(entry) end)
                if not ok then return false, 'The game did not accept this prayer.' end
                return true
            end
        end
        return false, 'The game does not list this prayer.'
    end

    -- World change: drop everything. A new pawn keeps the UI API (it belongs to
    -- the HUD, not the pawn); only the points are dropped.
    function A.reset(world)
        points, maxPoints = nil, nil
        if world then api, apiMissing, comp = nil, nil, nil end
    end
    return A
end

return P
