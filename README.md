# Modellos Mod

**BO2 trickshot practice for Plutonium T6** · Private FFA and Search & Destroy · v3.8.0

You’ve got the ledge, the class, and the line. Save the jump spot, put a bot where you want it, then put your NAC on the D-pad. Modellos keeps the setup ready for the next attempt.

<!-- HERO SCREENSHOT: Add a clean in-game shot with the Modellos main menu open.
![Modellos Mod main menu in a BO2 private match](docs/images/main-menu.png)
-->

## NACs on the D-pad

Open **Trickshotting → Binds**, pick a D-pad direction, then choose **Ballista**, **DSR-50**, or another listed weapon category. The preview shows which trick is assigned to that direction. Set an assigned direction back to its normal game action with **Restore stock action**.

| Fresh install | Assignment |
| --- | --- |
| D-pad Left | Ballista Reload NAC **(NOFASTMAG)** |
| D-pad Down | Ballista Titty NAC |
| D-pad Up / Right | Stock game actions |

The sniper lists include **Reload NAC** and **Bolt Reload NAC** options, with **FASTMAG** and **NOFASTMAG** versions for timing that depends on the attachment. Use **Check bind setup** while holding your sniper to compare the current weapon and Fastmag setup with the selected bind. **Binds → Timing** lets you tune the reload offset and sprint hold around the mod’s **59 FPS** timing target.

**First reload NAC:** Equip a Ballista without Fast Mags and bring a second weapon. Fire a round so there’s space in the magazine, make sure you have spare ammo, and try D-pad Left with the fresh-install setup. The bind runs the reload-cancel inputs. The jump, spin, aim, and shot are yours.

<!-- BIND SCREENSHOT: Show a selected D-pad slot, the preview, and a visible Fastmag tag.
![D-pad bind preview with Ballista Reload NAC selected](docs/images/nac-binds.png)
-->

## Set the targets for FFA or S&D

| Free-for-All | Search & Destroy |
| --- | --- |
| Spawn multiple setup bots. They fill recorded slots in order, with extra bots placed on clear ground near those slots when there’s room. | Place one opposing setup bot in the first recorded slot. A bot added mid-round may enter play on the next legal spawn. |
| Use **Rotate bot slots** to move the line of targets without rebuilding the setup. | For a quick target, put the human players on the same team and use **Bots → S&D Dummy** to set the target at your crosshair. |

### Build an FFA setup

1. Host a private **Free-for-All** and open **Bots → Ranked Setups → Choose Map Setup**.
2. Pick a named setup. Stand where you want the first bot and choose **Record slot 1**. Repeat for slots 2–4 in the order you want them filled.
3. Move back to your jump spot, choose **Load setup**, then use **Spawn Setup Bots** to add your targets.
4. Use **Save position** at the ledge to return there when you respawn. If you want one target placed by hand, use **Move nearest bot to crosshair**.

**Ranked Setups** includes 40 named setups across 10 maps. The slots start empty, so you can record positions that fit your shot. In ranked practice, the dummies are unarmed, have **30% of normal max health**, and take player damage from sniper hits. The same setup system works in S&D with one target instead of an FFA lineup.

<!-- FFA SCREENSHOT: Show the FFA bot lineup from the jump spot.
![FFA practice with bots spread across recorded target slots](docs/images/ffa-bot-spawns.png)
-->

<!-- OPTIONAL S&D SCREENSHOT: Show the single opposing dummy from the jump spot.
![Search and Destroy practice with one opposing dummy](docs/images/snd-dummy.png)
-->

## Install and play

1. Download the repository as a ZIP, then extract the whole folder.
2. Close BO2 and run **Install.cmd**.
3. In Plutonium BO2 Multiplayer, open **Mods → modellos mod** and host a **Custom Game**.
4. Press **Start** or **Esc**, then choose **Modellos Mod**.

The installer backs up replaced files and preserves saved Modellos binds on upgrade. The menu also includes **Fast Last**, five preset classes, your own class picker, **Drop canswap**, and a sniper camo picker. **Sniper Assist** is optional and starts off.

[Full controls and practice guide](Readme.txt) · [Exact mod and IWD file list](FileList.txt) · [Mod files](mp_modellos_mod)

**Build status:** Both GSC scripts compiled for T6 PC, 166 bind assignments passed automated menu checks, and fresh-install and upgrade checks passed. Live bot placement, S&D round transitions, and final killcam behavior still need verification.
