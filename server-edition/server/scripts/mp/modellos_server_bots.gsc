#include common_scripts\utility;

// The server entry point owns authentication, damage and spawn notifications.
init() {}

setup()
{
    if(isDefined(level.mmBots)) return;
    state = spawnStruct();
    state.sd = getDvar("g_gametype") == "sd";
    state.map = getDvar("mapname");
    state.points = lineup(state.map, state.sd);
    state.frozen = true;
    state.knives = false;
    state.nextJoin = 0;
    state.slots = [];
    state.pending = false;
    state.cancelFill = false;
    state.sdSpent = false;
    state.sdPaused = false;
    state.maxBots = 6;
    if(getDvar("mm_server_max_bots") != "")
        state.maxBots = max(0, min(17, getDvarInt("mm_server_max_bots")));
    if(state.sd) state.maxBots = 1;
    level.mmBots = state;
    if(state.sd)
    {
        level thread manageSd();
        level thread releaseMovement();
    }
    else level thread startLineup();
}

// Fill once per map. Removing a bot never causes the server to add it back.
startLineup()
{
    level endon("game_ended");
    state = level.mmBots;
    wanted = min(state.maxBots, getDvarInt("mm_server_ffa_start_bots"));
    if(wanted < 1 || !state.points.size) return;
    attempts = 0;
    while(!state.cancelFill && attempts < wanted + 3)
    {
        wait 0.75;
        if(state.cancelFill) return;
        if(!isDefined(level.players) || getTime() < state.nextJoin) continue;
        bots = roster();
        if(bots.size >= wanted) return;
        foreach(p in level.players)
        {
            if(!isDefined(p) || isBot(p) || !live(p)) continue;
            attempts++;
            requestBot();
            break;
        }
    }
}

// S&D uses the exact measured origin, including raised surfaces and ledges.
// FFA markers are floor probes in the original slot order.
lineup(map, sd)
{
    points = [];
    if(sd)
    {
        switch(map)
        {
            case "mp_raid": points[0] = (1661.9, 3918.63, 85.125); break;
            case "mp_carrier": points[0] = (-6377.36, -1047.52, -83.875); break;
            case "mp_village": points[0] = (-620.843, 600.085, 76.125); break;
            case "mp_vertigo": points[0] = (1348.26, -616.685, 104.125); break;
            case "mp_studio": points[0] = (-18.2072, 1238.51, 96.125); break;
            case "mp_turbine": points[0] = (1540.96, 2278.81, 30.125); break;
            case "mp_socotra": points[0] = (1724.17, 183.611, 121.741); break;
        }
        return points;
    }
    switch(map)
    {
        case "mp_carrier":
            points[0] = (-6270, -977, -79);
            points[1] = (-6276, -1108, -7);
            points[2] = (-6213, -1321, -79);
            break;
        case "mp_raid":
            points[0] = (1962, 3924, 0);
            points[1] = (1189, 3836, 57);
            points[2] = (829, 3918, 128);
            points[3] = (1241, 4029, 0);
            points[4] = (1608, 4423, 2);
            points[5] = (1296, 4771, 0);
            break;
        case "mp_village":
            points[0] = (-545, 564, 4);
            points[1] = (-436, 511, 2);
            points[2] = (-255, 985, 146);
            break;
        case "mp_vertigo":
            points[0] = (1327, -701, 111);
            points[1] = (1157, -686, 116);
            break;
        case "mp_studio":
            points[0] = (-9, 1250, 100);
            points[1] = (-607, 1818, -51);
            points[2] = (117, 1672, -47);
            break;
    }
    return points;
}

isBot(p)
{
    return isDefined(p) && isPlayer(p) && p isTestClient();
}

live(p)
{
    return isDefined(p) && isAlive(p) && isDefined(p.sessionstate) && p.sessionstate == "playing";
}

roster()
{
    bots = [];
    if(isDefined(level.players))
        foreach(p in level.players)
            if(isBot(p)) bots[bots.size] = p;
    return bots;
}

// Decide the opponent from actual team membership, including dead humans.
// No replacement after a death, even if the test client disconnects.
sdOpponent()
{
    side = "";
    if(!isDefined(level.players)) return "";
    foreach(p in level.players)
    {
        if(!isDefined(p) || isBot(p) || !isDefined(p.pers["team"])) continue;
        team = p.pers["team"];
        if(team != "allies" && team != "axis") continue;
        if(side != "" && side != team) return "both";
        side = team;
    }
    if(side == "allies") return "axis";
    if(side == "axis") return "allies";
    return "";
}

manageSd()
{
    level endon("game_ended");
    // Allow reconnecting clients from the previous round to register first.
    wait 1;
    for(;;)
    {
        side = sdOpponent();
        state = level.mmBots;
        if(side != "" && side != "both" && !state.sdPaused && !state.sdSpent && getTime() >= state.nextJoin)
            requestBot();
        wait 0.5;
    }
}

requestBot()
{
    state = level.mmBots;
    if(!isDefined(level.players) || (isDefined(level.gameEnded) && level.gameEnded)) return "Round unavailable";
    if(state.sd && state.sdSpent) return "One bot life per round";
    if(getTime() < state.nextJoin) return "Wait for the current bot";
    team = "autoassign";
    if(state.sd)
    {
        team = sdOpponent();
        if(team == "both") return "Both teams already have players";
        if(team == "") return "Join a team first";
    }
    bots = roster();
    if(bots.size >= state.maxBots) return "Bot limit reached";
    limit = getDvarInt("sv_maxclients");
    if(limit < 1) limit = 18;
    if(level.players.size >= limit) return "Lobby full";

    // The stock helper starts its own team/class thread and returns immediately.
    // Never allow a second request while the first client is connecting.
    state.nextJoin = getTime() + 10000;
    state.pending = true;
    state.dropPending = false;
    state.sdPaused = false;
    if(!maps\mp\bots\_bot::spawn_bot(team))
    {
        state.pending = false;
        state.nextJoin = getTime() + 3000;
        return "Bot could not join";
    }
    return "Bot joining";
}

registerBot()
{
    if(!isBot(self) || !isDefined(level.mmBots) || isDefined(self.mmBotSlot)) return;
    state = level.mmBots;
    // connected may fire before the stock roster has been updated.
    index = 0;
    while(index < state.maxBots && isDefined(state.slots[index])) index++;
    if(index >= state.maxBots || (state.pending && state.dropPending) || (state.sd && (state.sdPaused || state.sdSpent)))
    {
        self.mmBotDiscard = true;
        self thread discardAfterConnect();
        return;
    }
    self.mmBotSlot = index;
    state.slots[index] = self.msToken;
    self thread releaseSlot(index, self.msToken);
    self.mmBotFrozen = state.frozen;
    self.mmBotKnives = state.knives;
    if(state.pending)
    {
        state.pending = false;
        state.nextJoin = getTime() + 500;
    }
    if(state.sd && isDefined(game["mmServerBotMap"]) && game["mmServerBotMap"] == state.map)
        self.mmBotManual = game["mmServerBotSpot"];
}

releaseSlot(index, token)
{
    level endon("game_ended");
    self waittill("disconnect");
    if(isDefined(level.mmBots.slots[index]) && level.mmBots.slots[index] == token)
        level.mmBots.slots[index] = undefined;
}

discardAfterConnect()
{
    self endon("disconnect");
    level endon("game_ended");
    wait 0.1;
    if(isBot(self)) kick(self getEntityNumber());
}

spawnBotLife()
{
    if(!isBot(self) || !isDefined(level.mmBots) || isDefined(self.mmBotDiscard)) return;
    self registerBot();
    if(!isDefined(self.mmBotSlot)) return;
    self notify("mm_bot_new_life");
    self.mmBotKit = undefined;
    self.mmBotAnchor = undefined;
    if(level.mmBots.sd) level.mmBots.sdSpent = true;
    // Stock spawn restores the configured max health before spawned_player.
    base = 100;
    if(isDefined(level.playerMaxHealth) && level.playerMaxHealth > 0) base = level.playerMaxHealth;
    self.maxHealth = max(1, int(base * 0.30));
    if(self.health > self.maxHealth) self.health = self.maxHealth;
    self thread holdPosition();
}

holdPosition()
{
    self endon("disconnect");
    self endon("death");
    self endon("mm_bot_new_life");
    level endon("game_ended");
    wait 0.05;
    if(!live(self)) return;
    state = level.mmBots;
    if(self.mmBotKnives) self applyKnives(true);
    preferred = self.mmBotManual;
    if(!isDefined(preferred) && state.sd && state.points.size) preferred = state.points[0];
    if(!isDefined(preferred) && !state.sd && state.points.size) preferred = self autoPosition();
    if(!isDefined(preferred)) preferred = self.origin;
    self.mmBotAnchor = preferred;
    if(!occupied(preferred, self)) self moveToSpot(preferred);
    self applyFreeze();
    prematch = isDefined(level.inPrematchPeriod) && level.inPrematchPeriod;
    while(live(self))
    {
        if(prematch && !level.inPrematchPeriod)
        {
            prematch = false;
            self applyFreeze();
        }
        if(self.mmBotFrozen)
        {
            if(distance(self.origin, self.mmBotAnchor) > 8 && !occupied(self.mmBotAnchor, self))
                self moveToSpot(self.mmBotAnchor);
            self faceOpponent();
        }
        wait 0.30;
    }
}

faceOpponent()
{
    nearest = undefined;
    best = 999999;
    foreach(p in level.players)
    {
        if(!live(p) || isBot(p)) continue;
        if(level.mmBots.sd && (!isDefined(p.pers["team"]) || p.pers["team"] == self.pers["team"])) continue;
        range = distance(self.origin, p.origin);
        if(range >= best || range < 1) continue;
        nearest = p;
        best = range;
    }
    if(!isDefined(nearest)) return;
    angles = vectorToAngles(nearest.origin - self.origin);
    self setPlayerAngles((0, angles[1], 0));
}

// Only one test client is allowed in S&D, so the bot-only AI movement
// setting can hold that client while still allowing aim and fire.
applyFreeze()
{
    if(level.mmBots.sd)
    {
        if(self.mmBotFrozen)
        {
            if(!isDefined(level.mmBots.oldMovement)) level.mmBots.oldMovement = getDvar("bot_AllowMovement");
            setDvar("bot_AllowMovement", "0");
        }
        else restoreMovement();
        if(!isDefined(level.inPrematchPeriod) || !level.inPrematchPeriod) self freezeControls(false);
    }
    else if(self.mmBotFrozen || !isDefined(level.inPrematchPeriod) || !level.inPrematchPeriod)
        self freezeControls(self.mmBotFrozen);
}

restoreMovement()
{
    if(!isDefined(level.mmBots.oldMovement)) return;
    old = level.mmBots.oldMovement;
    if(old == "") old = "1";
    setDvar("bot_AllowMovement", old);
    level.mmBots.oldMovement = undefined;
}

releaseMovement()
{
    level waittill("game_ended");
    restoreMovement();
}

// Keep the normal spacing and also reject a vertical overlap on stairs.
spotConflict(pos, other)
{
    delta = pos - other;
    if(abs(delta[2]) >= 72) return false;
    return (abs(delta[0]) < 34 && abs(delta[1]) < 34) || distance(pos, other) < 45;
}

// During a synchronous reset, managed bots reserve their destinations
// instead of the places they are about to leave. Humans always block.
occupied(pos, bot)
{
    foreach(p in level.players)
    {
        if(!isDefined(p) || p == bot) continue;
        if(isDefined(p.mmBotPlanning))
        {
            if(isDefined(p.mmBotPlannedPos) && spotConflict(pos, p.mmBotPlannedPos)) return true;
            continue;
        }
        if(live(p) && spotConflict(pos, p.origin)) return true;
        if(isDefined(p.mmBotAnchor) && spotConflict(pos, p.mmBotAnchor)) return true;
    }
    return false;
}

floorPoint(anchor)
{
    check = bulletTrace(anchor + (0, 0, 24), anchor - (0, 0, 48), false, self);
    if(check["fraction"] >= 1 || check["normal"][2] < 0.65 || check["surfacetype"] == "water") return undefined;
    pos = check["position"] + (0, 0, 4);
    if(!bulletTracePassed(pos, pos + (0, 0, 68), false, self)) return undefined;
    return pos;
}

// Try the requested marker, then nearby 50-unit offsets in four directions.
// Extra clients wrap through the original order instead of stacking on slot 0.
nearby(anchor, row)
{
    if(row == 0)
    {
        pos = self floorPoint(anchor);
        if(isDefined(pos) && !occupied(pos, self)) return pos;
    }
    for(step = 0; step < 12; step++)
    {
        reach = 50 * (max(1, row) + int(step / 4));
        offset = (reach, 0, 0);
        switch(step % 4)
        {
            case 1: offset = (-reach, 0, 0); break;
            case 2: offset = (0, reach, 0); break;
            case 3: offset = (0, -reach, 0); break;
        }
        if(!bulletTracePassed(anchor + (0, 0, 24), anchor + offset + (0, 0, 24), false, self)) continue;
        pos = self floorPoint(anchor + offset);
        if(isDefined(pos) && !occupied(pos, self)) return pos;
    }
    return undefined;
}

autoPosition()
{
    points = level.mmBots.points;
    if(!points.size) return undefined;
    row = int(self.mmBotSlot / points.size);
    for(i = 0; i < points.size; i++)
    {
        index = (self.mmBotSlot + i) % points.size;
        pos = self nearby(points[index], row);
        if(isDefined(pos)) return pos;
    }
    return undefined;
}

crosshairPoint()
{
    if(!live(self)) return undefined;
    eye = self getEye();
    aim = anglesToForward(self getPlayerAngles());
    ray = bulletTrace(eye, eye + (aim[0] * 10000, aim[1] * 10000, aim[2] * 10000), false, self);
    if(ray["fraction"] >= 1 || ray["normal"][2] < 0.65 || ray["surfacetype"] == "water") return undefined;
    return self floorPoint(ray["position"]);
}

moveToSpot(pos)
{
    self setOrigin(pos);
    self setVelocity((0, 0, 0));
}

setManualSpot(pos)
{
    self.mmBotManual = pos;
    self.mmBotAnchor = pos;
    if(level.mmBots.sd)
    {
        game["mmServerBotMap"] = level.mmBots.map;
        game["mmServerBotSpot"] = pos;
    }
    self.mmBotFrozen = true;
    self moveToSpot(pos);
    self applyFreeze();
    self faceOpponent();
}

moveBots(target)
{
    point = self crosshairPoint();
    if(!isDefined(point)) return "Aim at solid ground";
    if(isDefined(target))
    {
        if(!isBot(target) || !live(target)) return "Select a live bot";
        if(occupied(point, target)) return "Spot blocked";
        target setManualSpot(point);
        syncFreezeState();
        return "Bot moved";
    }
    bots = roster();
    moved = 0;
    foreach(bot in bots)
    {
        if(!live(bot) || !isDefined(bot.mmBotSlot)) continue;
        pos = bot nearby(point, int((moved + 3) / 4));
        if(!isDefined(pos)) continue;
        bot setManualSpot(pos);
        moved++;
    }
    if(!moved) return "No live bot or spot blocked";
    syncFreezeState();
    return "Bots moved  " + moved;
}

// A mixed lineup is not fully held. The next group toggle should hold it.
syncFreezeState()
{
    bots = roster();
    found = false;
    foreach(bot in bots)
    {
        if(!isDefined(bot.mmBotSlot)) continue;
        found = true;
        if(!bot.mmBotFrozen)
        {
            level.mmBots.frozen = false;
            return;
        }
    }
    if(found) level.mmBots.frozen = true;
}

applyKnives(enabled)
{
    self.mmBotKnives = enabled;
    if(!live(self)) return;
    if(enabled)
    {
        if(isDefined(self.mmBotKit)) return;
        kit = [];
        self.mmBotHeld = self getCurrentWeapon();
        guns = self getWeaponsList();
        foreach(gun in guns)
        {
            item = spawnStruct();
            item.gun = gun;
            item.clip = self getWeaponAmmoClip(gun);
            item.stock = self getWeaponAmmoStock(gun);
            kit[kit.size] = item;
        }
        if(!kit.size) return;
        self.mmBotKit = kit;
        self takeAllWeapons();
        self giveWeapon("knife_mp");
        self switchToWeapon("knife_mp");
        return;
    }
    if(!isDefined(self.mmBotKit)) return;
    self takeWeapon("knife_mp");
    foreach(item in self.mmBotKit)
    {
        self giveWeapon(item.gun);
        self setWeaponAmmoClip(item.gun, item.clip);
        self setWeaponAmmoStock(item.gun, item.stock);
    }
    if(isDefined(self.mmBotHeld) && self hasWeapon(self.mmBotHeld)) self switchToWeapon(self.mmBotHeld);
    self.mmBotKit = undefined;
}

setFrozen(frozen)
{
    self.mmBotFrozen = frozen;
    if(!live(self)) return;
    if(frozen && !isDefined(self.mmBotAnchor)) self.mmBotAnchor = self.origin;
    self applyFreeze();
}

removeBots(target)
{
    state = level.mmBots;
    state.cancelFill = true;
    if(!isDefined(target) && state.pending) state.dropPending = true;
    if(state.sd)
    {
        state.sdPaused = true;
        restoreMovement();
        game["mmServerBotMap"] = undefined;
        game["mmServerBotSpot"] = undefined;
    }
    bots = roster();
    foreach(bot in bots)
        if(isBot(bot) && (!isDefined(target) || target == bot)) kick(bot getEntityNumber());
}

// Called synchronously by the authenticated server command router.
// A missing or stale target must never become a group operation.
serverAction(action, target)
{
    if(!isDefined(level.mmBots) || (isDefined(level.gameEnded) && level.gameEnded)) return;
    state = level.mmBots;
    if(action == "resetbots" || action == "holdbots" || action == "player_move" || action == "player_freeze" || action == "player_unfreeze")
    {
        if(!self scripts\mp\modellos_server::hasVip()) return;
    }
    else if(!self scripts\mp\modellos_server::authorized()) return;
    if(action == "resetbots" || action == "botshere" || action == "botsHere" || action == "player_move" || action == "holdbots" || action == "freeze" || action == "unfreeze" || action == "player_freeze" || action == "player_unfreeze")
    {
        if(!self canAdjustLineup(action)) return;
    }
    switch(action)
    {
        case "resetbots":
            self feedback(action, resetLineup());
            return;
        case "holdbots":
            state.frozen = !state.frozen;
            bots = roster();
            foreach(bot in bots)
            {
                if(!isDefined(bot.mmBotSlot)) continue;
                if(state.frozen && live(bot)) bot.mmBotAnchor = bot.origin;
                bot setFrozen(state.frozen);
                if(state.frozen && live(bot)) bot faceOpponent();
            }
            if(state.frozen) self feedback(action, "Frozen  /  Facing nearest player");
            else self feedback(action, "Bots released");
            return;
        case "bot":
            self feedback(action, requestBot());
            return;
        case "botsHere":
        case "botshere":
            self feedback(action, self moveBots(undefined));
            return;
        case "kickbots":
            removeBots(undefined);
            self feedback(action, "Bots removed");
            return;
        case "knives":
            state.knives = !state.knives;
            bots = roster();
            foreach(bot in bots) bot applyKnives(state.knives);
            if(state.knives) self feedback(action, "Knives only");
            else self feedback(action, "Bot loadouts restored");
            return;
        case "freeze":
        case "unfreeze":
            state.frozen = action == "freeze";
            bots = roster();
            foreach(bot in bots) bot setFrozen(state.frozen);
            if(state.frozen) self feedback(action, "Bots frozen");
            else self feedback(action, "Bots unfrozen");
            return;
    }
    if(!isBot(target) || !isDefined(target.mmBotSlot))
    {
        self feedback(action, "Bot unavailable");
        return;
    }
    switch(action)
    {
        case "player_freeze":
            target setFrozen(true);
            syncFreezeState();
            self feedback(action, "Bot frozen");
            break;
        case "player_unfreeze":
            target setFrozen(false);
            syncFreezeState();
            self feedback(action, "Bot unfrozen");
            break;
        case "player_move":
            self feedback(action, self moveBots(target));
            break;
        case "player_knives":
            target applyKnives(true);
            self feedback(action, "Knives only");
            break;
        case "player_restore":
            target applyKnives(false);
            self feedback(action, "Bot loadout restored");
            break;
        case "player_remove":
            removeBots(target);
            self feedback(action, "Bot removed");
            break;
    }
}

feedback(action, message)
{
    if(action.size > 7 && getSubStr(action, 0, 7) == "player_") self setClientDvar("mm_player_status", message);
    else self setClientDvar("mm_bot_status", message);
    self scripts\mp\modellos_server::notice(message);
}

canAdjustLineup(action)
{
    now = getTime();
    if(isDefined(self.msNextLineup) && now < self.msNextLineup) return false;
    if(isDefined(level.mmBots.nextEdit) && now < level.mmBots.nextEdit) return false;
    self.msNextLineup = now + 1000;
    level.mmBots.nextEdit = now + 400;
    if(action == "resetbots")
    {
        self.msNextLineup = now + 3000;
        level.mmBots.nextEdit = now + 2000;
    }
    return true;
}

// Reset assignments without removing or respawning a client. Never spend
// another S&D life. Old manual spots must not reserve a default slot.
resetLineup()
{
    state = level.mmBots;
    if(!state.points.size) return "No map spots here";
    bots = roster();
    // Do not yield between planning and commit. This permits bot A and B
    // to exchange places, but never sends A into B if B cannot move.
    if(!state.sd)
    {
        foreach(bot in bots)
        {
            if(!isDefined(bot.mmBotSlot)) continue;
            bot.mmBotPlanning = true;
            bot.mmBotPlannedPos = undefined;
        }
        failed = false;
        foreach(bot in bots)
        {
            if(!isDefined(bot.mmBotPlanning) || !live(bot)) continue;
            pos = bot autoPosition();
            if(!isDefined(pos) || occupied(pos, bot))
            {
                failed = true;
                break;
            }
            bot.mmBotPlannedPos = pos;
        }
        foreach(bot in bots)
        {
            bot.mmBotPlanning = undefined;
            if(failed) bot.mmBotPlannedPos = undefined;
        }
        if(failed) return "Spot blocked  /  Lineup unchanged";
    }
    state.frozen = true;
    game["mmServerBotMap"] = undefined;
    game["mmServerBotSpot"] = undefined;
    foreach(bot in bots)
    {
        if(!isDefined(bot.mmBotSlot)) continue;
        bot.mmBotManual = undefined;
        bot.mmBotAnchor = undefined;
        bot.mmBotFrozen = true;
    }
    count = 0;
    blocked = 0;
    foreach(bot in bots)
    {
        if(!isDefined(bot.mmBotSlot) || !live(bot)) continue;
        if(state.sd) pos = state.points[0];
        else pos = bot.mmBotPlannedPos;
        bot.mmBotPlannedPos = undefined;
        if(state.sd && occupied(pos, bot))
        {
            blocked++;
            // The hold loop retries the exact S&D spot once clear.
            bot.mmBotAnchor = pos;
        }
        else
        {
            bot.mmBotAnchor = pos;
            bot moveToSpot(pos);
            count++;
        }
        bot applyFreeze();
        bot faceOpponent();
    }
    if(blocked) return "Spot blocked  /  Reset " + count;
    if(!count) return "Defaults on next spawn";
    return "Bot spots reset  " + count;
}
