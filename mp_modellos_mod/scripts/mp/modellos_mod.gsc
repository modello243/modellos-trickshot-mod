#include common_scripts\utility;
#include maps\mp\_utility;

// modellos mod. Practice is available to the local private-match host.
main() {}

init()
{
    if(getDvarInt("dedicated"))
        return;
    level.mmFreezeBots = false;
    level.mmKnives = false;
    level.mmAddingBot = false;
    level.mmPlayerSerial = 0;
    level.mmKeepPreset = false;
    setDvar("mm_keep_preset", "0");
    setDvar("mm_sd_status", "");
    setDvar("mm_held_weapon", "");
    setDvar("mm_is_sd", int(getDvar("g_gametype") == "sd"));
    setDvar("mm_player_status", "");
    for(i = 0; i < 18; i++)
    {
        setDvar("mm_player_name_" + i, "");
        setDvar("mm_player_token_" + i, "");
        setDvar("mm_player_bot_" + i, "");
    }
    setDvar("mm_bot_status", "");
    setDvar("mm_spot_status", "");
    setDvar("mm_camo_status", "");
    setDvar("mm_practice_status", "");
    setDvar("mm_weapon_status", "");
    setDvar("mm_last_status", "");
    level.mmInputs = strTok("Menu Left Down Up Right", " ");
    foreach(slot in level.mmInputs)
        setDvar("mm_req_" + slot, "");
    level thread watchConnections();
    if(getDvar("g_gametype") == "sd" || getDvar("g_gametype") == "dm")
        level thread updatePrivateMatchBonus();
}

// Private-match display only: the stock unranked game does not award rank XP.
updatePrivateMatchBonus()
{
    level endon("game_ended");
    if(!isDefined(game["mmBonusSeconds"])) game["mmBonusSeconds"] = 0;
    for(;;)
    {
        if(!isDefined(level.players))
        {
            wait 1;
            continue;
        }
        foreach(player in level.players)
        {
            if(!isDefined(player) || isTsBot(player)) continue;
            rank = 0;
            if(isDefined(player.pers["rank"])) rank = player.pers["rank"];
            player.matchbonus = min(3050, int(game["mmBonusSeconds"] * ((rank + 7) / 12.0)));
        }
        wait 1;
        game["mmBonusSeconds"]++;
    }
}

watchConnections()
{
    for(;;)
    {
        level waittill("connected", player);
        level.mmPlayerSerial++;
        player.mmPlayerSerial = level.mmPlayerSerial;
        player thread watchSpawns();
        player thread clearSetupOnDisconnect();
    }
}

watchSpawns()
{
    self endon("disconnect");
    for(;;)
    {
        self waittill("spawned_player");
        round = 0;
        if(isDefined(game["roundsplayed"])) round = game["roundsplayed"];
        if(getDvar("g_gametype") == "sd" && !isTsBot(self)
            && (!isDefined(self.mmSdLivesRound) || self.mmSdLivesRound != round))
        {
            self.mmSdLivesRound = round;
            // Default T6 spends a life when spawning; other modes may spend it on death.
            if(isDefined(level.takeLivesOnDeath) && level.takeLivesOnDeath)
                self.pers["lives"] = 2;
            else
                self.pers["lives"] = 1;
            self setClientNumLives(2);
        }
        if(self isHost())
        {
            if(!isDefined(self.mmListening))
            {
                self.mmListening = true;
                scripts\mp\modellos_ranked::init();
                self readSavedPosition();
                self setClientDvar("com_maxfps", "59");
                self thread hostRequests();
                self thread publishPlayers();
                self thread publishHeldWeapon();
                self thread watchClassChoices();
                if(getDvar("g_gametype") == "sd")
                {
                    self thread restoreSdRoundSetup();
                    self thread autoSdBot();
                }
            }
            else self thread loadOnSpawn();
        }
        if(isTsBot(self))
        {
            self.mmLoadout = undefined;
            self.mmManuallyFrozen = false;
            self thread reapplyBotPosition();
            if(getDvar("g_gametype") == "sd") self thread registerSdSetupBot();
            if(level.mmKnives)
                self thread knivesOnSpawn();
        }
    }
}

watchClassChoices()
{
    self endon("disconnect");
    level endon("game_ended");
    for(;;)
    {
        self waittill("changed_class");
        wait 0.05;
        if(!self isHost()) continue;
        selected = self.pers["class"];
        if(!isDefined(selected) || selected == "") continue;
        self.mmPreset = undefined;
        if(!isAlive(self) || self.sessionstate != "playing") continue;
        team = self.pers["team"];
        if(!isDefined(team) || team == "spectator") continue;
        if(isDefined(level.gameEnded) && level.gameEnded) continue;
        if(!isSubStr(selected, "CLASS_CUSTOM")
            && (!isDefined(level.classtoclassnum) || !isDefined(level.classtoclassnum[selected]))) continue;
        self.class = selected;
        self.pers["changed_class"] = 1;
        self maps\mp\gametypes\_class::giveloadout(team, selected);
        if(isDefined(self.spawnweapon) && self hasWeapon(self.spawnweapon))
            self switchToWeapon(self.spawnweapon);
        self iPrintLn("Class equipped");
    }
}

hostRequests()
{
    self endon("disconnect");
    for(;;)
    {
        foreach(slot in level.mmInputs)
        {
            key = "mm_req_" + slot;
            action = getDvar(key);
            if(action != "")
            {
                setDvar(key, "");
                if(self isHost() && (isAlive(self) || action == "onekill"))
                    self performAction(action);
            }
        }
        wait 0.05;
    }
}

performAction(action)
{
    fields = strTok(action, "_");
    if(fields.size >= 2 && fields[0] == "ranked")
    {
        if(level.mmAddingBot && (fields[1] == "spawn" || fields[1] == "quick" ||
            fields[1] == "target" || fields[1] == "targetadd" || fields[1] == "load" || fields[1] == "mode"))
        {
            setDvar("mm_ranked_status", "Wait for the current bot to join");
            return;
        }
        if(fields.size == 4 && fields[1] == "record")
            self scripts\mp\modellos_ranked::recordSetupSlot(int(fields[2]), int(fields[3]));
        else if(fields.size == 3 && fields[1] == "load")
            self scripts\mp\modellos_ranked::selectMapSetup(int(fields[2]));
        else if(fields.size == 3 && fields[1] == "spawn")
            self thread scripts\mp\modellos_ranked::spawnSetupBots(int(fields[2]));
        else if(fields.size == 3 && fields[1] == "quick")
            self thread scripts\mp\modellos_ranked::quickSpawnBots(int(fields[2]));
        else if(fields.size == 3 && fields[1] == "mark")
            self scripts\mp\modellos_ranked::markPhotoSpot(int(fields[2]));
        else if(fields.size == 3 && fields[1] == "mode")
            self scripts\mp\modellos_ranked::setRedirectMode(int(fields[2]));
        else if(fields.size == 3 && fields[1] == "strength")
        {
            strength = int(fields[2]);
            if(strength >= 1 && strength <= 3)
                setDvar("mm_ranked_strength", strength);
        }
        else if(fields.size == 3 && fields[1] == "radius")
        {
            radius = int(fields[2]);
            if(radius == 100 || radius == 250 || radius == 500)
                setDvar("mm_ranked_radius", radius);
        }
        else if(fields.size == 2)
        {
            switch(fields[1])
            {
                case "rotate": self scripts\mp\modellos_ranked::cycleBotSlots(); break;
                case "crosshair": self scripts\mp\modellos_ranked::moveNearestBotToCrosshair(); break;
                case "target": self scripts\mp\modellos_ranked::setQuickTarget(false); break;
                case "targetadd": self scripts\mp\modellos_ranked::setQuickTarget(true); break;
                case "coords": self scripts\mp\modellos_ranked::printMyCoords(); break;
                case "reset": setDvar("mm_ranked_strength", 2); setDvar("mm_ranked_radius", 250); break;
                case "clear": self scripts\mp\modellos_ranked::clearSetupBots(); break;
                case "last": self scripts\mp\modellos_ranked::toggleLastKillOnly(); break;
                case "hitbox": self scripts\mp\modellos_ranked::cycleTargetHitbox(); break;
            }
        }
        return;
    }
    if(action == "bot")
    {
        self thread addPracticeBot();
        return;
    }
    if(scripts\mp\modellos_ranked::rulesActive() &&
        (action == "botsHere" || action == "knives" || action == "freeze" ||
         action == "unfreeze" || action == "sdsetup" || action == "sdclear" || action == "bot"))
    {
        self botMessage("This bot is held at its map spot");
        return;
    }
    if(fields.size == 3 && fields[0] == "player")
    {
        self playerAction(fields[1], int(fields[2]));
        return;
    }
    if(fields.size > 1 && fields[0] == "preset")
    {
        preset = getSubStr(action, 7);
        if(self equipPreset(preset)) self.mmPreset = preset;
        return;
    }
    if(fields.size == 2 && fields[0] == "camo")
    {
        self changeSniperCamo(fields[1]);
        return;
    }
    switch(action)
    {
        case "save":
            self.mmPositionChanged = getTime();
            self savePosition();
            return;
        case "load":
            self.mmPositionChanged = getTime();
            self loadPosition();
            if(isDefined(self.mmSavedOrigin))
            {
                setDvar("mm_practice_status", "Position loaded");
                self iPrintLn("Position loaded");
            }
            else setDvar("mm_practice_status", "Save a position first");
            return;
        case "onekill": self fastLast(); return;
        case "botsHere": self botsToCrosshair(); return;
        case "kickbots":
            self notify("mm_cancel_add");
            level.mmAddingBot = false;
            scripts\mp\modellos_ranked::cancelPendingJoins();
            if(isDefined(level.mmPendingSetup) || isDefined(level.mmSetup))
                self clearPracticeSetup();
            self kickAllBots();
            self botMessage("Bots removed");
            if(getDvar("mm_ranked_available") == "1") setDvar("mm_ranked_status", "Bots removed");
            return;
        case "knives": self toggleBotKnives(); return;
        case "canswap": self dropCanswap(); return;
        case "keeppreset":
            level.mmKeepPreset = !level.mmKeepPreset;
            setDvar("mm_keep_preset", int(level.mmKeepPreset));
            if(level.mmKeepPreset && !isDefined(self.mmPreset))
                setDvar("mm_weapon_status", "Choose a preset to keep it on respawn");
            else if(level.mmKeepPreset)
                setDvar("mm_weapon_status", "Preset stays equipped on respawn");
            else
                setDvar("mm_weapon_status", "Stock class returns on respawn");
            return;
        case "sdsetup": self beginSdSetup(); return;
        case "sdclear": self clearPracticeSetup(); return;
        case "equip_ballista_mp": self changeHeldWeapon("ballista_mp", "Ballista"); return;
        case "equip_dsr50_mp": self changeHeldWeapon("dsr50_mp", "DSR-50"); return;
        case "equip_as50_mp": self changeHeldWeapon("as50_mp", "XPR-50"); return;
        case "equip_svu_mp": self changeHeldWeapon("svu_mp", "SVU-AS"); return;
        case "equip_tar21_mp": self changeHeldWeapon("tar21_mp", "MTAR"); return;
        case "equip_type95_mp": self changeHeldWeapon("type95_mp", "Type 25"); return;
        case "equip_sig556_mp": self changeHeldWeapon("sig556_mp", "SWAT-556"); return;
        case "equip_sa58_mp": self changeHeldWeapon("sa58_mp", "FAL"); return;
        case "equip_hk416_mp": self changeHeldWeapon("hk416_mp", "M27"); return;
        case "equip_scar_mp": self changeHeldWeapon("scar_mp", "SCAR-H"); return;
        case "equip_saritch_mp": self changeHeldWeapon("saritch_mp", "SMR"); return;
        case "equip_xm8_mp": self changeHeldWeapon("xm8_mp", "M8A1"); return;
        case "equip_an94_mp": self changeHeldWeapon("an94_mp", "AN-94"); return;
        case "equip_mp7_mp": self changeHeldWeapon("mp7_mp", "MP7"); return;
        case "equip_pdw57_mp": self changeHeldWeapon("pdw57_mp", "PDW57"); return;
        case "equip_vector_mp": self changeHeldWeapon("vector_mp", "Vector"); return;
        case "equip_insas_mp": self changeHeldWeapon("insas_mp", "MSMC"); return;
        case "equip_qcw05_mp": self changeHeldWeapon("qcw05_mp", "Chicom CQB"); return;
        case "equip_evoskorpion_mp": self changeHeldWeapon("evoskorpion_mp", "Skorpion EVO"); return;
        case "equip_peacekeeper_mp": self changeHeldWeapon("peacekeeper_mp", "Peacekeeper"); return;
        case "equip_870mcs_mp": self changeHeldWeapon("870mcs_mp", "Remington 870"); return;
        case "equip_saiga12_mp": self changeHeldWeapon("saiga12_mp", "S12"); return;
        case "equip_ksg_mp": self changeHeldWeapon("ksg_mp", "KSG"); return;
        case "equip_srm1216_mp": self changeHeldWeapon("srm1216_mp", "M1216"); return;
        case "equip_mk48_mp": self changeHeldWeapon("mk48_mp", "MK48"); return;
        case "equip_qbb95_mp": self changeHeldWeapon("qbb95_mp", "QBB LSW"); return;
        case "equip_lsat_mp": self changeHeldWeapon("lsat_mp", "LSAT"); return;
        case "equip_hamr_mp": self changeHeldWeapon("hamr_mp", "HAMR"); return;
        case "equip_fiveseven_mp": self changeHeldWeapon("fiveseven_mp", "Five-seven"); return;
        case "equip_fnp45_mp": self changeHeldWeapon("fnp45_mp", "TAC-45"); return;
        case "equip_beretta93r_mp": self changeHeldWeapon("beretta93r_mp", "B23R"); return;
        case "equip_judge_mp": self changeHeldWeapon("judge_mp", "Executioner"); return;
        case "equip_kard_mp": self changeHeldWeapon("kard_mp", "KAP40"); return;
        case "freeze":
        case "unfreeze":
            level.mmFreezeBots = (action == "freeze");
            for(i = 0; i < level.players.size; i++)
            {
                p = level.players[i];
                if(isDefined(p) && isTsBot(p) && isAlive(p))
                    p updateBotFreeze();
            }
            if(level.mmFreezeBots)
                self botMessage("Practice bots frozen.");
            else
                self botMessage("Practice bots moving.");
            return;
        case "nac": self thread practiceSwap(); return;
    }
}

publishPlayers()
{
    self endon("disconnect");
    for(;;)
    {
        count = 0;
        foreach(player in level.players)
        {
            if(!isDefined(player) || player == self || !isDefined(player.mmPlayerSerial)) continue;
            if(count >= 18) break;
            setDvar("mm_player_name_" + count, player.name);
            setDvar("mm_player_token_" + count, player.mmPlayerSerial);
            if(isTsBot(player)) setDvar("mm_player_bot_" + count, "1");
            else setDvar("mm_player_bot_" + count, "0");
            count++;
        }
        for(i = count; i < 18; i++)
        {
            if(getDvar("mm_player_name_" + i) == "") continue;
            setDvar("mm_player_name_" + i, "");
            setDvar("mm_player_token_" + i, "");
            setDvar("mm_player_bot_" + i, "");
        }
        wait 1;
    }
}

playerAction(action, serial)
{
    target = undefined;
    foreach(player in level.players)
        if(isDefined(player) && player != self && isDefined(player.mmPlayerSerial) && player.mmPlayerSerial == serial)
            target = player;
    if(!isDefined(target))
    {
        if(action == "mapspot") setDvar("mm_spot_status", "Bot left. Reopen Map Spots.");
        setDvar("mm_player_status", "Player left. Return to Players to refresh.");
        return;
    }
    if(isTsBot(target) && target scripts\mp\modellos_ranked::ownsBot()
        && (action == "crosshair" || action == "pin"))
    {
        origin = self groundAtCrosshair();
        if(!isDefined(origin) || (!isAlive(target) || target.sessionstate != "playing"))
        {
            setDvar("mm_player_status", "Aim at solid ground and select a live bot");
            self iPrintLn("Aim at solid ground and select a live bot");
            return;
        }
        safe = self scripts\mp\modellos_ranked::floorAt(origin);
        if(!isDefined(safe) || self scripts\mp\modellos_ranked::blockedByPlayer(safe, target, undefined))
        {
            setDvar("mm_player_status", "That spot is blocked");
            self iPrintLn("Spot blocked");
            return;
        }
        target.mbtsCustomOrigin = safe;
        target.mbtsCustomAngles = target getPlayerAngles();
        target.pers["mbtsPinMap"] = getDvar("mapname");
        target.pers["mbtsPinOrigin"] = safe;
        target.pers["mbtsPinAngles"] = target.mbtsCustomAngles;
        if(getDvar("g_gametype") == "sd")
        {
            game["mmSdManualMap"] = getDvar("mapname");
            game["mmSdManualOrigin"] = safe;
        }
        target scripts\mp\modellos_ranked::applySetupOrigin(safe, target.mbtsCustomAngles, self);
        setDvar("mm_player_status", "Bot moved and saved for this match");
        self iPrintLn("Bot moved");
        return;
    }
    if(isTsBot(target) && target scripts\mp\modellos_ranked::ownsBot() && action == "unpin")
    {
        target scripts\mp\modellos_ranked::clearCustomPin();
        self scripts\mp\modellos_ranked::refreshBots();
        setDvar("mm_player_status", "Bot returned to automatic placement");
        return;
    }
    if(isTsBot(target) && target scripts\mp\modellos_ranked::ownsBot()
        && (action == "freeze" || action == "unfreeze"))
    {
        if(!isAlive(target) || target.sessionstate != "playing")
        {
            setDvar("mm_player_status", "Player must be alive.");
            return;
        }
        frozen = (action == "freeze");
        target.mbtsManualFree = !frozen;
        target freezeControls(frozen);
        target.mbtsFrozen = true;
        if(frozen) setDvar("mm_player_status", "Bot frozen");
        else setDvar("mm_player_status", "Bot unfrozen");
        return;
    }
    if(action == "mapspot")
    {
        self pinBotAtMapSpot(target);
        return;
    }
    if(action == "remove")
    {
        if(!isTsBot(target))
        {
            setDvar("mm_player_status", "Only bots can be removed");
            return;
        }
        kick(target getEntityNumber());
        setDvar("mm_player_status", "Bot removed");
        return;
    }
    if(action == "kick")
    {
        if(isTsBot(target))
        {
            setDvar("mm_player_status", "Use Remove bot for bots");
            return;
        }
        kick(target getEntityNumber());
        setDvar("mm_player_status", "Player kicked");
        return;
    }
    if(action == "pin" || action == "unpin")
    {
        if(!isTsBot(target))
        {
            setDvar("mm_player_status", "Only bots can be pinned");
            return;
        }
        if(action == "pin")
        {
            origin = self groundAtCrosshair();
            if(!isDefined(origin))
            {
                setDvar("mm_player_status", "Aim at solid ground");
                return;
            }
            target pinIndividually(origin);
            setDvar("mm_player_status", "Bot pinned. It returns on respawn.");
        }
        else
        {
            target clearBotPin();
            setDvar("mm_player_status", "Bot pin cleared");
        }
        return;
    }
    if(!isAlive(target) || target.sessionstate != "playing")
    {
        setDvar("mm_player_status", "Player must be alive.");
        return;
    }
    switch(action)
    {
        case "faceme":
            if(!isTsBot(target) || !isDefined(target botPracticeOrigin()))
            {
                setDvar("mm_player_status", "Pin a bot before using Face Me");
                return;
            }
            direction = self.origin - target.origin;
            if(abs(direction[0]) + abs(direction[1]) < 1)
            {
                setDvar("mm_player_status", "Step away from the bot first");
                return;
            }
            angles = vectorToAngles(direction);
            target.mmPinAngles = (0, angles[1], 0);
            target setPlayerAngles(target.mmPinAngles);
            setDvar("mm_player_status", "Bot turned to face you");
            return;
        case "freeze":
            if(isTsBot(target))
            {
                target.mmManuallyFrozen = true;
                target updateBotFreeze();
            }
            else target freezeControls(true);
            setDvar("mm_player_status", "Player frozen");
            return;
        case "unfreeze":
            if(isTsBot(target))
            {
                target.mmManuallyFrozen = false;
                target updateBotFreeze();
                if(isDefined(target botPracticeOrigin()) || level.mmFreezeBots)
                {
                    setDvar("mm_player_status", "Clear the pin or unfreeze all bots first");
                    return;
                }
            }
            else target freezeControls(false);
            setDvar("mm_player_status", "Player unfrozen");
            return;
        case "knives":
        case "restore":
            if(!isTsBot(target))
            {
                setDvar("mm_player_status", "This action is for bots");
                return;
            }
            if(action == "knives")
            {
                target setBotKnives(true);
                setDvar("mm_player_status", "Bot set to knives only");
            }
            else
            {
                if(!isDefined(target.mmLoadout))
                {
                    setDvar("mm_player_status", "No saved bot loadout");
                    return;
                }
                target setBotKnives(false);
                setDvar("mm_player_status", "Bot loadout restored");
            }
            return;
        case "crosshair":
            origin = self groundAtCrosshair();
            if(!isDefined(origin))
            {
                setDvar("mm_player_status", "Aim at solid ground");
                return;
            }
            target movePracticeEntity(origin);
            setDvar("mm_player_status", "Player moved to crosshair");
            return;
    }
}

botMessage(message)
{
    setDvar("mm_bot_status", message);
    self iPrintLn(message);
}

isTsBot(player)
{
    return isDefined(player.pers["isBot"]) && player.pers["isBot"];
}

equipPreset(preset)
{
    switch(preset)
    {
        case "hybrid_nac": return self trickshotClass("ballista_mp+steadyaim", "xm8_mp+dualoptic", "Hybrid NAC", "hatchet_mp", "proximity_grenade_mp", 1, 1, true);
        case "r870_nac": return self trickshotClass("dsr50_mp+steadyaim", "870mcs_mp", "R870 NAC", "frag_grenade_mp", "proximity_grenade_mp", 0, 2, true);
        case "fiveseven_instaswap": return self trickshotClass("ballista_mp+steadyaim", "fiveseven_mp+extclip", "Five-Seven Instaswap", "frag_grenade_mp", "proximity_grenade_mp", 0, 2, false);
        case "select_fire_smg": return self trickshotClass("dsr50_mp+steadyaim", "mp7_mp+sf", "Select-Fire SMG", "frag_grenade_mp", "concussion_grenade_mp", 0, 2, true);
        case "tomahawk_ballistic": return self trickshotClass("dsr50_mp+steadyaim", "knife_ballistic_mp", "Tomahawk / Ballistic Knife", "hatchet_mp", "proximity_grenade_mp", 2, 1, false);
    }
    return false;
}

trickshotClass(primary, secondary, name, lethal, tactical, lethalCount, tacticalCount, overkill)
{
    self takeAllWeapons();
    self clearPerks();
    if(overkill) self setPerk("specialty_additionalprimaryweapon");
    self giveWeapon("knife_mp");
    self giveWeapon(primary);
    self giveWeapon(secondary);
    self giveWeapon(lethal);
    self setWeaponAmmoClip(lethal, lethalCount);
    self.grenadeTypePrimary = lethal;
    self.grenadeTypePrimaryCount = lethalCount;
    self switchToOffhand(lethal);
    if(lethalCount > 1) self dualgrenadesactive();
    self setOffhandSecondaryClass(tactical);
    self giveWeapon(tactical);
    self setWeaponAmmoClip(tactical, tacticalCount);
    self.grenadeTypeSecondary = tactical;
    self.grenadeTypeSecondaryCount = tacticalCount;
    self setPerk("specialty_fastweaponswitch");
    self setPerk("specialty_pin_back");
    self setPerk("specialty_fasttoss");
    self setPerk("specialty_fastequipmentuse");
    self setPerk("specialty_movefaster");
    self setPerk("specialty_fallheight");
    self setPerk("specialty_fastladderclimb");
    self setPerk("specialty_fastmantle");
    self setPerk("specialty_fastmeleerecovery");
    self setPerk("specialty_sprintrecovery");
    if(!self hasWeapon(primary) || !self hasWeapon(secondary))
    {
        setDvar("mm_weapon_status", "A preset weapon could not be equipped");
        if(self hasWeapon(primary)) self switchToWeapon(primary);
        else if(self hasWeapon(secondary)) self switchToWeapon(secondary);
        return false;
    }
    self switchToWeapon(primary);
    setDvar("mm_weapon_status", "Selected " + name);
    return true;
}

// A bot may connect before its team and class are ready. Register it after
// its legal S&D spawn so the existing lineup and health rules are reapplied.
registerSdSetupBot()
{
    self endon("disconnect");
    self endon("death");
    level endon("game_ended");
    wait 0.2;
    if(!isAlive(self) || !isDefined(level.mbtsReady)) return;
    self scripts\mp\modellos_ranked::registerBot();
    scripts\mp\modellos_ranked::queuePlacementRefresh();
}

// Start once per match after the host joins a playable team.
autoSdBot()
{
    self endon("disconnect");
    level endon("game_ended");
    while(!isAlive(self) || !isDefined(self.pers["team"]) || (self.pers["team"] != "axis" && self.pers["team"] != "allies"))
        wait 0.25;
    wait 0.5;
    if(getDvar("g_gametype") != "sd") return;
    restored = false;
    if(isDefined(game["mmSdManualMap"]) && game["mmSdManualMap"] == getDvar("mapname")
        && isDefined(game["mmSdManualOrigin"]))
    {
        manualSpots = [];
        manualSpots[0] = game["mmSdManualOrigin"];
        restored = self scripts\mp\modellos_ranked::useSpotList(manualSpots);
    }
    if(!restored && (getDvar("mapname") == "mp_raid" || getDvar("mapname") == "mp_carrier"
        || getDvar("mapname") == "mp_village" || getDvar("mapname") == "mp_standoff"
        || getDvar("mapname") == "mp_vertigo" || getDvar("mapname") == "mp_studio"
        || getDvar("mapname") == "mp_turbine" || getDvar("mapname") == "mp_socotra"))
    {
        // S&D spots captured from the host at the requested positions.
        sdSpots = [];
        if(getDvar("mapname") == "mp_raid") sdSpots[0] = (1661.9, 3918.63, 85.125);
        else if(getDvar("mapname") == "mp_carrier") sdSpots[0] = (-6377.36, -1047.52, -83.875);
        else if(getDvar("mapname") == "mp_vertigo") sdSpots[0] = (1348.26, -616.685, 104.125);
        else if(getDvar("mapname") == "mp_studio") sdSpots[0] = (-18.2072, 1238.51, 96.125);
        else if(getDvar("mapname") == "mp_turbine") sdSpots[0] = (1540.96, 2278.81, 30.125);
        else if(getDvar("mapname") == "mp_socotra") sdSpots[0] = (1724.17, 183.611, 121.741);
        else sdSpots[0] = (-620.843, 600.085, 76.125);
        restored = self scripts\mp\modellos_ranked::useSpotList(sdSpots);
    }
    if(!restored && !self scripts\mp\modellos_ranked::loadMarkedSpots())
        self scripts\mp\modellos_ranked::loadStockLineup();
    foreach(player in level.players)
        if(isDefined(player) && isTsBot(player)) return;
    self thread addPracticeBot(undefined);
}

addPracticeBot(setup)
{
    self endon("disconnect");
    self endon("mm_cancel_add");
    level endon("game_ended");
    if(level.mmAddingBot || (isDefined(level.mbtsAdding) && level.mbtsAdding)) return;
    if(getDvar("g_gametype") == "sd")
    {
        foreach(player in level.players)
        {
            if(!isDefined(player) || !isTsBot(player)) continue;
            self botMessage("S&D already has a bot");
            return;
        }
    }
    // Activate the shared damage filter before an S&D bot joins.
    if(getDvar("g_gametype") == "sd" && !self scripts\mp\modellos_ranked::activateBotRules())
    {
        self botMessage("Bot protection unavailable");
        return;
    }
    maxClients = getDvarInt("sv_maxclients");
    if(maxClients > 0 && level.players.size >= maxClients)
    {
        setDvar("mm_bot_status", "Lobby full");
        if(isDefined(setup) && isDefined(level.mmPendingSetup) && level.mmPendingSetup == setup)
        {
            level.mmPendingSetup = undefined;
            setDvar("mm_sd_status", "Lobby full");
        }
        self iPrintLn("Lobby full");
        return;
    }

    level.mmAddingBot = true;
    // Existing bots may also respawn while the new one is joining.
    foreach(player in level.players)
        if(isDefined(player)) player.mmExistingBot = true;
    team = "autoassign";
    if(isDefined(level.teamBased) && level.teamBased && isDefined(self.pers["team"]))
    {
        if(self.pers["team"] == "axis") team = "allies";
        else if(self.pers["team"] == "allies") team = "axis";
    }
    setDvar("mm_bot_status", "Spawning bot...");
    self thread maps\mp\bots\_bot::spawn_bot(team);
    joined = false;
    for(attempt = 0; attempt < 100; attempt++)
    {
        wait 0.15;
        foreach(player in level.players)
        {
            if(!isDefined(player) || isDefined(player.mmExistingBot) || !isTsBot(player)) continue;
            joined = true;
            if(isDefined(setup) && isDefined(level.mmPendingSetup) && level.mmPendingSetup == setup
                && self isPracticeOpponent(player))
                self activatePracticeSetup(setup, player);
            if(isAlive(player) && player.sessionstate == "playing")
            {
                level.mmAddingBot = false;
                if(isDefined(setup) && isDefined(level.mmPendingSetup) && level.mmPendingSetup == setup)
                {
                    level.mmPendingSetup = undefined;
                    setDvar("mm_sd_status", "Use an opposing bot and run setup again");
                }
                if(getDvar("g_gametype") == "dm")
                {
                    player scripts\mp\modellos_ranked::registerBot();
                    scripts\mp\modellos_ranked::queuePlacementRefresh();
                }
                setDvar("mm_bot_status", "Bot ready");
                self iPrintLn("Bot ready");
                return;
            }
        }
    }
    level.mmAddingBot = false;
    message = "Bot did not join";
    if(joined) message = "Bot joined, waiting for spawn";
    if(isDefined(setup) && isDefined(level.mmPendingSetup) && level.mmPendingSetup == setup)
    {
        level.mmPendingSetup = undefined;
        setDvar("mm_sd_status", "No opposing bot spawned yet. Try the next round.");
    }
    setDvar("mm_bot_status", message);
    self iPrintLn(message);
}

botsToCrosshair()
{
    origin = self groundAtCrosshair();
    if(!isDefined(origin))
    {
        self botMessage("Aim at solid ground");
        return;
    }
    moved = 0;
    foreach(bot in level.players)
    {
        if(!isDefined(bot) || !isTsBot(bot) || !isAlive(bot) || bot.sessionstate != "playing") continue;
        bot movePracticeEntity(origin);
        moved++;
    }
    if(moved) self botMessage("Bots moved: " + moved);
    else self botMessage("No live bots to move");
}

readSavedPosition()
{
    prefix = "mm_ps_" + getDvar("mapname") + "_";
    // Slot 1 is the single save. Import the first occupied legacy slot if needed.
    for(i = 0; i < 5; i++)
    {
        data = getDvar(prefix + i);
        if(data == "") continue;
        parts = strTok(data, ",");
        if(parts.size != 5) continue;
        self.mmSavedOrigin = (int(parts[0]), int(parts[1]), int(parts[2]));
        self.mmSavedAngles = (int(parts[3]), int(parts[4]), 0);
        if(i > 0) setDvar(prefix + "0", data);
        return;
    }
}

savePosition()
{
    replacing = isDefined(self.mmSavedOrigin);
    origin = self.origin;
    angles = self getPlayerAngles();
    self.mmSavedOrigin = origin;
    self.mmSavedAngles = angles;
    data = "" + int(origin[0]) + "," + int(origin[1]) + "," + int(origin[2]) + "," + int(angles[0]) + "," + int(angles[1]);
    setDvar("mm_ps_" + getDvar("mapname") + "_0", data);
    message = "Position saved";
    if(replacing) message = "Saved position replaced";
    setDvar("mm_practice_status", message);
    self iPrintLn(message);
}

loadPosition()
{
    if(!isDefined(self.mmSavedOrigin))
    {
        self iPrintLn("Save a position first.");
        return;
    }
    self setOrigin(self.mmSavedOrigin);
    self setPlayerAngles(self.mmSavedAngles);
    self setVelocity((0, 0, 0));
}

loadOnSpawn()
{
    self endon("disconnect");
    self endon("death");
    self endon("spawned_player");
    wait 0.3;
    if(!isAlive(self) || (isDefined(level.gameEnded) && level.gameEnded)) return;
    if(level.mmKeepPreset && isDefined(self.mmPreset))
        self equipPreset(self.mmPreset);
    self restorePracticePosition();
}

changeSniperCamo(choice)
{
    gun = self getCurrentWeapon();
    if(!isDefined(gun) || gun == "none")
    {
        setDvar("mm_camo_status", "Hold a sniper rifle first");
        return;
    }
    parts = strTok(gun, "+");
    weapon = parts[0];
    if(weapon != "ballista_mp" && weapon != "dsr50_mp" && weapon != "as50_mp" && weapon != "svu_mp")
    {
        setDvar("mm_camo_status", "Hold a Ballista, DSR-50, XPR-50 or SVU-AS");
        return;
    }
    keys = strTok("default gold diamond cyborg w115 afterlife", " ");
    names = strTok("Default|Gold|Diamond|Cyborg|Weaponized 115|Afterlife", "|");
    ids = strTok("0 15 16 31 43 44", " ");
    if(!isDefined(self.mmCamoChoice)) self.mmCamoChoice = [];
    index = 0;
    if(choice == "next")
    {
        if(isDefined(self.mmCamoChoice[gun]))
            index = self.mmCamoChoice[gun];
        index = (index + 1) % keys.size;
    }
    else
    {
        for(index = 0; index < keys.size && keys[index] != choice; index++) {}
        if(index >= keys.size) return;
    }
    clip = self getWeaponAmmoClip(gun);
    reserve = self getWeaponAmmoStock(gun);
    options = self calcWeaponOptions(int(ids[index]), 0, 0, 0, 0);
    self takeWeapon(gun);
    // The original weapon string includes all equipped attachments.
    self giveWeapon(gun, 0, options);
    applied = self hasWeapon(gun);
    if(!applied) self giveWeapon(gun);
    if(!self hasWeapon(gun))
    {
        setDvar("mm_camo_status", "Could not restore this weapon");
        return;
    }
    self setWeaponAmmoClip(gun, clip);
    self setWeaponAmmoStock(gun, reserve);
    self switchToWeapon(gun);
    if(!applied)
    {
        self.mmCamoChoice[gun] = 0;
        setDvar("mm_camo_status", "Camo unavailable. Equipped default instead.");
        return;
    }
    self.mmCamoChoice[gun] = index;
    setDvar("mm_camo_status", "Selected " + names[index]);
}

changeHeldWeapon(gun, label)
{
    original = self getCurrentWeapon();
    guns = self getWeaponsListPrimaries();
    foreach(held in guns)
    {
        if(held != original) continue;
        if(!self hasWeapon(gun))
        {
            self giveWeapon(gun);
            if(!self hasWeapon(gun)) { setDvar("mm_weapon_status", "Weapon unavailable"); return; }
            self takeWeapon(original);
        }
        self switchToWeapon(gun);
        setDvar("mm_weapon_status", "Selected " + label);
        return;
    }
    setDvar("mm_weapon_status", "Hold a primary or secondary first");
}

dropCanswap()
{
    if(isDefined(self.mmNextDrop) && getTime() < self.mmNextDrop) return;
    guns = self getWeaponsListPrimaries();
    candidates = strTok("sig556_mp tar21_mp hk416_mp", " ");
    gun = undefined;
    foreach(candidate in candidates)
    {
        owned = self hasWeapon(candidate);
        foreach(held in guns)
            if(held == candidate || isSubStr(held, candidate + "+")) owned = true;
        if(!owned) { gun = candidate; break; }
    }
    if(!isDefined(gun)) { self practiceMessage("All canswap weapons already equipped"); return; }
    self.mmNextDrop = getTime() + 1000;
    original = self getCurrentWeapon();
    self giveWeapon(gun);
    if(!self hasWeapon(gun)) { self practiceMessage("Canswap unavailable"); return; }
    self dropItem(gun);
    if(self hasWeapon(gun)) self takeWeapon(gun);
    if(isDefined(original) && self hasWeapon(original)) self switchToWeapon(original);
    self practiceMessage("Canswap drop requested");
}

practiceMessage(message)
{
    setDvar("mm_weapon_status", message);
    self iPrintLn(message);
}

practiceSwap()
{
    self endon("disconnect");
    self endon("death");
    if(isDefined(self.mmSwapUntil) && getTime() < self.mmSwapUntil)
        return;
    original = self getCurrentWeapon();
    if(!isDefined(original) || original == "none")
        return;
    guns = self getWeaponsListPrimaries();
    for(i = 0; i < guns.size; i++)
    {
        if(guns[i] != original && original != "none")
        {
            self.mmSwapUntil = getTime() + 400;
            self switchToWeapon(guns[i]);
            wait 0.12;
            if(self hasWeapon(original))
                self switchToWeapon(original);
            return;
        }
    }
    self iPrintLn("Equip a second weapon to swap.");
}


tsScale(vector, scale)
{
    return (vector[0] * scale, vector[1] * scale, vector[2] * scale);
}

kickAllBots()
{
    clients = [];
    foreach(player in level.players)
        if(isDefined(player) && isTsBot(player))
            clients[clients.size] = player getEntityNumber();
    foreach(client in clients) kick(client);
}

toggleBotKnives()
{
    level.mmKnives = !level.mmKnives;
    foreach(bot in level.players)
        if(isDefined(bot) && isTsBot(bot) && isAlive(bot))
            bot setBotKnives(level.mmKnives);
    if(level.mmKnives) self botMessage("Knives-only bots ON");
    else self botMessage("Knives-only bots OFF");
}

knivesOnSpawn()
{
    self endon("disconnect");
    self endon("death");
    wait 0.4;
    if(level.mmKnives) self setBotKnives(true);
}

setBotKnives(enabled)
{
    if(enabled)
    {
        if(isDefined(self.mmLoadout)) return;
        self.mmLoadout = [];
        self.mmHeld = self getCurrentWeapon();
        guns = self getWeaponsList();
        foreach(gun in guns)
        {
            info = spawnStruct();
            info.gun = gun;
            info.clip = self getWeaponAmmoClip(gun);
            info.reserve = self getWeaponAmmoStock(gun);
            self.mmLoadout[self.mmLoadout.size] = info;
        }
        self takeAllWeapons();
        self giveWeapon("knife_mp");
        self switchToWeapon("knife_mp");
        return;
    }
    if(!isDefined(self.mmLoadout)) return;
    self takeWeapon("knife_mp");
    foreach(info in self.mmLoadout)
    {
        self giveWeapon(info.gun);
        self setWeaponAmmoClip(info.gun, info.clip);
        self setWeaponAmmoStock(info.gun, info.reserve);
    }
    if(isDefined(self.mmHeld) && self hasWeapon(self.mmHeld))
        self switchToWeapon(self.mmHeld);
    self.mmLoadout = undefined;
}

fastLast()
{
    mode = getDvar("g_gametype");
    if(mode != "dm" && mode != "tdm")
    {
        setDvar("mm_last_status", "Fast Last requires FFA or TDM.");
        return;
    }
    if(!isDefined(level.scoreLimit) || level.scoreLimit <= 0)
    {
        setDvar("mm_last_status", "Set a match score limit to use Fast Last.");
        return;
    }
    if(!isAlive(self) || (isDefined(level.gameEnded) && level.gameEnded))
    {
        setDvar("mm_last_status", "Use Fast Last while playing a round.");
        return;
    }
    target = level.scoreLimit - 1;
    if(mode == "tdm")
    {
        team = self.pers["team"];
        if(!isDefined(team) || !isDefined(game["teamScores"][team]))
        {
            setDvar("mm_last_status", "Join a team to use Fast Last.");
            return;
        }
        if(game["teamScores"][team] < target)
            maps\mp\gametypes\_globallogic_score::_setteamscore(team, target);
    }
    else if(!isDefined(self.pers["pointstowin"]) || self.pers["pointstowin"] < target)
        self maps\mp\gametypes\_globallogic_score::setpointstowin(target);

    setDvar("mm_last_status", "Fast Last ready   " + target + " / " + level.scoreLimit);
    self iPrintLn("Fast Last ready");
}

publishHeldWeapon()
{
    self endon("disconnect");
    level endon("game_ended");
    previous = "";
    for(;;)
    {
        held = "";
        if(isAlive(self)) held = self getCurrentWeapon();
        if(held != previous)
        {
            setDvar("mm_held_weapon", held);
            previous = held;
        }
        wait 0.25;
    }
}

groundAtCrosshair()
{
    eye = self getEye();
    end = eye + tsScale(anglesToForward(self getPlayerAngles()), 10000);
    trace = bulletTrace(eye, end, false, self);
    if(trace["fraction"] < 1 && trace["normal"][2] >= 0.65 && trace["surfacetype"] != "water")
        return trace["position"] + (0, 0, 4);
    return undefined;
}

movePracticeEntity(origin)
{
    self setOrigin(origin);
    self setVelocity((0, 0, 0));
}

botPracticeOrigin()
{
    if(isDefined(self.mmPinOrigin)) return self.mmPinOrigin;
    if(!isDefined(level.mmSetup) || !isDefined(level.mmSetupBot) || level.mmSetupBot != self)
        return undefined;
    host = level.mmSetup.host;
    if(!isDefined(host) || !host isPracticeOpponent(self)) return undefined;
    if(!host samePracticeTeam()) return undefined;
    return level.mmSetup.targetOrigin;
}

updateBotFreeze()
{
    locked = level.mmFreezeBots || isDefined(self botPracticeOrigin())
        || (isDefined(self.mmManuallyFrozen) && self.mmManuallyFrozen);
    self freezeControls(locked);
}

reapplyBotPosition()
{
    self endon("disconnect");
    self endon("death");
    self endon("spawned_player");
    level endon("game_ended");
    wait 0.1;
    self applyBotPosition();
}

applyBotPosition()
{
    if(!isAlive(self) || self.sessionstate != "playing") return;
    if(self scripts\mp\modellos_ranked::ownsBot()) return;
    origin = self botPracticeOrigin();
    if(isDefined(origin))
    {
        self movePracticeEntity(origin);
        if(isDefined(self.mmPinAngles)) self setPlayerAngles(self.mmPinAngles);
    }
    self updateBotFreeze();
}

pinIndividually(origin)
{
    if(isDefined(level.mmSetupBot) && level.mmSetupBot == self)
        level.mmSetup.host clearPracticeSetup();
    self.mmPinOrigin = origin;
    self.mmPinAngles = undefined;
    self applyBotPosition();
}

clearBotPin()
{
    if(isDefined(level.mmSetupBot) && level.mmSetupBot == self)
        level.mmSetup.host clearPracticeSetup();
    self.mmPinOrigin = undefined;
    self.mmPinAngles = undefined;
    if(isAlive(self)) self updateBotFreeze();
}

pinBotAtMapSpot(bot)
{
    if(!isTsBot(bot))
    {
        setDvar("mm_spot_status", "Choose a bot");
        return;
    }
    // Use the closest in-bounds stock spawn near each map's reference point.
    anchor = undefined;
    switch(getDvar("mapname"))
    {
        case "mp_carrier": anchor = (-6169.68, -89.88, -179.875); break;
        case "mp_raid": anchor = (2900.72, 3969.05, 148.125); break;
        case "mp_nuketown_2020": anchor = (100.1, 1268.67, 20.125); break;
    }
    if(!isDefined(anchor))
    {
        setDvar("mm_spot_status", "Use Carrier, Raid or Nuketown 2025");
        return;
    }
    origin = self findSafeBotSpawn(anchor, bot);
    if(!isDefined(origin))
    {
        setDvar("mm_spot_status", "No clear spawn by this spot. Try Pin bot to spot.");
        return;
    }
    bot pinIndividually(origin);
    if(isAlive(bot) && bot.sessionstate == "playing")
        setDvar("mm_spot_status", bot.name + " pinned at the map spot");
    else
        setDvar("mm_spot_status", bot.name + " will be pinned on spawn");
}

findSafeBotSpawn(anchor, bot)
{
    nearest = 950;
    result = undefined;
    spawnTypes = "mp_dm_spawn mp_tdm_spawn mp_tdm_spawn_allies_start mp_tdm_spawn_axis_start";
    spawnTypes += " mp_sd_spawn_attacker mp_sd_spawn_defender";
    foreach(classname in strTok(spawnTypes, " "))
    {
        foreach(point in getEntArray(classname, "classname"))
        {
            if(!isDefined(point.origin)) continue;
            range = distance(point.origin, anchor);
            if(range >= nearest) continue;
            floor = bulletTrace(point.origin + (0,0,24), point.origin - (0,0,32), false, self);
            if(floor["fraction"] >= 1 || floor["normal"][2] < 0.65 || floor["surfacetype"] == "water") continue;
            stand = floor["position"] + (0,0,4);
            headroom = bulletTrace(stand, stand + (0,0,65), false, self);
            if(headroom["fraction"] < 1) continue;
            blocked = false;
            foreach(player in level.players)
                if(isDefined(player) && player != bot && isAlive(player) && distance(player.origin, stand) < 48)
                    blocked = true;
            if(blocked) continue;
            nearest = range;
            result = stand;
        }
    }
    return result;
}

isPracticeOpponent(bot)
{
    if(getDvar("g_gametype") == "dm") return true;
    return isDefined(self.pers["team"]) && isDefined(bot.pers["team"])
        && (bot.pers["team"] == "allies" || bot.pers["team"] == "axis")
        && bot.pers["team"] != self.pers["team"];
}

samePracticeTeam()
{
    team = self.pers["team"];
    if(!isDefined(team) || (team != "allies" && team != "axis")) return false;
    foreach(player in level.players)
        if(isDefined(player) && !isTsBot(player) && isDefined(player.pers["team"])
            && (player.pers["team"] == "allies" || player.pers["team"] == "axis")
            && player.pers["team"] != team)
            return false;
    return true;
}

clearPracticeSetup()
{
    game["mmSdTargetOrigin"] = undefined;
    game["mmSdBotName"] = undefined;
    game["mmSdMap"] = undefined;
    bot = level.mmSetupBot;
    level.mmPendingSetup = undefined;
    level.mmSetupBot = undefined;
    level.mmSetup = undefined;
    if(isDefined(bot) && isAlive(bot)) bot updateBotFreeze();
    setDvar("mm_sd_status", "Setup cleared");
}

clearSetupOnDisconnect()
{
    level endon("game_ended");
    self waittill("disconnect");
    if(isDefined(level.mmSetupBot) && level.mmSetupBot == self)
    {
        level.mmSetupBot = undefined;
        clearPracticeSetup();
        setDvar("mm_sd_status", "Target left. Run setup again.");
    }
}

restorePracticePosition()
{
    if(isDefined(self.mmPositionChanged) && getTime() - self.mmPositionChanged < 350) return;
    if(isDefined(self.mmSavedOrigin)) self loadPosition();
}

beginSdSetup()
{
    if(getDvar("g_gametype") != "sd" || !self samePracticeTeam())
    {
        setDvar("mm_sd_status", "Use S&D with all humans on the same team");
        return;
    }
    origin = self groundAtCrosshair();
    if(!isDefined(origin))
    {
        setDvar("mm_sd_status", "Aim at solid ground");
        return;
    }
    setup = spawnStruct();
    setup.targetOrigin = origin;
    self startPracticeSetup(setup);
}

startPracticeSetup(setup)
{
    setup.host = self;
    foreach(bot in level.players)
    {
        if(!isDefined(bot) || !isTsBot(bot) || !self isPracticeOpponent(bot)) continue;
        self activatePracticeSetup(setup, bot);
        return;
    }
    if(level.mmAddingBot)
    {
        setDvar("mm_sd_status", "A bot is still joining. Try again when ready.");
        return;
    }
    level.mmPendingSetup = setup;
    setDvar("mm_sd_status", "Adding an opposing bot...");
    self thread addPracticeBot(setup);
}

activatePracticeSetup(setup, bot)
{
    level.mmPendingSetup = undefined;
    if(!self isPracticeOpponent(bot) || !self samePracticeTeam())
    {
        setDvar("mm_sd_status", "Keep humans on one team and use an opposing bot");
        return;
    }
    if(isDefined(level.mmSetup)) self clearPracticeSetup();
    level.mmSetup = setup;
    level.mmSetupBot = bot;
    game["mmSdTargetOrigin"] = setup.targetOrigin;
    game["mmSdBotName"] = bot.name;
    game["mmSdMap"] = getDvar("mapname");
    bot.mmPinOrigin = undefined;
    bot.mmPinAngles = undefined;
    bot applyBotPosition();
    message = "Target pinned";
    if(!isAlive(bot)) message = "Target will be pinned next spawn";
    setDvar("mm_sd_status", message);
}

restoreSdRoundSetup()
{
    self endon("disconnect");
    level endon("game_ended");
    if(!isDefined(game["mmSdMap"]) || game["mmSdMap"] != getDvar("mapname")) return;
    for(attempt = 0; attempt < 25; attempt++)
    {
        if(!isDefined(game["mmSdTargetOrigin"]) || isDefined(level.mmSetup) || isDefined(level.mmPendingSetup)) return;
        if(self samePracticeTeam())
        {
            foreach(bot in level.players)
            {
                if(!isDefined(bot) || !isTsBot(bot) || bot.name != game["mmSdBotName"] || !self isPracticeOpponent(bot)) continue;
                setup = spawnStruct();
                setup.host = self;
                setup.targetOrigin = game["mmSdTargetOrigin"];
                self activatePracticeSetup(setup, bot);
                return;
            }
        }
        wait 0.2;
    }
    setDvar("mm_sd_status", "Previous target unavailable. Run setup again.");
}
