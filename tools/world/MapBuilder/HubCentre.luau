--!strict
-- Centre of the hub: the gazebo (5 steps, 8 marble columns, twin gold arches, banners, braziers), the floating
-- Narrator's Book with rune rings, the Waystone pedestal and grimoire, six spawn pads, the intro camera poses, and the
-- tilted world-map kiosk. Builds Workspace.Map.SpawnHub.CenterSpawn and .WorldMapKiosk.
local P = require(script.Parent.HubParts)
local HK = require(script.Parent.HubHeroKit)
local V3 = Vector3.new
local rad = math.rad

local function gazebo(Kit: any, HL: any, parent: Instance)
	local g = HL.GAZEBO
	for i, r in g.stepRadii do
		local top = g.stepRise * i
		-- invisible collision under the sculpted dais, so the walkable steps stay exactly as laid out
		Kit.disc(parent, `Step{i}`, Vector2.zero, top, r * 2, top + 1.5, "WhiteStone").Transparency = 1
		-- half step on the outer tread: a walking character cannot climb the full 2.4 rise, only half of it
		local half = top - g.stepRise / 2
		Kit.disc(parent, `Step{i}Half`, Vector2.zero, half, (r + 2) * 2, half + 1.5, "WhiteStone").Transparency = 1
	end
	local deck = g.stepRise * #g.stepRadii -- 12
	HK.place("HubGazeboDais", parent, CFrame.identity)
	Kit.disc(parent, "DeckRune", Vector2.zero, deck + 0.06, 58, 0.1, "Rune", false)
	Kit.disc(parent, "DeckGold", Vector2.zero, deck + 0.1, 36, 0.1, "DarkAshlar", false)

	-- columns and architrave
	local tops: { Vector3 } = {}
	for _, a in g.columnAngles do
		local p = P.polar(g.columnRadius, a)
		HK.place("HubGazeboColumn", parent, CFrame.new(p.X, deck, p.Y), nil, "Column")
		table.insert(tops, V3(p.X, deck + g.columnHeight + 1.5, p.Y))
	end
	local capY = deck + g.columnHeight -- 66
	for i, a in tops do
		local b = tops[i % #tops + 1]
		local mid = (a + b) / 2
		-- hanging banner facing the centre-out
		local out = Vector3.new(mid.X, 0, mid.Z).Unit
		local pos = V3(mid.X, capY - 11, mid.Z) + out * 0.6
		local banner = Kit.part(
			parent,
			"Banner",
			V3(7, 20, 0.4),
			CFrame.lookAt(pos, pos + out),
			if i % 2 == 0 then "ClothBlue" else "Cloth",
			false
		)
		banner:SetAttribute("Sway", true)
		Kit.part(
			parent,
			"BannerBar",
			V3(8, 0.8, 0.8),
			CFrame.lookAt(pos + V3(0, 10, 0), pos + V3(0, 10, 0) + out),
			"Gold",
			false
		)
		Kit.part(
			parent,
			"BannerTip",
			V3(7.4, 1.2, 0.5),
			CFrame.lookAt(pos - V3(0, 9.4, 0), pos - V3(0, 9.4, 0) + out),
			"Gold",
			false
		)
	end

	-- crown: pointed arches between the column heads (peak Y 78) under an open gold rib dome
	HK.place("HubGazeboCrown", parent, CFrame.new(0, capY, 0), nil, "Crown")

	-- braziers on the plaza just outside the dais
	for _, a in g.brazierAngles do
		local p = P.polar(g.brazierRadius, a)
		local y0 = 0
		Kit.column(parent, "BrazierStand", V3(p.X, y0, p.Y), 4, 3.4, "DarkStone")
		local bowl = Kit.column(parent, "BrazierBowl", V3(p.X, y0 + 4, p.Y), 1.2, 6.5, "Iron")
		Kit.tag(bowl, "AmbientLoop", { Loop = "FireLoop", Range = 70 })
		local flame = Kit.ball(parent, "BrazierFlame", V3(p.X, y0 + 6.6, p.Y), 3.6, "Glow", false)
		P.night(flame, Color3.fromRGB(255, 160, 70))
		P.fire(flame, 8)
		P.sparks(flame)
		Kit.light(flame, Color3.fromRGB(255, 150, 70), 46, 1.6)
	end
end

local function narratorBook(Kit: any, HL: any, parent: Instance)
	local g = HL.GAZEBO
	local B = CFrame.new(0, g.bookY, 0)
	local m = HK.place("HubNarratorBook", parent, B, nil, "NarratorBook")
	local spine = m:FindFirstChild("HGold") :: BasePart
	m.PrimaryPart = spine
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	Kit.tag(m, "Hover", { HoverAmp = 2, HoverPeriod = 7, Spin = 5, Hover = true })

	-- rune rings: two thin tilted gold rings (radius 30 and 37) with their glyphs carved in
	local ringsM = Kit.model(parent, "RuneRings")
	local spin = { 6, -9 } -- deg/s, read by the client from the RuneRing tag
	local tilts = { CFrame.identity, CFrame.Angles(rad(28), 0, 0) }
	for k = 1, 2 do
		local frame = B * tilts[k]
		local ring = HK.place(`HubRuneRing{k}`, ringsM, frame, nil, `RuneRing{k}`)
		for _, mesh in ring:GetChildren() do
			mesh:AddTag("RuneRing")
			mesh:SetAttribute("SpinSpeed", spin[k])
		end
	end
	ringsM.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	-- three loose pages fluttering round the book
	for i, at in { V3(-14, 14, 8), V3(16, 8, 12), V3(4, 18, -16) } do -- clear of the spinning book and both rings
		local page = HK.place(
			`HubBookPage{i}`,
			parent,
			B * CFrame.new(at) * CFrame.Angles(rad(18 - 12 * i), rad(70 * i), rad(10 * i - 20)),
			nil,
			`DriftPage{i}`
		)
		page.PrimaryPart = page:FindFirstChild("HPaper") :: BasePart
		Kit.tag(page, "Hover", { HoverAmp = 1.5 + i * 0.4, HoverPeriod = 4 + i * 1.3, Spin = 10 + i * 5 })
	end
end

local function waystone(Kit: any, HL: any, parent: Instance)
	local g = HL.GAZEBO
	local m = Kit.model(parent, "HubWaystone")
	local deck = g.stepRise * #g.stepRadii
	HK.place("HubGazeboPedestal", m, CFrame.new(0, deck, 0), nil, "Pedestal")
	-- the carved pedestal mesh is the look; this hidden cap carries the Waystone tag and the flat top to stand on
	local top =
		P.octagon(Kit, m, "PedestalTop", Vector2.zero, g.pedestalTopY - 1.5, g.pedestalTopY, g.pedestalWidth, "Rune")
	for _, cap in m:GetChildren() do
		if cap.Name == "PedestalTop" and cap:IsA("BasePart") then
			cap.Transparency = 1
		end
	end
	for i = 0, 7 do
		local p = P.polar(9.75, 45 * i) -- on the faces of the pedestal's stone drum
		local rune = Kit.part(m, "PedestalRune", V3(1.2, 2.4, 0.3), P.cf(p.X, deck + 3, p.Y, 45 * i), "Glow", false)
		Kit.tag(rune, "Pulse", { PulseLow = 0.1, PulseHigh = 0.7, PulsePeriod = 4 })
	end
	Kit.tag(
		top,
		"Waystone",
		{ WaystoneId = "Hub", Label = "Aevrathos Spawn", Hub = true, Landing = V3(0, deck + 3.5, 18) }
	)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	-- the hovering grimoire (sun and compass emblem)
	local gm = Kit.model(parent, "Grimoire")
	local B = CFrame.new(0, g.grimoireY, 0)
	local sz = g.grimoireSize
	local cover = Kit.part(gm, "Cover", V3(sz * 0.8, 1.2, sz), B, "Cloth", false)
	Kit.part(gm, "Pages", V3(sz * 0.7, 0.9, sz * 0.9), B * CFrame.new(0, 0.9, 0), "Paper", false)
	Kit.part(gm, "Corner", V3(sz * 0.8 + 0.4, 0.3, 0.8), B * CFrame.new(0, 0.2, sz / 2), "Gold", false)
	Kit.part(gm, "Corner", V3(sz * 0.8 + 0.4, 0.3, 0.8), B * CFrame.new(0, 0.2, -sz / 2), "Gold", false)
	local sun = Kit.ball(gm, "Sun", V3(0, g.grimoireY + 2.4, 0), 3.2, "Glow", false)
	P.night(sun, Color3.fromRGB(255, 200, 100))
	Kit.light(sun, Color3.fromRGB(255, 210, 130), 28, 1.2)
	for i = 0, 7 do
		Kit.part(
			gm,
			"SunRay",
			V3(0.35, 0.35, 2.6),
			CFrame.new(0, g.grimoireY + 2.4, 0) * CFrame.Angles(0, rad(45 * i), 0) * CFrame.new(0, 0, -3.1),
			"Gold",
			false
		)
	end
	gm.PrimaryPart = cover
	gm.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	Kit.tag(gm, "Hover", { HoverAmp = 1, HoverPeriod = 5, Spin = 18, Hover = true })
end

local function pads(Kit: any, HL: any, parent: Instance)
	local sp = HL.SPAWN_PADS
	for _, a in sp.angles do
		local p = P.polar(sp.radius, a)
		local pad = Instance.new("SpawnLocation")
		pad.Name = "SpawnPad"
		pad.Size = V3(sp.size, 1, sp.size)
		pad.Anchored = true
		pad.Neutral = true
		pad.Duration = 0
		pad.CFrame = P.cf(p.X, 0, p.Y, a)
		pad.TopSurface = Enum.SurfaceType.Smooth
		Kit.apply(pad, "Kerb") -- dressed stone, not a polished gold slab
		pad.Parent = parent
		Kit.disc(parent, "PadRune", p, 0.58, 10, 0.12, "Rune", false)
		Kit.disc(parent, "PadCore", p, 0.64, 4, 0.1, "InlayGold", false)
	end
end

local function markers(Kit: any, parent: Instance)
	local function hidden(name: string, cf: CFrame, size: Vector3): Part
		local p = Kit.part(parent, name, size, cf, "Stone", false)
		p.Transparency = 1
		return p
	end
	-- intro: falls from above into the book, then the south avenue panorama
	Kit.tag(
		hidden("IntroCamera1", CFrame.lookAt(V3(0, 230, 150), V3(0, 105, 0)), V3(1, 1, 1)),
		"IntroCamera",
		{ Step = 1 }
	)
	Kit.tag(
		hidden("IntroCamera2", CFrame.lookAt(V3(0, 114, 38), V3(0, 105, 0)), V3(1, 1, 1)),
		"IntroCamera",
		{ Step = 2 }
	)
	Kit.tag(
		hidden("IntroCamera3", CFrame.lookAt(V3(0, 62, 46), V3(0, 22, 330)), V3(1, 1, 1)),
		"IntroCamera",
		{ Step = 3 }
	)
	Kit.tag(hidden("WeatherCentre", CFrame.new(0, 30, 0), V3(2, 2, 2)), "WeatherCentre")
	Kit.tag(
		hidden("StarLandingPlaza", CFrame.new(-60, 0.6, -70), V3(4, 0.2, 4)),
		"StarLanding",
		{ Label = "the grand plaza" }
	)
end

local function kiosk(Kit: any, HL: any, parent: Instance)
	local k = HL.KIOSK
	local F = P.cf(k.at.X, 0, k.at.Y, k.facing)
	P.octagon(Kit, parent, "KioskBase", k.at, -0.5, 2, 12, "WhiteStone")
	P.octagon(Kit, parent, "KioskPlinth", k.at, 1.5, 3, 8, "Marble")
	P.rel(Kit, parent, "KioskPost", F, V3(0, 5.5, 0), V3(2.6, 5, 2.6), "Marble")
	local tilt = F * CFrame.new(0, 8.4, 0) * CFrame.Angles(rad(-24), 0, 0)
	local board = Kit.part(parent, "KioskTop", V3(15, 0.9, 11), tilt, "Wood")
	Kit.part(parent, "KioskMap", V3(13.4, 0.2, 9.4), tilt * CFrame.new(0, 0.55, 0), "Paper", false)
	for _, s in { -1, 1 } do
		Kit.part(parent, "KioskFrame", V3(15.6, 0.7, 0.8), tilt * CFrame.new(0, 0.5, s * 5.6), "Gold", false)
		Kit.part(parent, "KioskFrame", V3(0.8, 0.7, 11.8), tilt * CFrame.new(s * 7.6, 0.5, 0), "Gold", false)
	end
	for i, off in { Vector3.new(-3.5, 0.8, -1.5), V3(2, 0.8, 1), V3(4.4, 0.8, -2.4) } do
		local pin = Kit.ball(parent, `KioskPin{i}`, (tilt * CFrame.new(off)).Position, 0.9, "Glow", false)
		Kit.tag(pin, "Pulse", { PulseLow = 0.05, PulseHigh = 0.5, PulsePeriod = 2.5 })
	end
	for _, s in { -1, 1 } do
		P.rel(Kit, parent, "KioskLampPost", F, V3(s * 9, 4, 3), V3(0.8, 8, 0.8), "Iron")
		P.lantern(Kit, parent, (F * CFrame.new(s * 9, 8.8, 3)).Position, 30)
	end
	Kit.tag(board, "MapKiosk")
end

return function(Kit: any): string
	local HL = Kit.shared("HubLayout")
	local centre = P.section(Kit, "CenterSpawn")
	gazebo(Kit, HL, centre)
	narratorBook(Kit, HL, centre)
	waystone(Kit, HL, centre)
	pads(Kit, HL, centre)
	markers(Kit, centre)
	local kioskFolder = P.section(Kit, "WorldMapKiosk")
	kiosk(Kit, HL, kioskFolder)
	return `CenterSpawn {P.countParts(centre)} parts, WorldMapKiosk {P.countParts(kioskFolder)} parts`
end
