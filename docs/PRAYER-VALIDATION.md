# Prayer group validation — 2026-12-08

Source: branch `work/l-bsw-prayer`, on 0.4.9. Not released.
Game client: Steam build 27123512 (the update that added prayer and moved spells).

## Scope

The Prayer group holds the utility spells of the game's Prayer skill: Bark to Bones (level 11) and Retrieve
Gravestone (level 50). They are normal utility spells and use the normal spell path (unlock, rune costs, cast,
cooldown). The 11 prayers (Burst of Power, Vigor, god prayers and the others) are not on the wheel: by the
user's decision of 2026-12-08 they stay in the game's own prayer menu. An earlier revision of this branch had
the prayers on the wheel; that code is removed.

## Test setup

- nJoyDesk Hyper-V VM `rsdw-client-2` (from checkpoint CleanBaseline), Windows client, UE4SS from the BSW installer.
- Throwaway Standard world `BSWPRAYER`, test character `TradeTesterB`. No user characters or worlds.
- Reload: BetterSpellWheel's own development console (`dev.txt`, `in.lua` / `out.txt`), never UE4SS Ctrl+R.
- Fixtures (TEST world only, authority calls): `InventoryComponent:AddItemByData(ITEM_Rune_Air, 50)`, and
  `AddHydration` / `AddSustenance` / `SetHealth` to keep the character at 100 HP.
- Input: keyboard through the VM input helper. Mouse movement and hover reach the game, mouse buttons do not.

## 0.4.9 on the new build

- Loads, binds to the world and opens. Casting works.
- Bug: rune costs are empty, because the game renamed `SpellModule_CostItems` to `AbilityModule_CostItems`.
  Fixed on this branch (both names are read).
- The game moved spells between skills. The catalogue reads the skills from the game data, so the moved spells
  are in their new groups without code changes: Bark to Bones and Retrieve Gravestone are now in Prayer;
  Farming has Rapid Growth (74) and Compost (80); Agility has Windstep (5), Phase Dash (44), Recall (57).
- `ESkill` Prayer = 17 (`SKILL_Prayer`, maximum level 99).

## Verified natively (on the earlier revision that also had the prayers)

These parts are unchanged by the removal of the prayers:

- 13 skill sectors with the new art; the `[` quick key labels Prayer; the hint reads "Choose skill 1-0, -, = or [".
- Bark to Bones in the Prayer group with its native icon and its rune costs (cost fix).
- Windstep cast through the wheel (twice).
- With the quick-pick hint on, the tooltip keeps its prefix text (seen natively).
- Performance (game thread, PerfLog): wheel closed 1–7 ms/s with no object searches; wheel open 30–50 ms/s,
  3 `FindAllOf` and 9 `StaticFindObject` calls only on the first open (catalogue), none per tick after that.
  Removing the prayers removes one object search per world and the once-a-second prayer reads.

## Offline only

- `tests/run.py`: all 21 suites pass. `tests/model_test.lua` checks that the Prayer group holds the Prayer
  skill's utility spells in level order.
- The current revision (prayers removed) is not yet checked in the game.
- Controller navigation of the 13th sector (the input code is shared and tested offline; no controller on the VM).

## Open

- Native check of the current revision: the Prayer group with only its 2 spells, and a Bark to Bones or
  Retrieve Gravestone cast from it.
- Mouse click selection (mouse buttons do not reach the game in the VM).
- Joined client on a dedicated server.

## Media

`docs/review-media/20261208/`: stills 01 (0.4.9 empty rune costs), 05 (Bark to Bones rune costs in the Prayer
group, earlier revision) and 09 (Windstep cast).
