--!strict
-- More strings of pennants, beside the three of the west shop street (CapitalStreet): along the plaza's south rim, in a
-- triangle over the market stalls, and over Millbrook's square. A string runs from wall to wall; where the map has no
-- wall it gets a painted pole. None hangs in the view from the south gate to the Book Tower (|x| < 40).
-- Run MapBuilder("Bunting") after CapitalStreet and Millbrook: it finds the walls by ray. Safe to run again;
-- "revert" takes it all away. It fills Workspace.Map.SpawnHub.Bunting and Workspace.Map.Millbrook.Bunting only.
local HK = require(script.Parent.HubHeroKit)

local V2, V3 = Vector2.new, Vector3.new
local LENGTH = 34 -- of the kit piece, in studs
local DROP = 5 -- how far its middle pennant hangs under the line between its ends
local REACH = 8 -- a wall is looked for this far before and behind its spot
local YELLOW = Color3.fromRGB(206, 164, 78) -- for the red pennants of every second string

type Spot = { at: Vector2, wall: boolean? }
type Place = { area: string, high: number, spots: { [string]: Spot }, strings: { { string } } }

local PLACES: { Place } = {
	{
		area = "SpawnHub",
		high = 21, -- the lowest pennant hangs 16 up, over the stalls' roofs (15)
		spots = {
			gateWest = { at = V2(-37, 146), wall = true }, -- the gatehouse towers' outer walls
			gateEast = { at = V2(37, 146), wall = true },
			rimWest = { at = V2(-76, 114) },
			rimEast = { at = V2(76, 114) },
			market = { at = V2(-126, 50) },
			lane = { at = V2(-72, 44) },
			marketGate = { at = V2(-140, 20), wall = true }, -- the south pier of the market gate
			music = { at = V2(122, 58) },
		},
		strings = {
			{ "gateWest", "rimWest" },
			{ "gateEast", "rimEast" },
			{ "rimEast", "music" },
			{ "market", "marketGate" },
			-- the market
			{ "rimWest", "market" },
			{ "rimWest", "lane" },
			{ "lane", "market" },
		},
	},
	{
		area = "Millbrook",
		high = 18.5,
		spots = {
			innNorth = { at = V2(-1297, 357), wall = true },
			innSouth = { at = V2(-1297, 368), wall = true },
			bakery = { at = V2(-1220, 338), wall = true }, -- the thatch's edge: at 342 the string cut through the roof
			green = { at = V2(-1254, 302) }, -- 11 studs off both roads that meet here: a mount passes
			stalls = { at = V2(-1249, 389) },
		},
		strings = { { "innNorth", "green" }, { "green", "bakery" }, { "innSouth", "stalls" } },
	},
}

return function(Kit: any, mode: string?): string
	local Site: any = (require :: any)(script.Parent.SiteTools)(Kit)
	local notes = {}
	for _, place in PLACES do
		local folder: Folder = Site.folder(place.area, "Bunting")
		if mode == "revert" then
			folder:Destroy()
			continue
		end
		local ends: { [string]: Vector3 } = {}
		local past = RaycastParams.new() -- the flags themselves are in the way of the check below
		past.FilterType = Enum.RaycastFilterType.Exclude
		past.FilterDescendantsInstances = { folder }

		-- Where a string is tied at `name`, coming from `other`: on the wall there, or on a pole of our own.
		local function tie(name: string, other: string): Vector3
			local spot = place.spots[name]
			local at = V3(spot.at.X, Site.ground(spot.at.X, spot.at.Y) + place.high, spot.at.Y)
			if spot.wall then
				local from = place.spots[other].at - spot.at
				local back = V3(from.X, 0, from.Y).Unit * REACH
				local hit = workspace:Raycast(at + back, back * -2)
				if hit then
					return hit.Position
				end
				table.insert(notes, `NO WALL {name}, a pole instead`)
			end
			if not ends[name] then
				ends[name] = at
				local tall = place.high + 2.6
				Site.post(folder, "Pole", 0.8, tall, CFrame.new(at + Vector3.yAxis * (0.6 - tall / 2)), "HTimber", true)
				local knob = CFrame.new(at + Vector3.yAxis * 1.1) * CFrame.Angles(0.6, 0, math.pi / 4)
				Kit.part(folder, "Knob", V3(1.1, 1.1, 1.1), knob, "HGold", false)
			end
			return ends[name]
		end

		for i, pair in place.strings do
			local a, z = tie(pair[1], pair[2]), tie(pair[2], pair[1])
			local along = (z - a).Unit
			local side = along:Cross(Vector3.yAxis).Unit
			local cf = CFrame.fromMatrix((a + z) / 2, along, side:Cross(along), side)
			local model = HK.place("Cap_Bunting", folder, cf, V3((z - a).Magnitude / LENGTH, 1, 1), "String")
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") and part.Name == "Cloth" and i % 2 == 0 then
					part.Color = YELLOW
				end
			end
			local low = (a + z) / 2 - Vector3.yAxis * DROP
			for _, from in { a, z } do
				local way = low - from
				local hit = workspace:Raycast(from + way.Unit * 2, way - way.Unit * 2, past)
				if hit then
					table.insert(notes, `{pair[1]}-{pair[2]} CROSSES {hit.Instance:GetFullName()}`)
				end
			end
		end
		table.insert(notes, `{place.area}: {#place.strings} strings, {Kit.tally(folder)}`)
	end
	return if mode == "revert" then "bunting gone" else table.concat(notes, "; ")
end
