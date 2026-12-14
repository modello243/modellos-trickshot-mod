// Lightweight offline checks. Evaluate selected real GSC function bodies with
// JavaScript mocks for engine calls. This does not emulate the T6 VM.
const fs = require("fs"), path = require("path"), assert = require("node:assert/strict");
const mp = path.resolve(__dirname, "../server/scripts/mp");
function body(script, name) {
  const source = fs.readFileSync(path.join(mp, "modellos_server"+script+".gsc"),"utf8").replace(/\r/g,"");
  const chunk = source.match(new RegExp("^"+name+"\\([^\\n]*\\)\\n\\{\\n([\\s\\S]+?)\\n\\}","m"));
  assert(chunk,name);
  return chunk[1].replace(/\.size\b/g,".length")
    .replace(/state\.counters\[i\] setValue\(/g,"state.counters[i].setValue(")
    .replace(/for\(i = /g,"for( i = ")
    .replace(/foreach\((\w+) in (.+)\)/g,"for (const $1 of $2)")
    .replace(/maps\\mp\\gametypes\\_globallogic_score::/g,"")
    .replace(/scripts\\mp\\modellos_server(?:_\w+)?::/g,"")
    .replace(/self \[\[level\.msDamage\]\]\(/g,"level.msDamage(")
    .replace(/self\.msShieldHud destroy\(/g,"self.msShieldHud.destroy(")
    .replace(/\b(self|target|player|bot|p|level|attacker|h) (?:thread )?(\w+)\(/g,"$1.$2(")
    // Floor tests supply a stub trace. The VM handles vector math in game.
    .replace(/pos ([+-]) \(0, 0, (\d+)\)/g,"[pos[0],pos[1],pos[2] $1 $2]")
    .replace(/\((0, 0, 0|0\.32, 0\.98, 0\.87)\)/g,"[$1]")
    .replace(/(^|\s)([a-z]\w*) = /g,"$1var $2 = ");
}
const player = (id,token,bot=false)=>({
  pers:{}, id, msToken:token, vars:{}, adminRequests:[], messages:[],
  getGuid(){return this.id},isTestClient(){return bot}, getEntityNumber(){return token},
  accountId(){return run("","accountId",{self:this})},
  notice(message){run("","notice",{self:this,message})},
  hideShield(){run("","hideShield",{self:this})},
  clearShield(){run("","clearShield",{self:this})},
  publishOptions(){run("","publishOptions",{self:this})},
  changeOption(action){run("","changeOption",{self:this,action})},
  protectLast(attacker,means){return run("_assist","protectLast",{self:this,attacker,means})},
  changeVip(target,grant){run("","changeVip",{self:this,target,grant})},
  syncAccess(){run("","syncAccess",{self:this})},syncRoster(){},
  hasVip(){return run("","hasVip",{self:this})},
  dropCanswap(){run("","dropCanswap",{self:this})},
  getWeaponsListPrimaries(){return ["ballista_mp"]}, getCurrentWeapon(){return "ballista_mp"},
  hasWeapon(gun){return gun==="ballista_mp" || this.equipped===gun},giveWeapon(gun){this.equipped=gun},
  dropItem(gun){this.drops=(this.drops||0)+1;this.equipped=undefined},switchToWeapon(gun){assert.equal(gun,"ballista_mp")},
  practiceMessage(v){this.feedback=v},setpointstowin(n){this.pers.pointstowin=n},
  authorized(){return run("","authorized",{self:this})},
  playerAction(action){run("","playerAction",{self:this,action})},
  configure(action){run("_assist","configure",{self:this,action})},
  publish(){run("_assist","publish",{self:this})},
  serverAction(action,t){this.adminRequests.push([action,t?.msToken])},
  playing(){return true},status(k,v){this.vars[k]=v}, iPrintLn(v){this.messages.push(v)},
  endon(){},notify(event){this.event=event},setClientDvar(k,v){this.vars[k]=v},fastLast(){run("","fastLast",{self:this})},
  connect(){run("_assist","connectPlayer",{self:this})},listen(){},restoreLife(){},
  setClientNumLives(n){this.lives=n},spawnBotLife(){this.botLife=true}
});
const level={players:[],endon(){},msSD:true}, game={roundsplayed:0};
let vips="", admins="1234 4567", kicked=[], restarted=0;
const env={level,game,max:Math.max,min:Math.min,isAlive:p=>!!p.alive, spawnStruct:()=>({}), getTime:()=>5000,
  isDefined:x=>x!==undefined, isPlayer:()=>true, toLower:x=>x.toLowerCase(),int:Number,
  listed:(key,id)=>run("","listed",{key,id}),
  isSubStr:(s,t)=>s.includes(t),
  setDvar:(k,v)=>{assert.equal(k,"mm_server_vips");vips=v},
  getDvar:k=>{if(k==="mm_server_vips")return vips;assert.equal(k,"mm_server_admins");return admins},getDvarInt:()=>1,
  strTok:(s,d)=>s.split(d), getSubStr:(s,a,b)=>s.slice(a,b), kick:id=>kicked.push(id),
  map_restart:()=>restarted++,mmvCard:(mapId,title)=>({mapId,title})};
const cache=new Map();
function run(script,name,args) {
  const scope={...env,...args};
  const key=script+name+Object.keys(scope);
  if(!cache.has(key)) cache.set(key,new Function(...Object.keys(scope),'"use strict";\n'+body(script,name)));
  return cache.get(key)(...Object.values(scope));
}
const host=player("1234","4"), guest=player("123","12"), bot=player("0","11",true);
level.players=[host,guest,bot];
const dispatch=(self,action)=>run("","dispatch",{self,action});
for(const cmd of ["restart","kickbots","bot","botshere","freeze","unfreeze","knives","player_remove_11","player_kick_4"])dispatch(guest,cmd);
assert.equal(guest.messages.length,9);
level.scoreLimit=30;
dispatch(guest,"onekill");
assert.equal(guest.pers.pointstowin,undefined);
assert.match(guest.vars.last,/FFA score limit/);
dispatch(guest,"canswap");
assert.equal(guest.drops,1);
level.msSD=false;
level.scoreLimit=0;
dispatch(guest,"onekill");
assert.equal(guest.pers.pointstowin,undefined);
level.scoreLimit=30;
dispatch(guest,"onekill");
assert.equal(guest.pers.pointstowin,29);
assert.equal(host.pers.pointstowin,undefined);
assert.equal(bot.pers.pointstowin,undefined);
guest.pers.pointstowin=30;
dispatch(guest,"onekill");
assert.equal(guest.pers.pointstowin,30);
dispatch(guest,"canswap");
assert.equal(guest.drops,1);
assert.equal(guest.mmNextDrop,8000);
env.getTime=()=>8000;
dispatch(guest,"canswap");
assert.equal(guest.drops,2);
env.getTime=()=>5000;
level.msSD=true;
delete level.scoreLimit;
delete guest.mmNextDrop;
console.log("PASS public Fast Last caller-only FFA scoring, S&D denial, both-mode canswaps and cooldown");
assert.equal(restarted,0);
assert.deepEqual(guest.adminRequests,[]);
assert.deepEqual(kicked,[]);
dispatch(host,"player_move_11");
dispatch(host,"player_remove_12");
dispatch(host,"player_kick_11");
dispatch(host,"player_kick_12");
dispatch(host,"restart");
assert.equal(restarted,1);
assert.deepEqual(host.adminRequests,[["player_move","11"]]);
assert.deepEqual(kicked,["12"]);
bot.msToken="13";dispatch(host,"player_remove_11");assert.equal(host.adminRequests.length,1);
admins="";dispatch(host,"restart");assert.equal(restarted,1);
for(const p of [host,guest])p.connect();
admins="1234 4567";
for(const p of [host,guest])p.syncAccess();
assert(host.hasVip() && !guest.hasVip());
guest.vars.mm_server_admin=1;guest.vars.mm_server_vip=1;
dispatch(guest,"ranked_mode_1");
dispatch(guest,"canswap");
dispatch(guest,"player_grantvip_12");
guest.configure("ranked_mode_1");
assert(!guest.hasVip() && !guest.msAssist && guest.drops===3);
dispatch(host,"player_grantvip_13");
assert.equal(vips,"");
dispatch(host,"player_grantvip_12");
dispatch(host,"player_grantvip_12");
assert.equal(vips,"123");assert(guest.hasVip());assert.equal(guest.vars.mm_ranked_available,1);
assert(player("123","55").hasVip());assert(!player("12","56").hasVip());
const other=player("110","90");
level.players.push(other);
dispatch(guest,"player_grantvip_90");
dispatch(guest,"player_kick_90");
dispatch(guest,"player_freeze_90");
dispatch(guest,"player_move_13");
dispatch(guest,"player_remove_13");
dispatch(guest,"restart");
dispatch(guest,"kickbots");
dispatch(guest,"canswap");
assert(guest.drops===3 && !other.hasVip());
assert.deepEqual(guest.adminRequests,[["player_move","13"]]);assert.equal(restarted,1);
assert.deepEqual(kicked,["12"]);
dispatch(guest,"ranked_prefs_3_500");
dispatch(guest,"ranked_mode_1");
dispatch(guest,"ranked_prefs_9_99999");
assert.deepEqual([guest.msAssist,guest.pers.msRadius,guest.pers.msStrength],[true,500,3]);
assert.deepEqual([host.msAssist,host.pers.msRadius,host.pers.msStrength],[false,250,2]);
dispatch(host,"player_grantvip_90");
dispatch(host,"player_revokevip_12");
assert(other.hasVip() && !guest.hasVip());
assert(!guest.msAssist && guest.vars.mm_ranked_available===0 && guest.event==="ms_cancel_shot");
dispatch(guest,"ranked_mode_1");
dispatch(guest,"player_freeze_13");
assert(!guest.msAssist && guest.adminRequests.length===1);
guest.msAssist=true;
assert.equal(run("_assist","allowed",{self:guest,gun:"ballista_mp"}),false);
guest.msAssist=false;
dispatch(host,"player_grantvip_12");assert(!guest.msAssist);
console.log("PASS VIP grants, distinct GUIDs, revocation, reconnects, unauthorized chat and stale roles");
for (const sd of [false,true]) {
  level.msSD=sd;
  const entrant=player("61","23"), dummy=player("0","52",true);
  const welcome=self=>run("","welcomePlayer",{self});
  entrant.playing=()=>false;
  welcome(entrant);welcome(dummy);
  assert.deepEqual(entrant.messages,[]);assert.deepEqual(dummy.messages,[]);
  entrant.playing=()=>true;
  welcome(entrant);welcome(entrant);
  const nextRound=player("61","24");
  nextRound.pers=entrant.pers;
  welcome(nextRound);
  assert.deepEqual(nextRound.messages,[]);
  const lines=entrant.messages.map(line=>line.replace(/\^\d/g,""));
  assert.deepEqual(lines,["Press Start or Esc. Select Modellos Mod above Choose Class.",
    ...(sd?["S&D  You have 2 lives per round."]:[])]);
}
console.log("PASS first spawn tip, S&D-only lives, spectator delay, bot exclusion and round deduplication");
for(const take of [false,true]){
  level.takeLivesOnDeath=take;game.roundsplayed++;
  run("","onLife",{self:guest});
  assert.equal(guest.pers.lives,take?2:1);
  guest.pers.lives--;
  run("","onLife",{self:guest});assert.equal(guest.pers.lives,take?1:0);
  run("","onLife",{self:bot});assert.equal(bot.pers.lives,undefined);
}
console.log("PASS sender roles, stale roster, removal type, assist isolation, S&D life grants");
let draws=0,ties=0;
const base=["mp_carrier","mp_raid","mp_vertigo","mp_studio","mp_village"];
for(const mode of ["dm","sd"]){
  const maps=mode==="dm"?base:base.concat(["mp_turbine","mp_socotra"]);
  for(const current of maps){
    const n=maps.length-1,seen=new Set();
    for(let a=0;a<n;a++)for(let b=0;b<n-1;b++)for(let c=0;c<n-2;c++){
      const seq=[a,b,c];
      const cards=run("_vote","mmvDraw",{mode,current,randomInt:m=>{let k=seq.shift();assert(k<m);return k}});
      const ids=cards.map(v=>v.mapId);
      assert.equal(new Set(ids).size,3);assert(ids.every(id=>id!==current&&maps.includes(id)));
      seen.add(ids.join());draws++;
    }
    assert.equal(seen.size,n*(n-1)*(n-2));
  }
}
for(let a=0;a<=18;a++)for(let b=0;b<=18-a;b++)for(let c=0;c<=18-a-b;c++){
  const votes=[a,b,c],top=Math.max(...votes),leaders=[0,1,2].filter(i=>votes[i]===top);
  for(const [i,leader] of leaders.entries()){
    const winner=run("_vote","mmvWinner",{votes,randomInt:n=>{assert.equal(n,leaders.length);return i}});
    assert.equal(winner,leader);ties++;
  }
}
console.log("PASS",draws,"ordered map ballots and",ties,"winner branches");
level.players=[host,guest,bot];
const state={counters:[0,1,2].map(()=>({mmvCount:0,setValue(value){this.value=value}}))};
const count=()=>run("_vote","mmvCount",{state,enroll:false,mmvHuman:player=>run("_vote","mmvHuman",{player})});
host.mmvPanel={choice:2};guest.mmvPanel={choice:0};bot.mmvPanel={choice:0};
assert.deepEqual(count(),{humans:2,votes:[1,0,1]});
guest.mmvPanel.choice=2;
assert.deepEqual(count().votes,[0,0,2]);
level.players=[guest,bot];
assert.deepEqual(count().votes,[0,0,1]);
level.players=[bot];assert.equal(count().humans,0);
level.players=[];
level.mmBots={slots:[],sd:false,knives:false,frozen:true,maxBots:3};
const bots=[0,1,2,3].map(i=>Object.assign(player("0","b"+i,true),{
  releaseSlot(){},discardAfterConnect(){this.kicked=true}
}));
const register=self=>run("_bots","registerBot",{self,isBot:p=>p.isTestClient()});
bots.forEach(register);
assert.deepEqual(bots.map(b=>b.mmBotSlot),[0,1,2,undefined]);assert(bots[3].kicked);
delete level.mmBots.slots[1];
const replacement=Object.assign(player("0","b5",true),{releaseSlot(){}});
register(replacement);assert.equal(replacement.mmBotSlot,1);
level.mmBots={slots:[],sd:true,maxBots:1,sdSpent:true};
const late=Object.assign(player("0","b6",true),{discardAfterConnect(){this.kicked=true}});
register(late);assert(late.kicked);
console.log("PASS changed vote, bot vote exclusion, disconnect, simultaneous bot joins, capacity, slot reuse and spent S&D life");

// RC5. Keep sender identity, cooldowns and permission flags independent of UI state.
let now=10000;
env.getTime=()=>now;
game.msLastOnly=true;
level.mmBots={sd:false,points:[],frozen:false};
const member=player("220","58"), vip=player("123","60"), admin=player("1234","61");
for(const p of [member,vip,admin]){
  p.pers.msClean=false;
  p.vars.mm_server_admin=1;
  p.vars.mm_server_vip=1;
  p.publishOptions();
}
dispatch(member,"lastonly");dispatch(vip,"lastonly");
assert.equal(game.msLastOnly,true);
dispatch(admin,"lastonly");assert.equal(game.msLastOnly,false);
member.publishOptions();assert.equal(member.vars.mm_last_only,0);
dispatch(admin,"lastonly");assert.equal(game.msLastOnly,true);
dispatch(member,"holdbots");dispatch(member,"resetbots");
assert.deepEqual(member.adminRequests,[]);
for(const p of [vip,admin]){
  dispatch(p,"holdbots");dispatch(p,"resetbots");
  assert.deepEqual(p.adminRequests,[["holdbots",undefined],["resetbots",undefined]]);
}
dispatch(vip,"botshere");dispatch(vip,"kickbots");
assert.equal(vip.adminRequests.length,2);
dispatch(member,"cleanhud");
assert.equal(member.vars.mm_clean_hud,1);assert.equal(vip.vars.mm_clean_hud,0);
member.messages=[];member.notice("hidden");run("","welcomePlayer",{self:member});
assert.deepEqual(member.messages,[]);
dispatch(member,"cleanhud");member.notice("visible");assert.deepEqual(member.messages,["visible"]);
console.log("PASS RC5 personal clean HUD, admin-only match rule and VIP-only quick bot actions");

let places=0,blocked=false;
const spot=[4,5,9], angles=[0,90,0], clips={}, reserves=[];
const hud=()=>({setText(t){this.label=t},destroy(){this.deleted=true}});
const guns=["ballista_mp+steadyaim","fiveseven_mp+extclip"];
const loadout=[...guns,"hatchet_mp","proximity_grenade_mp"];
Object.assign(member,{
  hasWeapon:g=>loadout.includes(g),getWeaponsListPrimaries:()=>guns,
  grenadeTypePrimary:loadout[2],grenadeTypePrimaryCount:1,
  grenadeTypeSecondary:loadout[3],grenadeTypeSecondaryCount:2,
  setWeaponAmmoClip(g,n){clips[g]=n},giveMaxAmmo(g){reserves.push(g)},
  refillKit(){run("","refillKit",{self:this,weaponClipSize:g=>g===guns[0]?7:20})},
  refillOffhand(item,count){run("","refillOffhand",{self:this,item,count})},
  spaceFree:()=>!blocked,
  setOrigin(pos){assert.deepEqual(pos,spot);places++},
  setPlayerAngles(a){assert.deepEqual(a,angles)},setVelocity(v){assert.deepEqual(v,[0,0,0])},
  loadSpot(automatic,reset){run("","loadSpot",{self:this,automatic,reset,bulletTrace:(a,b)=>{
    assert.deepEqual(a,[4,5,17]);assert.deepEqual(b,[4,5,-15]);return {fraction:.25};
  }})},
  protectSetup(){run("","protectSetup",{self:this,newClientHudElem:hud})},fadeShield(){}
});
dispatch(member,"resetshot");
assert.equal(places,0);assert.equal(member.msShieldUntil,undefined);
Object.assign(member.pers,{msPosition:spot,msAngles:angles});
now+=600;blocked=true;
dispatch(member,"load");assert.equal(places,0);assert.deepEqual(reserves,[]);
blocked=false;now+=600;
Object.assign(member,{mmSwapUntil:now+100,msKitChanged:now,msDirectAt:now,mmNextDrop:now+2800});
dispatch(member,"resetshot");
assert.equal(places,1);assert.deepEqual(reserves,guns);
assert.deepEqual(clips,Object.fromEntries(loadout.map((g,i)=>[g,[7,20,1,2][i]])));
assert.equal(member.mmNextDrop,now+2800);
assert.equal(member.mmSwapUntil,undefined);
assert.equal(member.msKitChanged,undefined);
assert.equal(member.msShieldUntil,now+2000);
const badge=member.msShieldHud;
assert.match(badge.label,/PROTECTED/);
for(let i=0;i<100;i++)dispatch(member,i%2?"resetshot":"load");
assert.equal(places,1);assert.equal(reserves.length,2);
dispatch(member,"cleanhud");assert(badge.deleted);assert.equal(member.msShieldUntil,now+2000);
now+=2999;dispatch(member,"load");assert.equal(places,1);
now++;dispatch(member,"load");assert.equal(places,2);assert.equal(reserves.length,4);
assert.equal(member.msShieldHud,undefined);assert.equal(member.msShieldUntil,now+2000);
member.refillOffhand("unused_mp",1);member.refillOffhand(loadout[2],0);
assert.equal(clips.unused_mp,undefined);assert.equal(clips[loadout[2]],1);
member.playing=()=>false;member.refillKit();assert.equal(reserves.length,4);member.playing=()=>true;
console.log("PASS RC5 blocked and missing spot, Reset Shot, anti-spam, personal shield HUD, class ammo and equipment");

const fixture=(i)=>Object.assign(player("0","test"+i,true),{
  mmBotSlot:i,origin:10+i,mmBotManual:i,alive:true,faced:0,
  moveToSpot(pos){this.origin=pos},setFrozen(frozen){this.mmBotFrozen=frozen},
  applyFreeze(){this.held=this.mmBotFrozen},faceOpponent(){this.faced++},
  autoPosition(){return level.mmBots.points[i]}
});
const lineup=[fixture(0),fixture(1)];
const spots=[99,101];
Object.assign(env,{roster:()=>lineup,live:p=>!!p.alive,occupied:()=>false,
  isBot:p=>!!p&&p.isTestClient(),resetLineup:()=>run("_bots","resetLineup",{})});
for(const p of [member,vip,admin]){
  p.canAdjustLineup=action=>run("_bots","canAdjustLineup",{self:p,action});
  p.feedback=(action,message)=>run("_bots","feedback",{self:p,action,message});
  p.serverAction=(action,target)=>run("_bots","serverAction",{self:p,action,target});
}
member.serverAction("holdbots");member.serverAction("resetbots");
assert.equal(level.mmBots.frozen,false);assert.equal(level.mmBots.nextEdit,undefined);
dispatch(vip,"holdbots");
assert(level.mmBots.frozen&&lineup.every(b=>b.mmBotFrozen&&b.faced===1));
dispatch(admin,"holdbots");assert(level.mmBots.frozen);
now+=500;dispatch(vip,"holdbots");assert(level.mmBots.frozen);
dispatch(admin,"holdbots");assert.equal(level.mmBots.frozen,false);
now+=1000;dispatch(vip,"resetbots");assert.equal(lineup[1].mmBotManual,1);
level.mmBots.points=spots;
env.occupied=pos=>pos===spots[1];
now+=3000;dispatch(vip,"resetbots");
assert.deepEqual(lineup.map(b=>b.origin),[10,11]);
assert.deepEqual(lineup.map(b=>b.mmBotManual),[0,1]);
assert(lineup.every(b=>b.mmBotPlanning===undefined && b.mmBotPlannedPos===undefined));
env.occupied=()=>false;
now+=3000;dispatch(vip,"resetbots");
assert.deepEqual(lineup.map(b=>b.origin),spots);
assert(lineup.every(b=>b.held&&b.mmBotManual===undefined));
now+=1000;assert.equal(admin.canAdjustLineup("player_move"),false);
now+=1000;assert.equal(vip.canAdjustLineup("player_move"),false);
now+=1000;assert.equal(vip.canAdjustLineup("player_move"),true);
lineup.pop();level.mmBots.sd=true;game.mmServerBotMap="mp_raid";game.mmServerBotSpot=20;
lineup[0].mmBotManual=20;lineup[0].origin=20;
env.occupied=()=>true;
now+=1500;dispatch(admin,"resetbots");
assert.equal(lineup[0].origin,20);assert.equal(lineup[0].mmBotAnchor,99);
env.occupied=()=>false;
now+=1500;
now+=1500;dispatch(admin,"resetbots");
assert.equal(lineup[0].origin,99);assert.equal(game.mmServerBotSpot,undefined);assert.equal(game.mmServerBotMap,undefined);
lineup[0].alive=false;lineup[0].origin=7;lineup[0].mmBotManual=7;
now+=3100;dispatch(admin,"resetbots");
assert.equal(lineup[0].origin,7);assert.equal(lineup[0].mmBotManual,undefined);
console.log("PASS VIP bot hold and reset, global and per-sender throttles, default slots and no dead-bot teleport");

// Damage is checked after stock headshot conversion and class multipliers.
level.msSD=false;level.scoreLimit=30;level.teamScorePerKill=1;level.teamScorePerHeadshot=1;
game.msLastOnly=true;
const shooter=player("701","701"),victim=player("0","702",true);
victim.health=30;victim.protectLast=(a,m)=>run("_assist","protectLast",{self:victim,attacker:a,means:m});
shooter.notice=()=>{};shooter.clearShield=()=>{shooter.msShieldUntil=undefined};
const guarded=(amount,means="MOD_RIFLE_BULLET")=>run("_assist","guardedAmount",{self:victim,attacker:shooter,amount,means});
shooter.pers.pointstowin=28;
assert.equal(guarded(100),100);
assert.equal(guarded(100,"MOD_HEAD_SHOT"),29);
shooter.pers.pointstowin=29;assert.equal(guarded(100,"MOD_HEAD_SHOT"),100);
level.msSD=true;level.roundWinLimit=4;shooter.pers.team="allies";victim.pers.team="axis";level.players=[shooter,victim];
game.teamScores={allies:0,axis:0};game.roundswon={allies:0,axis:0};
assert.equal(guarded(100),29);assert.equal(guarded(10),10);
game.teamScores.allies=3;assert.equal(guarded(100),100);
game.msLastOnly=false;game.teamScores.allies=0;assert.equal(guarded(100),100);
victim.isTestClient=()=>false;victim.msShieldUntil=env.getTime()+2000;
assert.equal(guarded(100),0);
victim.msShieldUntil=env.getTime()-1;shooter.msShieldUntil=env.getTime()+2000;
assert.equal(guarded(100),100);assert.equal(shooter.msShieldUntil,undefined);
console.log("PASS post-modifier lethal clamp, headshot match point, S&D match point, admin disable and setup shield");

game.msLastOnly=true; victim.msShieldUntil=undefined;
for(const onDeath of [false,true]) {
  level.takeLivesOnDeath=onDeath;
  victim.pers.lives=onDeath?2:1;
  victim.pers.msLifeSpawn=99;
  assert.equal(guarded(100),100);
  victim.pers.lives=onDeath?1:0;
  victim.pers.msLifeSpawn=0;
  assert.equal(guarded(100),29);
}
console.log("PASS Last Only uses actual S&D remaining lives under both stock decrement conventions");
