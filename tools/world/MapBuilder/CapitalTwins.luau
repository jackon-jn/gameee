--!strict
-- Tells the capital's twin cottages apart: three copies of the kit's ivy house stand in a row behind the west wall
-- (Map.SpawnHub.Houses). One keeps its ivy, in a green that holds at night; one turns its gable and door to the east
-- under a red roof and gets a balcony; one grows taller under a plum roof. Every house changes once (attribute
-- `Twin`): to do it again, rebuild it with HubKitDress. Run it after HubKitDress and before slim_buildings.
local CapitalParts = require(script.Parent.CapitalParts)

type Finish = CapitalParts.Finish
type Twin = {
	name: string,
	turn: number, -- degrees, counter-clockwise from above
	wide: number,
	high: number,
	roof: Finish,
	stone: Finish,
	ivy: boolean,
	balcony: boolean,
}

local C = Color3.fromRGB
local V3 = Vector3.new

local IVY = { Leaf = C(114, 162, 82), LeafDark = C(94, 142, 72), Bark = C(112, 84, 62) }
local TIMBER: Finish = { look = "DarkTimber", tone = C(255, 255, 255) }
local PLANK: Finish = { look = "WoodPlanks", tone = C(255, 255, 255) }
local QUILT: Finish = { look = "CreamPlaster", tone = C(74, 104, 158) }
local HERBS: Finish = { look = "CreamPlaster", tone = C(114, 162, 82) }

local TWINS: { Twin } = {
	{
		name = "HouseD_6",
		turn = 0,
		wide = 1,
		high = 1,
		roof = { look = "SlateRoof", tone = C(236, 236, 240) },
		stone = { look = "CastleAshlar", tone = C(255, 255, 255) },
		ivy = true,
		balcony = false,
	},
	{
		name = "HouseD_20",
		turn = 90,
		wide = 0.95,
		high = 0.9,
		roof = { look = "TerracottaRoof", tone = C(240, 224, 214) },
		stone = { look = "CreamPlaster", tone = C(214, 184, 146) },
		ivy = false,
		balcony = true,
	},
	{
		name = "HouseD_32",
		turn = 0,
		wide = 1,
		high = 1.14,
		roof = { look = "SlateRoof", tone = C(255, 178, 186) },
		stone = { look = "CreamPlaster", tone = C(214, 206, 192) },
		ivy = false,
		balcony = false,
	},
}

return function(Kit: any): string
	local houses: Instance = Kit.area("SpawnHub", "jackon-jn").Houses
	local notes, added = {}, {}

	-- Over the door, on the kit house's own measures: the door stands 4 studs off the middle, its hood ends 12.2 up,
	-- the first floor's windows start at 14.5. `front` is the foot of the house, +Z out of the door.
	local function balcony(house: Instance, front: CFrame, wide: number, high: number)
		local model = Kit.model(house, "Balcony")
		table.insert(added, model)
		local function box(name: string, x: number, y: number, z: number, size: Vector3, finish: Finish)
			local cf = front * CFrame.new(x * wide, y * high, z * wide)
			CapitalParts.paint(Kit, Kit.part(model, name, size, cf, finish.look, false), finish)
		end
		box("BalconyFloor", 4.5, 13.4, 13, V3(11.4, 0.8, 5), PLANK)
		for _, x in { -0.8, 9.8 } do
			local cf = front * CFrame.new(x * wide, 11.2 * high, 12.6 * wide) * CFrame.Angles(math.pi, 0, 0)
			CapitalParts.paint(Kit, Kit.wedge(model, "Bracket", V3(0.9, 3.4, 4), cf, TIMBER.look, false), TIMBER)
			box("BalconyPost", x, 15.8, 15.2, V3(0.7, 4, 0.7), TIMBER)
			box("BalconySide", x, 17.4, 13, V3(0.5, 0.5, 4.6), TIMBER)
		end
		box("BalconyRail", 4.5, 17.6, 15.2, V3(11.4, 0.6, 0.8), TIMBER)
		for _, x in { 1.6, 4.2, 7 } do
			box("Baluster", x, 15.6, 15.2, V3(0.5, 3.4, 0.4), TIMBER)
		end
		-- someone airs a quilt here and grows herbs
		box("Quilt", 6.9, 16.4, 15.7, V3(3.4, 3, 0.3), QUILT)
		box("HerbBox", 1.4, 18.4, 15.2, V3(3.6, 0.9, 1.2), PLANK)
		box("Herbs", 1.4, 19.3, 15.2, V3(3, 1, 0.9), HERBS)
	end

	for _, twin in TWINS do
		local house = houses:FindFirstChild(twin.name)
		local wall = house and house:FindFirstChild("DarkStone", true) :: MeshPart?
		if not (house and wall) then
			table.insert(notes, `{twin.name} not found`)
			continue
		elseif house:GetAttribute("Twin") then
			table.insert(notes, `{twin.name} done before`)
			continue
		end
		local middle = wall.CFrame.Position
		local foot = CFrame.new(middle.X, middle.Y - wall.Size.Y / 2, middle.Z)
		local turned = foot * CFrame.Angles(0, math.rad(twin.turn), 0)
		local scale = V3(twin.wide, twin.high, twin.wide)
		local parts = house:GetDescendants()
		local glow = houses:FindFirstChild(twin.name .. "_Glow")
		if glow then
			for _, d in glow:GetDescendants() do
				table.insert(parts, d)
			end
		else
			warn(`CapitalTwins: no {twin.name}_Glow, its windows stay dark`)
		end
		for _, part in parts do
			if not part:IsA("BasePart") then
				continue
			elseif IVY[part.Name] and not twin.ivy then
				part:Destroy()
				continue
			end
			local at = foot:ToObjectSpace(part.CFrame)
			part.Size *= scale -- the kit's parts all stand upright
			part.CFrame = turned * CFrame.new(at.Position * scale) * at.Rotation
			if part.Transparency == 1 then
				continue
			elseif IVY[part.Name] then
				part.Material = Enum.Material.SmoothPlastic
				part.MaterialVariant = ""
				part.Color = IVY[part.Name]
			elseif part.Name == "RoofBlue" then
				CapitalParts.paint(Kit, part, twin.roof)
			elseif part.Name == "Stone" then
				CapitalParts.paint(Kit, part, twin.stone)
			end
		end
		if twin.balcony then
			balcony(house, turned, twin.wide, twin.high)
		end
		house:SetAttribute("Twin", true)
		table.insert(notes, `{twin.name} changed`)
	end
	return `{table.concat(notes, ", ")}; {CapitalParts.tally(added)}`
end
