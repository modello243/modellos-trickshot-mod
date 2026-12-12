require("T6.HUD.InGameMenus")
require("T6.UnifiedFriends")
if CoD.isMultiplayer and not CoD.isZombie then
	require("T6.XPBar")
end
CoD.Class = {}

CoD.Class.DisableChooseTeam = function ()
	if CoD.Class.GametypeSettings.allowInGameTeamChange == 1 then
		return false
	end
	if CoD.Class.GametypeSettings.allowSpectating == 1 then
		return false
	end
	return true
end

CoD.Class.DisableChooseClass = function ()
	return CoD.Class.GametypeSettings.disableClassSelection == 1
end

CoD.Class.IsChooseTeamAvailable = function ()
	if CoD.isZombie and CoD.Class.GametypeSettings.teamCount < 2 then
		return false
	end
	if CoD.Class.GametypeSettings.allowInGameTeamChange == 0 and CoD.Class.GametypeSettings.allowSpectating == 0 then
		return false
	end
	return true
end

CoD.Class.AddButton = function (IngameMenuWidget, ButtonName, MenuName, f3_arg3)
	local NewButton = IngameMenuWidget.buttonList:addButton(ButtonName)
	NewButton:setActionEventName(MenuName)
	if f3_arg3 == true then
		NewButton:disable()
	end
	return NewButton
end

CoD.Class.ChooseClassButtonPressed = function (IngameMenuWidget, ClientInstance)
	IngameMenuWidget:saveState()
	IngameMenuWidget:openMenu("changeclass", ClientInstance.controller)
	IngameMenuWidget:close()
end

CoD.Class.OptionsButtonPressed = function (IngameMenuWidget, ClientInstance)
	IngameMenuWidget:saveState()
	IngameMenuWidget:openMenu("OptionsMenu", ClientInstance.controller)
	IngameMenuWidget:close()
end

CoD.Class.EndGameButtonPressed = function (IngameMenuWidget, ClientInstance)
	IngameMenuWidget:openPopup("EndGamePopup", ClientInstance.controller)
end

CoD.Class.ResumeGameButtonPressed = function (IngameMenuWidget, ClientInstance)
	IngameMenuWidget:processEvent({
		name = "button_prompt_back",
		controller = ClientInstance.controller
	})
end

CoD.Class.ChooseTeamButtonPressed = function (IngameMenuWidget, ClientInstance)
	IngameMenuWidget:saveState()
	IngameMenuWidget:openMenu("team_marinesopfor", ClientInstance.controller)
	IngameMenuWidget:close()
end

CoD.Class.ButtonPromptFriendsMenu = function (IngameMenuWidget, ClientInstance)
	IngameMenuWidget:saveState()
	local f11_local0 = IngameMenuWidget:openMenu("FriendsList", ClientInstance.controller)
	f11_local0:setPreviousMenu("class")
	IngameMenuWidget:close()
end

CoD.Class.PrepareClassButtonList = function (LocalClientIndex, IngameMenuWidget)
	local f12_local0 = CoD.SplitscreenScaler.new(nil, 1.5)
	f12_local0:setLeftRight(true, false, 0, 0)
	f12_local0:setTopBottom(true, false, 0, 0)
	IngameMenuWidget:addElement(f12_local0)
	IngameMenuWidget.buttonList = CoD.ButtonList.new({
		leftAnchor = true,
		rightAnchor = false,
		left = 0,
		right = CoD.ButtonList.DefaultWidth,
		topAnchor = true,
		bottomAnchor = false,
		top = CoD.Menu.TitleHeight,
		bottom = CoD.Menu.TitleHeight + 720
	})
	f12_local0:addElement(IngameMenuWidget.buttonList)
    if CoD.isMultiplayer and not CoD.isZombie and CoD.isHost() then
        CoD.Class.SyncModellos(LocalClientIndex)
        CoD.Class.AddButton(IngameMenuWidget, "Modellos Mod", "open_modellos")
    end
	if CoD.isZombie == true then
		if Engine.CanPauseZombiesGame() and CoD.canLeaveGame(LocalClientIndex) then
			CoD.Class.AddButton(IngameMenuWidget, Engine.Localize("MENU_RESUMEGAME_CAPS"), "soloResumeGame")
		end
	else
		if UIExpression.Team(LocalClientIndex, "name") ~= "TEAM_SPECTATOR" and CoD.IsWagerMode() == false then
			CoD.Class.AddButton(IngameMenuWidget, Engine.Localize("MPUI_CHOOSE_CLASS_BUTTON_CAPS"), "open_chooseClass", CoD.Class.DisableChooseClass())
		end
	end
	if UIExpression.IsVisibilityBitSet(LocalClientIndex, CoD.BIT_ROUND_END_KILLCAM) == 0 and UIExpression.IsVisibilityBitSet(LocalClientIndex, CoD.BIT_FINAL_KILLCAM) == 0 and CoD.Class.IsChooseTeamAvailable() then
		CoD.Class.AddButton(IngameMenuWidget, Engine.Localize("MPUI_CHANGE_TEAM_BUTTON_CAPS"), "open_chooseTeam", CoD.Class.DisableChooseTeam())
	end
	CoD.Class.AddButton(IngameMenuWidget, Engine.Localize("MENU_OPTIONS_CAPS"), "open_options")
	if CoD.canLeaveGame(LocalClientIndex) then
		if CoD.isHost() then
			CoD.Class.AddButton(IngameMenuWidget, Engine.Localize("MENU_END_GAME_CAPS"), "open_endGamePopup")
		else
			CoD.Class.AddButton(IngameMenuWidget, Engine.Localize("MENU_LEAVE_GAME_CAPS"), "open_endGamePopup")
		end
	end
	if not IngameMenuWidget:restoreState() then
		IngameMenuWidget.buttonList:processEvent({
			name = "gain_focus_skip_disabled"
		})
	end
end

LUI.createMenu.class = function (LocalClientIndex)
	if CoD.Class.GametypeSettings == nil then
		CoD.Class.GametypeSettings = {
			teamCount = Engine.GetGametypeSetting("teamCount"),
			allowSpectating = Engine.GetGametypeSetting("allowSpectating"),
			allowInGameTeamChange = Engine.GetGametypeSetting("allowInGameTeamChange"),
			disableClassSelection = Engine.GetGametypeSetting("disableClassSelection")
		}
	end
	local ClassMenuHeader = "MPUI_PAUSE_MENU"
	if CoD.isZombie == true then
		ClassMenuHeader = "MENU_ZOMBIES_CAPS"
	end
	local IngameMenuWidget = CoD.InGameMenu.New("class", LocalClientIndex, UIExpression.ToUpper(nil, Engine.Localize(ClassMenuHeader)))
	Engine.PlaySound("uin_main_pause")
	IngameMenuWidget:addButtonPrompts()
	CoD.Class.PrepareClassButtonList(LocalClientIndex, IngameMenuWidget)
	IngameMenuWidget:registerEventHandler("open_chooseClass", CoD.Class.ChooseClassButtonPressed)
	IngameMenuWidget:registerEventHandler("open_chooseTeam", CoD.Class.ChooseTeamButtonPressed)
	IngameMenuWidget:addFriendsButton()
	IngameMenuWidget:registerEventHandler("button_prompt_friends", CoD.Class.ButtonPromptFriendsMenu)
    IngameMenuWidget:registerEventHandler("open_modellos", function(widget, event)
        widget:saveState()
        local child = widget:openMenu("Modellos", event.controller)
        child:setPreviousMenu("class")
        widget:close()
    end)
	IngameMenuWidget:registerEventHandler("open_options", CoD.Class.OptionsButtonPressed)
	IngameMenuWidget:registerEventHandler("open_endGamePopup", CoD.Class.EndGameButtonPressed)
	if CoD.isZombie == true then
		IngameMenuWidget:registerEventHandler("soloResumeGame", CoD.Class.ResumeGameButtonPressed)
	end
	local Mapname = UIExpression.TableLookup(LocalClientIndex, UIExpression.GetCurrentMapTableName(), 0, UIExpression.DvarString(nil, "mapname"), 3)
	local f13_local10 = CoD.SplitscreenScaler.new(nil, CoD.SplitscreenMultiplier)
	f13_local10:setLeftRight(false, true, 0, 0)
	f13_local10:setTopBottom(true, true, CoD.Menu.TitleHeight, -CoD.Menu.TitleHeight)
	IngameMenuWidget:addElement(f13_local10)
	if CoD.isZombie == false and not Engine.IsShoutcaster(LocalClientIndex) then
		local MapnameText = LUI.UIText.new()
		MapnameText:setLeftRight(false, true, -300, 0)
		MapnameText:setTopBottom(true, false, 0, CoD.textSize.Condensed)
		MapnameText:setFont(CoD.fonts.Condensed)
		MapnameText:setAlignment(LUI.Alignment.Left)
		MapnameText:setRGB(CoD.trueOrange.r, CoD.trueOrange.g, CoD.trueOrange.b)
		MapnameText:setText(Engine.Localize(Mapname .. "_CAPS"))
		f13_local10:addElement(MapnameText)
		local LocationText = LUI.UIText.new()
		LocationText:setLeftRight(false, true, -300, 0)
		LocationText:setTopBottom(true, false, CoD.textSize.Condensed, CoD.textSize.Condensed + CoD.textSize.Default)
		LocationText:setFont(CoD.fonts.Default)
		LocationText:setAlignment(LUI.Alignment.Left)
		LocationText:setText(Engine.Localize(Mapname .. "_LOC"))
		f13_local10:addElement(LocationText)
		CoD.Compass.AddInGameMap(f13_local10, LocalClientIndex, {
			leftAnchor = false,
			rightAnchor = true,
			left = -300,
			right = 0,
			topAnchor = true,
			bottomAnchor = false,
			top = CoD.textSize.Condensed + CoD.textSize.Default,
			bottom = CoD.textSize.Condensed + CoD.textSize.Default + 300
		})
		local f13_local15 = CoD.textSize.Condensed + CoD.textSize.Default + 300
		local GametypeText = LUI.UIText.new()
		GametypeText:setLeftRight(false, true, -300, 0)
		GametypeText:setTopBottom(true, false, f13_local15, f13_local15 + CoD.textSize.Condensed)
		GametypeText:setFont(CoD.fonts.Condensed)
		GametypeText:setAlignment(LUI.Alignment.Left)
		GametypeText:setText(UIExpression.GametypeName())
		GametypeText:setRGB(CoD.trueOrange.r, CoD.trueOrange.g, CoD.trueOrange.b)
		f13_local10:addElement(GametypeText)
		local f13_local17 = f13_local15 + CoD.textSize.Condensed
		local GametypeDescription = LUI.UIText.new()
		GametypeDescription:setLeftRight(false, true, -300, 0)
		GametypeDescription:setTopBottom(true, false, f13_local17, f13_local17 + CoD.textSize.Default)
		GametypeDescription:setFont(CoD.fonts.Default)
		GametypeDescription:setAlignment(LUI.Alignment.Left)
		GametypeDescription:setText(UIExpression.GametypeDescription())
		f13_local10:addElement(GametypeDescription)
	end
	if CoD.isZombie == false and not Engine.IsShoutcaster(LocalClientIndex) and UIExpression.IsGuest(LocalClientIndex) == 0 and Engine.GameModeIsMode(CoD.GAMEMODE_PUBLIC_MATCH) == true and CoD.CanRankUp(LocalClientIndex) == true then
		local f13_local14 = -10 - CoD.ButtonPrompt.Height
		local XPBarWidget = LUI.UIElement.new()
		XPBarWidget:setLeftRight(false, false, -(CoD.Menu.Width / 2), CoD.Menu.Width / 2)
		XPBarWidget:setTopBottom(false, true, f13_local14 - 40, f13_local14)
		IngameMenuWidget:addElement(XPBarWidget)
		local f13_local15 = LUI.UIImage.new()
		f13_local15:setLeftRight(true, true, 1, -1)
		f13_local15:setTopBottom(true, true, 1, -1)
		f13_local15:setRGB(0, 0, 0)
		f13_local15:setAlpha(0.6)
		XPBarWidget:addElement(f13_local15)
		XPBarWidget.border = CoD.Border.new(1, 1, 1, 1, 0.1)
		XPBarWidget:addElement(XPBarWidget.border)
		local XPBar = CoD.XPBar.New(nil, LocalClientIndex, CoD.Menu.Width - 20)
		XPBar:setLeftRight(true, true, 10, -10)
		XPBar:setTopBottom(true, true, 0, 0)
		XPBarWidget:addElement(XPBar)
		XPBar:processEvent({
			name = "animate_xp_bar",
			duration = 0
		})
	end
	return IngameMenuWidget
end


-- In-game pause menu extension. Only assigned D-pad directions run sequences.
local actions = {}
local groups = {}
local directions = {"Left", "Down", "Up", "Right"}
local stock = {Up=1, Down=2, Left=3, Right=4}
local defaults = {Left="BallistaLongReloadNacNoFastMag", Down="BallistaTityNac", Up="stock", Right="stock"}
local weaponGroups = {{"Snipers",{{"Ballista","ballista_mp"},{"DSR-50","dsr50_mp"},{"XPR-50","as50_mp"},{"SVU-AS","svu_mp"}}},{"Assault rifles",{{"MTAR","tar21_mp"},{"Type 25","type95_mp"},{"SWAT-556","sig556_mp"},{"FAL","sa58_mp"},{"M27","hk416_mp"},{"SCAR-H","scar_mp"},{"SMR","saritch_mp"},{"M8A1","xm8_mp"},{"AN-94","an94_mp"}}},{"SMGs",{{"MP7","mp7_mp"},{"PDW57","pdw57_mp"},{"Vector","vector_mp"},{"MSMC","insas_mp"},{"Chicom CQB","qcw05_mp"},{"Skorpion EVO","evoskorpion_mp"},{"Peacekeeper","peacekeeper_mp"}}},{"Shotguns",{{"Remington 870","870mcs_mp"},{"S12","saiga12_mp"},{"KSG","ksg_mp"},{"M1216","srm1216_mp"}}},{"LMGs",{{"MK48","mk48_mp"},{"QBB LSW","qbb95_mp"},{"LSAT","lsat_mp"},{"HAMR","hamr_mp"}}},{"Pistols",{{"Five-seven","fiveseven_mp"},{"TAC-45","fnp45_mp"},{"B23R","beretta93r_mp"},{"Executioner","judge_mp"},{"KAP40","kard_mp"}}}}
local presets = {{"Hybrid NAC","hybrid_nac","Laser Ballista + Hybrid Optic M8A1","Combat Axe + Shock Charge  /  Overkill"},{"R870 NAC","r870_nac","Laser DSR-50 + Remington 870 MCS","Shock Charge x2  /  Overkill"},{"Five-Seven Instaswap","fiveseven_instaswap","Laser Ballista + Extended Clip Five-seven","Shock Charge x2"},{"Select-Fire SMG","select_fire_smg","Laser DSR-50 + Select Fire MP7","Concussion x2  /  Overkill"},{"Tomahawk / Ballistic Knife","tomahawk_ballistic","Laser DSR-50 + Ballistic Knife","Combat Axe x2 + Shock Charge  /  Danger Close"}}
local delays = {38,50,76,78,82,88,90,108,110,114,118,120,122,126,128,130,132,140,144,170,176,182,188,194,214,222,258,264,276,288,308,314,326,600,682}
local savedVars = {"g_useholdspawndelay","perk_weapEquipmentUseMultiplier","perk_weapTossMultiplier"}

local function addAction(id, group, label, command)
    if not groups[group] then
        groups[group] = {}
    end
    actions[id] = {id=id, label=label, command=command, group=group}
    table.insert(groups[group], id)
end
addAction("Sprint","Swaps","Sprint","+forward;+breath_sprint;wait 10;-forward;-breath_sprint")
addAction("YY","Swaps","YY","weapnext;wait 2;weapnext;wait 2")
addAction("ShockChargeInstaswap","Swaps","Shock Charge Instaswap","weapnext;wait 2;+smoke;-smoke;wait 6;weapnext")
addAction("OtherTacticalInstaswap","Swaps","Other Tactical Instaswap","+smoke;-smoke;wait 10;weapnext;wait 2;weapnext")
addAction("SemtexInstaswap","Swaps","Semtex Instaswap","+frag;-frag;wait 10;weapnext;wait 2;weapnext")
addAction("TKInstaswap","Swaps","TK Instaswap","+frag;wait 10;weapnext;wait 6;weapnext;wait 2;-frag")
addAction("SemtexSealion","Swaps","Semtex Sealion","+frag;wait 20;weapnext;wait 2;-frag;wait 2;+frag;wait 20;weapnext;wait 4;-frag")
addAction("KnifeNac","Swaps","Knife NAC","+melee;-melee;wait 16;+smoke;-smoke")
addAction("FakeKnife","Swaps","Fake Knife","+usereload;-usereload;wait 2;+attack;-attack;wait 2;weapnext;wait 2;+melee;-melee;weapnext")
addAction("ShootFakeKnife","Swaps","Shoot Fake Knife","+attack;-attack;+usereload;-usereload;wait 2;weapnext;wait 2;+melee;-melee;weapnext")
addAction("HybridSwap","Swaps","Hybrid Swap","+speed_throw;wait 32;+breath_sprint;-breath_sprint;wait 2;weapnext;wait 10;-speed_throw")
addAction("HybridSwapQuickdraw","Swaps","Hybrid Swap Quickdraw","+speed_throw;wait 20;+breath_sprint;-breath_sprint;wait 2;weapnext;wait 10;-speed_throw")
addAction("GLCamoSwap","Swaps","GL Camo Swap","+attack;-attack;+activate;wait 2;-activate;wait 12;weapnext")
addAction("B23RDualWieldRunningManGlitch","Swaps","B23R Dual Wield Running Man Glitch","+speed_throw;-speed_throw;wait 2;+smoke;-smoke;wait 12;weapnext;wait 2;+forward;+breath_sprint;wait 22;-forward;-breath_sprint")
addAction("DSR50BoltReloadNac","DSR-50","DSR-50 Bolt Reload NAC","+attack;-attack;+usereload;-usereload;@W76@;weapnext")
addAction("DSR50LongReloadNac","DSR-50","DSR-50 Reload NAC (FASTMAG)","+usereload;-usereload;@W222@;weapnext")
addAction("DSR50LongReloadNacNoFastMag","DSR-50","DSR-50 Reload NAC (NOFASTMAG)","+usereload;-usereload;@W326@;weapnext")
addAction("DSR50Skree","DSR-50","DSR-50 Skree","weapnext;wait 2;weapnext;wait 74;+usereload;-usereload;wait 10;weapnext")
addAction("DSR50ShootNoMagReloadNac","DSR-50","DSR-50 Shoot No Mag Reload NAC","+attack;-attack;+usereload;-usereload;wait 2;weapnext;wait 2;weapnext;@W76@;weapnext")
addAction("BallistaBoltReloadNac","Ballista","Ballista Bolt Reload NAC","+attack;-attack;+usereload;-usereload;@W50@;weapnext")
addAction("BallistaLongReloadNac","Ballista","Ballista Reload NAC (FASTMAG)","+usereload;-usereload;@W194@;weapnext")
addAction("BallistaLongReloadNacNoFastMag","Ballista","Ballista Reload NAC (NOFASTMAG)","+usereload;-usereload;@W288@;weapnext")
addAction("BallistaTityNac","Ballista","Ballista Titty NAC","weapnext;wait 2;weapnext;wait 50;weapnext")
addAction("BallistaSkree","Ballista","Ballista Skree","weapnext;wait 2;weapnext;wait 48;+usereload;-usereload;wait 10;weapnext")
addAction("BallistaNoMagReloadNac","Ballista","Ballista No Mag Reload NAC","weapnext;wait 2;weapnext;@W50@;weapnext")
addAction("BallistaShootNoMagReloadNac","Ballista","Ballista Shoot No Mag Reload NAC","+attack;-attack;+usereload;-usereload;wait 2;weapnext;wait 2;weapnext;@W50@;weapnext")
addAction("SVUASReloadNac","Other snipers","SVU-AS Reload NAC (FASTMAG)","+usereload;-usereload;@W182@;weapnext")
addAction("SVUASAdalia","Other snipers","SVU-AS Adelia (FASTMAG)","+usereload;-usereload;@W182@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("SVUASReloadNacNoFastMag","Other snipers","SVU-AS Reload NAC (NOFASTMAG)","+usereload;-usereload;@W264@;weapnext")
addAction("SVUASAdaliaNoFastMag","Other snipers","SVU-AS Adelia (NOFASTMAG)","+usereload;-usereload;@W264@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("XPR50ReloadNac","Other snipers","XPR-50 Reload NAC (FASTMAG)","+usereload;-usereload;@W182@;weapnext")
addAction("XPR50Adalia","Other snipers","XPR-50 Adelia (FASTMAG)","+usereload;-usereload;@W108@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("XPR50ReloadNacNoFastMag","Other snipers","XPR-50 Reload NAC (NOFASTMAG)","+usereload;-usereload;@W308@;weapnext")
addAction("XPR50AdaliaNoFastMag","Other snipers","XPR-50 Adelia (NOFASTMAG)","+usereload;-usereload;@W308@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("BoltSniperDiveStall","Other snipers","Bolt Sniper Dive Stall","+attack;-attack;+usereload;-usereload;wait 2;weapnext;wait 2;weapnext;wait 2;+forward;+breath_sprint;wait 40;+stance;wait 40;-stance;-forward;-breath_sprint;wait 40;+attack;wait 10;-attack")
addAction("MoniNac","Shotguns","Moni NAC","+attack;-attack;+usereload;-usereload;wait 2;weapnext")
addAction("MoniAdalia","Shotguns","Moni Adelia","+attack;-attack;+usereload;-usereload;wait 2;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("RemingtonShootTityNac","Shotguns","Remington Shoot Titty NAC","+attack;-attack;wait 28;weapnext")
addAction("RemingtonReloadNac","Shotguns","Remington Reload NAC","+usereload;-usereload;@W88@;weapnext")
addAction("RemingtonAdalia","Shotguns","Remington Adelia","+usereload;-usereload;@W88@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("RemingtonPumpReloadNac","Shotguns","Remington Pump Reload NAC","+attack;-attack;+usereload;-usereload;@W90@;weapnext")
addAction("RemingtonPumpAdalia","Shotguns","Remington Pump Adelia","+attack;-attack;+usereload;-usereload;@W90@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("S12ReloadNac","Shotguns","S12 Reload NAC (FASTMAG)","+usereload;-usereload;@W194@;weapnext")
addAction("S12Adalia","Shotguns","S12 Adelia (FASTMAG)","+usereload;-usereload;@W194@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("S12ReloadNacNoFastMag","Shotguns","S12 Reload NAC (NOFASTMAG)","+usereload;-usereload;@W288@;weapnext")
addAction("S12AdaliaNoFastMag","Shotguns","S12 Adelia (NOFASTMAG)","+usereload;-usereload;@W288@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("KSGReloadNac","Shotguns","KSG Reload NAC","+usereload;-usereload;@W76@;weapnext")
addAction("KSGAdalia","Shotguns","KSG Adelia","+usereload;-usereload;@W76@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("KSGPumpReloadNac","Shotguns","KSG Pump Reload NAC","+attack;-attack;+usereload;-usereload;@W78@;weapnext")
addAction("KSGPumpAdalia","Shotguns","KSG Pump Adelia","+usereload;-usereload;@W78@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("M1216ShootTityNac","Shotguns","M1216 Shoot Titty NAC","+attack;-attack;wait 42;weapnext")
addAction("M1216TityNac","Shotguns","M1216 Titty NAC","weapnext;wait 2;weapnext;wait 26;weapnext")
addAction("M1216ReloadNac","Shotguns","M1216 Reload NAC (FASTMAG)","+usereload;-usereload;@W176@;weapnext")
addAction("M1216Adalia","Shotguns","M1216 Adelia (FASTMAG)","+usereload;-usereload;@W176@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("M1216ReloadNacNoFastMag","Shotguns","M1216 Reload NAC (NOFASTMAG)","+usereload;-usereload;@W258@;weapnext")
addAction("M1216AdaliaNoFastMag","Shotguns","M1216 Adelia (NOFASTMAG)","+usereload;-usereload;@W108@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("MTARReloadNac","Assault rifles","MTAR Reload NAC (FASTMAG)","+usereload;-usereload;@W108@;weapnext")
addAction("MTARAdalia","Assault rifles","MTAR Adelia (FASTMAG)","+usereload;-usereload;@W108@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("Type25ReloadNac","Assault rifles","Type25 Reload NAC (FASTMAG)","+usereload;-usereload;@W130@;weapnext")
addAction("Type25Adalia","Assault rifles","Type25 Adelia (FASTMAG)","+usereload;-usereload;@W130@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("Swatt556ReloadNac","Assault rifles","SWAT-556 Reload NAC (FASTMAG)","+usereload;-usereload;@W118@;weapnext")
addAction("Swatt556Adalia","Assault rifles","SWAT-556 Adelia (FASTMAG)","+usereload;-usereload;@W118@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("FalOSWReloadNac","Assault rifles","Fal OSW Reload NAC (FASTMAG)","+usereload;-usereload;@W128@;weapnext")
addAction("FalOSWAdalia","Assault rifles","Fal OSW Adelia (FASTMAG)","+usereload;-usereload;@W128@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("M27ReloadNac","Assault rifles","M27 Reload NAC (FASTMAG)","+usereload;-usereload;@W120@;weapnext")
addAction("M27Adalia","Assault rifles","M27 Adelia (FASTMAG)","+usereload;-usereload;@W120@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("ScarHReloadNac","Assault rifles","Scar H Reload NAC (FASTMAG)","+usereload;-usereload;@W118@;weapnext")
addAction("ScarHAdalia","Assault rifles","Scar H Adelia (FASTMAG)","+usereload;-usereload;@W118@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("SMRReloadNac","Assault rifles","SMR Reload NAC (FASTMAG)","+usereload;-usereload;@W170@;weapnext")
addAction("SMRAdalia","Assault rifles","SMR Adelia (FASTMAG)","+usereload;-usereload;@W170@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("M8A1ReloadNac","Assault rifles","M8 A1 Reload NAC (FASTMAG)","+usereload;-usereload;@W140@;weapnext")
addAction("M8A1Adalia","Assault rifles","M8 A1 Adelia (FASTMAG)","+usereload;-usereload;@W140@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("AN94ReloadNac","Assault rifles","AN94 Reload NAC (FASTMAG)","+usereload;-usereload;@W114@;weapnext")
addAction("AN94Adalia","Assault rifles","AN94 Adelia (FASTMAG)","+usereload;-usereload;@W114@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("MP7ReloadNac","SMGs","MP7 Reload NAC (FASTMAG)","+usereload;-usereload;@W110@;weapnext")
addAction("MP7Adalia","SMGs","MP7 Adelia (FASTMAG)","+usereload;-usereload;@W110@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("PDW57ReloadNac","SMGs","PDW57 Reload NAC (FASTMAG)","+usereload;-usereload;@W144@;weapnext")
addAction("PDW57Adalia","SMGs","PDW57 Adelia (FASTMAG)","+usereload;-usereload;@W144@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("VectorK10ReloadNac","SMGs","Vector K10 Reload NAC (FASTMAG)","+usereload;-usereload;@W108@;weapnext")
addAction("VectorK10Adalia","SMGs","Vector K10 Adelia (FASTMAG)","+usereload;-usereload;@W108@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("MSMCReloadNac","SMGs","MSMC Reload NAC (FASTMAG)","+usereload;-usereload;@W122@;weapnext")
addAction("MSMCAdalia","SMGs","MSMC Adelia (FASTMAG)","+usereload;-usereload;@W122@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("ChicomReloadNac","SMGs","Chicom Reload NAC (FASTMAG)","+usereload;-usereload;@W132@;weapnext")
addAction("ChicomAdalia","SMGs","Chicom Adelia (FASTMAG)","+usereload;-usereload;@W132@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("ScorpionReloadNac","SMGs","Scorpion Reload NAC (FASTMAG)","+usereload;-usereload;@W118@;weapnext")
addAction("ScorpionAdalia","SMGs","Scorpion Adelia (FASTMAG)","+usereload;-usereload;@W118@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("PeacekeeperReloadNac","SMGs","Peacekeeper Reload NAC (FASTMAG)","+usereload;-usereload;@W114@;weapnext")
addAction("PeacekeeperAdalia","SMGs","Peacekeeper Adelia (FASTMAG)","+usereload;-usereload;@W114@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("MK48ReloadNac","LMGs","MK48 Reload NAC (NOFASTMAG)","+usereload;-usereload;@W682@;weapnext")
addAction("MK48Adalia","LMGs","MK48 Adelia (NOFASTMAG)","+usereload;-usereload;@W682@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("QBBLSWReloadNac","LMGs","QBBLSW Reload NAC (NOFASTMAG)","+usereload;-usereload;@W308@;weapnext")
addAction("QBBLSWAdalia","LMGs","QBBLSW Adelia (NOFASTMAG)","+usereload;-usereload;@W308@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("LSATReloadNac","LMGs","LSAT Reload NAC (NOFASTMAG)","+usereload;-usereload;@W600@;weapnext")
addAction("LSATAdalia","LMGs","LSAT Adelia (NOFASTMAG)","+usereload;-usereload;@W600@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("HAMRReloadNac","LMGs","HAMR Reload NAC (NOFASTMAG)","+usereload;-usereload;@W314@;weapnext")
addAction("HAMRAdalia","LMGs","HAMR Adelia (NOFASTMAG)","+usereload;-usereload;@W314@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("FiveSevenReloadNac","Pistols","Five Seven Reload NAC (FASTMAG)","+usereload;-usereload;@W82@;weapnext")
addAction("FiveSevenAdalia","Pistols","Five Seven Adelia (FASTMAG)","+usereload;-usereload;@W82@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("FiveSevenReloadNacNoFastMag","Pistols","Five Seven Reload NAC (NOFASTMAG)","+usereload;-usereload;@W114@;weapnext")
addAction("FiveSevenAdaliaNoFastMag","Pistols","Five Seven Adelia (NOFASTMAG)","+usereload;-usereload;@W114@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("Tac45ReloadNac","Pistols","Tac45 Reload NAC (FASTMAG)","+usereload;-usereload;@W88@;weapnext")
addAction("Tac45Adalia","Pistols","Tac45 Adelia (FASTMAG)","+usereload;-usereload;@W88@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("Tac45ReloadNacNoFastMag","Pistols","Tac45 Reload NAC (NOFASTMAG)","+usereload;-usereload;@W120@;weapnext")
addAction("Tac45AdaliaNoFastMag","Pistols","Tac45 Adelia (NOFASTMAG)","+usereload;-usereload;@W120@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("B23RReloadNac","Pistols","B23R Reload NAC (FASTMAG)","+usereload;-usereload;@W82@;weapnext")
addAction("B23RAdalia","Pistols","B23R Adelia (FASTMAG)","+usereload;-usereload;@W82@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("B23RReloadNacNoFastMag","Pistols","B23R Reload NAC (NOFASTMAG)","+usereload;-usereload;@W120@;weapnext")
addAction("B23RAdaliaNoFastMag","Pistols","B23R Adelia (NOFASTMAG)","+usereload;-usereload;@W120@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("ExcecutionerReloadNac","Pistols","Executioner Reload NAC","+usereload;-usereload;@W214@;weapnext")
addAction("ExcecutionerAdalia","Pistols","Executioner Adelia","+usereload;-usereload;@W214@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("Kap40ReloadNac","Pistols","Kap40 Reload NAC (FASTMAG)","+usereload;-usereload;@W76@;weapnext")
addAction("Kap40Adalia","Pistols","Kap40 Adelia (FASTMAG)","+usereload;-usereload;@W76@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("Kap40ReloadNacNoFastMag","Pistols","Kap40 Reload NAC (NOFASTMAG)","+usereload;-usereload;@W108@;weapnext")
addAction("Kap40AdaliaNoFastMag","Pistols","Kap40 Adelia (NOFASTMAG)","+usereload;-usereload;@W108@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("RPGReloadNac","Launchers and specials","RPG Reload NAC","weapnext;wait 2;weapnext;@W188@;weapnext")
addAction("RPGAdalia","Launchers and specials","RPG Adelia","weapnext;wait 2;weapnext;@W188@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("RPGFastSwap","Launchers and specials","RPG Fast Swap","+attack;-attack;wait 48;weapnext")
addAction("SMAWReloadNac","Launchers and specials","SMAW Reload NAC","weapnext;wait 2;weapnext;@W126@;weapnext")
addAction("SMAWAdalia","Launchers and specials","SMAW Adelia","weapnext;wait 2;weapnext;@W126@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("WarMachineReloadNac","Launchers and specials","War Machine Reload NAC","+attack;-attack;wait 10;+usereload;-usereload;@W276@;weapnext")
addAction("WarMachineAdalia","Launchers and specials","War Machine Adelia","+attack;-attack;wait 10;+usereload;-usereload;@W276@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("CrossbowReloadNac","Launchers and specials","Crossbow Reload NAC","+usereload;-usereload;@W188@;weapnext")
addAction("CrossbowAdalia","Launchers and specials","Crossbow Adelia","+usereload;-usereload;@W188@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("BallisticKnifeReloadNac","Launchers and specials","Ballistic Knife Reload NAC","+attack;-attack;+usereload;-usereload;@W38@;weapnext")
addAction("BallisticKnifeAdalia","Launchers and specials","Ballistic Knife Adelia","+attack;-attack;@W82@;+forward;+breath_sprint;@H@;-forward;-breath_sprint")
addAction("PickupFastLethal","Pickups - Fast Hands","Pickup Fast Lethal","g_useholdspawndelay 0;+attack;-attack;wait 2;+reload;-reload;@PICK@;+activate;wait 2;-activate;wait 2;+frag;-frag;vstr mm_restore_g_useholdspawndelay")
addAction("PickupFastTactical","Pickups - Fast Hands","Pickup Fast Tactical","g_useholdspawndelay 0;+attack;-attack;wait 2;+reload;-reload;@PICK@;+activate;wait 2;-activate;wait 2;+smoke;-smoke;vstr mm_restore_g_useholdspawndelay")
addAction("PickupGrenadeFastTactical","Pickups - Fast Hands","Pickup Grenade Fast Tactical","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 0.6;perk_weapTossMultiplier 0.5;+activate;-activate;wait 2;+frag;-frag;wait 64;+smoke;-smoke;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupSemtexFastTactical","Pickups - Fast Hands","Pickup Semtex Fast Tactical","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 0.6;perk_weapTossMultiplier 0.5;+activate;-activate;wait 2;+frag;-frag;wait 66;+smoke;-smoke;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupTKFastTactical","Pickups - Fast Hands","Pickup TK Fast Tactical","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 0.6;perk_weapTossMultiplier 0.5;+activate;-activate;wait 2;+frag;-frag;wait 26;+smoke;-smoke;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupBBettyFastTactical","Pickups - Fast Hands","Pickup B Betty Fast Tactical","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 0.6;perk_weapTossMultiplier 0.5;+activate;-activate;wait 2;+frag;-frag;wait 52;+smoke;-smoke;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupC4FastTactical","Pickups - Fast Hands","Pickup C4 Fast Tactical","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 0.6;perk_weapTossMultiplier 0.5;+activate;-activate;wait 2;+frag;-frag;wait 52;+smoke;-smoke;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupClaymoreFastTactical","Pickups - Fast Hands","Pickup Claymore Fast Tactical","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 0.6;perk_weapTossMultiplier 0.5;+activate;-activate;wait 2;+frag;-frag;wait 56;+smoke;-smoke;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupConcussionFastLethal","Pickups - Fast Hands","Pickup Concussion Fast Lethal","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 0.6;perk_weapTossMultiplier 0.5;+activate;-activate;wait 2;+smoke;-smoke;wait 60;+frag;-frag;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupSmokeFastLethal","Pickups - Fast Hands","Pickup Smoke Fast Lethal","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 0.6;perk_weapTossMultiplier 0.5;+activate;-activate;wait 2;+smoke;-smoke;wait 40;+frag;-frag;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupSensorFastLethal","Pickups - Fast Hands","Pickup Sensor Fast Lethal","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 0.6;perk_weapTossMultiplier 0.5;+activate;-activate;wait 2;+smoke;-smoke;wait 58;+frag;-frag;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupEMPFastLethal","Pickups - Fast Hands","Pickup EMP Fast Lethal","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 0.6;perk_weapTossMultiplier 0.5;+activate;-activate;wait 2;+smoke;-smoke;wait 82;+frag;-frag;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupShockChargeFastLethal","Pickups - Fast Hands","Pickup Shock Charge Fast Lethal","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 0.6;perk_weapTossMultiplier 0.5;+activate;-activate;wait 2;+smoke;-smoke;wait 72;+frag;-frag;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupBlackHatFastLethal","Pickups - Fast Hands","Pickup Black Hat Fast Lethal","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 0.6;perk_weapTossMultiplier 0.5;+activate;-activate;wait 2;+smoke;-smoke;wait 44;+frag;-frag;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupFlashFastLethal","Pickups - Fast Hands","Pickup Flash Fast Lethal","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 0.6;perk_weapTossMultiplier 0.5;+activate;-activate;wait 2;+smoke;-smoke;wait 60;+frag;-frag;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupTrophyFastLethal","Pickups - Fast Hands","Pickup Trophy Fast Lethal","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 0.6;perk_weapTossMultiplier 0.5;+activate;-activate;wait 2;+smoke;-smoke;wait 104;+frag;-frag;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupGrenadeFastTacticalTough","Pickups - Toughness","Pickup Grenade Fast Tactical (Toughness)","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 1;perk_weapTossMultiplier 1;+activate;-activate;wait 2;+frag;-frag;wait 120;+smoke;-smoke;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupSemtexFastTacticalTough","Pickups - Toughness","Pickup Semtex Fast Tactical (Toughness)","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 1;perk_weapTossMultiplier 1;+activate;-activate;wait 2;+frag;-frag;wait 126;+smoke;-smoke;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupTKFastTacticalTough","Pickups - Toughness","Pickup TK Fast Tactical (Toughness)","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 1;perk_weapTossMultiplier 1;+activate;-activate;wait 2;+frag;-frag;wait 48;+smoke;-smoke;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupBBettyFastTacticalTough","Pickups - Toughness","Pickup B Betty Fast Tactical (Toughness)","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 1;perk_weapTossMultiplier 1;+activate;-activate;wait 2;+frag;-frag;wait 82;+smoke;-smoke;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupC4FastTacticalTough","Pickups - Toughness","Pickup C4 Fast Tactical (Toughness)","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 1;perk_weapTossMultiplier 1;+activate;-activate;wait 2;+frag;-frag;wait 82;+smoke;-smoke;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupClaymoreFastTacticalTough","Pickups - Toughness","Pickup Claymore Fast Tactical (Toughness)","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 1;perk_weapTossMultiplier 1;+activate;-activate;wait 2;+frag;-frag;wait 90;+smoke;-smoke;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupConcussionFastLethalTough","Pickups - Toughness","Pickup Concussion Fast Lethal (Toughness)","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 1;perk_weapTossMultiplier 1;+activate;-activate;wait 2;+smoke;-smoke;wait 112;+frag;-frag;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupSmokeFastLethalTough","Pickups - Toughness","Pickup Smoke Fast Lethal (Toughness)","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 1;perk_weapTossMultiplier 1;+activate;-activate;wait 2;+smoke;-smoke;wait 68;+frag;-frag;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupSensorFastLethalTough","Pickups - Toughness","Pickup Sensor Fast Lethal (Toughness)","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 1;perk_weapTossMultiplier 1;+activate;-activate;wait 2;+smoke;-smoke;wait 96;+frag;-frag;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupEMPFastLethalTough","Pickups - Toughness","Pickup EMP Fast Lethal (Toughness)","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 1;perk_weapTossMultiplier 1;+activate;-activate;wait 2;+smoke;-smoke;wait 156;+frag;-frag;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupShockChargeFastLethalTough","Pickups - Toughness","Pickup Shock Charge Fast Lethal (Toughness)","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 1;perk_weapTossMultiplier 1;+activate;-activate;wait 2;+smoke;-smoke;wait 136;+frag;-frag;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupBlackHatFastLethalTough","Pickups - Toughness","Pickup Black Hat Fast Lethal (Toughness)","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 1;perk_weapTossMultiplier 1;+activate;-activate;wait 2;+smoke;-smoke;wait 68;+frag;-frag;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupFlashFastLethalTough","Pickups - Toughness","Pickup Flash Fast Lethal (Toughness)","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 1;perk_weapTossMultiplier 1;+activate;-activate;wait 2;+smoke;-smoke;wait 132;+frag;-frag;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("PickupTrophyFastLethalTough","Pickups - Toughness","Pickup Trophy Fast Lethal (Toughness)","g_useholdspawndelay 0;perk_weapEquipmentUseMultiplier 1;perk_weapTossMultiplier 1;+activate;-activate;wait 2;+smoke;-smoke;wait 170;+frag;-frag;vstr mm_restore_g_useholdspawndelay;vstr mm_restore_perk_weapEquipmentUseMultiplier;vstr mm_restore_perk_weapTossMultiplier")
addAction("nac","Swaps","NAC Swap","set mm_req_@SLOT@ nac")
addAction("onekill","Shortcuts","Fast Last","set mm_req_@SLOT@ onekill")
addAction("save","Shortcuts","Save position","set mm_req_@SLOT@ save")
addAction("load","Shortcuts","Load position","set mm_req_@SLOT@ load")
addAction("bot","Shortcuts","Add a bot","set mm_req_@SLOT@ bot")
addAction("freeze","Shortcuts","Freeze bots","set mm_req_@SLOT@ freeze")
addAction("unfreeze","Shortcuts","Unfreeze bots","set mm_req_@SLOT@ unfreeze")
addAction("botsHere","Shortcuts","Move bots to crosshair","set mm_req_@SLOT@ botsHere")
addAction("kickbots","Shortcuts","Remove bots","set mm_req_@SLOT@ kickbots")
addAction("knives","Shortcuts","Knives-only bots","set mm_req_@SLOT@ knives")
addAction("canswap","Shortcuts","Drop canswap","set mm_req_@SLOT@ canswap")


local function read(name)
    return UIExpression.DvarString(nil, name) or ""
end
local function remember(controller, key, value)
    Engine.SetDvar(key, tostring(value))
    Engine.Exec(controller, "seta " .. key .. " " .. tostring(value))
end
local function chosen(dir)
    local key = read("mm_pick_" .. dir)
    if key == "" then return defaults[dir] end
    if actions[key] then return key end
    return "stock"
end
local function setting(name, values, fallback)
    local value = tonumber(read(name))
    for _,n in ipairs(values) do if value == n then return n end end
    return fallback
end
local trims = {-4,-2,-1,0,1,2,4}
local holds = {6,8,10,12,14}
local function timing(dir, command)
    command = string.gsub(command, "@SLOT@", dir)
    local trim = setting("mm_frame_trim", trims, 0)
    local hold = setting("mm_sprint_hold", holds, 10)
    local delay = setting("mm_delay_" .. dir, delays, 288)
    command = string.gsub(command, "@PICK@", "wait " .. math.max(1,delay-4))
    command = string.gsub(command, "@W(%d+)@", function(n) return "wait " .. math.max(1,tonumber(n)+trim) end)
    command = string.gsub(command, "@H@", "wait " .. hold)
    return command
end
local function apply(controller, dir, id)
    local key = "DPAD_" .. string.upper(dir)
    local bind = "+actionslot " .. stock[dir]
    if id ~= "stock" then
        local body = timing(dir, actions[id].command)
        local chunks, chunk = {}, ""
        for cmd in string.gmatch(body, "[^;]+") do
            if #chunk + #cmd + 1 > 150 then
                table.insert(chunks,chunk)
                chunk = ""
            end
            if chunk ~= "" then chunk = chunk .. ";" end
            chunk = chunk .. cmd
        end
        if chunk ~= "" then table.insert(chunks,chunk) end
        local chain = {}
        for i,part in ipairs(chunks) do
            local var = "mm_seq_" .. dir .. i
            Engine.Exec(controller, 'seta ' .. var .. ' "' .. part .. '"')
            table.insert(chain, "vstr " .. var)
        end
        Engine.Exec(controller, 'seta mm_do_' .. dir .. ' "' .. table.concat(chain,";") .. '"')
        bind = "vstr mm_do_" .. dir
    end
    local instruction = 'bind ' .. key .. ' "' .. bind .. '"'
    local mode = id == "stock" and "stock" or "script"
    Engine.Exec(controller, 'seta mm_apply_' .. dir .. ' "exec mm_' .. string.lower(dir) .. '_' .. mode .. '.cfg"')
    Engine.Exec(controller, instruction)
end
local function restoreBindings(controller)
    for _,dir in ipairs(directions) do
        local id = chosen(dir)
        local saved = read("mm_pick_" .. dir)
        if saved ~= "" and saved ~= id then
            remember(controller,"mm_pick_" .. dir,id)
        end
        apply(controller,dir,id)
    end
end
local capturedDefaults = {}
CoD.Class.SyncModellos = function(controller)
    -- Keep the baseline even if the pause menu opens during an input sequence.
    for _,key in ipairs(savedVars) do
        if not capturedDefaults[key] then
            local value = tonumber(read(key))
            if value then
                Engine.Exec(controller, 'seta mm_restore_' .. key .. ' "' .. key .. ' ' .. tostring(value) .. '"')
                capturedDefaults[key] = true
            end
        end
    end
    if tonumber(read("com_maxfps")) ~= 59 then Engine.SetDvar("com_maxfps", "59") end
    restoreBindings(controller)
    Engine.Exec(controller,"exec modellos_controls.cfg")
end
if CoD.isMultiplayer and not CoD.isZombie and CoD.isHost() then CoD.Class.SyncModellos(0) end

local function request(controller, id)
    Engine.SetDvar("mm_req_Menu", id)
end
local function nameOf(id)
    if id == "stock" then return "Stock action" end
    return actions[id].label
end

local weaponNames = {}
for _, group in ipairs(weaponGroups) do
    for _, weapon in ipairs(group[2]) do
        weaponNames[weapon[2]] = weapon[1]
    end
end

local function checkBindSetup(dir)
    local held = read("mm_held_weapon")
    local base = held:match("^[^+]+")
    if not base or base == "none" then return "Hold the weapon you want to check" end
    local name = weaponNames[base] or "Current weapon"
    local fast = (held .. "+"):find("+dualclip+", 1, true) ~= nil
    local mag = fast and "(FASTMAG)" or "(NOFASTMAG)"
    local info = name .. " " .. mag
    local bind = actions[chosen(dir)]
    if not bind then return info .. "  |  Stock action" end
    if bind.group == "Ballista" and base ~= "ballista_mp" then return info .. "  |  Equip Ballista" end
    if bind.group == "DSR-50" and base ~= "dsr50_mp" then return info .. "  |  Equip DSR-50" end
    local required = bind.label:match("%((NOFASTMAG)%)") or bind.label:match("%((FASTMAG)%)")
    if required and required ~= (fast and "FASTMAG" or "NOFASTMAG") then
        return info .. "  |  Bind needs " .. required
    end
    if required then return info .. "  |  Fastmag matches" end
    return info .. "  |  No Fastmag requirement"
end

local function newPadCard(menu)
    local card=LUI.UIElement.new()
    card:setLeftRight(true,false,410,628)
    card:setTopBottom(true,false,67,226)
    menu:addElement(card)
    local function rectangle(x,y,w,h,r,g,b)
        local image=LUI.UIImage.new()
        image:setLeftRight(true,false,x,x+w)
        image:setTopBottom(true,false,y,y+h)
        image:setRGB(r,g,b)
        card:addElement(image)
        return image
    end
    local function line(y,h,r,g,b)
        local label=LUI.UIText.new()
        label:setLeftRight(true,false,5,213)
        label:setTopBottom(true,false,y,y+h)
        label:setFont(CoD.fonts.Condensed)
        label:setAlignment(LUI.Alignment.Center)
        label:setRGB(r,g,b)
        card:addElement(label)
        return label
    end
    rectangle(0,0,218,159,0.09,0.08,0.17)
    rectangle(0,0,218,29,0.18,0.10,0.29)
    rectangle(0,29,218,1,0.69,0.32,0.94)
    local title=line(4,20,0.87,0.92,0.94)
    rectangle(102,58,14,14,0.16,0.20,0.23)
    local keys={
        Up=rectangle(100,37,18,20,0,0,0), Down=rectangle(100,73,18,20,0,0,0),
        Left=rectangle(80,56,20,18,0,0,0), Right=rectangle(118,56,20,18,0,0,0)
    }
    local caption={line(97,19,1,0.84,0.60),line(116,19,1,0.84,0.60),line(135,19,1,0.84,0.60)}
    return function(visible,dir)
        card:setAlpha(visible and 1 or 0)
        if not visible then return end
        for direction,key in pairs(keys) do
            if direction==dir then key:setRGB(1,0.64,0.22)
            elseif chosen(direction)=="stock" then key:setRGB(0.31,0.36,0.40)
            else key:setRGB(0.26,0.67,0.70) end
        end
        title:setText(dir and ("D-pad " .. dir) or "D-pad bindings")
        local label=dir and nameOf(chosen(dir)) or "Choose a direction"
        local words, attachment=label:match("^(.-) (%(.*%))$")
        local lines={""}
        for word in (words or label):gmatch("%S+") do
            local last=lines[#lines]
            if last=="" then lines[#lines]=word
            elseif #last+#word+1<=21 then lines[#lines]=last .. " " .. word
            else table.insert(lines,word) end
        end
        if attachment then table.insert(lines,attachment) end
        for i,part in ipairs(caption) do part:setText(lines[i] or "") end
    end
end

LUI.createMenu.Modellos = function(controller)
    local menu = CoD.Menu.New("Modellos")
    menu.m_ownerController = controller
    local panel = LUI.UIImage.new()
    panel:setRGB(0.032,0.029,0.073)
    panel:setAlpha(0.98)
    menu:addElement(panel)
    local function band(r,g,b,opacity)
        local image=LUI.UIImage.new()
        image:setRGB(r,g,b)
        image:setAlpha(opacity)
        menu:addElement(image)
        return image
    end
    local header=band(0.15,0.07,0.27,1)
    local rule=band(0.78,0.35,1,1)
    local accent=band(0.38,0.95,1,1)
    accent:setLeftRight(true,false,-16,-11)
    accent:setTopBottom(true,false,-12,49)
    local footer=band(0.085,0.063,0.15,1)
    local footerRule=band(0.27,0.19,0.38,1)
    local pageMark=LUI.UIText.new()
    pageMark:setAlignment(LUI.Alignment.Right)
    pageMark:setFont(CoD.fonts.Condensed)
    pageMark:setRGB(0.84,0.76,0.96)
    pageMark:setTopBottom(true,false,24,42)
    menu:addElement(pageMark)
    menu:addBackButton()
    if menu.addSelectButton then menu:addSelectButton() end
    local heading = LUI.UIText.new()
    heading:setLeftRight(true,false,0,620)
    heading:setAlignment(LUI.Alignment.Left)
    heading:setFont(CoD.fonts.Condensed)
    heading:setRGB(0.95,0.98,1)
    menu:addElement(heading)
    local crumb=LUI.UIText.new()
    crumb:setLeftRight(true,false,0,600)
    crumb:setTopBottom(true,false,-8,9)
    crumb:setAlignment(LUI.Alignment.Left)
    crumb:setFont(CoD.fonts.Condensed)
    crumb:setRGB(0.48,0.88,0.84)
    menu:addElement(crumb)
    local status = LUI.UIText.new()
    status:setAlignment(LUI.Alignment.Left)
    status:setFont(CoD.fonts.Condensed)
    status:setRGB(0.89,0.85,0.99)
    menu:addElement(status)
    local presetInfo = {}
    for i=1,2 do
        local line=LUI.UIText.new()
        line:setAlignment(LUI.Alignment.Left)
        line:setFont(CoD.fonts.Condensed)
        line:setRGB(0.78,0.68,0.94)
        menu:addElement(line)
        presetInfo[i]=line
    end
    local paintPad=newPadCard(menu)
    local focusRows, focused, inlineScore, lastFeedback, lastScore
    local list, stack, current
    stack = {}
    local draw, openPage, back, buttons, assign, pickGroup, pickAction, pickDelay, timingPage
    local theme = {
        ["Main Menu"]={0.32,0.98,0.87},
        Trickshotting={0.86,0.48,1},
        Players={0.39,0.79,1},
        Bots={1,0.70,0.37},
        ["Fast Restart"]={1,0.53,0.57}
    }
    local function row(label, action, hint, feedbackKey, marker)
        return {label=label, action=action, hint=hint, feedbackKey=feedbackKey, marker=marker}
    end
    local function show(title, rows, dir, feedbackKey)
        openPage({title=title,rows=rows,page=1,focus=1,dir=dir or (current and current.dir),feedbackKey=feedbackKey})
    end
    local function feedback()
        local selected = focusRows[focused]
        local item = selected and selected.item
        if item and item.feedbackKey then
            local message = read(item.feedbackKey)
            if message ~= "" then
                if item.feedbackKey == "mm_last_status" and message:match("^Fast Last ready") then
                    return "One kill from the score limit"
                end
                return message
            end
        end
        if current.title == "Bots" then return read("mm_bot_status") end
        if type(current.feedbackKey) == "function" then return current.feedbackKey() end
        if current.feedbackKey then
            local message=read(current.feedbackKey)
            if message~="" then return message end
        end
        return item and item.hint or ""
    end
    local function updateFeedback()
        local message=feedback()
        local score=inlineScore and read("mm_last_status"):match("^Fast Last ready%s*(%d+%s*/%s*%d+)$") or ""
        if message~=lastFeedback then status:setText(message); lastFeedback=message end
        if inlineScore and score~=lastScore then inlineScore:setText(score); lastScore=score end
        local selected = focusRows[focused]
        local loadout = selected and selected.item.loadout
        for i,line in ipairs(presetInfo) do
            local detail = loadout and loadout[i+2] or ""
            if line.mmDetail ~= detail then
                line:setText(detail)
                line.mmDetail=detail
            end
        end
    end
    draw = function()
        if list then list:close() end
        local withPad = current.title == "Binds" or current.dir ~= nil
        local width = withPad and 640 or 442
        focusRows={}
        focused=current.focus
        inlineScore=nil
        lastFeedback=nil
        lastScore=nil
        paintPad(withPad,current.title=="Binds" and directions[focused] or current.dir)
        local top = 65
        local section = #stack >= 2 and stack[2].title or current.title
        local color = theme[section] or theme["Main Menu"]
        rule:setRGB(color[1],color[2],color[3])
        accent:setRGB(color[1],color[2],color[3])
        panel:setLeftRight(true,false,-16,width)
        header:setLeftRight(true,false,-16,width)
        header:setTopBottom(true,false,-12,49)
        rule:setLeftRight(true,false,-16,width)
        rule:setTopBottom(true,false,49,50)
        list = CoD.ButtonList.new({leftAnchor=true,rightAnchor=false,left=0,right=withPad and 395 or width-12,topAnchor=true,bottomAnchor=false,top=top,bottom=580})
        menu:addElement(list)
        local perPage = (#stack == 0 or current.feedbackKey == "mm_player_status" or current.title=="Bots") and 9 or 7
        local pages = math.max(1, math.ceil(#current.rows/perPage))
        local parent=stack[#stack]
        crumb:setText(parent and ("MODELLOS MOD  /  " .. string.upper(parent.title)) or "MODELLOS MOD")
        crumb:setRGB(color[1],color[2],color[3])
        heading:setText(current.title)
        heading:setTopBottom(true,false,12,43)
        heading:setLeftRight(true,false,0,width-(pages>1 and 85 or 12))
        pageMark:setLeftRight(true,false,width-80,width-13)
        pageMark:setText(pages>1 and ("PAGE " .. current.page .. " / " .. pages) or "")
        local count = math.min(perPage,#current.rows - (current.page - 1)*perPage)
        if current.page < pages then count = count + 1 end
        if current.page > 1 then count = count + 1 end
        local bottom = math.max(withPad and 236 or 0,top + count * (CoD.CoD9Button.Height + 10) + 3)
        local detailHeight = current.title=="Preset Classes" and 38 or 0
        footerRule:setLeftRight(true,false,-16,width)
        footerRule:setTopBottom(true,false,bottom,bottom+1)
        footer:setLeftRight(true,false,-16,width)
        footer:setTopBottom(true,false,bottom+1,bottom+33+detailHeight)
        for i,line in ipairs(presetInfo) do
            line:setLeftRight(true,false,0,width-12)
            line:setTopBottom(true,false,bottom+4+(i-1)*18,bottom+22+(i-1)*18)
        end
        status:setLeftRight(true,false,0,width-12)
        status:setTopBottom(true,false,bottom+6+detailHeight,bottom+26+detailHeight)
        panel:setTopBottom(true,false,-12,bottom+33+detailHeight)
        local visible = {}
        local function button(label, item)
            local index = #visible + 1
            if index > 1 then list:addSpacer(5) end
            local b = list:addButton(label)
            visible[index] = b
            local fill=LUI.UIElement.new()
            fill:setLeftRight(true,false,-7,withPad and 394 or width-10)
            fill:setTopBottom(true,true,0,0)
            b:addElement(fill)
            local surface=LUI.UIImage.new()
            surface:setLeftRight(true,true,0,0)
            surface:setTopBottom(true,true,0,0)
            surface:setRGB(0.16+color[1]*0.10,0.09+color[2]*0.13,0.24+color[3]*0.13)
            fill:addElement(surface)
            local edge=LUI.UIImage.new()
            edge:setLeftRight(true,false,0,5)
            edge:setTopBottom(true,true,0,0)
            edge:setRGB(color[1],color[2],color[3])
            fill:addElement(edge)
            local ink=LUI.UIText.new()
            ink:setLeftRight(true,true,8,-2)
            ink:setTopBottom(true,true,0,0)
            ink:setAlignment(LUI.Alignment.Left)
            ink:setFont(CoD.fonts.Condensed)
            ink:setRGB(1,1,1)
            ink:setText(label)
            fill:addElement(ink)
            fill:setAlpha(index==focused and 1 or 0)
            focusRows[index]={button=b,fill=fill,item=item}
            if item.marker then
                local marker=LUI.UIText.new()
                marker:setLeftRight(true,false,width-100,width-25)
                marker:setTopBottom(true,false,4,22)
                marker:setAlignment(LUI.Alignment.Right)
                marker:setFont(CoD.fonts.Condensed)
                marker:setRGB(color[1],color[2],color[3])
                marker:setText(item.marker)
                b:addElement(marker)
            end
            if current.title=="Trickshotting" and index==1 then
                inlineScore=LUI.UIText.new()
                inlineScore:setLeftRight(true,false,110,width-20)
                inlineScore:setTopBottom(true,false,3,23)
                inlineScore:setAlignment(LUI.Alignment.Right)
                inlineScore:setFont(CoD.fonts.Condensed)
                inlineScore:setRGB(1,0.81,0.52)
                b:addElement(inlineScore)
            elseif current.title=="Binds" and directions[index] then
                local summary=LUI.UIText.new()
                summary:setLeftRight(true,false,111,387)
                summary:setTopBottom(true,false,3,22)
                summary:setAlignment(LUI.Alignment.Left)
                summary:setFont(CoD.fonts.Condensed)
                summary:setRGB(0.76,0.88,0.91)
                local binding=nameOf(chosen(directions[index]))
                summary:setText(#binding>28 and (binding:sub(1,25) .. "...") or binding)
                b:addElement(summary)
            end
            b:registerEventHandler("button_action", function()
                current.focus = index
                item.action()
                return true
            end)
        end
        for i=(current.page-1)*perPage+1, math.min(current.page*perPage,#current.rows) do
            local item = current.rows[i]
            button(type(item.label) == "function" and item.label() or item.label,item)
        end
        if current.page < pages then button("Next page", row("Next page",function() current.page=current.page+1;current.focus=1;draw() end)) end
        if current.page > 1 then button("Previous page",row("Previous page",function() current.page=current.page-1;current.focus=1;draw() end)) end
        if visible[current.focus] then visible[current.focus]:processEvent({name="gain_focus",controller=controller}) end
        updateFeedback()
    end
    openPage = function(nextPage)
        if current then table.insert(stack,current) end
        current=nextPage
        draw()
    end
    back = function()
        if #stack > 0 then current=table.remove(stack);draw()
        else CoD.Menu.ButtonPromptBack(menu,{controller=controller}) end
        return true
    end
    menu:registerEventHandler("button_prompt_back",back)
    menu:registerEventHandler("mm_last_feedback",function()
        for i,item in ipairs(focusRows) do
            if item.button:isInFocus() then
                if focused~=i then
                    if focusRows[focused] then focusRows[focused].fill:setAlpha(0) end
                    focused=i
                    current.focus=i
                    item.fill:setAlpha(1)
                    if current.title=="Binds" then paintPad(true,directions[i]) end
                end
                break
            end
        end
        updateFeedback()
    end)
    menu:addElement(LUI.UITimer.new(50,"mm_last_feedback",false))
    assign = function(dir,id,delay)
        if delay then remember(controller,"mm_delay_" .. dir,delay) end
        remember(controller,"mm_pick_" .. dir,id)
        apply(controller,dir,id)
        -- Return to the four slots so the saved binding is immediately visible.
        while #stack > 0 and current.title ~= "Binds" do current=table.remove(stack) end
        draw()
    end
    pickDelay = function(dir,id)
        local rows={}
        for _,frames in ipairs(delays) do
            local n=frames
            table.insert(rows,row(n .. " frames",function() assign(dir,id,n) end))
        end
        show("Reload timing",rows)
    end
    pickAction = function(dir,group)
        local rows={}
        for _,value in ipairs(groups[group]) do
            local id=value
            local label = nameOf(id)
            if group == "Ballista" or group == "DSR-50" then label = string.sub(label,#group+2) end
            if group:sub(1,10)=="Pickups - " then label=label:gsub("^Pickup ",""):gsub(" %(Toughness%)$","") end
            table.insert(rows,row(label,function()
                if string.find(actions[id].command,"@PICK@",1,true) then pickDelay(dir,id) else assign(dir,id) end
            end))
        end
        show("D-pad " .. dir .. " / " .. group,rows)
    end
    pickGroup = function(dir)
        local function category(group)
            return row(group,function() pickAction(dir,group) end)
        end
        local function otherWeapons()
            local rows = {}
            for _,group in ipairs({"Other snipers","Shotguns","Assault rifles","SMGs","LMGs","Pistols","Launchers and specials"}) do
                table.insert(rows,category(group))
            end
            show("Other weapons",rows)
        end
        local function pickups()
            show("Pickups",{
                row("Fast Hands",function() pickAction(dir,"Pickups - Fast Hands") end),
                row("Toughness",function() pickAction(dir,"Pickups - Toughness") end)
            })
        end
        show("Assign D-pad " .. dir,{
            category("Ballista"),category("DSR-50"),row("Other weapons",otherWeapons),
            category("Swaps"),row("Pickups",pickups),category("Shortcuts"),
            row("Restore stock action",function() assign(dir,"stock") end)
        },dir)
    end
    timingPage = function()
        local function cycle(key,values,fallback)
            local value=setting(key,values,fallback)
            for i,n in ipairs(values) do
                if value==n then
                    remember(controller,key,values[i % #values+1])
                    restoreBindings(controller)
                    draw()
                    return
                end
            end
        end
        show("Timing",{
            row(function() return "Reload offset  " .. setting("mm_frame_trim",trims,0) .. " frames" end,function() cycle("mm_frame_trim",trims,0) end),
            row(function() return "Sprint hold  " .. setting("mm_sprint_hold",holds,10) .. " frames" end,function() cycle("mm_sprint_hold",holds,10) end)
        })
    end
    buttons = function()
        local rows={}
        for _,value in ipairs(directions) do
            local dir=value
            table.insert(rows,row("D-pad " .. dir,function() pickGroup(dir) end))
        end
        table.insert(rows,row("Timing",timingPage))
        table.insert(rows,row("Check bind setup",function()
            local checks = {}
            for _, direction in ipairs(directions) do
                local selected = direction
                table.insert(checks,row("D-pad " .. selected,function()
                    show("Check D-pad " .. selected,{
                        row(nameOf(chosen(selected)),function() end)
                    },selected,function() return checkBindSetup(selected) end)
                end))
            end
            show("Check Bind Setup",checks,nil,function()
                return "FPS cap: " .. (read("com_maxfps") ~= "" and read("com_maxfps") or "unknown") .. "  |  Timing target: 59"
            end)
        end))
        show("Binds",rows)
    end
    local function shortcut(id,hint,feedbackKey)
        return row(nameOf(id),function() request(controller,id) end,hint,feedbackKey)
    end
    local function restartPage()
        show("Fast Restart",{
            row("Keep playing",back,"Return to the Main Menu"),
            row("Restart match",function()
                if CoD.isHost() then
                    back()
                    Engine.Exec(controller,"fast_restart")
                end
            end,"Restart this match and reset the current score")
        })
    end
    local function mapSpotsPage()
        local names = {
            mp_carrier="Carrier Deck Spawn",
            mp_raid="Raid Ground Spawn",
            mp_nuketown_2020="Nuketown Yard Spawn"
        }
        local name = names[read("mapname")]
        if not name then
            show("Map Spots",{row("Back",back,"Available on Carrier, Raid and Nuketown 2025")})
            return
        end
        show("Map Spots",{
            row(name,function()
                Engine.SetDvar("mm_spot_status","")
                local targets = {}
                for i=0,17 do
                    local botName = read("mm_player_name_" .. i)
                    local token = read("mm_player_token_" .. i)
                    if read("mm_player_bot_" .. i)=="1" and botName~="" and token:match("^%d+$") then
                        local target = token
                        table.insert(targets,row(botName,function() request(controller,"player_mapspot_" .. target) end,
                            "Move and pin this bot at the selected spot"))
                    end
                end
                if #targets==0 then table.insert(targets,row("Back",back,"Add a bot first, then reopen Map Spots")) end
                show(name,targets,nil,"mm_spot_status")
            end,"Choose which bot to pin",nil,">")
        })
    end
    local function rankedAction(label, action, hint)
        return row(label,function() request(controller,"ranked_" .. action) end,hint)
    end
    local function rankedSetupsPage()
        local snd = read("mm_is_sd")=="1"
        local rows = {
            row("Choose Map Setup",function()
                local choices = {}
                for i=0,3 do
                    local preset, name = i, read("mm_ranked_setup_" .. i)
                    if name~="" then
                        table.insert(choices,row(name,function()
                            local slots = {rankedAction("Load setup","load_" .. preset,"Place bots using the measured slots")}
                            for j=0,3 do
                                table.insert(slots,rankedAction("Record slot " .. (j+1),"record_" .. preset .. "_" .. j,
                                    "Stand at the bot's spot before recording"))
                            end
                            show(name,slots,nil,"mm_ranked_status")
                        end,"Load this setup or record its target slots",nil,">"))
                    end
                end
                if #choices==0 then
                    table.insert(choices,row("Back",back,"No named setups for the current map"))
                end
                show("Choose Map Setup",choices)
            end,"Named setups for the current map",nil,">"),
            row("Spawn Setup Bots",function()
                local counts = {}
                for _, n in ipairs(snd and {1} or {1,2,4,6}) do
                    local label = n==1 and "Add 1 setup bot" or ("Add " .. n .. " setup bots")
                    table.insert(counts,rankedAction(label,"spawn_" .. n))
                end
                show("Spawn Setup Bots",counts,nil,"mm_ranked_status")
            end,"Unarmed dummies with 30% health",nil,">"),
            rankedAction("Move nearest bot to crosshair","crosshair","Pin the closest target to the ground under your aim"),
            rankedAction("Print my coordinates","coords","Print your origin and angles for editing the script"),
            rankedAction("Clear ranked setup","clear","Release the bots and turn off assist")
        }
        if not snd then
            table.insert(rows,3,rankedAction("Rotate bot slots","rotate","Rotate preset bots through the measured slots"))
        end
        show("Ranked Setups",rows,nil,"mm_ranked_status")
    end
    local function botsPage()
        local rows={shortcut("bot"),shortcut("botsHere"),shortcut("freeze"),shortcut("unfreeze"),shortcut("knives"),shortcut("kickbots")}
        if read("mm_ranked_available")=="1" then
            table.insert(rows,1,row("Ranked Setups",rankedSetupsPage,"Named bot setups for FFA and S&D",nil,">"))
        end
        table.insert(rows,row("Map Spots",mapSpotsPage,"Pin one bot at a named spot on this map",nil,">"))
        if read("mm_is_sd")=="1" then
            table.insert(rows,row("S&D Dummy",function()
                show("S&D Dummy",{
                    row("Set target at crosshair",function() request(controller,"sdsetup") end),
                    row("Clear S&D setup",function() request(controller,"sdclear") end)
                },nil,"mm_sd_status")
            end))
        end
        show("Bots",rows)
    end
    local function playersPage()
        local rows={}
        for i=0,17 do
            local name=read("mm_player_name_" .. i)
            local token=read("mm_player_token_" .. i)
            local isBot=read("mm_player_bot_" .. i)=="1"
            if name~="" and token:match("^%d+$") then
                local selectedName, selectedToken, selectedBot=name,token,isBot
                table.insert(rows,row(selectedName,function()
                    Engine.SetDvar("mm_player_status","")
                    local function action(label,id)
                        return row(label,function() request(controller,"player_" .. id .. "_" .. selectedToken) end)
                    end
                    local actions={
                        action("Freeze player","freeze"),
                        action("Unfreeze player","unfreeze"),
                        action("Move to crosshair","crosshair")
                    }
                    if selectedBot then
                        table.insert(actions,action("Pin bot to spot","pin"))
                        table.insert(actions,action("Face Me","faceme"))
                        table.insert(actions,action("Clear pin","unpin"))
                        table.insert(actions,action("Bot knives only","knives"))
                        table.insert(actions,action("Restore bot loadout","restore"))
                        table.insert(actions,action("Remove bot","remove"))
                    else
                        table.insert(actions,action("Kick player","kick"))
                    end
                    show(selectedName,actions,nil,"mm_player_status")
                end,selectedBot and "Open this bot's controls" or "Open this player's controls",nil,selectedBot and "BOT" or "PLAYER"))
            end
        end
        if #rows==0 then
            table.insert(rows,row("No other players",function() end))
        end
        show("Players",rows)
    end
    local function camoPage()
        Engine.SetDvar("mm_camo_status","")
        local rows = {}
        for _, camo in ipairs({
            {"Next camo","next"},{"Default","default"},{"Gold","gold"},{"Diamond","diamond"},
            {"Cyborg","cyborg"},{"Weaponized 115","w115"},{"Afterlife","afterlife"}
        }) do
            local id = camo[2]
            table.insert(rows,row(camo[1],function() request(controller,"camo_" .. id) end))
        end
        show("Sniper Camos",rows,nil,function()
            local message = read("mm_camo_status")
            return message~="" and message or "Apply a camo to the sniper you are holding"
        end)
    end
    local function myClasses()
        if CoD.Class.DisableChooseClass() or CoD.IsWagerMode() or UIExpression.Team(controller,"name") == "TEAM_SPECTATOR" then
            show("My Classes",{row("Back",back,"Class selection is unavailable right now")})
            return
        end
        CoD.Class.ChooseClassButtonPressed(menu,{controller=controller})
    end
    local function classesPage()
        local rows = {}
        for _, preset in ipairs(presets) do
            local label, id = preset[1], preset[2]
            local item=row(label,function() request(controller,"preset_" .. id) end)
            item.loadout=preset
            table.insert(rows,item)
        end
        table.insert(rows,row("Toggle keep preset on respawn",function() request(controller,"keeppreset") end))
        show("Preset Classes",rows,nil,function()
            local keep = read("mm_keep_preset") == "1" and "ON" or "OFF"
            local message = read("mm_weapon_status")
            if focused == #rows or message == "" then return "Keep preset on respawn: " .. keep end
            return message
        end)
    end
    local function sniperAssistPage()
        local function lastKillLabel()
            return "Last kill only: " .. (read("mm_ranked_last")=="0" and "OFF" or "ON")
        end
        local function hitboxLabel()
            return "Target: " .. read("mm_ranked_hitbox")
        end
        local function status()
            local value = read("mm_ranked_mode")
            return "Mode: " .. (value=="1" and "Radius (250 units)" or value=="2" and "Any angle" or "Off")
                .. "  /  " .. lastKillLabel() .. "  /  " .. hitboxLabel()
        end
        show("Sniper Assist",{
            rankedAction("Off","mode_0"),
            rankedAction("Radius: 250 units","mode_1"),
            rankedAction("Any angle","mode_2"),
            rankedAction("Toggle last kill only","last"),
            rankedAction("Cycle target hitbox","hitbox")
        },nil,status)
    end
    local function trickshotPage()
        local rows = {
            row("Fast Last",function() request(controller,"onekill") end,"Set the score one kill from the limit","mm_last_status"),
            row("Binds",buttons,"Assign tricks to the four D-pad directions",nil,">"),
            row("My Classes",myClasses,"Choose one of your own BO2 classes",nil,">"),
            row("Preset Classes",classesPage,"Equip a ready-made loadout",nil,">"),
            row("Sniper Camos",camoPage,"Change the look of your equipped sniper",nil,">"),
            shortcut("canswap","Drop a pickup for a canswap","mm_weapon_status")
        }
        if read("mm_ranked_available")=="1" then
            table.insert(rows,row("Sniper Assist",sniperAssistPage,"Optional assist for airborne sniper shots at bots",nil,">"))
        end
        show("Trickshotting",rows)
    end
    show("Main Menu", {
        row("Trickshotting",trickshotPage,"Fast Last, D-pad binds, preset classes and canswap",nil,">"),
        row("Players",playersPage,"Manage one player or bot",nil,">"),
        row("Bots",botsPage,"Add, move or manage the practice bots",nil,">"),
        shortcut("save","Save this spot and replace any previous save","mm_practice_status"),
        shortcut("load","Return to your last saved position","mm_practice_status"),
        row("Fast Restart",restartPage,"Restart this match after confirming",nil,">")
    })
    return menu
end
