# Modellos Mod

**Trickshot practice for Black Ops II multiplayer on Plutonium T6.** Set up a private FFA or Search & Destroy match, get your targets into position, and keep your favorite tricks on the D-pad.

![Modellos Mod main menu](images/main-menu.jpg)

## NACs on the D-pad

Open **Trickshotting > Binds**, choose a direction, then pick a weapon and action. The preview shows your current assignment; the selected action's description appears below the list. Match **(FASTMAG)** or **(NOFASTMAG)** to your class where the option specifies it. Reload actions need spare ammunition and room in the magazine.

![D-pad bind menu](images/binds-menu.jpg)
![Ballista bind options](images/bind-actions.jpg)

**Check bind setup** reports the weapon and Fast Mag status. The Timing page offers adjustments around the 59 FPS target. Use **Restore stock action** in a direction's menu to return that direction to its normal action. Bind choices are saved between sessions.

## FFA targets, without setup menus

On **Carrier, Raid, Vertigo, Studio, and Standoff**, open **Bots > Spawn Bot**. FFA bots fill the built-in positions in order; when those positions are full, the placement logic searches for clear nearby ground. Other maps can use manual placement.

![Bots menu](images/bots-menu.jpg)

To reposition a particular bot, aim at solid ground and choose **Players > [bot] > Move to crosshair**. The custom spot is intended to remain in effect for that bot during the match. Bots keep a visible weapon and turn toward a live opponent. In S&D, the mod attempts to add one opposing bot automatically and choose one of the FFA lineup spots; stock round and team rules control its legal spawn.

## Set up your shot

- **Save position** stores your jump position; saving again replaces it. **Load position** returns you to it.
- **Fast Last** puts the host one kill from the FFA score limit when the match supports it.
- **My Classes** opens your classes, and **Preset Classes** offers five ready-made loadouts.
- **Drop canswap** and optional **Sniper Assist** are under Trickshotting. Assist starts off each match and its selected distance is saved.

## Install

1. Download and extract the repository ZIP.
2. Close BO2 and run `Install.cmd`.
3. Open Plutonium T6 Multiplayer, load **modellos mod** from Mods, and host a private Custom Game.
4. Press Start on controller or Esc on keyboard, then select **Modellos Mod**.

See [QuickStart.md](QuickStart.md) for illustrated instructions, [Readme.txt](Readme.txt) for controls, and [FileList.txt](FileList.txt) for the exact files and IWD contents.

## Validation status

The menu navigation and GSC compilation checks pass. FFA bot positions have had live checks on Studio, Standoff, Vertigo and parts of Raid; Carrier was confirmed by the player. A bot has connected in a live S&D match, and the player reports that the mod works. The newest code changes have passed compilation and menu checks but have not been separately verified in-game. Full clean-install, overflow, all Raid spots, moved-bot respawn, two-life transitions and the calculated match-bonus display remain to be checked.

## Normal Search & Destroy rules

Select **Setup Game > Change Game Mode > Standard > Search & Destroy** in the Custom Games lobby. The standard preset uses a two-minute round and a four-round win limit. Starting the game from the lobby applies the correct S&D HUD and rules; avoid switching game modes with the in-match console, which can retain the previous mode's match settings. For private matches, the mod calculates a match-bonus number for display based on time and rank. This is a display only: unranked private games do not award ranked XP from it.
