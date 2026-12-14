# Modellos Server RC5

**Pick your shot. Pick the next map.** Two server profiles for Plutonium T6 multiplayer. Join the FFA lineup or play two lives per round in Search & Destroy.

On your first spawn, press **Start or Esc** and select **Modellos Mod** above **Choose Class**. S&D gives human players **2 lives per round**. The tip appears once per match.

## Start here

- **Hosting** Extract the whole ZIP. Run Install-Server.cmd once on the server account, then Start-FFA.cmd or Start-SD.cmd. You need BO2 with Studio and Vertigo, Plutonium and a T6 multiplayer server key. See [Hosting.md](Hosting.md) for passwords, admin access, FastDL and manual installation. The starter uses normal server networking and will be joinable if reachable.
- **Joining** If the host uses FastDL, join normally. Otherwise run Install-Client.cmd once with BO2 closed. It installs only the server menu and its metadata. Connect to the server. Open **Start / Esc > Modellos Mod**. Use the D-pad and A to select and B to go back.
- **Admin** Nobody has special access on a fresh install. Send **!mm id** in game chat. Put the displayed GUID in the installed modellos_common.cfg under mm_server_admins and restart. The server checks the sender for every privileged action.

## Grant VIP

Open **Modellos Mod > VIP Menu > Players**, select a human and confirm **Grant VIP**. To remove access, select them again and confirm **Revoke VIP**. The gold VIP Menu appears for authorized players. The game checks the server's account list every time a restricted action is used.

| Access | Controls |
| --- | --- |
| Everyone | Fast Last (FFA), Drop canswap (both modes), D-pad trick binds, timing, classes, camos, personal save and load, Reset Shot, Clean HUD, map voting |
| VIP | Sniper Assist, Players roster, individual bot movement, Freeze & face, Reset bot spots |
| Admin | All VIP tools, VIP grants and revocations, human player controls and kicks, bot spawning, loadouts, removal and group controls, Last Only, Fast Restart |

In-game grants follow the player's GUID across reconnects and map changes in that server process. See Hosting.md to keep an approved list across server restarts. Only list your own GUID as an admin if you want sole control. Regular players cannot use VIP functions through chat or old shortcuts.

## Set up your shot

**Trickshotting > Binds** opens the four direction cards. Choose a direction, group and action. Match the Fast Mag label to your class. Fire a round before a reload trick and keep spare ammo. The menu targets 59 FPS. Timing adjusts reload offset and sprint hold. Check bind setup shows the held weapon. Use Restore stock action to clear one direction.

The server menu keeps its own saved choices. Fresh profiles leave every direction alone. Assigned directions use the game's physical D-pad binds, which can persist when you disconnect. Restore those directions before leaving to use stock controls elsewhere. The private mod folder and its saved bind names are separate.

**My Classes** opens the game class picker. **Preset Classes** offers Hybrid NAC, R870 NAC, Five-Seven Instaswap, Select-Fire SMG and Tomahawk / Ballistic Knife. Toggle keep preset to reapply your selection on respawn. Camo changes preserve the weapon string and ammo. 

**Trickshotting > Fast Last** takes your own FFA score to one kill below the limit. **Trickshotting > Drop canswap** has a three-second cooldown in both FFA and S&D. All players can assign these under **Binds > direction > Shortcuts**. In S&D, a saved Fast Last direction returns to stock until the next FFA match.

**Save position** replaces your own save. On respawn the server checks for an open spot before returning you. Load position also works manually. Saves belong to the current match. You can use **!save** and **!load** in chat. Menu actions that need server logic also use chat, so other players may see command text.

**VIP Menu > Sniper Assist** starts off. It considers airborne Ballista or DSR-50 misses near an unobstructed opposing practice bot. Weak, Medium and Strong give a 40%, 60% or 75% chance on an eligible miss. Shot distance is a separate limit of 100, 250 or 500 game units. A direct hit stays manual. The host can disable assist in the common profile.

## Run a lineup

FFA starts with three bots by default, up to six with Spawn Bot. Each gets a different map slot. Overflow uses nearby ground. VIPs can select **VIP Menu > Players > bot name > Move to crosshair** to move just one. Admins can use **VIP Menu > Bots** to move the group. Frozen bots face a nearby player. Knives only and restore loadout are also available. Admins can freeze, move or kick another non-admin. A human freeze expires after 30 seconds or on respawn.

In S&D, join the same team as the other trickshotters. The server requests one opposing bot when only one team has humans. The first spawn gives each human one extra life. The bot gets one life and holds its spot while its AI can aim and fire. Removing it pauses automatic replacement for that round. On both profiles, bots start with 30 HP from the 100 HP baseline, cannot deal direct player damage and take sniper hits. The unranked match bonus is a display only.

## Vote after the final replay

Aim and Fire browse the three cards. Jump confirms. You can also type **!vote 1**, **!vote 2** or **!vote 3**. Change your vote until the timer ends. Only the latest vote from each connected human counts. Ties draw from the leaders. With zero votes the server picks one of the three cards. An empty server retains its configured rotation. The mode stays the same.

## Release checks

This build has offline coverage. A live dedicated server and two connected clients have yet to verify the following.

1. Join as an admin and ordinary player. Check the pause menu, personal saves and role separation. Verify that **!mm restart** and **!mm ranked_mode_1** from the ordinary player have no effect. Grant VIP, turn on assist, revoke VIP while the menu is open, and check that assist turns off. Confirm that a VIP cannot move a human or change another player’s role.
2. In FFA, try one more bot than the map has spots. Move a bot, respawn it and check that other bots stay in place. Check 30 HP and incoming damage.
3. In S&D, check both human lives, the single bot life, a side switch and the final match bonus. Confirm no vote appears between rounds.
4. Test a timed reload and a pickup at 59 FPS. The 30 pickup commands use the server's actual gameplay values. They no longer try to change protected settings, so verify the timings in a live match.
5. Save, spend ammo and equipment, then use Load and Reset Shot. Check full class quantities, blocked-position feedback, the three-second shared limit and two-second protection. Attack another human during protection and check that the attack removes your protection. Turn Clean HUD on and confirm the menu remains usable.
6. With Last Only on, verify ordinary FFA kills can advance the score and bonus-point kills cannot skip last. In S&D, check the final elimination before and at team match point, then repeat with the admin rule off.
7. Vote with both clients, change one vote, and disconnect one voter. Check the winner, the next map, retained mode and return of normal controls. Repeat with a tie and with nobody voting.

The installers upgrade unmodified RC1 through RC4 scripts and client files after backing them up. Existing CFGs are preserved. Custom script and menu versions stop the installation for manual review. To uninstall, stop the server, revert to the original launcher and remove only the installed entries from Files.json. On a client, only the two files under mods/mp_modellos_server are installed.

## RC5 setup tools

Reset Shot returns to your save, refills your current class, and cancels pending swap and assist work. Assign it under Binds > direction > Shortcuts. All 166 original actions remain, plus Reset Shot.

Load and Reset Shot share a three-second successful-use limit. Setup protection lasts two seconds. Clean HUD hides practice text and protection text while keeping protection, the menu, stock HUD and map voting. Reset Shot never clears spam or shot duplication limits.

VIP Menu > Bots adds Freeze & face and Reset bot spots. Reset preserves slots and lives. A blocked FFA lineup stays in place. S&D retries its exact spot when clear.

Admin Last Only defaults ON. FFA allows regular scoring toward last and prevents bonus kills from skipping match point. S&D requires the shooter's team to reach match point before its final elimination can end the round. With one practice bot, early rounds must advance through objectives or time, or an admin can disable Last Only. Objectives, timeouts, self-damage and world damage remain unaffected.

Spawn and position loads refill primary weapons and assigned class equipment quantities. Killcam events refill live shooters. Spectators refill on their next spawn. There is no continuous ammo loop. Native killcam speed and audio remain unchanged. There are no slow-motion settings.

Offline checks passed. Live multiplayer verification is still required for damage, replay audio, geometry and input timing.
