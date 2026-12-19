--!strict
-- Coast dressing past the seals (WorldHeight coast()): stone lighthouses on the south and east cliff tops and broken
-- wooden piers on the beaches below. Read off the built terrain, so run it after WorldTerrain. All decor: anchored,
-- no collision, touch or query (players reach the coast only once its regions open).
local LIGHT = Color3.fromRGB(255, 205, 130)

type Site = { kind: string, side: number, along: number } -- side 1 = south (+Z), 2 = east (+X)

local SITES: { Site } = {
	{ kind = "Lighthouse", side = 1, along = -1800 },
	{ kind = "Lighthouse", side = 1, along = 700 },
	{ kind = "Lighthouse", side = 2, along = 2900 },
	{ kind = "Pier", side = 1, along = 2600 },
	{ kind = "Pier", side = 1, along = -900 },
	{ kind = "Pier", side = 2, along = 900 },
}

return function(Kit: any): string
	local W = Kit.shared("WorldLayout")
	local area = Kit.area("OpenWorld", "jackon-jn")
	local old = area:FindFirstChild("Coast")
	if old then
		old:Destroy()
	end
	local root = Kit.folder(area, "Coast")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true

	local out = {}
	for i, site in SITES do
		-- out = the way to the sea, pos(s) = the point s studs from the centre on this side
		local outDir = if site.side == 1 then Vector3.zAxis else Vector3.xAxis
		local function pos(s: number): Vector3
			return if site.side == 1 then Vector3.new(site.along, 0, s) else Vector3.new(s, 0, site.along)
		end
		local function ground(s: number): number
			local hit = workspace:Raycast(pos(s) + Vector3.new(0, 1500, 0), Vector3.new(0, -2000, 0), params)
			return if hit then hit.Position.Y else W.SEA_Y - 40
		end
		local model = Kit.model(root, `{site.kind}{i}`)
		if site.kind == "Lighthouse" then
			-- the cliff edge: the first point where the ground 16 studs further out is 25 lower
			local s = W.PLAY_HALF
			while s < W.HALF - 200 and ground(s + 16) > ground(s) - 25 do
				s += 4
			end
			local c = pos(s - 14)
			local y = math.min(ground(s - 22), ground(s - 14), ground(s - 6)) -- the plinth reaches the lowest corner
			Kit.part(model, "Plinth", Vector3.new(26, 8, 26), CFrame.new(c.X, y + 2, c.Z), "DarkAshlar", false)
			Kit.column(model, "Tower", Vector3.new(c.X, y + 6, c.Z), 62, 15, "Marble", false)
			Kit.column(model, "Band", Vector3.new(c.X, y + 30, c.Z), 2, 16, "HGold", false)
			Kit.column(model, "Gallery", Vector3.new(c.X, y + 68, c.Z), 2.5, 21, "DarkAshlar", false)
			Kit.column(model, "Lantern", Vector3.new(c.X, y + 70.5, c.Z), 9, 10, "Crystal", false)
			local flame = Kit.ball(model, "Flame", Vector3.new(c.X, y + 75, c.Z), 6, "Firelight", false)
			Kit.light(flame, LIGHT, 60, 2)
			Kit.ball(model, "Dome", Vector3.new(c.X, y + 79.5, c.Z), 11, "HGold", false)
			table.insert(out, `{model.Name} ({math.round(c.X)},{math.round(y)},{math.round(c.Z)})`)
		else
			-- the waterline: the first point past the cliffs where the beach dips under the sea
			local s = W.PLAY_HALF
			while s < W.HALF - 200 and ground(s) > W.SEA_Y + 2 do
				s += 4
			end
			local deckY = W.SEA_Y + 4
			local side = outDir:Cross(Vector3.yAxis)
			local planks = 0
			for k = 0, 17 do
				local at = pos(s - 12 + k * 4)
				if k ~= 9 and k ~= 10 and k ~= 14 then -- broken: planks gone, and the far end sags
					local sag = if k > 14 then math.rad(-6) * (k - 14) else 0
					local cf = CFrame.lookAt(
						Vector3.new(at.X, deckY - math.max(0, k - 14) * 0.7, at.Z),
						Vector3.new(at.X, deckY, at.Z) + outDir
					) * CFrame.Angles(sag, 0, 0)
					Kit.part(model, "Plank", Vector3.new(10, 0.8, 3.6), cf, "Wood", false)
					planks += 1
				end
				if k % 2 == 0 then
					for _, l in { -4.5, 4.5 } do
						local p = at + side * l
						local floor = math.min(ground(s - 12 + k * 4), W.SEA_Y)
						Kit.column(
							model,
							"Post",
							Vector3.new(p.X, floor - 2, p.Z),
							deckY - floor + 3,
							1.4,
							"Wood",
							false
						)
					end
				end
			end
			table.insert(out, `{model.Name} ({planks} planks)`)
		end
	end
	return `WorldCoast: {table.concat(out, "; ")}`
end
