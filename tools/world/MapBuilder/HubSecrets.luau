--!strict
-- Hidden things: seven rune stones, the rune-door overlook courtyard with its sundial, the fog ghost bridge to the
-- pond islet with the veil candle, and the plaza photo spots. Builds Workspace.Map.SpawnHub.Secrets.
local P = require(script.Parent.HubParts)
local V3 = Vector3.new
local V2 = Vector2.new
local rad = math.rad

local function at(x: number, y: number, z: number, bearing: number?): CFrame
	return P.cf(x, y, z, bearing)
end

local function runeStone(Kit: any, f: Instance, index: number, pos: Vector3, bearing: number, golden: boolean)
	local m = Kit.model(f, `RuneStone{index}`)
	local b = at(pos.X, pos.Y, pos.Z, bearing)
	P.rel(Kit, m, "StoneFoot", b, V3(0, 0.6, 0), V3(5.6, 1.2, 3.8), "Rock")
	local stone = P.rel(Kit, m, "Stone", b, V3(0, 3.6, 0), V3(4.4, 6, 2.6), "Rock")
	P.rel(Kit, m, "StoneTop", b, V3(0, 6.9, 0), V3(3.4, 1.2, 2), "Rock", false)
	P.rel(Kit, m, "Moss", b, V3(-1.2, 1.5, -0.6), V3(2.4, 0.9, 1.6), "Leaf", false)
	local face = P.rel(Kit, m, "RuneMark", b, V3(0, 4, -1.35), V3(1.8, 2.8, 0.15), "Rune", false)
	P.night(face, Color3.fromRGB(255, 220, 140))
	Kit.tag(stone, "HiddenRune", { Index = index, GoldenHour = golden })
end

local function runes(Kit: any, HL: any, f: Instance)
	local pond = HL.POND_ISLET
	runeStone(Kit, f, 1, V3(-112, 0.5, -164), 135, false) -- forecourt, north-west corner, clear of the lobby wall
	runeStone(Kit, f, 2, V3(-250, 0.5, -134), 180, false) -- behind the Blacksmith
	runeStone(Kit, f, 3, V3(-300, 0.5, 50), 90, false) -- west of the Potion Shop
	runeStone(Kit, f, 4, V3(-38, 0.5, 420), 0, false) -- south avenue, beside the road
	runeStone(Kit, f, 5, V3(126, 0.5, 292), 270, false) -- behind the bell tower
	runeStone(Kit, f, 6, V3(pond.c.X - 3, pond.topY, pond.c.Y + 4), 225, false) -- on the pond islet
	runeStone(Kit, f, 7, V3(334, 36, 331), 0, true) -- on the cliff-dive ledge, only readable at golden hour
end

local function overlook(Kit: any, f: Instance)
	local m = Kit.model(f, "Overlook")
	local x0, z0, x1, z1 = -494, -224, -450, -176
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	Kit.box(m, "OverlookFloor", V3(x0, -0.1, z0), V3(x1, 0.5, z1), "Paving")
	Kit.room(m, "OverlookWalls", x0, z0, x1, z1, 0.5, 16, 3, "Stone", {
		N = {},
		S = {},
		W = {},
		E = { { at = (cz - (z0 + 3)), w = 14, h = 15 } },
	})
	-- the rune door: two leaves filling the east opening
	for _, dz in { -3.5, 3.5 } do
		local leaf =
			Kit.box(m, "RuneDoorLeaf", V3(x1 - 2.8, 0.5, cz + dz - 3.5), V3(x1 - 0.2, 15.5, cz + dz + 3.5), "Gold")
		Kit.tag(leaf, "RuneDoor")
		local sigil = Kit.part(m, "DoorSigil", V3(0.2, 6, 4), CFrame.new(x1 + 0.1, 8, cz + dz), "Rune", false)
		P.night(sigil, Color3.fromRGB(255, 215, 130))
	end
	-- the west parapet is low: the overlook's view
	Kit.box(m, "OverlookCut", V3(x0 + 0.1, 5.5, z0 + 12), V3(x0 + 2.9, 16.5, z1 - 12), "Stone")
	-- sundial: a dial with an hour ring and a gnomon
	local c = V2(cx, cz)
	P.octagon(Kit, m, "SundialBase", c, 0.4, 2.2, 14, "DarkStone")
	Kit.disc(m, "SundialDial", c, 2.6, 11, 0.5, "Marble")
	for h = 0, 11 do
		local p = P.polar(4.6, 30 * h)
		Kit.part(
			m,
			"HourMark",
			V3(0.5, 0.15, 1.4),
			CFrame.new(cx + p.X, 2.7, cz + p.Y) * CFrame.Angles(0, rad(-30 * h), 0),
			"Gold",
			false
		)
	end
	Kit.part(m, "Gnomon", V3(0.5, 6, 4.4), CFrame.new(cx, 5.4, cz + 1.4) * CFrame.Angles(rad(-36), 0, 0), "Gold")
	Kit.ball(m, "SundialJewel", V3(cx, 8.4, cz - 0.4), 1.2, "Crystal", false)
	-- benches and lanterns
	for _, s in { -1, 1 } do
		Kit.box(m, "Bench", V3(cx - 14, 0.5, cz + s * 10 - 1), V3(cx - 8, 2.2, cz + s * 10 + 1), "Wood")
		Kit.column(m, "LampPost", V3(cx + 6, 0.5, cz + s * 16), 9, 0.8, "Iron")
		P.lantern(Kit, m, V3(cx + 6, 10, cz + s * 16), 36)
	end
	-- path from the gate down to the west avenue
	Kit.box(f, "OverlookPath", V3(x1, 0, cz - 4), V3(-436, 0.4, cz + 4), "Path", false)
	Kit.box(f, "OverlookPath", V3(-444, 0, cz + 4), V3(-436, 0.4, -14), "Path", false)
	local land = Kit.part(m, "StarLandingOverlook", V3(4, 0.2, 4), CFrame.new(cx + 10, 0.6, cz), "Stone", false)
	land.Transparency = 1
	Kit.tag(land, "StarLanding", { Label = "the overlook" })
end

local function bridge(Kit: any, HL: any, f: Instance)
	local isl = HL.POND_ISLET
	local m = Kit.model(f, "GhostBridge")
	local a = V2(376, 441.6)
	local b = isl.c
	local dir = (b - a).Unit
	local len = (b - a).Magnitude - isl.r + 1
	local n = math.floor(len / 2.6)
	local yaw = math.atan2(-dir.X, -dir.Y) -- front (-Z) toward the islet
	for i = 0, n - 1 do
		local p = a + dir * (2.6 * i + 1.3)
		local plank = Kit.part(
			m,
			"Plank",
			V3(7, 0.6, 2.2),
			CFrame.new(p.X, isl.topY - 0.3, p.Y) * CFrame.Angles(0, yaw, 0),
			"Glass",
			false
		)
		plank.Color = Color3.fromRGB(190, 215, 255)
		plank.Transparency = 1
		plank.CanCollide = false
		plank.CanQuery = true
	end
	Kit.tag(m, "FogBridge", { RevealTransparency = 0.4 })
	for _, o in m:GetChildren() do
		o:SetAttribute("RevealTransparency", 0.4)
		o:AddTag("FogBridge")
	end
	m:RemoveTag("FogBridge")
	-- stone pier at the bank so the bridge has a start
	Kit.box(f, "BridgePier", V3(a.X - 4.5, -0.5, a.Y - 4.5), V3(a.X + 4.5, 0.5, a.Y + 4.5), "Stone")
	for _, s in { -1, 1 } do
		Kit.column(f, "PierPost", V3(a.X + s * 4, 0.5, a.Y - 2), 6, 1, "Timber")
		local l = P.lantern(Kit, f, V3(a.X + s * 4, 7, a.Y - 2), 28, Color3.fromRGB(190, 215, 255))
		l.Size = V3(1.4, 1.4, 1.4)
	end
	-- the islet: a rock stub from the pond bed to its top, with the veil candle
	Kit.disc(f, "Islet", isl.c, isl.topY, isl.r * 2, isl.topY - -12, "Rock")
	Kit.disc(f, "IsletTurf", isl.c, isl.topY + 0.15, isl.r * 2 - 2, 0.3, "Grass", false)
	local cp = V3(isl.c.X + 1.5, isl.topY, isl.c.Y - 1.5)
	Kit.column(f, "CandleStone", cp, 2.6, 3.2, "DarkStone")
	local candle = Kit.column(f, "Candle", cp + V3(0, 2.6, 0), 2.2, 1.1, "Paper")
	Kit.tag(candle, "FogShrine")
	local flame = Kit.ball(f, "CandleFlame", cp + V3(0, 5.3, 0), 0.9, "Glow", false)
	flame.Color = Color3.fromRGB(150, 200, 255)
	P.night(flame, Color3.fromRGB(150, 200, 255))
	Kit.light(flame, Color3.fromRGB(150, 200, 255), 22, 1.2)
end

local function photoSpots(Kit: any, f: Instance)
	local function spot(name: string, pos: Vector3, label: string, facing: number)
		local base = at(pos.X, 0.5, pos.Z, facing)
		P.octagon(Kit, f, name .. "Dais", V2(pos.X, pos.Z), 0.4, 1.7, 14, "Marble")
		P.octagon(Kit, f, name .. "DaisTop", V2(pos.X, pos.Z), 1.6, 2.1, 10, "Gold")
		local top = Kit.part(f, name, V3(6, 0.2, 6), base * CFrame.new(0, 1.7, 0), "Rune", false) -- rests on the dais top
		P.night(top, Color3.fromRGB(255, 225, 150))
		Kit.tag(top, "PhotoSpot", { Label = label })
		P.rel(Kit, f, "CameraPost", base, V3(5, 3.5, 3), V3(0.7, 7, 0.7), "Iron")
		P.rel(Kit, f, "CameraBody", base, V3(5, 7.4, 3), V3(2.4, 1.6, 2), "Iron", false)
		P.rel(Kit, f, "CameraLens", base, V3(5, 7.4, 1.6), V3(1.2, 1.2, 1), "Glass", false)
		P.lantern(Kit, f, (base * CFrame.new(-5, 7.5, 3)).Position, 30)
		P.rel(Kit, f, "CameraPostB", base, V3(-5, 3.5, 3), V3(0.7, 7, 0.7), "Iron")
	end
	spot("PhotoPlaza", V3(-100, 0, 100), "the Grand Plaza", 45)
	spot("PhotoDock", V3(276, 0, 400), "the lantern pond", 90)
end

return function(Kit: any): string
	local HL = Kit.shared("HubLayout")
	local f = P.section(Kit, "Secrets")
	runes(Kit, HL, f)
	overlook(Kit, f)
	bridge(Kit, HL, f)
	photoSpots(Kit, f)
	return `Secrets {P.countParts(f)} parts`
end
