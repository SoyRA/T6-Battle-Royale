-- Battle Royale mod (mods/mp_br): HUD drawn by the client.
-- Loaded by gametypes/oic.lua. Defines LUI.createMenu.gametype_dm, which the
-- game's hud.lua builds for g_gametype "dm" instead of the base gametype menu.
-- We still build the base menu (objective icons, care packages, visibility
-- rules) and add our panels to it, so they hide with the rest of the HUD
-- (killcam, scoreboard, menus, end of match).
--
-- This file is the entry point. The rest lives in br/*.lua, one module per topic,
-- all in the global table BRHud. A new module goes in the list below and in
-- mod/zone_source/mod.zone (build_mod.ps1 checks that both match).

BRHud = BRHud or {}

require("T6.HUD.br.br_data")         -- what the server sends
require("T6.HUD.br.br_draw")         -- layout and drawing helpers
require("T6.HUD.br.br_zonepanel")    -- zone panel, under the minimap
require("T6.HUD.br.br_deploy")       -- the line under the deploy map
require("T6.HUD.br.br_player")       -- player panel: health and armor
require("T6.HUD.br.br_inventory")    -- medkits, inventory, rarity, pickup prompt, notices
require("T6.HUD.br.br_gamehud")      -- changes to the game's own HUD
require("T6.HUD.br.br_visibility")   -- when each panel shows
require("T6.HUD.br.br_zonemap")      -- the zone on the minimap and the ESC map
require("T6.HUD.br.br_alert")        -- alert next to the minimap

BRHud.Builds = 0

LUI.createMenu.gametype_dm = function (Controller)
	-- Whatever the dvars hold now is from before this HUD
	BRHud.Builds = BRHud.Builds + 1
	BRHud.BuildKey = BRHud.RawDvar("br_hud_key")
	BRHud.Heal.key = BRHud.RawDvar("br_heal")
	BRHud.Heal.left = 0
	local Menu = CoD.GametypeBase.new("gametype_dm", Controller)
	pcall(BRHud.RaiseObituaryCard, false)
	pcall(BRHud.HookCompass)
	pcall(BRHud.HookScoreboard)
	pcall(BRHud.HookPauseMenu)
	local Ok, Err = pcall(function ()
		Menu:addElement(BRHud.NewGate(Controller, BRHud.ZonePanelVisible, BRHud.NewZonePanel(Controller), BRHud.MinimapHideBits))
		Menu:addElement(BRHud.NewGate(Controller, BRHud.ZonePanelVisible, BRHud.NewAlert(Controller), BRHud.MinimapHideBits))
		Menu:addElement(BRHud.NewGate(Controller, BRHud.DeployVisible, BRHud.NewDeployLine(Controller), BRHud.MinimapHideBits))
		Menu:addElement(BRHud.NewGate(Controller, BRHud.PlayerHudVisible, BRHud.NewPlayerPanel(Controller), BRHud.PlayerHideBits))
		Menu:addElement(BRHud.NewGate(Controller, BRHud.InventoryVisible, BRHud.NewInventory(Controller), BRHud.PlayerHideBits))
		Menu:addElement(BRHud.NewMiniZoneMap(Controller))
		Menu:addElement(BRHud.NewBitsWatcher(Controller))
	end)
	-- Tells the server (getclientdvar) that our HUD loaded, or why it failed
	pcall(function ()
		if Ok then
			Engine.SetDvar("scr_br_lui", "ok b" .. BRHud.Builds)
		else
			Engine.SetDvar("scr_br_lui", "error: " .. tostring(Err))
		end
	end)
	return Menu
end
