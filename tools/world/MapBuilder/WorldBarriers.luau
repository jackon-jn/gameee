--!strict
-- The lore barriers: a FrontierSeal wall on every border between two Frontier regions that open in different weeks
-- (2026-12-20: in Week 1 only the cyber east's three borders), tagged with the later region so the server hides it
-- the week that region opens, with no rebuild. The border is the Voronoi edge of the two seeds inside the world square,
-- tiled under the 2048 part limit; only the segment of a border nearest the hub shows the COMING SOON sign, at
-- `SignAt`: on the ground on the open side, in front of the wall. Invisible EdgeWall
-- segments stand on the world edge (+-HALF), so a swimmer off an open coast cannot leave the terrain.
local HEIGHT = 900 -- from y -100 to 800, above the terrain peaks (about 764)
local WALL_HEIGHT = 2048 -- the part limit: from y -100 to 1948, above a glide off the sky islands (y about 990)
local THICK = 12
local MAX_SEGMENT = 2000
local SIGN_UP = 20 -- sign centre above the ground
local SIGN_OUT = 14 -- flat studs from the border on the open side, clear of the wall

type Region = { id: string, seed: { x: number, z: number }, opensWeek: number? }

-- The shared Voronoi edge of a and b inside the +-half square, as the points M + D * t for t in lo..hi; nil if none.
local function border(regions: { Region }, a: Region, b: Region, half: number): (Vector3?, Vector3, number, number)
	local pa, pb = Vector3.new(a.seed.x, 0, a.seed.z), Vector3.new(b.seed.x, 0, b.seed.z)
	local m = (pa + pb) / 2
	local d = Vector3.new(-(pb - pa).Z, 0, (pb - pa).X).Unit
	local lo, hi = -math.huge, math.huge
	local function keep(k: number, c: number) -- the half-line k * t + c >= 0
		if k > 1e-9 then
			lo = math.max(lo, -c / k)
		elseif k < -1e-9 then
			hi = math.min(hi, -c / k)
		elseif c < 0 then
			lo, hi = 1, 0
		end
	end
	for _, other in regions do
		if other ~= a and other ~= b then -- nearer to a than to other
			local pc = Vector3.new(other.seed.x, 0, other.seed.z)
			keep(2 * d:Dot(pa - pc), 2 * m:Dot(pa - pc) + pc:Dot(pc) - pa:Dot(pa))
		end
	end
	keep(-d.X, half - m.X)
	keep(d.X, half + m.X)
	keep(-d.Z, half - m.Z)
	keep(d.Z, half + m.Z)
	if hi - lo < 1 then
		return nil, d, 0, 0
	end
	return m, d, lo, hi
end

return function(Kit: any): string
	local W = Kit.shared("WorldLayout")
	local F = Kit.shared("Frontier")
	local area = Kit.area("OpenWorld", "jackon-jn")
	local old = area:FindFirstChild("Barriers")
	if old then
		old:Destroy()
	end
	local folder = Kit.folder(area, "Barriers")
	local function opens(region: Region): number
		return region.opensWeek or math.huge
	end
	local seals = 0
	for _, a in F.REGIONS :: { Region } do
		for _, b in F.REGIONS :: { Region } do
			if opens(a) >= opens(b) then
				continue -- a wall only where b opens later than a (this also skips a == b)
			end
			local m, d, lo, hi = border(F.REGIONS, a, b, W.HALF)
			if m then
				-- self-check: the middle of the border has a on one side and b on the other
				local middle = m + d * (lo + hi) / 2
				local across = Vector3.new(b.seed.x - a.seed.x, 0, b.seed.z - a.seed.z).Unit * 2
				assert(
					F.regionAt(middle.X - across.X, middle.Z - across.Z) == a
						and F.regionAt(middle.X + across.X, middle.Z + across.Z) == b,
					`border {a.id}/{b.id} is off`
				)
				local count = math.ceil((hi - lo) / MAX_SEGMENT)
				local length = (hi - lo) / count
				local function flatCentre(i: number): Vector3
					return m + d * (lo + (i - 0.5) * length)
				end
				local nearest = 1 -- the segment nearest the hub (0, 0), where players come from
				for i = 2, count do
					if flatCentre(i).Magnitude < flatCentre(nearest).Magnitude then
						nearest = i
					end
				end
				for i = 1, count do
					local centre = flatCentre(i) + Vector3.new(0, HEIGHT / 2 - 100, 0)
					local size = Vector3.new(THICK, HEIGHT, length)
					local part = Kit.part(
						folder,
						`Seal_{b.id}_{a.id}_{i}`,
						size,
						CFrame.lookAt(centre, centre + d),
						"Glow",
						false
					)
					part.Material = Enum.Material.ForceField
					part.Color = Color3.fromRGB(255, 214, 120)
					part.Transparency = 0.6
					part.CanCollide = true -- the server system toggles this from the opening schedule
					part.CastShadow = false
					Kit.tag(part, "FrontierSeal", { Region = b.id, ShowSign = i == nearest })
					if i == nearest then
						local at = flatCentre(i) - across.Unit * SIGN_OUT
						local params = RaycastParams.new()
						params.FilterType = Enum.RaycastFilterType.Exclude
						params.FilterDescendantsInstances = { folder }
						local hit = workspace:Raycast(at + Vector3.new(0, 1200, 0), Vector3.new(0, -1500, 0), params)
						if hit then
							part:SetAttribute("SignAt", hit.Position + Vector3.new(0, SIGN_UP, 0))
						end
					end
					seals += 1
				end
			end
		end
	end
	local sides = {
		{ name = "north", dir = Vector3.new(0, 0, -1) },
		{ name = "east", dir = Vector3.new(1, 0, 0) },
		{ name = "south", dir = Vector3.new(0, 0, 1) },
		{ name = "west", dir = Vector3.new(-1, 0, 0) },
	}
	local edge = W.HALF - THICK / 2
	for _, side in sides do
		local alongX = side.dir.X == 0
		for i = 1, 4 do -- 4 x 2048 = the 8192 side, at the part size limit
			local offset = -W.HALF + (i - 0.5) * 2048
			local centre = side.dir * edge
				+ (if alongX then Vector3.new(offset, 0, 0) else Vector3.new(0, 0, offset))
				+ Vector3.new(0, WALL_HEIGHT / 2 - 100, 0)
			local size = if alongX then Vector3.new(2048, WALL_HEIGHT, THICK) else Vector3.new(THICK, WALL_HEIGHT, 2048)
			local wall = Kit.part(folder, `EdgeWall_{side.name}_{i}`, size, CFrame.new(centre), "Glow", true)
			wall.Transparency = 1
			wall.CastShadow = false
			wall.CanTouch = false
		end
	end
	return `{seals} border seal segments, {#folder:GetChildren() - seals} edge segments at +-{W.HALF}`
end
