--!strict
-- Paints and dresses the vertical realms: Embermaw and its Gate, the Halcyon Isles, the Starlight Abyss, the two
-- pocket caves, the delve doors with their halls, and the Sky Archipelago. Edit mode only, on top of WorldRealms,
-- WorldUnderground, WorldPortals and WorldLandmarks: floors, walls, doors, anchors, tags and attributes stay where
-- those builders put them. This file repaints them, removes the greybox shapes it replaces and puts its own work in
-- one folder "SpecialArt" per place, so it may run again at any time. Run it again after any of those four.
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
	wall: Color3,
	veil: Color3,
	stands: { { number } },
	giants: { { number } },
}

local EMBER: Paint = { rgb(142, 114, 138), rgb(88, 68, 98), rgb(50, 40, 64) }
local CRIMSON, VIOLET, COAL = rgb(200, 60, 80), rgb(150, 110, 220), rgb(255, 140, 70)
local IVORY: Paint = { rgb(234, 228, 212), rgb(212, 203, 184), rgb(170, 160, 150) }
local ROCK: Paint = { rgb(190, 178, 164), rgb(158, 148, 144), rgb(118, 112, 128) }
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
	p.CastShadow = math.max(size.X, size.Y, size.Z) >= 12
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

-- A giant natural pillar from `foot` up to `top`: a wide foot, two leaning drums, a spreading head, each turned.
local function giant(parent: Instance, foot: Vector3, top: number, wide: number, seed: number, tones: Paint)
	local tall = top - foot.Y
	local y = foot.Y
	for i, share in { 0.2, 0.34, 0.28, 0.22 } do
		local w = wide * ({ 1.35, 1, 0.82, 1.45 })[i]
		local h = tall * share + 2
		local cf = CFrame.new(foot.X + between(seed, i, -0.08, 0.08) * wide, y + h / 2 - 1, foot.Z)
			* CFrame.Angles(0, between(seed, i + 4, 0, 1.5), 0)
		block(parent, "Giant", V3(w, h, w * between(seed, i + 8, 0.8, 1.1)), cf, tones[({ 3, 2, 2, 3 })[i]], true)
		y += tall * share
	end
end

-- A beam from a to b, `w` wide and `h` high.
local function beam(parent: Instance, name: string, a: Vector3, b: Vector3, w: number, h: number, color: Color3)
	return block(parent, name, V3(w, h, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color)
end

-- The crown of a small tree: turned blocks in three tones round `centre`.
local function crown(parent: Instance, centre: Vector3, wide: number, seed: number, tones: Paint)
	for i = 1, 6 do
		local a = i * 1.26 + seed
		local out = if i == 6
			then V3(0, wide * 0.3, 0)
			else V3(math.cos(a), between(seed, i, -0.25, 0.3), math.sin(a)) * wide * 0.36
		local s = wide * between(seed, i + 9, 0.44, 0.62)
		local turn =
			CFrame.Angles(between(i, seed, -0.4, 0.4), between(i, seed + 1, 0, 1.5), between(i, seed + 2, -0.4, 0.4))
		block(
			parent,
			"Leaves",
			V3(s, s * 0.72, s * 0.9),
			CFrame.new(centre + out) * turn,
			tones[if i == 6 then 1 else 1 + i % 3]
		)
	end
end

-- The rock under a round isle: two crossed points under the middle and smaller ones off centre, all from height `y`.
local function hang(parent: Instance, centre: Vector3, radius: number, depth: number, seed: number)
	local foot = CFrame.new(centre)
	for i, share in { 1, 0.62 } do
		local turn = CFrame.Angles(0, seed + (i - 1) * math.pi / 4, 0)
		point(parent, "Under", foot * turn * DOWN, V3(radius * 1.36, depth * share, radius * 1.36), ROCK, true)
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
			ROCK
		)
	end
end

local function light(host: BasePart, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = color, math.min(range, LIGHT_RANGE), brightness, false
	l.Parent = host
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
		fang(parent, "Shard", foot * turn, V3(w, high * between(seed + i, 107, 0.35, 0.75), w), tones[1 + i % 3])
	end
	return shaft
end

-- The edge of a square cave: slopes of unequal height against its four walls, and teeth where wall meets ceiling.
-- `door`: the half width kept free in the middle of the north wall.
local function edge(
	parent: Instance,
	centre: Vector3,
	half: number,
	top: number,
	per: number,
	tones: Paint,
	door: number
)
	local tall = top - centre.Y
	for side = 0, 3 do
		local out = CFrame.new(centre) * CFrame.Angles(0, side * math.pi / 2, 0) -- its -Z looks at the wall
		for k = 1, per do
			local seed = side * per + k
			local x = ((k - 0.5) / per * 2 - 1) * half * 0.94 + between(seed, 111, -0.05, 0.05) * half
			local size = V3(
				half / per * between(seed, 112, 1.7, 2.6),
				tall * between(seed, 113, 0.28, 0.8),
				half / per * between(seed, 114, 0.7, 1.2)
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
				local turn = CFrame.new(0, size.Y / 2, 0) * CFrame.Angles(0, math.pi, 0)
				wedge(parent, "Shoulder", size, foot * turn, tones[if seed % 3 == 0 then 2 else 1], true)
			end
			local drop = V3(
				half / per * between(seed, 115, 1, 1.8),
				tall * between(seed, 116, 0.2, 0.5),
				half / per * between(seed, 117, 0.6, 1)
			)
			fang(
				parent,
				"Hanging",
				out
					* CFrame.new(x + half / per * 0.6, tall, -half + drop.Z / 2 - 1)
					* CFrame.Angles(0, math.pi, 0)
					* DOWN,
				drop,
				tones[3]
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

	local function drop(place: Instance, names: { string })
		each(place, names, function(p)
			p:Destroy()
		end)
	end

	local function tint(place: Instance, names: { string }, color: Color3, masonry: boolean?)
		each(place, names, function(p)
			paint(p, color, masonry)
		end)
	end

	local report: { string } = {}

	-- The last step of a place. Lights stay small (WorldHearth adds a wider FillLight to its fires); a flame that no
	-- fire tag covers gets StandingFx, so the client's emitter budget can thin it out; then the count.
	local function settle(place: Instance)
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
	local function mouth(parent: Instance, cf: CFrame, w: number, h: number, tones: Paint, small: boolean?)
		local jambs: { number } = if small then { h * 1.12, h * 0.66 } else { h * 1.12, h * 0.8, h * 0.45 }
		for _, s in { -1, 1 } do
			for i, tall in jambs do
				local wide = w * (0.2 + 0.04 * i)
				-- a small door's first jamb stands upright, close to the veil: no gap beside it, nothing in the opening
				local upright = small and i == 1
				local x = s * (w / 2 + w * (0.2 * i - (if upright then 0.1 else 0.04)))
				local lean = CFrame.Angles(0, s * 0.12 * i, if upright then 0 else s * 0.05 * i)
				block(
					parent,
					"Jamb",
					V3(wide, tall, w * 0.24),
					cf * CFrame.new(x, tall / 2 - 1, -i * 0.8) * lean,
					tones[i],
					true
				)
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
			for i = 1, if small then 2 else 3 do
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

		tint(place, { "Floor", "Ceiling" }, dark)
		tint(place, { "Terrace", "Causeway", "Court" }, rgb(98, 78, 104), true)
		tint(place, { "Stairs", "Arrival" }, rgb(124, 100, 122), true)
		tint(place, { "Post", "Brazier", "Tablet", "HallColumn" }, mid, true)
		tint(place, { "Front", "Lintel" }, rgb(66, 50, 78), true)
		tint(place, { "Roof", "Throne" }, rgb(64, 50, 76), true)
		tint(place, { "Maw" }, rgb(26, 18, 38))
		tint(place, { "Body", "Lid" }, rgb(96, 58, 52))
		tint(place, { "Band" }, rgb(172, 132, 72))
		tint(place, { "WallGlow", "LavaGlow" }, COAL)
		each(at("Embermaw/Shell"), { "Wall" }, function(p)
			paint(p, if p.CFrame.Position.Z < -3000 then rgb(164, 122, 154) else rgb(74, 56, 86))
		end)
		each(at("Embermaw/Citadel"), { "Wall" }, function(p)
			paint(p, rgb(64, 50, 76), true)
		end)
		each(place, { "Lava" }, function(p)
			p.Color = rgb(150, 40, 30)
		end)

		-- broken crust: big tilted plates, so the melt shows only in the cracks between them
		for _, s in { -1, 1 } do
			for i = 0, 4 do
				for k = 0, 3 do
					local seed = i * 4 + k + (if s > 0 then 40 else 0)
					local size = V3(between(seed, 1, 68, 94), 3, between(seed, 2, 52, 74))
					local spot = V3(
						X + s * (14 + 43 + i * 87 + between(seed, 3, -6, 6)),
						FLOOR + 0.6,
						-2400 - 32 - k * 65 + between(seed, 4, -5, 5)
					)
					if i == 0 then
						spot += V3(s * 8, 0, 0) -- clear of the causeway
					end
					local turn = CFrame.Angles(
						between(seed, 5, -0.035, 0.035),
						between(seed, 6, -0.4, 0.4),
						between(seed, 7, -0.03, 0.03)
					)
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
				{ -78, -2412, 24 },
				{ 104, -2436, 30 },
				{ -168, -2520, 28 },
				{ 208, -2560, 22 },
				{ -300, -2420, 30 },
				{ 330, -2470, 28 },
				{ -262, -2700, 26 },
				{ 250, -2790, 30 },
			}
		do
			giant(shell, V3(X + g[1], FLOOR, g[2]), CEILING, g[3], i, EMBER)
		end
		-- hanging fangs, longest at the sides, none over the crown
		for i = 1, 22 do
			local x, z = between(i, 21, -420, 420), between(i, 22, -3010, -2190)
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
		-- the cave's edge: rock shoulders, lighter the farther they are
		for i = 0, 7 do
			local s = if i % 2 == 0 then -1 else 1
			local size = V3(between(i, 31, 60, 90), between(i, 32, 40, 118), between(i, 33, 110, 170))
			local x = X + (i - 3.5) * 116
			wedge(
				shell,
				"Ridge",
				size,
				CFrame.new(x, FLOOR + size.Y / 2 - 1, -3022) * CFrame.Angles(0, s * math.pi / 2, 0),
				rgb(112, 80, 118)
			)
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
				if i % 2 == 0 then rgb(76, 58, 88) else rgb(62, 48, 74),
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
			local r = 78 + between(i, 51, -1.5, 1.5)
			local long = if a == 107 then 14 else 25.5
			block(
				keep,
				"Crown",
				V3(between(i, 52, 12, 15), long, 11),
				ring * CFrame.new(math.cos(deg) * r, math.sin(deg) * r, 0) * CFrame.Angles(0, 0, deg),
				if i % 4 == 1 then mid else rgb(66, 50, 78)
			)
		end
		for i, a in { 13, 49, 85, 157 } do
			local horn = ring * CFrame.Angles(0, 0, math.rad(90 - a)) * CFrame.new(0, 82, 0)
			fang(keep, "CrownHorn", horn, V3(12, 11 + i * 2, 9), mid)
		end
		-- the inner tower under the ring
		block(keep, "Heart", V3(34, 40, 34), CFrame.new(X - 6, TOP + 20, -2890), rgb(78, 60, 90))
		block(keep, "HeartBand", V3(38, 5, 38), CFrame.new(X - 6, TOP + 40, -2890), lit)
		point(keep, "HeartRoof", CFrame.new(X - 6, TOP + 42.5, -2890), V3(34, 32, 34), { mid, dark, rgb(64, 50, 76) })

		-- the way: worn patches, pale flags down the middle, broken kerbs, a cracked arch that frames the keep
		for i = 0, 9 do
			local near = i < 7 -- on the terrace, else on the keep's court
			local spot = V3(
				X + (if i % 2 == 0 then -1 else 1) * between(i, 58, 20, 62),
				DECK + i * 0.015, -- each a little higher, so two that overlap never flicker
				if near then -2196 - i * 21 else -2684 - (i - 7) * 30
			)
			local size = V3(between(i, 59, 26, 44), 0.3, between(i, 60, 24, 40))
			block(
				terrace,
				"Worn",
				size,
				CFrame.new(spot) * CFrame.Angles(0, between(i, 57, -0.6, 0.6), 0),
				if i % 3 == 0 then rgb(118, 94, 120) else rgb(82, 64, 92)
			)
		end
		for i = 0, 19 do
			local z = -2212 - i * 22.6 + between(i, 61, -3, 3)
			local size = V3(between(i, 62, 8, 16), 0.4, between(i, 63, 11, 20))
			block(
				terrace,
				"Flag",
				size,
				CFrame.new(X + between(i, 64, -2.6, 2.6), DECK + 0.1 + i % 2 * 0.04, z)
					* CFrame.Angles(0, between(i, 65, -0.2, 0.2), 0),
				if i % 3 == 1 then rgb(142, 118, 132) else rgb(162, 136, 146)
			)
		end
		for i = 0, 7 do
			local s = if i % 2 == 0 then -1 else 1
			local size = V3(between(i, 66, 5, 9), between(i, 67, 5, 13), between(i, 68, 18, 34))
			local turn = CFrame.Angles(0, between(i, 69, -0.12, 0.12) + (if i % 3 == 0 then math.pi else 0), 0)
			wedge(
				terrace,
				"Kerb",
				size,
				CFrame.new(X + s * 86, DECK + size.Y / 2 - 1, -2178 - i * 22) * turn,
				if i % 3 == 0 then lit else mid,
				true
			)
		end
		for _, s in { -1, 1 } do
			block(terrace, "Pylon", V3(13, 15, 14), CFrame.new(X + s * 36, DECK + 7, -2342), dark, true)
			block(terrace, "Pylon", V3(9, 44, 10), CFrame.new(X + s * 36, DECK + 34, -2342), mid, true)
			block(terrace, "PylonHead", V3(13, 5, 13), CFrame.new(X + s * 35, DECK + 57, -2342), lit)
			for i = 1, if s < 0 then 4 else 2 do
				local deg = math.rad(i * 25 - 16)
				block(
					terrace,
					"ArchStone",
					V3(9, 18, 9),
					CFrame.new(X + s * 36 * math.cos(deg), DECK + 58 + 34 * math.sin(deg), -2342)
						* CFrame.Angles(0, 0, s * deg),
					if i == 2 then lit else mid
				)
			end
		end
		mouth(terrace, CFrame.new(X, DECK, -2154) * CFrame.Angles(0, math.pi, 0), 30, 34, EMBER)

		-- caged coals on chains: the points of light, crimson by the way and violet beyond
		for i, c in
			{
				{ -44, -2400, 34 },
				{ 52, -2500, 46 },
				{ -56, -2590, 40 },
				{ 150, -2380, 30 },
				{ -190, -2640, 44 },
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
		tint(place, { "Bridge", "Sill" }, rgb(98, 78, 104), true)
		tint(place, { "Stairs", "Parapet" }, rgb(124, 100, 122), true)
		tint(place, { "Brazier", "Tablet" }, mid, true)
		tint(place, { "Veil" }, rgb(26, 18, 38))

		local sill = CFrame.new((at("EmbermawGate/Gate/Veil") :: BasePart).CFrame.Position + V3(0, -22.4, 8))
		mouth(out, sill, 40, 46, EMBER)
		for _, s in { -1, 1 } do
			-- two horns: the left one whole, the right one snapped off
			local tall = if s < 0 then 62 else 22
			local root = sill * CFrame.new(s * 21, 55, -8) * CFrame.Angles(0, 0, s * -0.42)
			block(out, "HornRoot", V3(18, 16, 18), root * CFrame.new(0, 6, 0), mid)
			point(
				out,
				"Horn",
				root * CFrame.new(0, 13, 0) * CFrame.Angles(0, 0, s * 0.3),
				V3(17, tall, 17),
				{ lit, mid, dark }
			)
			for i = 1, 3 do
				local size = V3(between(i, 70 + s, 14, 24), between(i, 72 + s, 16, 34), between(i, 74 + s, 16, 26))
				fang(
					out,
					"Shoulder",
					sill
						* CFrame.new(s * (44 + i * 9), -20 + i * 3, 2 - i * 11)
						* CFrame.Angles(0, if s < 0 then 0 else math.pi / 2, 0),
					size + V3(0, 26, 0),
					EMBER[1 + i % 3]
				)
			end
		end
		for i = 0, 3 do
			local size = V3(between(i, 76, 9, 15), 0.4, between(i, 77, 9, 13))
			block(
				out,
				"Flag",
				size,
				sill
					* CFrame.new(between(i, 78, -3, 3), 0.1, 8 + i * 15)
					* CFrame.Angles(0, between(i, 79, -0.2, 0.2), 0),
				rgb(150, 124, 138)
			)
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
				p:Destroy()
			else
				paint(p, GRASS[2])
			end
		end)
		drop(place, { "Leaves" })
		tint(place, { "Column", "Pillar", "Altar", "Tablet", "Brazier", "Kerb" }, IVORY[1])
		tint(place, { "Beam", "Lintel", "Rail" }, IVORY[2])
		tint(place, { "Deck" }, rgb(222, 212, 192))
		tint(place, { "Rib" }, ROCK[2])
		tint(place, { "BeamTrim", "LintelTrim", "AltarStep" }, rgb(222, 180, 96))
		tint(place, { "Trunk" }, rgb(116, 88, 72))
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

		-- rims: rocks of unequal reach break the round edge, a finger lower than the grass
		for _, rim in { { landing, 90, 13 }, { temple, 110, 15 }, { perch, 45, 9 } } :: { { any } } do
			local centre: Vector3, radius: number, count: number = rim[1], rim[2], rim[3]
			local isle = Kit.model(out, "Rim")
			for i = 1, count do
				local a = (i + between(i, radius, -0.25, 0.25)) * 2 * math.pi / count
				local size = V3(
					radius * between(i, radius + 1, 0.3, 0.46),
					between(i, radius + 2, 9, 19),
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
				block(
					isle,
					"RimRock",
					size,
					spot * CFrame.Angles(0, math.pi / 2 + between(i, radius + 4, -0.3, 0.3), 0),
					if i % 3 == 0 then GRASS[3] else GRASS[2],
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
			point(under, "Under", foot, V3(56, between(i, 80, 34, 96), 60), ROCK, true)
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
				fang(hall, "Snapped", CFrame.new(head - V3(0, 0.4, 0)), V3(5, 6, 5), IVORY[1])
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

		-- worn stone from the lift to the temple, darker and lighter grass, fallen drums, gold trees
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
		for i = 1, 7 do
			local a = i * 0.95 + 0.3
			-- each a little higher than the one before, so two that overlap never flicker
			patch(
				landing + V3(math.cos(a), 0, math.sin(a)) * between(i, 82, 44, 64),
				between(i, 83, 22, 36),
				between(i, 84, 16, 30),
				i,
				if i % 2 == 0 then GRASS[1] else GRASS[3],
				0.04 + i * 0.02
			)
			patch(
				temple + V3(math.cos(a), 0, math.sin(a)) * between(i, 85, 80, 88),
				between(i, 86, 20, 34),
				between(i, 87, 14, 26),
				i + 9,
				if i % 2 == 0 then GRASS[1] else GRASS[3],
				i * 0.02
			)
		end
		for i = 0, 5 do
			local spot = landing + way * (32 + i * 9.6) + side * between(i, 88, -2, 2)
			local size = V3(between(i, 89, 9, 15), 0.4, between(i, 90, 6, 8.6))
			block(
				ground,
				"Flag",
				size,
				CFrame.lookAt(spot + V3(0, 0.25, 0), spot + V3(0, 0.25, 0) + way)
					* CFrame.Angles(0, between(i, 91, -0.15, 0.15), 0),
				if i % 2 == 0 then IVORY[2] else rgb(196, 186, 170)
			)
		end
		for i, d in { { -34, 50, 1.3 }, { 62, -44, 0.4 }, { 45, -58, 2.2 } } do
			local spot = landing + way * d[1] + side * d[2]
			block(
				ground,
				"Drum",
				V3(5, 5, 9 + i * 2),
				CFrame.new(spot + V3(0, 2.2, 0)) * CFrame.Angles(0, d[3], 0.35 * i),
				IVORY[1 + i % 2],
				true
			)
		end
		for i, t in
			{
				{ landing - way * 58 + side * 20, 17 },
				{ temple + side * 88 - way * 24, 24 },
				{ temple - side * 84 + way * 34, 15 },
			} :: { { any } }
		do
			local foot: Vector3, high: number = t[1], t[2]
			beam(ground, "Bole", foot - V3(0, 1, 0), foot + V3(1.5, high, 1), 3.4, 3.4, rgb(116, 88, 72)).CanCollide =
				true
			crown(ground, foot + V3(1.5, high + 5, 1), high * 1.05, i, LEAF)
		end
		crown(ground, perch + V3(-18, 32, -10), 30, 4, LEAF)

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
				{ -160, 5830, -120, 88 },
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
			fang(
				far,
				"FarShard",
				foot * CFrame.new(w * 0.24, 3, w * 0.06) * CFrame.Angles(0, 2, 0),
				V3(w * 0.36, w * 0.16, w * 0.4),
				HAZE[2]
			)
		end
		settle(place)
	end

	-- STARLIGHT ABYSS: the colonnade of giants. Pillars of rock carry the ceiling; the lake and crystals are matte.
	function places.abyss()
		local place = at("UndergroundStarlight/StarlightAbyss")
		local kit = at("OpenWorld/Landmarks/StarlightAbyss")
		drop(place, { "Star", "CrystalPillar" })
		local out = art(place)
		local under = Kit.shared("WorldLayout").UNDER.starlightAbyss
		local FLOOR, CEILING = under.floorY, under.ceilY
		local centre = V3(under.c.X, FLOOR, under.c.Y)
		tint(place, { "Floor" }, rgb(112, 116, 172))
		tint(place, { "Ceiling" }, rgb(58, 60, 116))
		tint(place, { "Wall" }, rgb(186, 190, 240))
		tint(place, { "LuminousLake" }, rgb(136, 206, 250))
		tint(place, { "RuinColumn", "RuinWall" }, NAVY[1], true)
		tint(place, { "RuinAltar" }, rgb(196, 188, 206), true)
		each(place, { "Ceiling", "LuminousLake" }, function(p)
			p.Transparency = 0
		end)
		repaint(kit, { -- `AbyStar_Glow`, the star map's own small amber stars, stays as it is
			{ "Crystal", STARGLASS[2] },
			{ "Rock", NAVY[2] },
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
				{ 170, -330, 22 },
				{ -40, -570, 30 },
				{ 310, -640, 24 },
				{ -430, -420, 30 },
				{ -640, -190, 24 },
				{ 640, -210, 26 },
				{ 450, 110, 30 },
				{ 590, 380, 22 },
				{ -620, 330, 28 },
				{ -330, 590, 24 },
				{ 130, 610, 30 },
			}
		do
			giant(rock, centre + V3(g[1], 0, g[2]), CEILING, g[3] / 1.1, i + 20, NAVY)
		end
		edge(rock, centre, 800, CEILING, 6, NAVY, 0)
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
		-- stars: pale chips set in the ceiling, in drifts
		for i = 1, 35 do
			local group = (i - 1) // 7
			local spot = V3(({ -120, 210, -300, 60, 420 })[group + 1], 0, ({ -260, -420, 40, 260, -60 })[group + 1])
				+ V3(between(i, 125, -110, 110), CEILING - FLOOR, between(i, 126, -80, 80))
			local s = between(i, 127, 3, 8)
			block(
				rock,
				"StarChip",
				V3(s, 1, s),
				CFrame.new(centre + spot) * CFrame.Angles(0, i * 0.7, 0),
				rgb(222, 230, 255)
			)
		end

		-- ground: big worn plates, a flagged way to the lake and one to the ruins
		local ground = Kit.model(out, "Ground")
		for i = 1, 20 do
			local a = i * 2.4 + 0.6
			local r = between(i, 131, 170, 690)
			local size = V3(between(i, 132, 90, 170), 0.3, between(i, 133, 70, 130))
			local spot = centre + V3(math.cos(a) * r, i * 0.015, math.sin(a) * r)
			block(
				ground,
				"Worn",
				size,
				CFrame.new(spot) * CFrame.Angles(0, between(i, 134, 0, 3), 0),
				if i % 2 == 0 then rgb(164, 170, 226) else rgb(80, 84, 136)
			)
		end
		local lake = centre + V3(500, 0, -420)
		for leg, w in { { V3(90, 0, -250), V3(392, 0, -372) }, { V3(-250, 0, 20), V3(-400, 0, 55) } } do
			local a, b = centre + w[1], centre + w[2]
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
			caged(ground, a:Lerp(b, 0.15) + V3(0, 11, 13), CEILING, AMBER, NAVY)
			caged(ground, a:Lerp(b, 0.5) + V3(0, 14, -13), CEILING, AMBER, NAVY)
			caged(ground, a:Lerp(b, 0.95) + V3(0, 12, 13), CEILING, AMBER, NAVY)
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

		-- crystals, matte, each stand with one small light; the greatest stands in the lake
		local glass = Kit.model(out, "Crystals")
		light(cluster(glass, CFrame.new(lake + V3(8, 0, -6)), 124, 9, STARGLASS), STARGLASS[1], LIGHT_RANGE, 4)
		for i, c in
			{
				{ -250, -300, 44 },
				{ 260, -290, 34 },
				{ 390, -520, 58 },
				{ 612, -500, 46 },
				{ 640, -330, 30 },
				{ -520, -60, 36 },
				{ -590, 130, 52 },
				{ -500, -330, 40 },
				{ 480, 60, 40 },
				{ 60, -470, 38 },
				{ -100, 560, 46 },
			}
		do
			local shaft = cluster(glass, CFrame.new(centre + V3(c[1], 0, c[2])), c[3], i + 5, STARGLASS)
			light(shaft, STARGLASS[2], LIGHT_RANGE, 3)
		end
		settle(place)
	end

	-- AMETHYST HOLLOW and CRIMSON MIRE: one leaning crystal over the way out, and round it the same mouth as the Gate.
	function places.pockets()
		local looks: { [string]: Pocket } = {
			AmethystHollow = {
				glass = { rgb(224, 196, 252), rgb(172, 130, 228), rgb(108, 80, 164) },
				rock = { rgb(150, 126, 196), rgb(108, 90, 152), rgb(68, 56, 104) },
				wall = rgb(168, 146, 218),
				veil = rgb(40, 24, 66),
				stands = {
					{ -38, -176, 46 },
					{ 62, -96, 26 },
					{ -58, 4, 30 },
					{ 62, 88, 38 },
					{ -190, -120, 40 },
					{ 180, -110, 44 },
				},
				giants = { { -92, -70, 20 }, { 118, 20, 26 }, { -140, 96, 24 }, { 84, -168, 18 } },
			},
			CrimsonMire = {
				glass = { rgb(255, 178, 172), rgb(222, 92, 108), rgb(140, 50, 78) },
				rock = { rgb(186, 122, 138), rgb(134, 84, 104), rgb(82, 50, 72) },
				wall = rgb(214, 140, 152),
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
			drop(place, { "AmethystCrystal", "BloodCrystal", "ExitPost" })
			local out = art(place)
			local exit = place:FindFirstChild("ExitPortal", true) :: BasePart
			local floor = place:FindFirstChild("Floor", true) :: BasePart
			local centre = floor.CFrame.Position + V3(0, floor.Size.Y / 2, 0)
			local top = (place:FindFirstChild("Ceiling", true) :: BasePart).CFrame.Position.Y - 3
			tint(place, { "Floor" }, look.rock[2])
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

			edge(out, centre, 250, top, 3, look.rock, 48)
			for i, g in look.giants do
				giant(out, centre + V3(g[1], 0, g[2]), top, g[3] / 1.1, i + 30 + #id, look.rock)
			end
			for i = 1, 14 do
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
			for i = 0, 11 do
				local spot =
					V3(centre.X + between(i, 155, -3, 3), centre.Y + 0.1 + i % 2 * 0.05, centre.Z + 148 - i * 30)
				local size = V3(between(i, 156, 12, 18), 0.5, between(i, 157, 13, 22))
				block(
					out,
					"Flag",
					size,
					CFrame.new(spot) * CFrame.Angles(0, between(i, 158, -0.2, 0.2), 0),
					if i % 3 == 0 then look.rock[1] else look.wall
				)
			end
			-- the great crystal leans over the mouth
			local great = CFrame.new(door.X + 60, centre.Y - 2, door.Z - 10) * CFrame.Angles(0.05, 0, 0.42)
			light(cluster(out, great, 96, 3, look.glass), look.glass[2], LIGHT_RANGE, 3)
			for i, c in look.stands do
				local shaft = cluster(out, CFrame.new(centre + V3(c[1], 0, c[2])), c[3], i + 15 + #id, look.glass)
				light(shaft, look.glass[2], LIGHT_RANGE, 3)
			end
			settle(place)
		end
	end

	-- THE DELVE DOORS: the Gate's fanged mouth at a man's size, the same frame outside and in the hall below.
	function places.doors()
		local place = at("OpenWorld/Portals")
		local tones: { [string]: Paint } = {
			RootHollow = { rgb(204, 164, 116), rgb(156, 118, 84), rgb(104, 78, 68) },
			NoctisCrypt = { rgb(152, 142, 188), rgb(108, 98, 146), rgb(68, 60, 102) },
			SunVault = IVORY,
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
		-- one frame round a doorway; its veil stands .6 behind the frame's line and 9 over the sill
		local function frame(out: Instance, veil: BasePart, tone: Paint)
			local sill = veil.CFrame * CFrame.new(0, -9, -0.6)
			mouth(out, sill * CFrame.new(0, 0, -0.4), 12, 18.4, tone, true)
			for _, s in { -1, 1 } do
				block(
					out,
					"Footing",
					V3(5.6, 7, 4.4),
					sill * CFrame.new(s * 10.4, -2.3, 0) * CFrame.Angles(0, s * 0.06, 0),
					tone[3],
					true
				)
			end
			local lamp = (veil.Parent :: Instance):FindFirstChild("Lantern") :: Part
			lamp.Shape = Enum.PartType.Block
			lamp.Size = V3(1.1, 1.6, 1.1)
			lamp.CFrame = sill * CFrame.new(0, 14.6, -2.4)
			block(out, "Cage", V3(2, 0.5, 2), lamp.CFrame * CFrame.new(0, 1.05, 0), tone[3])
			block(out, "Chain", V3(0.3, 2.6, 0.3), lamp.CFrame * CFrame.new(0, 2.4, 0), tone[3])
		end
		drop(place, { "Jamb", "Lintel" })
		local out = art(place)
		for id, tone in tones do
			local site = place:FindFirstChild(id) :: Instance
			local set = Kit.model(out, id)
			local veil = site:FindFirstChild("Portal", true) :: BasePart
			frame(set, veil, tone)
			local both = { site }
			local hall = place:FindFirstChild(id .. "Hall")
			if hall then
				table.insert(both, hall)
			else -- the freestanding gate: its slab becomes a crag
				local rock = (site:FindFirstChild("Monolith", true) :: BasePart).CFrame * CFrame.new(0, -15, 0)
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
				tint(m, { "Step", "Stairs", "TabletPlinth", "Brazier", "Column" }, tone[2], true)
				tint(m, { "Monolith", "Ceiling" }, tone[3])
				tint(m, { "WallN", "WallE", "WallS", "WallW", "HallScreen", "Altar" }, tone[1], true)
				tint(m, { "HallScreenCap" }, tone[3])
				tint(m, { "Floor" }, tone[2]:Lerp(tone[3], 0.35), true)
				tint(m, { "Tablet" }, IVORY[2])
				tint(m, { "Inlay", "AltarInlay", "Runner" }, accents[id])
			end
			if hall then
				local arrive = hall:FindFirstChild("Doorway", true) :: BasePart
				frame(set, arrive, tone)
				-- ribs from column to column, and a tall niche behind the altar
				local mid = CFrame.new(veil.CFrame.Position.X, -900, arrive.CFrame.Position.Z + 0.6 - 26)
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
				for _, s in { -1, 1 } do
					local cloth = mid * CFrame.new(s * 8.4, 21.4, -8.6)
					block(set, "Banner", V3(3.4, 9, 0.3), cloth * CFrame.new(0, -4.5, 0), accents[id])
					fang(set, "BannerTip", cloth * CFrame.new(0, -9, 0) * DOWN, V3(3.4, 3, 0.3), accents[id])
				end
				local niche = mid * CFrame.new(0, 0, -28.2)
				block(set, "Niche", V3(11, 17, 1), niche * CFrame.new(0, 8.5, 0), accents[id]:Lerp(tone[3], 0.35))
				for _, s in { -1, 1 } do
					local half = niche * CFrame.new(s * 2.75, 20.5, 0) * CFrame.Angles(0, -s * math.pi / 2, 0)
					wedge(set, "NichePeak", V3(1, 7, 5.5), half, accents[id]:Lerp(tone[3], 0.35))
					block(
						set,
						"NichePier",
						V3(3, 20, 2.4),
						niche * CFrame.new(s * 7.2, 10, 0.4) * CFrame.Angles(0, 0, s * -0.03),
						tone[2],
						true
					)
					fang(
						set,
						"NichePier",
						niche * CFrame.new(s * 7, 19.9, 0.4) * CFrame.Angles(0, if s < 0 then 0 else math.pi / 2, 0),
						V3(2.6, 5, 2.6),
						tone[1]
					)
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
