--!strict
-- Lantern posts (the village kit's LanternPost) along the avenues, the plaza rim and the forecourt, each lantern
-- hung toward the street. The lantern is tagged NightGlow (GlowColor) and carries a PointLight.
-- Builds Workspace.Map.SpawnHub.Streets.Lamps.
local P = require(script.Parent.HubParts)
local HK = require(script.Parent.HubHeroKit)
local V3 = Vector3.new
local SCALE = Vector3.one * 1.35 -- the kit post is 9.6 tall: this brings its lantern to the old 13-stud lamp head

return function(Kit: any): string
	local HL = Kit.shared("HubLayout")
	local streets = Kit.folder(Kit.area("SpawnHub", "jackon-jn"), "Streets") -- not P.section: that clears HubGround's paving
	local parent = Kit.folder(streets, "Lamps")
	Kit.clear(parent)

	-- the kit lantern post (HubHeroKit.LanternPost), its arm and lantern turned toward `arm` (the street)
	local function lamp(x: number, z: number, paved: boolean, arm: Vector2)
		local y = HL.groundY(x, z) + (if paved then HL.PAVE_Y else -0.3)
		local at = V3(x, y, z)
		local post =
			HK.place("LanternPost", parent, CFrame.fromMatrix(at, V3(arm.X, 0, arm.Y).Unit, Vector3.yAxis), SCALE)
		local glow = post:FindFirstChild("Glow") :: BasePart
		P.night(glow)
		Kit.light(glow, P.WARM, 38, 1)
	end

	local clear = OverlapParams.new()
	clear.FilterType = Enum.RaycastFilterType.Exclude
	clear.FilterDescendantsInstances = { streets, workspace.Terrain }
	local n, skipped = 0, 0
	local function add(x: number, z: number, arm: Vector2, paved: boolean?)
		local y = HL.groundY(x, z)
		for _, other in workspace:GetPartBoundsInBox(CFrame.new(x, y + 8, z), V3(3, 15, 3), clear) do
			if other.CanCollide and other.Transparency < 1 then
				skipped += 1
				return
			end
		end
		lamp(x, z, paved == true, arm)
		n += 1
	end
	for d = 170, 540, 56 do
		for _, s in { -1, 1 } do
			add(-d, s * (HL.AVENUES.west.width / 2 + 2.5), Vector2.new(0, -s))
			add(d, s * (HL.AVENUES.east.width / 2 + 2.5), Vector2.new(0, -s))
			add(s * (HL.AVENUES.south.width / 2 + 2.5), d, Vector2.new(-s, 0))
		end
	end
	local ne = HL.AVENUES.northEast
	local dir = (ne.to - ne.from).Unit
	local side = Vector2.new(-dir.Y, dir.X)
	for t = 80, 400, 60 do
		for _, s in { -1, 1 } do
			local p = ne.from + dir * t + side * s * (ne.width / 2 + 2.5)
			add(p.X, p.Y, -side * s)
		end
	end
	for k = 0, 15 do
		local a = k * 22.5
		local off = math.min(math.abs(a - 90), math.abs(a - 180), math.abs(a - 270), math.abs(a - 0), math.abs(a - 45))
		if off > 11 then
			local p = P.polar(131, a)
			add(p.X, p.Y, -p.Unit, true)
		end
	end
	for _, x in { -100, -60, 60, 100 } do
		add(x, -122, Vector2.new(0, 1), true)
	end
	return `{n} lamps ({skipped} spots taken by buildings), {P.countParts(parent)} parts`
end
