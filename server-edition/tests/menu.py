"""Headless server LUI checks. Set LUA51_DLL to a Lua 5.1 or LuaJIT shared library."""
import ctypes
import ctypes.util
from pathlib import Path
import os
import re
import hashlib
import json

root = Path(__file__).resolve().parents[1]
ui = root / "server/mods/mp_modellos_server/raw/ui_mp/t6/hud/class.lua"
source = ui.read_text(encoding="utf-8-sig")
# Snapshot of the approved private catalog after removing server cvar edits
# and migrating local request shortcuts to the server command format.
catalog = [json.loads("[" + entry + "]") for entry in re.findall(r"^addAction\((.+)\)$", source, re.M)]
assert catalog.count(["resetshot","Shortcuts","Reset Shot","say !mm resetshot"])==1
assert len(set(entry[0] for entry in catalog))==len(catalog)
original=[entry for entry in catalog if entry[0]!="resetshot"]
snapshot = hashlib.sha256(json.dumps(original, separators=(",", ":")).encode()).hexdigest()
if len(original) != 166 or snapshot != "cd2cdd5c47dee5833fe127ca45223734137fedefec9562b251ea758cc68cf3f5":
    raise RuntimeError("Review action labels and inputs against the approved 166 bindings")

rows = []
for key, group, name, cmd in catalog:
    expected = re.sub(r"@W(\d+)@", r"wait \1", cmd).replace("@H@", "wait 10").replace("@PICK@", "wait 284")
    values = [json.dumps(v) for v in (key, group, name, expected)]
    values.append("true" if "@PICK@" in cmd else "false")
    rows.append("{" + ",".join(values) + "}")

test=r'''
local variables={mm_server_admin="0",mm_ranked_available="1",mm_is_sd="0"}
local archived={}
local bindings={DPAD_UP="userUp", DPAD_DOWN="userDown", DPAD_LEFT="userLeft", DPAD_RIGHT="userRight",BUTTON_A="+gostand", BUTTON_B="+melee",BUTTON_RSTICK="+stance",BUTTON_LSTICK="+breath_sprint", BUTTON_RTRIG="+attack",BUTTON_LTRIG="+speed_throw"}
local sent={}
local function run(c)
    local k,v=c:match('^seta? ([%w_]+) "(.*)"$')
    if not k then k,v=c:match('^seta? ([%w_]+) ([^; ]+)$') end
    if k then
        variables[k]=v
        if c:sub(1,5)=="seta " then archived[k]=v end
        return
    end
    k,v=c:match('^bind ([%w_]+) "(.*)"$')
    if k then bindings[k]=v;return end
    table.insert(sent,c)
end
require=function() return {} end
UIExpression={DvarString=function(_,key) return variables[key] or "" end,Team=function() return "TEAM_ALLIES" end}
Engine={Exec=function(_,cmd)run(cmd) end, SetDvar=function(k,v)variables[k]=v end}
local function obj()
    local o={events={},buttons={},children={}}
    function o:setActionEventName(n) self.eventName=n end
    function o:restoreState() return false end
    function o:disable() self.disabled=true end
    function o:close() self.closed=true end
    function o:saveState() self.saved=true end
    function o:openMenu(name,controller) self.opened=name;self.openedController=controller end
    function o:registerEventHandler(k,fn) self.events[k]=fn end
    function o:processEvent(e) if e.name=="gain_focus" then self.focused=true end end
    function o:addElement(v)
        table.insert(self.children,v)
        if v.isList then self.list=v end
        if v.isPad then self.pad=v end
    end
    function o:isInFocus() return self.focused end
    function o:addButton(label)
        local b=obj(); b.label=label;table.insert(self.buttons,b);return b
    end
    function o:setText(s) self.label=s end
    function o:addTitle(s) self.title=s end
    function o:addBackButton() end
    function o:addSelectButton() end
    function o:setLeftRight(_,__,l,r) self.left=l; self.right=r end
    function o:setTopBottom(_,__,t,b) self.top=t; self.bottom=b end
    function o:setAlignment() end
    function o:setFont() end
    function o:setRGB(r,g,b) self.color={r,g,b} end
    function o:setAlpha(a) self.alpha=a end
    function o:addSpacer() end
    return o
end
CoD={isMultiplayer=true,isZombie=false,isHost=function() return false end, fonts={Condensed=1}, Menu={New=obj,ButtonPromptBack=function(m)m.closed=true end},
     ButtonList={new=function()local t=obj();t.isList=true;return t end}}
CoD.SplitscreenScaler={new=obj}
CoD.Menu.TitleHeight=30
CoD.canLeaveGame=function() return true end
Engine.Localize=function(key) return key end
UIExpression.IsVisibilityBitSet=function() return 0 end
CoD.CoD9Button={Height=28}
CoD.IsWagerMode=function() return false end
LUI={createMenu={},UIText={new=obj},UIImage={new=obj},UITimer={new=obj},
     UIElement={new=function() local t=obj();t.isPad=true;return t end},Alignment={Left=1,Center=2}}
'''
checks=r'''
local expected=__ROWS__
local function assembled(dir)
    local out={}
    for var in variables['ms_do_'..dir]:gmatch('vstr ([%w_]+)') do
        assert(archived[var]==variables[var],var)
        table.insert(out,variables[var])
    end
    return table.concat(out,';')
end
local function pauseMenu()
    CoD.Class.GametypeSettings={disableClassSelection=0,allowInGameTeamChange=1}
    local paused=obj()
    CoD.Class.PrepareClassButtonList(0,paused)
    assert(paused.buttonList.buttons[1].label=="Modellos Mod")
    assert(paused.buttonList.buttons[1].eventName=="open_modellos")
    assert(paused.buttonList.buttons[#paused.buttonList.buttons].label=="MENU_LEAVE_GAME_CAPS")
end
pauseMenu()
assert(variables.com_maxfps=="59" and #sent==0)
for _,d in ipairs({"Up","Down","Left","Right"}) do
    assert(bindings["DPAD_"..d:upper()]=="user"..d)
end
variables.mm_server_admin="1"
local function click(m,name,prefix)
    for page=1,60 do
        local nextButton=nil
        for _,b in ipairs(m.list.buttons) do
            if b.label==name or (prefix and b.label:sub(1,#name)==name) then b.events.button_action();return end
            if b.label=="Next page" then nextButton=b end
        end
        assert(nextButton,"Cannot find "..name)
        nextButton.events.button_action()
    end
    error("Page loop: "..name)
end
for _,item in ipairs(expected) do
    local m=LUI.createMenu.Modellos(0)
    click(m,"Trickshotting");click(m,"Binds");click(m,"D-pad Right",true)
    local g=item[2]
    local label=item[3]
    if g:sub(1,10)=="Pickups - " then
        click(m,"Pickups");click(m,g:sub(11));label=label:gsub("^Pickup ",""):gsub(" %(Toughness%)$","")
    elseif g=="Ballista" or g=="DSR-50" then
        click(m,g);label=label:sub(#g+2)
    elseif g=="Swaps" or g=="Shortcuts" then click(m,g)
    else click(m,"Other weapons");click(m,g) end
    click(m,label)
    if item[5] then click(m,"288 frames",true) end
    assert(variables.ms_pick_Right==item[1],item[1])
    local caption={}
    for _,child in ipairs(m.pad.children) do
        if child.top>=97 and child.label and child.label~="" then
            assert(#child.label<=21,item[1]);table.insert(caption,child.label)
        end
    end
    assert(table.concat(caption," ")==item[3],item[1])
    assert(bindings.DPAD_RIGHT=='vstr ms_do_Right')
    assert(bindings.DPAD_LEFT=="userLeft" and bindings.DPAD_UP=="userUp" and bindings.DPAD_DOWN=="userDown")
    assert(bindings.BUTTON_B=="+melee" and bindings.BUTTON_RSTICK=="+stance" and bindings.BUTTON_LSTICK=="+breath_sprint")
    local body=assembled("Right")
    assert(#body>0 and not body:find("@",1,true),item[1])

    assert(body==item[4],"Input mismatch for "..item[1]..": "..body)
    assert(archived.ms_apply_Right=="exec ms_right_script.cfg" and archived.ms_do_Right==variables.ms_do_Right)
    m.events.button_prompt_back();m.events.button_prompt_back();m.events.button_prompt_back()
    assert(m.closed)
end
local function labels(m,expected)
    local names={}
    for _,b in ipairs(m.list.buttons) do table.insert(names,b.label) end
    assert(table.concat(names,"|")==expected,"Unexpected page: "..table.concat(names,"|"))
end
local function open(...)
    local m=LUI.createMenu.Modellos(0)
    for _,k in ipairs({...}) do click(m,k) end
    return m
end
local function expect(m,label,id)
    local previous=#sent
    click(m,label)
    if id then
        assert(#sent==previous+1 and sent[#sent]=="say !mm "..id,"Unexpected request for "..label)
    else
        assert(#sent==previous,"Unexpected command for "..label)
    end
end
for i,d in ipairs({"Up","Down","Left","Right"}) do
    local bind=open("Trickshotting","Binds","D-pad "..d,"Ballista")
    click(bind,"Reload NAC (NOFASTMAG)")
    assert(bindings["DPAD_"..d:upper()]=="vstr ms_do_"..d)
    assert(assembled(d)=="+usereload;-usereload;wait 288;weapnext")
    bindings["DPAD_"..d:upper()]="layout_reset"
    pauseMenu()
    assert(bindings["DPAD_"..d:upper()]=="vstr ms_do_"..d)
    click(bind,"D-pad "..d)
    click(bind,"Restore stock action")
    assert(archived["ms_apply_"..d]=="exec ms_"..d:lower().."_stock.cfg")
    assert(bindings["DPAD_"..d:upper()]=="+actionslot "..i)
end
local adjust=open("Trickshotting","Binds","D-pad Left","Ballista","Reload NAC (NOFASTMAG)")
click(adjust,"Timing")
click(adjust,"Reload offset",true)
assert(assembled("Left")=="+usereload;-usereload;wait 289;weapnext")
variables.mm_player_name_0="Bot"
variables.mm_player_token_0="42"
variables.mm_player_role_0="bot"
variables.mm_player_name_1="Human"
variables.mm_player_token_1="37"
variables.mm_player_role_1="player"
variables.mm_player_name_2="Invalid token"
variables.mm_player_token_2="3; restart"
labels(open(),"Trickshotting|VIP Menu|Save position|Load position|Reset Shot|Clean HUD")
labels(open("VIP Menu","Players"),"Bot|Human")
local player=open("VIP Menu","Players","Bot")
for _,a in ipairs({{"Freeze bot","freeze"},{"Unfreeze bot","unfreeze"},{"Move to crosshair","move"},
                    {"Bot knives only","knives"},{"Restore bot loadout","restore"},{"Remove bot","remove"}}) do
    expect(player,a[1],"player_"..a[2].."_42")
end
local human=open("VIP Menu","Players","Human")
labels(human,"Grant VIP|Freeze player|Unfreeze player|Move to crosshair|Kick player")
expect(human,"Grant VIP",nil)
expect(human,"Cancel",nil)
expect(human,"Grant VIP",nil)
expect(human,"Grant VIP","player_grantvip_37")
variables.mm_player_role_1="vip"
human.events.mm_last_feedback()
click(human,"Human")
expect(human,"Revoke VIP",nil)
expect(human,"Revoke VIP","player_revokevip_37")
expect(human,"Move to crosshair","player_move_37")
expect(human,"Kick player",nil)
labels(human,"Keep playing|Kick player")
expect(human,"Keep playing",nil)
expect(human,"Kick player",nil)
expect(human,"Kick player","player_kick_37")
local restart=open("VIP Menu","Fast Restart")
labels(restart,"Keep playing|Restart match")
assert(restart.list.buttons[1].focused)
expect(restart,"Keep playing",nil)
click(restart,"Fast Restart")
expect(restart,"Restart match","restart")
local bots=open("VIP Menu","Bots")
labels(bots,"Freeze & face|Reset bot spots|Spawn Bot|Move bots to crosshair|Knives-only bots|Remove bots")
expect(bots,"Freeze & face","holdbots")
expect(bots,"Reset bot spots","resetbots")
local rules=open("VIP Menu")
expect(rules,"Last Only","lastonly")
expect(bots,"Spawn Bot","bot")
expect(bots,"Move bots to crosshair","botsHere")
expect(bots,"Remove bots","kickbots")
expect(bots,"Knives-only bots","knives")
expect(open("Trickshotting"),"Fast Last","onekill")
local kick=open("VIP Menu","Players","Human","Kick player")
local pending=open("VIP Menu","Fast Restart")
local publicShortcut=open("Trickshotting","Binds","D-pad Down","Shortcuts","Fast Last")
assert(assembled("Down")=="say !mm onekill")
variables.mm_is_sd="1"
pauseMenu()
assert(bindings.DPAD_DOWN=="+actionslot 2" and archived.ms_pick_Down=="onekill")
labels(open("VIP Menu"),"Sniper Assist|Players|Bots|Last Only|Fast Restart")
labels(open("VIP Menu","Bots"),"Freeze & face|Reset bot spots|Move bots to crosshair|Knives-only bots")
local adminPage=open("Trickshotting","Binds","D-pad Down","Shortcuts")
labels(adminPage,"Save position|Load position|Reset Shot|Freeze bots|Unfreeze bots|Move bots to crosshair|Knives-only bots|Next page")
click(adminPage,"Next page")
labels(adminPage,"Drop canswap|Previous page")
variables.mm_is_sd="0"
pauseMenu()
assert(bindings.DPAD_DOWN=="vstr ms_do_Down" and assembled("Down")=="say !mm onekill")
variables.mm_server_admin="0"
pauseMenu()
assert(bindings.DPAD_DOWN=="vstr ms_do_Down" and assembled("Down")=="say !mm onekill")
expect(kick,"Kick player",nil)
expect(pending,"Restart match",nil)
expect(bots,"Freeze & face",nil)
expect(bots,"Reset bot spots",nil)
expect(rules,"Last Only",nil)
expect(player,"Remove bot",nil)
for _,mode in ipairs({"0","1"}) do
    variables.mm_is_sd=mode
    local lobby=open()
    labels(lobby,"Trickshotting|Save position|Load position|Reset Shot|Clean HUD")
    expect(lobby,"Save position","save")
    expect(lobby,"Load position","load")
    expect(lobby,"Reset Shot","resetshot")
    expect(lobby,"Clean HUD","cleanhud")
    variables.mm_clean_hud="1"
    lobby.events.mm_last_feedback()
    for _,dir in ipairs({"Up","Down","Left","Right"}) do
        open("Trickshotting","Binds","D-pad "..dir,"Shortcuts","Reset Shot")
        assert(assembled(dir)=="say !mm resetshot")
    end
    local tricks=open("Trickshotting")
    local prefix=mode=="0" and "Fast Last|" or ""
    labels(tricks,prefix.."Binds|My Classes|Preset Classes|Sniper Camos|Drop canswap")
    if mode=="0" then expect(tricks,"Fast Last","onekill") end
    expect(tricks,"Drop canswap","canswap")
    local shortcuts=open("Trickshotting","Binds","D-pad Right","Shortcuts")
    labels(shortcuts,prefix.."Save position|Load position|Reset Shot|Drop canswap")
    click(shortcuts,"Drop canswap")
    assert(assembled("Right")=="say !mm canswap")
    shortcuts=open("Trickshotting","Binds","D-pad Right","Shortcuts")
    click(shortcuts,"Save position")
    assert(assembled("Right")=="say !mm save")
    local presetsMenu=open("Trickshotting","Preset Classes")
    for _,pair in ipairs({{"Hybrid NAC","hybrid_nac"},{"R870 NAC","r870_nac"},{"Five-Seven Instaswap","fiveseven_instaswap"},
            {"Select-Fire SMG","select_fire_smg"},{"Tomahawk / Ballistic Knife","tomahawk_ballistic"}}) do
        expect(presetsMenu,pair[1],"preset_"..pair[2])
    end
    expect(presetsMenu,"Toggle keep preset on respawn","keeppreset")
    local classes=open("Trickshotting","My Classes")
    assert(classes.opened=="changeclass" and classes.saved and classes.closed)
    expect(open("Trickshotting","Sniper Camos"),"Afterlife","camo_afterlife")
end
local refreshed=open()
variables.mm_server_vip="1"
refreshed.events.mm_last_feedback()
labels(refreshed,"Trickshotting|VIP Menu|Save position|Load position|Reset Shot|Clean HUD")
local vip=open("VIP Menu")
labels(vip,"Sniper Assist|Players|Bots")
local tools=open("VIP Menu","Bots")
labels(tools,"Freeze & face|Reset bot spots")
expect(tools,"Freeze & face","holdbots")
expect(tools,"Reset bot spots","resetbots")
expect(rules,"Last Only",nil)
expect(open("Trickshotting"),"Drop canswap","canswap")
local vipRoster=open("VIP Menu","Players")
expect(vipRoster,"Human",nil)
labels(vipRoster,"Bot|Human")
click(vipRoster,"Bot")
labels(vipRoster,"Freeze bot|Unfreeze bot|Move to crosshair")
expect(vipRoster,"Move to crosshair","player_move_42")
local vipBind=open("Trickshotting","Binds","D-pad Right","Shortcuts")
labels(vipBind,"Save position|Load position|Reset Shot|Drop canswap")
click(vipBind,"Drop canswap")
assert(assembled("Right")=="say !mm canswap")
variables.ms_ranked_strength="3"
variables.ms_ranked_radius="500"
variables.mm_ranked_strength="2"
variables.mm_ranked_radius="250"
local menu=open("VIP Menu")
expect(menu,"Sniper Assist","ranked_prefs_3_500")
menu.events.button_prompt_back()
expect(menu,"Sniper Assist",nil)
variables.mm_ranked_strength="3"
variables.mm_ranked_radius="500"
expect(menu,"Toggle assist","ranked_mode_1")
expect(menu,"Strength","ranked_strength_1")
assert(archived.ms_ranked_strength=="1")
expect(menu,"Shot distance","ranked_radius_100")
assert(archived.ms_ranked_radius=="100")
expect(menu,"Reset assist settings","ranked_reset")
assert(archived.ms_ranked_radius=="250" and archived.ms_ranked_strength=="2")
variables.mm_ranked_available="0"
labels(open("VIP Menu"),"Players|Bots")
variables.mm_server_vip="0"
expect(vip,"Players",nil)
expect(vipRoster,"Freeze bot",nil)
menu.events.mm_last_feedback()
labels(menu,"Trickshotting|Save position|Load position|Reset Shot|Clean HUD")
assert(bindings.DPAD_RIGHT=="vstr ms_do_Right" and assembled("Right")=="say !mm canswap")
assert(bindings.BUTTON_A=="+gostand" and bindings.BUTTON_B=="+melee" and bindings.BUTTON_RTRIG=="+attack" and bindings.BUTTON_LTRIG=="+speed_throw")
for key in pairs(archived) do assert(key:match("^ms_"),key) end
for _,cmd in ipairs(sent) do assert(cmd:match("^say !mm [%w_]+$"),cmd) end
'''

code = test + source + "\n" + checks.replace("__ROWS__", "{" + ",".join(rows) + "}")
dll = (os.getenv("LUA51_DLL") or ctypes.util.find_library("lua5.1") or ctypes.util.find_library("luajit-5.1")
       or str(Path(os.getenv("ProgramFiles", r"C:\Program Files")) / "obs-studio/bin/64bit/lua51.dll"))
lib = ctypes.CDLL(dll)
lib.luaL_newstate.restype = ctypes.c_void_p
lib.lua_tolstring.restype = ctypes.c_char_p
state = ctypes.c_void_p(lib.luaL_newstate())
if not state:
    raise MemoryError("Unable to create Lua state")
try:
    lib.luaL_openlibs(state)
    if lib.luaL_loadstring(state, code.encode()) or lib.lua_pcall(state, 0, 0, 0):
        msg = lib.lua_tolstring(state, -1, None).decode()
        line = re.search(r":(\d+):", msg)
        if line:
            msg += "\n" + code.splitlines()[int(line.group(1)) - 1]
        raise RuntimeError(msg)
finally:
    lib.lua_close(state)
print("PASS: 166 original D-pad assignments plus Reset Shot, Tactical isolation, admin, VIP and player menus in FFA and S&D, role loss, confirmations and assist preferences")
