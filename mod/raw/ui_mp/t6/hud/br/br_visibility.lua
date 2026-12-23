-- Battle Royale HUD: when each panel shows. Module of brhud.lua.
-- Our panels hide when the game hides its own HUD, with the same visibility
-- bits. The lists have their names without the BIT_ prefix (CoD.BIT_<name>).

-- The minimap: compass.lua, UpdateMinimapVisibility
BRHud.MinimapHideBits = { "EMP_ACTIVE", "DEMO_CAMERA_MODE_THIRDPERSON", "DEMO_CAMERA_MODE_MOVIECAM",
	"DEMO_ALL_GAME_HUD_HIDDEN", "SELECTING_LOCATION", "IN_KILLCAM", "IS_FLASH_BANGED", "UI_ACTIVE",
	"IS_SCOPED", "EXTRACAM_ON", "SCOREBOARD_OPEN", "GAME_ENDED" }

-- The zone panel goes with the minimap (BRHud.MinimapVisible). The player
-- panel and the medkits go with the weapon and ammo (ammoarea.lua), except
-- PLAYER_DEAD and SPECTATING_CLIENT: we keep showing the dead player's and the
-- watched player's data. Scoped, the game only hides the minimap; the player
-- panel hides too, as health and armor at a glance are an advantage. Flashbangs
-- and concussion grenades both set IS_FLASH_BANGED.
-- The medkits and the weapon rarity stay while scoped (BRHud.InventoryHideBits),
-- and the zone panel stays on the deploy map (BRHud.ZoneHideBits): its timer
-- is the only thing telling how long until the deploy.
BRHud.PlayerHideBits = { "EMP_ACTIVE", "DEMO_CAMERA_MODE_THIRDPERSON", "DEMO_CAMERA_MODE_MOVIECAM",
	"DEMO_ALL_GAME_HUD_HIDDEN", "SELECTING_LOCATION", "IN_KILLCAM", "IS_FLASH_BANGED", "UI_ACTIVE",
	"IS_SCOPED", "SCOREBOARD_OPEN", "GAME_ENDED", "IN_VEHICLE", "IN_GUIDED_MISSILE",
	"IN_REMOTE_KILLSTREAK_STATIC" }

BRHud.InventoryHideBits = {}
for _, Name in ipairs(BRHud.PlayerHideBits) do
	if Name ~= "IS_SCOPED" then
		table.insert(BRHud.InventoryHideBits, Name)
	end
end

BRHud.ZoneHideBits = {}
for _, Name in ipairs(BRHud.MinimapHideBits) do
	if Name ~= "SELECTING_LOCATION" then
		table.insert(BRHud.ZoneHideBits, Name)
	end
end

-- True while HUD_VISIBLE (and COMPASS_VISIBLE if NeedCompass) are set and
-- none of the bits in List
BRHud.BitsAllow = function (Controller, List, NeedCompass)
	local function IsSet(Name)
		local Bit = CoD["BIT_" .. Name]
		return Bit ~= nil and UIExpression.IsVisibilityBitSet(Controller, Bit) == 1
	end
	if not IsSet("HUD_VISIBLE") or (NeedCompass and not IsSet("COMPASS_VISIBLE")) then
		return false
	end
	for _, Name in ipairs(List) do
		if IsSet(Name) then
			return false
		end
	end
	return true
end

BRHud.MinimapVisible = function (Controller)
	return BRHud.BitsAllow(Controller, BRHud.MinimapHideBits, true)
end

BRHud.PlayerHudVisible = function (Controller)
	return BRHud.BitsAllow(Controller, BRHud.PlayerHideBits, false)
end

BRHud.InventoryVisible = function (Controller)
	return BRHud.BitsAllow(Controller, BRHud.InventoryHideBits, false)
end

BRHud.ZonePanelVisible = function (Controller)
	return BRHud.BitsAllow(Controller, BRHud.ZoneHideBits, true)
end

BRHud.UpdateGate = function (Gate)
	local Visible = Gate.test(Gate.controller)
	if Visible ~= Gate.visible then
		Gate.visible = Visible
		BRHud.SetVisible(Gate, Visible)
	end
end

-- A full screen element over Child that shows it only while Test(Controller)
-- is true. Child keeps its own ticks (the zone countdown keeps running while
-- hidden). The game's hud_update_bit_ events change it on the same frame as
-- the game's HUD; the timer is the fallback if they do not reach us.
BRHud.NewGate = function (Controller, Test, Child, BitNames)
	local Gate = LUI.UIElement.new()
	Gate:setLeftRight(true, true, 0, 0)
	Gate:setTopBottom(true, true, 0, 0)
	Gate.controller = Controller
	Gate.test = Test
	Gate:addElement(Child)
	local function Update(Element, Event)
		pcall(BRHud.UpdateGate, Element)
	end
	local Names = { "HUD_VISIBLE", "COMPASS_VISIBLE" }
	for _, Name in ipairs(BitNames) do
		table.insert(Names, Name)
	end
	for _, Name in ipairs(Names) do
		local Bit = CoD["BIT_" .. Name]
		if Bit ~= nil then
			Gate:registerEventHandler("hud_update_bit_" .. Bit, Update)
		end
	end
	Gate:registerEventHandler("hud_update_refresh", Update)
	Gate:registerEventHandler("br_gate_tick", Update)
	Gate:addElement(LUI.UITimer.new(50, "br_gate_tick", false, Gate))
	Update(Gate)
	return Gate
end

-- Tells the server which of these HUD visibility bits are set, as "NAME NAME" in
-- scr_br_bits ("-" for none), written only when it changes. The server uses them
-- to open the deploy map again when something covered it (br_flow.gsc,
-- br_selectorwatch).
BRHud.WatchedBits = { "UI_ACTIVE", "SCOREBOARD_OPEN", "SELECTING_LOCATION" }

BRHud.TickBits = function (Watcher, Event)
	local Set = {}
	for _, Name in ipairs(BRHud.WatchedBits) do
		local Bit = CoD["BIT_" .. Name]
		if Bit == nil then
			table.insert(Set, "?" .. Name)
		elseif UIExpression.IsVisibilityBitSet(Watcher.controller, Bit) == 1 then
			table.insert(Set, Name)
		end
	end
	local Text = table.concat(Set, " ")
	if Text == "" then
		Text = "-"
	end
	if Text ~= Watcher.lastBits then
		Watcher.lastBits = Text
		Engine.SetDvar("scr_br_bits", Text)
	end
end

BRHud.NewBitsWatcher = function (Controller)
	local Watcher = LUI.UIElement.new()
	Watcher.controller = Controller
	Watcher:registerEventHandler("br_bits_tick", function (Element, Event)
		pcall(BRHud.TickBits, Element, Event)
	end)
	Watcher:addElement(LUI.UITimer.new(50, "br_bits_tick", false, Watcher))
	return Watcher
end
