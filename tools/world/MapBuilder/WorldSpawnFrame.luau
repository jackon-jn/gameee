--!strict
-- The spawn's south-east frame, the first view toward the Golden World Tree: two broken arches at the edge of the
-- spawn terrace either side of the tree, and twin knight statues guarding the near end of the VistaHook viaduct. Arch piers and statue plinths
-- collide (players walk here); rubble, lintels and the statue figures are decor with no collision, touch or query.
-- Read off the built terrain, so run it after WorldTerrain.
local PAD = Vector3.new(30, 0, 52) -- the south-east spawn pad; bearings are degrees from +X toward +Z

local ARCHES = {
	{ bearing = 24, dist = 150, left = 34, right = 19 }, -- pier heights: one stands, the other broke
	{ bearing = 56, dist = 150, left = 22, right = 36 },
}
-- the viaduct's near end and its axis (WorldVista builds it); the statues stand either side, facing the spawn
local BRIDGE_END, BRIDGE_DIR = Vector3.new(597, 0, 587), Vector3.new(0.766, 0, 0.643)
local STATUE_SIDE = 34 -- studs from the bridge's centre line; the deck is 32 wide
local STATUE_SCALE = 2.2 -- about 105 studs tall, so the heads clear the village roofs from the spawn 800 studs away
local HALF_SPAN = 9 -- studs from an arch's centre to each pier's centre

return function(Kit: any): string
	local area = Kit.area("SpawnHub", "jackon-jn")
	local old = area:FindFirstChild("SpawnFrame")
	if old then
		old:Destroy()
	end
	local root = Kit.folder(area, "SpawnFrame")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local function ground(p: Vector3): number
		local hit = workspace:Raycast(Vector3.new(p.X, 800, p.Z), Vector3.new(0, -1600, 0), params)
		return if hit then hit.Position.Y else 0
	end
	-- a frame at (bearing, dist) from the pad, facing back at it
	local function site(bearing: number, dist: number): CFrame
		local b = math.rad(bearing)
		local c = PAD + Vector3.new(math.cos(b), 0, math.sin(b)) * dist
		return CFrame.lookAt(c, Vector3.new(PAD.X, 0, PAD.Z))
	end

	local out = {}
	for i, a in ARCHES do
		local model = Kit.model(root, `Arch{i}`)
		local cf = site(a.bearing, a.dist)
		local tops = {}
		for side, h in { a.left, a.right } do
			local base = cf * Vector3.new(if side == 1 then -HALF_SPAN else HALF_SPAN, 0, 0)
			local y = ground(base) - 1
			tops[side] = y + h
			local rot = cf.Rotation
			Kit.part(model, "Pier", Vector3.new(5, h, 5), CFrame.new(base.X, y + h / 2, base.Z) * rot, "Marble")
			Kit.part(model, "Cap", Vector3.new(6, 1.4, 6), CFrame.new(base.X, y + h + 0.7, base.Z) * rot, "Moss", false)
		end
		-- the lintel rests on the taller pier and reaches past the middle, tipped down where it broke
		local tall = if a.left >= a.right then 1 else 2
		local dir = if tall == 1 then 1 else -1
		local from = cf * Vector3.new(-dir * HALF_SPAN, 0, 0)
		local lintel = CFrame.new(from.X, tops[tall] + 2.2, from.Z)
			* cf.Rotation
			* CFrame.new(dir * 6.5, 0, 0)
			* CFrame.Angles(0, 0, -dir * 0.12)
		Kit.part(model, "Lintel", Vector3.new(15, 3, 5.5), lintel, "Marble", false)
		-- rubble from the fallen half at the foot of the short pier
		local short = cf * Vector3.new(dir * HALF_SPAN, 0, 0)
		for k = 1, 3 do
			local off = Vector3.new(dir * (2 + k * 2.5), 0, (k - 2) * 3)
			local p = cf.Rotation * off + short
			local s = 3.6 - k * 0.6
			Kit.part(
				model,
				"Rubble",
				Vector3.new(s * 1.4, s, s),
				CFrame.new(p.X, ground(p) + s * 0.3, p.Z) * CFrame.Angles(0.3 * k, 1.1 * k, 0.2 * k),
				"DarkAshlar",
				false
			)
		end
		table.insert(out, `{model.Name} ({math.round(cf.X)},{math.round(cf.Z)})`)
	end

	local across = Vector3.new(-BRIDGE_DIR.Z, 0, BRIDGE_DIR.X)
	for i, side in { -1, 1 } do
		local model = Kit.model(root, `KnightStatue{i}`)
		local c = BRIDGE_END + BRIDGE_DIR * 10 + across * side * STATUE_SIDE
		local cf = CFrame.lookAt(c, Vector3.new(PAD.X, 0, PAD.Z))
		local y = ground(c) - 1
		local k = STATUE_SCALE
		local function at(x: number, up: number, z: number): CFrame
			return CFrame.new(cf.X, y, cf.Z) * cf.Rotation * CFrame.new(x * k, up * k, z * k)
		end
		local function v(x: number, yy: number, z: number): Vector3
			return Vector3.new(x, yy, z) * k
		end
		Kit.part(model, "Plinth", v(14, 7, 14), at(0, 3.5, 0), "DarkAshlar")
		Kit.part(model, "PlinthTrim", v(15, 1.2, 15), at(0, 7.6, 0), "HGold", false)
		for arm = -1, 1, 2 do
			Kit.part(model, "Leg", v(3.6, 16, 4.2), at(arm * 2.4, 16.2, 0), "Marble", false)
			Kit.ball(model, "Pauldron", (at(arm * 5.6, 37.5, 0)).Position, 5.5 * k, "Marble", false)
			local shoulder, hand = at(arm * 4.6, 36, -1).Position, at(arm * 1.2, 33.5, -6).Position
			local armSize = v(2.8, 3, (hand - shoulder).Magnitude / k + 1.5)
			Kit.part(model, "Arm", armSize, CFrame.lookAt((shoulder + hand) / 2, hand), "Marble", false)
		end
		Kit.part(model, "Torso", v(10, 14, 6), at(0, 31, 0), "Marble", false)
		Kit.part(model, "Tabard", v(6.5, 13, 0.6), at(0, 27, -3.2), "HGold", false)
		Kit.column(model, "Helm", (at(0, 38, 0)).Position, 7 * k, 5.6 * k, "Iron", false)
		Kit.part(model, "Crest", v(0.8, 3, 5), at(0, 46, 0), "HGold", false)
		-- the greatsword stands point down before the knight, both hands on the pommel
		Kit.part(model, "Blade", v(1.4, 22, 3.2), at(0, 19, -6), "Iron", false)
		Kit.part(model, "Guard", v(9, 1.3, 1.8), at(0, 30.5, -6), "HGold", false)
		Kit.part(model, "Grip", v(1.4, 5, 1.4), at(0, 33.6, -6), "Wood", false)
		table.insert(out, `{model.Name} ({math.round(cf.X)},{math.round(y)},{math.round(cf.Z)})`)
	end
	return "WorldSpawnFrame: " .. table.concat(out, ", ")
end
