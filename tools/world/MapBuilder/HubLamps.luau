--!strict
-- Rune streetlamps along the avenues, the plaza rim and the forecourt. The glowing head is tagged NightGlow
-- (GlowColor) and carries a PointLight. Builds Workspace.Map.SpawnHub.Streets.Lamps.
local P = require(script.Parent.HubParts)
local V3 = Vector3.new

return function(Kit: any): string
	local HL = Kit.shared("HubLayout")
	local streets = Kit.folder(Kit.area("SpawnHub", "jackon-jn"), "Streets") -- not P.section: that clears HubGround's paving
	local parent = Kit.folder(streets, "Lamps")
	Kit.clear(parent)

	local function lamp(x: number, z: number, paved: boolean)
		-- on the plaza or forecourt paving, else sunk 0.3 so the post foot stays in the slope
		local y = HL.groundY(x, z) + (if paved then HL.PAVE_Y else -0.3)
		Kit.column(parent, "LampPost", V3(x, y, z), 12, 1.2, "Iron")
		Kit.column(parent, "LampCollar", V3(x, y + 8.05, z), 0.8, 2.4, "Gold", false)
		Kit.part(parent, "LampCap", V3(3.2, 0.7, 3.2), CFrame.new(x, y + 11.95, z), "Rune", false)
		local head = Kit.ball(parent, "LampHead", V3(x, y + 13.55, z), 3, "Glow", false)
		P.night(head)
		Kit.light(head, P.WARM, 38, 1)
		Kit.part(parent, "LampTop", V3(1.6, 1.4, 1.6), CFrame.new(x, y + 15.55, z), "Gold", false)
	end

	-- a lamp is left out where a building or yard already stands on its spot
	local clear = OverlapParams.new()
	clear.FilterType = Enum.RaycastFilterType.Exclude
	clear.FilterDescendantsInstances = { streets, workspace.Terrain }
	local n, skipped = 0, 0
	local function add(x: number, z: number, paved: boolean?)
		local y = HL.groundY(x, z)
		for _, other in workspace:GetPartBoundsInBox(CFrame.new(x, y + 8, z), V3(3, 15, 3), clear) do
			if other.CanCollide and other.Transparency < 1 then
				skipped += 1
				return
			end
		end
		lamp(x, z, paved == true)
		n += 1
	end
	for d = 170, 540, 56 do
		for _, s in { -1, 1 } do
			add(-d, s * (HL.AVENUES.west.width / 2 + 2.5))
			add(d, s * (HL.AVENUES.east.width / 2 + 2.5))
			add(s * (HL.AVENUES.south.width / 2 + 2.5), d)
		end
	end
	local ne = HL.AVENUES.northEast
	local dir = (ne.to - ne.from).Unit
	local side = Vector2.new(-dir.Y, dir.X)
	for t = 80, 400, 60 do
		for _, s in { -1, 1 } do
			local p = ne.from + dir * t + side * s * (ne.width / 2 + 2.5)
			add(p.X, p.Y)
		end
	end
	for k = 0, 15 do
		local a = k * 22.5
		local off = math.min(math.abs(a - 90), math.abs(a - 180), math.abs(a - 270), math.abs(a - 0), math.abs(a - 45))
		if off > 11 then
			local p = P.polar(131, a)
			add(p.X, p.Y, true)
		end
	end
	for _, x in { -100, -60, 60, 100 } do
		add(x, -122, true)
	end
	return `{n} lamps ({skipped} spots taken by buildings), {P.countParts(parent)} parts`
end
