-- Battle Royale HUD: the zone panel. Module of brhud.lua.
-- Under the minimap and as wide as it:
--   title strip    "BATTLE ROYALE"
--   black panel    warning icon, label, countdown / line / skull, progress bar
--   blue strip     person icon, alive count, kills

BRHud.FormatTime = function (Ms)
	local Secs = math.ceil(Ms / 1000)
	if Secs < 0 then
		Secs = 0
	end
	local M = math.floor(Secs / 60)
	local S = Secs - M * 60
	if S < 10 then
		return M .. ":0" .. S
	end
	return M .. ":" .. S
end

BRHud.KillsText = function (Controller)
	local Own = BRHud.Dvar("br_hz_kills")
	local Watched = BRHud.WatchedClient(Controller)
	if Watched == nil then
		return Own
	end
	local Format = BRHud.Dvar("br_hz_kfmt")
	local Index = 0
	for Word in string.gmatch(BRHud.Dvar("br_hz_klist"), "%S+") do
		if Index == Watched then
			if Format == "" then
				return Own
			end
			local Text = string.gsub(Format, "#", Word)
			return Text
		end
		Index = Index + 1
	end
	return Own
end

BRHud.NewZonePanel = function (Controller)
	local W = BRHud.MapWidth
	local Panel = LUI.UIElement.new()
	Panel:setLeftRight(true, false, BRHud.MapLeft, BRHud.MapLeft + W)
	Panel:setTopBottom(true, false, BRHud.MapBottom + BRHud.Gap, BRHud.MapBottom + BRHud.Gap + 70)
	Panel.controller = Controller

	-- Title strip
	BRHud.Rect(Panel, 0, 0, 0, 14, 0, 0, 0, 0.6)
	Panel.title = BRHud.Text(Panel, 0, 0, 1, 12, LUI.Alignment.Center)

	-- Timer and progress
	local Y = 16
	BRHud.Rect(Panel, 0, 0, Y, Y + 34, 0, 0, 0, 0.6)
	BRHud.Icon(Panel, "br_hud_warn", 4, Y + 3, 11, 0.9, 0.15, 0.15)
	Panel.label = BRHud.Text(Panel, 18, -38, Y + 3, 11)
	Panel.timer = BRHud.Text(Panel, 0, -4, Y + 2, 13, LUI.Alignment.Right)
	BRHud.Rect(Panel, 4, -4, Y + 18, Y + 19, 1, 1, 1, 0.35)
	BRHud.Icon(Panel, "hud_status_dead", 4, Y + 21, 10, 1, 1, 1)
	Panel.barLeft = 18
	Panel.barWidth = W - 18 - 4
	BRHud.Rect(Panel, Panel.barLeft, -4, Y + 24, Y + 28, 1, 1, 1, 0.2)
	Panel.bar = BRHud.Rect(Panel, Panel.barLeft, nil, Y + 24, Y + 28, 1, 1, 1, 1)
	Panel.bar:setLeftRight(true, false, Panel.barLeft, Panel.barLeft)

	-- Alive and kills
	Y = 52
	BRHud.Rect(Panel, 0, 0, Y, Y + 15, 0.04, 0.1, 0.22, 0.75)
	BRHud.Icon(Panel, "br_hud_person", 4, Y + 2, 11, 1, 1, 1)
	Panel.alive = BRHud.Text(Panel, 18, -50, Y + 2, 11)
	Panel.kills = BRHud.Text(Panel, 0, -4, Y + 2, 11, LUI.Alignment.Right)

	Panel.timerKey = ""
	Panel.msLeft = 0
	Panel.msTotal = 0
	Panel.mode = 0

	Panel:registerEventHandler("br_hud_tick", BRHud.TickZonePanel)
	Panel:addElement(LUI.UITimer.new(100, "br_hud_tick", false, Panel))
	BRHud.TickZonePanel(Panel, { timeElapsed = 0 })
	return Panel
end

BRHud.TickZonePanel = function (Panel, Event)
	if BRHud.Dvar("br_hz_on") ~= "1" then
		Panel:setAlpha(0)
		return
	end
	Panel:setAlpha(1)

	Panel.title:setText(BRHud.Dvar("br_hz_title"))
	Panel.label:setText(BRHud.Dvar("br_hz_label"))
	Panel.alive:setText(BRHud.Dvar("br_hz_alive"))
	Panel.kills:setText(BRHud.KillsText(Panel.controller))

	-- Countdown: restart from the server's value whenever it sends a new one
	local Key = BRHud.Dvar("br_hz_timer")
	if Key ~= Panel.timerKey then
		Panel.timerKey = Key
		local Parts = BRHud.Numbers(Key)
		Panel.msLeft = Parts[2] or 0
		Panel.msTotal = Parts[3] or 0
		Panel.mode = Parts[4] or 0
	elseif Event and Event.timeElapsed then
		Panel.msLeft = Panel.msLeft - Event.timeElapsed
		if Panel.msLeft < 0 then
			Panel.msLeft = 0
		end
	end

	local R, G, B = 1, 1, 1
	if Panel.mode == 2 then
		R, G, B = 0.9, 0.15, 0.15
	end
	if Panel.mode == 0 then
		Panel.timer:setText("")
		Panel.bar:setAlpha(0)
	else
		Panel.timer:setText(BRHud.FormatTime(Panel.msLeft))
		Panel.timer:setRGB(R, G, B)
		local Done = 0
		if Panel.msTotal > 0 then
			Done = 1 - Panel.msLeft / Panel.msTotal
		end
		Panel.bar:setLeftRight(true, false, Panel.barLeft, Panel.barLeft + Panel.barWidth * Done)
		Panel.bar:setRGB(R, G, B)
		Panel.bar:setAlpha(1)
	end
end
