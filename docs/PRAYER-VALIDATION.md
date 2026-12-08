# Prayer group validation — 2026-12-08

Source: branch `work/l-bsw-prayer`, on 0.4.9. Not released.
Game client: Steam build 27123512 (the update that added prayer and moved spells).

## Test setup

- nJoyDesk Hyper-V VM `rsdw-client-2` (from checkpoint CleanBaseline), Windows client, UE4SS from the BSW installer.
- Throwaway Standard world `BSWPRAYER`, test character `TradeTesterB`. No user characters or worlds.
- Reload: BetterSpellWheel's own development console (`dev.txt`, `in.lua` / `out.txt`), never UE4SS Ctrl+R.
- Fixtures (TEST world only, authority calls): `ProgressComponent:UnlockPrayer` for Vigor and Burst of Power,
  `InventoryComponent:AddItemByData(ITEM_Rune_Air, 50)`, and `AddHydration` / `AddSustenance` / `SetHealth`
  to keep the character at 100 HP for the recordings.
- Input: keyboard through the VM input helper. Mouse movement and hover reach the game, mouse buttons do not
  (several methods tried). So activation is tested through the keyboard quick pick, which calls the same
  `selectSpell` → `selectPrayer` path as a mouse click.

## 0.4.9 on the new build

- Loads, binds to the world and opens. Casting works.
- Bug: rune costs are empty, because the game renamed `SpellModule_CostItems` to `AbilityModule_CostItems`.
  Fixed on this branch (both names are read).
- The game moved spells between skills. The catalogue reads the skills from the game data, so the moved spells
  are in their new groups without code changes: Bark to Bones (11) and Retrieve Gravestone (50) are now in
  Prayer; Farming has Rapid Growth (74) and Compost (80); Agility has Windstep (5), Phase Dash (44), Recall (57).

## Game facts measured on 27123512

| Item | Result |
|---|---|
| Prayer skill | `ESkill` value 17, `SKILL_Prayer`, maximum level 99 |
| Prayer list | `PrayerUIAPI.AllPrayerDisplayInfo` (HUD UI subsystem): 11 entries; read the property array, the getter array cannot be indexed from Lua |
| Unlock | `ProgressComponent:IsPrayerUnlocked(PrayerData)` |
| Activation | `PrayerUIAPI:TryActivatePrayer(entry)` — the prayer menu's own request |
| Points | `PrayerComponent` on the player controller: `GetCurrentPrayerPoints`, `GetMaxPrayerPoints` (1 at Prayer level 1; one point takes about 13–18 minutes to charge) |
| Equipped | `PrayerComponent.EquippedPrayer` (the G-key slot on the HUD) |
| Active | `HasActivePrayer()` is true and only the active prayer's entry has `bIsActive` |

`TryActivatePrayer` activates the chosen prayer and does **not** change `EquippedPrayer` (Vigor stayed equipped
while Burst of Power was active). With no prayer equipped, the first request equipped and selected it.
With 0 points the game shows "Not enough prayer points" and nothing changes.

Calls that crashed the game (do not use): `GetActivePrayerDisplayInfo` (struct return value), reading
`PrayerComponent.LoadedActivePrayer`, and `ForEachFunction` on the `PrayerDisplayInfo` script struct.
Icon and LockedIcon are soft references and are not read.

## Verified natively

- 13 skill sectors with the new art; `[` quick key labels Prayer; the hint reads "Choose skill 1-0, -, = or [".
- Prayer group: 13 entries (11 prayers and 2 utility spells) on 2 pages, native prayer icons, locked prayers
  dimmed, detail panel with the prayer-point cost (red with 0 points), unlock level, god prayers
  "Aligned with Guthix/Saradomin/Zamorak", and "Equipped." for the G-key prayer.
- Activation through the wheel: Burst of Power activates (character animation and halo, buff icon at the health
  bar, 1 → 0 points, about 19 seconds). The probe during the buff read `HasActivePrayer() = true` and
  `bIsActive = true` on the Burst of Power entry only.
- Active mark: with the fix in this branch, the wheel opened again during the buff shows a green "On" on Burst of
  Power, and no mark after the buff ends. With the quick-pick hint on, the tooltip keeps its prefix ("Equipped."
  on Vigor, seen natively; "Active." uses the same text path and is covered offline).
- Refusal: with 0 points the game shows "Not enough prayer points"; the wheel does not mark anything active.
- Spells: Windstep cast through the wheel (twice), Bark to Bones shows its rune costs (cost fix).
- Performance (game thread, PerfLog): wheel closed 1–7 ms/s with no object searches; wheel open 30–50 ms/s,
  3 `FindAllOf` and 9 `StaticFindObject` calls only on the first open (catalogue), none per tick after that.

## Offline only

- `tests/run.py`: all 22 suites pass, including `tests/prayer_test.lua` (records, unlock, equipped versus
  active, refusals, one object search per world, missing API or class).
- Controller navigation of the 13th sector and the 12-slot fans (the input code is shared and tested offline;
  no controller on the VM).

## Open

- Mouse click on a prayer (mouse buttons do not reach the game in the VM; the click calls the same function).
- Prayer time remaining: no safe readable time was found (the struct getters crash), so an active prayer shows "On".
- Dedicated server (joined client) latency of the active mark.

## Media

`docs/review-media/20261208/`: `bsw-prayer.mp4` (48 s: Prayer group, Burst of Power activated through the wheel,
the active mark, Windstep cast; HP 100 in all frames) and stills 01–09. The video was encoded on nJoyDesk.
