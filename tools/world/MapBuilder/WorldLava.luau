--!strict
-- Lava zones: invisible parts tagged `Lava` over the molten surfaces a player can walk into; the Lava system burns
-- feet inside one. At Cinderhold: the moat round the island (a disc: the island rock, the viaduct deck and the pier
-- footings all stand above its top), the two lava channels on the keep deck and the two gutters beside the viaduct
-- deck. Measured from the kit (tools/blender_landmark_kit.py, cinder(): kit (x, y, z) is model-local (-x, z, y)).
-- Each zone runs from 3 under the lava's top to 0.9 over it, so feet on a channel kerb (top 25.5) stay clear.
-- The Draconic lava rivers (WorldLayout.LAVA_RIVERS) get the same zones in PIECE-stud lengths at the level WorldHeight
-- gives them, in OpenWorld.LavaRivers.
-- Run after WorldLandmarks: require(...MapBuilder:Clone())("WorldLava"). Safe to re-run (rebuilds Cinderhold.LavaZones
-- and OpenWorld.LavaRivers).
type Zone = { name: string, x: number, z: number, top: number, w: number, d: number, disc: boolean? }
local ZONES: { Zone } = {
	{ name = "Moat", x = 0, z = 0, top = 0.8, w = 426, d = 426, disc = true }, -- r 213, inside the basalt kerb at 216
	{ name = "ChannelWest", x = -91.5, z = 25, top = 24.4, w = 73, d = 6 }, -- keep wall (55) to curtain wall (128)
	{ name = "ChannelEast", x = 91.5, z = 25, top = 24.4, w = 73, d = 6 },
	{ name = "GutterWest", x = -13.9, z = -194, top = 23.45, w = 3.2, d = 128 }, -- outside the deck's kerbs (+-11.8)
	{ name = "GutterEast", x = 13.9, z = -194, top = 23.45, w = 3.2, d = 128 },
}
local UNDER, OVER = 3, 0.9
local PIECE = 40

return function(Kit: any): string
	local keep = Kit.area("OpenWorld", "jackon-jn"):FindFirstChild("Landmarks")
	local model = keep and keep:FindFirstChild("Cinderhold")
	assert(model and model:IsA("Model"), "WorldLava: run WorldLandmarks first (no Landmarks.Cinderhold)")
	local old = model:FindFirstChild("LavaZones")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "LavaZones"
	local pivot = model:GetPivot()
	for _, z in ZONES do
		local p = Instance.new("Part")
		p.Name = z.name
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Transparency = 1
		local h = UNDER + OVER
		local at = pivot * CFrame.new(z.x, z.top + OVER - h / 2, z.z)
		if z.disc then
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(h, z.w, z.d)
			p.CFrame = at * CFrame.Angles(0, 0, math.pi / 2) -- the cylinder's axis (X) points up
		else
			p.Size = Vector3.new(z.w, h, z.d)
			p.CFrame = at
		end
		Kit.tag(p, "Lava")
		p.Parent = folder
	end
	folder.Parent = model

	local H = require(script.Parent.WorldHeight)(Kit)
	local area = Kit.area("OpenWorld", "jackon-jn")
	local oldRivers = area:FindFirstChild("LavaRivers")
	if oldRivers then
		oldRivers:Destroy()
	end
	local rivers = Kit.folder(area, "LavaRivers")
	local pieces = 0
	for _, river in H.rivers do
		if river.kind ~= H.LAVA then
			continue
		end
		local poly = river.poly
		for i = 1, poly.n - 1 do
			local a = Vector3.new(poly.xs[i], 0, poly.zs[i])
			local b = Vector3.new(poly.xs[i + 1], 0, poly.zs[i + 1])
			local n = math.ceil((b - a).Magnitude / PIECE)
			for k = 0, n - 1 do
				local u0, u1 = k / n, (k + 1) / n
				local p0, p1 = a:Lerp(b, u0), a:Lerp(b, u1)
				local lvl = math.max(
					river.levels[i] + (river.levels[i + 1] - river.levels[i]) * u0,
					river.levels[i] + (river.levels[i + 1] - river.levels[i]) * u1
				)
				local h = UNDER + OVER
				local p = Instance.new("Part")
				p.Name = "LavaRiver"
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
				p.Transparency = 1
				p.Size = Vector3.new(river.w2 * 2.1, h, (p1 - p0).Magnitude + 4)
				p.CFrame = CFrame.lookAt((p0 + p1) / 2, (p0 + p1) / 2 + (b - a)) + Vector3.new(0, lvl + OVER - h / 2, 0)
				Kit.tag(p, "Lava")
				p.Parent = rivers
				pieces += 1
			end
		end
	end
	return `Cinderhold lava zones: {#ZONES}; lava river zones: {pieces}`
end
