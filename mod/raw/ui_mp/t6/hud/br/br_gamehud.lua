-- Battle Royale HUD: changes to the game's own HUD (spectator card, card of the
-- player you kill, score box, kill feed). Module of brhud.lua.

-- The game's spectator card (a title and the name in a big box, center of the
-- screen). hud.lua requires deadspectate.lua before gametypes/oic.lua, so
-- this runs after it is defined and before the HUD builds it. The menu stays
-- (its events and the player switching are untouched); it is only kept
-- invisible. Our player panel shows the name and the switch buttons instead.
BRHud.HideDeadSpectate = function ()
	if CoD.DeadSpectate == nil or CoD.DeadSpectate.UpdateVisibility == nil or CoD.DeadSpectate.BROriginalUpdateVisibility ~= nil then
		return
	end
	local Original = CoD.DeadSpectate.UpdateVisibility
	CoD.DeadSpectate.BROriginalUpdateVisibility = Original
	CoD.DeadSpectate.UpdateVisibility = function (Self, Event)
		local Result = Original(Self, Event)
		if UIExpression.DvarString(nil, "g_gametype") == "dm" then
			Self:setAlpha(0)
		end
		return Result
	end
end
pcall(BRHud.HideDeadSpectate)

-- The card of the player you kill (notificationpopups.lua, PlayerObituaryCallout)
-- slides in at CoD.NotificationPopups.ObitPlayerCallout_Y (360) and would cover
-- the armor row of the player panel. The game reads it each time it shows the
-- card, so raising it here is enough. The card ends about 30 units below the top
-- of the panel; 40 leaves a small gap.
-- While spectating the game puts the card 35 units lower (DisplayCallout checks
-- BIT_SPECTATING_CLIENT), so it is raised 35 more then; the player panel's tick
-- calls this with the spectating state.
BRHud.ObitRaise = 40
BRHud.ObitSpectateRaise = 35

BRHud.RaiseObituaryCard = function (Spectating)
	local Popups = CoD.NotificationPopups
	if Popups == nil or Popups.ObitPlayerCallout_Y == nil then
		return
	end
	if Popups.BROriginalObitY == nil then
		Popups.BROriginalObitY = Popups.ObitPlayerCallout_Y
	end
	local Raise = BRHud.ObitRaise
	if Spectating then
		Raise = Raise + BRHud.ObitSpectateRaise
	end
	Popups.ObitPlayerCallout_Y = Popups.BROriginalObitY - Raise
end

-- The game's score box at the bottom left (scorebottomleft.lua) is replaced by
-- an empty element in dm, to make room for the kill feed: hud.lua calls
-- LUI.createMenu.ScoreBottomLeft(controller) after this file is loaded.
BRHud.HideScoreBottomLeft = function ()
	if LUI.createMenu.ScoreBottomLeft == nil or BRHud.BROriginalScoreBottomLeft ~= nil then
		return
	end
	local Original = LUI.createMenu.ScoreBottomLeft
	BRHud.BROriginalScoreBottomLeft = Original
	LUI.createMenu.ScoreBottomLeft = function (Controller)
		if UIExpression.DvarString(nil, "g_gametype") == "dm" then
			return LUI.UIElement.new()
		end
		return Original(Controller)
	end
end
pcall(BRHud.HideScoreBottomLeft)

-- The kill feed is the engine's game message window 0: gamemessages.lua
-- (AddObituaryWindow) makes a plain element, calls setupGameMessages(0) on it
-- and never sets its rect, so the engine uses the whole safe area. We catch that
-- element and give it a rect at the bottom left: left edge on the minimap's,
-- bottom edge on the player panel's (the engine stacks the lines up from the
-- bottom of the rect).
BRHud.FeedWidth = 437
BRHud.FeedHeight = 250
-- The lines' text ends above the bottom of the rect: 18 units lower lines the
-- last one up with the player panel.
BRHud.FeedDrop = 18

BRHud.PlaceFeed = function (Window)
	local Bottom = BRHud.PanelBottom - BRHud.FeedDrop
	Window:setLeftRight(true, false, BRHud.MapLeft, BRHud.MapLeft + BRHud.FeedWidth)
	Window:setTopBottom(false, true, -Bottom - BRHud.FeedHeight, -Bottom)
end

BRHud.HookFeedWindow = function ()
	local Setup = LUI.UIElement.setupGameMessages
	if Setup == nil or BRHud.BROriginalSetupGameMessages ~= nil then
		return
	end
	BRHud.BROriginalSetupGameMessages = Setup
	LUI.UIElement.setupGameMessages = function (Self, Index, ...)
		local Result = Setup(Self, Index, ...)
		if Index == 0 and UIExpression.DvarString(nil, "g_gametype") == "dm" then
			pcall(BRHud.PlaceFeed, Self)
		end
		return Result
	end
end
pcall(BRHud.HookFeedWindow)

-- TAB scoreboard (scoreboard.lua): its first column has the points that sort it,
-- the place upside down (br_placementscore). Each row shows the place instead, or
-- "Alive", and the column's title says so. The mode's name goes in the header, in
-- place of the game's "Free-For-All". The game fills the rows with
-- CoD.ScoreboardRow.setClient, which we wrap when the HUD is built: scoreboard.lua
-- may load after this file.
BRHud.SetRowPlace = function (Row)
	local Parts = BRHud.Split(BRHud.Dvar("br_sb"), "|")
	if Row.clientNum == nil or Parts[3] == nil or Row.columns == nil or Row.columns[1] == nil then
		return
	end
	local Place = BRHud.Numbers(Parts[3])[Row.clientNum + 1] or -1
	local Text = "-"
	if Place > 0 then
		Text = "#" .. Place
	elseif Place == 0 then
		Text = Parts[2]
	end
	Row.columns[1]:setText(Text)
	-- The scoreboard itself is one or two levels up
	local Board = Row:getParent()
	for I = 1, 3 do
		if Board == nil then
			return
		end
		if Board.columnHeaderContainer ~= nil then
			Board.columnHeaderContainer:getFirstChild():setText(Parts[1])
			-- The game writes this title just before it fills the rows
			local Map = UIExpression.TableLookup(nil, CoD.mapsTable, 0, BRHud.Dvar("ui_mapname"), 3)
			if Parts[4] ~= nil and Board.headerTitle ~= nil and Map ~= nil and Map ~= "" then
				Board.headerTitle:setText(Parts[4] .. " - " .. Engine.Localize(Map))
			end
			return
		end
		Board = Board:getParent()
	end
end

BRHud.HookScoreboard = function ()
	local Class = CoD.ScoreboardRow
	if Class == nil or Class.setClient == nil or Class.BROriginalSetClient ~= nil then
		return
	end
	local Original = Class.setClient
	Class.BROriginalSetClient = Original
	Class.setClient = function (Row, ...)
		local Offset = Original(Row, ...)
		if UIExpression.DvarString(nil, "g_gametype") == "dm" then
			pcall(BRHud.SetRowPlace, Row)
		end
		return Offset
	end
end

-- ESC menu (class.lua): under the map it writes the name and the description of the
-- game's mode, which it asks for while it builds the menu. Only then, they are ours.
BRHud.HookPauseMenu = function ()
	local Original = LUI.createMenu.class
	if Original == nil or BRHud.BROriginalPauseMenu ~= nil then
		return
	end
	BRHud.BROriginalPauseMenu = Original
	LUI.createMenu.class = function (...)
		local Parts = BRHud.Split(BRHud.Dvar("br_sb"), "|")
		if Parts[5] == nil or UIExpression.DvarString(nil, "g_gametype") ~= "dm" then
			return Original(...)
		end
		local Name, Description = UIExpression.GametypeName, UIExpression.GametypeDescription
		pcall(function ()
			UIExpression.GametypeName = function () return string.upper(Parts[4]) end
			UIExpression.GametypeDescription = function () return Parts[5] end
		end)
		local Ok, Menu = pcall(Original, ...)
		pcall(function ()
			UIExpression.GametypeName = Name
			UIExpression.GametypeDescription = Description
		end)
		if Ok then
			return Menu
		end
		return Original(...)
	end
end
