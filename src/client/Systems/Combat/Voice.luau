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

type Body = { swing: string, heavy: string, hit: string, heavyHit: string, pitch: number }
local BLADE: Body =
	{ swing = "blade_swing", heavy = "blade_heavy", hit = "blade_hit", heavyHit = "heavy_hit", pitch = 1 }
local BODY: { [string]: Body } = {
	Daggers = { swing = "blade_swing", heavy = "blade_swing", hit = "blade_hit", heavyHit = "blade_hit", pitch = 1.3 },
	Gauntlets = { swing = "punch_swing", heavy = "whoosh_light", hit = "punch", heavyHit = "hit_heavy", pitch = 1 },
	Axe = { swing = "blade_heavy", heavy = "whoosh_heavy", hit = "blade_hit", heavyHit = "heavy_hit", pitch = 0.88 },
	Scythe = { swing = "blade_heavy", heavy = "blade_heavy", hit = "blade_hit", heavyHit = "heavy_hit", pitch = 1.08 },
	Spear = { swing = "whoosh_light", heavy = "blade_heavy", hit = "blade_hit", heavyHit = "heavy_hit", pitch = 1.1 },
	Warhammer = {
		swing = "whoosh_heavy",
		heavy = "whoosh_heavy",
		hit = "heavy_hit",
		heavyHit = "hit_heavy",
		pitch = 0.85,
	},
	Staff = { swing = "whoosh_light", heavy = "whoosh_heavy", hit = "heavy_hit", heavyHit = "heavy_hit", pitch = 1.05 },
	Katana = { swing = "blade_swing", heavy = "blade_heavy", hit = "blade_hit", heavyHit = "blade_hit", pitch = 1.15 },
	Bow = { swing = "whoosh_light", heavy = "whoosh_light", hit = "arrow_hit", heavyHit = "arrow_hit", pitch = 1.3 },
	Book = { swing = "page", heavy = "page", hit = "chime", heavyHit = "chime", pitch = 1 },
	Greatsword = {
		swing = "blade_heavy",
		heavy = "whoosh_heavy",
		hit = "heavy_hit",
		heavyHit = "hit_heavy",
		pitch = 0.82,
	},
}

-- By slash pattern: what is heard with a swing, a hit and the power.
type Element = { swing: string, hit: string, burst: string }
local ELEMENT: { [string]: Element } = {
	flame = { swing = "fire_whoosh", hit = "fire_explosion_small", burst = "fire_sheet" },
	bolt = { swing = "zap", hit = "zap", burst = "zap" },
	wave = { swing = "splash", hit = "splash", burst = "surf" },
	wind = { swing = "whoosh_light", hit = "whoosh_light", burst = "whoosh_heavy" },
	moon = { swing = "chime", hit = "chime", burst = "gong" },
	shard = { swing = "sparkle", hit = "sparkle", burst = "sparkle" },
	thread = { swing = "sparkle", hit = "chime", burst = "chime" },
	rainbow = { swing = "chime", hit = "sparkle", burst = "gong" },
}
local LOUD = { 0.25, 0.4, 0.55, 0.75 } -- the element, by tier band
local LEGEND = "samjogo"
local LEGEND_GAP = 9 -- seconds between two plays of the long sunrise music
local sunrise = -math.huge

local function voiceOf(id: string): (Body, Element, number)
	local style = WeaponStyles.DATA[id]
	return BODY[style.kind] or BLADE, ELEMENT[style.pattern], WeaponStyles.band(style.tier)
end

local function music(at: Vector3, volume: number)
	if os.clock() - sunrise > LEGEND_GAP then
		sunrise = os.clock()
		Kit.play("legend", at, { volume = volume })
	end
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
			if last and band >= 3 then
				Kit.play("bass_boom", root, { volume = 0.12 * band * volume, pitch = 1.1 })
			end
			if last and id == LEGEND then
				Kit.play("crow", root, { volume = volume })
				Kit.play("fire_sheet", root, { volume = 0.6 * volume, pitch = 1.2 })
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

-- A power going off ("Burst"), or one of its strikes ("Bolt", "Link").
function Voice.power(id: string, kind: string, at: Vector3)
	local _, element, band = voiceOf(id)
	if kind ~= "Burst" then
		Kit.play(element.hit, at, { volume = 0.35 + band * 0.08, pitch = 1.15 })
		if id == LEGEND and kind == "Bolt" then
			Kit.play("crow", at, { volume = 0.7, pitch = 1.1 })
		end
		return
	end
	Kit.play(element.burst, at, { volume = 0.6 + band * 0.1 })
	Kit.play("bass_boom", at, { volume = 0.3 + band * 0.12, pitch = 1.15 - band * 0.06 })
	if WeaponPowers.DATA[id].burst.heal then
		Kit.play("sparkle", at)
	end
	if id == LEGEND then
		music(at, 1)
		task.delay(0.9, function() -- the sun is up (SUN_RISE on the server)
			Kit.play("fire_explosion_big", at, { volume = 0.8 })
			Kit.play("gong", at, { volume = 0.8, pitch = 0.85 })
		end)
	end
end

-- The weapon is drawn for the first time.
function Voice.reveal(id: string, at: Vector3)
	local _, element, band = voiceOf(id)
	Kit.play("charge_up", at, { volume = 0.25 + band * 0.06, pitch = 1.3 - band * 0.08 })
	Kit.play("chime", at)
	if band >= 2 then
		Kit.play(element.burst, at, { volume = 0.2 + band * 0.1 })
	end
	if id == LEGEND then
		music(at, 0.8)
	end
end

return Voice
