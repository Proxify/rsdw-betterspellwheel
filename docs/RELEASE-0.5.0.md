# BetterSpellWheel 0.5.0

For Dragonwilds game build 27123512 (the update that added the Prayer skill and moved spells).

- New 13th wheel group, **Prayer**, with the utility spells of the Prayer skill (Bark to Bones, Retrieve
  Gravestone). The prayers themselves stay in the game's own prayer menu.
- Fix: rune costs were empty in 0.4.9 on the new game build. They show again.
- 13 skill sectors, up to 12 spells per page, `[` quick-pick key for Prayer, full tooltip text with quick pick.
- Also included: optional double-tap recast (merged after 0.4.9, off by default).

Production payload source: `7518a84f4fbf9d40444dd04ff8ec46cf8ae1dcd1`, based on merged main
`6d26d0a83c33d631c1b605acc026078e1e54bc45` (PR #12 and PR #13). Only the version literal differs.
The release documentation commit adds no payload changes. Installer source and stub are unchanged from 0.4.7.

| Artifact | SHA-256 |
| --- | --- |
| BetterSpellWheel-0.5.0.zip | `aab666fb78c36a7542a7cfab6d3961a87dc7bf36afb566f48722735fdac1fa03` |
| BetterSpellWheel-0.5.0-setup.exe | `b34783f3bb1e4c350e6810cf66f3671b7fc4f70c2be9b4d99ec1cfd01ae056c6` |
| BetterSpellWheel-0.5.0.rspkg | `030523b58467942bd3d0380ccaaf0d5ff6b2b21269840cc075ec16fe4123a63f` |

The ZIP contains only `.lua` and `.txt`. All 19 production files match the source in the ZIP and the EXE.
The RSence package was read back with the installer reader. Stores receive only the ZIP.

## Checks and limits

- `python tests/run.py`: all 21 suites pass.
- All ten isolated Windows installer cases pass (fresh install, update with settings kept, uninstall, existing
  UE4SS layouts, conflicts, invalid targets, junctions). No real game, mod, save or desktop was changed.
- In the game (build 27123512, test VM, throwaway world, test character), on the PR #13 revision before the
  prayers were removed from the group: 0.4.9 loads and casts; rune costs show again; Bark to Bones in the
  Prayer group; Windstep cast through the wheel; 13 sectors and the `[` key; wheel closed 1–7 ms/s with no
  object searches per tick. Details: [PRAYER-VALIDATION.md](PRAYER-VALIDATION.md).
- Not yet checked in the game: the final Prayer group with only its 2 spells, a cast of a Prayer spell,
  controller input, mouse clicks on the VM, a joined client on a dedicated server, and the double-tap recast.
