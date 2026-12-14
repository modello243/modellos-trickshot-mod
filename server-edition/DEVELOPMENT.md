# Modellos Server RC5 development notes

The server and client have separate responsibilities. The server receives the engine's sender entity with the say event. It validates each action, looks up current GUID permissions and resolves the selected connection token again before acting. All roster names are display-only. Client role dvars only affect menu visibility. The account list mm_server_admins controls grants. mm_server_vips unlocks the roster, single-bot positioning, lineup hold/reset and assist. All live, unfrozen players can drop a canswap or use Fast Last in FFA. Canswap also works in S&D. Revocation cancels queued assist and disables the current mode. The sender never supplies map filenames, arbitrary weapon names, commands to run on the server or the identity of the acting player.

- modellos_server.gsc initializes practice, dispatches menu requests, updates client panels and handles the first-spawn menu tip, lives, personal practice saves, loadouts and the match bonus display.
- modellos_server_assist.gsc wraps the stock damage callback, protects players from bots and limits assist to registered test clients. Preferences belong to the individual player. The client remembers preferred strength and distance.
- modellos_server_bots.gsc allocates bot slots and reserves them through respawns. It uses the existing five FFA lineups and seven S&D positions. Bot control overrides end with the match.
- modellos_server_vote.gsc appends a synchronous callback to the stock post-round event list. It leaves the replay handler installed. The ballot updates only sv_maprotationcurrent, preserving the configured rotation as a fallback.
- class.lua is the editable LUI under server/mods/mp_modellos_server/raw/ui_mp/t6/hud. The T6 Lua bytecode and nine client CFG files are packed in mod.iwd. Only mod.iwd and mod.json are installed on clients.

## Rebuild on Windows

Use Python 3.11+, Node, the PC T6 GSC compiler gsc-tool and hksc-t6.exe. The menu test needs a Lua 5.1 or LuaJIT library. Set LUA51_DLL to its full path if needed. The compilers, runtime and game files are external development tools and are excluded from both packages.

```powershell
python build.py C:\path\to\compilers
python tests/menu.py
node tests/scenarios.js
python package.py C:\path\to\output
```

The build verifies script references, compiles GSC temporarily, packs the compiled menu, checks the IWD and regenerates Files.json. The deployment ZIP uses readable GSC source, supported by Plutonium. Packaging verifies both ZIPs and runs Windows install tests against the extracted deployment package in a temporary directory.

The Lua tests use mocked engine calls. The scenario tests translate selected GSC function bodies for execution in JavaScript with engine stubs. They exercise vote draws, winners, disconnects, role checks, bot slots, assist preferences and life grants. They cannot validate GSC linking, collision geometry, engine input, network sync, HUD visibility or actual map changes. See the release checks in README.md for the remaining live tests.

RC5 modifies the main script for refill/reset/protection/HUD, assist script for Last Only, bots for hold/reset, Lua for public/VIP controls, metadata, installer, packaging, manifests and tests. RC4 backup is in the sibling modellos-server-rc4-backup folder. The server release remains separate from the private mod.

## RC5 modified files

| File | Purpose |
| --- | --- |
| server/scripts/mp/modellos_server.gsc | First-spawn help, refill, Reset Shot, setup protection, personal Clean HUD and admin rule dispatch |
| server/scripts/mp/modellos_server_assist.gsc | Post-modifier Last Only damage checks and setup protection |
| server/scripts/mp/modellos_server_bots.gsc | Authorized hold/reset controls, rate limits and collision-aware default placement |
| server/mods/mp_modellos_server/raw/ui_mp/t6/hud/class.lua | Public and VIP menu entries, status labels and Reset Shot assignment |
| server/mods/mp_modellos_server/mod.iwd | Compiled Lua and the existing nine controller CFGs |
| server/mods/mp_modellos_server/mod.json | RC5 release metadata |
| Files.json | Runtime file integrity manifest |
| Install.ps1 | Recognized RC1–RC4 upgrade hashes and verified backups |
| build.py | Compilation and byte-identical IWD preservation when client content is unchanged |
| package.py | Deployment and source ZIP generation with install verification |
| tests/menu.py | Original 166 actions, Reset Shot, Tactical controls and menu access checks |
| tests/scenarios.js | Damage, roles, bot placement, refill, reset and cooldown scenarios with engine stubs |
| tests/install.py | Isolated installs and previous-release upgrades, including GUID preservation |
| README.md, Hosting.md, DEVELOPMENT.md | Usage, upgrade instructions, implementation notes and remaining live checks |

The ordinary killcam implementation is retained. No stock replay function is replaced and no playback-speed preference is exposed.
