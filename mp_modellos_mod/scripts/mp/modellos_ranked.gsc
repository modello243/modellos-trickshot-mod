// Plutonium T6 MP. Standalone logic packaged with Modellos.
// Public actions take the listen-server host as self. Presets use indexes 0-3.
// Example: self scripts\mp\modellos_ranked::selectMapSetup(0);
// Use a thread for spawnSetupBots, which waits between test-client allocations.
// An all-zero origin marks an unfinished slot. Zero angles are valid.
// Menu API: getMapSetups() returns structs with name and dummies fields.
// Actions: spawnSetupBots, selectMapSetup, cycleBotSlots, moveNearestBotToCrosshair,
// saveJumpPosition, printMyCoords, clearSetupBots, setRedirectMode,
// cycleRedirectMode, toggleLastKillOnly, cycleTargetHitbox, setUseMuzzleTag.
// Redirection mode: 0 = off; 1 = radius; 2 = any angle. Last-kill only defaults on.
// Activate one bot controller per bot. Stock test clients may wait for their
// next legal S&D round spawn. This script never forces a dead player to spawn.

init()
{
    if(isDefined(level.mbtsReady) || getDvarInt("dedicated")) return;
    setDvar("mm_ranked_available", "0");
    for(i = 0; i < 4; i++) setDvar("mm_ranked_setup_" + i, "");
    mode = getDvar("g_gametype");
    if(mode != "dm" && mode != "sd") return;

    level.mbtsReady = true;
    level.mbtsShift = 0;
    level.mbtsSpawnGeneration = 0;
    level.mbtsPresets = mapPresets(mapName());
    restoreRecordedSlots();
    for(i = 0; i < level.mbtsPresets.size; i++)
        setDvar("mm_ranked_setup_" + i, level.mbtsPresets[i].name);
    setDvar("mm_ranked_available", "1");
    setDvar("mm_ranked_status", "");
    setDvar("mm_ranked_mode", "0");
    radius = getDvarInt("mm_ranked_radius");
    if(radius != 100 && radius != 250 && radius != 500)
        setDvar("mm_ranked_radius", "250");
    strength = getDvarInt("mm_ranked_strength");
    if(strength < 1 || strength > 3)
        setDvar("mm_ranked_strength", "2");
    setDvar("mm_ranked_last", "0");
    setDvar("mm_ranked_hitbox", "Chest");
    level thread watchPlayers();
    if(isDefined(level.players))
        foreach(player in level.players)
            if(isDefined(player)) player registerClient();
}

mapName()
{
    if(isDefined(level.mapname) && level.mapname != "") return level.mapname;
    return getDvar("mapname");
}

hostMayAct()
{
    return isDefined(level.mbtsReady) && self isHost() && !(self isTestClient())
        && (!isDefined(level.gameEnded) || !level.gameEnded)
        && (!isDefined(level.intermission) || !level.intermission);
}

playing()
{
    return isAlive(self) && isDefined(self.sessionstate) && self.sessionstate == "playing";
}

watchPlayers()
{
    level endon("game_ended");
    for(;;)
    {
        level waittill("connected", player);
        player registerClient();
    }
}

registerClient()
{
    if(self setupBot()) self registerBot();
    else if(getDvar("g_gametype") == "dm") self thread watchHostSpawn();
    else if(isDefined(game["mbtsMap"]) && game["mbtsMap"] == mapName())
        self thread restoreRoundSetup();
}

setupBot()
{
    return self isTestClient() || (isDefined(self.pers["isBot"]) && self.pers["isBot"]);
}

watchHostSpawn()
{
    self endon("disconnect");
    level endon("game_ended");
    if(!self playing()) self waittill("spawned_player");
    wait 0.05;
    if(self setupBot())
    {
        self registerBot();
        queuePlacementRefresh();
        return;
    }
    if(!self hostMayAct()) return;
    level.mbtsFfaHost = self;
    foreach(bot in level.players)
        if(isDefined(bot) && bot setupBot()) bot registerBot();
    queuePlacementRefresh();
}

restoreRoundSetup()
{
    self endon("disconnect");
    level endon("game_ended");
    if(!self playing()) self waittill("spawned_player");
    wait 0.05;
    if(!self hostMayAct() || isDefined(level.mbtsHost)) return;
    if(isDefined(game["mbtsPreset"]))
        self selectMapSetup(game["mbtsPreset"]);
    else if(isDefined(game["mbtsQuickCount"]))
        self loadQuickTargets();
    else if(self activateBotRules())
        self refreshBots();
}

registerBot()
{
    if(isDefined(self.mbtsRegistered)) return;
    self.mbtsRegistered = true;
    used = [];
    foreach(bot in level.players)
        if(isDefined(bot) && bot != self && isDefined(bot.setupSlot))
            used[bot.setupSlot] = true;
    slot = 0;
    while(isDefined(used[slot])) slot++;
    self.setupSlot = slot;
    if(isDefined(self.pers["mbtsPinMap"]) && self.pers["mbtsPinMap"] == mapName())
    {
        self.mbtsCustomOrigin = self.pers["mbtsPinOrigin"];
        self.mbtsCustomAngles = self.pers["mbtsPinAngles"];
    }
    self thread onPlayerSpawned();
    self thread onBotDisconnect();
}

onPlayerSpawned()
{
    self endon("disconnect");
    level endon("game_ended");
    for(;;)
    {
        self waittill("spawned_player");
        self.mbtsHealthApplied = undefined;
        queuePlacementRefresh();
    }
}

onBotDisconnect()
{
    level endon("game_ended");
    self waittill("disconnect");
    if(isDefined(level.mbtsPendingSdBot) && level.mbtsPendingSdBot == self)
        level.mbtsPendingSdBot = undefined;
    queuePlacementRefresh();
}

queuePlacementRefresh()
{
    if(isDefined(level.mbtsRefreshPending)) return;
    if(!rulesActive() && !isDefined(level.mbtsFfaHost)) return;
    level.mbtsRefreshPending = true;
    level thread refreshAfterSpawn();
}

refreshAfterSpawn()
{
    level endon("game_ended");
    wait 0.05;
    level.mbtsRefreshPending = undefined;
    if(getDvar("g_gametype") == "dm" && isDefined(level.mbtsFfaHost) && !isDefined(level.mbtsSlots))
    {
        host = level.mbtsFfaHost;
        if(!host hostMayAct() || host orderedSetupBots().size == 0) return;
        if(!host loadMarkedSpots()) host loadStockLineup();
        return;
    }
    if(rulesActive()) level.mbtsHost refreshBots();
}

cancelPendingJoins()
{
    if(!isDefined(level.mbtsSpawnGeneration)) return;
    level.mbtsSpawnGeneration++;
    level.mbtsAdding = false;
    level.mbtsPendingSdBot = undefined;
}

spawnSetupBots(amount)
{
    self endon("disconnect");
    level endon("game_ended");
    if(!self hostMayAct() || !isDefined(amount)) return 0;
    amount = int(amount);
    if(amount < 1) return 0;
    if(isDefined(level.mbtsAdding) && level.mbtsAdding) return 0;

    team = "autoassign";
    if(getDvar("g_gametype") == "sd")
    {
        if(!isDefined(self.pers["team"])) return 0;
        if(self.pers["team"] == "axis") team = "allies";
        else if(self.pers["team"] == "allies") team = "axis";
        else
        {
            self rankedMessage("Join a team before adding S&D bots");
            return 0;
        }
        existingBots = 0;
        foreach(client in level.players)
            if(isDefined(client) && client setupBot()) existingBots++;
        if((isDefined(level.mmAddingBot) && level.mmAddingBot) || isDefined(level.mbtsPendingSdBot) || existingBots > 0)
        {
            self rankedMessage("S&D already has an opposing setup bot");
            return 0;
        }
        amount = 1;
    }

    if(!self activateBotRules()) return 0;
    self refreshBots();
    capacity = getDvarInt("sv_maxclients");
    if(capacity < 1) capacity = 18;
    if(amount > capacity) amount = capacity;
    generation = level.mbtsSpawnGeneration;
    level.mbtsAdding = true;
    added = 0;
    for(i = 0; i < amount; i++)
    {
        if(!self hostMayAct() || generation != level.mbtsSpawnGeneration || level.players.size >= capacity) break;
        bot = addTestClient();
        if(!isDefined(bot)) break;
        bot.pers["isBot"] = true;
        bot registerBot();
        if(team != "autoassign") level.mbtsPendingSdBot = bot;
        bot thread joinTestClient(team, generation);
        added++;
        wait 0.25;
    }
    if(generation != level.mbtsSpawnGeneration) return added;
    level.mbtsAdding = false;
    self rankedMessage("Test clients added: " + added);
    return added;
}

joinTestClient(team, generation)
{
    self endon("disconnect");
    level endon("game_ended");
    // Wait for the stock gametype to initialize the connecting client.
    wait 0.25;
    if(generation != level.mbtsSpawnGeneration) return;
    if(!isDefined(self.pers["class"]) || self.pers["class"] == "")
    {
        if(isDefined(level.defaultclass)) self.pers["class"] = level.defaultclass;
        else self.pers["class"] = "CLASS_ASSAULT";
        self.class = self.pers["class"];
    }
    if(team == "autoassign")
    {
        if(!self playing() && isDefined(level.autoassign))
            self [[level.autoassign]]();
    }
    else if(isDefined(level.teammenu) && (!isDefined(self.pers["team"]) || self.pers["team"] != team))
        self [[level.teammenu]](team);
    if(isDefined(level.mbtsPendingSdBot) && level.mbtsPendingSdBot == self
        && isDefined(self.pers["team"]) && self.pers["team"] == team)
        level.mbtsPendingSdBot = undefined;
    // S&D may defer the team/class spawn to the next round.
}

getMapSetups()
{
    if(isDefined(level.mbtsPresets)) return level.mbtsPresets;
    return mapPresets(mapName());
}

rankedMessage(message)
{
    setDvar("mm_ranked_status", message);
    self iPrintLn(message);
}

rulesActive()
{
    return isDefined(level.mbtsRules) && level.mbtsRules && isDefined(level.mbtsHost);
}

ownsBot()
{
    if(!rulesActive()) return false;
    foreach(bot in level.mbtsHost orderedSetupBots())
        if(bot == self) return true;
    return false;
}

recordKey(preset, slot)
{
    return "mbts_" + mapName() + "_" + preset + "_" + slot;
}

restoreRecordedSlots()
{
    for(i = 0; i < level.mbtsPresets.size; i++)
    {
        setup = level.mbtsPresets[i];
        for(j = 0; j < setup.dummies.size; j++)
        {
            key = recordKey(i, j);
            if(!isDefined(game[key + "_origin"])) continue;
            setup.dummies[j].origin = game[key + "_origin"];
            setup.dummies[j].angles = game[key + "_angles"];
        }
    }
}

recordSetupSlot(preset, slot)
{
    if(!self hostMayAct() || !self playing()) return false;
    if(preset < 0 || preset >= level.mbtsPresets.size) return false;
    setup = level.mbtsPresets[preset];
    if(slot < 0 || slot >= setup.dummies.size) return false;
    position = self floorAt(self.origin);
    if(!isDefined(position))
    {
        self rankedMessage("Stand on clear ground before recording a slot");
        return false;
    }
    key = recordKey(preset, slot);
    setup.dummies[slot].origin = position;
    setup.dummies[slot].angles = self getPlayerAngles();
    game[key + "_origin"] = setup.dummies[slot].origin;
    game[key + "_angles"] = setup.dummies[slot].angles;
    self rankedMessage("Recorded slot " + (slot + 1) + " for this match");
    return true;
}

printMyCoords()
{
    if(!self hostMayAct() || !self playing()) return;
    line = "Origin " + vectorText(self.origin) + "  Angles " + vectorText(self getPlayerAngles());
    self rankedMessage(line);
    println(mapName() + " | " + line);
}

vectorText(value)
{
    return "(" + value[0] + ", " + value[1] + ", " + value[2] + ")";
}

saveJumpPosition()
{
    if(!self hostMayAct() || !self playing()) return false;
    self.pers["mbtsJumpOrigin"] = self.origin;
    self.pers["mbtsJumpMap"] = mapName();
    level.mbtsHost = self;
    self refreshBots();
    self rankedMessage("Saved jump position for bot facing");
    return true;
}

quickSpawnBots(amount)
{
    if(!self hostMayAct() || !self playing()) return;
    if(isDefined(level.mbtsAdding) && level.mbtsAdding) return;
    if(!isDefined(level.mbtsSlots) && !self loadMarkedSpots() && !self loadStockLineup())
    {
        self rankedMessage("No clear map spawn is available");
        return;
    }
    if(getDvar("g_gametype") == "sd" && self orderedSetupBots().size > 0)
    {
        if(self refreshBots() > 0) self rankedMessage("Opposing dummy placed");
        else self rankedMessage("Dummy will be placed when it spawns");
        return;
    }
    self spawnSetupBots(amount);
}

setQuickTarget(append)
{
    if(!self hostMayAct() || !self playing()) return;
    point = self quickTargetAtCrosshair();
    if(!isDefined(point))
    {
        self rankedMessage("Aim at open, solid ground");
        return;
    }
    self saveQuickTarget(point, append);
}

quickTargetAtCrosshair()
{
    eye = self getEye();
    trace = bulletTrace(eye, eye + anglesToForward(self getPlayerAngles()) * 12000, false, self);
    if(trace["fraction"] >= 1 || trace["normal"][2] < 0.65 || trace["surfacetype"] == "water")
        return undefined;
    return self floorAt(trace["position"] + (0, 0, 4));
}

loadStockLineup()
{
    anchor = self.origin;
    if(mapName() == "mp_nuketown_2020") anchor = (100.1, 1268.67, 20.125);
    points = [];
    for(i = 0; i < 4; i++)
    {
        pos = self nearestStockTarget(anchor, points);
        if(!isDefined(pos)) break;
        points[points.size] = pos;
    }
    return self useSpotList(points);
}

nearestStockTarget(anchor, occupied)
{
    if(getDvar("g_gametype") == "sd")
        types = "mp_sd_spawn_attacker mp_sd_spawn_defender";
    else
        types = "mp_dm_spawn";
    nearest = undefined;
    closest = 999999;
    foreach(classname in strTok(types, " "))
    {
        foreach(spawn in getEntArray(classname, "classname"))
        {
            if(!isDefined(spawn.origin)) continue;
            range = distance(anchor, spawn.origin);
            if(range >= closest) continue;
            pos = self floorAt(spawn.origin);
            if(!isDefined(pos) || !slotIsFree(pos, occupied) || self blockedByPlayer(pos, self, undefined) || distance(pos, self.origin) < 45)
                continue;
            nearest = pos;
            closest = range;
        }
    }
    return nearest;
}

markedSpotCount()
{
    switch(mapName())
    {
        case "mp_carrier": return 3;
        case "mp_raid": return 6;
        case "mp_vertigo": return 2;
        case "mp_studio": return 3;
        case "mp_village":
        case "mp_standoff": return 3;
    }
    return 0;
}

markPhotoSpot(index)
{
    if(!self hostMayAct() || !self playing() || index < 0 || index >= markedSpotCount()) return;
    pos = self quickTargetAtCrosshair();
    if(!isDefined(pos))
    {
        self rankedMessage("Aim at the floor where the bot should stand");
        return;
    }
    key = "mm_landmark_" + mapName() + "_" + index;
    setDvar(key, int(pos[0]) + " " + int(pos[1]) + " " + int(pos[2]));
    self loadMarkedSpots();
}

loadMarkedSpots()
{
    defaults = builtInLineup(mapName());
    points = [];
    foreach(point in defaults)
    {
        pos = self floorAt(point);
        if(!isDefined(pos) || !slotIsFree(pos, points)) continue;
        points[points.size] = pos;
    }
    return self useSpotList(points);
}

builtInLineup(map)
{
    points = [];
    switch(map)
    {
        case "mp_carrier":
            points[0] = (-6270, -977, -79);
            points[1] = (-6276, -1108, -7);
            points[2] = (-6213, -1321, -79);
            break;
        case "mp_vertigo":
            points[0] = (1327, -701, 111);
            points[1] = (1157, -686, 116);
            break;
        case "mp_studio":
            points[0] = (-9, 1250, 100); // Upper barn opening, on the interior floor
            points[1] = (-607, 1818, -51); // Alley beside the trailer
            points[2] = (117, 1672, -47); // Ground in front of the trailer
            break;
        case "mp_village":
        case "mp_standoff":
            points[0] = (-545, 564, 4); // Statue street
            points[1] = (-436, 511, 2); // Church-side curb
            points[2] = (-255, 985, 146); // Upstairs window
            break;
        case "mp_raid":
            points[0] = (1962, 3924, 0);
            points[1] = (1189, 3836, 57);
            points[2] = (829, 3918, 128);
            points[3] = (1241, 4029, 0);
            points[4] = (1608, 4423, 2);
            points[5] = (1296, 4771, 0);
            break;
    }
    return points;
}

useSpotList(points)
{
    if(!points.size || !self activateBotRules()) return false;
    game["mbtsPreset"] = undefined;
    game["mbtsSdChoice"] = undefined;
    game["mbtsQuickCount"] = points.size;
    foreach(bot in self orderedSetupBots()) bot clearCustomPin();
    for(i = 0; i < points.size; i++)
    {
        game["mbtsQuickOrigin_" + i] = points[i];
        game["mbtsQuickAngles_" + i] = self getPlayerAngles();
    }
    return self loadQuickTargets();
}

saveQuickTarget(point, append)
{
    index = 0;
    if(append && isDefined(game["mbtsQuickCount"]))
        index = game["mbtsQuickCount"];
    if(index >= 6)
    {
        self rankedMessage("Six spots saved. Set Target Here starts a new lineup.");
        return false;
    }
    for(i = 0; i < index; i++)
    {
        if(distance(game["mbtsQuickOrigin_" + i], point) >= 45) continue;
        self rankedMessage("Choose a spot farther from the other targets");
        return false;
    }
    if(!self activateBotRules()) return false;
    game["mbtsPreset"] = undefined;
    game["mbtsQuickCount"] = index + 1;
    game["mbtsQuickOrigin_" + index] = point;
    game["mbtsQuickAngles_" + index] = self getPlayerAngles();
    game["mbtsSdChoice"] = undefined;
    foreach(bot in self orderedSetupBots())
        bot clearCustomPin();
    return self loadQuickTargets();
}

loadQuickTargets()
{
    if(!self activateBotRules()) return false;
    level.mbtsSlots = [];
    for(i = 0; i < game["mbtsQuickCount"]; i++)
    {
        slot = spawnStruct();
        slot.origin = game["mbtsQuickOrigin_" + i];
        slot.angles = game["mbtsQuickAngles_" + i];
        level.mbtsSlots[i] = slot;
    }
    self chooseSetupStart();
    placed = self refreshBots();
    if(getDvar("g_gametype") != "dm") self rankedMessage("Bots placed: " + placed);
    return true;
}

clearCustomPin()
{
    self.mbtsCustomOrigin = undefined;
    self.mbtsCustomAngles = undefined;
    self.pers["mbtsPinMap"] = undefined;
    self.pers["mbtsPinOrigin"] = undefined;
    self.pers["mbtsPinAngles"] = undefined;
}

selectMapSetup(presetIndex)
{
    if(!self hostMayAct() || !isDefined(presetIndex)) return false;
    presets = getMapSetups();
    if(presetIndex < 0 || presetIndex >= presets.size || int(presetIndex) != presetIndex)
    {
        self rankedMessage("Choose an available setup for this map");
        return false;
    }
    chosen = presets[presetIndex];
    slots = [];
    foreach(point in chosen.dummies)
        if(point.origin != (0, 0, 0))
            slots[slots.size] = point;
    if(slots.size == 0)
    {
        self rankedMessage("No measured slots. Use printMyCoords first.");
        return false;
    }
    if(!self activateBotRules()) return false;
    if(!isDefined(game["mbtsPreset"]) || game["mbtsPreset"] != int(presetIndex))
        game["mbtsSdChoice"] = undefined;
    game["mbtsPreset"] = int(presetIndex);
    game["mbtsQuickCount"] = undefined;
    level.mbtsSlots = slots;
    self chooseSetupStart();
    placed = self refreshBots();
    self rankedMessage(chosen.name + " | Bots placed: " + placed);
    return true;
}

chooseSetupStart()
{
    level.mbtsShift = 0;
    if(getDvar("g_gametype") != "sd") return;
    if(!isDefined(game["mbtsSdChoice"]) || game["mbtsSdChoice"] >= level.mbtsSlots.size)
        game["mbtsSdChoice"] = randomInt(level.mbtsSlots.size);
    level.mbtsShift = game["mbtsSdChoice"];
}

cycleBotSlots()
{
    if(!self hostMayAct() || !isDefined(level.mbtsSlots)) return false;
    if(getDvar("g_gametype") == "sd")
    {
        self rankedMessage("S&D picks one spot per lineup");
        return false;
    }
    level.mbtsHost = self;
    level.mbtsShift = (level.mbtsShift + 1) % level.mbtsSlots.size;
    placed = self refreshBots();
    self rankedMessage("Rotated preset bots: " + placed);
    return true;
}

moveNearestBotToCrosshair()
{
    if(!self hostMayAct() || !self playing()) return false;
    eye = self getEye();
    trace = bulletTrace(eye, eye + anglesToForward(self getPlayerAngles()) * 12000, false, self);
    if(trace["fraction"] >= 1 || trace["normal"][2] < 0.65 || trace["surfacetype"] == "water")
    {
        self rankedMessage("Aim at solid ground for the bot");
        return false;
    }
    spot = trace["position"] + (0, 0, 4);
    bot = undefined;
    nearest = 999999;
    foreach(candidate in self orderedSetupBots())
    {
        if(!candidate playing()) continue;
        range = distance(candidate.origin, spot);
        if(range < nearest)
        {
            nearest = range;
            bot = candidate;
        }
    }
    if(!isDefined(bot))
    {
        self rankedMessage("No live enemy bot is available");
        return false;
    }
    safe = self floorAt(spot);
    if(!isDefined(safe) || self blockedByPlayer(safe, bot, undefined))
    {
        self rankedMessage("That spot is blocked");
        return false;
    }
    if(!self activateBotRules()) return false;
    bot.mbtsCustomOrigin = safe;
    bot.mbtsCustomAngles = bot getPlayerAngles();
    bot.pers["mbtsPinMap"] = mapName();
    bot.pers["mbtsPinOrigin"] = bot.mbtsCustomOrigin;
    bot.pers["mbtsPinAngles"] = bot.mbtsCustomAngles;
    bot applySetupOrigin(safe, bot.mbtsCustomAngles, self);
    self rankedMessage("Custom spot saved for " + bot.name);
    return true;
}

clearSetupBots()
{
    if(!self hostMayAct()) return;
    cancelPendingJoins();
    level.mbtsSlots = undefined;
    level.mbtsHost = undefined;
    level.mbtsRules = false;
    self.mbtsRedirectMode = 0;
    setDvar("mm_ranked_mode", "0");
    level.mbtsShift = 0;
    game["mbtsMap"] = undefined;
    game["mbtsPreset"] = undefined;
    game["mbtsQuickCount"] = undefined;
    game["mbtsSdChoice"] = undefined;
    foreach(bot in level.players)
    {
        if(!isDefined(bot) || !(bot setupBot())) continue;
        bot clearCustomPin();
        bot.savedOrigin = undefined;
        if(isDefined(bot.mbtsBaseHealth) && bot playing())
            bot.maxhealth = bot.mbtsBaseHealth;
        bot.mbtsHealthApplied = undefined;
        if(isDefined(bot.mbtsFrozen))
        {
            if(bot playing()) bot freezeControls(false);
            bot.mbtsFrozen = undefined;
        }
    }
    self rankedMessage("Bot setup cleared. Stock bot weapons return on respawn.");
}

eligibleSetupBot(bot)
{
    return isDefined(bot) && bot != self && bot setupBot() && self isOpponent(bot);
}

orderedSetupBots()
{
    slots = [];
    result = [];
    highest = -1;
    foreach(bot in level.players)
    {
        if(!self eligibleSetupBot(bot)) continue;
        bot registerBot();
        slots[bot.setupSlot] = bot;
        if(bot.setupSlot > highest) highest = bot.setupSlot;
    }
    for(i = 0; i <= highest; i++)
    {
        if(!isDefined(slots[i])) continue;
        result[result.size] = slots[i];
        if(getDvar("g_gametype") == "sd") break;
    }
    return result;
}

isOpponent(player)
{
    if((isDefined(level.teamBased) && level.teamBased) || getDvar("g_gametype") == "sd")
    {
        if(!isDefined(self.pers["team"]) || !isDefined(player.pers["team"])) return false;
        mine = self.pers["team"];
        theirs = player.pers["team"];
        if((mine != "axis" && mine != "allies") || (theirs != "axis" && theirs != "allies")) return false;
        return mine != theirs;
    }
    return true;
}

refreshBots()
{
    if(!self hostMayAct()) return 0;
    bots = self orderedSetupBots();
    occupied = [];
    plan = [];
    moving = [];
    for(i = 0; i < bots.size; i++)
        moving[bots[i] getEntityNumber()] = true;

    // Fixed custom pins reserve their coordinates before rotating preset bots.
    foreach(bot in bots)
    {
        if(!isDefined(bot.mbtsCustomOrigin)) continue;
        pos = self floorAt(bot.mbtsCustomOrigin);
        if(!isDefined(pos) || !slotIsFree(pos, occupied) || self blockedByPlayer(pos, bot, moving)) continue;
        occupied[occupied.size] = pos;
        plan[plan.size] = placement(bot, pos, bot.mbtsCustomAngles);
    }

    if(isDefined(level.mbtsSlots))
    {
        count = level.mbtsSlots.size;
        rank = 0;
        foreach(bot in bots)
        {
            if(isDefined(bot.mbtsCustomOrigin)) continue;
            index = (rank + level.mbtsShift) % count;
            overflow = int(rank / count);
            rank++;
            point = level.mbtsSlots[index];
            pos = self findOpenSlot(point.origin, overflow, occupied, bot, moving);
            for(offset = 1; overflow > 0 && !isDefined(pos) && offset < count; offset++)
            {
                point = level.mbtsSlots[(index + offset) % count];
                pos = self findOpenSlot(point.origin, overflow, occupied, bot, moving);
            }
            if(!isDefined(pos)) continue;
            occupied[occupied.size] = pos;
            plan[plan.size] = placement(bot, pos, point.angles);
        }
    }

    // Remove moves that would overlap a bot whose own move was rejected.
    // Planning before teleporting also permits two bots to swap occupied slots.
    moving = [];
    foreach(entry in plan)
        moving[entry.bot getEntityNumber()] = true;
    for(pass = 0; pass < plan.size; pass++)
    {
        changed = false;
        foreach(entry in plan)
        {
            id = entry.bot getEntityNumber();
            if(!isDefined(moving[id])) continue;
            if(!self blockedByPlayer(entry.origin, entry.bot, moving)) continue;
            moving[id] = undefined;
            changed = true;
        }
        if(!changed) break;
    }
    placed = 0;
    foreach(entry in plan)
        if(isDefined(moving[entry.bot getEntityNumber()]) && entry.bot applySetupOrigin(entry.origin, entry.angles, self))
            placed++;
    if(isDefined(level.mbtsRules) && level.mbtsRules)
        foreach(bot in bots)
            if(!isDefined(moving[bot getEntityNumber()]) && bot playing())
                bot holdAsDummy();
    return placed;
}

placement(bot, origin, angles)
{
    entry = spawnStruct();
    entry.bot = bot;
    entry.origin = origin;
    entry.angles = angles;
    return entry;
}

findOpenSlot(anchor, overflow, occupied, bot, moving)
{
    // Each overflow row starts 50 units to the side. Try alternate lanes
    // if another slot, a player, or map geometry blocks that origin.
    for(attempt = 0; attempt < 12; attempt++)
    {
        offset = (50 * (overflow + int(attempt / 4)), 0, 0);
        switch(attempt % 4)
        {
            case 1: offset = (-offset[0] - 50, 0, 0); break;
            case 2: offset = (0, offset[0] + 50, 0); break;
            case 3: offset = (0, -offset[0] - 50, 0); break;
        }
        pos = self floorAt(anchor + offset);
        if(!isDefined(pos) || !slotIsFree(pos, occupied)) continue;
        if(self blockedByPlayer(pos, bot, moving)) continue;
        return pos;
    }
    return undefined;
}

floorAt(point)
{
    trace = bulletTrace(point + (0, 0, 24), point - (0, 0, 48), false, self);
    if(trace["fraction"] >= 1 || trace["normal"][2] < 0.65 || trace["surfacetype"] == "water")
        return undefined;
    pos = trace["position"] + (0, 0, 4);
    clear = bulletTrace(pos, pos + (0, 0, 68), false, self);
    if(clear["fraction"] < 1) return undefined;
    return pos;
}

slotIsFree(pos, occupied)
{
    foreach(other in occupied)
        if(distance(pos, other) < 45) return false;
    return true;
}

blockedByPlayer(pos, target, moving)
{
    foreach(player in level.players)
    {
        if(!isDefined(player) || player == target || !player playing()) continue;
        if(isDefined(moving) && isDefined(moving[player getEntityNumber()])) continue;
        if(distance(pos, player.origin) < 45) return true;
    }
    return false;
}

applySetupOrigin(pos, facing, host)
{
    self.savedOrigin = pos;
    if(!self playing()) return false;
    self setOrigin(self.savedOrigin);
    self setVelocity((0, 0, 0));

    jump = undefined;
    if(isDefined(host.pers["mbtsJumpMap"]) && host.pers["mbtsJumpMap"] == mapName())
        jump = host.pers["mbtsJumpOrigin"];
    if(!isDefined(jump)) jump = host.savedOrigin;
    if(!isDefined(jump)) jump = host.mmSavedOrigin;
    if(isDefined(jump) && distance(jump, pos) > 1)
        facing = vectorToAngles(jump - self.origin);
    self setPlayerAngles(facing);
    self holdAsDummy();
    return true;
}

holdAsDummy()
{
    if(getDvar("g_gametype") == "sd")
    {
        // Keep stock bot AI able to aim and fire while its movement is disabled.
        if(!isDefined(level.mmOldBotMovement))
        {
            level.mmOldBotMovement = getDvar("bot_AllowMovement");
            setDvar("bot_AllowMovement", "0");
            level thread restoreBotMovement();
        }
        self freezeControls(false);
    }
    else if(!isDefined(self.mbtsManualFree) || !self.mbtsManualFree)
        self freezeControls(true);
    self.mbtsFrozen = true;
    if(!isDefined(self.mbtsLookRunning))
    {
        self.mbtsLookRunning = true;
        self thread lookAroundDummy();
    }
    if(isDefined(self.mbtsHealthApplied)) return;

    baseline = 100;
    if(isDefined(self.mbtsBaseHealth)) baseline = self.mbtsBaseHealth;
    if(isDefined(self.maxhealth) && (!isDefined(self.mbtsDummyHealth) || self.maxhealth != self.mbtsDummyHealth))
        baseline = self.maxhealth;
    self.mbtsBaseHealth = baseline;
    self.mbtsDummyHealth = int(baseline * 0.3);
    if(self.mbtsDummyHealth < 1) self.mbtsDummyHealth = 1;
    self.maxhealth = self.mbtsDummyHealth;
    if(self.health > self.mbtsDummyHealth) self.health = self.mbtsDummyHealth;
    self.mbtsHealthApplied = true;
}

restoreBotMovement()
{
    level waittill("game_ended");
    if(isDefined(level.mmOldBotMovement) && level.mmOldBotMovement != "")
        setDvar("bot_AllowMovement", level.mmOldBotMovement);
    else
        setDvar("bot_AllowMovement", "1");
}

lookAroundDummy()
{
    self endon("disconnect");
    level endon("game_ended");
    while(isDefined(self.mbtsFrozen))
    {
        wait 0.3;
        if(!isDefined(self.mbtsFrozen)) break;
        if(!self playing()) continue;
        // Hold S&D bots at their chosen point without suppressing their fire input.
        if(getDvar("g_gametype") == "sd" && isDefined(self.savedOrigin)
            && (!isDefined(self.mbtsManualFree) || !self.mbtsManualFree)
            && distance(self.origin, self.savedOrigin) > 8)
        {
            self setOrigin(self.savedOrigin);
            self setVelocity((0, 0, 0));
        }
        if(!isDefined(level.mbtsHost)) continue;
        target = undefined;
        closest = 999999;
        foreach(player in level.players)
        {
            if(!isDefined(player) || player setupBot() || !player playing() || !self isOpponent(player)) continue;
            range = distance(self.origin, player.origin);
            if(range >= closest) continue;
            closest = range;
            target = player;
        }
        if(!isDefined(target)) continue;
        direction = target.origin - self.origin;
        if(abs(direction[0]) + abs(direction[1]) < 1) continue;
        angles = vectorToAngles(direction);
        self setPlayerAngles((0, angles[1], 0));
    }
    self.mbtsLookRunning = undefined;
}

activateBotRules()
{
    if(!isDefined(level.mbtsDamageOriginal))
    {
        if(!isDefined(level.callbackPlayerDamage))
        {
            self rankedMessage("Practice damage rules are unavailable");
            return false;
        }
        level.mbtsDamageOriginal = level.callbackPlayerDamage;
        level.callbackPlayerDamage = ::practiceDamage;
    }
    level.mbtsRules = true;
    level.mbtsHost = self;
    game["mbtsMap"] = mapName();
    return true;
}

practiceDamage(inflictor, attacker, damage, flags, means, weapon, point, direction, hitLocation, timeOffset, boneIndex)
{
    if(damage > 0 && isDefined(attacker) && attacker != self && isPlayer(attacker)
        && isDefined(attacker.mbtsRedirectMode) && attacker.mbtsRedirectMode != 0
        && !isDefined(attacker.mbtsInjecting) && isSniper(weapon, true))
        attacker.mbtsManualHitTime = getTime();
    if(isDefined(level.mbtsRules) && level.mbtsRules && isDefined(level.mbtsHost)
        && isDefined(attacker) && isPlayer(attacker) && attacker != self)
    {
        if(attacker setupBot()) return;
        if(level.mbtsHost eligibleSetupBot(self) && (!isSniper(weapon, false) || means == "MOD_MELEE"))
            return;
    }
    return self [[level.mbtsDamageOriginal]](inflictor, attacker, damage, flags, means, weapon, point, direction, hitLocation, timeOffset, boneIndex);
}

// Sniper assist is opt-in and only considers engine test clients.
setRedirectMode(mode)
{
    if(!self hostMayAct() || !isDefined(mode) || (mode != 0 && mode != 1 && mode != 2)) return false;
    if(mode != 0 && !self activateBotRules()) return false;
    self.mbtsRedirectMode = mode;
    self.mbtsLastOnly = false;
    self notify("mbts_assist_changed");
    setDvar("mm_ranked_mode", mode);
    if(mode != 0) self refreshBots();
    if(mode != 0 && !isDefined(self.mbtsFiringWatcher))
    {
        self.mbtsFiringWatcher = true;
        self thread watchWeaponFire();
    }
    names = strTok("OFF|Radius (250 units)|Any angle", "|");
    self rankedMessage("Sniper assist: " + names[mode]);
    return true;
}

cycleRedirectMode()
{
    mode = 0;
    if(isDefined(self.mbtsRedirectMode)) mode = self.mbtsRedirectMode;
    return self setRedirectMode((mode + 1) % 3);
}

toggleLastKillOnly()
{
    if(!self hostMayAct()) return;
    if(!isDefined(self.mbtsLastOnly)) self.mbtsLastOnly = true;
    self.mbtsLastOnly = !self.mbtsLastOnly;
    setDvar("mm_ranked_last", int(self.mbtsLastOnly));
    if(self.mbtsLastOnly) self rankedMessage("Last-kill only: ON");
    else self rankedMessage("Last-kill only: OFF");
}

cycleTargetHitbox()
{
    if(!self hostMayAct()) return;
    if(!isDefined(self.mbtsHitbox)) self.mbtsHitbox = 0;
    self.mbtsHitbox = (self.mbtsHitbox + 1) % 3;
    names = strTok("Chest Stomach Neck", " ");
    setDvar("mm_ranked_hitbox", names[self.mbtsHitbox]);
    self rankedMessage("Target hitbox: " + names[self.mbtsHitbox]);
}

// tag_flash is not guaranteed to be on the server player model. Enable this
// only for a tested model with that tag. The eye point is the default source.
setUseMuzzleTag(enabled)
{
    if(!self hostMayAct()) return;
    self.mbtsMuzzleTag = isDefined(enabled) && enabled;
}

watchWeaponFire()
{
    self endon("disconnect");
    level endon("game_ended");
    for(;;)
    {
        self waittill("weapon_fired", weapon);
        if(isDefined(self.mbtsRedirectMode) && self.mbtsRedirectMode != 0)
            self redirectSniperShot(weapon);
    }
}

isSniper(weapon, boltOnly)
{
    if(!isDefined(weapon) || weapon == "") return false;
    parts = strTok(weapon, "+");
    if(parts.size == 0) return false;
    base = parts[0];
    if(base == "ballista_mp" || base == "dsr50_mp") return true;
    return !boltOnly && (base == "as50_mp" || base == "svu_mp");
}

sameBoltWeapon(fired, held)
{
    if(!isSniper(fired, true) || !isSniper(held, true)) return false;
    firedParts = strTok(fired, "+");
    heldParts = strTok(held, "+");
    return firedParts[0] == heldParts[0];
}

shotAllowed()
{
    return self hostMayAct() && self playing() && !(self isOnGround())
        && (!isDefined(level.ingraceperiod) || !level.ingraceperiod)
        && isDefined(self.mbtsRedirectMode) && self.mbtsRedirectMode != 0;
}

lastKillEligible()
{
    if(isDefined(self.mbtsLastOnly) && !self.mbtsLastOnly) return true;
    if(getDvar("g_gametype") == "sd")
    {
        enemies = 0;
        foreach(player in level.players)
            if(isDefined(player) && player != self && player playing() && self isOpponent(player))
                enemies++;
        return enemies == 1;
    }

    limit = 0;
    if(isDefined(level.scoreLimit)) limit = level.scoreLimit;
    if(limit <= 0) limit = getDvarInt("scr_dm_scorelimit");
    if(limit < 2) return false;
    if(isDefined(self.pers["pointstowin"])) return self.pers["pointstowin"] == limit - 1;
    return isDefined(self.pers["kills"]) && self.pers["kills"] == limit - 1;
}

redirectSniperShot(weapon)
{
    if(!self shotAllowed()) return;
    held = self getCurrentWeapon();
    if(!sameBoltWeapon(weapon, held) || !self lastKillEligible()) return;
    now = getTime();
    if(isDefined(self.mbtsLastShot) && now - self.mbtsLastShot < 150) return;
    self.mbtsLastShot = now;

    eye = self getEye();
    forward = anglesToForward(self getPlayerAngles());
    aim = bulletTrace(eye, eye + forward * 30000, true, self);
    // Leave a direct hit alone. The engine still processes the stock shot.
    if(isDefined(aim["entity"]) && isPlayer(aim["entity"])) return;

    source = eye;
    if(isDefined(self.mbtsMuzzleTag) && self.mbtsMuzzleTag)
    {
        muzzle = self getTagOrigin("tag_flash");
        if(isDefined(muzzle)) source = muzzle;
    }
    self thread resolveAssistShot(held, eye, aim["position"], source, now);
}

resolveAssistShot(weapon, eye, impact, source, firedAt)
{
    self endon("disconnect");
    self endon("death");
    self endon("spawned_player");
    self endon("mbts_assist_changed");
    level endon("game_ended");
    // Let the original bullet's server damage callback settle first.
    wait 0.05;
    if(!self shotAllowed() || !sameBoltWeapon(weapon, self getCurrentWeapon()) || !self lastKillEligible()) return;
    if(isDefined(self.mbtsManualHitTime) && self.mbtsManualHitTime >= firedAt - 50) return;
    selected = self findRedirectPoint(eye, impact, source);
    if(!isDefined(selected)) return;
    // Strength changes the chance of redirecting an eligible miss, not the
    // miss distance, target validation, or obstruction checks.
    strength = getDvarInt("mm_ranked_strength");
    chance = 60;
    if(strength == 1) chance = 40;
    else if(strength == 3) chance = 75;
    if(randomInt(100) >= chance) return;
    self.mbtsInjecting = true;
    magicBullet(weapon, source, selected, self);
    self.mbtsInjecting = undefined;
}

findRedirectPoint(eye, impact, source)
{
    tag = targetTag();
    span = impact - eye;
    lengthSquared = dot(span, span);
    if(lengthSquared < 1) return undefined;
    best = 999999;
    result = undefined;

    foreach(bot in self orderedSetupBots())
    {
        if(!bot playing()) continue;
        point = bot getTagOrigin(tag);
        if(!isDefined(point)) continue;
        if(self.mbtsRedirectMode == 1)
        {
            t = dot(point - eye, span) / lengthSquared;
            if(t < 0) t = 0;
            if(t > 1) t = 1;
            cost = distance(point, eye + span * t);
            if(cost > getDvarInt("mm_ranked_radius")) continue;
        }
        else
            cost = distance(point, eye);
        if(cost >= best) continue;

        // Any-angle mode changes aim direction only. A wall or a player
        // in front of the target still blocks the added projectile.
        path = bulletTrace(source, point, true, self);
        if(!isDefined(path["entity"]) || path["entity"] != bot) continue;
        best = cost;
        result = point;
    }
    return result;
}

targetTag()
{
    if(!isDefined(self.mbtsHitbox)) return "j_spineupper";
    switch(self.mbtsHitbox)
    {
        case 1: return "j_mainroot";
        case 2: return "j_neck";
    }
    return "j_spineupper";
}

dot(a, b)
{
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
}

makeSetup(name)
{
    setup = spawnStruct();
    setup.name = name;
    setup.dummies = [];
    return setup;
}

addDummy(setup, origin, angles)
{
    point = spawnStruct();
    point.origin = origin;
    point.angles = angles;
    setup.dummies[setup.dummies.size] = point;
}

// Preset index 0 is the default recommendation for each map.
// Dummy index 0 is the preferred target. Fill targets in order.
// Placeholders are intentionally excluded at runtime.
mapPresets(map)
{
    presets = [];
    zero = (0, 0, 0);
    switch(map)
    {
        case "mp_carrier":
            setup = makeSetup("Back Plane Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Rear Deck
            addDummy(setup, zero, zero); // TODO: verify in-game - Plane Tail
            addDummy(setup, zero, zero); // TODO: verify in-game - Lower Ramp
            addDummy(setup, zero, zero); // TODO: verify in-game - Deck Lane
            presets[presets.size] = setup;
            setup = makeSetup("Top Ramp Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Bottom Ramp
            addDummy(setup, zero, zero); // TODO: verify in-game - Main Deck
            addDummy(setup, zero, zero); // TODO: verify in-game - Outer Rail
            addDummy(setup, zero, zero); // TODO: verify in-game - Aircraft Lane
            presets[presets.size] = setup;
            setup = makeSetup("Crane Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Crane Base
            addDummy(setup, zero, zero); // TODO: verify in-game - Cargo Lane
            addDummy(setup, zero, zero); // TODO: verify in-game - Deck Corner
            addDummy(setup, zero, zero); // TODO: verify in-game - Equipment Row
            presets[presets.size] = setup;
            setup = makeSetup("Front Jets Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Jet Nose
            addDummy(setup, zero, zero); // TODO: verify in-game - Between Jets
            addDummy(setup, zero, zero); // TODO: verify in-game - Forward Deck
            addDummy(setup, zero, zero); // TODO: verify in-game - Outer Walkway
            presets[presets.size] = setup;
            break;
        case "mp_vertigo":
            setup = makeSetup("Helipad Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Pad Entrance
            addDummy(setup, zero, zero); // TODO: verify in-game - Below Helipad
            addDummy(setup, zero, zero); // TODO: verify in-game - Roof Landing
            addDummy(setup, zero, zero); // TODO: verify in-game - Service Walkway
            presets[presets.size] = setup;
            setup = makeSetup("Top AC Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - AC Base
            addDummy(setup, zero, zero); // TODO: verify in-game - Roof Lane
            addDummy(setup, zero, zero); // TODO: verify in-game - Service Door
            addDummy(setup, zero, zero); // TODO: verify in-game - Roof Corner
            presets[presets.size] = setup;
            setup = makeSetup("Glass Roof Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Glass Entrance
            addDummy(setup, zero, zero); // TODO: verify in-game - Interior Floor
            addDummy(setup, zero, zero); // TODO: verify in-game - Side Walkway
            addDummy(setup, zero, zero); // TODO: verify in-game - Roof Passage
            presets[presets.size] = setup;
            setup = makeSetup("Spawn Bridge Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Bridge Landing
            addDummy(setup, zero, zero); // TODO: verify in-game - Opposite Walkway
            addDummy(setup, zero, zero); // TODO: verify in-game - Spawn Corner
            addDummy(setup, zero, zero); // TODO: verify in-game - Lower Deck
            presets[presets.size] = setup;
            break;
        case "mp_studio":
            setup = makeSetup("Top Castle Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Castle Gate
            addDummy(setup, zero, zero); // TODO: verify in-game - Main Courtyard
            addDummy(setup, zero, zero); // TODO: verify in-game - Set Wall
            addDummy(setup, zero, zero); // TODO: verify in-game - Outer Path
            presets[presets.size] = setup;
            setup = makeSetup("Wooden Tower Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Tower Base
            addDummy(setup, zero, zero); // TODO: verify in-game - Set Entrance
            addDummy(setup, zero, zero); // TODO: verify in-game - Cross Lane
            addDummy(setup, zero, zero); // TODO: verify in-game - Prop Cover
            presets[presets.size] = setup;
            setup = makeSetup("Top Saloon Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Saloon Door
            addDummy(setup, zero, zero); // TODO: verify in-game - Western Street
            addDummy(setup, zero, zero); // TODO: verify in-game - Opposite Wall
            addDummy(setup, zero, zero); // TODO: verify in-game - Side Alley
            presets[presets.size] = setup;
            setup = makeSetup("Back Barn Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Barn Entrance
            addDummy(setup, zero, zero); // TODO: verify in-game - Back Lot
            addDummy(setup, zero, zero); // TODO: verify in-game - Fence Corner
            addDummy(setup, zero, zero); // TODO: verify in-game - Side Gate
            presets[presets.size] = setup;
            break;
        case "mp_raid":
            setup = makeSetup("Pool Balcony Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Pool Deck
            addDummy(setup, zero, zero); // TODO: verify in-game - Pool Steps
            addDummy(setup, zero, zero); // TODO: verify in-game - Patio
            addDummy(setup, zero, zero); // TODO: verify in-game - Garden Lane
            presets[presets.size] = setup;
            setup = makeSetup("Basketball Wall Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Court Entrance
            addDummy(setup, zero, zero); // TODO: verify in-game - Court Center
            addDummy(setup, zero, zero); // TODO: verify in-game - Far Baseline
            addDummy(setup, zero, zero); // TODO: verify in-game - Side Wall
            presets[presets.size] = setup;
            setup = makeSetup("Kitchen Window Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Kitchen Patio
            addDummy(setup, zero, zero); // TODO: verify in-game - Middle Courtyard
            addDummy(setup, zero, zero); // TODO: verify in-game - Garden Steps
            addDummy(setup, zero, zero); // TODO: verify in-game - Doorway
            presets[presets.size] = setup;
            setup = makeSetup("Driveway Ledge Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Garage Door
            addDummy(setup, zero, zero); // TODO: verify in-game - Driveway Center
            addDummy(setup, zero, zero); // TODO: verify in-game - Car Cover
            addDummy(setup, zero, zero); // TODO: verify in-game - Street Entrance
            presets[presets.size] = setup;
            break;
        case "mp_village":
        case "mp_standoff":
            setup = makeSetup("Granny Window Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Bottom of Granny
            addDummy(setup, zero, zero); // TODO: verify in-game - Street Corner
            addDummy(setup, zero, zero); // TODO: verify in-game - Tank Lane
            addDummy(setup, zero, zero); // TODO: verify in-game - Side Door
            presets[presets.size] = setup;
            setup = makeSetup("Tank Jump Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Tank Front
            addDummy(setup, zero, zero); // TODO: verify in-game - Tank Rear
            addDummy(setup, zero, zero); // TODO: verify in-game - Gas Station Side
            addDummy(setup, zero, zero); // TODO: verify in-game - Street Cover
            presets[presets.size] = setup;
            setup = makeSetup("Market Ledge Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Market Entrance
            addDummy(setup, zero, zero); // TODO: verify in-game - Market Lane
            addDummy(setup, zero, zero); // TODO: verify in-game - Back Alley
            addDummy(setup, zero, zero); // TODO: verify in-game - Opposite Door
            presets[presets.size] = setup;
            setup = makeSetup("Hay Bales Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Barn Lane
            addDummy(setup, zero, zero); // TODO: verify in-game - Bale Cover
            addDummy(setup, zero, zero); // TODO: verify in-game - Fence Gap
            addDummy(setup, zero, zero); // TODO: verify in-game - Back Yard
            presets[presets.size] = setup;
            break;
        case "mp_hijacked":
            setup = makeSetup("Cabin Roof Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Middle Deck
            addDummy(setup, zero, zero); // TODO: verify in-game - Cabin Entrance
            addDummy(setup, zero, zero); // TODO: verify in-game - Hot Tub Side
            addDummy(setup, zero, zero); // TODO: verify in-game - Far Stairs
            presets[presets.size] = setup;
            setup = makeSetup("Bow Rail Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Bow Deck
            addDummy(setup, zero, zero); // TODO: verify in-game - Bow Stairs
            addDummy(setup, zero, zero); // TODO: verify in-game - Port Lane
            addDummy(setup, zero, zero); // TODO: verify in-game - Starboard Lane
            presets[presets.size] = setup;
            setup = makeSetup("Stern Ledge Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Aft Deck
            addDummy(setup, zero, zero); // TODO: verify in-game - Stern Stairs
            addDummy(setup, zero, zero); // TODO: verify in-game - Aft Cover
            addDummy(setup, zero, zero); // TODO: verify in-game - Cabin Door
            presets[presets.size] = setup;
            setup = makeSetup("Side Walkway Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Port Walkway
            addDummy(setup, zero, zero); // TODO: verify in-game - Side Stairs
            addDummy(setup, zero, zero); // TODO: verify in-game - Deck Turn
            addDummy(setup, zero, zero); // TODO: verify in-game - Midship Door
            presets[presets.size] = setup;
            break;
        case "mp_nuketown_2020":
            setup = makeSetup("Blue House Window Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Street Left
            addDummy(setup, zero, zero); // TODO: verify in-game - Bus Front
            addDummy(setup, zero, zero); // TODO: verify in-game - Truck Ramp
            addDummy(setup, zero, zero); // TODO: verify in-game - Opposite Driveway
            presets[presets.size] = setup;
            setup = makeSetup("Yellow House Window Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Street Right
            addDummy(setup, zero, zero); // TODO: verify in-game - Bus Rear
            addDummy(setup, zero, zero); // TODO: verify in-game - Truck Opening
            addDummy(setup, zero, zero); // TODO: verify in-game - House Entrance
            presets[presets.size] = setup;
            setup = makeSetup("Bus Jump Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Front Bumper
            addDummy(setup, zero, zero); // TODO: verify in-game - Back Bumper
            addDummy(setup, zero, zero); // TODO: verify in-game - Street Center
            addDummy(setup, zero, zero); // TODO: verify in-game - Driveway Cover
            presets[presets.size] = setup;
            setup = makeSetup("Moving Truck Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Truck Ramp
            addDummy(setup, zero, zero); // TODO: verify in-game - Street Corner
            addDummy(setup, zero, zero); // TODO: verify in-game - Bus Side
            addDummy(setup, zero, zero); // TODO: verify in-game - Garden Gate
            presets[presets.size] = setup;
            break;
        case "mp_express":
            setup = makeSetup("Train Platform Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Platform Center
            addDummy(setup, zero, zero); // TODO: verify in-game - Platform Stairs
            addDummy(setup, zero, zero); // TODO: verify in-game - Train Door
            addDummy(setup, zero, zero); // TODO: verify in-game - Far Platform
            presets[presets.size] = setup;
            setup = makeSetup("Ticket Booth Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Booth Base
            addDummy(setup, zero, zero); // TODO: verify in-game - Station Entrance
            addDummy(setup, zero, zero); // TODO: verify in-game - Concourse
            addDummy(setup, zero, zero); // TODO: verify in-game - Platform Door
            presets[presets.size] = setup;
            setup = makeSetup("Timetable Ledge Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Lobby Center
            addDummy(setup, zero, zero); // TODO: verify in-game - Ticket Lane
            addDummy(setup, zero, zero); // TODO: verify in-game - Far Lobby
            addDummy(setup, zero, zero); // TODO: verify in-game - Side Entrance
            presets[presets.size] = setup;
            setup = makeSetup("Overpass Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Bridge Stairs
            addDummy(setup, zero, zero); // TODO: verify in-game - Train Side
            addDummy(setup, zero, zero); // TODO: verify in-game - Bridge End
            addDummy(setup, zero, zero); // TODO: verify in-game - Platform Cover
            presets[presets.size] = setup;
            break;
        case "mp_slums":
            setup = makeSetup("Fountain Wall Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Fountain Base
            addDummy(setup, zero, zero); // TODO: verify in-game - Center Plaza
            addDummy(setup, zero, zero); // TODO: verify in-game - Street Entrance
            addDummy(setup, zero, zero); // TODO: verify in-game - Courtyard Cover
            presets[presets.size] = setup;
            setup = makeSetup("Blue Room Window Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Window Base
            addDummy(setup, zero, zero); // TODO: verify in-game - Blue Door
            addDummy(setup, zero, zero); // TODO: verify in-game - Center Lane
            addDummy(setup, zero, zero); // TODO: verify in-game - Side Street
            presets[presets.size] = setup;
            setup = makeSetup("Graveyard Wall Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Graveyard Gate
            addDummy(setup, zero, zero); // TODO: verify in-game - Graveyard Path
            addDummy(setup, zero, zero); // TODO: verify in-game - Back Wall
            addDummy(setup, zero, zero); // TODO: verify in-game - Lane Cover
            presets[presets.size] = setup;
            setup = makeSetup("Garage Ledge Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Garage Door
            addDummy(setup, zero, zero); // TODO: verify in-game - Garage Lane
            addDummy(setup, zero, zero); // TODO: verify in-game - Street Corner
            addDummy(setup, zero, zero); // TODO: verify in-game - Rear Entrance
            presets[presets.size] = setup;
            break;
        case "mp_socotra":
        case "mp_yemen":
            setup = makeSetup("High Balcony Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Balcony Base
            addDummy(setup, zero, zero); // TODO: verify in-game - Lower Street
            addDummy(setup, zero, zero); // TODO: verify in-game - Far Stairs
            addDummy(setup, zero, zero); // TODO: verify in-game - Side Door
            presets[presets.size] = setup;
            setup = makeSetup("Market Roof Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Market Stall
            addDummy(setup, zero, zero); // TODO: verify in-game - Market Entrance
            addDummy(setup, zero, zero); // TODO: verify in-game - Street Center
            addDummy(setup, zero, zero); // TODO: verify in-game - Back Passage
            presets[presets.size] = setup;
            setup = makeSetup("Stone Arch Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Arch Base
            addDummy(setup, zero, zero); // TODO: verify in-game - Street Bend
            addDummy(setup, zero, zero); // TODO: verify in-game - Courtyard Steps
            addDummy(setup, zero, zero); // TODO: verify in-game - Opposite Door
            presets[presets.size] = setup;
            setup = makeSetup("Cliff Walkway Setup");
            addDummy(setup, zero, zero); // TODO: verify in-game - Walkway Entrance
            addDummy(setup, zero, zero); // TODO: verify in-game - Lower Landing
            addDummy(setup, zero, zero); // TODO: verify in-game - Wall Turn
            addDummy(setup, zero, zero); // TODO: verify in-game - Far Steps
            presets[presets.size] = setup;
            break;
    }
    return presets;
}
