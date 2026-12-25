# 0.5.3 — Open-wheel number keys and relog cooldown fix (2026-12-25)

- Pressing a number key (`1`–`0`, `-`, `=`) while hovering a skill on the open spell wheel casts that skill's numbered spell directly instead of falling through to Dragonwilds' native `1`–`8` spell hotkeys. Outer slots 10, 11, and 12 are labeled `0`, `-`, and `=`.
- Fixed stale spell cooldown timers and per-world waiver state persisting after relogging into a world where the client game clock resets to `0`.

# 0.5.2 — Click selection and native hotkeys (2026-12-18)

- Left-clicking a spell in BetterSpellWheel always casts the selected spell instead of the game's cached native wheel slot (fixes a 0.5.1 regression where the hidden native spell panel intercepted clicks while keeping the emote wheel visible).
- Pressing a native spell quick-access hotkey (1–8) while BetterSpellWheel is open closes the wheel and returns cursor control to the game.
- The emote wheel (**H** from gameplay or while BetterSpellWheel is open) remains visible.

# 0.5.1 — Emote wheel (2026-12-16)

- The game can display its emote wheel again. Press **H** or your assigned emote key.
- Switching to emotes clears pending spell selections and returns control to the game.
- The Windows installer now carries a digital signature from Restart Labs LLC.

# 0.5.0 — Prayer group and game update 27123512 (2026-12-08)

- New 13th wheel group: **Prayer**. It holds the utility spells of the game's new
  Prayer skill (Bark to Bones and Retrieve Gravestone moved there). The prayers
  themselves stay in the game's own prayer menu; the wheel does not show them.
- Fix for the new game build: rune costs were empty in 0.4.9. They now read the
  game's new `AbilityModule_CostItems` (the old `SpellModule_CostItems` is still
  supported).
- The skill ring has 13 equal sectors (artwork version 3, `Assets/v3`). Each
  spell fan shows up to 12 entries per page (was 6).
- Quick pick: `[` chooses Prayer while the wheel is open (`P` stays the game's
  spell book key); spell numbers go up to `=` (12).
- With quick pick on, the tooltip keeps its full text (for example "Requires
  Agility level 57.") before the key hint.
- Verification: see `docs/PRAYER-VALIDATION.md`. Checked in the game on build
  27123512 before the prayers were removed from the group (rune costs, Bark to
  Bones, Windstep cast, 13 sectors, `[` key). A game check of the final group
  (its 2 spells only) is still pending.

Also in 0.5.0 (merged after 0.4.9):

- Optional double-tap recast for controller and keyboard: tap the spell-wheel
  button (Y / Triangle or Q) twice to cast the last spell again without choosing
  it on the wheel. Requested by controller players for Windstep on agility courses.
- `DoubleTapSpell` in `config.txt` selects `Last` (default) or a fixed spell ID,
  for example `USD_Windstep`. `DoubleTapWindowMs` sets the time for the second
  tap (default 350, limited to 150–1000).
- Defaults off (`DoubleTapRecast=false`); existing configurations are preserved
  on update, so add the options manually to opt in.
- The recast uses the same native selection handoff as a wheel click. A refusal
  keeps the wheel open with the game's reason; a third tap closes it. Only a
  wheel opened by the game's own binding arms the double tap (not the emote
  return or saved slot keys). No extra loop or HUD; input is read on the
  existing tick while the wheel is open.
- Verification: offline unit and adapter-simulation tests (`tests/recast_test.lua`,
  `tests/runtime_test.lua`). Native controller and keyboard checks in the game
  are still pending.

# 0.4.9 — Earth enchantment artwork (2026-11-15)

- Enchant Weapon: Earth uses its native game artwork instead of the generic
  Attack skill icon. The texture is loaded from the installed game; no game
  artwork is included in the download.
- Spell discovery continues to use native progression. Documentation no longer
  presents the historical 39-spell snapshot as a current limit.
- Native unlocks, casting, rune costs, cooldowns and saved shortcuts are unchanged.
- Verification and current limitations: `docs/SPELL-ARTWORK.md`.

# 0.4.8 — Optional keyboard shortcuts (2026-11-14)

- Optional quick pick: open the wheel, press a number-row key to choose a skill,
  then a spell number to cast. Holding a key makes only one selection; mouse
  movement takes over normally. Enable with `QuickPick=true` in `config.txt`.
- Optional saved spell keys: enable `SlotHotkeys=true`, configure an unused
  `Slot1Key`–`Slot8Key`, then hover a spell and press that key to assign it.
  Press it with the wheel closed to use the native casting flow. Hover the
  centre and press it to clear. See README for supported keys and conflicts.
- Both features default off. Existing configurations are preserved on update;
  add the new options manually to opt in. Assignments use stable spell IDs,
  survive reload/restart and are shared across local characters, with each
  character's unlocks and native costs rechecked.
- Native targeting, cancel and saved spellbook slots are preserved. Shortcuts
  ignore menus, targeting and modifier combinations. Input stays on the existing
  game-thread tick without a separate HUD or loop. First-use layout and delayed
  label construction were corrected during native testing.
- Thanks to nachobenedetto for the proposal in PR #9; implemented independently
  through the existing adapter in PR #10. Native evidence covers keyboard/mouse
  in one Standard TEST World. Two-player/dedicated-server/current Together
  combination, controller hardware, other resolutions and wider compatibility
  remain unverified; see `docs/SHORTCUTS-VALIDATION.md`.

# 0.4.7 — Frame rate fix for older UE4SS builds

- The closed wheel no longer looks up any game object per frame. 0.4.2–0.4.6 checked the player controller with
  `StaticFindObject` every tick. UE4SS builds from before late August 2026 (the 3.0.1 release and experimental
  builds such as `0196ef29`) walk every object for that call: about 12 ms each, measured in game. On fast PCs this
  cost a large share of the frame (a community report: 75–100 fps without the mod, 35–45 with it). The controller is now
  checked through the engine's local player (`LocalPlayer.PlayerController`, about 1 µs). A replaced or removed
  controller is still noticed on the next frame, and a respawn now is too. The previous path check remains as the
  fallback.
- Opening, hovering and casting no longer look objects up either: native classes are cached, the magic component
  comes from the pawn, and the input subsystems and game state come from engine library calls. The native-panel
  guard runs at most once per frame.
- No change on current UE4SS builds (hash-table lookups, about 3 µs), which the easy installer ships.

# 0.4.6 — Smaller wheel artwork and cached spell data

- Wheel textures are cropped to their artwork (with a transparent filtering margin) instead of full 848 px
  frames. This preserves the generated pixels while reducing decoded pixel data from 15.58 MB to 1.45 MB.
  Cached in `Assets/v2/`; older cached PNGs in `Assets/` are left untouched for switching back.
- Handing input back after a cast reads only the five buttons it waits for (was 17 key queries per tick).
- From community PR #6 by dhenriques: the spell list is read once per World instead of on every open (it scanned
  all game objects twice), with unlocks refreshed per skill as you hover (at most every 10 s) and checked again when
  you cast; cooldown durations are still read fresh each open. Rune counts colour as soon as you hover a spell. The
  cursor is centred before it is shown. The hidden native wheel is no longer re-hidden on every open (provisional,
  pending an in-game no-flash check). Optional open-time profiling sections. The controller and native-panel
  liveness checks from 0.4.2–0.4.5 are kept.
- Native three-build results are mixed: lower open-idle p99, overlapping closed-idle results, worse navigation than
  PR #6 and longer opening-event frames. Native functional coverage is partial; see
  `docs/performance/20261023/NATIVE-RESULTS.md` and `tests/cropped-art-evidence.md`.

# 0.4.5 — Join crash fix

- Fix a crash a few seconds after joining a server. The wheel now waits until the World has finished loading (5 s
  after your character appears) before it connects to the game's spell wheel, and binds only live game objects.

# 0.4.4 — Instant wheel navigation

- Keep icons resident in Unreal and preload spell icons while the wheel is closed,
  preventing repeat synchronous asset loads during rapid navigation.
- Select and highlight in the current frame, with no dwell, smoothing or fades.
  Spatial boundary hysteresis still prevents accidental edge flicker.
- Update the open wheel every game frame; retain throttled background work.
- Measure only tooltip text and retain bounded text-fit results across openings.
- Read rune totals from the local player’s inventory components without a world-wide search.

Measured against the native wheel on SudoBlade; see `docs/INSTANT-VALIDATION.md`.

# 0.4.3 — Much lighter in the background; cooldowns update while closed

- Much lower background cost. The mod no longer searches the game's objects every
  frame: with the wheel closed it now uses about 2-3 ms of game-thread time per second
  instead of about 35, and about half as much while the wheel is open. The wheel only
  redraws what changed.
- Cooldown timers keep updating from the game after a cast while the wheel is closed,
  so the right time shows as soon as you open the wheel again.
- Instant spells (such as Tempest Shield and Windstep) start their timer when the cast
  animation ends; aimed and placed spells still wait for your confirmation, and a
  cancelled cast starts no timer.
- The game still decides whether a spell can be cast; timers never block a cast.
- New troubleshooting setting `PerfLog` in `config.txt` (default `false`): set `true` to
  log the mod's per-second cost and the frame time to UE4SS.log. Leave it off for normal
  play. Updating keeps your existing `config.txt`; add the line if you need it.

Measured and checked in-game: `tests/live-perf-0.4.3.txt`, `docs/COOLDOWN-VALIDATION.md`.

# 0.4.2 — Cooldowns follow the game (no-cooldown mods work again)

- Fixed: with a mod that removes spell cooldowns (e.g. Utility Spells - No Cooldowns),
  the wheel still showed cooldown timers and refused to cast those spells, mostly when
  playing on someone else's server. The wheel ran its own timer after each cast and
  blocked the spell until it ran out, even though the game would have allowed it.
- The game now always decides. The wheel never refuses a cast because of its own timer:
  it hands the spell to the game, and only says "On cooldown" when the game refuses it.
- When the game accepts a spell the timer thought was on cooldown, the timer is dropped
  and no new one is started for that spell until the game itself reports a cooldown.
- Cooldown lengths are read live from the game's spell data on every cast and while the
  wheel is open; a cooldown of 0 shows nothing. Timers re-sync with the game every second
  while the wheel is open.
- New `ShowCooldowns` setting in `config.txt` (default `true`): set `false` to hide the
  timers entirely. Updating keeps your existing `config.txt`; add the line to use it.
- Creative worlds don't enforce spell cooldowns; the wheel no longer blocks casts there either.
- Cooldowns still show and count down as before for players without such a mod.

Tested in-game with and without Utility Spells - No Cooldowns (`tests/live-cooldowns-0.4.2.txt`).

# 0.4.1 — CurseForge-ready packages

- The release ZIP now contains only `.lua` and `.txt` files, as CurseForge requires for
  Dragonwilds UE4SS mods. The wheel artwork is no longer shipped as images: the mod draws
  it on first launch (about a second, once) and keeps it in its `Assets` folder.
- README, LICENSE and NOTICE ship as `README.txt`, `LICENSE.txt` and `NOTICE.txt`.
- No change to the wheel, casting or cooldowns since 0.4.0.

# 0.4.0 — Centred radial, cooldowns, move while choosing

Brings in the improvements from the community fork (jackisace/rsdw-betterspellwheel,
PR #1 and its later 1.x builds), reviewed and adapted:

- The wheel is centred on screen with no background or side list. The hovered
  spell's name, tool requirement and rune costs appear in the middle of the wheel;
  each rune count is green when you carry enough and red when you don't. Its
  description appears in a tooltip bar under the wheel.
- Live cooldown timers on the outer ring. They come from the game itself: the last
  cast time of every spell (so cooldowns started before loading in or outside the
  wheel show correctly), the server's "on cooldown" notices, and the perk-adjusted
  duration (a spell's cooldown modifier perk, once unlocked). A spell still on
  cooldown can't be selected; the wheel says when it's ready.
- Keep walking while the wheel is open (WASD / left stick). Only the wheel's own
  buttons and the right stick are captured; the camera doesn't turn while the right
  stick drives the wheel.
- Controller: the right stick picks skills and, after choosing one, points straight
  at a spell (wider slices than the mouse). X / Square hands over to the game's emote wheel.
- Mouse: smoother pointing (light angular smoothing, wider rings with no gap, and
  hysteresis so slices don't flicker at their edges).
- The native wheel no longer flashes for a frame when the custom wheel opens or closes
  (`KeepNativeHidden`, on by default). The game's select sound is muted for the cast.
- The click or button that casts must be released for a moment before gameplay sees
  input again, so it can't also swing a tool or confirm targeting.
- If the game ignores the slot hand-off, the selected spell is written directly and
  re-checked, so the first cast after launch fires the spell you chose.
- A refused selection (on cooldown, missing runes or a tool) says why, in red, in the
  tooltip bar.
- Fixed a crash in the fork's code: it re-hid the game's own wheel every frame and could
  call into it after the game had rebuilt it. The mod now leaves it alone while closed
  and checks it still exists before touching it.

Tested in-game with mouse and keyboard (instant and aimed casts, cancel, cooldowns,
rune colours, walking while open). The new controller behaviour (right stick, emote
hand-off) has not been tested on a gamepad yet.

# 0.3.0 — Controller navigation

- Open using the native controller binding and browse skills with either stick or D-pad.
- Confirm to enter a skill, browse its spells, then confirm to cast through native targeting.
- Back returns to skills; a second press closes. Held buttons cannot skip both stages.
- Deadzone, directional hysteresis, repeat timing, neutral-stick gate and mouse handoff.
- Xbox / PlayStation hints, with a config override for Steam Input.
- Temporary input capture blocks gameplay and native UI bindings during browsing;
  teardown removes only this mod's mapping and actor.

# Changelog

## 0.2.2

A separate Windows setup EXE now installs the mod and includes UE4SS for fresh
installs. The ZIP includes INSTALL.txt with manual installation instructions.
The wheel and casting behavior are unchanged.


## 0.2.1

The mod is now **BetterSpellWheel** (formerly SpellBranches), with its own source
repository: [Proxify/rsdw-betterspellwheel](https://github.com/Proxify/rsdw-betterspellwheel).
The install folder, in-game title and release archive use the new name. The skill
mapping and casting behavior are unchanged from 0.2.0.

## 0.2.0

Windstep is now under **Agility**, alongside Phase Dash and Recall. Jagex moved
it in [update 0.12.1](https://dragonwilds.runescape.com/news/0.12.1-update);
its asset filename retained the old skill. This release reads the native
progression lists for all skills instead of inferring ownership from filenames.
All 39 current assignments were checked against that progression data.

The wheel now uses larger icons and compact slot numbers. A matching spell list
keeps full names and required levels in a fixed panel, with separate space for
the selected spell's description, cost, cooldown and feedback. Text is fitted
using the game's rendered font metrics. No full spell name crosses a wheel slice.
