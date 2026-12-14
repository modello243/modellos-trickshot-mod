# Modellos Mod

Choose your edition.

- [Private 3.8.2 download](downloads/Modellos-Private-3.8.2.zip) for hosted Custom Games.
- [Server RC5 download](downloads/Modellos-Server-RC5.zip) for dedicated FFA and S&D servers with VIP permissions and map voting.
- [Server source download](downloads/Modellos-Server-RC5-Source.zip) and [hosting guide](server-edition/Hosting.md).

Server RC5 includes Reset Shot, setup protection, Clean HUD, refills and VIP bot controls. Its normal killcam is unchanged. See the server guide for the default Last Only rule and S&D match-point behavior.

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

To reposition a particular bot, aim at solid ground and choose **Players > [bot] > Move to crosshair**. The custom spot is intended to remain in effect for that bot during the match. Bots keep a visible weapon and turn toward a live opponent. In S&D, the mod adds one opposing bot and uses the dedicated spots on Carrier, Raid, Standoff, Vertigo, Studio, Turbine and Yemen; stock round and team rules control its legal spawn.

## Set up your shot

- **Save position** stores your jump position; saving again replaces it. **Load position** returns you to it.
- **Fast Last** puts the host one kill from the FFA score limit when the match supports it.
- **My Classes** opens your classes, and **Preset Classes** offers five ready-made loadouts.
- **Drop canswap** and optional **Sniper Assist** are under Trickshotting. Assist starts off each match. Strength is the chance to redirect an eligible miss: Weak 40%, Medium 60%, Strong 75%. Strength and the separate shot-distance limit are saved.

## Install

1. Download and extract the repository ZIP.
2. Close BO2 and run `Install.cmd`.
3. Open Plutonium T6 Multiplayer, load **modellos mod** from Mods, and host a private Custom Game.
4. Press Start on controller or Esc on keyboard, then select **Modellos Mod**.

See [QuickStart.md](QuickStart.md) for illustrated instructions, [Readme.txt](Readme.txt) for controls, and [FileList.txt](FileList.txt) for the exact files and IWD contents.

## Validation status

Private gameplay was previously tested by the owner. Final offline validation on December 14, 2026 passed both private GSC compilations and all 166 private bind checks. Server RC5 passed four GSC compilations, Lua checks, 167 bind checks, permission scenarios and upgrade tests. Live dedicated multiplayer verification remains outstanding.

## Normal Search & Destroy rules

Select **Setup Game > Change Game Mode > Standard > Search & Destroy** in the Custom Games lobby. The standard preset uses a two-minute round and a four-round win limit. Starting the game from the lobby applies the correct S&D HUD and rules; avoid switching game modes with the in-match console, which can retain the previous mode's match settings. For private matches, the mod calculates a match-bonus number for display based on time and rank. This is a display only: unranked private games do not award ranked XP from it.
