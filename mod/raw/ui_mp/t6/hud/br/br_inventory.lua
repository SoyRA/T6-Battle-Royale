-- Battle Royale HUD: medkits, inventory, weapon rarity, pickup prompt, outside the zone and
-- one-line notices. Module of brhud.lua.

-- Medkit slot where the game's scorestreaks go (rewardselection.lua: a column
-- anchored bottom right, right edge -30, bottom slot right above the weapon
-- name), so its right edge lines up with the ammo panel (AmmoArea.Right -28).
BRHud.SlotSize = 40
BRHud.SlotRight = 30
BRHud.SlotBottom = 104
-- The inventory slot, on top of the medkits
BRHud.BagBottom = BRHud.SlotBottom + BRHud.SlotSize + 10
BRHud.BagWidth = 196
BRHud.BagRow = 18
BRHud.BagRows = 3
BRHud.HintTop = 76
BRHud.OutsideTop = 17
BRHud.NoticeTime = 2500

BRHud.Heal = { key = "", left = 0, total = 0, amount = 0 }

-- Same colors as br_raritycolor (br_hud.gsc)
BRHud.RarityColors = {
	[0] = { 1, 1, 1 },
	[1] = { 0.3, 1, 0.3 },
	[2] = { 0.3, 0.8, 1 },
	[3] = { 0.85, 0.4, 1 },
	[4] = { 1, 0.85, 0.1 },
}

BRHud.NewSlot = function (Parent, Material, Bottom)
	local S = BRHud.SlotSize
	local Slot = LUI.UIElement.new()
	Slot:setLeftRight(false, true, -BRHud.SlotRight - S, -BRHud.SlotRight)
	Slot:setTopBottom(false, true, -Bottom - S, -Bottom)
	BRHud.Rect(Slot, 0, nil, 0, S, 0, 0, 0, 0.6):setLeftRight(true, false, 0, S)
	BRHud.Outline(Slot, 0, 0, S, S, 1, 1, 1, 0.25)
	Slot.icon = BRHud.Icon(Slot, Material, 7, 6, S - 14, 1, 1, 1)
	-- Healing: a green border filling clockwise from the top left corner
	Slot.ring = {}
	for I = 1, 4 do
		local Line = BRHud.Rect(Slot, 0, nil, 0, 0, 0.37, 0.83, 0.42, 1)
		Line:setAlpha(0)
		Slot.ring[I] = Line
	end
	-- Key badge, bottom left, sized to the key name
	Slot.keyBox = LUI.UIElement.new()
	Slot.keyBox:setLeftRight(true, false, -5, 9)
	Slot.keyBox:setTopBottom(true, false, S - 9, S + 5)
	Slot:addElement(Slot.keyBox)
	Slot.keyBg = BRHud.Rect(Slot.keyBox, 0, 0, 0, 14, 0.05, 0.05, 0.05, 1)
	Slot.keyLines = BRHud.Outline(Slot.keyBox, 0, 0, 14, 14, 0.95, 0.76, 0.19, 1)
	Slot.keyText = BRHud.NewKeyText(Slot.keyBox, 2, 10)
	Slot.keyName = nil
	-- Count, bottom right, big; a black copy under it as a shadow
	Slot.countShadow = BRHud.Text(Slot, 0, 5, S - 11, 18, LUI.Alignment.Right)
	Slot.countShadow:setRGB(0, 0, 0)
	Slot.count = BRHud.Text(Slot, 0, 4, S - 12, 18, LUI.Alignment.Right)
	Parent:addElement(Slot)
	return Slot
end

BRHud.SetRing = function (Slot, Progress)
	local S = BRHud.SlotSize
	local Sides = {
		function (P) return 0, S * P, 0, 2 end,
		function (P) return S - 2, S, 0, S * P end,
		function (P) return S - S * P, S, S - 2, S end,
		function (P) return 0, 2, S - S * P, S end,
	}
	for I = 1, 4 do
		local P = Progress * 4 - (I - 1)
		if P > 1 then
			P = 1
		end
		local Line = Slot.ring[I]
		if P <= 0 then
			Line:setAlpha(0)
		else
			local L, R, T, B = Sides[I](P)
			Line:setLeftRight(true, false, L, R)
			Line:setTopBottom(true, false, T, B)
			Line:setAlpha(1)
		end
	end
end

BRHud.SetKeyBadge = function (Slot, Key)
	if Key == Slot.keyName then
		return
	end
	Slot.keyName = Key
	local W = math.max(14, BRHud.KeyWidth(Key, 10) + 6)
	Slot.keyBox:setLeftRight(true, false, -5, -5 + W)
	Slot.keyBg:setLeftRight(true, false, 0, W)
	Slot.keyLines[1]:setLeftRight(true, false, 0, W)
	Slot.keyLines[2]:setLeftRight(true, false, 0, W)
	Slot.keyLines[4]:setLeftRight(true, false, W - 1, W)
	BRHud.SetKeyText(Slot.keyText, Key, W)
end

-- "x2" at the bottom right; the slot is dim when there is none
BRHud.SetSlotCount = function (Slot, Count, None)
	Slot.count:setText("x" .. Count)
	Slot.countShadow:setText("x" .. Count)
	if Count > 0 then
		Slot.icon:setAlpha(0.45)
		Slot.count:setRGB(1, 1, 1)
	else
		Slot.icon:setAlpha(0.2)
		Slot.count:setRGB(None[1], None[2], None[3])
	end
end

-- The open inventory, to the left of its slot: the weapon, its attachments with
-- the chosen one marked, and what each key does
BRHud.NewBag = function (Parent)
	local W = BRHud.BagWidth
	local Row = BRHud.BagRow
	local Bag = LUI.UIElement.new()
	local Right = BRHud.SlotRight + BRHud.SlotSize + 8
	Bag:setLeftRight(false, true, -Right - W, -Right)
	Bag.bg = BRHud.Rect(Bag, 0, 0, 0, 0, 0, 0, 0, 0.6)
	Bag.title = BRHud.Text(Bag, 8, -8, 5, 13)
	Bag.title:setRGB(0.95, 0.76, 0.19)
	Bag.rows = {}
	for I = 1, BRHud.BagRows do
		local Line = LUI.UIElement.new()
		Line:setLeftRight(true, true, 0, 0)
		Line:setTopBottom(true, false, 22 + (I - 1) * Row, 22 + I * Row)
		Line.mark = BRHud.Rect(Line, 0, 0, 0, Row, 0.95, 0.76, 0.19, 0.25)
		Line.edge = BRHud.Rect(Line, 0, nil, 0, Row, 0.95, 0.76, 0.19, 1)
		Line.edge:setLeftRight(true, false, 0, 3)
		Line.text = BRHud.Text(Line, 10, -6, 3, 12)
		Bag:addElement(Line)
		Bag.rows[I] = Line
	end
	Bag.foot = LUI.UIElement.new()
	Bag.foot:setLeftRight(true, true, 0, 0)
	Bag:addElement(Bag.foot)
	Bag.keys = {}
	for I = 1, 3 do
		local Key = {}
		Key.box = LUI.UIElement.new()
		Key.box:setTopBottom(true, false, 4, 16)
		Bag.foot:addElement(Key.box)
		Key.lines = BRHud.Outline(Key.box, 0, 0, 12, 12, 0.95, 0.76, 0.19, 1)
		Key.key = BRHud.NewKeyText(Key.box, 1, 10)
		Key.text = BRHud.Text(Bag.foot, 0, nil, 5, 10)
		Key.text:setAlpha(0.85)
		Bag.keys[I] = Key
	end
	Bag:setAlpha(0)
	Parent:addElement(Bag)
	return Bag
end

-- The keys under the list, in order: next, drop, close
BRHud.BagKeys = { "+actionslot 1", "+activate", "+actionslot 2" }

BRHud.UpdateBag = function (Bag, Controller, Data)
	-- The names too: a key can be changed in the options with the list open
	local Names = {}
	if Data ~= "" then
		for I, Command in ipairs(BRHud.BagKeys) do
			Names[I] = BRHud.Key(Controller, Command) or "?"
		end
	end
	local Shown = Data .. "|" .. table.concat(Names, "|")
	if Shown == Bag.last then
		return
	end
	Bag.last = Shown
	if Data == "" then
		Bag:setAlpha(0)
		return
	end
	local Parts = BRHud.Split(Data, "|")
	local Selected = tonumber(Parts[1]) or 0
	local Count = 0
	Bag.title:setText(string.upper(Parts[2] or ""))
	for I = 1, BRHud.BagRows do
		local Line = Bag.rows[I]
		local Name = Parts[5 + I]
		BRHud.SetVisible(Line, Name ~= nil)
		if Name ~= nil then
			Count = I
			Line.text:setText(Name)
			local On = 0
			if I == Selected + 1 then
				On = 1
			end
			Line.mark:setAlpha(On * 0.25)
			Line.edge:setAlpha(On)
		end
	end
	local Foot = 22 + Count * BRHud.BagRow
	local H = Foot + 20
	Bag:setTopBottom(false, true, -BRHud.BagBottom - H, -BRHud.BagBottom)
	Bag.bg:setTopBottom(true, false, 0, H)
	Bag.foot:setTopBottom(true, false, Foot, H)

	-- "[7] Next  [F] Drop  [6] Close"
	local X = 8
	for I = 1, 3 do
		local Key = Bag.keys[I]
		local Name = Names[I]
		local Word = Parts[2 + I] or ""
		local W = math.max(12, BRHud.KeyWidth(Name, 10) + 6)
		Key.box:setLeftRight(true, false, X, X + W)
		Key.lines[1]:setLeftRight(true, false, 0, W)
		Key.lines[2]:setLeftRight(true, false, 0, W)
		Key.lines[4]:setLeftRight(true, false, W - 1, W)
		BRHud.SetKeyText(Key.key, Name, W)
		X = X + W + 3
		Key.text:setText(Word)
		W = BRHud.TextWidth(Word, 10)
		Key.text:setLeftRight(true, false, X, X + W + 2)
		X = X + W + 9
	end
	Bag:setLeftRight(false, true, -BRHud.SlotRight - BRHud.SlotSize - 8 - math.max(BRHud.BagWidth, X), -BRHud.SlotRight - BRHud.SlotSize - 8)
	Bag:setAlpha(1)
end

BRHud.NewInventory = function (Controller)
	local Inv = LUI.UIElement.new()
	Inv:setLeftRight(true, true, 0, 0)
	Inv:setTopBottom(true, true, 0, 0)
	Inv.controller = Controller

	-- Medkit slot and, to its left, the rarity of the weapon in hand
	Inv.right = LUI.UIElement.new()
	Inv.right:setLeftRight(true, true, 0, 0)
	Inv.right:setTopBottom(true, true, 0, 0)
	Inv:addElement(Inv.right)
	Inv.slot = BRHud.NewSlot(Inv.right, "br_hud_medkit", BRHud.SlotBottom)
	Inv.bagSlot = BRHud.NewSlot(Inv.right, "br_hud_bag", BRHud.BagBottom)
	Inv.bag = BRHud.NewBag(Inv.right)
	Inv.rarity = LUI.UIElement.new()
	local RarRight = BRHud.SlotRight + BRHud.SlotSize + 8
	Inv.rarity:setLeftRight(false, true, -RarRight - 200, -RarRight)
	Inv.rarity:setTopBottom(false, true, -BRHud.SlotBottom - 14, -BRHud.SlotBottom - 2)
	Inv.rarityText = BRHud.Text(Inv.rarity, 0, -6, 0, 12, LUI.Alignment.Right)
	Inv.rarityStrip = BRHud.Rect(Inv.rarity, 0, 0, 0, 12, 1, 1, 1, 1)
	Inv.rarityStrip:setLeftRight(false, true, -3, 0)
	Inv.right:addElement(Inv.rarity)

	-- Pickup prompt under the crosshair
	Inv.hint = LUI.UIElement.new()
	Inv.hint:setLeftRight(false, false, -130, 130)
	Inv.hint:setTopBottom(false, false, BRHud.HintTop, BRHud.HintTop + 44)
	Inv.hintBg = BRHud.Rect(Inv.hint, 0, 0, 0, 44, 0, 0, 0, 0.6)
	Inv.hintEdge = BRHud.Rect(Inv.hint, 0, nil, 0, 44, 1, 1, 1, 1)
	Inv.hintEdge:setLeftRight(true, false, 0, 3)
	Inv.hintBefore = BRHud.Text(Inv.hint, 0, nil, 4, 11)
	Inv.hintKeyBox = LUI.UIElement.new()
	Inv.hintKeyBox:setTopBottom(true, false, 3, 16)
	Inv.hint:addElement(Inv.hintKeyBox)
	Inv.hintKeyLines = BRHud.Outline(Inv.hintKeyBox, 0, 0, 14, 13, 0.95, 0.76, 0.19, 1)
	Inv.hintKey = BRHud.NewKeyText(Inv.hintKeyBox, 1, 11)
	Inv.hintAfter = BRHud.Text(Inv.hint, 0, nil, 4, 11)
	Inv.hintName = BRHud.Text(Inv.hint, 3, 0, 17, 15, LUI.Alignment.Center)
	Inv.hintSub = BRHud.Text(Inv.hint, 3, 0, 32, 10, LUI.Alignment.Center)
	Inv.hintSub:setAlpha(0.85)
	Inv:addElement(Inv.hint)

	-- Outside the zone, top center
	Inv.outside = LUI.UIElement.new()
	Inv.outside:setLeftRight(false, false, -150, 150)
	Inv.outside:setTopBottom(true, false, BRHud.OutsideTop, BRHud.OutsideTop + 28)
	BRHud.Rect(Inv.outside, 0, 0, 0, 28, 0, 0, 0, 0.6)
	BRHud.Rect(Inv.outside, 0, 0, 26, 28, 0.9, 0.15, 0.16, 1)
	BRHud.Icon(Inv.outside, "br_hud_warn", 10, 5, 16, 0.9, 0.15, 0.16)
	Inv.outsideTitle = BRHud.Text(Inv.outside, 32, -110, 5, 16)
	Inv.outsideTitle:setRGB(1, 0.29, 0.24)
	Inv.outsideDist = BRHud.Text(Inv.outside, 0, -10, 8, 12, LUI.Alignment.Right)
	Inv:addElement(Inv.outside)

	-- One-line notices, above the player panel
	Inv.note = LUI.UIElement.new()
	local NoteBottom = BRHud.PanelBottom + BRHud.PanelHeight + 6
	Inv.note:setLeftRight(false, false, -140, 140)
	Inv.note:setTopBottom(false, true, -NoteBottom - 18, -NoteBottom)
	BRHud.Rect(Inv.note, 0, 0, 0, 18, 0, 0, 0, 0.6)
	Inv.noteText = BRHud.Text(Inv.note, 0, 0, 3, 12, LUI.Alignment.Center)
	Inv:addElement(Inv.note)
	Inv.noteKey = BRHud.Dvar("br_note")
	Inv.noteLeft = 0

	Inv:registerEventHandler("br_hud_tick", BRHud.TickInventory)
	Inv:addElement(LUI.UITimer.new(50, "br_hud_tick", false, Inv))
	BRHud.TickInventory(Inv, { timeElapsed = 0 })
	return Inv
end

BRHud.TickHeal = function (Elapsed)
	local Key = BRHud.Dvar("br_heal")
	local Heal = BRHud.Heal
	if Key ~= Heal.key then
		Heal.key = Key
		local Parts = BRHud.Numbers(Key)
		Heal.total = Parts[2] or 0
		Heal.left = Heal.total
		Heal.amount = Parts[3] or 0
	elseif Heal.left > 0 then
		Heal.left = Heal.left - Elapsed
		if Heal.left < 0 then
			Heal.left = 0
		end
	end
end

BRHud.TickInventory = function (Inv, Event)
	local Elapsed = 0
	if Event and Event.timeElapsed then
		Elapsed = Event.timeElapsed
	end
	BRHud.TickHeal(Elapsed)

	-- Medkit slot and rarity: of the player being watched while spectating.
	-- Pickup prompt, outside the zone and notices: the player's own only.
	local On = BRHud.Dvar("br_hz_on") == "1"
	local Watched = BRHud.WatchedClient(Inv.controller)
	local Target = Watched
	if Target == nil then
		Target = BRHud.DvarNumber("br_hp_me")
	end
	local Health, Armor, Medkits, Rarity, Attachments = BRHud.ClientHealth(Target)
	local TargetAlive = On and Health ~= nil and Health > 0
	local Own = On and Watched == nil
	local Alive = Own and TargetAlive
	BRHud.SetVisible(Inv, On)

	-- Medkits and rarity stay after death too, like the player panel
	local TargetKnown = On and Health ~= nil
	BRHud.SetVisible(Inv.right, TargetKnown)
	if TargetKnown then
		local Slot = Inv.slot
		BRHud.SetSlotCount(Slot, Medkits or 0, { 1, 0.42, 0.36 })
		BRHud.SetSlotCount(Inv.bagSlot, Attachments or 0, { 0.6, 0.6, 0.6 })
		BRHud.SetKeyBadge(Inv.bagSlot, BRHud.Key(Inv.controller, "+actionslot 2") or "?")
		BRHud.SetKeyBadge(Slot, BRHud.Key(Inv.controller, "+actionslot 4") or "?")
		local Heal = BRHud.Heal
		if Watched == nil and Heal.left > 0 and Heal.total > 0 then
			BRHud.SetRing(Slot, 1 - Heal.left / Heal.total)
		else
			BRHud.SetRing(Slot, 0)
		end

		local Color = BRHud.RarityColors[Rarity or -1]
		local Names = BRHud.Split(BRHud.Dvar("br_rar_names"), "|")
		local Name = Names[(Rarity or -1) + 1]
		if Color == nil or Name == nil or Name == "" then
			Inv.rarity:setAlpha(0)
		else
			Inv.rarityText:setText(string.upper(Name))
			Inv.rarityText:setRGB(Color[1], Color[2], Color[3])
			Inv.rarityStrip:setRGB(Color[1], Color[2], Color[3])
			Inv.rarity:setAlpha(1)
		end
	end

	-- The open inventory
	local Bag = ""
	if Alive then
		Bag = BRHud.Dvar("br_inv")
	end
	BRHud.UpdateBag(Inv.bag, Inv.controller, Bag)

	-- Pickup prompt
	local Hint = BRHud.Dvar("br_hint")
	if not Alive or Hint == "" then
		Inv.hint:setAlpha(0)
	else
		-- With the name of the key: it can be changed in the options at any time
		local Command = string.match(Hint, "%[{(.-)}%]")
		local Shown = Hint
		if Command ~= nil then
			Shown = Hint .. "|" .. (BRHud.Key(Inv.controller, Command) or "")
		end
		if Shown ~= Inv.hintLast then
			Inv.hintLast = Shown
			local Parts = BRHud.Split(Hint, "|")
			local R, G, B = BRHud.Color(Parts[1])
			Inv.hintEdge:setRGB(R, G, B)
			Inv.hintName:setText(Parts[3] or "")
			Inv.hintName:setRGB(R, G, B)
			local Sub = Parts[4] or ""
			Inv.hintSub:setText(Sub)
			local H = 44
			if Sub == "" then
				H = 34
			end
			Inv.hintBg:setTopBottom(true, false, 0, H)
			Inv.hintEdge:setTopBottom(true, false, 0, H)
			BRHud.LayoutHintLine(Inv, Parts[2] or "")
		end
		Inv.hint:setAlpha(1)
	end

	-- Outside the zone
	local Out = BRHud.Dvar("br_out")
	if not Alive or Out == "" then
		Inv.outside:setAlpha(0)
	else
		Inv.outsideTitle:setText(BRHud.Dvar("br_out_t"))
		local Text = string.gsub(BRHud.Dvar("br_out_fmt"), "#", Out)
		Inv.outsideDist:setText(Text)
		Inv.outside:setAlpha(1)
	end

	-- Notice: shown for NoticeTime after each new one
	local Note = BRHud.Dvar("br_note")
	if Note ~= Inv.noteKey then
		Inv.noteKey = Note
		local Space = string.find(Note, " ", 1, true)
		if Space ~= nil then
			Inv.noteText:setText(string.sub(Note, Space + 1))
			Inv.noteLeft = BRHud.NoticeTime
		end
	elseif Inv.noteLeft > 0 then
		Inv.noteLeft = Inv.noteLeft - Elapsed
	end
	BRHud.SetVisible(Inv.note, Own and Inv.noteLeft > 0)
end

-- "Press [{+activate}] to pick up": text, the key in a yellow box, text,
-- centered as one line
BRHud.LayoutHintLine = function (Inv, Line)
	local Before, Command, After = string.match(Line, "^(.-)%[{(.-)}%](.*)$")
	local Key = nil
	if Command ~= nil then
		Key = BRHud.Key(Inv.controller, Command)
	end
	if Key == nil then
		-- No key to show: the whole line as text
		Before = string.gsub(Line, "%[{.-}%]", "")
		After = ""
	end
	local Size = 11
	local WBefore = BRHud.TextWidth(Before, Size)
	local WAfter = BRHud.TextWidth(After, Size)
	local WKey = 0
	if Key ~= nil then
		WKey = math.max(14, BRHud.KeyWidth(Key, Size) + 6)
	end
	local Gap = 4
	local Total = WBefore + WAfter + WKey
	if Key ~= nil then
		Total = Total + Gap * 2
	end
	local X = (260 - Total) / 2
	Inv.hintBefore:setText(Before)
	Inv.hintBefore:setLeftRight(true, false, X, X + WBefore + 2)
	X = X + WBefore
	if Key ~= nil then
		X = X + Gap
		Inv.hintKeyBox:setLeftRight(true, false, X, X + WKey)
		Inv.hintKeyLines[1]:setLeftRight(true, false, 0, WKey)
		Inv.hintKeyLines[2]:setLeftRight(true, false, 0, WKey)
		Inv.hintKeyLines[4]:setLeftRight(true, false, WKey - 1, WKey)
		BRHud.SetKeyText(Inv.hintKey, Key, WKey)
		Inv.hintKeyBox:setAlpha(1)
		X = X + WKey + Gap
	else
		Inv.hintKeyBox:setAlpha(0)
	end
	Inv.hintAfter:setText(After)
	Inv.hintAfter:setLeftRight(true, false, X, X + WAfter + 2)
end
