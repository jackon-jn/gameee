--!strict
-- The sounds of the recipe-tree weapons (Shared.WeaponStyles): every sound is the weapon's body (steel, fist, bow) with
-- its element on top (fire, lightning, water), and the element gets louder and richer with the tier. Local only.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local WeaponPowers = require(ReplicatedStorage.Shared.WeaponPowers)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local Kit = require(script.Parent.Parent.Parent.FireballFx.Kit)

local Voice = {}

-- the legendaries, each with a voice of its own
local CROW, GIANT, ONI, SNAKE, MONKEY, TWINS = "samjogo", "pangu", "doji", "quetz", "wukong", "moye"

type Body = {
	swing: string,
	heavy: string,
	hit: string,
	heavyHit: string,
	pitch: number,
	extra: string?, -- a second layer under every swing: the ring of steel, a cast
}
local function voice(swing: string, heavy: string, hit: string, heavyHit: string, pitch: number, extra: string?): Body
	return { swing = swing, heavy = heavy, hit = hit, heavyHit = heavyHit, pitch = pitch, extra = extra }
end
local BLADE = voice("sword_swish", "blade_heavy", "steel_hit", "steel_hit", 1, "steel_ring")
-- No steel in the voice of a legendary. The crow of the sun: air, fire and weight, and the wings of its crow.
local SUN = voice("whoosh_light", "whoosh_heavy", "heavy_hit", "hit_heavy", 0.95)
-- The giant who split the world: slow air and the weight of the ground.
local EARTH = voice("whoosh_heavy", "whoosh_heavy", "heavy_hit", "hit_heavy", 0.8)
-- The cut nobody hears: thin air, then the demon's weight.
local HUSH = voice("whoosh_light", "thin_swish", "blade_hit", "hit_heavy", 0.9)
-- The feathered serpent: wind in feathers, and the weight of its body.
local WIND = voice("whoosh_light", "whoosh_heavy", "cast_hit", "hit_heavy", 0.85)
-- The staff that weighs as much as the sea floor, in the hands of someone very quick.
local TOWER = voice("whoosh_light", "whoosh_heavy", "heavy_hit", "hit_heavy", 1.05)
-- The two swords in the river: quick air, and the water they leapt into.
local RIVER = voice("whoosh_light", "whoosh_heavy", "blade_hit", "hit_heavy", 1.15, "splash")
local LEGENDS: { [string]: Body } =
	{ [CROW] = SUN, [GIANT] = EARTH, [ONI] = HUSH, [SNAKE] = WIND, [MONKEY] = TOWER, [TWINS] = RIVER }
local BODY: { [string]: Body } = {
	Sword = BLADE,
	Daggers = voice("thin_swish", "thin_swish", "blade_hit", "steel_hit", 1.25, "steel_ring"),
	Katana = voice("thin_swish", "sword_swish", "steel_hit", "steel_hit", 1.1, "steel_ring"),
	Greatsword = voice("whoosh_heavy", "whoosh_heavy", "heavy_hit", "hit_heavy", 0.85, "steel_ring"),
	Axe = voice("blade_heavy", "whoosh_heavy", "heavy_hit", "hit_heavy", 0.95),
	Scythe = voice("sword_swish", "blade_heavy", "steel_hit", "heavy_hit", 0.85, "steel_ring"),
	Spear = voice("whoosh_light", "sword_swish", "blade_hit", "steel_hit", 1.1, "thin_swish"),
	Warhammer = voice("whoosh_heavy", "whoosh_heavy", "heavy_hit", "hit_heavy", 0.75),
	Gauntlets = voice("punch_swing", "whoosh_light", "punch", "hit_heavy", 1),
	Staff = voice("cast", "cast", "cast_hit", "cast_hit", 1, "glow"),
	Book = voice("page", "page", "glow", "cast_hit", 1, "cast"),
	Bow = voice("arrow_out", "arrow_out", "arrow_hit", "arrow_hit", 1.1, "thin_swish"),
}

-- By slash pattern: what is heard with a swing, a hit and the power.
type Element = { swing: string, hit: string, burst: string }
local ELEMENT: { [string]: Element } = {
	flame = { swing = "fire_whoosh", hit = "fire_explosion_small", burst = "fire_sheet" },
	bolt = { swing = "zap", hit = "zap", burst = "zap" },
	wave = { swing = "splash", hit = "splash", burst = "surf" },
	wind = { swing = "whoosh_light", hit = "whoosh_light", burst = "whoosh_heavy" },
	moon = { swing = "glow", hit = "glow", burst = "gong" },
	shard = { swing = "sparkle", hit = "sparkle", burst = "sparkle" },
	thread = { swing = "sparkle", hit = "glow", burst = "shine_pass" },
	rainbow = { swing = "glow", hit = "sparkle", burst = "gong" },
	steel = { swing = "whoosh_light", hit = "blade_hit", burst = "blade_heavy" },
}
local LOUD = { 0.25, 0.4, 0.55, 0.75 } -- the element, by tier band
local CUTS_BREAK = 0.9 -- seconds until the hanging cuts of its power break (server: CUTS_BREAK)

local function voiceOf(id: string): (Body, Element, number)
	local style = WeaponStyles.DATA[id]
	return LEGENDS[id] or BODY[style.kind] or BLADE, ELEMENT[style.pattern], WeaponStyles.band(style.tier)
end

-- Great wings beating away.
local function wings(at: any, beats: number, volume: number)
	for i = 1, beats do
		local fade = 1 - (i - 1) * 0.28
		task.delay(0.12 + 0.4 * (i - 1), Kit.play, "whoosh_heavy", at, { volume = volume * fade, pitch = 0.6 })
	end
end

-- The ground gives way: a crack, then the weight of it going down.
local function quake(at: any, volume: number)
	Kit.play("hit_heavy", at, { volume = volume, pitch = 0.6 })
	Kit.play("bass_boom", at, { volume = 0.9 * volume, pitch = 0.7 })
	task.delay(0.14, Kit.play, "bass_boom", at, { volume = 0.55 * volume, pitch = 0.55 })
end

-- The demon's jaws: two rows of teeth and the weight behind them.
local function jaws(at: any, volume: number)
	Kit.play("whoosh_heavy", at, { volume = 0.8 * volume, pitch = 0.5 })
	task.delay(0.16, Kit.play, "hit_heavy", at, { volume = volume, pitch = 0.55 })
	task.delay(0.16, Kit.play, "bass_boom", at, { volume = 0.8 * volume, pitch = 0.6 })
end

-- One attack: every stroke of its clip is heard when that blade moves; the last stroke of a heavy one is the loud one.
function Voice.swing(id: string, root: BasePart, clip: WeaponAnims.Clip, heavy: boolean, volume: number)
	local body, element, band = voiceOf(id)
	local strokes = SlashPath.strokes(clip)
	for i, stroke in strokes do
		local last = heavy and i == #strokes
		task.delay(math.max(stroke.from - 0.04, 0), function()
			if not root.Parent then
				return
			end
			local pitch = body.pitch * (1 + (i - 1) * 0.06)
			Kit.play(if last then body.heavy else body.swing, root, { volume = volume, pitch = pitch })
			if last or i == 1 then
				local loud = LOUD[band] * volume * (if last then 1 else 0.6)
				Kit.play(element.swing, root, { volume = loud, pitch = pitch })
			end
			if body.extra and (last or i == 1) then
				Kit.play(body.extra, root, { volume = volume * (if last then 1 else 0.55), pitch = pitch })
			end
			if last and band >= 2 and not LEGENDS[id] then
				Kit.play("shine_pass", root, { volume = 0.25 * band * volume, pitch = pitch })
			end
			if last and band >= 3 then
				Kit.play("bass_boom", root, { volume = 0.12 * band * volume, pitch = 1.1 })
			end
			if last and id == GIANT then
				quake(root, 0.6 * volume)
			elseif last and id == ONI then
				Kit.play("bass_boom", root, { volume = 0.45 * volume, pitch = 0.9 })
			elseif last and id == TWINS then
				Kit.play("surf", root, { volume = 0.6 * volume, pitch = 1.1 })
				task.delay(0.15, jaws, root, 0.6 * volume)
			elseif last and id == MONKEY then
				quake(root, 0.7 * volume)
			elseif last and id == SNAKE then
				wings(root, 2, 0.7 * volume)
				task.delay(0.3, jaws, root, 0.6 * volume)
			elseif last and id == CROW then
				Kit.play("fire_ignite", root, { volume = 0.5 * volume, pitch = 0.9 })
				wings(root, 3, 0.7 * volume)
			end
		end)
	end
end

function Voice.hit(id: string, at: Vector3, heavy: boolean)
	local body, element, band = voiceOf(id)
	Kit.play(if heavy then body.heavyHit else body.hit, at, { pitch = body.pitch })
	Kit.play(element.hit, at, { volume = LOUD[band] * (if heavy then 1 else 0.6) })
	if heavy and band >= 3 then
		Kit.play("bass_boom", at, { volume = 0.15 * band })
	end
end

-- The powers of the remade weapons (Client.WeaponFx.Shows), by kind of Combat.Cast. Times match what is seen.
local POWER: { [string]: { [string]: (Vector3) -> () } } = {
	dyrnwyn = {
		Burst = function(at)
			Kit.play("blade_heavy", at, { volume = 0.9, pitch = 0.85 })
			task.delay(0.1, Kit.play, "heavy_hit", at, { volume = 0.9, pitch = 0.8 })
		end,
	},
	yuki = {
		Burst = function(at)
			Kit.play("thin_swish", at, { volume = 1, pitch = 1.25 })
			local land = WeaponPowers.DATA.yuki.burst.land or 0
			task.delay(land, Kit.play, "sword_swish", at, { volume = 0.9, pitch = 0.8 })
			task.delay(land, Kit.play, "blade_hit", at, { volume = 0.8, pitch = 0.9 })
		end,
	},
	vasilisa = {
		Burst = function(at)
			Kit.play("fire_ignite", at, { volume = 0.8, pitch = 1.1 })
		end,
		Link = function(at)
			Kit.play("whoosh_light", at, { volume = 0.5, pitch = 1.2 })
			task.delay(WeaponPowers.HUNT_TIME, Kit.play, "fire_explosion_small", at, { volume = 0.6, pitch = 1.2 })
		end,
	},
	noon = {
		Bolt = function(at)
			local land = WeaponPowers.DATA.noon.burst.land or 0
			Kit.play("glow", at, { volume = 0.7, pitch = 1.3 })
			task.delay(land, Kit.play, "bass_boom", at, { volume = 0.9, pitch = 0.8 })
			task.delay(land, Kit.play, "fire_sheet", at, { volume = 0.9, pitch = 1 })
		end,
	},
	baize = {
		Burst = function(at)
			local time = WeaponPowers.BACK_TIME
			for i = 0, 3 do
				task.delay(0.05 * i, Kit.play, "page", at, { volume = 0.7, pitch = 1 + 0.1 * i })
			end
			Kit.play("whoosh_light", at, { volume = 0.7, pitch = 1.1 })
			task.delay(time, Kit.play, "whoosh_light", at, { volume = 0.7, pitch = 0.9 })
			task.delay(time * 2 - 0.05, Kit.play, "page", at, { volume = 0.9, pitch = 0.85 })
		end,
	},
}

-- A power going off ("Burst"), or one of its strikes ("Bolt", "Link").
function Voice.power(id: string, kind: string, at: Vector3)
	local _, element, band = voiceOf(id)
	local own = POWER[id]
	if own then
		if own[kind] then
			own[kind](at)
		end
		return
	end
	if kind ~= "Burst" then
		Kit.play(element.hit, at, { volume = 0.35 + band * 0.08, pitch = 1.15 })
		return
	end
	if id == GIANT then
		-- the egg closes in silence, the axe comes down through it, and the two halves move apart
		Kit.play("melt_away", at, { volume = 0.7, pitch = 0.7 })
		task.delay(0.45, Kit.play, "whoosh_heavy", at, { volume = 0.9, pitch = 0.55 })
		task.delay(CUTS_BREAK, function()
			quake(at, 1.1)
			Kit.play("glow", at, { volume = 0.9, pitch = 0.7 })
			task.delay(0.12, Kit.play, "whoosh_heavy", at, { volume = 0.8, pitch = 0.5 })
		end)
		return
	end
	if id == ONI then
		-- quiet, one thin cut, quiet again, and the head comes down
		Kit.play("melt_away", at, { volume = 0.6, pitch = 0.8 })
		local land = WeaponPowers.DATA[ONI].burst.land or CUTS_BREAK
		task.delay(0.3, Kit.play, "thin_swish", at, { volume = 1, pitch = 0.8 })
		task.delay(0.32, Kit.play, "whoosh_light", at, { volume = 0.7, pitch = 0.7 })
		task.delay(land - 0.7, Kit.play, "bass_boom", at, { volume = 0.5, pitch = 0.6 }) -- it rises
		task.delay(land, jaws, at, 1.1)
		task.delay(land + 0.35, Kit.play, "bass_boom", at, { volume = 0.7, pitch = 0.5 }) -- it swallows
		return
	end
	if id == TWINS then
		-- one passes, then the other, closer each time, and their jaws meet
		Kit.play("surf", at, { volume = 0.8, pitch = 0.9 })
		for i = 0, 3 do
			task.delay(
				0.1 + 0.18 * i,
				Kit.play,
				"whoosh_heavy",
				at,
				{ volume = 0.5 + 0.1 * i, pitch = 0.8 + 0.12 * (i % 2) }
			)
		end
		task.delay(CUTS_BREAK, jaws, at, 1.1)
		return
	end
	if id == MONKEY then
		-- pillar after pillar, each lower, then the great one
		for i = 0, 4 do
			task.delay(0.2 + 0.12 * i, Kit.play, "heavy_hit", at, { volume = 0.5 + 0.06 * i, pitch = 1.1 - 0.08 * i })
		end
		task.delay(0.65, Kit.play, "whoosh_heavy", at, { volume = 0.9, pitch = 0.6 })
		task.delay(CUTS_BREAK, quake, at, 1.1)
		return
	end
	if id == SNAKE then
		-- wind turning lower and lower, feathers in it, and the jaws shut
		for i = 0, 2 do
			task.delay(0.22 * i, Kit.play, "whoosh_heavy", at, { volume = 0.6 + 0.12 * i, pitch = 1 - 0.15 * i })
		end
		wings(at, 4, 0.8)
		task.delay(CUTS_BREAK, jaws, at, 1.1)
		return
	end
	if id == CROW then
		-- a breath in, the cuts rush past faster and faster, then dawn breaks and the crow beats its wings
		Kit.play("fire_ignite", at, { volume = 0.8, pitch = 0.8 })
		for i = 1, 6 do
			local pitch = 1 + 0.07 * i
			task.delay(0.1 + 0.085 * i, Kit.play, "whoosh_light", at, { volume = 0.5 + 0.06 * i, pitch = pitch })
		end
		task.delay(CUTS_BREAK, function()
			Kit.play("hit_heavy", at, { volume = 1.1, pitch = 0.7 })
			Kit.play("bass_boom", at, { volume = 0.9, pitch = 0.85 })
			Kit.play("fire_explosion_big", at, { volume = 0.8, pitch = 0.85 })
			Kit.play("fire_sheet", at, { volume = 0.7, pitch = 0.8 })
			wings(at, 3, 1)
		end)
		return
	end
	Kit.play(element.burst, at, { volume = 0.6 + band * 0.1 })
	Kit.play("bass_boom", at, { volume = 0.3 + band * 0.12, pitch = 1.15 - band * 0.06 })
	if WeaponPowers.DATA[id].burst.heal then
		Kit.play("sparkle", at)
	end
end

-- The weapon goes to the back (`away`) or returns to the hand.
function Voice.stow(id: string, root: BasePart, away: boolean)
	local style = WeaponStyles.DATA[id]
	if away then
		Kit.play("melt_away", root, { volume = 0.6 })
		return
	end
	local caster = style.kind == "Staff" or style.kind == "Book"
	if id == GIANT then
		Kit.play("whoosh_heavy", root, { volume = 0.6, pitch = 0.8 })
		Kit.play("glow", root, { volume = 0.6, pitch = 0.8 })
	elseif id == ONI then
		Kit.play("whoosh_light", root, { volume = 0.7, pitch = 0.8 })
	elseif id == TWINS then
		Kit.play("splash", root, { volume = 0.5, pitch = 1.2 })
	elseif id == MONKEY then
		Kit.play("whoosh_light", root, { volume = 0.8, pitch = 1.1 })
	elseif id == SNAKE then
		wings(root, 1, 0.7)
	elseif id == CROW then
		Kit.play("fire_ignite", root, { volume = 0.6, pitch = 1.1 })
	else
		Kit.play(if caster then "glow" else "draw", root, { volume = 0.7 })
		Kit.play("glow", root, { volume = 0.5, pitch = 1.3 })
	end
end

-- The weapon is drawn for the first time.
function Voice.reveal(id: string, at: Vector3)
	local _, element, band = voiceOf(id)
	if id == GIANT then
		Kit.play("melt_away", at, { volume = 0.8, pitch = 0.7 })
		task.delay(0.6, Kit.play, "glow", at, { volume = 0.9, pitch = 0.7 })
		task.delay(0.6, Kit.play, "whoosh_heavy", at, { volume = 0.8, pitch = 0.5 })
		task.delay(1.35, quake, at, 0.7)
		return
	end
	if id == ONI then
		Kit.play("fire_ignite", at, { volume = 0.8, pitch = 0.6 })
		Kit.play("bass_boom", at, { volume = 0.5, pitch = 0.6 })
		task.delay(0.6, Kit.play, "whoosh_heavy", at, { volume = 0.7, pitch = 0.5 })
		task.delay(1.35, Kit.play, "thin_swish", at, { volume = 1, pitch = 0.8 })
		task.delay(1.4, Kit.play, "bass_boom", at, { volume = 0.6, pitch = 0.8 })
		return
	end
	if id == TWINS then
		Kit.play("whoosh_light", at, { volume = 0.8, pitch = 0.9 })
		task.delay(0.4, Kit.play, "surf", at, { volume = 0.7, pitch = 1 })
		task.delay(0.6, Kit.play, "whoosh_heavy", at, { volume = 0.8, pitch = 1 })
		task.delay(1.35, jaws, at, 0.6)
		return
	end
	if id == MONKEY then
		Kit.play("whoosh_light", at, { volume = 0.8, pitch = 0.9 })
		task.delay(0.6, Kit.play, "whoosh_heavy", at, { volume = 0.9, pitch = 0.8 })
		task.delay(1.35, quake, at, 0.7)
		return
	end
	if id == SNAKE then
		Kit.play("whoosh_light", at, { volume = 0.8, pitch = 0.7 })
		task.delay(0.35, wings, at, 4, 0.8)
		task.delay(1.35, Kit.play, "whoosh_heavy", at, { volume = 0.9, pitch = 0.7 })
		task.delay(1.35, Kit.play, "bass_boom", at, { volume = 0.7, pitch = 0.85 })
		return
	end
	if id == CROW then
		Kit.play("fire_ignite", at, { volume = 1, pitch = 0.8 })
		task.delay(0.5, Kit.play, "whoosh_heavy", at, { pitch = 0.7 })
		task.delay(0.5, Kit.play, "bass_boom", at, { volume = 0.8, pitch = 0.9 })
		task.delay(0.6, wings, at, 3, 0.8)
		return
	end
	Kit.play("charge_up", at, { volume = 0.25 + band * 0.06, pitch = 1.3 - band * 0.08 })
	Kit.play("glow", at)
	Kit.play("draw", at)
	if band >= 2 then
		Kit.play(element.burst, at, { volume = 0.2 + band * 0.1 })
	end
end

return Voice
