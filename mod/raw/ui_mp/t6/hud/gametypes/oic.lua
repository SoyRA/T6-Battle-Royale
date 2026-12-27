-- Battle Royale mod (mods/mp_br): entry point of the mod's LUI. The game's hud.lua requires
-- this file (T6.HUD.gametypes.oic), so it is the hook: it only loads our own HUD file. The
-- game's version is the menu of One in the Chamber, which falls back to the base one.
require("T6.HUD.BRHud")
