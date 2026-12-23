-- Battle Royale HUD: the alert next to the minimap. Module of brhud.lua.
-- Only while there is one. Right of the minimap, BRHud.Gap away (the same gap as
-- between the compass and the zone panel), top aligned with it. Slides in, stays
-- AlertTime with a bar that empties, then fades out; a new alert replaces the one
-- on screen.

BRHud.AlertWidth = 235
BRHud.AlertHeight = 30
BRHud.AlertTime = 4000
BRHud.AlertFade = 200
BRHud.AlertSlide = 12
BRHud.AlertStyles = {
	info = { Icon = "br_hud_info", R = 0.36, G = 0.72, B = 0.92 },
	warn = { Icon = "br_hud_warn", R = 0.88, G = 0.33, B = 0.25 },
	bang = { Icon = "br_hud_bang", R = 0.95, G = 0.76, B = 0.23 },
}

BRHud.PlaceAlert = function (Alert, Slide)
	local Left = BRHud.MapLeft + BRHud.MapWidth + BRHud.Gap - Slide
	Alert:setLeftRight(true, false, Left, Left + BRHud.AlertWidth)
end

BRHud.NewAlert = function (Controller)
	local W, H = BRHud.AlertWidth, BRHud.AlertHeight
	local Alert = LUI.UIElement.new()
	Alert:setTopBottom(true, false, BRHud.MapTop, BRHud.MapTop + H + 2)
	BRHud.PlaceAlert(Alert, 0)
	BRHud.Rect(Alert, 0, 0, 0, H, 0, 0, 0, 0.6)
	Alert.stripe = BRHud.Rect(Alert, 0, nil, 0, H, 1, 1, 1, 1)
	Alert.stripe:setLeftRight(true, false, 0, 3)
	Alert.icon = BRHud.Icon(Alert, "br_hud_info", 9, 7, 16, 1, 1, 1)
	Alert.title = BRHud.Text(Alert, 32, -6, 4, 12)
	Alert.line = BRHud.Text(Alert, 32, -6, 17, 10)
	Alert.line:setRGB(0.83, 0.86, 0.89)
	BRHud.Rect(Alert, 0, 0, H, H + 2, 1, 1, 1, 0.15)
	Alert.barWidth = W
	Alert.bar = BRHud.Rect(Alert, 0, nil, H, H + 2, 1, 1, 1, 1)
	Alert.bar:setLeftRight(true, false, 0, W)
	-- An alert sent before the HUD was built (or before a map_restart) is old
	Alert.key = BRHud.Dvar("br_alert")
	Alert.age = BRHud.AlertTime + BRHud.AlertFade
	Alert:setAlpha(0)
	Alert:registerEventHandler("br_alert_tick", BRHud.TickAlert)
	Alert:addElement(LUI.UITimer.new(20, "br_alert_tick", false, Alert))
	return Alert
end

BRHud.ShowAlert = function (Alert, Text)
	local Parts = BRHud.Split(Text, "|")
	local Style = BRHud.AlertStyles[Parts[1] or ""] or BRHud.AlertStyles.info
	Alert.icon:setImage(RegisterMaterial(Style.Icon))
	Alert.icon:setRGB(Style.R, Style.G, Style.B)
	Alert.stripe:setRGB(Style.R, Style.G, Style.B)
	Alert.bar:setRGB(Style.R, Style.G, Style.B)
	Alert.title:setRGB(Style.R, Style.G, Style.B)
	Alert.title:setText(string.upper(Parts[2] or ""))
	Alert.line:setText(Parts[3] or "")
	Alert.age = 0
end

BRHud.TickAlert = function (Alert, Event)
	local Key = BRHud.Dvar("br_alert")
	if Key ~= Alert.key then
		Alert.key = Key
		local Space = string.find(Key, " ", 1, true)
		if Space ~= nil then
			BRHud.ShowAlert(Alert, string.sub(Key, Space + 1))
		end
	elseif Event and Event.timeElapsed then
		Alert.age = Alert.age + Event.timeElapsed
	end

	local Total, Fade = BRHud.AlertTime, BRHud.AlertFade
	local Age = Alert.age
	if Age >= Total + Fade then
		Alert:setAlpha(0)
		return
	end
	local Alpha, Slide = 1, 0
	if Age < Fade then
		local T = Age / Fade
		Alpha = T
		Slide = BRHud.AlertSlide * (1 - T)
	elseif Age > Total then
		Alpha = 1 - (Age - Total) / Fade
	end
	BRHud.PlaceAlert(Alert, Slide)
	Alert:setAlpha(Alpha)
	local Left = 1 - math.min(Age, Total) / Total
	Alert.bar:setLeftRight(true, false, 0, Alert.barWidth * Left)
end
