--!strict
-- Paints and dresses the vertical realms: Embermaw and its Gate, the Halcyon Isles, the Starlight Abyss, the two
-- pocket caves, the delve doors with their halls, and the Sky Archipelago. Edit mode only, on top of WorldRealms,
-- WorldUnderground, WorldPortals and WorldLandmarks: floors, walls, doors, anchors, tags and attributes stay where
-- those builders put them (a delve door's lantern is hung lower, inside its new frame). This file repaints them,
-- puts its own work in one folder "SpecialArt" per place and removes the greybox shapes it replaces last, so it may
-- run again at any time, also after a run that stopped half way. Run it again after any of those four.
-- Order: WorldPortals, then WorldHearth (it builds the halls' screens), then this file.
--   MB("RealmArt")            every place
--   MB("RealmArt", "ember")   one of ember, gate, isles, abyss, pockets, doors, sky
local V3 = Vector3.new
local rgb = Color3.fromRGB
local M = Enum.Material

type Paint = { Color3 } -- lit, mid, shadow
-- a pocket cave: `stands` are crystal clusters and `giants` pillars, each { x, z from the middle, size }
type Pocket = {
	glass: Paint,
	rock: Paint,
	floor: Color3,
	wall: Color3,
	flag: Color3,
	veil: Color3,
	stands: { { number } },
	giants: { { number } },
}

local EMBER: Paint = { rgb(142, 114, 138), rgb(88, 68, 98), rgb(50, 40, 64) }
local CRIMSON, VIOLET, COAL = rgb(200, 60, 80), rgb(150, 110, 220), rgb(255, 140, 70)
local IVORY: Paint = { rgb(234, 228, 212), rgb(212, 203, 184), rgb(170, 160, 150) }
local ROCK: Paint = { rgb(190, 178, 164), rgb(158, 148, 144), rgb(118, 112, 128) }
local CRAG: Paint = { rgb(160, 150, 140), rgb(133, 125, 123), rgb(100, 95, 109) } -- under the isles, darker than their grass
local HAZE: Paint = { rgb(180, 200, 226), rgb(156, 180, 214), rgb(138, 162, 204) } -- rock seen through a lot of air
local GRASS: Paint = { rgb(172, 204, 110), rgb(150, 186, 92), rgb(122, 160, 86) }
local LEAF: Paint = { rgb(246, 208, 122), rgb(236, 190, 96), rgb(196, 146, 76) }
-- the caves have no light but their own, so their paint is two steps lighter than it will look
local NAVY: Paint = { rgb(172, 178, 226), rgb(110, 114, 164), rgb(66, 68, 112) }
local STARGLASS: Paint = { rgb(196, 226, 255), rgb(134, 176, 236), rgb(88, 116, 190) }
local AMBER = rgb(255, 190, 110)
local LIGHT_RANGE = 28 -- the longest light in these places

-- Castle masonry is a painted texture of about 0.63 grey, so its tint is lifted to land on the wanted colour. A
-- colour too light for that keeps its hue and gets as light as the masonry can be.
local function ashlar(c: Color3): Color3
	local r, g, b = c.R / 0.63, c.G / 0.61, c.B / 0.6
	local over = math.max(1, r, g, b)
	return Color3.new(r / over, g / over, b / over)
end

-- The same "random" number for the same place on every run, 0 to 1.
local function chance(i: number, salt: number): number
	return (math.sin(i * 12.9898 + salt * 78.233) * 43758.5453) % 1
end

local function between(i: number, salt: number, low: number, high: number): number
	return low + (high - low) * chance(i, salt)
end

local function paint(p: BasePart, color: Color3, masonry: boolean?)
	p.Material = if masonry then M.Limestone else M.SmoothPlastic
	p.MaterialVariant = if masonry then "Cap_CastleAshlar" else ""
	p.Color = if masonry then ashlar(color) else color
	-- the material scripts keep a part's older look in these two and would bring it back on their next run
	p:SetAttribute("PbrLook", nil)
	p:SetAttribute("PbrOrig", nil)
end

local function make(
	class: string,
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	collide: boolean?
): BasePart
	local p = Instance.new(class :: any) :: BasePart
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.CanCollide = collide == true
	p.CanQuery = collide == true
	p.CanTouch = false
	p.CastShadow = math.max(size.X, size.Y, size.Z) >= 12 and math.min(size.X, size.Y, size.Z) > 1.5
	paint(p, color)
	p.Parent = parent
	return p
end

local function block(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, collide: boolean?)
	return make("Part", parent, name, size, cf, color, collide)
end

local function wedge(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, collide: boolean?)
	return make("WedgePart", parent, name, size, cf, color, collide)
end

-- A leaning point of rock: one corner wedge, its foot centred on `foot`. Turn `foot` upside down for a hanging one.
local function fang(parent: Instance, name: string, foot: CFrame, size: Vector3, color: Color3, collide: boolean?)
	return make("CornerWedgePart", parent, name, size, foot * CFrame.new(0, size.Y / 2, 0), color, collide)
end

local DOWN = CFrame.Angles(math.pi, 0, 0)

-- A four-sided point (tower roof, hanging rock, crystal): four corner wedges round the foot's own Y axis.
local function point(parent: Instance, name: string, foot: CFrame, size: Vector3, tones: Paint, collide: boolean?)
	for quarter = 0, 3 do
		local turned = quarter % 2 == 1
		local w, d = if turned then size.Z else size.X, if turned then size.X else size.Z
		make(
			"CornerWedgePart",
			parent,
			name,
			V3(w / 2, size.Y, d / 2),
			foot * CFrame.Angles(0, quarter * math.pi / 2, 0) * CFrame.new(-w / 4, size.Y / 2, d / 4),
			tones[1 + quarter % 3],
			collide
		)
	end
end

-- Every cave has its own pillar, from `foot` up to `top`. Embermaw: a bundle of basalt, two upright columns with a
-- blade and a spike of rock broken off beside them. All four face the middle, and those two turn their upright sides to
-- it and reach over it: a slope or a gap there would open a shaft that nobody gets out of.
local function bundle(parent: Instance, foot: Vector3, top: number, wide: number, seed: number, tones: Paint)
	for i, share in { 1, 0.78, 0.56, 0.34 } do
		local a = seed + i * 1.57
		local w = wide * between(seed, i, 0.58, 0.76)
		local tall = (top - foot.Y) * (share - between(seed, i + 4, 0, 0.1) * (1 - share)) + 2
		local spot = foot + V3(math.cos(a), 0, math.sin(a)) * wide * (if i < 3 then 0.4 else 0.2)
		local turn = if i < 3 then between(seed, i + 8, -0.3, 0.3) elseif i == 3 then -math.pi / 2 else math.pi * 0.75
		make(
			if i < 3 then "Part" elseif i == 3 then "WedgePart" else "CornerWedgePart",
			parent,
			"Giant",
			V3(w, tall, w * 0.9),
			CFrame.new(spot + V3(0, tall / 2 - 1, 0)) * CFrame.Angles(0, turn - a, 0),
			tones[({ 2, 3, 2, 2 })[i]],
			true
		)
	end
end

-- The Starlight Abyss: an hourglass, two four-sided points that cross at the waist.
local function hourglass(parent: Instance, foot: Vector3, top: number, wide: number, seed: number, tones: Paint)
	local tall = top - foot.Y + 2
	local turn = CFrame.Angles(0, between(seed, 1, 0, 1.5), 0)
	local under, over = CFrame.new(foot - V3(0, 1, 0)) * turn, CFrame.new(foot.X, top + 1, foot.Z) * turn * DOWN
	point(parent, "Giant", under, V3(wide * 1.7, tall * 0.74, wide * 1.5), tones, true)
	point(parent, "Giant", over, V3(wide * 1.5, tall * 0.7, wide * 1.8), tones, true)
end

-- A beam from a to b, `w` wide and `h` high.
local function beam(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	w: number,
	h: number,
	color: Color3
): BasePart
	return block(parent, name, V3(w, h, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color)
end

-- A thorn from a to b, `w` thick at its foot and nothing at its tip: the end of a horn or a root. A corner wedge peaks
-- over a corner of its foot, so it is turned until that peak lies on the line.
local function thorn(parent: Instance, name: string, a: Vector3, b: Vector3, w: number, color: Color3): BasePart
	local long = (b - a).Magnitude
	local peak = V3(w / 2, long, -w / 2).Unit
	local straight = CFrame.fromAxisAngle(peak:Cross(Vector3.yAxis), math.acos(peak.Y))
	local foot = CFrame.lookAt(a, b) * CFrame.Angles(-math.pi / 2, 0, 0) * straight
	return fang(parent, name, foot, V3(w, long, w), color)
end

-- The rock under a round isle: two crossed points under the middle and smaller ones off centre, all from height `y`.
local function hang(parent: Instance, centre: Vector3, radius: number, depth: number, seed: number)
	local foot = CFrame.new(centre)
	for i, share in { 1, 0.62 } do
		local turn = CFrame.Angles(0, seed + (i - 1) * math.pi / 4, 0)
		point(parent, "Under", foot * turn * DOWN, V3(radius * 1.36, depth * share, radius * 1.36), CRAG, true)
	end
	for i = 1, 4 do
		local a = seed + i * 1.7
		local off = V3(math.cos(a), 0, math.sin(a)) * radius * between(seed, i, 0.42, 0.6)
		local w = radius * between(seed, i + 5, 0.46, 0.66)
		point(
			parent,
			"Under",
			foot * CFrame.new(off) * CFrame.Angles(0, a, 0) * DOWN,
			V3(w, depth * between(seed, i + 9, 0.4, 0.8), w),
			CRAG
		)
	end
end

local function light(host: Instance, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = color, math.min(range, LIGHT_RANGE), brightness, false
	l.Parent = host
end

-- A light before the face of something tall: one inside it would light nothing you see.
local function glow(host: BasePart, spot: Vector3, color: Color3, brightness: number)
	local held = Instance.new("Attachment")
	held.CFrame = CFrame.new(host.CFrame:PointToObjectSpace(spot))
	held.Parent = host
	light(held, color, LIGHT_RANGE, brightness)
end

-- A coal in an iron cage, hung on a chain from height `top`: the small light of every cave.
local function caged(parent: Instance, spot: Vector3, top: number, hue: Color3, iron: Paint)
	local long = top - spot.Y - 4
	block(
		parent,
		"Chain",
		V3(0.7, long, 0.7),
		CFrame.new(spot + V3(0, 4 + long / 2, 0)) * CFrame.Angles(0, 0.8, 0),
		iron[3]
	)
	block(parent, "Cage", V3(6, 1.4, 6), CFrame.new(spot), iron[3])
	block(parent, "Cage", V3(7, 1.6, 7), CFrame.new(spot + V3(0, 4.8, 0)) * CFrame.Angles(0, 0.4, 0), iron[2])
	local coal =
		block(parent, "Coal", V3(2.6, 3.4, 2.6), CFrame.new(spot + V3(0, 2.4, 0)) * CFrame.Angles(0, 0.7, 0), hue)
	coal.Material = M.Neon
	light(coal, hue, LIGHT_RANGE, 2)
end

-- A stand of matte crystals: one cut crystal and four shards that lean out from its foot.
local function cluster(parent: Instance, foot: CFrame, high: number, seed: number, tones: Paint): BasePart
	local wide = high * between(seed, 101, 0.2, 0.28)
	local main = foot
		* CFrame.Angles(between(seed, 102, -0.2, 0.2), between(seed, 103, 0, 1.5), between(seed, 104, -0.2, 0.2))
	local shaft =
		block(parent, "Crystal", V3(wide, high * 0.72, wide), main * CFrame.new(0, high * 0.3, 0), tones[2], true)
	point(
		parent,
		"CrystalTip",
		main * CFrame.new(0, high * 0.66, 0),
		V3(wide, high * 0.34, wide),
		{ tones[1], tones[1], tones[2] }
	)
	for i = 1, 4 do
		local turn = CFrame.Angles(0, seed + i * 1.6, 0)
			* CFrame.new(wide * 0.55, -1, 0)
			* CFrame.Angles(0, 0, -between(seed + i, 105, 0.25, 0.7))
		local w = wide * between(seed + i, 106, 0.5, 0.95)
		fang(parent, "Shard", foot * turn, V3(w, high * between(seed + i, 107, 0.35, 0.75), w), tones[1 + i % 3], true)
	end
	return shaft
end

-- The edge of a square cave: rock points of unequal height against its four walls, and teeth where wall meets ceiling.
-- `door`: the half width kept free in the middle of the north wall. `salt`: another number, another edge.
local function edge(
	parent: Instance,
	centre: Vector3,
	half: number,
	top: number,
	per: number,
	tones: Paint,
	door: number,
	salt: number
)
	local tall = top - centre.Y
	for side = 0, 3 do
		local out = CFrame.new(centre) * CFrame.Angles(0, side * math.pi / 2, 0) -- its -Z looks at the wall
		for k = 1, per do
			local seed = side * per + k + salt
			local x = ((k - 0.5) / per * 2 - 1) * half * 0.94 + between(seed, 111, -0.05, 0.05) * half
			local size = V3(
				half / per * between(seed, 112, 1.1, 1.7),
				tall * between(seed, 113, 0.28, 0.8),
				half / per * between(seed, 114, 0.45, 0.75)
			)
			local foot = out * CFrame.new(x, -1, -half + size.Z / 2 - 1)
			if side == 0 and math.abs(x) < size.X / 2 + door then
				x = math.sign(x) * (size.X / 2 + door)
				foot = out * CFrame.new(x, -1, -half + size.Z / 2 - 1)
			end
			local exit = side == 0 and door > 0 and k == (per + 1) / 2 -- the way out stands here
			if k % 2 == 0 and not exit then
				fang(parent, "Shoulder", foot, size, tones[2], true)
			elseif not exit then
				-- a quarter turn puts the peak at the other end
				local turned = V3(size.Z, size.Y, size.X)
				fang(parent, "Shoulder", foot * CFrame.Angles(0, math.pi / 2, 0), turned, tones[2 + seed % 2], true)
			end
			local drop = V3(
				half / per * between(seed, 115, 0.5, 1.1),
				tall * between(seed, 116, 0.22, 0.66),
				half / per * between(seed, 117, 0.4, 0.8)
			)
			local turn = CFrame.Angles(0, if k % 2 == 0 then math.pi else math.pi / 2, 0) * DOWN
			fang(
				parent,
				"Hanging",
				out * CFrame.new(x + half / per * 0.6, tall, -half + drop.Z / 2 - 1) * turn,
				if k % 2 == 0 then drop else V3(drop.Z, drop.Y, drop.X),
				tones[2 + (seed + 1) % 2]
			)
		end
	end
end

return function(Kit: any, only: string?): string
	local map = workspace:FindFirstChild("Map") :: Instance

	local function at(path: string): Instance
		local found: Instance = map
		for name in path:gmatch("[^/]+") do
			found = assert(found:FindFirstChild(name), `RealmArt: no {path}`)
		end
		local area = map:FindFirstChild(path:match("^[^/]+") :: string) :: Instance
		assert(area:GetAttribute("Owner") == "jackon-jn", `RealmArt: {path} belongs to someone else`)
		return found
	end

	-- A greybox part that has to be there: a missing one stops the run while the greybox still stands.
	local function need(place: Instance, name: string): BasePart
		local found = place:FindFirstChild(name, true)
		assert(found and found:IsA("BasePart"), `RealmArt: {place:GetFullName()} has no part {name}`)
		return found
	end

	local function art(place: Instance): Folder
		local folder = Kit.folder(place, "SpecialArt")
		Kit.clear(folder)
		return folder
	end

	-- Every greybox part of `place` under one of `names`.
	local function each(place: Instance, names: { string }, act: (BasePart) -> ())
		local mine = place:FindFirstChild("SpecialArt")
		for _, d in place:GetDescendants() do
			if d:IsA("BasePart") and table.find(names, d.Name) and not (mine and d:IsDescendantOf(mine)) then
				act(d)
				Kit.flush()
			end
		end
	end

	-- Greybox that new work replaces. It goes last, in `settle`: a run that stops half way leaves it standing, and the
	-- next run finds everything it needs.
	local doomed: { BasePart } = {}
	local function drop(place: Instance, names: { string })
		each(place, names, function(p)
			table.insert(doomed, p)
		end)
	end

	local function tint(place: Instance, names: { string }, color: Color3, masonry: boolean?)
		each(place, names, function(p)
			paint(p, color, masonry)
		end)
	end

	local report: { string } = {}

	-- The last step of a place. The replaced greybox goes. Lights stay small (WorldHearth adds a wider FillLight to its
	-- fires); a flame that no fire tag covers gets StandingFx, so the client's emitter budget can thin it out; then the
	-- count.
	local function settle(place: Instance)
		for _, p in doomed do
			p:Destroy()
		end
		table.clear(doomed)
		for _, d in place:GetDescendants() do
			if d:IsA("Light") then
				(d :: any).Range = math.min((d :: any).Range, if d.Name == "FillLight" then LIGHT_RANGE else 20)
			elseif d:IsA("BasePart") and d:FindFirstChildWhichIsA("ParticleEmitter", true) then
				if #d:GetTags() == 0 then
					d:AddTag("StandingFx")
				end
			end
		end
		table.insert(report, `{place.Name}: {Kit.tally(place)}`)
	end

	-- A mouth of rock round an opening `w` wide and `h` high, seen from +Z of `cf` (its sill): stepped jambs, a brow with
	-- two horns, teeth hanging into the opening above head height. The same shape on both sides of a way.
	local function mouth(parent: Instance, cf: CFrame, w: number, h: number, tones: Paint)
		for _, s in { -1, 1 } do
			for i, tall in { h * 1.12, h * 0.8, h * 0.45 } do
				local wide = w * (0.2 + 0.04 * i)
				local x = s * (w / 2 + w * (0.2 * i - 0.04))
				local lean = CFrame.Angles(0, s * 0.12 * i, s * 0.05 * i)
				block(
					parent,
					"Jamb",
					V3(wide, tall, w * 0.24),
					cf * CFrame.new(x, tall / 2 - 1, -i * 0.8) * lean,
					tones[i],
					true
				)
				if i == 1 then
					continue -- its top is behind the brow
				end
				fang(
					parent,
					"JambPeak",
					cf
						* CFrame.new(x, tall - 1.05, -i * 0.8)
						* lean
						* CFrame.Angles(0, if s < 0 then 0 else math.pi / 2, 0),
					V3(if s < 0 then wide else w * 0.24, h * 0.2, if s < 0 then w * 0.24 else wide),
					tones[i]
				)
			end
			for i = 1, 2 do
				local long = h * (0.36 - 0.08 * i)
				fang(
					parent,
					"Fang",
					cf
						* CFrame.new(s * (w * 0.5 - w * 0.15 * (i - 0.4)), h + 1, w * 0.06)
						* CFrame.Angles(0, s * 0.3 * i, 0)
						* DOWN,
					V3(w * 0.13, long, w * 0.1),
					tones[1]
				)
			end
		end
		block(parent, "Brow", V3(w * 1.3, h * 0.2, w * 0.3), cf * CFrame.new(0, h * 1.08, -1), tones[2], true)
	end

	-- Repaints a landmark kit by name (its meshes are `<Piece>_<Look>`): the first rule whose word is in the name wins.
	local function repaint(kit: Instance, rules: { { any } })
		for _, p in kit:GetDescendants() do
			if p:IsA("BasePart") then
				for _, rule in rules do
					if p.Name:find(rule[1]) then
						paint(p, rule[2])
						break
					end
				end
			end
		end
	end

	local places: { [string]: () -> () } = {}

	-- EMBERMAW: the Broken Crown. The keep's walls stay; towers of four heights and a cracked ring stand on it.
	function places.ember()
		local place = at("Embermaw")
		local lit, mid, dark = EMBER[1], EMBER[2], EMBER[3]
		drop(place, { "LavaCrust", "Tooth", "ToothTip", "Spire", "SpireTip", "SpireSlit" })
		local out = art(place)
		local shell, field, keep, terrace =
			Kit.model(out, "Cave"), Kit.model(out, "Field"), Kit.model(out, "Crown"), Kit.model(out, "Path")
		local X, FLOOR, DECK, CEILING = -2100, -620, -610, -430

		tint(place, { "Floor" }, dark)
		tint(place, { "Ceiling" }, rgb(108, 74, 96)) -- lighter than the crown that stands against it
		tint(place, { "Terrace" }, rgb(108, 85, 103), true)
		tint(place, { "Causeway", "Court" }, rgb(136, 109, 129), true)
		tint(place, { "Stairs", "Arrival" }, rgb(124, 100, 122), true)
		tint(place, { "Post", "Brazier", "Tablet", "HallColumn" }, mid, true)
		tint(place, { "Front", "Lintel", "Roof", "Throne" }, rgb(34, 25, 43), true)
		tint(place, { "Maw" }, rgb(26, 18, 38))
		tint(place, { "Body", "Lid" }, rgb(96, 58, 52))
		tint(place, { "Band" }, rgb(172, 132, 72))
		tint(place, { "WallGlow", "LavaGlow" }, COAL)
		each(at("Embermaw/Shell"), { "Wall" }, function(p)
			paint(p, if p.CFrame.Position.Z < -3000 then rgb(158, 110, 134) else rgb(82, 62, 95))
		end)
		each(at("Embermaw/Citadel"), { "Wall" }, function(p)
			paint(p, rgb(44, 33, 53), true)
		end)
		each(place, { "Lava" }, function(p)
			p.Color = rgb(150, 40, 30)
		end)

		-- broken crust floating flush in the melt (nobody can stand on it): smaller plates in the two rows the arrival
		-- sees, so the light shows between them
		for _, s in { -1, 1 } do
			for i = 0, 4 do
				for k = 0, 3 do
					local seed = i * 4 + k + (if s > 0 then 40 else 0)
					local size = if k < 2
						then V3(between(seed, 1, 48, 62), 3, between(seed, 2, 38, 50))
						else V3(between(seed, 1, 68, 94), 3, between(seed, 2, 52, 74))
					-- neighbours lie at four heights a hair apart, so two that overlap never flicker
					local flush = FLOOR + 1.06 + (i % 2 * 2 + k % 2) * 0.06 - size.Y / 2
					local spot = V3(
						X + s * (14 + 43 + i * 87 + between(seed, 3, -6, 6)),
						flush,
						-2400 - 32 - k * 65 + between(seed, 4, -5, 5)
					)
					if i == 0 then
						spot += V3(s * 8, 0, 0) -- clear of the causeway
					end
					local turn = CFrame.Angles(0, between(seed, 6, -0.4, 0.4), 0)
					local tone = if seed % 3 == 0
						then rgb(86, 62, 78)
						else if seed % 3 == 1 then rgb(66, 48, 66) else dark
					block(field, "Crust", size, CFrame.new(spot) * turn, tone)
				end
			end
		end

		-- giants: near ones frame the way in, far ones stand beside the keep
		for i, g in
			{
				{ -108, -2412, 24 },
				{ 128, -2436, 30 },
				{ -168, -2520, 28 },
				{ 208, -2560, 22 },
				{ -300, -2420, 30 },
				{ 330, -2470, 28 },
				{ -262, -2700, 26 },
				{ 250, -2790, 30 },
			}
		do
			bundle(shell, V3(X + g[1], FLOOR, g[2]), CEILING, g[3], i, EMBER)
		end
		-- hanging fangs, longest at the sides, none over the crown; the first four break the edge where the wall behind
		-- the keep meets the ceiling
		for i = 1, 20 do
			local x, z = between(i, 21, -420, 420), between(i, 22, -3010, -2190)
			if i <= 4 then
				x, z = ({ -354, 366, -426, 430 })[i], -3040
			end
			local long = 26 + math.abs(x) * 0.13 + between(i, 23, 0, 22)
			if math.abs(x) < 120 and z < -2740 then
				continue
			end
			fang(
				shell,
				"Hanging",
				CFrame.new(X + x, CEILING, z) * CFrame.Angles(0, between(i, 24, 0, 6), 0) * DOWN,
				V3(between(i, 25, 20, 44), long, between(i, 26, 20, 40)),
				if i % 3 == 0 then mid else dark
			)
		end
		-- the cave's edge: pale fangs behind the keep and past the two falls of lava, rock shoulders in the corners
		for i, x in { -370, -58, 58, 362 } do
			local size = V3(between(i, 31, 64, 88), 150 + ({ 25, 4, 16, 0 })[i], between(i, 33, 50, 66))
			fang(
				shell,
				"Ridge",
				CFrame.new(X + x, FLOOR - 1, -3022) * CFrame.Angles(0, if i % 2 == 0 then math.pi / 2 else 0, 0),
				size,
				rgb(190, 146, 164),
				true
			)
		end
		-- the only floor behind the keep that the rock closes in: a step half way up the court's back
		block(
			shell,
			"Step",
			V3(15, 5.6, 11),
			CFrame.new(X - 7, FLOOR + 2.4, -3015) * CFrame.Angles(0, 0.16, 0),
			mid,
			true
		)
		for _, s in { -1, 1 } do
			for i, x in { 384, 428 } do
				local size = V3(between(i, 31 + s, 60, 90), 90 + i * 40, between(i, 33 + s, 84, 110))
				wedge(
					shell,
					"Ridge",
					size,
					CFrame.new(X + s * x, FLOOR + size.Y / 2 - 1, -3022) * CFrame.Angles(0, s * math.pi / 2, 0),
					rgb(112, 80, 118),
					true
				)
			end
			-- stands in the gap between a pylon and the first pillar, as seen from the arrival
			local fall = CFrame.new(X + s * 300, FLOOR + 75, -3048)
			-- a dark skin of cooled lava, and one narrow stream that still runs down it
			local broad = fall * CFrame.new(s, -15, -0.8) * CFrame.Angles(0, 0, s * 0.25)
			wedge(shell, "Fall", V3(1.4, 124, 58), broad * CFrame.Angles(0, s * math.pi / 2, 0), rgb(118, 36, 34))
			local narrow = fall * CFrame.new(s * 9, 9, -0.3) * CFrame.Angles(0, 0, s * -0.05)
			local core = block(shell, "FallCore", V3(13, 168, 2), narrow, rgb(192, 56, 32))
			core.Material = M.Neon
			block(shell, "FallLip", V3(58, 44, 22), fall * CFrame.new(0, 94, 6) * CFrame.Angles(0.2, 0, s * 0.08), mid)
			-- it ends in a pool that burns like the lake; low rocks break the pool's edge
			local foot = V3(X + s * 300, FLOOR, -3034)
			glow(core, foot + V3(0, 9, 8), COAL, 3) -- low, so it lights the floor and the rocks
			local low, high = foot - V3(31, 3, 16), foot + V3(31, 1, 16)
			local pool = Kit.box(shell, "Lava", low, high, "Lava")
			pool.Color, pool.CanTouch = rgb(150, 40, 30), false
			local zone = Kit.box(shell, "LavaZone", low, high + V3(0, 0.9, 0), "Lava", false)
			zone.Transparency, zone.CanQuery, zone.CanTouch, zone.CastShadow = 1, false, false, false
			Kit.tag(zone, "Lava")
			-- two unequal shards at the wall, upright sides to the stream: the tall one leans across it, so that the lava
			-- goes behind the rock and comes out lower down, sunk so that its raised edge still meets the floor
			for i, r in { { -40, -3, 38, 150, 0.36, -9 }, { 34, -4, 30, 96, -0.15, -3 } } do
				local turn = (if s * r[1] > 0 then math.pi / 2 else 0) - s * 0.2
				local at = CFrame.new(foot + V3(s * r[1], r[6], r[2])) * CFrame.Angles(0, 0, s * -r[5])
				local tone = if i == 1 then rgb(112, 80, 118) else mid
				local rim = fang(shell, "PoolRim", at * CFrame.Angles(0, turn, 0), V3(r[3], r[4], r[3]), tone, true)
				rim.CastShadow = false
			end
			local kerb = CFrame.new(foot + V3(s * 3, -1, 17))
				* CFrame.Angles(0, (if s < 0 then math.pi / 2 else 0) + 0.2, 0)
			fang(shell, "PoolRim", kerb, V3(18, 3.5, 18), dark, true).CastShadow = false
			-- crust before the pool: the bare floor is too dark to show the light
			local crust = CFrame.new(foot + V3(s * 4, 0, 30)) * CFrame.Angles(0, s * 0.4, 0)
			block(shell, "PoolCrust", V3(58, 0.6, 34), crust, rgb(136, 109, 129))
		end
		for i = 0, 9 do
			local s = if i % 2 == 0 then -1 else 1
			local size = V3(between(i, 34, 50, 80), between(i, 35, 50, 110), between(i, 36, 90, 150))
			fang(
				shell,
				"Shoulder",
				CFrame.new(X + s * 425, FLOOR - 1, -2240 - math.floor(i / 2) * 170)
					* CFrame.Angles(0, if s < 0 then math.pi / 2 else 0, 0),
				size,
				if i % 4 < 2 then mid else dark,
				true
			)
		end

		-- the keep's front: buttresses, a stepped arch round the door, a cornice with gaps
		local FRONT, TOP = -2790, -520
		for _, s in { -1, 1 } do
			for i, x in { 26, 52, 84 } do
				local tall = ({ 96, 58, 72 })[i]
				local w = ({ 11, 9, 12 })[i]
				block(
					keep,
					"Buttress",
					V3(w, tall, 11),
					CFrame.new(X + s * x, DECK + tall / 2, FRONT + 4),
					if i == 1 then mid else rgb(98, 76, 104),
					true
				)
				wedge(
					keep,
					"ButtressCap",
					V3(w, 13, 11),
					CFrame.new(X + s * x, DECK + tall + 6.5, FRONT + 4) * CFrame.Angles(0, math.pi, 0),
					lit
				)
			end
			local lean = CFrame.Angles(0, 0, s * 0.55)
			block(keep, "Arch", V3(5, 26, 8), CFrame.new(X + s * 12.5, DECK + 62, FRONT + 2) * lean, lit)
			block(keep, "Arch", V3(5, 46, 6), CFrame.new(X + s * 18.5, DECK + 23, FRONT + 2), lit, true)
		end
		for i, c in { { -72, 26, 9 }, { -40, 14, 15 }, { -12, 20, 7 }, { 14, 18, 12 }, { 84, 9, 17 } } do
			block(
				keep,
				"Merlon",
				V3(c[2], c[3], 9),
				CFrame.new(X + c[1], TOP + c[3] / 2, FRONT - 3),
				if i % 2 == 0 then lit else mid
			)
		end

		-- towers on the old spires' feet: tall, broken, middling, stump
		for i, t in
			{
				{ -100, FRONT, 138, 24, 34 },
				{ 100, FRONT, 96, 26, 0 },
				{ -100, -2970, 104, 26, 26 },
				{ 100, -2970, 142, 24, 0 },
				{ -26, FRONT + 6, 112, 11, 20 },
				{ 26, FRONT + 6, 98, 11, 0 },
			}
		do
			local x, z, tall, w, roof = X + t[1], t[2], t[3], t[4], t[5]
			local base = CFrame.new(x, DECK, z) * CFrame.Angles(0, between(i, 41, -0.06, 0.06), 0)
			block(
				keep,
				"Tower",
				V3(w, tall, w),
				base * CFrame.new(0, tall / 2, 0),
				if i % 2 == 0 then rgb(58, 44, 70) else rgb(48, 36, 60),
				true
			)
			if w > 20 then
				block(keep, "TowerFoot", V3(w + 6, 26, w + 6), base * CFrame.new(0, 13, 0), rgb(64, 50, 76), true)
				block(keep, "TowerBand", V3(w + 3, 5, w + 3), base * CFrame.new(0, tall * 0.72, 0), lit)
				block(keep, "Window", V3(4, 17, 1), base * CFrame.new(0, tall * 0.52, w / 2), rgb(28, 20, 40))
			end
			if roof > 0 then
				block(keep, "TowerBand", V3(w + 4, 4, w + 4), base * CFrame.new(0, tall, 0), lit)
				point(
					keep,
					"TowerRoof",
					base * CFrame.new(0, tall + 2, 0),
					V3(w + 2, roof, w + 2),
					{ mid, dark, rgb(64, 50, 76) }
				)
			else
				-- snapped off: two slopes of unequal height
				wedge(keep, "Broken", V3(w * 0.55, w * 0.9, w), base * CFrame.new(-w * 0.22, tall + w * 0.45, 0), mid)
				wedge(
					keep,
					"Broken",
					V3(w * 0.45, w * 0.4, w),
					base * CFrame.new(w * 0.28, tall + w * 0.2, 0) * CFrame.Angles(0, math.pi, 0),
					lit
				)
			end
		end

		-- the crown: a ring of masonry standing on the roof, cracked open at its upper right
		local ring = CFrame.new(X, TOP - 4, FRONT - 8)
		for i, a in { 4, 22, 40, 58, 76, 94, 107, 148, 166 } do
			local deg = math.rad(180 - a)
			local r = 70 + between(i, 51, -1.5, 1.5)
			local long = if a == 107 then 12.6 else 23
			block(
				keep,
				"Crown",
				V3(between(i, 52, 12, 15), long, 11),
				ring * CFrame.new(math.cos(deg) * r, math.sin(deg) * r, 0) * CFrame.Angles(0, 0, deg),
				if i % 4 == 1 then rgb(196, 160, 178) else rgb(170, 136, 158) -- the palest stone in the cave
			)
		end
		for i, a in { 13, 49, 85, 157 } do
			local horn = ring * CFrame.Angles(0, 0, math.rad(90 - a)) * CFrame.new(0, 74, 0)
			fang(keep, "CrownHorn", horn, V3(12, 11 + i * 2, 9), lit)
		end
		-- the inner tower under the ring
		block(keep, "Heart", V3(34, 40, 34), CFrame.new(X - 6, TOP + 20, -2890), rgb(78, 60, 90))
		block(keep, "HeartBand", V3(38, 5, 38), CFrame.new(X - 6, TOP + 40, -2890), lit)
		point(keep, "HeartRoof", CFrame.new(X - 6, TOP + 42.5, -2890), V3(34, 32, 34), { mid, dark, rgb(64, 50, 76) })

		-- the way: flags in three tones down the middle, broken kerbs, a cracked arch that frames the keep
		for i = 0, 19 do
			local z = -2212 - i * 22.6 + between(i, 61, -3, 3)
			-- broad on the terrace, where the arrival stands before a wide bare floor
			local wide = if i < 6 then 2.4 else 1
			local size = V3(between(i, 62, 13, 23) * wide, 0.4, between(i, 63, 11, 20))
			local flag = block(
				terrace,
				"Flag",
				size,
				CFrame.new(X + between(i, 64, -4, 4), DECK + 0.1 + i % 2 * 0.04, z)
					* CFrame.Angles(0, between(i, 65, -0.2, 0.2), 0),
				({ rgb(210, 176, 168), rgb(166, 134, 142), rgb(188, 154, 154) })[1 + i % 3]
			)
			paint(flag, flag.Color, i < 6) -- laid stone where they are broad: bare, those are plain sheets
		end
		for i = 0, 7 do
			local s = if i % 2 == 0 then -1 else 1
			local size = V3(between(i, 66, 5, 9), between(i, 67, 5, 13), between(i, 68, 18, 34))
			local z = -2178 - i * 22
			if math.abs(z + 2250) < size.Z / 2 + 14 then
				continue -- the stairs down to the lava leave here, 24 wide
			end
			local turn = CFrame.Angles(0, between(i, 69, -0.12, 0.12) + (if i % 3 == 0 then math.pi else 0), 0)
			wedge(
				terrace,
				"Kerb",
				size,
				CFrame.new(X + s * 86, DECK + size.Y / 2 - 1, z) * turn,
				if i % 3 == 0 then lit else mid,
				true
			)
		end
		for _, s in { -1, 1 } do
			block(terrace, "Pylon", V3(13, 15, 14), CFrame.new(X + s * 36, DECK + 7, -2342), dark, true)
			block(terrace, "Pylon", V3(9, 44, 10), CFrame.new(X + s * 36, DECK + 34, -2342), rgb(56, 43, 65), true)
			block(terrace, "PylonHead", V3(13, 5, 13), CFrame.new(X + s * 35, DECK + 57, -2342), lit)
			for i = 1, if s < 0 then 4 else 2 do
				local deg = math.rad(i * 25 - 16)
				block(
					terrace,
					"ArchStone",
					V3(9, 18, 9),
					CFrame.new(X + s * 36 * math.cos(deg), DECK + 58 + 34 * math.sin(deg), -2342)
						* CFrame.Angles(0, 0, s * deg),
					if i % 2 == 0 then dark else rgb(56, 43, 65)
				)
			end
		end
		mouth(terrace, CFrame.new(X, DECK, -2154) * CFrame.Angles(0, math.pi, 0), 28, 34, EMBER)

		-- caged coals on chains: the points of light, crimson by the way and violet beyond
		for i, c in
			{
				{ -44, -2400, 34 },
				{ 52, -2500, 46 },
				{ -56, -2590, 40 },
				{ 150, -2380, 30 },
				{ -196, -2664, 50 },
				{ 176, -2680, 36 },
			}
		do
			caged(field, V3(X + c[1], DECK + c[3], c[2]), CEILING, if i % 2 == 1 then CRIMSON else VIOLET, EMBER)
		end
		settle(place)
	end

	-- EMBERMAW GATE: the fanged mouth on the volcano's back. The mouth inside, behind the arrival, is the same shape.
	function places.gate()
		local place = at("EmbermawGate")
		local lit, mid, dark = EMBER[1], EMBER[2], EMBER[3]
		drop(place, { "Fang", "Ember" })
		local out = art(place)
		tint(place, { "Jamb", "Brow", "Abutment" }, rgb(66, 50, 78))
		tint(place, { "Bridge", "Sill", "Stairs" }, rgb(84, 66, 88), true) -- darker than its caps and the frame
		tint(place, { "Parapet" }, rgb(124, 100, 122), true)
		tint(place, { "Brazier", "Tablet" }, mid, true)
		tint(place, { "Veil" }, rgb(126, 62, 154)) -- a deep violet that still shows at night

		local sill = CFrame.new((at("EmbermawGate/Gate/Veil") :: BasePart).CFrame.Position + V3(0, -22.4, 8))
		mouth(out, sill * CFrame.new(0, 0, -2.2), 40, 46, EMBER) -- 4 studs behind the braziers
		for _, s in { -1, 1 } do
			-- two horns: the left one whole, the right one snapped off
			local tall = if s < 0 then 62 else 22
			local root = sill * CFrame.new(s * 21, 55, -8) * CFrame.Angles(0, 0, s * -0.42)
			for _, t in { -1, 1 } do
				local grown = CFrame.new(t * 6, -4, 0) * CFrame.Angles(0, if t < 0 then 0 else math.pi / 2, 0)
				fang(out, "HornRoot", root * grown, V3(16, 25, 16), if t == s then dark else mid)
			end
			point(
				out,
				"Horn",
				root * CFrame.new(0, 6, 0) * CFrame.Angles(0, 0, s * 0.3),
				V3(17, tall + 6, 17),
				{ lit, mid, dark }
			)
			-- a cheek along the whole stair, with three caps stepping down it
			block(out, "CheekFoot", V3(5, 6, 27), sill * CFrame.new(s * 24.6, -19, 79.5), dark, true)
			wedge(
				out,
				"Cheek",
				V3(5, 19, 27),
				sill * CFrame.new(s * 24.6, -7.1, 79.5) * CFrame.Angles(0, math.pi, 0),
				rgb(66, 50, 78),
				true
			)
			for i = 0, 2 do
				local cap = sill * CFrame.new(s * 24.6, -0.2 - i * 6.2, 70 + i * 8.8) * CFrame.Angles(0.613, 0, 0)
				block(out, "CheekCap", V3(6.6, 1.8, 9.6), cap, rgb(124, 100, 122), true)
			end
			for i = 1, 3 do
				local size = V3(between(i, 70 + s, 14, 24), between(i, 72 + s, 16, 34), between(i, 74 + s, 16, 26))
				fang(
					out,
					"Shoulder",
					sill
						* CFrame.new(s * (44 + i * 9), -20 + i * 3, 2 - i * 11)
						* CFrame.Angles(0, if s < 0 then 0 else math.pi / 2, 0),
					size + V3(0, 26, 0),
					EMBER[1 + i % 3],
					true
				)
			end
		end
		for i = 0, 2 do
			local size = V3(between(i, 76, 9, 15), 0.4, between(i, 77, 9, 13))
			block(
				out,
				"Flag",
				size,
				sill
					* CFrame.new(between(i, 78, -3, 3), 0.1, 10 + i * 18)
					* CFrame.Angles(0, between(i, 79, -0.2, 0.2), 0),
				rgb(150, 124, 138)
			)
		end
		-- the treads that feet have worn pale, never two under each other
		for i, step in { 1, 4, 6, 9, 12, 14 } do
			local x = (if i % 2 == 0 then -1 else 1) * between(i, 80, 1, 6)
			local tread = sill * CFrame.new(x, 0.05 - step * 1.0214, 66.8 + step * 1.6)
			block(out, "Worn", V3(between(i, 81, 20, 28), 0.3, 1.7), tread, rgb(118, 95, 114))
		end
		settle(place)
	end

	-- HALCYON ISLES: the hanging temple. The grass tops stay; the stepped discs under them become hanging rock.
	function places.isles()
		local place = at("HalcyonIsles")
		local out = art(place)
		local realms = Kit.shared("Realms")
		local isles: { [string]: any } = {}
		for _, spec in realms.ISLES do
			isles[spec.id] = spec
		end
		each(place, { "Isle" }, function(p)
			local spec = isles[p.Parent and p.Parent.Name or ""]
			if spec and p.CFrame.Position.Y < spec.y - 5 then
				table.insert(doomed, p)
			else
				paint(p, GRASS[2])
				if spec and spec.id == "Landing" then
					-- the ring's blocks lie 0.05 apart in height, which drew dark lines: a hair of that does not show
					local _, yaw = p.CFrame:ToOrientation()
					local top = spec.y - math.round(yaw / (math.pi / 6)) % 4 * 0.002
					p.CFrame += V3(0, top - p.Size.Y / 2 - p.CFrame.Position.Y, 0)
				end
			end
		end)
		local deck = need(place, "Deck")
		drop(place, { "Leaves", "Lintel", "LintelTrim" })
		tint(place, { "Column", "Pillar", "Altar", "Tablet", "Brazier" }, IVORY[1])
		tint(place, { "Beam", "Rail" }, IVORY[2])
		tint(place, { "Kerb", "Deck" }, IVORY[3])
		tint(place, { "Rib" }, ROCK[2])
		tint(place, { "BeamTrim", "AltarStep" }, rgb(214, 190, 140))
		tint(place, { "Trunk" }, rgb(150, 116, 92))
		tint(place, { "Body", "Lid" }, rgb(122, 88, 64))
		tint(place, { "Band" }, rgb(214, 172, 92))
		each(place, { "Step" }, function(p)
			paint(p, if math.abs(p.Size.Y - 116) < 1 then IVORY[2] else IVORY[1])
		end)

		local function top(id: string): Vector3
			local spec = isles[id]
			return V3(spec.at.X, spec.y, spec.at.Y)
		end
		local landing, temple, perch = top("Landing"), top("Temple"), top("Perch")
		local way = ((temple - landing) * V3(1, 0, 1)).Unit
		local side = V3(-way.Z, 0, way.X)

		-- rims: ledges of bare rock of unequal reach break the round edge, a finger lower than the grass
		for _, rim in { { landing, 90, 13 }, { temple, 110, 15 }, { perch, 45, 9 } } :: { { any } } do
			local centre: Vector3, radius: number, count: number = rim[1], rim[2], rim[3]
			local isle = Kit.model(out, "Rim")
			for i = 1, count do
				local a = (i + between(i, radius, -0.25, 0.25)) * 2 * math.pi / count
				local size = V3(
					radius * between(i, radius + 1, 0.3, 0.46),
					between(i, radius + 2, 3, 5),
					radius * between(i, radius + 3, 0.16, 0.36)
				)
				local bridge = landing - temple
				local off = (a - math.atan2(bridge.Z, bridge.X) + math.pi) % (2 * math.pi) - math.pi
				if centre == temple and math.abs(off) * radius < size.X / 2 + 10 then
					continue -- the bridge comes up here; a rock would stand proud of its deck
				end
				local spot = CFrame.new(centre)
					* CFrame.Angles(0, -a, 0)
					* CFrame.new(radius - 2, -size.Y / 2 - 0.2 - 0.1 * (i % 3), 0)
				local lifted = false -- a lift passes here on its way up to this isle
				for _, lift in realms.LIFTS do
					local away = (Vector2.new(spot.X, spot.Z) - lift.at).Magnitude
					lifted = lifted or (centre.Y > lift.base + 1 and away < lift.radius + size.X / 2 + 3)
				end
				if lifted then
					continue
				end
				block(
					isle,
					"RimRock",
					size,
					spot * CFrame.Angles(0, math.pi / 2 + between(i, radius + 4, -0.3, 0.3), 0),
					ROCK[1 + i % 2],
					true
				)
				fang(
					isle,
					"RimFang",
					spot
						* CFrame.new(-3, -size.Y / 2 + 0.5, 0)
						* CFrame.Angles(0, between(i, radius + 5, 0, 6), 0)
						* DOWN,
					V3(size.X * 0.8, radius * between(i, radius + 6, 0.12, 0.34), size.X * 0.7),
					ROCK[1 + i % 3]
				)
			end
		end
		local under = Kit.model(out, "Rock")
		hang(under, temple - V3(0, 6, 0), 110, 116, 0.4)
		hang(under, perch - V3(0, 6, 0), 45, 54, 1.1)
		-- the landing is a ring round the lift, so its points hang in a ring too
		for i = 1, 8 do
			local a = i * math.pi / 4
			local foot = CFrame.new(landing - V3(0, 6, 0)) * CFrame.Angles(0, -a, 0) * CFrame.new(58, 0, 0) * DOWN
			point(under, "Under", foot, V3(56, between(i, 80, 34, 96), 60), CRAG, true)
		end

		-- the lift comes up through bare rock: under a lip of grass a ledge of its own depth on each of the hole's 12 sides
		for i = 1, 12 do
			local lip = between(i, 97, 0.5, 1)
			local size = V3(between(i, 98, 12.6, 14), 6.6 - lip, between(i, 99, 0.7, 1.8))
			wedge(
				under,
				"Throat",
				size,
				CFrame.new(landing - V3(0, lip + size.Y / 2, 0))
					* CFrame.Angles(0, i * math.pi / 6, 0)
					* CFrame.new(0, 0, 23.1 - size.Z / 2),
				ROCK[1 + i % 3]
			)
		end

		-- the temple's broken crown: ribs from the columns that still stand up to a stone ring in the middle
		local hall = Kit.model(out, "Crown")
		local floorY = temple.Y + 3.6
		local eye = V3(temple.X, floorY + 72, temple.Z)
		each(at("HalcyonIsles/TempleOfLight"), { "Column" }, function(p)
			local foot = p.CFrame.Position - V3(0, p.Size.X / 2, 0)
			local out2 = ((foot - temple) * V3(1, 0, 1)).Unit
			local head = foot + V3(0, p.Size.X, 0)
			block(
				hall,
				"Base",
				V3(9, 0.9, 9), -- low enough to step on: the way between two columns stays 16 studs
				CFrame.lookAt(foot + V3(0, 0.45, 0), foot + V3(0, 0.45, 0) + out2),
				IVORY[2],
				true
			)
			if p.Size.X < 30 then
				fang(hall, "Snapped", CFrame.new(head - V3(0, 0.4, 0)), V3(5, 6, 5), IVORY[1], true)
				return
			end
			block(
				hall,
				"Capital",
				V3(8.6, 3, 8.6),
				CFrame.lookAt(head - V3(0, 1.5, 0), head - V3(0, 1.5, 0) + out2),
				IVORY[1]
			)
			local turn = math.atan2(out2.X, out2.Z)
			if turn > -2.4 and turn < 1.6 then
				local start = head + V3(0, 3, 0)
				local knee = temple + out2 * 33 + V3(0, 3.6 + 61, 0)
				beam(hall, "Rib", start, knee + (knee - start).Unit, 3.6, 4.4, IVORY[1])
				beam(hall, "Rib", knee, eye + out2 * 9, 3.2, 4, IVORY[2])
			end
		end)
		for i = 1, 8 do
			local turn = CFrame.new(eye) * CFrame.Angles(0, i * math.pi / 4, 0)
			block(hall, "Eye", V3(9.4, 5, 3.6), turn * CFrame.new(0, 0, 10), if i % 2 == 0 then IVORY[1] else IVORY[2])
		end

		-- worn stone from the lift to the temple, darker and lighter grass, a fallen drum, gold trees
		local ground = Kit.model(out, "Ground")
		local function patch(spot: Vector3, w: number, d: number, seed: number, color: Color3, lift: number)
			block(
				ground,
				"Patch",
				V3(w, 0.3, d),
				CFrame.new(spot + V3(0, lift, 0)) * CFrame.Angles(0, between(seed, 81, 0, 3), 0),
				color
			)
		end
		-- the landing reads as three greens, dark at the rim and pale round the lift: turn from the way, distance from the
		-- middle, width, depth, skew, tone. Each a hair higher than the one before: two that overlap never flicker
		for i, p in
			{
				{ 0.85, 61, 60, 34, 0.12, 3 },
				{ -1.2, 53, 50, 38, 0.5, 3 },
				{ 2.6, 58, 62, 40, 0.1, 3 },
				{ 0.1, 40, 44, 24, 0.2, 1 },
				{ -1.75, 46, 46, 36, -0.2, 1 },
			}
		do
			local at = CFrame.lookAt(landing, landing + way) * CFrame.Angles(0, p[1], 0)
			local size = V3(p[3], 0.3, p[4])
			block(
				ground,
				"Patch",
				size,
				at * CFrame.new(0, i * 0.02 - 0.12, -p[2]) * CFrame.Angles(0, p[5], 0),
				GRASS[p[6]]
			)
		end
		for i = 1, 5 do
			local a = i * 1.3 + 0.3
			patch(
				temple + V3(math.cos(a), 0, math.sin(a)) * between(i, 85, 82, 92),
				between(i, 86, 12, 20),
				between(i, 87, 8, 14),
				i + 9,
				if i % 2 == 0 then GRASS[1] else GRASS[3],
				-0.12 + i * 0.02
			)
		end
		for i = 0, 4 do
			local spot = landing + way * (33 + i * 11.4) + side * between(i, 88, -2, 2) + V3(0, 0.1, 0)
			block(
				ground,
				"Flag",
				V3(between(i, 89, 9, 15), 0.4, between(i, 90, 6, 8.6)),
				CFrame.lookAt(spot, spot + way) * CFrame.Angles(0, between(i, 91, -0.15, 0.15), 0),
				if i % 2 == 0 then IVORY[2] else rgb(196, 186, 170)
			)
		end
		local drum = block(
			ground,
			"Drum",
			V3(6, 5, 5),
			CFrame.new(landing + way * 62 - side * 44 + V3(0, 2.2, 0)) * CFrame.Angles(0, 0.4, 0.24),
			IVORY[1],
			true
		) :: Part
		drum.Shape = Enum.PartType.Cylinder

		-- the landing's gate is cut marble: bases, capitals and a gable whose right half broke off and lies below it
		local gate = Kit.model(out, "Gate")
		local gold = rgb(214, 190, 140)
		local facing = CFrame.lookAt(Vector3.zero, way)
		local head = Vector3.zero -- between the two pillars, at their tops
		each(place, { "Pillar" }, function(p)
			local foot = CFrame.new(p.CFrame.Position - V3(0, p.Size.X / 2, 0)) * facing
			block(gate, "Base", V3(9, 2, 9), foot * CFrame.new(0, 1, 0), IVORY[2], true)
			block(gate, "Capital", V3(10, 3, 10), foot * CFrame.new(0, p.Size.X - 1.4, 0), IVORY[2])
			head += (foot.Position + V3(0, p.Size.X + 0.1, 0)) / 2
		end)
		local brow = CFrame.new(head) * facing
		for _, half in { { -1, 22, 8 }, { 1, 13, 13 * 8 / 22 } } do
			local s, long, high = half[1], half[2], half[3]
			local mid = brow * CFrame.new(s * (22 - long / 2), 0, 0) * CFrame.Angles(0, -s * math.pi / 2, 0)
			block(gate, "GableTrim", V3(6.8, 0.5, long + 0.6), mid * CFrame.new(0, 0.25, 0), gold)
			wedge(gate, "Gable", V3(6, high, long), mid * CFrame.new(0, 0.5 + high / 2, 0), IVORY[1])
			-- the break: it slopes down from the cut, no straight end
			local cut = brow * CFrame.new(s * (22 - long) - s * high * 0.22, 0.5, 0)
			local turn = CFrame.Angles(0, if s < 0 then math.pi / 2 else 0, 0)
			fang(
				gate,
				"Break",
				cut * turn,
				V3(if s < 0 then 6 else high * 0.44, high * 0.94, if s < 0 then high * 0.44 else 6),
				IVORY[2]
			)
		end
		wedge(
			gate,
			"Gable",
			V3(6, 8, 9),
			CFrame.new(landing + way * 74 + side * 30 + V3(0, 2.4, 0)) * facing * CFrame.Angles(0.2, 0.9, 1.45),
			IVORY[1],
			true
		)

		-- benches: a seat hangs over each kerb, no higher than the kerb was
		each(place, { "Kerb" }, function(p)
			block(gate, "Seat", V3(p.Size.X + 0.8, 0.5, p.Size.Z + 1), p.CFrame * CFrame.new(0, 0.4, 0), IVORY[1])
		end)

		-- both tablets lost their top corner
		each(place, { "Tablet" }, function(p)
			local size = V3(p.Size.X, 1.8, p.Size.Z)
			fang(gate, "TabletBreak", p.CFrame * CFrame.new(0, p.Size.Y / 2, 0), size, IVORY[2])
		end)

		-- the causeway: worn slabs of unequal length between the rails, four posts, and a gap in one rail. The greybox rail
		-- stays there unseen, so nobody falls through the gap.
		local causeway = Kit.model(out, "Causeway")
		local long = deck.Size.Z
		for i = 1, 10 do
			local z = ((i - 0.5) / 10 - 0.5) * long
			block(
				causeway,
				"Slab",
				V3(between(i, 94, 12.2, 13.6), 0.6, long / 10 * between(i, 95, 0.76, 0.97)),
				deck.CFrame * CFrame.new(between(i, 96, -0.1, 0.1), deck.Size.Y / 2, z),
				if i % 2 == 0 then IVORY[2] else rgb(196, 186, 170),
				true
			)
		end
		for _, s in { -1, 1 } do
			for _, e in { -1, 1 } do
				-- outside the rails' inner faces, and down over the deck's edge
				local post = deck.CFrame * CFrame.new(s * 8.6, 4.5, e * (long / 2 - 6))
				block(causeway, "Post", V3(2.6, 9.6, 2.6), post * CFrame.new(0, -1.3, 0), IVORY[1], true)
			end
		end
		each(place, { "Rail" }, function(p)
			if deck.CFrame:PointToObjectSpace(p.CFrame.Position).X > 0 then
				p.Transparency = 1
				for _, span in { { -long / 2, 34 }, { 50, long / 2 } } do
					local size = V3(p.Size.X, p.Size.Y, span[2] - span[1])
					block(causeway, "RailPiece", size, p.CFrame * CFrame.new(0, 0, (span[1] + span[2]) / 2), IVORY[2])
				end
			end
		end)

		-- trees with the golden crown of the sky islands' own (320 triangles each, so one an isle)
		local leaves = need(at("OpenWorld/Landmarks/SkyIslands"), "SkyTrees_LeafGold")
		local function golden(centre: Vector3, wide: number, turn: number)
			local crown = leaves:Clone()
			crown.Size = leaves.Size * (wide / leaves.Size.X)
			crown.CFrame = CFrame.new(centre) * CFrame.Angles(0, turn, 0)
			crown.CanCollide = false
			paint(crown, LEAF[2])
			crown.Parent = ground
		end
		for i, foot in { landing - way * 58 + side * 20, temple + side * 88 - way * 24 } do
			local tip = foot + V3(1.5, 14 + i * 5, 1)
			beam(ground, "Bole", foot - V3(0, 1, 0), tip, 2.8, 2.8, rgb(150, 116, 92)).CanCollide = true
			golden(tip + V3(0, 2, 0), 24 + i * 6, i)
		end
		golden(perch + V3(-18, 29, -10), 34, 4) -- its trunk is the greybox's

		-- far rocks in the haze: a backdrop nobody can reach
		local far = Kit.model(out, "FarShards")
		far.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		for i, f in
			{
				{ 1700, 6060, -1200, 190 },
				{ 1190, 6010, -1590, 150 },
				{ 2300, 6240, -2300, 260 },
				{ 1010, 5790, -390, 84 },
				{ -290, 6040, -1210, 96 },
			} :: { { number } }
		do
			local w = f[4]
			local foot = CFrame.new(f[1], f[2], f[3]) * CFrame.Angles(0, i * 0.8, 0)
			point(far, "FarShard", foot * DOWN, V3(w, w * between(i, 92, 0.9, 1.3), w * 0.8), HAZE)
			block(far, "FarShard", V3(w * 0.92, 5, w * 0.72), foot * CFrame.new(0, 1, 0), rgb(176, 200, 168))
			fang(
				far,
				"FarShard",
				foot * CFrame.new(w * -0.12, 3, 0),
				V3(w * 0.5, w * between(i, 93, 0.12, 0.4), w * 0.46),
				HAZE[1]
			)
		end
		settle(place)
	end

	-- STARLIGHT ABYSS: the colonnade of giants. Pillars of rock carry the ceiling; the lake and crystals are matte.
	function places.abyss()
		local place = at("UndergroundStarlight/StarlightAbyss")
		local kit = at("OpenWorld/Landmarks/StarlightAbyss")
		local out = art(place)
		drop(place, { "Star", "CrystalPillar" })
		local under = Kit.shared("WorldLayout").UNDER.starlightAbyss
		local FLOOR, CEILING = under.floorY, under.ceilY
		local centre = V3(under.c.X, FLOOR, under.c.Y)
		tint(place, { "Floor" }, rgb(116, 120, 172))
		tint(place, { "Ceiling" }, rgb(58, 60, 116))
		tint(place, { "Wall" }, rgb(113, 117, 168))
		tint(place, { "LuminousLake" }, rgb(136, 206, 250))
		tint(place, { "RuinColumn", "RuinWall" }, NAVY[1], true)
		tint(place, { "RuinAltar" }, rgb(196, 188, 206), true)
		each(place, { "Ceiling", "LuminousLake" }, function(p)
			p.Transparency = 0
		end)
		repaint(kit, { -- `AbyStar_Glow`, the star map's own small amber stars, stays as it is
			{ "Crystal", STARGLASS[2] },
			{ "Rock", rgb(130, 134, 186) }, -- its spires stand before the great crystal, which has to stay the lightest
			{ "Marble", rgb(204, 204, 230) },
			{ "DarkStone", rgb(92, 94, 142) },
			{ "Rune", rgb(92, 94, 142) },
			{ "Iron", rgb(74, 68, 100) },
			{ "Stone", rgb(156, 156, 192) },
		})

		-- the giants stand clear of the landmark, the lake and the ruins
		local rock = Kit.model(out, "Cave")
		for i, g in
			{
				{ -190, -345, 28 },
				{ 300, -120, 26 },
				{ 120, -420, 30 },
				{ -430, -420, 30 },
				{ 640, -210, 26 },
				{ 450, 150, 30 },
				{ -640, -190, 24 },
				{ -620, 330, 28 },
			}
		do
			hourglass(rock, centre + V3(g[1], 0, g[2]), CEILING, g[3], i + 20, { NAVY[2], rgb(88, 91, 138), NAVY[3] })
		end
		-- low rock between the floor and the far walls, paler than both
		for i, m in
			{
				{ 220, -545, 70, 40 },
				{ 360, -205, 50, 26 },
				{ 545, -230, 64, 34 },
				{ 660, -430, 84, 52 },
				{ -330, -215, 60, 42 },
				{ -590, -300, 80, 54 },
				{ -690, 60, 84, 46 },
				{ -480, 210, 58, 30 },
				{ 330, 470, 76, 48 },
				{ -230, 470, 66, 40 },
			}
		do
			local foot = CFrame.new(centre + V3(m[1], -1, m[2])) * CFrame.Angles(0, i * 1.9, 0)
			local lower = foot * CFrame.new(m[3] * 0.4, 0, m[3] * 0.1) * CFrame.Angles(0, 2.2, 0)
			-- the two by the way to the lake are a step darker: the great crystal stands behind them
			local tone = if i == 2 or i == 3 then { NAVY[2], rgb(94, 96, 146) } else { NAVY[1], rgb(146, 144, 196) }
			fang(rock, "Outcrop", foot, V3(m[3], m[4], m[3] * 0.6), tone[1], true)
			fang(rock, "Outcrop", lower, V3(m[3] * 0.7, m[4] * 0.5, m[3] * 0.6), tone[2], true)
		end
		edge(rock, centre, 800, CEILING, 6, NAVY, 0, 0)
		for i = 1, 20 do
			local a, r = i * 2.4, between(i, 121, 170, 700)
			local size = V3(between(i, 122, 26, 56), between(i, 123, 18, 62), between(i, 124, 26, 50))
			fang(
				rock,
				"Hanging",
				CFrame.new(centre + V3(math.cos(a) * r, CEILING - FLOOR, math.sin(a) * r))
					* CFrame.Angles(0, a, 0)
					* DOWN,
				size,
				NAVY[if i % 3 == 0 then 2 else 3]
			)
		end
		-- stars: pale chips set in the ceiling, one band of them from the waystone to the lake
		for i = 1, 5 do
			local spot = V3(-60, CEILING - FLOOR, 40):Lerp(V3(560, CEILING - FLOOR, -470), i / 5)
				+ V3(between(i, 125, -40, 40), 0, between(i, 126, -40, 40))
			local s = between(i, 127, 2, 4)
			local turn = CFrame.Angles(0, i * 0.7, 0)
			block(rock, "StarChip", V3(s, 1, s), CFrame.new(centre + spot) * turn, rgb(222, 230, 255))
		end

		-- ground: five patches of worn plates by the ways, one plate with six round it, and low rocks between them; a
		-- flagged way from the waystone to the lake and one to the ruins
		local ground = Kit.model(out, "Ground")
		local worn = { rgb(172, 176, 226), rgb(92, 94, 142), rgb(152, 138, 194), rgb(140, 148, 206) }
		for k, c in { { 94, -40 }, { 33, -203 }, { 122, 10 }, { 262, -312 }, { -322, 58 } } do
			for n = 0, 6 do
				local seed = k * 7 + n
				local spot = CFrame.new(centre + V3(c[1], seed * 0.006, c[2]))
					* CFrame.Angles(0, k * 0.7 + n * math.pi / 3, 0)
					* CFrame.new(if n == 0 then 0 else between(seed, 131, 21, 25), 0, 0)
				local size = V3(between(seed, 132, 14, 26), 0.3, between(seed, 133, 14, 24))
				local turn = CFrame.Angles(0, between(seed, 134, -0.4, 0.4), 0)
				block(ground, "Worn", size, spot * turn, worn[1 + (n + k * 3) % 4])
			end
		end
		for i, m in { { 108, -31 }, { 93, 24 }, { 48, -68 }, { 26, -240 }, { 62, -194 } } do
			local size = V3(between(i, 128, 13, 19), between(i, 129, 4, 8), between(i, 130, 9, 14))
			local foot = CFrame.new(centre + V3(m[1], -1, m[2])) * CFrame.Angles(0, i * 2.1, 0)
			fang(ground, "LowRock", foot, size, NAVY[1], true).CastShadow = false
		end
		local lake = centre + V3(500, 0, -420)
		for leg, w in
			{
				{ V3(64, 0, -26), V3(118, 0, -190), { 0.45 } },
				{ V3(136, 0, -210), V3(392, 0, -372), { 0.2, 0.55, 0.95 } },
				{ V3(-250, 0, 20), V3(-400, 0, 55), { 0.15, 0.95 } },
			} :: { { any } }
		do
			local a: Vector3, b: Vector3 = centre + w[1], centre + w[2]
			local n = math.floor((b - a).Magnitude / 22)
			for i = 0, n do
				local spot = a:Lerp(b, i / n) + V3(0, 0.38 + i % 2 * 0.04, 0)
				local size = V3(between(i, 135 + leg, 13, 20), 0.3, between(i, 137 + leg, 12, 18))
				block(
					ground,
					"Flag",
					size,
					CFrame.lookAt(spot, spot + (b - a)) * CFrame.Angles(0, between(i, 139, -0.2, 0.2), 0),
					if i % 3 == 1 then NAVY[1] else rgb(196, 192, 222)
				)
			end
			local beside = CFrame.lookAt(a, b).RightVector
			for i, share in w[3] do
				local s = if i == 2 then -13 else 13
				caged(ground, a:Lerp(b, share) + beside * s + V3(0, 10 + i % 2 * 3, 0), CEILING, AMBER, NAVY)
			end
		end

		-- the lake: two lighter planes and a broken shore with a gap where the way comes in
		for i, w in { { -22, 14, 120, 74 }, { 34, -30, 70, 52 } } do
			block(
				ground,
				"Shine",
				V3(w[3], 0.3, w[4]),
				CFrame.new(lake + V3(w[1], 2.62 + i * 0.05, w[2])) * CFrame.Angles(0, 0.5 * i, 0),
				if i == 1 then rgb(172, 226, 252) else rgb(214, 238, 236)
			)
		end
		for i = 0, 13 do
			local a = i / 14 * 2 * math.pi
			local toWay = math.cos(a - 2.72) -- the way comes from the west-south-west
			if toWay < 0.86 then
				local size = V3(between(i, 141, 30, 60), between(i, 142, 7, 22), between(i, 143, 20, 36))
				fang(
					ground,
					"Shore",
					CFrame.lookAt(lake + V3(math.cos(a), 0, math.sin(a)) * 121 - V3(0, 1, 0), lake)
						* CFrame.Angles(0, math.pi, 0),
					size,
					NAVY[1 + i % 3],
					true
				)
			end
		end

		-- the ruins: a broken moon gate over the altar
		local ruins = centre + V3(-480, 0, 60)
		for i = 0, 8 do
			local deg = math.rad(i * 25 - 10)
			if i ~= 5 then
				block(
					ground,
					"MoonGate",
					V3(9, 20, 10),
					CFrame.new(ruins + V3(-34, 27, 0))
						* CFrame.Angles(0, math.pi / 2, 0)
						* CFrame.new(math.cos(deg) * 38, math.sin(deg) * 38, 0)
						* CFrame.Angles(0, 0, deg),
					NAVY[if i % 3 == 0 then 1 else 2],
					true
				)
			end
		end
		for _, s in { -1, 1 } do
			block(ground, "GateFoot", V3(16, 22, 14), CFrame.new(ruins + V3(-34, 10, s * 38)), NAVY[3], true)
		end

		-- crystals, matte, each stand with one small light; the greatest stands in the lake, and a few of violet and red
		-- glass break up the blue
		local glass = Kit.model(out, "Crystals")
		local pale = { rgb(236, 246, 255), rgb(188, 238, 255), rgb(140, 180, 240) }
		local great = lake + V3(8, 0, -6)
		glow(cluster(glass, CFrame.new(great), 150, 9, pale), great + V3(-20, 84, 14), pale[1], 4)
		local violet = { rgb(214, 190, 252), VIOLET, rgb(98, 72, 160) }
		local red = { rgb(246, 156, 160), CRIMSON, rgb(128, 40, 66) }
		for i, c in
			{
				{ -250, -300, 44, STARGLASS },
				{ 196, -330, 40, violet },
				{ 390, -520, 58, STARGLASS },
				{ 612, -500, 46, violet },
				{ 640, -330, 30, red },
				{ -520, -60, 36, red },
				{ -590, 130, 52, violet },
				{ -500, -330, 40, STARGLASS },
				{ 480, 60, 40, STARGLASS },
				{ 60, -470, 38, red },
				{ -100, 560, 46, STARGLASS },
			} :: { { any } }
		do
			local shaft = cluster(glass, CFrame.new(centre + V3(c[1], 0, c[2])), c[3], i + 5, c[4])
			light(shaft, c[4][2], LIGHT_RANGE, 3)
		end
		settle(place)
	end

	-- AMETHYST HOLLOW and CRIMSON MIRE: one leaning crystal over the way out, and round it the same mouth as the Gate.
	function places.pockets()
		local looks: { [string]: Pocket } = {
			AmethystHollow = {
				glass = { rgb(240, 222, 255), rgb(206, 170, 250), rgb(108, 80, 164) },
				rock = { rgb(150, 126, 196), rgb(108, 90, 152), rgb(68, 56, 104) },
				floor = rgb(112, 92, 158),
				wall = rgb(130, 110, 178),
				flag = rgb(204, 188, 236),
				veil = rgb(40, 24, 66),
				stands = {
					{ -70, -150, 46 },
					{ 62, -96, 26 },
					{ -58, 4, 30 },
					{ 62, 88, 38 },
					{ -190, -120, 40 },
					{ 186, -30, 44 },
				},
				giants = { { -92, -70, 20 }, { 118, 20, 26 }, { -140, 96, 24 }, { 84, -168, 18 } },
			},
			CrimsonMire = {
				glass = { rgb(255, 206, 196), rgb(252, 146, 152), rgb(150, 50, 78) },
				rock = { rgb(186, 122, 138), rgb(134, 84, 104), rgb(82, 50, 72) },
				floor = rgb(134, 84, 104),
				wall = rgb(118, 70, 90),
				flag = rgb(222, 172, 176),
				veil = rgb(58, 18, 32),
				stands = {
					{ 46, -150, 34 },
					{ -66, -108, 40 },
					{ 54, 20, 24 },
					{ -50, 92, 32 },
					{ 170, -60, 48 },
					{ -180, 30, 36 },
				},
				giants = { { 88, -90, 26 }, { -112, 40, 20 }, { 134, 110, 22 }, { -98, -176, 24 } },
			},
		}
		for id, look in looks do
			local place = at("UndergroundStarlight/" .. id)
			local exit, floor = need(place, "ExitPortal"), need(place, "Floor")
			local centre = floor.CFrame.Position + V3(0, floor.Size.Y / 2, 0)
			local top = need(place, "Ceiling").CFrame.Position.Y - 3
			local out = art(place)
			drop(place, { "AmethystCrystal", "BloodCrystal", "ExitPost" })
			local mire = id == "CrimsonMire"
			local salt = #id * 7 -- no two pockets lie the same
			tint(place, { "Floor" }, look.floor)
			tint(place, { "Ceiling" }, look.rock[3])
			tint(place, { "Wall" }, look.wall)
			tint(place, { "EntryMat" }, look.rock[1])
			tint(place, { "ExitPortal" }, look.veil)
			each(place, { "Ceiling", "EntryMat", "ExitPortal" }, function(p)
				p.Transparency = 0
			end)
			for _, d in exit:GetChildren() do
				if d:IsA("PointLight") then
					d.Color, d.Brightness = look.glass[2], 1.4
				end
			end

			edge(out, centre, 250, top, 3, look.rock, 48, salt)
			local tall = top - centre.Y
			for i, g in look.giants do
				local foot = CFrame.new(centre + V3(g[1], -1, g[2])) * CFrame.Angles(0, between(i, salt, 0, 3), 0)
				local w = g[3]
				if mire then -- two teeth that lean past each other, one from the floor and one from the ceiling
					local hung = foot * CFrame.new(w * 0.5, tall + 2, w * 0.2) * CFrame.Angles(0, 2, 0) * DOWN
					fang(out, "Giant", foot, V3(w * 1.5, tall * 0.86, w * 1.3), look.rock[2], true)
					fang(out, "Giant", hung, V3(w * 1.4, tall * 0.7, w * 1.2), look.rock[3], true)
				else -- a pillar split from floor to ceiling, amethyst in the crack
					for _, s in { -1, 1 } do
						block(
							out,
							"Giant",
							V3(w * 0.72, tall + 4, w * (1 + 0.15 * s)),
							foot
								* CFrame.new(s * w * 0.46, tall / 2, s * w * 0.12)
								* CFrame.Angles(0, s * 0.3, s * 0.06),
							look.rock[if s < 0 then 2 else 3],
							true
						)
					end
					block(
						out,
						"Seam",
						V3(w * 0.6, tall, w * 0.8),
						foot * CFrame.new(0, tall / 2, 0),
						look.glass[2],
						true
					)
				end
			end
			for i = 1 + salt, 14 + salt do
				local a, r = i * 2.4, between(i, 151, 50, 200)
				local size = V3(between(i, 152, 14, 30), between(i, 153, 10, 34), between(i, 154, 14, 28))
				fang(
					out,
					"Hanging",
					CFrame.new(centre.X + math.cos(a) * r, top, centre.Z + math.sin(a) * r)
						* CFrame.Angles(0, a, 0)
						* DOWN,
					size,
					look.rock[2 + i % 2]
				)
			end
			local door = exit.CFrame.Position
			local sill = CFrame.new(door.X, centre.Y, door.Z + 2)
			block(out, "Veil", V3(42, 56, 1), sill * CFrame.new(0, 28, -6), look.veil, true)
			mouth(out, sill, 34, 50, look.rock)
			-- the way to the mouth: straight in the Hollow, bent round dark pools in the Mire
			for i = 0, if mire then 8 else 11 do
				local bend = ({ 0, 18, 24, 2, -20, -8, 18, 8, -4 })[i + 1]
				local seed = i + salt
				local spot = V3(
					if mire then bend else between(seed, 155, -3, 3),
					0.1 + i % 2 * 0.05,
					148 - i * (if mire then 40 else 30)
				)
				block(
					out,
					"Flag",
					V3(between(seed, 156, 19, 28), 0.6, between(seed, 157, 17, 28)),
					CFrame.new(centre + spot) * CFrame.Angles(0, between(seed, 158, -0.3, 0.3), 0),
					if i % 3 == 1 then look.rock[1] else look.flag
				)
			end
			local pools: { { number } } = if mire
				then { { -26, 74, 40 }, { 34, -4, 48 }, { -36, -66, 54 }, { 44, 112, 46 } }
				else {}
			for _, w in pools do
				local pool = block(
					out,
					"Pool",
					V3(0.4, w[3], w[3]),
					CFrame.new(centre + V3(w[1], -0.08, w[2])) * CFrame.Angles(0, 0, math.pi / 2),
					rgb(90, 22, 36)
				) :: Part
				pool.Shape = Enum.PartType.Cylinder
			end
			-- the great crystal leans over the mouth: a tall one from the right in the Hollow, a squat one from the left in
			-- the Mire
			local s, high, seed, glass = 1, 120, 3, look.glass
			if mire then
				s, high, seed, glass = -1, 92, 8, { glass[1], glass[1], glass[2] }
			end
			local great = CFrame.new(door.X + s * 72, centre.Y - 2, door.Z - 10) * CFrame.Angles(0.05, 0, s * 0.62)
			local k = high / 120 -- the lamp hangs by the upper half of either crystal, 60 studs from the exit's own
			glow(cluster(out, great, high, seed, glass), door + V3(s * (72 - 49 * k), 34 + 23 * k, 9), look.glass[2], 3)
			for i, c in look.stands do
				local shaft = cluster(out, CFrame.new(centre + V3(c[1], 0, c[2])), c[3], i + 15 + salt, look.glass)
				light(shaft, look.glass[2], LIGHT_RANGE, 3)
			end
			settle(place)
		end
	end

	-- THE DELVE DOORS: each its own mouth, the same one outside and in the hall below, so you know which way is out.
	function places.doors()
		local place = at("OpenWorld/Portals")
		local tones: { [string]: Paint } = {
			RootHollow = { rgb(204, 164, 116), rgb(156, 118, 84), rgb(104, 78, 68) },
			NoctisCrypt = { rgb(152, 142, 188), rgb(108, 98, 146), rgb(68, 60, 102) },
			SunVault = { IVORY[1], IVORY[2], rgb(120, 112, 108) }, -- darker than IVORY: its floor lies in lamp light
			DragonForge = { rgb(150, 108, 104), rgb(106, 74, 78), rgb(68, 48, 58) },
			AbyssalDeep = NAVY,
		}
		local accents: { [string]: Color3 } = {
			RootHollow = LEAF[2],
			NoctisCrypt = rgb(164, 132, 212),
			SunVault = LEAF[2],
			DragonForge = rgb(214, 104, 62),
			AbyssalDeep = STARGLASS[2],
		}
		-- the dark in the openings: a deep colour of its own for every site, never a black sheet
		local veils: { [string]: Color3 } = {
			RootHollow = rgb(34, 88, 92),
			NoctisCrypt = rgb(80, 52, 134),
			SunVault = rgb(56, 66, 130),
			DragonForge = rgb(104, 36, 84),
			AbyssalDeep = rgb(44, 78, 156),
		}
		-- what stands round the jambs. `sill`: the foot of the opening, 12 wide and 18 high, its -Z towards the visitor.
		-- Nothing of it may stand in the opening, nor reach over 28: that is the ceiling of the halls.
		local SIDES = { -1, 1 }
		local mouths: { [string]: (Instance, CFrame, Paint) -> () } = {}
		function mouths.NoctisCrypt(set, sill, tone) -- teeth
			for _, s in SIDES do
				block(set, "Jamb", V3(2.6, 12, 3), sill * CFrame.new(s * 8.8, 5, -1.4), tone[2], true)
				for i = 1, 2 do
					local root = sill * CFrame.new(s * (6.7 - i * 1.8), 18.9, -1.6) * CFrame.Angles(0, s * 0.3 * i, 0)
					fang(set, "Fang", root * DOWN, V3(1.6, 6.4 - i * 1.4, 1.2), tone[1])
				end
			end
		end
		function mouths.DragonForge(set, sill, tone) -- two horns, each a thorn that grows out of a thorn
			for _, s in SIDES do
				block(set, "Jamb", V3(2.6, 14, 3.4), sill * CFrame.new(s * 8.8, 6, -1.4), tone[2], true)
				thorn(set, "Horn", sill * V3(s * 7, 18.4, -1.4), sill * V3(s * 16.4, 24.4, -1.6), 4.2, tone[3])
				thorn(set, "Horn", sill * V3(s * 10.8, 20.6, -1.5), sill * V3(s * 14.6, 27.6, -1.6), 2.8, tone[3])
			end
		end
		function mouths.RootHollow(set, sill, tone) -- three roots that climb the jambs and end in thorns over the lintel
			for i, r in
				{
					{ V3(-12.6, -2, -1.8), V3(-10, 15.4, -2.2), V3(-4.2, 23.4, -2), V3(6, 26.6, -1.6) },
					{ V3(12.4, -2, -2), V3(10.6, 13, -2.5), V3(4.6, 21.4, -2.9), V3(-6.4, 23.2, -2.6) },
					{ V3(9.4, 8, -0.8), V3(8.6, 20.6, -0.7), V3(12.6, 27, -0.8) },
				}
			do
				local color = tone[1 + i % 3]
				local w = 3.8 - (i - 1) * 0.5
				local stem = beam(set, "Root", sill * r[1], sill * r[2], w, w, color)
				stem.CanCollide, stem.CanQuery = true, true
				for k = 2, #r - 1 do
					-- each starts inside the piece before it and runs on past its bend, so no end is square
					local from, to = sill * r[k], sill * r[k + 1]
					local dir = (to - from).Unit
					thorn(set, "Root", from - dir * w * 0.45, to + dir * (if k < #r - 1 then 5 else 0), w * 1.06, color)
					w *= 0.36
				end
			end
		end
		function mouths.SunVault(set, sill, tone) -- a plain pointed arch
			for _, s in SIDES do
				block(set, "Capital", V3(3.9, 1.6, 4), sill * CFrame.new(s * 7.2, 18.9, -0.8), tone[2])
				beam(
					set,
					"Arch",
					sill * V3(s * 7.8, 19.4, -1),
					sill * V3(s * -0.5, 26.8, -1),
					3 + s * 0.1,
					2.2,
					tone[1]
				)
				local half = sill * CFrame.new(s * 3.4, 23, -0.7) * CFrame.Angles(0, -s * math.pi / 2, 0)
				wedge(set, "Gable", V3(1.4, 6.4, 6.8), half, tone[3])
			end
			local peak = sill * CFrame.new(0, 26.1, -1) * CFrame.Angles(0, 0, math.pi / 4)
			block(set, "Keystone", V3(2.6, 2.6, 3.6), peak, tone[2]) -- over the joint of the two halves
		end
		function mouths.AbyssalDeep(set, sill, tone) -- a cleft between two spires, one tall shard of starglass over it
			for _, s in SIDES do
				local turn = CFrame.Angles(0, if s < 0 then math.pi / 2 else 0, 0)
				fang(set, "Spire", sill * CFrame.new(s * 9.4, -1, -1.4) * turn, V3(4, 28 + s * 4, 4), tone[2], true)
			end
			thorn(set, "Glass", sill * V3(-1.4, 20.4, -1.4), sill * V3(-0.2, 31.6, -1.4), 4.6, STARGLASS[2])
			thorn(set, "Glass", sill * V3(1, 20.8, -1.8), sill * V3(5.8, 25.2, -1.8), 2.8, STARGLASS[3])
		end
		-- one frame round a doorway: two upright jambs close to the veil, a brow, the door's own mouth and a caged lamp
		local function frame(out: Instance, veil: BasePart, id: string, outside: boolean)
			local tone = tones[id]
			veil.Color = veils[id]
			local sill = veil.CFrame * CFrame.new(0, -9, -1)
			local slim = id == "SunVault"
			for _, s in SIDES do
				-- its inner face is flush with the opening's edge, 6 from the middle, and it closes the veil's side
				block(out, "Jamb", V3(2.9, 20, 3.5), sill * CFrame.new(s * 7.45, 9, -0.5), tone[1], true)
				if outside then -- closes the slot between the step and the tablet
					block(out, "Footing", V3(4.8, 7, 6), sill * CFrame.new(s * 10.4, -2.3, -1.4), tone[3], true)
				end
			end
			local brow = if slim then V3(14.4, 1.4, 2.6) else V3(15.6, 3.7, 3.6)
			block(out, "Brow", brow, sill * CFrame.new(0, 17.6 + brow.Y / 2, -1), tone[2], true)
			mouths[id](out, sill, tone)
			local lamp = need(veil.Parent :: Instance, "Lantern") :: Part
			lamp.Shape = Enum.PartType.Block
			lamp.Size = V3(1.1, 1.6, 1.1)
			lamp.CFrame = sill * CFrame.new(0, 14.6, -2)
			block(out, "Cage", V3(2, 0.5, 2), lamp.CFrame * CFrame.new(0, 1.05, 0), tone[3])
			block(out, "Chain", V3(0.3, 2.6, 0.3), lamp.CFrame * CFrame.new(0, 2.4, 0), tone[3])
		end
		-- a tall panel with a pointed top on a wall: `cf` its foot, facing +Z
		local function panel(out: Instance, name: string, cf: CFrame, w: number, h: number, color: Color3)
			block(out, name, V3(w, h, 0.6), cf * CFrame.new(0, h / 2, 0), color)
			local s = w / math.sqrt(2)
			block(out, name, V3(s, s, 0.58), cf * CFrame.new(0, h, 0) * CFrame.Angles(0, 0, math.pi / 4), color)
		end
		drop(place, { "Jamb", "Lintel" })
		local out = art(place)
		for id, tone in tones do
			local site = at("OpenWorld/Portals/" .. id)
			local set = Kit.model(out, id)
			local veil = need(site, "Portal")
			frame(set, veil, id, true)
			local both = { site }
			local hall = place:FindFirstChild(id .. "Hall")
			if hall then
				table.insert(both, hall)
			else -- the freestanding gate: its slab becomes a crag
				local rock = need(site, "Monolith").CFrame * CFrame.new(0, -15, 0)
				for i, c in { { -9, 26, 46 }, { 7, 22, 58 }, { 18, 15, 34 }, { -20, 15, 27 } } do
					point(
						set,
						"Crag",
						rock * CFrame.new(c[1], -1, 9.5) * CFrame.Angles(0, i % 2 * 0.3 - 0.15, 0),
						V3(c[2], c[3], 17),
						{ tone[2], tone[1], tone[3] },
						true
					)
				end
			end
			for _, m in both do
				tint(m, { "Step", "Stairs" }, if m == site then tone[3] else tone[2], true)
				tint(m, { "TabletPlinth", "Brazier" }, tone[2], true)
				tint(m, { "Column" }, tone[3], true)
				tint(m, { "Monolith", "Ceiling" }, tone[3])
				tint(m, { "WallN", "WallE", "WallS", "WallW", "HallScreen", "Altar" }, tone[1], true)
				tint(m, { "HallScreenCap" }, tone[3])
				tint(m, { "Floor" }, tone[3], true)
				tint(m, { "Tablet" }, tone[1])
				tint(m, { "Inlay", "AltarInlay" }, accents[id])
				local h, s, v = accents[id]:ToHSV()
				tint(m, { "Runner" }, Color3.fromHSV(h, s * 0.5, v * 0.6))
			end
			if hall then
				local arrive = need(hall, "Doorway")
				frame(set, arrive, id, false)
				-- the fire of a brazier is its flipbook, as everywhere else: the ball under it goes
				each(hall, { "Flame" }, function(p)
					p.Transparency = 1
				end)
				-- ribs from column to column, piers on the long walls, and a tall niche behind the altar
				local mid = CFrame.new(arrive.CFrame.Position.X, -900, arrive.CFrame.Position.Z - 0.6 - 26)
				for _, z in { -15.5, 16 } do
					for _, s in SIDES do
						block(set, "Pier", V3(1.6, 27, 3), mid * CFrame.new(s * 18.3, 13.5, z), tone[2], true)
					end
				end
				for _, z in { -10, 10 } do
					for _, s in { -1, 1 } do
						beam(
							set,
							"Rib",
							(mid * CFrame.new(s * 13, 19, z)).Position,
							(mid * CFrame.new(s * -0.6, 27.6, z)).Position,
							2.4,
							2.4,
							tone[1]
						)
						fang(
							set,
							"Bracket",
							mid
								* CFrame.new(s * 17, 28.2, z)
								* CFrame.Angles(0, if s < 0 then math.pi / 2 else 0, 0)
								* DOWN,
							V3(8, 9, 2.6),
							tone[2]
						)
					end
				end
				-- the wall behind the altar is at -27: frame in frame, the innermost the darkest
				local niche = mid * CFrame.new(0, 0, -26.9)
				panel(set, "Niche", niche, 11.6, 17, tone[2])
				panel(set, "Niche", niche * CFrame.new(0, 0, 0.2), 9.4, 16.4, accents[id]:Lerp(tone[3], 0.35))
				panel(set, "Niche", niche * CFrame.new(0, 0, 0.4), 7, 15.8, tone[3]:Lerp(rgb(0, 0, 0), 0.35))
				-- the screen that hides the altar: two dark panels, and its lamp in a cage up under the cap
				local face = mid * CFrame.new(0, 0, 0.58)
				local lamp = need(hall, "Sconce") :: Part
				lamp.Shape = Enum.PartType.Block
				lamp.Size = V3(0.9, 1.3, 0.9)
				lamp.CFrame = face * CFrame.new(0, 7.9, 0.75)
				block(set, "Cage", V3(1.7, 0.4, 1.5), face * CFrame.new(0, 8.75, 0.75), tone[3])
				for _, s in SIDES do
					local cloth = mid * CFrame.new(s * 8.4, 21.4, -8.6)
					block(set, "Banner", V3(3.4, 6.5, 0.3), cloth * CFrame.new(0, -3.25, 0), accents[id])
					fang(set, "BannerTip", cloth * CFrame.new(0, -6.5, 0) * DOWN, V3(3.4, 2.9, 0.3), accents[id])
					block(set, "NichePier", V3(2.8, 20, 2.4), niche * CFrame.new(s * 7.4, 10, 0.8), tone[1], true)
					panel(set, "ScreenPanel", face * CFrame.new(s * 5, 1.4, 0), 4.6, 4.2, tone[3])
				end
			end
		end
		settle(place)
	end

	-- THE OTHER ISLES: right shapes, photo stone. Paint only: the set drifts as one model and its middle is measured.
	function places.sky()
		repaint(at("OpenWorld/Landmarks/SkyIslands"), {
			{ "SkyRuins_Glow", LEAF[1] },
			{ "LeafGold", LEAF[1] },
			{ "Leaf", GRASS[1] },
			{ "Bark", rgb(140, 108, 92) },
			{ "Grass", GRASS[2] },
			{ "Rock", ROCK[2] },
			{ "WhiteStone", IVORY[1] },
			{ "DarkStone", ROCK[3] },
			{ "Stone", IVORY[2] },
			{ "Paving", IVORY[3] },
			{ "Paper", IVORY[1] },
			{ "Gold", LEAF[2] },
			{ "Iron", rgb(104, 100, 120) },
			{ "ClothBlue", rgb(112, 150, 204) },
			{ "Cloth", rgb(204, 112, 96) },
			{ "Rune", rgb(150, 196, 224) },
			{ "Crystal", rgb(150, 196, 224) },
			-- the ramps and the landing: open books laid as steps
			{ "Pages", IVORY[1] },
			{ "LandingBook3", IVORY[2] },
			{ "Ribbon", rgb(204, 112, 96) },
			{ "Rail", IVORY[2] },
			{ "Spine", LEAF[2] },
			{ "LandingEdge", LEAF[2] },
			{ "LanternPost", LEAF[2] },
			{ "Back", rgb(84, 116, 172) },
			{ "LandingBook2", rgb(84, 116, 172) },
			{ "Cover", rgb(112, 150, 204) },
			{ "LandingTop", rgb(112, 150, 204) },
			{ "StepDown", rgb(112, 150, 204) },
		})
		table.insert(report, "SkyIslands: repainted")
	end

	local order = { "ember", "gate", "isles", "abyss", "pockets", "doors", "sky" }
	assert(only == nil or places[only], `RealmArt: no place {only}`)
	for _, name in order do
		if only == nil or only == name then
			places[name]()
		end
	end
	return table.concat(report, "\n")
end
