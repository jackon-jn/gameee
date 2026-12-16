--!strict
-- Stone viaducts where a road crosses one of WorldLayout's misty ravines, and the ravines' floor mist. Each viaduct
-- is the landmark kit's arcade mesh (ServerStorage.LandmarkKit: the abyss aqueduct, or the Ashfall viaduct in
-- Draconic ground) stretched from the ravine floor to the road, under the kit's matching deck at the road's height.
-- Mist emitters every MIST_STEP studs along each ravine floor are tagged ValleyMist. Run after WorldTerrain; safe to
-- re-run (rebuilds OpenWorld.Viaducts and OpenWorld.ValleyMist; removes the old OpenWorld.NoctisGorge).
local CollectionService = game:GetService("CollectionService")

local MIST_STEP = 120
local EDGE = 24 -- the deck reaches this far past each rim onto the road
local SINK = 8 -- the arcade's feet go this far under the ravine floor

local function cross(
	ax: number,
	az: number,
	bx: number,
	bz: number,
	cx: number,
	cz: number,
	dx: number,
	dz: number
): number?
	local rx, rz, sx, sz = bx - ax, bz - az, dx - cx, dz - cz
	local den = rx * sz - rz * sx
	if math.abs(den) < 1e-9 then
		return nil
	end
	local t = ((cx - ax) * sz - (cz - az) * sx) / den
	local u = ((cx - ax) * rz - (cz - az) * rx) / den
	return if t > 0 and t < 1 and u > 0 and u < 1 then t else nil
end

return function(Kit: any): string
	local H = require(script.Parent.WorldHeight)(Kit)
	local W = Kit.shared("WorldLayout")
	local area = Kit.area("OpenWorld", "jackon-jn")
	local kit = (game:GetService("ServerStorage") :: any).LandmarkKit
	for _, name in { "NoctisGorge", "Viaducts", "ValleyMist" } do
		local old = area:FindFirstChild(name)
		if old then
			old:Destroy() -- only this builder's parts
		end
	end

	-- arcade body (long along X or Z) and deck (long along Z) per realm
	local function meshes(realm: string): (BasePart, boolean, BasePart)
		if realm == "draconic" then
			return kit.cinder.AshViaduct_Basalt, false, kit.cinder.DeckAshViaduct_Basalt
		elseif realm == "noctis" then
			return kit.abyss.AbyAqueductA_DarkStone, true, kit.noctis.DeckNocBridgeS_DarkStone
		end
		return kit.abyss.AbyAqueduct_Stone, true, kit.solarian.DeckSolViaduct_Marble
	end

	local viaducts = Kit.folder(area, "Viaducts")
	local built: { string } = {}
	for k, road in W.ROADS do
		for r, rv in H.ravines do
			local rp = W.RAVINES[r].points
			for i = 1, #road.points - 1 do
				local a, b = road.points[i], road.points[i + 1]
				for j = 1, #rp - 1 do
					local t = cross(a.X, a.Y, b.X, b.Y, rp[j].X, rp[j].Y, rp[j + 1].X, rp[j + 1].Y)
					if not t then
						continue
					end
					local p = a + (b - a) * t
					local dir = (b - a).Unit
					local span = 2 * (rv.w2 + EDGE)
					-- the deck runs from the road's graded height at one end to the other's, so neither end steps
					local qa, qb = p - dir * (span / 2), p + dir * (span / 2)
					local ea = Vector3.new(qa.X, H.roadY(k, qa.X, qa.Y) + 0.5, qa.Y)
					local eb = Vector3.new(qb.X, H.roadY(k, qb.X, qb.Y) + 0.5, qb.Y)
					local deckY = (ea.Y + eb.Y) / 2
					local floorY = math.huge
					for s = -span / 2, span / 2, 8 do
						local q = p + dir * s
						floorY = math.min(floorY, (H.sample(q.X, q.Y)))
					end
					local body, alongX, deck = meshes(H.realm(p.X, p.Y))
					local model = Kit.model(viaducts, `{rv.id}_Road{k}`)
					local frame = CFrame.lookAt(Vector3.new(p.X, 0, p.Y), Vector3.new(p.X + dir.X, 0, p.Y + dir.Y))
					local width = road.width + 8
					local d = deck:Clone()
					d.Name = "Deck"
					d.Anchored = true
					d.Size = Vector3.new(width, 4, (eb - ea).Magnitude)
					d.CFrame = CFrame.lookAt((ea + eb) / 2, eb) * CFrame.new(0, -2, 0)
					d.Parent = model
					-- the mesh's walking surface sits under its box top: lift it by the measured gap
					local only = RaycastParams.new()
					only.FilterType = Enum.RaycastFilterType.Include
					only.FilterDescendantsInstances = { d }
					local hit = workspace:Raycast(Vector3.new(p.X, deckY + 40, p.Y), Vector3.new(0, -80, 0), only)
					if hit then
						d.CFrame += Vector3.new(0, deckY - hit.Position.Y, 0)
					end
					local top, bottom = math.min(ea.Y, eb.Y) - 4, floorY - SINK
					local arc = body:Clone()
					arc.Name = "Arcade"
					arc.Anchored = true
					arc.Size = if alongX
						then Vector3.new(span - 8, top - bottom, width - 4)
						else Vector3.new(width - 4, top - bottom, span - 8)
					arc.CFrame = frame * (if alongX then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity)
						+ Vector3.new(0, (top + bottom) / 2, 0)
					arc.Parent = model
					model:SetAttribute("Road", k)
					model:SetAttribute("Ravine", rv.id)
					table.insert(
						built,
						`{rv.id}/road{k} deck {math.round(ea.Y)}..{math.round(eb.Y)} floor {math.round(floorY)}`
					)
					Kit.flush(1)
				end
			end
		end
	end

	-- floor mist: a still, invisible anchor every MIST_STEP studs along the full-depth stretch of each ravine
	local mistFolder = Kit.folder(area, "ValleyMist")
	local mists = 0
	for _, rv in H.ravines do
		local poly = rv.poly
		for s = 260, rv.length - 260, MIST_STEP do
			local seg = 1
			while seg < poly.n - 1 and s > rv.cum[seg + 1] do
				seg += 1
			end
			local u = (s - rv.cum[seg]) / (rv.cum[seg + 1] - rv.cum[seg])
			local x = poly.xs[seg] + (poly.xs[seg + 1] - poly.xs[seg]) * u
			local z = poly.zs[seg] + (poly.zs[seg + 1] - poly.zs[seg]) * u
			local floorY = rv.floor[math.floor(s / rv.ds) + 1]
			local m = Instance.new("Part")
			m.Name = `{rv.id}Mist`
			m.Anchored, m.CanCollide, m.CanQuery, m.CanTouch, m.CastShadow = true, false, false, false, false
			m.Transparency = 1
			m.Size = Vector3.new(rv.w2, 1, MIST_STEP * 0.8)
			m.CFrame = CFrame.lookAt(
				Vector3.new(x, floorY + 4, z),
				Vector3.new(poly.xs[seg + 1], floorY + 4, poly.zs[seg + 1])
			)
			local e = Instance.new("ParticleEmitter")
			e.Texture = "rbxasset://textures/particles/smoke_main.dds"
			e.Color = ColorSequence.new(Color3.fromRGB(214, 220, 232))
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 24), NumberSequenceKeypoint.new(1, 46) })
			e.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.3, 0.7),
				NumberSequenceKeypoint.new(0.7, 0.8),
				NumberSequenceKeypoint.new(1, 1),
			})
			e.Lifetime = NumberRange.new(12, 16)
			e.Rate = 1.5
			e.Speed = NumberRange.new(0.5, 1.5)
			e.SpreadAngle = Vector2.new(60, 60)
			e.Acceleration = Vector3.new(0, 0.8, 0)
			e.RotSpeed = NumberRange.new(-6, 6)
			e.LightInfluence = 1
			e.Parent = m
			CollectionService:AddTag(m, "ValleyMist")
			m.Parent = mistFolder
			mists += 1
		end
	end
	return `{#built} viaducts ({table.concat(built, ", ")}); {mists} ValleyMist emitters`
end
