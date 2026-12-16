# BetterSpellWheel Windows installer

The setup EXE is a separate release download. It finds Dragonwilds through Steam,
asks for a folder if detection fails, and installs the same production files as
the ZIP. The ZIP includes INSTALL.txt and never includes the EXE.

The installer adds the tested Dragonwilds UE4SS bundle only if absent. Existing
UE4SS and loader files are preserved, config.txt is kept on updates, and mods.txt
is merged without replacing other entries. Run again for Update / Uninstall.
Uninstall removes this mod's folder and removes installer-owned UE4SS only if no
other mod folders remain. Runtime data is untouched during updates.

Commands: `/silent`, `/dir=<game folder>`, `/uninstall`, `/detect`.
The log is `%TEMP%/BetterSpellWheel-install.log`. Exit 0 means success; failures
return 1. Restart Labs LLC signs the release installer. It refuses a running game, conflicting
loader, old SpellBranches folder, or junction/symlink target.

## Build

Run from the repository root in a Windows x64 Native Tools Command Prompt with a clean copy of the tested
Dragonwilds UE4SS bundle (3.0.1-f6d5f942). Dependencies and generated binaries are
not stored in Git. Include the UE4SS MIT license with the bundle.

Use the Windows SDK and the Azure Artifact Signing client. Set `ARTIFACT_SIGNING_DLIB` to the x64
`Azure.CodeSigning.Dlib.dll` if the tools are outside the default location. Supply `AZURE_TENANT_ID`,
`AZURE_CLIENT_ID` and `AZURE_CLIENT_SECRET` only in the build process environment.
The build signs the complete installer and checks the certificate chain, publisher, timestamp and payload before saving it.

```bat
set RSENCE_SIGN=1
mkdir dist
cl /O2 /MT /utf-8 /D_CRT_SECURE_NO_WARNINGS /Fodist\setup.obj /Fedist\setup-stub.exe installer\setup.c /link /SUBSYSTEM:WINDOWS shell32.lib ole32.lib advapi32.lib user32.lib
python tools/package.py
python installer/build.py dist/setup-stub.exe inputs/ue4ss inputs/dwmapi.dll installer/UE4SS-LICENSE.txt dist/BetterSpellWheel-0.5.1-setup.exe
python tests/release_test.py --signed dist/BetterSpellWheel-0.5.1.zip dist/BetterSpellWheel-0.5.1-setup.exe
```

Both builders use `tools/release_manifest.py`. The EXE builder emits a companion
`.manifest.json` with SHA-256 values for all payload entries, used by Windows
installation checks. It also reads its payload back and verifies exact bytes.
The setup stub derives its installed file list from those entries, including
all production Lua scripts. The mod creates the artwork cache at runtime.

Source adapted from this project's PlayerTrading installer. The BSWPAY01 payload
format is documented in setup.c. No new external installer runtime is required.

## Test

Use `tests/installer_windows.ps1 -Mode Guard` while the authorized test client is
running, then `-Mode Suite` with it closed. The script only creates disposable
fake game directories beneath D:/rsdw-mods/repl. It verifies installed hashes,
configuration/data retention, idempotent enablement, loader collisions, old-name
collisions, junction refusal, both existing UE4SS layouts and uninstall isolation.
Use `/dir=<disposable game folder>` without `/silent` for interactive UI checks.
Never run these tests against a real game folder or the development junctions.
