# Hosting Modellos on Plutonium T6

Choose a profile for each server instance. The end-of-match vote keeps that profile's game mode. Raid starts both rotations. FFA requests three bots when the first human spawns. Set mm_server_ffa_start_bots to 0 for manual spawning or adjust it up to mm_server_max_bots. Removing bots ends the startup fill for that map.

| Profile | Rules | Maps available for voting |
| --- | --- | --- |
| `modellos_ffa.cfg` | 30 points, 10 minutes, up to six practice bots | Raid, Carrier, Vertigo, Studio and Standoff |
| `modellos_sd.cfg` | First to four wins, 90-second rounds, one opposing bot | The FFA maps plus Turbine and Yemen |

## Prepare a separate server

Extract the entire ZIP to a local folder before running the launchers. Windows can flag downloaded scripts as unsigned. If your system requires signed scripts, use the manual installation and existing T6ServerConfigs launcher instructions below. No change to your Windows execution policy is necessary.

1. Use a separate Windows account or VPS for the server. Follow [Plutonium's T6 server setup](https://plutonium.pw/docs/server/t6/setting-up-a-server/) with your game files, including the Uprising maps Studio and Vertigo. Joining players also need those maps.
2. Extract the ZIP. With the server stopped, run `Install-Server.cmd` on the server account. For a manual install, copy only the contents of the package's server folder into %LOCALAPPDATA%\Plutonium\storage\t6. The three profile files sit at the top level, the rules go under gamesettings, the scripts under scripts\mp and the menu under mods\mp_modellos_server. There is no dependency on a private install.
3. Create a multiplayer server key on the [Plutonium platform](https://platform.plutonium.pw/). For a restricted test, uncomment g_password in the installed modellos_common.cfg and replace the example before starting. Without a password, reachable players can join.

## Launch a profile

Run Start-FFA.cmd for UDP 4977 or Start-SD.cmd for UDP 4978. Enter the path to the BO2 game folder that contains zone, then enter your T6 MP server key at the masked prompt. You can also drag your game folder onto the desired launcher. The launcher passes the key directly to Plutonium and does not write it into any package file. Use distinct keys and ports for concurrent instances. To change the default port, edit the -Port number in the relevant Start file.

For an existing [T6ServerConfigs launcher](https://github.com/xerxes-at/T6ServerConfigs/blob/master/!start_mp_server.bat), use the following settings in a separate copy.

```bat
set key=YOUR_SERVER_KEY
set cfg=modellos_ffa.cfg
set name=Modellos FFA
set port=4977
set mod=mods/mp_modellos_server
```

For S&D, select `set cfg=modellos_sd.cfg`. If running both together, give each launcher its own server key and port, such as 4978 for S&D. The two profiles already use separate logs. The official batch file supplies `+set fs_game`, `+exec` and `+map_rotate`. Start the copy from the game directory. Allow the chosen UDP port through the host firewall and forward it on the router when hosting from home.

## Join and grant admin access

For a manual install, copy the `server\mods\mp_modellos_server` folder into the client's `%LOCALAPPDATA%\Plutonium\storage\t6\mods` directory. Verify the installed file ends in `mods\mp_modellos_server\mod.iwd`.

For [Plutonium FastDL](https://plutonium.pw/docs/server/t6/fastdl/), mirror only the public `mods/mp_modellos_server/` tree on the web host. Uncomment `sv_wwwBaseURL` in `modellos_common.cfg` and set it to the web root above `mods/`. For example, if the base URL is `http://files.example.org/t6/`, verify that `http://files.example.org/t6/mods/mp_modellos_server/mod.iwd` downloads the correct file. Keep the launchers, configuration and server scripts off the download host.

With the game running, enter `password YOUR_PASSWORD` in the game console if the server requires one, then `connect SERVER_IP:4977` using the actual address and port. On a shared PC, start the client first and use `127.0.0.1`. In game chat, send `!mm id` to see your own GUID. Add the exact GUID to `mm_server_admins` in `modellos_common.cfg` and restart the server. Separate multiple GUIDs with spaces inside the quotes. An empty list grants no admin access. Use a second ordinary player to check that admin commands are denied.

## Manage access

Open **VIP Menu > Players > player name > Grant VIP** and confirm. Select **Revoke VIP** to cancel active assist immediately and block further VIP requests. The server checks the account GUID, even when a player sends a command directly. Names are only labels. Bots and admins cannot be assigned VIP through this menu. Only admins can grant or revoke. For sole control, leave only your own GUID in mm_server_admins.

In-game grants change the server process's mm_server_vips list. To set the starting list each time the server launches, add a line to the installed modellos_common.cfg using actual space-separated GUIDs, using this format.

```cfg
set mm_server_vips "12345 67890"
```

Omit the line for no permanent VIPs. Remove an entry from this file too when revoking a permanent grant. The game does not rewrite the CFG. The runtime list has a 240-character limit. With mm_server_assist set to 0, Sniper Assist is unavailable even to admins. Map votes remain open to all connected humans.

## Upgrade from RC4

Stop the server and close BO2. Extract RC5. Run Install-Server.cmd and update clients with Install-Client.cmd or replace mod.iwd and mod.json on FastDL. Existing CFGs and GUIDs are preserved. Recognized RC1 through RC4 files are backed up.

Last Only defaults ON even with an old common CFG. Add set mm_server_last_only "0" to the installed common CFG for an OFF launch default. Admins can toggle the rule in VIP Menu.

## Last Only in S&D

The rule is ON by default. A final elimination is allowed when the shooter's team is at match point. With the single practice bot, earlier rounds must advance through objectives or time unless an admin turns Last Only off in VIP Menu. Regular FFA kills still advance players toward last.

A menu toggle lasts for the current server game state. Edit mm_server_last_only in the common CFG and restart to set the startup default. Existing admin and VIP GUID lists are preserved by the installer.
