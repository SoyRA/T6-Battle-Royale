-- Battle Royale HUD: the data. Module of brhud.lua.
-- It comes from the server as client dvars (br_hud.gsc), texts already in the
-- player's language:
--   br_hz_on      "1" show / "0" hide the zone panel
--   br_hz_label   "ZONE CLOSES IN:" ...
--   br_hz_timer   "seq ms_left ms_total mode" (mode 0 hidden, 1 white, 2 red);
--                 counted down here, so the server sends it once per phase
--   br_hz_alive   "ALIVE: 5 / 18"
--   br_hz_kills   "KILLS: 0" (the player's own)
--   br_hz_kfmt    "KILLS: #" and br_hz_klist "0 3 0 1 ...": kills of every
--                 player by client number, for the player being spectated
--   br_hp_list    "h a m r n ...": health, armor, medkits, rarity of the weapon
--                 in hand (-1 none) and its attachments, of every player by
--                 client number (0 0 0 -1 0 when dead), sent when any changes.
--                 While alive, only the player's own: the rest come as when dead
--   br_hp_me      the player's own client number
--   br_hp_name    the player's own name
--   br_hp_max     "125 200": max health and max armor
--   br_heal       "seq ms amount": medkit in use for ms, then +amount health
--   br_rar_names  "Common|Uncommon|Rare|Epic|Legendary" (colors: BRHud.RarityColors)
--   br_hint       "r g b|line|name|subline": pickup prompt, "" to hide; the line has
--                 [{+activate}] where the player's key goes. With "|r g b|line|name"
--                 after it, a second box under the first
--   br_open       "seq ms": supply crate being opened, for ms; 0 stopped
--   br_inv        "selected|weapon|next|drop|close|name|name...": the list of
--                 attachments of the weapon in hand, "" when closed
--   br_out        meters to the zone, "" when inside; br_out_t the title and
--                 br_out_fmt "Distance: # m"
--   br_note       "seq text": one-line notice under the pickup prompt
--   br_alert      "seq severity|title|line": alert next to the minimap;
--                 severity info / warn / bang picks the icon and the color
--   br_zm, br_mm  the zone and the corners of the map image (see
--                 br_zonemap.lua)
--   br_sb         "Place|Alive|0 3 -1 ...|Battle Royale|Find...": titles, place of every
--                 player by client number (0 alive, -1 not in this match), name and
--                 description of the mode, for TAB and the ESC menu
--   br_dep        "CLICK|to choose where to land": line under the deploy map
--   br_hud_key    "match send": sent last in each full send; tells this match's
--                 data from the last one's (BRHud.Fresh)
-- br_view, where the player is, comes from the client script br_client.csc.
-- The server reads two dvars back with getclientdvar, which only works for some
-- names, scr_* among them: scr_br_lui (whether this HUD loaded, brhud.lua) and
-- scr_br_bits (BRHud.WatchedBits, br_visibility.lua).

BRHud.RawDvar = function (Name)
	local Ok, Value = pcall(function () return UIExpression.DvarString(nil, Name) end)
	if Ok and Value ~= nil then
		return Value
	end
	return ""
end

-- Client dvars outlive the match (and the connection), so a new HUD
-- would show the last match's data until the server sends this one's. The
-- server ends each full send with br_hud_key "<match> <send>"; the value there
-- when the HUD was built (BRHud.BuildKey) is old, any other is this match's.
-- Until then the panels show at once with these defaults instead of waiting.
-- Texts (titles, formats, rarity names) are kept: only the language they are in
-- depends on the player, not on the match.
BRHud.BuildKey = nil
BRHud.MatchDefaults = {
	br_hz_on = "1",
	br_hz_timer = "",
	br_hz_alive = "",
	br_hz_kills = "",
	br_hz_klist = "",
	br_hint = "",
	br_inv = "",
	br_sb = "",
	br_out = "",
	br_zm = "",
}

BRHud.Fresh = function ()
	return BRHud.BuildKey == nil or BRHud.RawDvar("br_hud_key") ~= BRHud.BuildKey
end

BRHud.Dvar = function (Name)
	local Default = BRHud.MatchDefaults[Name]
	if Default ~= nil and not BRHud.Fresh() then
		return Default
	end
	return BRHud.RawDvar(Name)
end

BRHud.DvarNumber = function (Name)
	return tonumber(BRHud.Dvar(Name)) or 0
end

BRHud.Numbers = function (Text)
	local List = {}
	for Word in string.gmatch(Text, "%S+") do
		table.insert(List, tonumber(Word) or 0)
	end
	return List
end

BRHud.Split = function (Text, Sep)
	local Parts = {}
	local Start = 1
	while true do
		local At = string.find(Text, Sep, Start, true)
		if At == nil then
			table.insert(Parts, string.sub(Text, Start))
			return Parts
		end
		table.insert(Parts, string.sub(Text, Start, At - 1))
		Start = At + 1
	end
end

BRHud.Color = function (Text)
	local C = {}
	for Word in string.gmatch(Text or "", "%S+") do
		table.insert(C, tonumber(Word) or 1)
	end
	return C[1] or 1, C[2] or 1, C[3] or 1
end

-- Client number of the player being watched while spectating, or nil.
-- Same source as the game's DeadSpectate card.
BRHud.WatchedClient = function (Controller)
	local Ok, Num = pcall(function ()
		if UIExpression.IsVisibilityBitSet(Controller, CoD.BIT_SPECTATING_CLIENT) ~= 1 then
			return nil
		end
		local Info = Engine.GetSpectatingClientInfo(Controller)
		if Info and Info.clientNum and Info.clientNum >= 0 then
			return Info.clientNum
		end
		return nil
	end)
	if Ok then
		return Num
	end
	return nil
end

BRHud.WatchedName = function (Controller)
	local Ok, Name = pcall(function ()
		local Info = Engine.GetSpectatingClientInfo(Controller)
		if Info == nil then
			return nil
		end
		-- Clan tag and name, as the game's spectator card wrote them
		local Name = Info.name or Info.playerName
		if Name ~= nil and Info.clanTag ~= nil and CoD.getClanTag ~= nil then
			return CoD.getClanTag(Info.clanTag) .. Name
		end
		return Name
	end)
	if Ok and Name ~= nil then
		return tostring(Name)
	end
	return ""
end

BRHud.ListStride = 5

-- Health, armor, medkits, rarity index and attachments of a client number, or nil.
-- Before this match's data arrives: full health and nothing else.
BRHud.ClientHealth = function (Num)
	if not BRHud.Fresh() then
		local MaxHealth = tonumber(string.match(BRHud.Dvar("br_hp_max"), "%S+") or "") or 0
		if MaxHealth <= 0 then
			MaxHealth = 125
		end
		return MaxHealth, 0, 0, -1, 0
	end
	local Index = 0
	local First = Num * BRHud.ListStride
	local Values = {}
	for Word in string.gmatch(BRHud.Dvar("br_hp_list"), "%S+") do
		if Index >= First then
			table.insert(Values, tonumber(Word) or 0)
			if #Values == BRHud.ListStride then
				return Values[1], Values[2], Values[3], Values[4], Values[5]
			end
		end
		Index = Index + 1
	end
	return nil
end
