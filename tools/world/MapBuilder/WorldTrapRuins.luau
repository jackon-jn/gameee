--!strict
-- The two trap ruins on the surface (POI.trapRuinsWest and trapRuinsEast): broken columns, obelisks and trap
-- chests. A chest is a Model tagged TrapChest whose Dest attribute is the pocket it drops the player into
-- (west -> Amethyst Hollow, east -> Crimson Mire); the TrapTeleporter system adds the prompt. Run after
-- WorldTerrain and WorldUnderground (the pocket entries are read from the UndergroundStarlight area).
return function(Kit: any): string
	local H = require(script.Parent.WorldHeight)(Kit)
	local W = Kit.shared("WorldLayout")
	local area = Kit.area("OpenWorld", "jackon-jn")
	local pois = Kit.folder(area, "POIs")
	local under = workspace.Map:WaitForChild("UndergroundStarlight")
	local sites = {
		{
			name = "TrapRuinsWest",
			at = W.POI.trapRuinsWest,
			dest = under:GetAttribute("AmethystEntry"),
			glow = Color3.fromRGB(170, 90, 255),
		},
		{
			name = "TrapRuinsEast",
			at = W.POI.trapRuinsEast,
			dest = under:GetAttribute("CrimsonEntry"),
			glow = Color3.fromRGB(230, 40, 70),
		},
	}
	local out = {}
	for _, site in sites do
		assert(typeof(site.dest) == "Vector3", `{site.name}: run WorldUnderground first`)
		local old = pois:FindFirstChild(site.name)
		if old then
			old:Destroy()
		end
		local model = Kit.model(pois, site.name)
		local cx, cz = site.at.X, site.at.Y
		local gy = (H.sample(cx, cz))
		local rng = Random.new(#site.name * 17)
		local floor = Kit.disc(model, "Floor", site.at, gy + 0.4, 60, 1.2, "DarkStone")
		floor.Color = Color3.fromRGB(120, 116, 110)
		for i = 1, 10 do
			local a = i / 10 * math.pi * 2
			local r = 34 + rng:NextNumber(-3, 3)
			local x, z = cx + math.cos(a) * r, cz + math.sin(a) * r
			local h = rng:NextNumber(8, 24)
			if i % 3 == 0 then
				Kit.part(
					model,
					"BrokenWall",
					Vector3.new(14, h * 0.5, 3),
					CFrame.new(x, gy + h * 0.25, z) * CFrame.Angles(0, a + math.pi / 2, 0),
					"DarkStone"
				)
			else
				Kit.column(model, "BrokenColumn", Vector3.new(x, gy, z), h, 4.5, "DarkStone")
			end
		end
		for i = 1, 2 do
			local x = cx + (if i == 1 then -16 else 16)
			local ob = Kit.part(model, "Obelisk", Vector3.new(5, 30, 5), CFrame.new(x, gy + 15, cz - 14), "Rune")
			local cap = Kit.ball(model, "ObeliskGlow", Vector3.new(x, gy + 32, cz - 14), 4, "Glow", false)
			cap.Color = site.glow
			Kit.light(cap, site.glow, 50, 2)
			ob.Name = "Obelisk"
		end
		for i = 1, 2 do
			local x = cx + (if i == 1 then -6 else 6)
			local chest = Kit.model(model, "TrapChest")
			local body = Kit.part(chest, "Body", Vector3.new(5, 3, 3.4), CFrame.new(x, gy + 2.4, cz + 4), "Wood")
			Kit.part(chest, "Lid", Vector3.new(5.2, 1.2, 3.6), CFrame.new(x, gy + 4.5, cz + 4), "Gold")
			chest.PrimaryPart = body
			Kit.tag(
				chest,
				"TrapChest",
				{ Dest = site.dest, Pocket = if site.name == "TrapRuinsWest" then "AmethystHollow" else "CrimsonMire" }
			)
		end
		table.insert(out, `{site.name} ground {math.round(gy * 10) / 10}`)
	end
	return table.concat(out, "; ")
end
