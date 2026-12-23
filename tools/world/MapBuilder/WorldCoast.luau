--!strict
-- Coast dressing past the seals (WorldHeight coast()): stone lighthouses on the cliff tops and broken wooden piers on
-- the beaches, on every side (#53). Read off the built terrain, so run it after WorldTerrain. Anchored; a swimmer can
-- reach every coast, so the plinth, the tower, the planks and the posts are solid, the rest decor. Below each
-- lighthouse on a cliff a sea-wind column (an Updraft volume, Playground client) lifts a swimmer from the cliff foot to
-- the top, marked by a ring on the water and mist rising up it; on a beach shore the lighthouse stands at the top of the
-- sand, where a swimmer walks ashore anyway.
local LIGHT = Color3.fromRGB(255, 205, 130)
local WIND_WIDTH = 28
local WIND_POWER = 80 -- studs/s up: a 300-stud cliff in about 4 s

type Site = { kind: string, side: number, along: number } -- side 1 = south (+Z), 2 = east (+X), 3 = north, 4 = west

local SITES: { Site } = {
	{ kind = "Lighthouse", side = 1, along = -1800 },
	{ kind = "Lighthouse", side = 1, along = 700 },
	{ kind = "Lighthouse", side = 2, along = 2900 },
	{ kind = "Pier", side = 1, along = 2600 },
	{ kind = "Pier", side = 1, along = -900 },
	{ kind = "Pier", side = 2, along = 900 },
	{ kind = "Lighthouse", side = 3, along = -1400 },
	{ kind = "Lighthouse", side = 3, along = 2100 },
	{ kind = "Lighthouse", side = 4, along = -2900 },
	{ kind = "Pier", side = 4, along = 400 },
	{ kind = "Pier", side = 4, along = 2700 },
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
		local outDir = ({ Vector3.zAxis, Vector3.xAxis, -Vector3.zAxis, -Vector3.xAxis })[site.side]
		local function pos(s: number): Vector3
			local alongDir = if site.side % 2 == 1 then Vector3.xAxis else Vector3.zAxis
			return outDir * s + alongDir * site.along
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
			local onCliff = s < W.HALF - 200
			if not onCliff then -- a beach: the top of the sand, 40 studs in from the waterline
				s = W.PLAY_HALF - 200
				while s < W.HALF - 200 and ground(s) > W.SEA_Y + 2 do
					s += 4
				end
				s -= 26
			end
			local c = pos(s - 14)
			local y = math.min(ground(s - 22), ground(s - 14), ground(s - 6)) -- the plinth reaches the lowest corner
			Kit.part(model, "Plinth", Vector3.new(26, 8, 26), CFrame.new(c.X, y + 2, c.Z), "DarkAshlar", true)
			-- a beach tower stands taller, so its lantern still shows over the slope from far inland (Gate 1: at the
			-- cliff height it was hidden from 800 studs in)
			local lift = if onCliff then 0 else 86
			Kit.column(model, "Tower", Vector3.new(c.X, y + 6, c.Z), 62 + lift, 15, "Marble", true)
			Kit.column(model, "Band", Vector3.new(c.X, y + 30, c.Z), 2, 16, "HGold", false)
			if lift > 0 then
				Kit.column(model, "Band", Vector3.new(c.X, y + 30 + lift, c.Z), 2, 16, "HGold", false)
			end
			Kit.column(model, "Gallery", Vector3.new(c.X, y + 68 + lift, c.Z), 2.5, 21, "DarkAshlar", false)
			Kit.column(model, "Lantern", Vector3.new(c.X, y + 70.5 + lift, c.Z), 9, 10, "Crystal", false)
			local flame = Kit.ball(model, "Flame", Vector3.new(c.X, y + 75 + lift, c.Z), 6, "Firelight", false)
			Kit.light(flame, LIGHT, 60, 2)
			Kit.ball(model, "Dome", Vector3.new(c.X, y + 79.5 + lift, c.Z), 11, "HGold", false)
			if not onCliff then
				table.insert(out, `{model.Name} on the beach ({math.round(c.X)},{math.round(y)},{math.round(c.Z)})`)
				continue
			end
			-- the sea wind: from just off the cliff edge out past its foot, from under the water to above the top
			local foot = s
			while foot < W.HALF - 60 and ground(foot) > W.SEA_Y do
				foot += 4
			end
			local near, far = s + 2, foot + 30
			local low, high = W.SEA_Y - 10, y + 24
			local mid = pos((near + far) / 2)
			local size = if site.side % 2 == 1
				then Vector3.new(WIND_WIDTH, high - low, far - near)
				else Vector3.new(far - near, high - low, WIND_WIDTH)
			local wind = Kit.part(model, "SeaWind", size, CFrame.new(mid.X, (low + high) / 2, mid.Z), "Glass", false)
			wind.Transparency = 1
			wind.CanQuery = false -- invisible to the surf board's wall probe and to builders' raycasts
			wind.CanTouch = false
			Kit.tag(wind, "Updraft", { Power = WIND_POWER })
			local ringAt = pos(foot + 14) -- the mark a swimmer looks for, on the water at the column's foot
			local ring =
				Kit.column(model, "WindRing", Vector3.new(ringAt.X, W.SEA_Y, ringAt.Z), 0.4, 22, "Glass", false)
			ring.Color = Color3.fromRGB(180, 240, 255)
			Kit.tag(ring, "Pulse", { PulseLow = 0.3, PulseHigh = 0.8, PulsePeriod = 2 })
			-- mist rising up the column at about the wind's speed: a swimmer sees where it is from well out on the water,
			-- as far as the column is streamed in (the ring alone read only close by, seen in Studio)
			local mist = Instance.new("ParticleEmitter")
			mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
			mist.Color = ColorSequence.new(Color3.fromRGB(205, 240, 250))
			mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 7), NumberSequenceKeypoint.new(1, 16) })
			mist.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.15, 0.55),
				NumberSequenceKeypoint.new(0.75, 0.7),
				NumberSequenceKeypoint.new(1, 1),
			})
			mist.Lifetime = NumberRange.new((high - W.SEA_Y) / WIND_POWER * 0.8, (high - W.SEA_Y) / WIND_POWER)
			mist.Rate = 8
			mist.Speed = NumberRange.new(WIND_POWER * 0.9, WIND_POWER)
			-- a column part stands on its side (its X axis is up), so the face that points up is Right or Left
			mist.EmissionDirection = if ring.CFrame.RightVector.Y > 0 then Enum.NormalId.Right else Enum.NormalId.Left
			mist.SpreadAngle = Vector2.new(6, 6)
			mist.RotSpeed = NumberRange.new(-20, 20)
			mist.LightEmission = 0.3
			mist.LightInfluence = 0.6
			mist.Parent = ring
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
					Kit.part(model, "Plank", Vector3.new(10, 0.8, 3.6), cf, "Wood", true)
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
							true
						)
					end
				end
			end
			table.insert(out, `{model.Name} ({planks} planks)`)
		end
	end
	return `WorldCoast: {table.concat(out, "; ")}`
end
