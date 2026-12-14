init() {}

setup()
{
    if(isDefined(level.msDamage)) return;
    level.msDamage = level.callbackPlayerDamage;
    level.callbackPlayerDamage = ::damage;
    level.msPriorDamageRule = level.onPlayerDamage;
    level.onPlayerDamage = ::practiceDamage;
}

damage(inflictor, attacker, amount, flags, means, gun, point, dir, location, offset, bone)
{
    if(isDefined(attacker) && isPlayer(attacker) && attacker != self)
    {
        if(attacker isTestClient()) return;
        if(!self isTestClient() && isDefined(self.msShieldUntil) && getTime() < self.msShieldUntil) return;
        if(isDefined(attacker.msAddedUntil) && getTime() <= attacker.msAddedUntil && sniper(gun, true))
        {
            if(!isDefined(attacker.msTarget) || self != attacker.msTarget || !self isTestClient()) return;
        }
        else if(amount > 0 && sniper(gun, true)) attacker.msDirectAt = getTime();
        if(self isTestClient() && (!sniper(gun, false) || means == "MOD_MELEE")) return;
    }
    return self [[level.msDamage]](inflictor, attacker, amount, flags, means, gun, point, dir, location, offset, bone);
}

connectPlayer()
{
    self.msAssist = false;
    if(!isDefined(self.pers["msRadius"])) self.pers["msRadius"] = 250;
    if(!isDefined(self.pers["msStrength"])) self.pers["msStrength"] = 2;
    self publish();
    self thread listen();
}

publish()
{
    self setClientDvar("mm_ranked_mode", int(self.msAssist));
    self setClientDvar("mm_ranked_radius", self.pers["msRadius"]);
    self setClientDvar("mm_ranked_strength", self.pers["msStrength"]);
}

configure(action)
{
    if(getDvarInt("mm_server_assist") != 1 || !self scripts\mp\modellos_server::hasVip()) return;
    switch(action)
    {
        case "ranked_mode_0": self.msAssist = false; break;
        case "ranked_mode_1": self.msAssist = true; break;
        case "ranked_radius_100": self.pers["msRadius"] = 100; break;
        case "ranked_radius_250": self.pers["msRadius"] = 250; break;
        case "ranked_radius_500": self.pers["msRadius"] = 500; break;
        case "ranked_strength_1": self.pers["msStrength"] = 1; break;
        case "ranked_strength_2": self.pers["msStrength"] = 2; break;
        case "ranked_strength_3": self.pers["msStrength"] = 3; break;
        case "ranked_reset":
            self.pers["msStrength"] = 2;
            self.pers["msRadius"] = 250;
            break;
        default:
            parts = strTok(action, "_");
            if(parts.size != 4 || parts[1] != "prefs") return;
            if(parts[2] != "1" && parts[2] != "2" && parts[2] != "3") return;
            if(parts[3] != "100" && parts[3] != "250" && parts[3] != "500") return;
            self.pers["msStrength"] = int(parts[2]);
            self.pers["msRadius"] = int(parts[3]);
            break;
    }
    self notify("ms_cancel_shot");
    self publish();
}

sniper(gun, bolt)
{
    if(!isDefined(gun) || gun == "") return false;
    parts = strTok(gun, "+");
    if(!parts.size) return false;
    return parts[0] == "ballista_mp" || parts[0] == "dsr50_mp"
        || (!bolt && (parts[0] == "svu_mp" || parts[0] == "as50_mp"));
}

allowed(gun)
{
    if(!self.msAssist || getDvarInt("mm_server_assist") != 1 || self isTestClient()) return false;
    if(!self scripts\mp\modellos_server::hasVip()) return false;
    if(!isAlive(self) || self.sessionstate != "playing" || self isOnGround()) return false;
    if(isDefined(self.msFrozen) || (isDefined(level.inGracePeriod) && level.inGracePeriod)) return false;
    if((isDefined(level.gameEnded) && level.gameEnded) || (isDefined(level.intermission) && level.intermission)) return false;
    held = self getCurrentWeapon();
    if(!sniper(gun, true) || !sniper(held, true)) return false;
    a = strTok(gun, "+");
    b = strTok(held, "+");
    return a[0] == b[0];
}

listen()
{
    self endon("disconnect");
    level endon("game_ended");
    for(;;)
    {
        self waittill("weapon_fired", gun);
        if(!self allowed(gun)) continue;
        now = getTime();
        if(isDefined(self.msFireAt) && now - self.msFireAt < 200) continue;
        self.msFireAt = now;
        eye = self getEye();
        aim = bulletTrace(eye, eye + anglesToForward(self getPlayerAngles()) * 30000, true, self);
        if(isDefined(aim["entity"]) && isPlayer(aim["entity"])) continue;
        self thread resolve(self getCurrentWeapon(), eye, aim["position"], now);
    }
}

resolve(gun, eye, impact, now)
{
    self endon("disconnect");
    self endon("death");
    self endon("spawned_player");
    self endon("ms_cancel_shot");
    level endon("game_ended");
    wait 0.05;
    if(!self allowed(gun) || !isDefined(impact)) return;
    if(isDefined(self.msDirectAt) && self.msDirectAt >= now - 50) return;
    span = impact - eye;
    len2 = dot(span, span);
    if(len2 < 1) return;
    closest = self.pers["msRadius"];
    target = undefined;
    foreach(bot in level.players)
    {
        if(!isDefined(bot) || !bot isTestClient() || !isDefined(bot.mmBotSlot)) continue;
        if(!isAlive(bot) || bot.sessionstate != "playing") continue;
        if(level.msSD && (!isDefined(bot.pers["team"]) || !isDefined(self.pers["team"]) || self.pers["team"] == bot.pers["team"])) continue;
        point = bot getTagOrigin("j_spineupper");
        if(!isDefined(point)) continue;
        t = dot(point - eye, span) / len2;
        if(t <= 0) continue;
        if(t > 1) t = 1;
        miss = distance(point, eye + span * t);
        if(miss > closest) continue;
        path = bulletTrace(eye, point, true, self);
        if(!isDefined(path["entity"]) || path["entity"] != bot) continue;
        closest = miss;
        target = bot;
        finish = point;
    }
    if(!isDefined(target)) return;
    chance = 60;
    if(self.pers["msStrength"] == 1) chance = 40;
    if(self.pers["msStrength"] == 3) chance = 75;
    if(randomInt(100) >= chance) return;
    self.msTarget = target;
    self.msAddedUntil = getTime() + 100;
    magicBullet(gun, eye, finish, self);
}

dot(a, b)
{
    return a[0]*b[0] + a[1]*b[1] + a[2]*b[2];
}

// Predict only match-ending FFA awards. A standard one-point kill must
// still advance the shooter to last. Never gate self/world damage here.
protectLast(attacker, means)
{
    if(!isDefined(game["msLastOnly"]) || !game["msLastOnly"]) return false;
    if(!level.msSD)
    {
        if(!isDefined(level.scoreLimit) || level.scoreLimit < 1) return false;
        score = 0;
        if(isDefined(attacker.pers["pointstowin"])) score = attacker.pers["pointstowin"];
        if(score == level.scoreLimit - 1) return false;
        award = 1;
        if(isDefined(level.teamScorePerKill)) award = level.teamScorePerKill;
        if(means == "MOD_HEAD_SHOT" && isDefined(level.teamScorePerHeadshot))
            award += level.teamScorePerHeadshot;
        return score + award >= level.scoreLimit;
    }
    if(!isDefined(self.pers["team"]) || !isDefined(attacker.pers["team"])) return false;
    side = attacker.pers["team"];
    if(self.pers["team"] == side) return false;
    // A human's first death is not an elimination. Bots get only one life.
    if(!self isTestClient() && isDefined(self.pers["lives"]))
    {
        spare = 0;
        if(isDefined(level.takeLivesOnDeath) && level.takeLivesOnDeath) spare = 1;
        if(self.pers["lives"] > spare) return false;
    }
    foreach(p in level.players)
    {
        if(!isDefined(p) || p == self || !isDefined(p.pers["team"]) || p.pers["team"] != self.pers["team"]) continue;
        if(isAlive(p) && p.sessionstate == "playing") return false;
    }
    // Defenders still have to defuse after eliminating the attackers.
    if(isDefined(level.bombPlanted) && level.bombPlanted && isDefined(game["defenders"]) && side == game["defenders"]) return false;
    limit = level.scoreLimit;
    if(isDefined(level.roundWinLimit) && level.roundWinLimit > 0) limit = level.roundWinLimit;
    if(!isDefined(limit) || limit < 1) return false;
    wins = 0;
    if(isDefined(game["teamScores"]) && isDefined(game["teamScores"][side])) wins = game["teamScores"][side];
    if(isDefined(game["roundswon"]) && isDefined(game["roundswon"][side])) wins = max(wins, game["roundswon"][side]);
    return wins < limit - 1;
}

// Stock resolves ownership, damage multipliers and headshot bonuses before
// this hook. Keep any previously installed gametype rule in the chain.
practiceDamage(inflictor, attacker, amount, flags, means, gun, point, dir, location, offset)
{
    if(isDefined(level.msPriorDamageRule) && level.msPriorDamageRule != maps\mp\gametypes\_globallogic::blank)
    {
        prior = self [[level.msPriorDamageRule]](inflictor, attacker, amount, flags, means, gun, point, dir, location, offset);
        if(isDefined(prior)) amount = prior;
    }
    if(!isDefined(attacker) || !isPlayer(attacker) || attacker == self) return amount;
    // Recheck after stock resolves a vehicle or projectile to its owner.
    if(self isTestClient() && (!sniper(gun, false) || means == "MOD_MELEE")) return 0;
    return self guardedAmount(attacker, amount, means);
}

guardedAmount(attacker, amount, means)
{
    if(attacker isTestClient() || amount <= 0) return 0;
    if(!self isTestClient())
    {
        if(isDefined(self.msShieldUntil) && getTime() < self.msShieldUntil) return 0;
        if(isDefined(attacker.msShieldUntil)) attacker scripts\mp\modellos_server::clearShield();
    }
    if(!isDefined(self.health)) return amount;
    forced = isDefined(level.onlyHeadshots) && level.onlyHeadshots && means == "MOD_HEAD_SHOT";
    if(!forced && amount < self.health) return amount;
    if(!self protectLast(attacker, means)) return amount;
    if(!isDefined(attacker.msLastHint) || getTime() >= attacker.msLastHint)
    {
        attacker.msLastHint = getTime() + 3500;
        attacker scripts\mp\modellos_server::notice("Last Only  /  Reach match point first");
    }
    if(forced || self.health <= 1) return 0;
    return self.health - 1;
}
