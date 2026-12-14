#include common_scripts\utility;
#include maps\mp\_utility;

// Dedicated MP. The sender supplied by the engine is the only acting player.
init()
{
    if(!isDedicated() || getDvarInt("mm_server_enable") != 1 || isDefined(level.msStarted)) return;
    mode = getDvar("g_gametype");
    if(mode != "dm" && mode != "sd") return;
    if(getDvarInt("mm_server_practice_enable") != 1) return;
    level.msStarted = true;
    if(!isDefined(game["msLastOnly"])) game["msLastOnly"] = getDvar("mm_server_last_only") != "0";
    level.msSD = (mode == "sd");
    level thread startPractice();
}

startPractice()
{
    level endon("game_ended");
    if(!isDefined(game["msSerial"])) game["msSerial"] = 0;
    // Wait for the stock damage handler before spawning any practice bots.
    for(i = 0; i < 100 && !isDefined(level.callbackPlayerDamage); i++) wait 0.05;
    if(!isDefined(level.callbackPlayerDamage))
    {
        print("[Modellos] Missing damage handler. Practice disabled.\n");
        return;
    }
    scripts\mp\modellos_server_assist::setup();
    scripts\mp\modellos_server_bots::setup();
    level thread connections();
    level thread commands();
    level thread matchDisplay();
    if(isDefined(level.players))
        foreach(p in level.players)
            if(isDefined(p) && isPlayer(p)) p arrive();
    print("[Modellos] Server practice loaded.\n");
}

connections()
{
    level endon("game_ended");
    for(;;)
    {
        level waittill("connected", p);
        if(isDefined(p) && isPlayer(p)) p arrive();
    }
}

arrive()
{
    if(isDefined(self.msToken)) return;
    game["msSerial"]++;
    self.msToken = "" + game["msSerial"];
    self thread onLives();
    self thread replayRefill();
    if(self isTestClient())
        self scripts\mp\modellos_server_bots::registerBot();
    else
    {
        self.msHeld = "";
        self.msRoster = [];
        self thread updatePanel();
        self thread watchClassChoices();
        self scripts\mp\modellos_server_assist::connectPlayer();
    }
    if(self playing()) self onLife();
}

playing()
{
    return isAlive(self) && isDefined(self.sessionstate) && self.sessionstate == "playing";
}

onLives()
{
    self endon("disconnect");
    level endon("game_ended");
    for(;;)
    {
        self waittill("spawned_player");
        self onLife();
    }
}

onLife()
{
    if(self isTestClient())
    {
        self scripts\mp\modellos_server_bots::spawnBotLife();
        return;
    }
    self clearShield();
    if(level.msSD)
    {
        round = 0;
        if(isDefined(game["roundsplayed"])) round = game["roundsplayed"];
        if(!isDefined(self.pers["msRound"]) || self.pers["msRound"] != round)
        {
            self.pers["msRound"] = round;
            self.pers["msLifeSpawn"] = 0;
            self.pers["lives"] = 1;
            if(isDefined(level.takeLivesOnDeath) && level.takeLivesOnDeath) self.pers["lives"] = 2;
            self setClientNumLives(2);
        }
        if(!isDefined(self.pers["msLifeSpawn"])) self.pers["msLifeSpawn"] = 0;
        self.pers["msLifeSpawn"]++;
    }
    if(isDefined(self.msFrozen))
    {
        self.msFrozen = undefined;
        if(!isDefined(level.inPrematchPeriod) || !level.inPrematchPeriod) self freezeControls(false);
    }
    self thread restoreLife();
}

restoreLife()
{
    self endon("disconnect");
    self endon("death");
    self endon("spawned_player");
    level endon("game_ended");
    started = getTime();
    wait 0.30;
    if(!self playing()) return;
    if(isDefined(self.pers["msKeep"]) && self.pers["msKeep"] && isDefined(self.pers["msPreset"])
        && (!isDefined(self.msKitChanged) || self.msKitChanged < started))
        self equipPreset(self.pers["msPreset"]);
    self refillKit();
    if(isDefined(self.pers["msPosition"]) && (!isDefined(self.msMoved) || self.msMoved < started))
        self loadSpot(true, false);

    // Let the spawn UI settle. The life guards above cancel this on early death.
    if(!isDefined(self.pers["msWelcomed"]))
    {
        wait 1.20;
        self welcomePlayer();
    }
}

welcomePlayer()
{
    if(isDefined(self.pers["msWelcomed"]) || self isTestClient() || !self playing()) return;
    self.pers["msWelcomed"] = true;
    if(isDefined(self.pers["msClean"]) && self.pers["msClean"]) return;
    self iPrintLn("Press Start or Esc. Select ^5Modellos Mod^7 above Choose Class.");
    if(level.msSD) self iPrintLn("^5S&D^7  You have ^32 lives^7 per round.");
}

// Preserve the engine's ranked match bonus. Unranked games get a display only.
matchDisplay()
{
    level endon("game_ended");
    if(!isDefined(game["msSeconds"])) game["msSeconds"] = 0;
    for(;;)
    {
        wait 1;
        if(isDefined(level.rankedMatch) && level.rankedMatch) return;
        if(!isDefined(level.players) || !level.players.size) continue;
        game["msSeconds"]++;
        foreach(p in level.players)
        {
            if(!isDefined(p) || p isTestClient()) continue;
            rank = 0;
            if(isDefined(p.pers["rank"])) rank = p.pers["rank"];
            p.matchbonus = min(3050, int(game["msSeconds"] * ((rank + 7) / 12.0)));
        }
    }
}

accountId()
{
    if(self isTestClient()) return "";
    guid = self getGuid();
    if(!isDefined(guid)) return "";
    id = toLower("" + guid);
    if(id == "" || id == "0" || id == "-1" || id == "undefined" || isSubStr(id, " ")) return "";
    return id;
}

listed(key, id)
{
    if(id == "") return false;
    list = getDvar(key);
    if(list == "") return false;
    foreach(entry in strTok(toLower(list), " "))
        if(entry == id) return true;
    return false;
}

authorized()
{
    return listed("mm_server_admins", self accountId());
}

hasVip()
{
    id = self accountId();
    return listed("mm_server_admins", id) || listed("mm_server_vips", id);
}

// Only the server can publish roles. UI dvars are never authorization inputs.
syncAccess()
{
    admin = self authorized();
    vip = self hasVip();
    if(!isDefined(self.msAdmin) || self.msAdmin != admin)
    {
        self.msAdmin = admin;
        self setClientDvar("mm_server_admin", int(admin));
    }
    if(!isDefined(self.msVip) || self.msVip != vip)
    {
        self.msVip = vip;
        self setClientDvar("mm_server_vip", int(vip));
    }
    enabled = vip && getDvarInt("mm_server_assist") == 1;
    if(!isDefined(self.msAssistVisible) || self.msAssistVisible != enabled)
    {
        self.msAssistVisible = enabled;
        self setClientDvar("mm_ranked_available", int(enabled));
        if(!enabled)
        {
            self notify("ms_cancel_shot");
            self.msAssist = false;
            self setClientDvar("mm_ranked_mode", 0);
        }
    }
}

// Runtime grants follow the account through reconnects and map rotations.
changeVip(target, grant)
{
    if(!self authorized() || target == self || target isTestClient() || target authorized()) return;
    id = target accountId();
    if(id == "") { self status("player", "No valid player GUID"); return; }
    old = toLower(getDvar("mm_server_vips"));
    updated = "";
    if(old != "")
    {
        foreach(entry in strTok(old, " "))
        {
            if(entry == id || entry == "") continue;
            if(updated != "") updated += " ";
            updated += entry;
        }
    }
    if(grant)
    {
        if(updated != "") updated += " ";
        updated += id;
    }
    if(updated.size > 240 && grant) { self status("player", "VIP list is full"); return; }
    setDvar("mm_server_vips", updated);
    if(target hasVip() != grant) { self status("player", "Could not update VIP access"); return; }
    target syncAccess();
    self syncRoster();
    message = "VIP revoked";
    if(grant) message = "VIP granted";
    target iPrintLn(message);
    self status("player", message);
}

displayName()
{
    clean = "";
    if(isDefined(self.name))
    {
        for(i = 0; i < self.name.size && i < 26; i++)
        {
            c = self.name[i];
            if(isSubStr("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-. []()", c))
                clean += c;
        }
    }
    if(clean == "") clean = "Player " + self.msToken;
    return clean;
}

updatePanel()
{
    self endon("disconnect");
    level endon("game_ended");
    if(!isDefined(self.pers["msClean"])) self.pers["msClean"] = false;
    self publishOptions();
    self setClientDvar("mm_is_sd", int(level.msSD));
    self setClientDvar("mm_held_weapon", "");
    if(!isDefined(self.pers["msKeep"])) self.pers["msKeep"] = false;
    self setClientDvar("mm_keep_preset", int(self.pers["msKeep"]));
    foreach(k in strTok("practice last player bot camo weapon", " "))
        self setClientDvar("mm_" + k + "_status", "");
    tick = 0;
    for(;;)
    {
        if(tick % 4 == 0)
        {
            self syncAccess();
            self syncRoster();
            self publishOptions();
        }
        held = "";
        if(self playing()) held = self getCurrentWeapon();
        if(isDefined(held) && held != self.msHeld)
        {
            self.msHeld = held;
            self setClientDvar("mm_held_weapon", held);
        }
        tick++;
        wait 0.25;
    }
}

// Only send changed rows. Old menu selections refer to a connection serial,
// never a reusable client slot. Only the displayed name is user-supplied.
syncRoster()
{
    if(!self.msVip && isDefined(self.msClearedRoster)) return;
    slots = [];
    if(self.msVip) self.msClearedRoster = undefined;
    else self.msClearedRoster = true;
    foreach(p in level.players)
    {
        if(!isDefined(p) || p == self || !isDefined(p.msToken)) continue;
        if(self.msVip && slots.size < 18) slots[slots.size] = p;
    }
    for(i = 0; i < 18; i++)
    {
        token = "";
        role = "";
        if(i < slots.size && isDefined(slots[i]))
        {
            p = slots[i];
            token = p.msToken;
            role = "player";
            if(p isTestClient()) role = "bot";
            else if(p authorized()) role = "admin";
            else if(p hasVip()) role = "vip";
        }
        signature = token + "_" + role;
        if(isDefined(self.msRoster[i]) && self.msRoster[i] == signature) continue;
        if(token != "")
        {
            self setClientDvar("mm_player_name_" + i, p displayName());
            self setClientDvar("mm_player_role_" + i, role);
        }
        else if(isDefined(self.msRoster[i]))
        {
            self setClientDvar("mm_player_name_" + i, "");
            self setClientDvar("mm_player_role_" + i, "");
        }
        self.msRoster[i] = signature;
        self setClientDvar("mm_player_token_" + i, token);
    }
}

commands()
{
    level endon("game_ended");
    for(;;)
    {
        level waittill("say", message, p);
        if(!isDefined(p) || !isPlayer(p) || p isTestClient() || !isDefined(p.msToken)) continue;
        if(!isDefined(message) || message.size < 4 || message.size > 64) continue;
        if(message[0] != "!") message = getSubStr(message, 1);
        message = toLower(message);
        if(message == "!save" || message == "!load") action = getSubStr(message, 1);
        else if(message.size > 4 && getSubStr(message, 0, 4) == "!mm ") action = getSubStr(message, 4);
        else continue;
        if(action == "" || isSubStr(action, " ")) continue;
        if((isDefined(level.gameEnded) && level.gameEnded) || (isDefined(level.intermission) && level.intermission)) continue;
        now = getTime();
        if(action.size > 13 && getSubStr(action, 0, 13) == "ranked_prefs_")
        {
            if(isDefined(p.msPrefsAt) && now - p.msPrefsAt < 1000) continue;
            p.msPrefsAt = now;
        }
        else
        {
            if(isDefined(p.msActionAt) && now - p.msActionAt < 180) continue;
            p.msActionAt = now;
        }
        p thread dispatch(action);
    }
}

dispatch(action)
{
    self endon("disconnect");
    level endon("game_ended");
    if(action == "id")
    {
        self iPrintLn("Your GUID  " + self getGuid());
        return;
    }
    if(action == "help")
    {
        self iPrintLn("Modellos   !save   !load   !vote 1/2/3");
        return;
    }
    if(action == "cleanhud" || action == "lastonly")
    {
        self changeOption(action);
        return;
    }
    if(action.size > 7 && getSubStr(action, 0, 7) == "ranked_")
    {
        if(!self hasVip()) { self notice("VIP required"); return; }
        self scripts\mp\modellos_server_assist::configure(action);
        return;
    }
    if(action.size > 7 && getSubStr(action, 0, 7) == "player_")
    {
        if(!self hasVip()) { self notice("VIP required"); return; }
        self playerAction(action);
        return;
    }
    if(!self playing())
    {
        self notice("Join a live round first");
        return;
    }
    if(isDefined(self.msFrozen)) return;
    if(action == "save") { self saveSpot(); return; }
    if(action == "load" || action == "resetshot") { self loadSpot(false, action == "resetshot"); return; }
    if(action == "holdbots" || action == "resetbots")
    {
        if(!self hasVip()) { self notice("VIP required"); return; }
        self scripts\mp\modellos_server_bots::serverAction(action, undefined);
        return;
    }
    if(action == "nac") { self practiceSwap(); return; }
    if(action == "onekill") { self fastLast(); return; }
    if(action == "canswap") { self dropCanswap(); return; }
    if(action == "keeppreset")
    {
        self.pers["msKeep"] = !self.pers["msKeep"];
        self setClientDvar("mm_keep_preset", int(self.pers["msKeep"]));
        return;
    }
    if(action.size > 7 && getSubStr(action, 0, 7) == "preset_")
    {
        if(isDefined(self.msKitChanged) && getTime() - self.msKitChanged < 750) return;
        preset = getSubStr(action, 7);
        if(self equipPreset(preset))
        {
            self.pers["msPreset"] = preset;
            self.msKitChanged = getTime();
        }
        return;
    }
    if(action.size > 5 && getSubStr(action, 0, 5) == "camo_")
    {
        self changeSniperCamo(getSubStr(action, 5));
        return;
    }
    if(!self authorized()) { self notice("Server admin required"); return; }
    switch(action)
    {
        case "restart": map_restart(0); return;
        case "bot":
        case "botshere":
        case "kickbots":
        case "freeze":
        case "unfreeze":
        case "knives":
            self scripts\mp\modellos_server_bots::serverAction(action, undefined);
            return;
    }

}

playerAction(action)
{
    args = strTok(action, "_");
    if(args.size != 3 || args[0] != "player") return;
    target = undefined;
    foreach(p in level.players)
        if(isDefined(p) && p != self && isDefined(p.msToken) && p.msToken == args[2]) target = p;
    if(!isDefined(target)) { self status("player", "Player left. Reopen Players."); return; }
    verb = args[1];
    if(verb == "grantvip" || verb == "revokevip")
    {
        self changeVip(target, verb == "grantvip");
        return;
    }
    if(!self playing() || isDefined(self.msFrozen)) return;
    if(target isTestClient())
    {
        if(!self authorized() && verb != "move" && verb != "freeze" && verb != "unfreeze") return;
        if(verb == "remove" || verb == "move" || verb == "freeze" || verb == "unfreeze" || verb == "knives" || verb == "restore")
            self scripts\mp\modellos_server_bots::serverAction("player_" + verb, target);
        return;
    }
    if(!self authorized()) return;
    if(target authorized()) { self status("player", "This player is an admin"); return; }
    if(verb == "kick") { kick(target getEntityNumber()); return; }
    if(!target playing()) { self status("player", "Player must be alive"); return; }
    if(verb == "freeze" || verb == "unfreeze")
    {
        target notify("ms_release");
        frozen = (verb == "freeze");
        target freezeControls(frozen);
        target.msFrozen = undefined;
        if(frozen) target thread timedFreeze();
        if(frozen) self status("player", "Frozen for up to 30 seconds");
        else self status("player", "Player released");
    }
    if(verb != "move") return;
    pos = self groundAtCrosshair();
    if(!isDefined(pos) || !target spaceFree(pos)) { self status("player", "Spot blocked"); return; }
    target setOrigin(pos);
    target setVelocity((0, 0, 0));
    target.msMoved = getTime();
    self status("player", "Player moved");
}

timedFreeze()
{
    self endon("disconnect");
    self endon("death");
    self endon("spawned_player");
    self endon("ms_release");
    level endon("game_ended");
    self.msFrozen = true;
    wait 30;
    self.msFrozen = undefined;
    self freezeControls(false);
}

status(key, message)
{
    self setClientDvar("mm_" + key + "_status", message);
    self notice(message);
}

spaceFree(pos)
{
    foreach(p in level.players)
    {
        if(!isDefined(p) || p == self || !p playing()) continue;
        diff = pos - p.origin;
        if(abs(diff[0]) < 34 && abs(diff[1]) < 34 && abs(diff[2]) < 72) return false;
    }
    check = bulletTrace(pos + (0, 0, 5), pos + (0, 0, 68), false, self);
    if(check["fraction"] < 1) return false;
    center = pos + (0, 0, 32);
    for(i = 0; i < 4; i++)
    {
        check = bulletTrace(center, center + anglesToForward((0, 90 * i, 0)) * 15, false, self);
        if(check["fraction"] < 1) return false;
    }
    return true;
}

saveSpot()
{
    if(!self isOnGround() || !self spaceFree(self.origin))
    {
        self status("practice", "Stand on open ground to save");
        return;
    }
    message = "Position saved";
    if(isDefined(self.pers["msPosition"])) message = "Saved position replaced";
    self.pers["msPosition"] = self.origin;
    self.pers["msAngles"] = self getPlayerAngles();
    self.msMoved = getTime();
    self status("practice", message);
}

loadSpot(automatic, reset)
{
    if(!automatic && isDefined(self.msNextLoad) && getTime() < self.msNextLoad) return;
    if(!automatic) self.msNextLoad = getTime() + 500;
    if(!isDefined(self.pers["msPosition"])) { self status("practice", "Save a position first"); return; }
    pos = self.pers["msPosition"];
    floor = bulletTrace(pos + (0, 0, 8), pos - (0, 0, 24), false, self);
    if(floor["fraction"] >= 1 || !self spaceFree(pos))
    {
        self status("practice", "Saved spot blocked");
        return;
    }
    self.msMoved = getTime();
    self setOrigin(pos);
    self setPlayerAngles(self.pers["msAngles"]);
    self setVelocity((0, 0, 0));
    self.msNextLoad = getTime() + 3000;
    if(!automatic) self refillKit();
    self protectSetup();
    if(isDefined(reset) && reset)
    {
        self notify("ms_stop_swap");
        self notify("ms_cancel_shot");
        self.mmSwapUntil = undefined;
        self.msKitChanged = undefined;
        self.msDirectAt = undefined;
        self status("practice", "Shot reset");
    }
    else if(!automatic) self status("practice", "Position loaded");
}

fastLast()
{
    if(level.msSD || !isDefined(level.scoreLimit) || level.scoreLimit < 2)
    {
        self status("last", "Fast Last needs an FFA score limit");
        return;
    }
    target = level.scoreLimit - 1;
    if(!isDefined(self.pers["pointstowin"]) || self.pers["pointstowin"] < target)
        self maps\mp\gametypes\_globallogic_score::setpointstowin(target);
    self setClientDvar("mm_last_status", "Fast Last ready   " + target + " / " + level.scoreLimit);
    self notice("Fast Last ready");
}

watchClassChoices()
{
    self endon("disconnect");
    level endon("game_ended");
    for(;;)
    {
        self waittill("changed_class");
        // Stock immediately gives the loadout during grace or at a station.
        handled = self playing() && ((isDefined(level.inGracePeriod) && level.inGracePeriod &&
            (!isDefined(self.hasDoneCombat) || !self.hasDoneCombat)) ||
            (isDefined(self.usingSupplyStation) && self.usingSupplyStation));
        wait 0.05;
        if(isDefined(self.msFrozen)) continue;
        selected = self.pers["class"];
        if(!isDefined(selected) || selected == "") continue;
        self.pers["msPreset"] = undefined;
        self.msKitChanged = getTime();
        if(handled || !self playing()) continue;
        team = self.pers["team"];
        if(!isDefined(team) || team == "spectator") continue;
        if(isDefined(level.gameEnded) && level.gameEnded) continue;
        if(!isSubStr(selected, "CLASS_CUSTOM")
            && (!isDefined(level.classtoclassnum) || !isDefined(level.classtoclassnum[selected]))) continue;
        self.class = selected;
        self.pers["changed_class"] = 1;
        self maps\mp\gametypes\_class::setclass(selected);
        self maps\mp\gametypes\_class::giveloadout(team, selected);
        if(isDefined(self.spawnweapon) && self hasWeapon(self.spawnweapon))
            self switchToWeapon(self.spawnweapon);
        self notice("Class equipped");
    }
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
        self setClientDvar("mm_weapon_status", "A preset weapon could not be equipped");
        if(self hasWeapon(primary)) self switchToWeapon(primary);
        else if(self hasWeapon(secondary)) self switchToWeapon(secondary);
        return false;
    }
    self switchToWeapon(primary);
    self setClientDvar("mm_weapon_status", "Selected " + name);
    return true;
}

changeSniperCamo(choice)
{
    gun = self getCurrentWeapon();
    if(!isDefined(gun) || gun == "none")
    {
        self setClientDvar("mm_camo_status", "Hold a sniper rifle first");
        return;
    }
    parts = strTok(gun, "+");
    weapon = parts[0];
    if(weapon != "ballista_mp" && weapon != "dsr50_mp" && weapon != "as50_mp" && weapon != "svu_mp")
    {
        self setClientDvar("mm_camo_status", "Hold a Ballista, DSR-50, XPR-50 or SVU-AS");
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
        self setClientDvar("mm_camo_status", "Could not restore this weapon");
        return;
    }
    self setWeaponAmmoClip(gun, clip);
    self setWeaponAmmoStock(gun, reserve);
    self switchToWeapon(gun);
    if(!applied)
    {
        self.mmCamoChoice[gun] = 0;
        self setClientDvar("mm_camo_status", "Camo unavailable. Equipped default instead.");
        return;
    }
    self.mmCamoChoice[gun] = index;
    self setClientDvar("mm_camo_status", "Selected " + names[index]);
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
    self.mmNextDrop = getTime() + 3000;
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
    self setClientDvar("mm_weapon_status", message);
    self notice(message);
}

practiceSwap()
{
    self endon("ms_stop_swap");
    self endon("disconnect");
    self endon("death");
    self endon("spawned_player");
    level endon("game_ended");
    if(isDefined(self.mmSwapUntil) && getTime() < self.mmSwapUntil) return;
    original = self getCurrentWeapon();
    if(!isDefined(original) || original == "none")
        return;
    guns = self getWeaponsListPrimaries();
    for(i = 0; i < guns.size; i++)
    {
        if(guns[i] != original && original != "none")
        {
            self.mmSwapUntil = getTime() + 120;
            self switchToWeapon(guns[i]);
            wait 0.12;
            if(self hasWeapon(original))
                self switchToWeapon(original);
            return;
        }
    }
    self notice("Equip a second weapon to swap.");
}


tsScale(vector, scale)
{
    return (vector[0] * scale, vector[1] * scale, vector[2] * scale);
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


// Per-player recording preferences. Only the server can change the shared rule.
notice(message)
{
    if(!isDefined(self.pers["msClean"]) || !self.pers["msClean"]) self iPrintLn(message);
}

publishOptions()
{
    held = isDefined(level.mmBots) && level.mmBots.frozen;
    key = "" + int(self.pers["msClean"]) + int(game["msLastOnly"]) + int(held);
    if(isDefined(self.msOptions) && self.msOptions == key) return;
    self.msOptions = key;
    self setClientDvar("mm_clean_hud", int(self.pers["msClean"]));
    self setClientDvar("mm_last_only", int(game["msLastOnly"]));
    self setClientDvar("mm_bots_held", int(held));
}

changeOption(action)
{
    if(action == "lastonly")
    {
        if(!self authorized()) { self notice("Server admin required"); return; }
        game["msLastOnly"] = !game["msLastOnly"];
    }
    else if(action == "cleanhud")
    {
        self.pers["msClean"] = !self.pers["msClean"];
        if(self.pers["msClean"]) self hideShield();
    }
    self publishOptions();
}

refillOffhand(item, count)
{
    if(!isDefined(item) || item == "" || item == "none" || !isDefined(count) || count < 1) return;
    if(self hasWeapon(item)) self setWeaponAmmoClip(item, count);
}

refillKit()
{
    if(!self playing() || self isTestClient()) return;
    guns = self getWeaponsListPrimaries();
    foreach(gun in guns)
    {
        if(!isDefined(gun) || gun == "none" || gun == "" || !self hasWeapon(gun)) continue;
        capacity = weaponClipSize(gun);
        if(capacity > 0) self setWeaponAmmoClip(gun, capacity);
        self giveMaxAmmo(gun);
    }
    self refillOffhand(self.grenadeTypePrimary, self.grenadeTypePrimaryCount);
    self refillOffhand(self.grenadeTypeSecondary, self.grenadeTypeSecondaryCount);
}

// The viewer is dead or spectating. Only restock a live shooter, once per replay.
// Dead viewers get their own class back in restoreLife, never a spectator weapon.
replayRefill()
{
    self endon("disconnect");
    for(;;)
    {
        self waittill("begin_killcam");
        wait 0.05;
        if(!isDefined(self.spectatorclient) || self.spectatorclient < 0) continue;
        foreach(p in level.players)
        {
            if(!isDefined(p) || p isTestClient() || p getEntityNumber() != self.spectatorclient) continue;
            if(!isDefined(p.msReplayAmmo) || getTime() - p.msReplayAmmo > 100)
            {
                p.msReplayAmmo = getTime();
                p refillKit();
            }
            break;
        }
    }
}

hideShield()
{
    if(isDefined(self.msShieldHud)) self.msShieldHud destroy();
    self.msShieldHud = undefined;
}

clearShield()
{
    self.msShieldUntil = undefined;
    self hideShield();
}

protectSetup()
{
    self clearShield();
    self.msShieldUntil = getTime() + 2000;
    if(isDefined(self.pers["msClean"]) && self.pers["msClean"]) return;
    h = newClientHudElem(self);
    h.horzAlign = "center";
    h.vertAlign = "middle";
    h.alignX = "center";
    h.alignY = "middle";
    h.y = 108;
    h.font = "objective";
    h.fontScale = 1.05;
    h.color = (0.32, 0.98, 0.87);
    h.alpha = 0.85;
    h.hideWhenDead = true;
    h.hideWhenInMenu = true;
    h setText("SETUP PROTECTED");
    self.msShieldHud = h;
    self thread fadeShield(h);
}

fadeShield(h)
{
    self endon("disconnect");
    wait 1.55;
    if(!isDefined(h) || !isDefined(self.msShieldHud) || self.msShieldHud != h) return;
    h fadeOverTime(0.45);
    h.alpha = 0;
    wait 0.45;
    if(isDefined(h) && isDefined(self.msShieldHud) && self.msShieldHud == h) self hideShield();
}
