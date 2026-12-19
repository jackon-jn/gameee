--!strict
-- Enterable landmark hooks (docs/MVP-SPEC.md, Landmark portals). Each site gets a stone door frame round a dark
-- doorway tagged LandmarkPortal, a lantern and a lore tablet (tag Readable). A Seamless site also gets a pocket hall
-- at POCKET_Y under its door: the InteriorAnchor (the Leave prompt), an AltarAnchor, a ChestAnchor and a second
-- tablet. The door goes where a horizontal ray from outside first meets the landmark, so it follows a rebuilt mesh.
local POCKET_Y = -900 -- under the -600 underground layer and its zones; FallenPartsDestroyHeight is -2000
local DOOR_W, DOOR_H = 12, 18
local HALL_W, HALL_D, HALL_H = 44, 60, 28
local VEIL = Color3.fromRGB(8, 6, 12)

type Site = {
	id: string, -- LandmarkId; the tablets read pages "Lore<id>" and "Lore<id>Inner"
	title: string,
	mode: string, -- EntryMode: "Seamless" or "InstancePlace" (sealed for now)
	flag: string, -- LockedByFlag: "" or a player attribute that must be true
	angle: number, -- degrees, the way the door faces: 0 = +X (east), 90 = +Z (south)
	centre: Vector3?, -- the ray aims here at this height ...
	reach: number?, -- ... starting this far out
	standoff: number?, -- studs the doorway stands off the wall (default 1); more where a facade mesh juts out
	at: Vector3?, -- or a freestanding gate on the ground here, with its own monolith behind it
	frame: string, -- Kit looks
	wall: string,
	floor: string,
	trim: string,
	light: Color3,
}

local SITES: { Site } = {
	{
		id = "RootHollow",
		title = "The Root Hollow",
		mode = "Seamless",
		flag = "",
		angle = 195, -- faces the WorldTree waystone, clear of the SeedLift on the west face
		centre = Vector3.new(2344, 142, 2015),
		reach = 600,
		frame = "Wood",
		wall = "Bark",
		floor = "Moss",
		trim = "LeafGold",
		light = Color3.fromRGB(255, 214, 140),
	},
	{
		id = "NoctisCrypt",
		title = "The Crypt of Vigils",
		mode = "Seamless",
		flag = "",
		angle = 0, -- the cathedral's east front, over the precinct deck
		centre = Vector3.new(-3000, 132, 424),
		reach = 300,
		standoff = 3.5, -- in front of the cathedral's glass door, whose collision box sits behind it
		frame = "NightStone",
		wall = "DarkAshlar",
		floor = "Flagstone",
		trim = "Iron",
		light = Color3.fromRGB(196, 170, 255),
	},
	{
		id = "SunVault",
		title = "The Sun Vault",
		mode = "Seamless",
		flag = "",
		angle = 75, -- the sanctum's south tower, onto a flat deck (at 30 the deck is 8 studs wide, then a parapet)
		centre = Vector3.new(2025, 185, -1615),
		reach = 400,
		standoff = 2.5, -- past the tower's flared base
		frame = "HMarble",
		wall = "Marble",
		floor = "Paving",
		trim = "HGold",
		light = Color3.fromRGB(255, 220, 150),
	},
	{
		id = "DragonForge",
		title = "The Dragon Forge",
		mode = "Seamless",
		flag = "",
		angle = 0, -- the east curtain wall of Cinderhold
		centre = Vector3.new(-2201, 70, -2208),
		reach = 200,
		frame = "HObs",
		wall = "HObs",
		floor = "DarkStone",
		trim = "Lava",
		light = Color3.fromRGB(255, 130, 60),
	},
	{
		id = "AbyssalDeep",
		title = "The Abyssal Deep",
		mode = "InstancePlace",
		flag = "",
		angle = 0, -- faces the Starlight Abyss waystone
		at = Vector3.new(-570, -600, 1900),
		frame = "DarkStone",
		wall = "HRock",
		floor = "DarkStone",
		trim = "Crystal",
		light = Color3.fromRGB(140, 170, 255),
	},
}

-- `base` stands on the ground at the doorway's centre, 1 stud out from the wall, looking away from it.
local function door(Kit: any, model: Instance, base: CFrame, site: Site, name: string): BasePart
	for side = -1, 1, 2 do
		local cf = base * CFrame.new(side * (DOOR_W / 2 + 1.25), (DOOR_H + 1) / 2, -0.5)
		Kit.part(model, "Jamb", Vector3.new(2.5, DOOR_H + 1, 3), cf, site.frame)
	end
	Kit.part(model, "Lintel", Vector3.new(DOOR_W + 6, 3, 3.6), base * CFrame.new(0, DOOR_H + 2, -0.5), site.frame)
	-- sunk 5 studs, so it meets lower ground in front instead of floating
	Kit.part(model, "Step", Vector3.new(DOOR_W + 8, 6, 6), base * CFrame.new(0, -2, -2.5), site.frame)
	Kit.part(model, "Inlay", Vector3.new(DOOR_W, 0.1, 0.5), base * CFrame.new(0, 1.05, -1), site.trim, false)
	local veil = Kit.part(
		model,
		name,
		Vector3.new(DOOR_W, DOOR_H, 0.4),
		base * CFrame.new(0, DOOR_H / 2, 0.6),
		site.frame,
		false
	)
	veil.Material = Enum.Material.SmoothPlastic
	veil.MaterialVariant = ""
	veil.Color = VEIL
	local lamp =
		Kit.ball(model, "Lantern", (base * CFrame.new(0, DOOR_H + 4.5, -1.5)).Position, 1.6, "Firelight", false)
	Kit.light(lamp, site.light, 24, 1.2)
	return veil
end

-- A plinth and a stone tablet leaning back, readable from the side `base` looks toward.
local function tablet(Kit: any, model: Instance, base: CFrame, site: Site, page: string)
	Kit.part(model, "TabletPlinth", Vector3.new(4.5, 2, 2.5), base * CFrame.new(0, 1, 0), site.frame)
	local cf = base * CFrame.new(0, 4.5, 0) * CFrame.Angles(math.rad(12), 0, 0)
	Kit.tag(Kit.part(model, "Tablet", Vector3.new(4, 5, 0.8), cf, site.wall), "Readable", { Page = page })
end

-- The pocket hall under a Seamless door: arrival and exit door at the south end, altar and chest at the north.
local function hall(Kit: any, model: Instance, x: number, z: number, site: Site)
	local y, hw, hd = POCKET_Y, HALL_W / 2, HALL_D / 2
	Kit.box(model, "Floor", Vector3.new(x - hw, y - 2, z - hd), Vector3.new(x + hw, y, z + hd), site.floor)
	Kit.box(
		model,
		"Ceiling",
		Vector3.new(x - hw, y + HALL_H, z - hd),
		Vector3.new(x + hw, y + HALL_H + 2, z + hd),
		site.wall
	)
	Kit.room(model, "Wall", x - hw, z - hd, x + hw, z + hd, y, HALL_H, 3, site.wall)
	door(Kit, model, CFrame.lookAt(Vector3.new(x, y, z + hd - 4), Vector3.new(x, y, z)), site, "Doorway")
	local arrival =
		Kit.part(model, "Arrival", Vector3.new(4, 1, 4), CFrame.new(x, y + 0.5, z + hd - 10), site.floor, false) -- the Leave prompt sits here, 6 studs inside the doorway
	arrival.Transparency = 1
	Kit.tag(arrival, "InteriorAnchor", { LandmarkId = site.id })
	for _, dx in { -13, 13 } do
		for _, dz in { -10, 10 } do
			Kit.column(model, "Column", Vector3.new(x + dx, y, z + dz), HALL_H, 3.5, site.frame)
		end
	end
	local north = z - hd
	local altar =
		Kit.box(model, "Altar", Vector3.new(x - 5, y, north + 5), Vector3.new(x + 5, y + 3.5, north + 10), site.frame)
	Kit.tag(altar, "AltarAnchor", { LandmarkId = site.id })
	Kit.part(model, "AltarInlay", Vector3.new(10, 0.1, 0.6), CFrame.new(x, y + 3.55, north + 7.5), site.trim, false)
	local chest =
		Kit.part(model, "ChestSpot", Vector3.new(4, 3, 3), CFrame.new(x + 13, y + 1.5, north + 8), site.floor, false)
	chest.Transparency = 1
	Kit.tag(chest, "ChestAnchor", { LandmarkId = site.id })
	tablet(
		Kit,
		model,
		CFrame.lookAt(Vector3.new(x - 13, y, north + 9), Vector3.new(x - 13, y, z)),
		site,
		`Lore{site.id}Inner`
	)
	for side = -1, 1, 2 do
		local bx = x + side * 8
		Kit.column(model, "Brazier", Vector3.new(bx, y, north + 8), 3.5, 2.4, site.frame)
		local flame = Kit.ball(model, "Flame", Vector3.new(bx, y + 4.4, north + 8), 1.8, "Firelight", false)
		Kit.light(flame, site.light, 36, 1.6)
	end
	Kit.part(model, "Runner", Vector3.new(1.2, 0.1, HALL_D - 22), CFrame.new(x, y + 0.05, z + 2), site.trim, false)
end

return function(Kit: any): string
	local area = Kit.area("OpenWorld", "jackon-jn")
	local old = area:FindFirstChild("Portals")
	if old then
		old:Destroy()
	end
	local folder = Kit.folder(area, "Portals")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder }
	local function groundUnder(p: Vector3, above: number?): number
		local hit = workspace:Raycast(p + Vector3.new(0, above or 40, 0), Vector3.new(0, -200, 0), params)
		return if hit then hit.Position.Y else p.Y
	end
	local report = {}
	for _, site in SITES do
		local a = math.rad(site.angle)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local model = Kit.model(folder, site.id)
		local spot: Vector3
		if site.at then
			spot = site.at + dir
			local back = CFrame.lookAt(site.at - dir * 4, site.at + dir) * CFrame.new(0, (DOOR_H + 12) / 2, 0)
			Kit.part(model, "Monolith", Vector3.new(DOOR_W + 14, DOOR_H + 12, 8), back, site.wall)
		else
			local centre, reach = site.centre :: Vector3, site.reach :: number
			local hit = workspace:Raycast(centre + dir * reach, -dir * reach, params)
			assert(hit, `WorldPortals: no wall for {site.id}`)
			local out = hit.Position + dir * (site.standoff or 1)
			-- the highest ground across the door's footprint, cast from the probe height so an overhang above is missed
			local side, y = dir:Cross(Vector3.yAxis), -math.huge
			for _, lateral in { -7, 0, 7 } do
				for _, outward in { 0.5, 3 } do
					y = math.max(y, groundUnder(out + dir * outward + side * lateral, 0))
				end
			end
			spot = Vector3.new(out.X, y, out.Z)
		end
		local base = CFrame.lookAt(spot, spot + dir)
		-- the step top is spot.Y + 1 and its front edge 5.5 out: a flight down to the ground there when it falls away
		local drop = spot.Y + 1 - groundUnder(spot + dir * 8) -- first guess, to find where the flight's foot lands
		local rise = spot.Y + 1 - groundUnder(spot + dir * (5.5 + 1.6 * drop))
		if rise > 1.5 then
			local foot = spot + dir * (5.5 + 1.6 * math.round(rise)) - Vector3.new(0, rise - 1, 0)
			Kit.stairs(model, "Stairs", foot, -dir, rise, DOOR_W + 4, site.frame)
		end
		local lift = Vector3.new(0, 3, 0)
		Kit.tag(door(Kit, model, base, site, "Portal"), "LandmarkPortal", {
			LandmarkId = site.id,
			Title = site.title,
			EntryMode = site.mode,
			ReturnSpawnCFrame = CFrame.lookAt(spot + dir * 16 + lift, spot + dir * 26 + lift), -- room for the follow camera
			LockedByFlag = site.flag,
		})
		local stand = base * CFrame.new(DOOR_W / 2 + 7, 0, -5)
		tablet(Kit, model, stand + Vector3.new(0, groundUnder(stand.Position) - stand.Y, 0), site, `Lore{site.id}`)
		if site.mode == "Seamless" then
			hall(Kit, Kit.model(folder, site.id .. "Hall"), spot.X, spot.Z, site)
		end
		table.insert(report, string.format("%s (%.0f,%.0f,%.0f)", site.id, spot.X, spot.Y, spot.Z))
	end
	return table.concat(report, "; ")
end
