--!strict
-- The lore barriers: FrontierSeal walls on the +-PLAY_HALF square (north solarian, east cyber, south sea, west
-- noctis from WorldLayout.FRONTIER), tiled in segments under the 2048 part limit. Attributes Region and ShowSign
-- match src/server/Systems/Frontier; only the middle segment of each side shows the COMING SOON sign. Invisible
-- EdgeWall segments stand on the world edge (+-HALF), so a swimmer off an open coast cannot leave the terrain.
local SEGMENTS = 11
local HEIGHT = 900
local WALL_HEIGHT = 2048 -- the part limit: from y -100 to 1948, above a glide off the sky islands (y about 990)
local THICK = 12

return function(Kit: any): string
	local W = Kit.shared("WorldLayout")
	local area = Kit.area("OpenWorld", "jackon-jn")
	local old = area:FindFirstChild("Barriers")
	if old then
		old:Destroy()
	end
	local folder = Kit.folder(area, "Barriers")
	local half = W.PLAY_HALF
	local seg = half * 2 / SEGMENTS
	local sides = {
		{ region = W.FRONTIER.north, dir = Vector3.new(0, 0, -1) },
		{ region = W.FRONTIER.east, dir = Vector3.new(1, 0, 0) },
		{ region = W.FRONTIER.south, dir = Vector3.new(0, 0, 1) },
		{ region = W.FRONTIER.west, dir = Vector3.new(-1, 0, 0) },
	}
	for _, side in sides do
		local alongX = side.dir.X == 0
		for i = 1, SEGMENTS do
			local offset = -half + (i - 0.5) * seg
			local centre = side.dir * (half + THICK / 2)
				+ (if alongX then Vector3.new(offset, 0, 0) else Vector3.new(0, 0, offset))
			centre += Vector3.new(0, HEIGHT / 2 - 100, 0)
			local size = if alongX then Vector3.new(seg, HEIGHT, THICK) else Vector3.new(THICK, HEIGHT, seg)
			local part = Kit.part(folder, `Seal_{side.region}_{i}`, size, CFrame.new(centre), "Glow", false)
			part.Material = Enum.Material.ForceField
			part.Color = Color3.fromRGB(255, 214, 120)
			part.Transparency = 0.6
			part.CanCollide = true -- the server system toggles this from the opening schedule
			part.CastShadow = false
			Kit.tag(part, "FrontierSeal", { Region = side.region, ShowSign = i == (SEGMENTS + 1) // 2 })
		end
	end
	local edge = W.HALF - THICK / 2
	for _, side in sides do
		local alongX = side.dir.X == 0
		for i = 1, 4 do -- 4 x 2048 = the 8192 side, at the part size limit
			local offset = -W.HALF + (i - 0.5) * 2048
			local centre = side.dir * edge
				+ (if alongX then Vector3.new(offset, 0, 0) else Vector3.new(0, 0, offset))
				+ Vector3.new(0, WALL_HEIGHT / 2 - 100, 0)
			local size = if alongX then Vector3.new(2048, WALL_HEIGHT, THICK) else Vector3.new(THICK, WALL_HEIGHT, 2048)
			local wall = Kit.part(folder, `EdgeWall_{side.region}_{i}`, size, CFrame.new(centre), "Glow", true)
			wall.Transparency = 1
			wall.CastShadow = false
			wall.CanTouch = false
		end
	end
	return `{#folder:GetChildren()} seal and edge segments at +-{half} and +-{W.HALF}`
end
