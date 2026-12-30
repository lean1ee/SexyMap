# SexyMap Agent Instructions

Target environment: **WoW Forever (`1.60.1` build `71619`, TOC `16001`)**, Midnight-compatible secret-values / minimap / UI-taint-safe APIs.

## Constraints
- **Sync to client**: After editing files in `SexyMap/`, always run `/mnt/ssd_2/projects/wowPitBull/sync_sexymap.sh` (validates Lua syntax via `luajit -bl` and syncs to WoW `_forever_/Interface/AddOns/SexyMap`).
- **SavedVariables**: Never modify WoW `SavedVariables` (`SexyMap2DB`) while `Wow.exe` is running.
- **External libs**: `SexyMap/Libs/` external libraries (`AceGUI-3.0`, `AceConfigDialog-3.0`, `AceConfigRegistry-3.0`, `LibSharedMedia-3.0`, `AceGUI-3.0-SharedMediaWidgets`, `LibDDI-1.0`, `LibDBIcon-1.0`) are excluded from git; only `LibStub.lua`, `CallbackHandler-1.0`, and `LibDataBroker-1.1` are tracked in git.
- **Standards**: Follow Blizzard Midnight Secret Values & Combat Lockdown / Taint rules (see shared reference in `../PitBull4/Docs/STANDARDS.md`).
