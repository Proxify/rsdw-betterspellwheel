-- Run once through BetterSpellWheel's development console on a TEST client
-- after pressing H. Repeat after Q. No writes, hooks, timers or retained objects.
local mod = assert(_G.BetterSpellWheel, "BetterSpellWheel is absent")
assert(not mod.disabled and mod.radial, "Wait for BetterSpellWheel to bind")
local lib = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
local valid = StaticFindObject("/Script/Engine.KismetSystemLibrary:IsValid")
local function live(o)
    return o and o:IsValid() and valid(lib, o) == true
end
local function geometry(o)
    local v = o.RenderTransform.Translation
    return ("visibility=%s opacity=%.2f offset=%.0f,%.0f"):format(
        tostring(o:GetVisibility()), o:GetRenderOpacity(), v.X, v.Y)
end
-- Use a fresh panel and its live children. Read only the cached wrapper address.
local expected = mod.radial:GetAddress()
for _, panel in ipairs(FindAllOf("WBP_Spellcasting_MainPanel_C") or {}) do
    if live(panel) and panel:GetFullName():find("/Engine/Transient", 1, true) then
        local spells = panel.SpellRadialWidget
        if live(spells) and spells:GetAddress() == expected then
            local emotes, switcher = panel.EmoteRadialWidget, panel.WidgetSwitcher
            assert(live(emotes) and live(switcher), "The emote selector or switcher is absent")
            return table.concat({
                ("custom=%s switch=%s slices=%s"):format(tostring(mod.open),
                    tostring(switcher:GetActiveWidgetIndex()), tostring(emotes.Slices:GetArrayNum())),
                "panel " .. geometry(panel),
                "emotes " .. geometry(emotes),
                "spells " .. geometry(spells)
            }, "\n")
        end
    end
end
error("No live spell panel owns the bound selector")
