--!strict
-- Regrades short road stretches the terrain pass left too steep (river levees, fords): each GRADE is a polyline with a
-- height per point; the road follows the straight-line profile between them as a Ground-topped embankment with grass
-- shoulders, cut back to the profile where the ground stood higher. Between two ford points the road is a sand bar
-- just under the river's surface: terrain voxels are 4 studs, so a bed laid lower and refilled with water reads up to
-- 2 deeper than asked, deep enough for the walk check to call it swimming. Every grade here keeps the road under 12°.
-- Run: require(...MapBuilder:Clone())("WorldRoadGrade"). Safe to re-run (it fills and cuts to the same profile).
type Grade = { name: string, pts: { Vector2 }, ys: { number }, ford: { boolean }, width: number }
local V2 = Vector2.new
local GRADES: { Grade } = {
	-- road 9 (Pilgrim Road west) over the Noctis river's sandy levees: 22° banks down to a basin on the east
	{
		name = "Road9Ford",
		pts = { V2(-2870, 541), V2(-2795, 537), V2(-2785, 537), V2(-2745, 535), V2(-2735, 535), V2(-2655, 531) },
		ys = { -7.6, -0.6, -0.6, -0.6, -0.6, -6.2 }, -- reads about 2 higher: just under the river at 1.6
		ford = { false, true, true, true, true, false },
		width = 28,
	},
}
local SHOULDER, DROP = 5, 2.4 -- 4-stud shoulder layers, each 2.4 lower (about 31°)

return function(Kit: any): string
	local terrain = workspace.Terrain
	local M = Enum.Material
	local out = {}
	for _, g in GRADES do
		local steps = 0
		for i = 1, #g.pts - 1 do
			local a, b = g.pts[i], g.pts[i + 1]
			local ya, yb = g.ys[i], g.ys[i + 1]
			local wet = g.ford[i] and g.ford[i + 1]
			local len = (b - a).Magnitude
			local dir = (b - a).Unit
			for s = 0, len, 2 do
				local p = a + dir * s
				local y = ya + (yb - ya) * s / len
				local cf = CFrame.lookAt(Vector3.new(p.X, 0, p.Y), Vector3.new(p.X + dir.X, 0, p.Y + dir.Y))
				local function at(top: number, h: number): CFrame
					return cf + Vector3.new(0, top - h / 2, 0)
				end
				-- cut: open air over the road so the profile is the surface
				terrain:FillBlock(at(y + 16, 16), Vector3.new(g.width, 16, 4), M.Air)
				-- shoulders first (widest, lowest), then the road core on top
				for k = SHOULDER, 1, -1 do
					terrain:FillBlock(
						at(y - k * DROP, 24),
						Vector3.new(g.width + 8 * k, 24, 4),
						if wet then M.Sand else M.Grass
					)
				end
				terrain:FillBlock(at(y, 24), Vector3.new(g.width, 24, 4), if wet then M.Sand else M.Ground)
				steps += 1
				Kit.flush(30)
			end
		end
		table.insert(out, `{g.name}: {steps} slices`)
	end
	return table.concat(out, "; ")
end
