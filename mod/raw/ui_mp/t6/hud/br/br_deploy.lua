-- Battle Royale HUD: the line under the deploy map. Module of brhud.lua.
--   CLICK to choose where to land
-- The key is the one that fires: the selector takes whatever is bound to +attack.
-- The game's own selector used here (br_beginselector) has no text.

-- Units under the center of the screen: just below the map
BRHud.DeployTop = 246
BRHud.DeployTextSize = 16

BRHud.DeployVisible = function (Controller)
	return UIExpression.IsVisibilityBitSet(Controller, CoD.BIT_SELECTING_LOCATION) == 1
		and BRHud.BitsAllow(Controller, BRHud.ZoneHideBits, false)
end

BRHud.UpdateDeploy = function (Line)
	local Text = BRHud.Dvar("br_dep")
	local Key = BRHud.Key(Line.controller, "+attack")
	if Text == Line.shown and Key == Line.shownKey then
		return
	end
	Line.shown = Text
	Line.shownKey = Key
	local Parts = BRHud.Split(Text, "|")
	if Key == nil then
		Key = Parts[1]
	end
	if Parts[2] == nil then
		Line:setAlpha(0)
		return
	end
	local WKey = BRHud.KeyBoxWidth(Line.keyBox, Key)
	local WText = math.ceil(BRHud.TextWidth(Parts[2], BRHud.DeployTextSize))
	local X = 8 + WKey + BRHud.KeyGap
	local W = X + WText + 8
	Line:setLeftRight(false, false, -W / 2, W / 2)
	BRHud.SetKeyBox(Line.keyBox, 8, Key)
	Line.text:setText(Parts[2])
	Line.text:setLeftRight(true, false, X, X + WText + 2)
	Line:setAlpha(1)
end

BRHud.NewDeployLine = function (Controller)
	local Size = BRHud.DeployTextSize
	local Line = LUI.UIElement.new()
	Line:setLeftRight(false, false, -100, 100)
	Line:setTopBottom(false, false, BRHud.DeployTop, BRHud.DeployTop + Size + 10)
	Line:setAlpha(0)
	Line.controller = Controller
	BRHud.Rect(Line, 0, 0, 0, Size + 10, 0, 0, 0, 0.6)
	Line.keyBox = BRHud.NewKeyBox(Line, 5, Size)
	Line.text = BRHud.Text(Line, 0, nil, 5, Size)
	local function Update(Element, Event)
		pcall(BRHud.UpdateDeploy, Element)
	end
	Line:registerEventHandler("br_deploy_tick", Update)
	Line:addElement(LUI.UITimer.new(250, "br_deploy_tick", false, Line))
	Update(Line)
	return Line
end
