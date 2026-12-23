-- Battle Royale HUD: the zone on the minimap and on the ESC map. Module of
-- brhud.lua.
-- A red square covers the whole map with a round hole (the zone now), plus a
-- thin line for the next circle. The hole is a br_zone_hole image, the rest of
-- the square plain rects around it, all clipped by a stencil to the map. While
-- the zone closes the hole moves and shrinks smoothly, worked out here from the
-- server's br_zm (see br_hud.gsc).
-- Both maps are made by CoD.Compass.new (compass.lua): the minimap with
-- COMPASS_TYPE_PARTIAL (150x150, centered on the player, turning with the view)
-- and the ESC map (class.lua, CoD.Compass.AddInGameMap) with COMPASS_TYPE_FULL
-- (the whole map image, north up). The minimap's drawing is part of our HUD,
-- over the game's minimap; the ESC map's goes inside the game's map element (see
-- BRHud.HookCompass below).
-- Data:
--   br_zm    "seq mode ms_left ms_total sx sy sr nx ny nr" (server, on each phase)
--   br_mm    "nwx nwy sex sey northyaw": world corners of the map image (server)
--   br_view  "x y yaw": where the player is and looks (br_client.csc)
--   compassMaxRange: world units per minimap height (each map sets its own; 2100
--   on Raid). The engine scales the minimap by height / compassMaxRange, with
--   the player at the center and the view up.

BRHud.ZoneR, BRHud.ZoneG, BRHud.ZoneB = 0.82, 0.16, 0.13
BRHud.ZoneAlpha = 0.25
BRHud.ZoneLineAlpha = 0.85
BRHud.ZoneLineWidth = 1.5
BRHud.ZoneRings = { { 2, "br_zone_ring1" }, { 4, "br_zone_ring2" }, { 8, "br_zone_ring3" }, { 16, "br_zone_ring4" } }

BRHud.ZoneClock = { key = "", zone = {}, msLeft = 0 }

-- The player's view as the minimap uses it (BRHud.UpdateView)
BRHud.View = { ok = false, x = 0, y = 0, yaw = 0 }

-- Reads br_view, once per minimap tick
BRHud.UpdateView = function ()
	local N = BRHud.Numbers(BRHud.Dvar("br_view"))
	if #N >= 3 then
		local V = BRHud.View
		V.x, V.y, V.yaw = N[1], N[2], N[3]
		V.ok = true
	end
end

BRHud.Place = function (Image, Left, Top, Right, Bottom)
	if Right - Left <= 0 or Bottom - Top <= 0 then
		Image:setAlpha(0)
		return
	end
	Image:setLeftRight(true, false, Left, Right)
	Image:setTopBottom(true, false, Top, Bottom)
	Image:setAlpha(Image.brAlpha)
end

BRHud.ZonePiece = function (Parent, Material, R, G, B, A)
	local Image = LUI.UIImage.new()
	Image:setLeftRight(true, false, 0, 0)
	Image:setTopBottom(true, false, 0, 0)
	Image:setImage(RegisterMaterial(Material))
	Image:setRGB(R, G, B)
	Image.brAlpha = A
	Image:setAlpha(0)
	Parent:addElement(Image)
	return Image
end

-- Full: the ESC map, otherwise the minimap. A Size x Size square whose top left
-- corner is at Left, Top of its parent.
BRHud.NewZoneMap = function (Full, Left, Top, Size)
	-- A container with a stencil, like the game's own map (compass.lua)
	local Map = (LUI.UIContainer or LUI.UIElement).new()
	Map:setLeftRight(true, false, Left, Left + Size)
	Map:setTopBottom(true, false, Top, Top + Size)
	Map:setUseStencil(true)
	Map.full = Full
	Map.width = Size
	Map.height = Size
	local R, G, B, A = BRHud.ZoneR, BRHud.ZoneG, BRHud.ZoneB, BRHud.ZoneAlpha
	Map.hole = BRHud.ZonePiece(Map, "br_zone_hole", R, G, B, A)
	Map.top = BRHud.ZonePiece(Map, "white", R, G, B, A)
	Map.bottom = BRHud.ZonePiece(Map, "white", R, G, B, A)
	Map.left = BRHud.ZonePiece(Map, "white", R, G, B, A)
	Map.right = BRHud.ZonePiece(Map, "white", R, G, B, A)
	Map.line = BRHud.ZonePiece(Map, "br_zone_ring1", 1, 1, 1, BRHud.ZoneLineAlpha)
	Map.lineMaterial = "br_zone_ring1"
	Map.msLeft = 0
	Map:registerEventHandler("br_zm_tick", BRHud.TickZoneMap)
	-- 1 ms: LUI.UITimer runs on an animation (luitimer.lua), so this ticks once
	-- per frame; 16 skips frames above 60 FPS and the zone lags behind the map
	Map:addElement(LUI.UITimer.new(1, "br_zm_tick", false, Map))
	return Map
end

-- World position -> position on this map, in units from its top left; also
-- returns units per world unit. nil when the data is not there yet.
BRHud.ZoneMapTransform = function (Map)
	local W, H = Map.width, Map.height
	if Map.full then
		local C = BRHud.Numbers(BRHud.Dvar("br_mm"))
		if #C < 5 then
			return nil
		end
		local North = math.rad(C[5])
		local Nx, Ny = math.cos(North), math.sin(North)
		local Ex, Ey = Ny, -Nx
		local Dx, Dy = C[3] - C[1], C[4] - C[2]
		local WorldW = Dx * Ex + Dy * Ey
		local WorldH = -(Dx * Nx + Dy * Ny)
		if WorldW <= 0 or WorldH <= 0 then
			return nil
		end
		local Scale = W / WorldW
		return function (X, Y)
			local Px, Py = X - C[1], Y - C[2]
			return (Px * Ex + Py * Ey) * W / WorldW, -(Px * Nx + Py * Ny) * H / WorldH
		end, Scale
	end
	local View = BRHud.View
	if not View.ok then
		return nil
	end
	local Range = BRHud.DvarNumber("compassMaxRange")
	if Range <= 0 then
		Range = 2100
	end
	local Half = W / 2
	local Scale = H / Range
	local Yaw = math.rad(View.yaw)
	local Fx, Fy = math.cos(Yaw), math.sin(Yaw)
	local Rx, Ry = Fy, -Fx
	return function (X, Y)
		local Dx, Dy = X - View.x, Y - View.y
		return Half + (Dx * Rx + Dy * Ry) * Scale, H / 2 - (Dx * Fx + Dy * Fy) * Scale
	end, Scale
end

BRHud.TickZoneMap = function (Map, Event)
	pcall(BRHud.DrawZoneMap, Map, Event)
end

BRHud.DrawZoneMap = function (Map, Event)
	-- Zone data: one countdown for every map, restarted whenever the server sends
	-- a new br_zm and run by the minimap, which lives all match. The ESC map is
	-- made again each time the menu opens, so its own countdown would start over
	-- from the phase's start. It only runs it when no minimap does.
	if not Map.full then
		BRHud.UpdateView()
	end
	local Clock = BRHud.ZoneClock
	local Key = BRHud.Dvar("br_zm")
	if Key ~= Clock.key then
		Clock.key = Key
		Clock.zone = BRHud.Numbers(Key)
		Clock.msLeft = Clock.zone[3] or 0
		Clock.owner = nil
	elseif Event and Event.timeElapsed then
		if Clock.owner == nil or (Map.full == false and Clock.owner ~= Map) then
			Clock.owner = Map
		end
		if Clock.owner == Map then
			Clock.msLeft = math.max(0, Clock.msLeft - Event.timeElapsed)
		end
	end
	Map.msLeft = Clock.msLeft
	local Z = Clock.zone
	local Mode = Z[2] or 0
	local Transform, Scale
	local Visible = Map.full or BRHud.MinimapVisible(Map.controller)
	if Visible and Mode ~= 0 and #Z >= 10 and BRHud.Dvar("br_hz_on") == "1" then
		Transform, Scale = BRHud.ZoneMapTransform(Map)
	end
	if Transform == nil then
		Map:setAlpha(0)
		return
	end
	Map:setAlpha(1)

	-- The zone now (the hole) and the next circle (the line)
	local Sx, Sy, Sr = Z[5], Z[6], Z[7]
	local Nx, Ny, Nr = Z[8], Z[9], Z[10]
	if Mode == 2 and Z[4] > 0 then
		local F = 1 - Map.msLeft / Z[4]
		Sx, Sy, Sr = Sx + (Nx - Sx) * F, Sy + (Ny - Sy) * F, Sr + (Nr - Sr) * F
	end
	if Mode == 3 then
		Sr = 0
	end
	local W, H = Map.width, Map.height
	local Cx, Cy = Transform(Sx, Sy)
	local Rad = Sr * Scale
	if Rad < 0.5 then
		Map.hole:setAlpha(0)
		BRHud.Place(Map.top, 0, 0, W, H)
		Map.bottom:setAlpha(0)
		Map.left:setAlpha(0)
		Map.right:setAlpha(0)
	else
		local T, B = Cy - Rad, Cy + Rad
		BRHud.Place(Map.hole, Cx - Rad, T, Cx + Rad, B)
		BRHud.Place(Map.top, 0, 0, W, math.min(T, H))
		BRHud.Place(Map.bottom, 0, math.max(B, 0), W, H)
		BRHud.Place(Map.left, 0, math.max(T, 0), math.min(Cx - Rad, W), math.min(B, H))
		BRHud.Place(Map.right, math.max(Cx + Rad, 0), math.max(T, 0), W, math.min(B, H))
	end

	local LineRad = Nr * Scale
	if Mode == 3 or LineRad < 1 then
		Map.line:setAlpha(0)
		return
	end
	-- Line image whose width is closest to ZoneLineWidth units at this size
	local Want = BRHud.ZoneLineWidth * 512 / (2 * LineRad)
	local Best = BRHud.ZoneRings[1]
	for _, Ring in ipairs(BRHud.ZoneRings) do
		if math.abs(math.log(Ring[1] / Want)) < math.abs(math.log(Best[1] / Want)) then
			Best = Ring
		end
	end
	if Best[2] ~= Map.lineMaterial then
		Map.lineMaterial = Best[2]
		Map.line:setImage(RegisterMaterial(Best[2]))
	end
	local Lx, Ly = Transform(Nx, Ny)
	BRHud.Place(Map.line, Lx - LineRad, Ly - LineRad, Lx + LineRad, Ly + LineRad)
end

-- The minimap is drawn by our HUD over the game's (the same 150x150 square the
-- zone panel lines up with), hidden whenever the game hides its minimap
-- (compass.lua, UpdateMinimapVisibility). It cannot go inside the game's element:
-- the minimap is built before HookCompass can wrap CoD.Compass.new.
BRHud.NewMiniZoneMap = function (Controller)
	local Map = BRHud.NewZoneMap(false, BRHud.MapLeft, BRHud.MapTop, BRHud.MapWidth)
	Map.controller = Controller
	return Map
end

-- The ESC map: class.lua builds it with CoD.Compass.AddInGameMap, which calls
-- CoD.Compass.new(defaults, COMPASS_TYPE_FULL). The drawing goes inside the
-- element that new returns.
-- Side of the ESC map image in units. The element is smaller than the image and
-- getLocalRect does not work there, so this was measured on the screen.
BRHud.FullMapSize = 300

BRHud.HookCompass = function ()
	local Compass = CoD.Compass
	if Compass == nil or Compass.new == nil or Compass.BROriginalNew ~= nil then
		return
	end
	local Original = Compass.new
	Compass.BROriginalNew = Original
	Compass.new = function (...)
		local Element = Original(...)
		pcall(BRHud.AddFullZoneMap, Element, ...)
		return Element
	end
end

BRHud.AddFullZoneMap = function (Element, Defaults, Type)
	local Full = CoD.COMPASS_TYPE_FULL or 1
	if Type ~= Full or Element == nil or Element.addElement == nil then
		return
	end
	if UIExpression.DvarString(nil, "g_gametype") ~= "dm" then
		return
	end
	-- The engine draws the map image as a BRHud.FullMapSize square from the
	-- element's top left, past the element's own box (about 260 units)
	Element:addElement(BRHud.NewZoneMap(true, 0, 0, BRHud.FullMapSize))
end
pcall(BRHud.HookCompass)
