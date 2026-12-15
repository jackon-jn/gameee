--!strict
-- The caves under the overworld, built from parts into Workspace.Map.UndergroundStarlight: the Starlight Abyss (a
-- dark cavern under the forest well with a star-speckled glowing ceiling, crystal pillars, a luminous lake, ruins
-- and the elevator arrival plaza) and the two enclosed pockets (Amethyst Hollow, Crimson Mire), each with a
-- PocketExit portal (attribute Dest = the surface ruins it returns to). Run after WorldTerrain.
local WALL_THICK = 12

return function(Kit: any): string
	local H = require(script.Parent.WorldHeight)(Kit)
	local W = Kit.shared("WorldLayout")
	local area = Kit.area("UndergroundStarlight", "jackon-jn")
	Kit.clear(area)
	local function tint(p: BasePart, color: Color3, transparency: number?)
		p.Color = color
		if transparency then
			p.Transparency = transparency
		end
	end

	-- Closed box: floor, four walls, ceiling. `ceilCollide` false for the Abyss (open to the stars, not to the world).
	local function shell(
		parent: Instance,
		c: Vector2,
		size: Vector2,
		floorY: number,
		ceilY: number,
		ceilCollide: boolean
	)
		local h = ceilY - floorY
		local mid = (floorY + ceilY) / 2
		Kit.part(parent, "Floor", Vector3.new(size.X, 8, size.Y), CFrame.new(c.X, floorY - 4, c.Y), "DarkStone")
		local ceil = Kit.part(
			parent,
			"Ceiling",
			Vector3.new(size.X, 6, size.Y),
			CFrame.new(c.X, ceilY + 3, c.Y),
			"Glow",
			ceilCollide
		)
		tint(ceil, Color3.fromRGB(14, 18, 52), 0.15)
		for _, side in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local along = side[1] ~= 0
			local wall = Kit.part(
				parent,
				"Wall",
				Vector3.new(if along then WALL_THICK else size.X, h + 8, if along then size.Y else WALL_THICK),
				CFrame.new(
					c.X + side[1] * (size.X / 2 + WALL_THICK / 2),
					mid,
					c.Y + side[2] * (size.Y / 2 + WALL_THICK / 2)
				),
				"DarkStone"
			)
			tint(wall, Color3.fromRGB(46, 44, 60))
		end
	end

	local function stars(parent: Instance, c: Vector2, size: Vector2, y: number, n: number, rng: Random)
		for i = 1, n do
			local s = rng:NextNumber(1.5, 4)
			local p = Kit.ball(
				parent,
				"Star",
				Vector3.new(
					c.X + rng:NextNumber(-0.49, 0.49) * size.X,
					y - 1,
					c.Y + rng:NextNumber(-0.49, 0.49) * size.Y
				),
				s,
				"Glow",
				false
			)
			tint(p, Color3.fromHSV(rng:NextNumber(0.5, 0.75), 0.25, 1))
			if i % 40 == 0 then
				Kit.flush()
			end
		end
	end

	-- Abyss ----------------------------------------------------------------
	local ab = W.UNDER.starlightAbyss
	local abyss = Kit.model(area, "StarlightAbyss")
	local rng = Random.new(77)
	shell(abyss, ab.c, ab.size, ab.floorY, ab.ceilY, false)
	stars(abyss, ab.c, ab.size, ab.ceilY, 420, rng)

	-- Elevator arrival plaza (round, around the shaft foot) with a glowing rune ring.
	local plaza = Kit.disc(abyss, "Plaza", ab.c, ab.floorY + 1.5, 150, 3, "Marble")
	tint(plaza, Color3.fromRGB(190, 200, 225))
	local ring = Kit.disc(abyss, "PlazaRing", ab.c, ab.floorY + 1.6, 120, 0.4, "Rune", false)
	tint(ring, Color3.fromRGB(120, 180, 255))
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		local base = Vector3.new(ab.c.X + math.cos(a) * 68, ab.floorY + 3, ab.c.Y + math.sin(a) * 68)
		Kit.column(abyss, "PlazaLamp", base, 14, 3, "Marble")
		local glow = Kit.ball(abyss, "PlazaLampGlow", base + Vector3.new(0, 16, 0), 5, "Glow", false)
		tint(glow, Color3.fromRGB(140, 190, 255))
		Kit.light(glow, Color3.fromRGB(140, 190, 255), 60, 2)
	end

	-- Crystal pillars floor to ceiling, outside the plaza, plus loose spires and a glowing lake.
	for _ = 1, 36 do
		local x = ab.c.X + rng:NextNumber(-700, 700)
		local z = ab.c.Y + rng:NextNumber(-700, 700)
		if
			(x - ab.c.X) ^ 2 + (z - ab.c.Y) ^ 2 > 130 ^ 2 and (x - ab.c.X - 300) ^ 2 + (z - ab.c.Y + 120) ^ 2 > 260 ^ 2
		then
			local d = rng:NextNumber(10, 26)
			local pillar =
				Kit.column(abyss, "CrystalPillar", Vector3.new(x, ab.floorY, z), ab.ceilY - ab.floorY, d, "Crystal")
			tint(pillar, Color3.fromHSV(rng:NextNumber(0.5, 0.82), 0.5, 1), 0.2)
			pillar.Material = Enum.Material.Neon
			Kit.light(pillar, pillar.Color, 80, 1.5)
		end
	end
	local lake = Kit.disc(abyss, "LuminousLake", ab.c + Vector2.new(300, -120), ab.floorY + 2.2, 520, 1, "Glow", false)
	tint(lake, Color3.fromRGB(70, 150, 255), 0.35)
	Kit.light(lake, Color3.fromRGB(90, 160, 255), 120, 2)

	-- Ruins west of the plaza: broken walls and columns.
	for i = 1, 10 do
		local a = i / 10 * math.pi * 2
		local x, z = ab.c.X - 330 + math.cos(a) * 70, ab.c.Y + 60 + math.sin(a) * 70
		local broken = rng:NextNumber(10, 34)
		if i % 2 == 0 then
			Kit.column(abyss, "RuinColumn", Vector3.new(x, ab.floorY, z), broken, 8, "DarkStone")
		else
			Kit.part(
				abyss,
				"RuinWall",
				Vector3.new(30, broken, 5),
				CFrame.new(x, ab.floorY + broken / 2, z) * CFrame.Angles(0, a, 0),
				"DarkStone"
			)
		end
	end
	Kit.part(abyss, "RuinAltar", Vector3.new(24, 6, 24), CFrame.new(ab.c.X - 330, ab.floorY + 3, ab.c.Y + 60), "Rune")

	-- Pockets ---------------------------------------------------------------
	local function pocket(id: string, under: any, ruinsId: string, accent: Color3, glass: string)
		local model = Kit.model(area, id)
		shell(model, under.c, under.size, under.floorY, under.ceilY, true)
		local prng = Random.new(#id * 131)
		for _ = 1, 40 do
			local x = under.c.X + prng:NextNumber(-220, 220)
			local z = under.c.Y + prng:NextNumber(-220, 220)
			if (x - under.c.X) ^ 2 + (z - under.c.Y - 170) ^ 2 > 40 ^ 2 then
				local hgt = prng:NextNumber(10, 38)
				local crystal = Kit.part(
					model,
					glass,
					Vector3.new(prng:NextNumber(4, 9), hgt, prng:NextNumber(4, 9)),
					CFrame.new(x, under.floorY + hgt / 2, z)
						* CFrame.Angles(
							prng:NextNumber(-0.25, 0.25),
							prng:NextNumber(0, 6.28),
							prng:NextNumber(-0.25, 0.25)
						),
					"Crystal"
				)
				crystal.Material = Enum.Material.Neon
				tint(crystal, accent, 0.15)
				if prng:NextNumber() < 0.25 then
					Kit.light(crystal, accent, 45, 1.5)
				end
			end
		end
		-- Entry mat in the south, exit portal in the north: a glowing archway with a trigger tag.
		local entry = Vector3.new(under.c.X, under.floorY + 4, under.c.Y + 170)
		local mat = Kit.disc(model, "EntryMat", Vector2.new(entry.X, entry.Z), under.floorY + 0.6, 28, 1, "Rune", false)
		tint(mat, accent)
		local portal = Kit.part(
			model,
			"ExitPortal",
			Vector3.new(16, 22, 3),
			CFrame.new(under.c.X, under.floorY + 11, under.c.Y - 210),
			"Glow",
			false
		)
		tint(portal, Color3.fromRGB(255, 240, 200), 0.3)
		Kit.light(portal, Color3.fromRGB(255, 240, 200), 60, 2)
		for sx = -1, 1, 2 do
			Kit.column(
				model,
				"ExitPost",
				Vector3.new(under.c.X + sx * 10, under.floorY, under.c.Y - 210),
				26,
				4,
				"Gold"
			)
		end
		local dest = H.ruinsLanding(W.POI[ruinsId])
		Kit.tag(portal, "PocketExit", { Dest = dest, Pocket = id })
		model:SetAttribute("Entry", entry)
		return entry
	end

	local amethystEntry =
		pocket("AmethystHollow", W.UNDER.amethystMine, "trapRuinsWest", Color3.fromRGB(170, 90, 255), "AmethystCrystal")
	local crimsonEntry =
		pocket("CrimsonMire", W.UNDER.crimsonMire, "trapRuinsEast", Color3.fromRGB(230, 40, 70), "BloodCrystal")
	area:SetAttribute("AmethystEntry", amethystEntry)
	area:SetAttribute("CrimsonEntry", crimsonEntry)
	return `{#area:GetDescendants()} instances (abyss, 2 pockets)`
end
