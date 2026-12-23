-- Battle Royale mod (mods/mp_br): entry point of the mod's LUI.
-- The game's hud.lua requires this file (T6.HUD.gametypes.oic) when the HUD
-- loads, so it is the hook: it only loads our own HUD file. The game's
-- version defined LUI.createMenu.gametype_oic (One in the Chamber, lives
-- left); this mod only runs dm, so that menu is not needed here and
-- OIC falls back to the base gametype menu.
require("T6.HUD.BRHud")
