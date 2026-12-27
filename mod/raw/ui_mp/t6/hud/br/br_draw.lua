-- Battle Royale HUD: layout and drawing helpers. Module of brhud.lua.
-- Sizes are in the HUD's safe-area units (1280x720 scaled to the screen and to
-- the player's safe area), so the panels follow the minimap at any resolution.

-- Minimap box of the game's compass.lua (CoD.Compass.AddMinimap):
-- setLeftRight(true, false, 13, 163), setTopBottom(true, false, 7, 187)
BRHud.MapLeft = 13
BRHud.MapWidth = 150
-- Where its drawing ends: the box goes on 6 units below the compass strip
BRHud.MapBottom = 181
BRHud.MapTop = 7
BRHud.Gap = 2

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

-- Key bound to the first of these commands that has one, as the game's own prompts show
-- it. nil if none has
BRHud.Key = function (Controller, ...)
	for _, Command in ipairs({ ... }) do
		local Ok, Key = pcall(function ()
			return Engine.GetKeyBindingLocalizedString(Controller, Command, 0)
		end)
		if Ok and Key ~= nil and Key ~= "" then
			return tostring(Key)
		end
	end
	return nil
end

-- true if the last device used was a gamepad: the keys are then drawings of its buttons
BRHud.Gamepad = function ()
	local Ok, Gamepad = pcall(function ()
		return Engine.LastInput_Gamepad()
	end)
	return Ok and Gamepad and true or false
end

-- With two keys bound the game gives both in one text, "J or K". That word goes smaller
-- and centered, or it reads as a third key. Returns the first key, the word and the
-- second key; the last two are nil with one key.
BRHud.SplitKeys = function (Name)
	local Ok, Word = pcall(function ()
		-- It comes between two control characters, which the text with the keys does not have
		return (string.gsub(Engine.Localize("KEY_OR"), "%c", ""))
	end)
	if Ok and Word ~= nil and Word ~= "" then
		local From, To = string.find(Name, " " .. Word .. " ", 1, true)
		if From ~= nil then
			return string.sub(Name, 1, From - 1), Word, string.sub(Name, To + 1)
		end
	end
	return Name, nil, nil
end

BRHud.KeyOrSize = 0.6
BRHud.KeyOrGap = 0.3
-- Between a key and the text next to it: about a space
BRHud.KeyGap = 5

BRHud.KeyWidth = function (Name, Size)
	local First, Word, Second = BRHud.SplitKeys(Name)
	local W = BRHud.TextWidth(First, Size)
	if Word ~= nil then
		W = W + BRHud.TextWidth(Word, Size * BRHud.KeyOrSize) + BRHud.TextWidth(Second, Size) + Size * BRHud.KeyOrGap * 2
	end
	return math.ceil(W)
end

-- Name of a key in yellow, or two with the small word between them
BRHud.NewKeyText = function (Parent, Top, Size)
	local Small = Size * BRHud.KeyOrSize
	local Text = { size = Size }
	Text.parts = {
		BRHud.Text(Parent, 0, 0, Top, Size, LUI.Alignment.Center),
		BRHud.Text(Parent, 0, 0, Top + (Size - Small) / 2, Small, LUI.Alignment.Center),
		BRHud.Text(Parent, 0, 0, Top, Size, LUI.Alignment.Center),
	}
	for _, Part in ipairs(Text.parts) do
		Part:setRGB(0.95, 0.76, 0.19)
	end
	return Text
end

-- Centered in the W units of its box
BRHud.SetKeyText = function (Text, Name, W)
	local First, Word, Second = BRHud.SplitKeys(Name)
	Text.parts[1]:setText(First)
	Text.parts[2]:setText(Word or "")
	Text.parts[3]:setText(Second or "")
	if Word == nil then
		Text.parts[1]:setLeftRight(true, false, 0, W)
		return
	end
	local Gap = Text.size * BRHud.KeyOrGap
	local X = (W - BRHud.KeyWidth(Name, Text.size)) / 2
	for I, Piece in ipairs({ First, Word, Second }) do
		local Size = Text.size
		if I == 2 then
			Size = Size * BRHud.KeyOrSize
		end
		local WPiece = BRHud.TextWidth(Piece, Size)
		Text.parts[I]:setLeftRight(true, false, X, X + WPiece)
		X = X + WPiece + Gap
	end
end

-- The name of a key next to a text. A gamepad button is drawn as tall as the text
BRHud.NewKeyBox = function (Parent, Top, Size)
	local Box = LUI.UIElement.new()
	Box:setTopBottom(true, false, Top, Top + Size)
	Parent:addElement(Box)
	Box.size = Size
	Box.key = BRHud.NewKeyText(Box, 0, Size)
	return Box
end

BRHud.KeyBoxWidth = function (Box, Name)
	return BRHud.KeyWidth(Name, Box.size)
end

BRHud.SetKeyBox = function (Box, Left, Name)
	local W = BRHud.KeyBoxWidth(Box, Name)
	Box:setLeftRight(true, false, Left, Left + W)
	BRHud.SetKeyText(Box.key, Name, W)
end

BRHud.SetVisible = function (Element, Visible)
	if Visible then
		Element:setAlpha(1)
	else
		Element:setAlpha(0)
	end
end
