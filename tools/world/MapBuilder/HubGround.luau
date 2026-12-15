--!strict
-- Hub ground: the 280-wide round plaza, rune inlay rings, the four avenues, the Book Tower forecourt and kerbs.
-- Builds Workspace.Map.SpawnHub.Streets (paving tops: plaza 0.5, avenues 0.45). Lamps are HubLamps.
local P = require(script.Parent.HubParts)
local V3 = Vector3.new

return function(Kit: any): string
	local HL = Kit.shared("HubLayout")
	local parent = P.section(Kit, "Streets")

	Kit.disc(parent, "Plaza", Vector2.zero, HL.PAVE_Y, HL.PLAZA_R * 2, 2.5, "Paving")
	P.ring(Kit, parent, "RuneRing", Vector2.zero, 89, 0.5, 0.06, 6, 72, "Rune", false)
	P.ring(Kit, parent, "RuneRing", Vector2.zero, 115, 0.5, 0.06, 6, 96, "Rune", false)
	P.ring(Kit, parent, "GoldRing", Vector2.zero, 136, 0.5, 0.08, 1.5, 120, "Gold", false)

	local w = HL.AVENUES
	local function lane(name: string, a: Vector3, b: Vector3)
		Kit.box(
			parent,
			name,
			V3(math.min(a.X, b.X), -0.8, math.min(a.Z, b.Z)),
			V3(math.max(a.X, b.X), 0.45, math.max(a.Z, b.Z)),
			"Cobble"
		)
	end
	local hw, ew, sw = w.west.width / 2, w.east.width / 2, w.south.width / 2
	lane("AvenueWest", V3(-550, 0, -hw), V3(-139, 0, hw))
	lane("AvenueEast", V3(139, 0, -ew), V3(550, 0, ew))
	lane("AvenueSouth", V3(-sw, 0, 139), V3(sw, 0, 550))
	for _, s in { -1, 1 } do -- kerbs: 1.2 wide, 0.45 above the road
		local o0, o1 = if s > 0 then 0 else -1.2, if s > 0 then 1.2 else 0
		Kit.box(parent, "Kerb", V3(-550, 0, s * hw + o0), V3(-139, 0.9, s * hw + o1), "Stone")
		Kit.box(parent, "Kerb", V3(139, 0, s * ew + o0), V3(550, 0.9, s * ew + o1), "Stone")
		Kit.box(parent, "Kerb", V3(s * sw + o0, 0, 139), V3(s * sw + o1, 0.9, 550), "Stone")
	end

	local ne = w.northEast
	local a, b = V3(ne.from.X, -0.05, ne.from.Y), V3(ne.to.X, -0.05, ne.to.Y)
	Kit.part(parent, "RoadNorthEast", V3(ne.width, 1, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), "Cobble")

	local f = HL.FORECOURT
	Kit.box(parent, "Forecourt", V3(f.x0, -0.5, f.z0), V3(f.x1, HL.PAVE_Y, f.z1), "Paving")
	Kit.box(parent, "ForecourtGold", V3(f.x0, 0.5, f.z0), V3(f.x1, 0.58, f.z0 + 1.2), "Gold", false)

	return `{P.countParts(parent)} parts`
end
