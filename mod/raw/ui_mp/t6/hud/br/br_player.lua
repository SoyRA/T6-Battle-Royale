-- Battle Royale HUD: the player panel. Module of brhud.lua.
-- Bottom center:
--   name
--   shield icon, armor in 5 cyan segments, armor number
--   cross icon, white health bar (red when low), health number
-- Shows the player being watched while spectating.

BRHud.PanelWidth = 220
BRHud.PanelHeight = 44
-- Bottom edge level with the one of the game's ammo counter
BRHud.PanelBottom = 4
BRHud.ArmorSegments = 5

BRHud.NewPlayerPanel = function (Controller)
	local W = BRHud.PanelWidth
	local Panel = LUI.UIElement.new()
	Panel:setLeftRight(false, false, -W / 2, W / 2)
	Panel:setTopBottom(false, true, -BRHud.PanelBottom - BRHud.PanelHeight, -BRHud.PanelBottom)
	Panel.controller = Controller

	Panel.name = BRHud.Text(Panel, 22, -22, 0, 13, LUI.Alignment.Center)

	-- Spectating: switch player buttons (left and right click, or the bumpers of a
	-- gamepad; BRHud.UpdateSwitchButtons picks the drawings), pinned to the
	-- panel's edges, so a long name never moves or covers them. The game's own
	-- drawings, by the names its key prompts use: the ones of the menus
	-- (^BBUTTON_MOUSE_LEFT^) do not draw in the HUD.
	-- Fixed buttons, not key bindings: the game switches with those whatever they are
	-- bound to, not with the keys that fire and aim.
	Panel.switch = LUI.UIElement.new()
	Panel.switch:setLeftRight(true, true, 0, 0)
	Panel.switch:setTopBottom(true, false, 0, 13)
	Panel:addElement(Panel.switch)
	Panel.switchLeft = BRHud.Text(Panel.switch, 2, -2, 0, 13)
	Panel.switchRight = BRHud.Text(Panel.switch, 2, -2, 0, 13, LUI.Alignment.Right)
	Panel.gamepad = nil
	Panel.switch:setAlpha(0)

	BRHud.Rect(Panel, 0, 0, 15, BRHud.PanelHeight, 0, 0, 0, 0.6)

	local BarLeft = 18
	local BarRight = W - 34
	local BarWidth = BarRight - BarLeft

	-- Armor: 5 segments
	local Y = 19
	BRHud.Icon(Panel, "br_hud_armor", 4, Y - 1, 10, 0.35, 0.8, 1)
	local Gap = 2
	local SegWidth = (BarWidth - Gap * (BRHud.ArmorSegments - 1)) / BRHud.ArmorSegments
	Panel.segments = {}
	for I = 1, BRHud.ArmorSegments do
		local Left = BarLeft + (I - 1) * (SegWidth + Gap)
		BRHud.Rect(Panel, Left, nil, Y + 1, Y + 7, 0.35, 0.8, 1, 0.2):setLeftRight(true, false, Left, Left + SegWidth)
		local Fill = BRHud.Rect(Panel, Left, nil, Y + 1, Y + 7, 0.35, 0.8, 1, 1)
		Fill:setLeftRight(true, false, Left, Left)
		Panel.segments[I] = { image = Fill, left = Left }
	end
	Panel.segWidth = SegWidth
	Panel.armorText = BRHud.Text(Panel, 0, -4, Y - 1, 11, LUI.Alignment.Right)
	Panel.armorText:setRGB(0.35, 0.8, 1)

	-- Health
	Y = 31
	BRHud.Icon(Panel, "br_hud_health", 4, Y, 10, 1, 1, 1)
	BRHud.Rect(Panel, BarLeft, nil, Y + 1, Y + 9, 1, 1, 1, 0.2):setLeftRight(true, false, BarLeft, BarRight)
	Panel.healthBar = BRHud.Rect(Panel, BarLeft, nil, Y + 1, Y + 9, 1, 1, 1, 1)
	Panel.healthBar:setLeftRight(true, false, BarLeft, BarLeft)
	-- Medkit in use: the health it is going to give, filling in green
	Panel.healBar = BRHud.Rect(Panel, BarLeft, nil, Y + 1, Y + 9, 0.37, 0.83, 0.42, 1)
	Panel.healBar:setLeftRight(true, false, BarLeft, BarLeft)
	Panel.healBar:setAlpha(0)
	Panel.barLeft = BarLeft
	Panel.barWidth = BarWidth
	Panel.healthText = BRHud.Text(Panel, 0, -4, Y, 11, LUI.Alignment.Right)

	Panel.lastKey = nil
	Panel.spectating = false
	Panel:registerEventHandler("br_hud_tick", BRHud.TickPlayerPanel)
	Panel:addElement(LUI.UITimer.new(100, "br_hud_tick", false, Panel))
	BRHud.TickPlayerPanel(Panel, { timeElapsed = 0 })
	return Panel
end

-- The drawings follow the last device used, like the key prompts of the game
BRHud.UpdateSwitchButtons = function (Panel)
	local Ok, Gamepad = pcall(function ()
		return Engine.LastInput_Gamepad()
	end)
	Gamepad = Ok and Gamepad and true or false
	if Gamepad == Panel.gamepad then
		return
	end
	Panel.gamepad = Gamepad
	Panel.switchLeft:setText(Gamepad and "^BXENONButtonshoulderL^" or "^BmouseButtonLeft^")
	Panel.switchRight:setText(Gamepad and "^BXENONButtonshoulderR^" or "^BmouseButtonRight^")
end

BRHud.TickPlayerPanel = function (Panel, Event)
	if BRHud.Dvar("br_hz_on") ~= "1" then
		Panel:setAlpha(0)
		return
	end

	local Name, Health, Armor
	local Watched = BRHud.WatchedClient(Panel.controller)
	if (Watched ~= nil) ~= Panel.spectating then
		Panel.spectating = Watched ~= nil
		pcall(BRHud.RaiseObituaryCard, Panel.spectating)
		BRHud.SetVisible(Panel.switch, Panel.spectating)
	end
	if Watched ~= nil then
		BRHud.UpdateSwitchButtons(Panel)
		Name = BRHud.WatchedName(Panel.controller)
		Health, Armor = BRHud.ClientHealth(Watched)
	else
		Name = BRHud.Dvar("br_hp_name")
		Health, Armor = BRHud.ClientHealth(BRHud.DvarNumber("br_hp_me"))
	end
	-- No data for that player: hidden. When dead there is data (zeros) and the
	-- panel stays with empty bars: the game keeps its weapon and ammo on screen
	-- until the killcam
	if Health == nil then
		Panel:setAlpha(0)
		return
	end
	Panel:setAlpha(1)

	-- Own medkit in use (BRHud.Heal, counted by the medkit slot)
	local Heal = 0
	if Watched == nil and BRHud.Heal.left > 0 and BRHud.Heal.total > 0 then
		Heal = BRHud.Heal.amount * (1 - BRHud.Heal.left / BRHud.Heal.total)
	end

	local Key = Name .. "|" .. Health .. "|" .. Armor .. "|" .. BRHud.Dvar("br_hp_max") .. "|" .. Heal
	if Key == Panel.lastKey then
		return
	end
	Panel.lastKey = Key

	local MaxHealth, MaxArmor = 125, 200
	local Parts = BRHud.Numbers(BRHud.Dvar("br_hp_max"))
	if (Parts[1] or 0) > 0 then
		MaxHealth = Parts[1]
	end
	if (Parts[2] or 0) > 0 then
		MaxArmor = Parts[2]
	end

	Panel.name:setText(Name)

	local PerSegment = MaxArmor / BRHud.ArmorSegments
	for I = 1, BRHud.ArmorSegments do
		local Fill = (Armor - (I - 1) * PerSegment) / PerSegment
		if Fill < 0 then
			Fill = 0
		elseif Fill > 1 then
			Fill = 1
		end
		local Seg = Panel.segments[I]
		Seg.image:setLeftRight(true, false, Seg.left, Seg.left + Panel.segWidth * Fill)
	end
	Panel.armorText:setText(tostring(math.floor(Armor)))

	local Frac = Health / MaxHealth
	if Frac > 1 then
		Frac = 1
	end
	Panel.healthBar:setLeftRight(true, false, Panel.barLeft, Panel.barLeft + Panel.barWidth * Frac)
	if Frac <= 0.3 then
		Panel.healthBar:setRGB(0.9, 0.15, 0.15)
	else
		Panel.healthBar:setRGB(1, 1, 1)
	end
	if Heal > 0 then
		local Healed = Health + Heal
		if Healed > MaxHealth then
			Healed = MaxHealth
		end
		local Right = Panel.barLeft + Panel.barWidth * Healed / MaxHealth
		Panel.healBar:setLeftRight(true, false, Panel.barLeft + Panel.barWidth * Frac, Right)
		Panel.healBar:setAlpha(1)
		Panel.healthText:setText(tostring(math.floor(Healed)))
		Panel.healthText:setRGB(0.37, 0.83, 0.42)
	else
		Panel.healBar:setAlpha(0)
		Panel.healthText:setText(tostring(math.floor(Health)))
		Panel.healthText:setRGB(1, 1, 1)
	end
end
