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
