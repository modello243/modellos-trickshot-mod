// Modellos | T6 multiplayer | final map ballot
// Stock runs postround callbacks synchronously, including the final killcam.
// Appending our callback keeps the original killcam, score and exit code intact.
init()
{
    if(!isDedicated() || !getDvarInt("mm_server_enable") || !getDvarInt("mm_server_vote_enable")) return;
    if(isDefined(level.mmvRegistered)) return;
    level.mmvRegistered = true;
    level thread mmvRegister();
}

mmvRegister()
{
    // The two built-in events are registered together in _globallogic.
    // Do not listen for game_ended here. It fires before the final replay.
    for(i = 0; i < 300; i++)
    {
        wait 0.1;
        if(!isDefined(level.postRoundEvents) || level.postRoundEvents.size < 2) continue;
        maps\mp\gametypes\_globallogic_utils::registerPostRoundEvent(::mmvAfterRound);
        return;
    }
    logPrint("Modellos vote skipped - no stock postround queue\n");
}

mmvAfterRound()
{
    if(isDefined(level.mmvDone) || !getDvarInt("mm_server_enable") || !getDvarInt("mm_server_vote_enable")) return;
    mode = getDvar("g_gametype");
    if(mode != "dm" && mode != "sd") return;
    if(!maps\mp\_utility::isOneRound() && !maps\mp\_utility::wasLastRound()) return;
    level.mmvDone = true;

    humanCount = 0;
    foreach(player in level.players)
        if(mmvHuman(player)) humanCount++;
    if(!humanCount) return; // An idle server keeps its normal rotation.

    state = spawnStruct();
    state.cards = mmvDraw(mode, getDvar("mapname"));
    if(state.cards.size != 3) return;
    state.hud = [];
    state.panels = [];
    state.counters = [];
    state.active = true;
    seconds = getDvarInt("mm_server_vote_seconds");
    if(seconds < 8 || seconds > 45) seconds = 20;
    state.untilTime = getTime() + seconds * 1000;
    mmvBoard(state, mode, seconds);
    level thread mmvChat(state);

    // Recount from the current roster. No stale votes survive a disconnect.
    for(frame = 0; frame < seconds * 20 && getTime() < state.untilTime; frame++)
    {
        if(frame % 4 == 0)
        {
            totals = mmvCount(state, true);
            if(totals.humans == 0) break;
        }
        wait 0.05;
    }

    state.active = false;
    level notify("mmv_closed");
    totals = mmvCount(state, false);
    if(totals.humans > 0)
    {
        pick = mmvWinner(totals.votes);
        card = state.cards[pick];
        // Only a constant config and a map ID from the deck enter the queue.
        // Leave the operator's sv_maprotation fallback in place.
        cfg = "mm_dm.cfg";
        if(mode == "sd") cfg = "mm_sd.cfg";
        setDvar("sv_maprotationcurrent", "execgts " + cfg + " map " + card.mapId);
        logPrint("Modellos vote " + mode + " " + card.mapId + " votes " + totals.votes[pick] + "\n");
        state.title setText("NEXT MAP   /   " + card.title);
        state.timer.alpha = 0;
        state.help setText("Voting closed");
        foreach(key in getArrayKeys(state.panels))
        {
            panel = state.panels[key];
            if(isDefined(panel.cursor)) panel.cursor.alpha = 0;
            if(isDefined(panel.tag)) panel.tag.alpha = 0;
        }
        mmvBox(state, 0, mmvY(pick), 326, 30, (0.07, 0.46, 0.46), 0.95, 91);
        wait 3;
    }
    foreach(key in getArrayKeys(state.panels)) mmvDropPanel(state.panels[key]);
    foreach(player in level.players)
    {
        if(!mmvHuman(player) || !isDefined(player.mmvPanel)) continue;
        player.mmvPanel = undefined;
        player freezeControlsAllowLook(false);
        player freezeControls(true); // Return to the stock end-of-round freeze.
        player setClientUIVisibilityFlag("hud_visible", 0);
    }
    foreach(element in state.hud)
        if(isDefined(element)) element destroy();
}

mmvHuman(player)
{
    if(!isDefined(player) || !isPlayer(player) || player isTestClient()) return false;
    return !isDefined(player.pers["isBot"]) || !player.pers["isBot"];
}

mmvCard(id, title)
{
    card = spawnStruct();
    card.mapId = id;
    card.title = title;
    return card;
}

mmvDraw(mode, current)
{
    pool = [];
    pool[0] = mmvCard("mp_carrier", "Carrier");
    pool[1] = mmvCard("mp_raid", "Raid");
    pool[2] = mmvCard("mp_vertigo", "Vertigo");
    pool[3] = mmvCard("mp_studio", "Studio");
    pool[4] = mmvCard("mp_village", "Standoff");
    if(mode == "sd")
    {
        pool[5] = mmvCard("mp_turbine", "Turbine");
        pool[6] = mmvCard("mp_socotra", "Yemen");
    }
    if(current == "mp_standoff") current = "mp_village";
    if(current == "mp_yemen") current = "mp_socotra";
    deck = [];
    for(i = 0; i < pool.size; i++)
        if(pool[i].mapId != current) deck[deck.size] = pool[i];

    // Partial Fisher-Yates, with exactly one random draw per card.
    cards = [];
    for(i = 0; i < 3 && i < deck.size; i++)
    {
        pick = i + randomInt(deck.size - i);
        cards[i] = deck[pick];
        deck[pick] = deck[i];
    }
    return cards;
}

// All zero is a three-way tie. Restrict every draw to the leaders.
mmvWinner(votes)
{
    top = -1;
    leaders = [];
    for(i = 0; i < 3; i++)
    {
        if(votes[i] > top)
        {
            leaders = [];
            top = votes[i];
        }
        if(votes[i] == top) leaders[leaders.size] = i;
    }
    return leaders[randomInt(leaders.size)];
}

mmvCount(state, enroll)
{
    result = spawnStruct();
    result.humans = 0;
    result.votes = [];
    for(i = 0; i < 3; i++) result.votes[i] = 0;
    foreach(player in level.players)
    {
        if(!mmvHuman(player)) continue;
        result.humans++;
        if(!isDefined(player.mmvPanel) && enroll) player mmvEnroll(state);
        if(!isDefined(player.mmvPanel)) continue;
        choice = player.mmvPanel.choice;
        if(choice >= 0 && choice < 3) result.votes[choice]++;
    }
    for(i = 0; i < 3; i++)
        if(state.counters[i].mmvCount != result.votes[i])
        {
            state.counters[i].mmvCount = result.votes[i];
            state.counters[i] setValue(result.votes[i]);
        }
    return result;
}

mmvDropPanel(panel)
{
    if(isDefined(panel.cursor)) panel.cursor destroy();
    if(isDefined(panel.tag)) panel.tag destroy();
}

mmvEnroll(state)
{
    slot = self getEntityNumber();
    if(isDefined(state.panels[slot])) mmvDropPanel(state.panels[slot]);
    panel = spawnStruct();
    panel.choice = -1;
    panel.focus = 0;
    state.panels[slot] = panel;
    self.mmvPanel = panel;
    self setClientUIVisibilityFlag("hud_visible", 1);
    self freezeControlsAllowLook(true);
    panel.cursor = newClientHudElem(self);
    mmvLayout(panel.cursor, 0, mmvY(0), 92, (0.38, 0.15, 0.72), 0.88);
    panel.cursor setShader("white", 326, 30);
    panel.tag = newClientHudElem(self);
    mmvLayout(panel.tag, 63, mmvY(0), 95, (0.35, 1, 0.96), 0);
    panel.tag.font = "objective";
    panel.tag.fontScale = 1.1;
    panel.tag setText("YOUR VOTE");
    self notifyOnPlayerCommand("mmv_down", "+attack");
    self notifyOnPlayerCommand("mmv_pick", "+gostand");
    self thread mmvCommand(state, "mmv_down");
    self thread mmvCommand(state, "mmv_pick");
    self thread mmvAim(state);
}

mmvCommand(state, eventName)
{
    self endon("disconnect");
    level endon("mmv_closed");
    for(;;)
    {
        self waittill(eventName);
        if(!state.active || getTime() >= state.untilTime) return;
        if(eventName == "mmv_pick") self mmvChoose(self.mmvPanel.focus);
        else self mmvFocus(1);
    }
}

mmvAim(state)
{
    self endon("disconnect");
    level endon("mmv_closed");
    held = self adsButtonPressed();
    while(state.active && getTime() < state.untilTime)
    {
        down = self adsButtonPressed();
        if(down && !held) self mmvFocus(2);
        held = down;
        wait 0.05;
    }
}

mmvFocus(step)
{
    panel = self.mmvPanel;
    panel.focus = (panel.focus + step) % 3;
    panel.cursor.y = mmvY(panel.focus);
}

mmvChoose(index)
{
    panel = self.mmvPanel;
    panel.choice = index;
    panel.focus = index;
    panel.cursor.y = mmvY(index);
    panel.tag.y = mmvY(index);
    panel.tag.alpha = 1;
}

mmvChat(state)
{
    level endon("mmv_closed");
    for(;;)
    {
        level waittill("say", message, player);
        if(!state.active || getTime() >= state.untilTime) return;
        if(!mmvHuman(player) || !isDefined(message) || message == "") continue;
        // Some T6 chat messages have one leading control byte.
        if(message[0] != "!") message = getSubStr(message, 1);
        message = toLower(message);
        if(message == "!vote 1") choice = 0;
        else if(message == "!vote 2") choice = 1;
        else if(message == "!vote 3") choice = 2;
        else continue;
        if(!isDefined(player.mmvPanel)) player mmvEnroll(state);
        player mmvChoose(choice);
    }
}

mmvY(index)
{
    return -28 + index * 34;
}

mmvLayout(element, x, y, layer, color, opacity)
{
    element.horzAlign = "center";
    element.vertAlign = "middle";
    element.alignX = "center";
    element.alignY = "middle";
    element.x = x;
    element.y = y;
    element.color = color;
    element.alpha = opacity;
    element.foreground = true;
    element.archived = false;
    element.hideWhenDead = false;
    element.hideWhenInMenu = true;
    element.sort = layer;
}

mmvBox(state, x, y, width, height, color, opacity, layer)
{
    element = newHudElem();
    mmvLayout(element, x, y, layer, color, opacity);
    element setShader("white", width, height);
    state.hud[state.hud.size] = element;
}

mmvText(state, x, y, align, value, scale, color)
{
    element = newHudElem();
    mmvLayout(element, x, y, 94, color, 1);
    element.alignX = align;
    element.font = "objective";
    element.fontScale = scale;
    if(isDefined(value)) element setText(value);
    state.hud[state.hud.size] = element;
    return element;
}

mmvBoard(state, mode, seconds)
{
    aqua = (0.35, 1, 0.96);
    white = (0.97, 0.97, 1);
    mmvBox(state, 0, 0, 348, 194, (0.04, 0.03, 0.105), 0.95, 88);
    mmvBox(state, 0, -72, 348, 50, (0.19, 0.085, 0.37), 0.98, 89);
    mmvBox(state, -172, -72, 4, 50, aqua, 1, 90);
    modeName = "FREE FOR ALL";
    if(mode == "sd") modeName = "SEARCH & DESTROY";
    mmvText(state, -152, -82, "left", "MODELLOS   /   " + modeName, 1, aqua);
    state.title = mmvText(state, -152, -62, "left", "Vote for the next map", 1.6, white);
    state.timer = mmvText(state, 148, -67, "right", undefined, 1.4, aqua);
    state.timer setTimer(seconds);
    for(i = 0; i < 3; i++)
    {
        mmvText(state, -150, mmvY(i), "left", (i + 1) + "     " + state.cards[i].title, 1.4, white);
        counter = mmvText(state, 146, mmvY(i), "right", undefined, 1.45, aqua);
        counter.mmvCount = 0;
        counter setValue(0);
        state.counters[i] = counter;
    }
    state.help = mmvText(state, 0, 69, "center", "Aim / Fire to browse     Jump to vote", 1.1, white);
    mmvText(state, 0, 85, "center", "Chat    !vote 1      !vote 2      !vote 3", 1, aqua);
}
