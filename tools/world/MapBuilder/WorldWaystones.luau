--!strict
-- A waystone at every WorldLayout.WAYSTONES site except the hub's own: marble base, the hero rune obelisk, a crystal in
-- gold claws on its cap, and a campfire at the Dawn Meadow camp. A hidden part in the obelisk is the tagged part (tag
-- Waystone; attributes WaystoneId, Label, Landing, Layer) the Waystones system reads. With an id
-- (MapBuilder("WorldWaystones", "SouthShore")) only that stone is (re)built, so stones later passes dressed or copied
-- (vista_hook's Meadowgate) are kept. A wild site's stone (a world-event beacon) stands on the terrain as graded round
-- its arena, and lands arrivals on its far side from the arena, so they never land in the event boss's reach. "Tops"
-- builds no stone: it only sets the crystal on each one that stands (whatever a later pass made of it); safe to repeat.
local HK = require(script.Parent.HubHeroKit)
local P = require(script.Parent.HubParts)

local TOP = { "Orb", "Cradle", "Crystal", "Core" } -- what may stand on the cap; "Orb" was a white Neon ball
local BURIED = { "HMarble", "DarkStone", "HRune" } -- pieces of the rune circle that lie wholly inside the base and step
local CRYSTAL = Color3.fromRGB(104, 120, 124) -- smoky, matte
local HEART = Color3.fromRGB(220, 178, 118)

-- One named piece of a kit asset, standing at `cf`.
local function piece(top: Instance, asset: string, keep: string, name: string, cf: CFrame, scale: Vector3): BasePart
	local whole = HK.place(asset, top, cf, scale)
	local part = whole:FindFirstChild(keep) :: BasePart
	part.Name = name
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.Parent = top
	whole:Destroy()
	return part
end

-- Four gold claws grow out of the obelisk's gold cap round a smoky crystal, with a slim heart of light inside it that
-- carries the stone's one light.
local function setTop(Kit: any, stone: BasePart)
	local model = stone.Parent :: Instance
	local circle = model:FindFirstChild("RuneCircle") :: Instance
	local cap = (model:FindFirstChild("RuneObelisk") :: Instance):FindFirstChild("HGold") :: BasePart
	local function above(studs: number): CFrame
		return stone.CFrame * CFrame.new(0, studs, 0)
	end

	local top = Instance.new("Folder") -- built apart: with a piece missing from the kit, the stone stays as it was
	local cradle = piece(top, "HubBrazier", "HGold", "Cradle", above(4.68), Vector3.new(0.5, 0.9, 0.5))
	cradle.Material, cradle.MaterialVariant, cradle.Color = cap.Material, cap.MaterialVariant, cap.Color -- one gold
	local crystal = piece(top, "HubShrineCrystalCyan", "Crystal", "Crystal", above(10.61), Vector3.one * 0.33)
	crystal.Material, crystal.MaterialVariant, crystal.Color = Enum.Material.SmoothPlastic, "", CRYSTAL
	crystal.Transparency = 0.25
	local core = piece(top, "HubShrineCrystalCyan", "Crystal", "Core", above(11.24), Vector3.new(0.125, 0.24, 0.125))
	core.Material, core.MaterialVariant, core.Color = Enum.Material.Neon, "", HEART
	Kit.light(core, HEART, 24, 1)

	for _, old in model:GetChildren() do
		if table.find(TOP, old.Name) then
			old:Destroy()
		end
	end
	for _, name in BURIED do
		local hidden = circle:FindFirstChild(name)
		if hidden then
			hidden:Destroy()
		end
	end
	for _, part in top:GetChildren() do
		part.Parent = model
	end
	top:Destroy()
end

return function(Kit: any, only: string?): string
	if only == "Tops" then
		local stones = Kit.folder(Kit.area("OpenWorld", "jackon-jn"), "Waystones")
		local n = 0
		for _, model in stones:GetChildren() do
			setTop(Kit, model:FindFirstChild("Obelisk") :: BasePart)
			n += 1
		end
		return `{n} waystone tops; {Kit.tally(stones)}`
	end
	local H = require(script.Parent.WorldHeight)(Kit)
	local W = Kit.shared("WorldLayout")
	local Sea = Kit.shared("SeaLayout") -- stones on the Southern Sea islands stand on its ground, not WorldHeight's
	local area = Kit.area("OpenWorld", "jackon-jn")
	local wild: { [string]: Vector2 } = {}
	for _, s in W.WILD_SITES do
		wild[s.id] = s.at
	end
	local terrainOnly = RaycastParams.new()
	terrainOnly.FilterType = Enum.RaycastFilterType.Include
	terrainOnly.FilterDescendantsInstances = { workspace.Terrain }
	terrainOnly.IgnoreWater = true
	local old = if only then nil else area:FindFirstChild("Waystones")
	if old then
		old:Destroy()
	end
	local folder = Kit.folder(area, "Waystones")
	local n = 0
	for _, site in W.WAYSTONES do
		local stale = if only == site.id then folder:FindFirstChild(site.id) else nil
		if stale then
			stale:Destroy()
		end
		if site.id ~= "Hub" and (only == nil or only == site.id) then
			n += 1
			local x, z = site.at.X, site.at.Y
			local y = if site.layer == "Underground"
				then W.UNDER.starlightAbyss.floorY + 1.5
				elseif Sea.inSea(x, z) then (Sea.groundAt(x, z))
				else (H.sample(x, z))
			local centre = wild[site.id]
			local hit = centre and workspace:Raycast(Vector3.new(x, 3000, z), Vector3.new(0, -4000, 0), terrainOnly)
			local deep = 0 -- how far the ground under the base's rim falls below its centre, on a slope
			if hit then
				y = hit.Position.Y
				for a = 0, 7 do
					local t = a * math.pi / 4
					local rim = Vector3.new(x + math.cos(t) * 5.5, 3000, z + math.sin(t) * 5.5)
					local under = workspace:Raycast(rim, Vector3.new(0, -4000, 0), terrainOnly)
					if under then
						deep = math.max(deep, y - under.Position.Y)
					end
				end
			end
			local away = if centre then (site.at - centre).Unit * 14 else Vector2.new(0, 14)
			local model = Kit.model(folder, site.id)
			model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
			Kit.disc(model, "Base", site.at, y + 0.8, 11, 4 + deep, "Marble").Color = Color3.fromRGB(210, 206, 198)
			Kit.disc(model, "Step", site.at, y + 1.6, 7.5, 2, "WhiteStone")
			-- gold rune circle laid on the base: its stone face 0.03 above the marble, the gold rim proud of it
			HK.place("HubQueueCircleGold", model, CFrame.new(x, y + 0.43, z), Vector3.one * 0.72, "RuneCircle")
			HK.place("HubRuneObelisk", model, CFrame.new(x, y + 1.6, z), nil, "RuneObelisk") -- 18.4 tall, on the step
			local stone =
				Kit.part(model, "Obelisk", Vector3.new(3.2, 11, 3.2), CFrame.new(x, y + 7.2, z), "Rune", false)
			stone.Transparency = 1
			setTop(Kit, stone)
			model.PrimaryPart = stone
			Kit.tag(stone, "Waystone", {
				WaystoneId = site.id,
				Label = site.label,
				Layer = site.layer,
				Landing = Vector3.new(x + away.X, y + 3.5, z + away.Y),
			})
			if site.id == "DawnCamp" then
				local fx, fz = x + 16, z + 8
				local camp =
					HK.place("BiomeCampfire", model, CFrame.new(fx, H.sample(fx, fz) - 0.2, fz), nil, "Campfire")
				local embers = camp:FindFirstChild("Glow") :: BasePart
				P.fire(embers, 5)
				Kit.light(embers, Color3.fromRGB(255, 160, 70), 30, 1.4)
				Kit.tag(embers, "AmbientLoop", { Loop = "FireLoop", Range = 50 })
				-- a spirit stag grazing at the camp's edge, turned toward the fire
				local sx, sz = x - 22, z + 14
				HK.place(
					"CreatureSpiritStag",
					model,
					CFrame.new(sx, H.sample(sx, sz) - 0.2, sz) * CFrame.Angles(0, math.rad(-70), 0),
					nil,
					"SpiritStag"
				)
			end
		end
	end
	return `{n} waystones; {Kit.tally(folder)}`
end
