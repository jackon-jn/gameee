--!strict
-- Domed mushrooms at the Lantern Caps instead of stacked discs: the kit's Mushrooms_A twice, over the site WorldSites
-- builds. The site's chest, updraft, light shaft and birds stay; its discs wait in ServerStorage.MapArchive.
--   B("LanternCapsArt")            builds it again from scratch   (B = require(game.ServerStorage.WorldTools.MapBuilder:Clone()))
--   B("LanternCapsArt", "revert")  removes it and puts the discs back
-- Run it again after every WorldSites run. The meshes do not collide: invisible cylinders carry who stands on them.
local V2, V3 = Vector2.new, Vector3.new

local TOP = 97 -- the tallest cap over the ground at the site's middle: the site's chest stands on it
local GOLD, STALK = Color3.fromRGB(196, 148, 72), Color3.fromRGB(214, 202, 172)
-- The six mushrooms of the kit piece at scale 1, from its bottom centre: the cap's middle, its radius and its top.
-- A cap is a dome 0.55 of its radius high (art/nature/build.py, mushrooms).
local PIECE: { { at: Vector2, r: number, top: number } } = {
	{ at = V2(-0.31, 0.5), r = 2.3, top = 4.96 },
	{ at = V2(2.1, -0.5), r = 1.6, top = 4.03 },
	{ at = V2(-2.35, -1.91), r = 1.3, top = 3.09 },
	{ at = V2(-1.95, 2.21), r = 1, top = 2.79 },
	{ at = V2(0.81, 2.02), r = 0.85, top = 2.43 },
	{ at = V2(2.77, 1.79), r = 0.7, top = 2.16 },
}
local DOME = 0.55
local TREADS = { 0.32, 0.7 } -- how far out each cap's two treads reach, in cap radii
local GILLS = { 3, 1 } -- how many caps of each group, from the tallest, have a ring of gills that glows at night

return function(Kit: any, mode: string?): string
	assert(mode == nil or mode == "revert", "LanternCapsArt: no mode | revert")
	local Site = (require :: any)(script.Parent.SiteTools)(Kit)
	local at: Vector2 = nil :: any
	for _, wild in Kit.shared("WorldLayout").WILD_SITES do
		at = if wild.id == "LanternCaps" then wild.at else at
	end
	assert(at, "LanternCapsArt: no wild site LanternCaps")
	local folder = Site.folder("OpenWorld", "LanternCapsArt")
	local archive = Site.archive("LanternCapsArt")
	local back = archive.restore()
	if mode == "revert" then
		folder:Destroy()
		return `removed; {back} discs back`
	end
	local site = Kit.area("OpenWorld", "jackon-jn").WildSites.LanternCaps

	local middle = Site.ground(at.X, at.Y)
	local groups = {
		-- the first one's tallest cap stands over the site's middle, under the chest
		{ at = at - PIECE[1].at * 14, scale = 14, turn = 0, top = TOP },
		{ at = at + V2(-62, 40), scale = 9, turn = 2.2, top = 56 },
	}
	for i, group in groups do
		local model = Site.model(folder, `Mushrooms{i}`)
		local low, turned = math.huge, CFrame.Angles(0, group.turn, 0)
		for _, m in PIECE do
			local p = turned * (V3(m.at.X, 0, m.at.Y) * group.scale)
			low = math.min(low, Site.footing(group.at.X + p.X, group.at.Y + p.Z, m.r * group.scale * 0.4))
		end
		local foot = CFrame.new(group.at.X, low - 1, group.at.Y) * turned
		local tall = (middle + group.top - foot.Y) / PIECE[1].top
		Site.place(model, "Mushrooms_A", foot, V3(group.scale, tall, group.scale), function(p)
			p.Material, p.MaterialVariant = Enum.Material.SmoothPlastic, ""
			p.Color = if p.Name == "RoofRed" then GOLD else STALK
			p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, true
		end)
		for k, m in PIECE do
			local r, dome = m.r * group.scale, m.r * DOME * tall
			local function tread(top: number, height: number, width: number)
				local under = foot * V3(m.at.X * group.scale, top - height, m.at.Y * group.scale)
				local p = Kit.column(model, "Tread", under, height, width, "LeafGold")
				p.Transparency, p.CastShadow = 1, false
			end
			local top = m.top * tall
			tread(top - dome, top - dome, r * 0.5) -- the stem
			for n, reach in TREADS do
				local inner = if n == 1 then 0 else TREADS[n - 1]
				local share = (inner + reach) / 2 -- as high as the dome is halfway across the tread
				local y = top - dome * (1 - math.sqrt(1 - share * share))
				tread(y, 3, r * reach * 2)
			end
			if k <= GILLS[i] then
				for n = 1, 8 do
					local a = n * math.pi / 4
					local rim = foot
						* CFrame.new(m.at.X * group.scale, top - dome * 1.2, m.at.Y * group.scale)
						* CFrame.Angles(0, -a, 0)
						* CFrame.new(r * 0.75, 0, 0)
					local gill = Kit.part(model, "GillRim", V3(0.8, 0.5, r * 0.6), rim, "Wood", false)
					gill.CastShadow = false
					Kit.tag(gill, "NightGlow", { GlowColor = Kit.shared("GlowConfig").LANTERN_GILL })
				end
			end
		end
	end

	for _, part in site:GetChildren() do
		for _, kind in { "Stem", "Cap", "Gill", "Spot" } do
			if part:IsA("BasePart") and part.Name:match(`^{kind}%a*%d`) then
				archive.put(part)
			end
		end
	end
	return Kit.tally(folder)
end
