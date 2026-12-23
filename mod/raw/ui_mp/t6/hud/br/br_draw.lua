-- Battle Royale HUD: layout and drawing helpers. Module of brhud.lua.
-- Sizes are in the HUD's safe-area units (1280x720 scaled to the screen and to
-- the player's safe area), so the panels follow the minimap at any resolution.

-- Minimap box of the game's compass.lua (CoD.Compass.AddMinimap):
-- setLeftRight(true, false, 13, 163), setTopBottom(true, false, 7, 187)
BRHud.MapLeft = 13
BRHud.MapWidth = 150
BRHud.MapBottom = 187
BRHud.MapTop = 7
BRHud.Gap = 3

BRHud.Font = function ()
	return CoD.fonts.Condensed or CoD.fonts.Default
end

BRHud.Rect = function (Parent, Left, Right, Top, Bottom, R, G, B, A)
	local Image = LUI.UIImage.new()
	-- Right == nil: anchored to the left edge only; otherwise to both edges
	Image:setLeftRight(true, Right ~= nil, Left, Right or Left)
	Image:setTopBottom(true, false, Top, Bottom)
	Image:setImage(RegisterMaterial("white"))
	Image:setRGB(R, G, B)
	Image:setAlpha(A)
	Parent:addElement(Image)
	return Image
end

BRHud.Icon = function (Parent, Material, Left, Top, Size, R, G, B)
	local Image = LUI.UIImage.new()
	Image:setLeftRight(true, false, Left, Left + Size)
	Image:setTopBottom(true, false, Top, Top + Size)
	Image:setImage(RegisterMaterial(Material))
	Image:setRGB(R, G, B)
	Parent:addElement(Image)
	return Image
end

-- Right == nil: anchored to the left edge; otherwise to both edges
BRHud.Text = function (Parent, Left, Right, Top, Height, Align)
	local Text = LUI.UIText.new()
	if Right == nil then
		Text:setLeftRight(true, false, Left, Left + 200)
	else
		Text:setLeftRight(true, true, Left, Right)
	end
	Text:setTopBottom(true, false, Top, Top + Height)
	Text:setFont(BRHud.Font())
	Text:setAlignment(Align or LUI.Alignment.Left)
	Text:setRGB(1, 1, 1)
	Text:setText("")
	Parent:addElement(Text)
	return Text
end

BRHud.TextWidth = function (Text, Size)
	local Ok, L, T, R = pcall(function ()
		return GetTextDimensions(Text, BRHud.Font(), Size)
	end)
	if Ok and R ~= nil and L ~= nil then
		return R - L
	end
	return string.len(Text) * Size * 0.45
end

-- 1-unit frame
BRHud.Outline = function (Parent, Left, Top, W, H, R, G, B, A)
	local Lines = {
		BRHud.Rect(Parent, Left, nil, Top, Top + 1, R, G, B, A),
		BRHud.Rect(Parent, Left, nil, Top + H - 1, Top + H, R, G, B, A),
		BRHud.Rect(Parent, Left, nil, Top, Top + H, R, G, B, A),
		BRHud.Rect(Parent, Left + W - 1, nil, Top, Top + H, R, G, B, A),
	}
	Lines[1]:setLeftRight(true, false, Left, Left + W)
	Lines[2]:setLeftRight(true, false, Left, Left + W)
	Lines[3]:setLeftRight(true, false, Left, Left + 1)
	Lines[4]:setLeftRight(true, false, Left + W - 1, Left + W)
	return Lines
end

BRHud.SetVisible = function (Element, Visible)
	if Visible then
		Element:setAlpha(1)
	else
		Element:setAlpha(0)
	end
end
