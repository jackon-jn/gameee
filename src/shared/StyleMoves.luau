--!strict
-- Turns the drawn weapons (Shared.WeaponStyles) and their clips (Shared.StyleClips) into the same data bare
-- hands have: DATA goes into Weapons.DATA, SETS into WeaponAnims.SETS. All numbers come from the tier and the reach,
-- so a new weapon is one row in WeaponStyles.
local WeaponStyles = require(script.Parent.WeaponStyles)
local StyleClips = require(script.Parent.StyleClips) :: any
local MoveAnims = require(script.Parent.MoveAnims)
local WeaponPacks = require(script.Parent.WeaponPacks)

local StyleMoves = { DATA = {} :: { [string]: any }, SETS = {} :: { [string]: any } }

-- Attacks that move the whole body, from real sword animation (Shared.SwordClips). Seconds are read off the clips: the
-- trail is where the blade is fast, the hit is where it passes in front.
local BODY: { [string]: { stance: string, block: string, moves: { [string]: any } } } = {
	Sword = {
		stance = "swordIdle",
		block = "swordBlock",
		moves = {
			rise = { body = "swordRise", trail = { 0.26, 0.35 }, hit = 0.31, gap = 0.5, step = 4, power = 1 },
			turn = { body = "swordTurn", trail = { 0.32, 0.42 }, hit = 0.365, gap = 0.58, step = 4, power = 1 },
			leap = { body = "swordLeap", trail = { 0.42, 0.55 }, hit = 0.49, gap = 0.66, step = 4, power = 1.1 },
			slide = { body = "swordSlide", trail = { 0.45, 0.55 }, hit = 0.49, gap = 0.78, step = 9, power = 1.1 },
			flip = {
				body = "swordFlip",
				trail = { 0.58, 0.69 },
				hit = 0.64,
				gap = 0.94,
				step = 5,
				power = 1.77,
				slam = true,
			},
			-- the stab that throws the soul out of the body, a long pull on it while the enemy hangs on the blade, the
			-- blade torn free, which snaps it back in, then the cut with the full blade
			drain = {
				body = "swordDrain",
				trail = { 0.12, 0.29 },
				hit = 0.26,
				rip = 1.77,
				more = { { 2.22, 2.34, 2.29 } },
				gap = 2.47,
				done = 2.62,
				step = 4,
				power = 0.78,
				shape = "thrust",
			},
		},
	},
	-- real staff motion: long sweeps that change sides, the staff turning in the hands between them
	Staff = {
		stance = "staffIdle",
		block = "staffBlock",
		moves = {
			sweep = { body = "staffSweep", trail = { 0.25, 0.45 }, hit = 0.38, gap = 0.56, step = 4, power = 1 },
			back = { body = "staffBack", trail = { 0.18, 0.36 }, hit = 0.32, gap = 0.46, step = 3, power = 1 },
			twirl = {
				body = "staffTwirl",
				trail = { 0.05, 0.35 },
				hit = 0.2,
				more = { { 0.5, 0.65, 0.57 } },
				gap = 0.68,
				step = 4,
				power = 1.1,
				shape = "round",
			},
			thrust = {
				body = "staffThrust",
				trail = { 0.15, 0.3 },
				hit = 0.27,
				gap = 0.52,
				step = 6,
				power = 1.1,
				shape = "thrust",
			},
			wheel = { body = "staffWheel", trail = { 0.4, 0.65 }, hit = 0.55, gap = 0.72, step = 5, power = 1.3 },
			slam = {
				body = "staffSlam",
				trail = { 0.45, 0.7 },
				hit = 0.62,
				gap = 1.05,
				done = 1.2,
				step = 5,
				power = 1.3,
				slam = true,
			},
		},
	},
}

-- Hit box of one clip: a thrust is long and narrow, a round one circles the body, a cut covers the front.
local function box(shape: string, reach: number): { number }
	if shape == "thrust" then
		return { 4.5, 6, reach + 5.5, (reach + 5.5) / 2 }
	elseif shape == "round" then
		return { 2 * (reach + 2), 7, 2 * (reach + 2), 1 }
	end
	return { reach + 3.5, 7, reach + 3.5, (reach + 3.5) / 2 + 0.3 }
end

local RANGED = 0.8 -- share of a blade's damage: who fights from afar is struck less

-- What a blow of a ranged weapon throws: a thrust flies faster, a slam bursts, the last one is a giant spear:
-- fast, and a near miss counts, so that a step aside does not save anyone from its storm.
local function shotOf(clip: any, last: boolean): any
	local shot = {
		speed = if last then 260 elseif clip.shape == "thrust" then 190 else 150,
		range = 120,
		radius = if last then 8 else 1.3,
		size = if last then 3 elseif clip.slam then 2 else 1.6,
		blast = if last then 12 elseif clip.slam then 5 else nil,
	}
	for key, value in clip.shot or {} do -- what a clip says itself
		shot[key] = value
	end
	return shot
end

for id, style in WeaponStyles.DATA do
	local pack = WeaponPacks[id]
	local kind = if pack then pack.clips else StyleClips[style.kind]
	local body = if pack then pack.body else BODY[style.kind]
	local dps = WeaponStyles.dps(style.tier)
	local band = WeaponStyles.band(style.tier)
	local combo, boxes, strokes = {}, {}, {}
	local gaps, hitAt, damage, hitstop, shake = {}, {}, {}, {}, {}
	local count = #style.moves
	local shots: { any }? = if style.ranged then {} else nil
	for step, name in style.moves do
		local clip = if body then body.moves[name] else nil
		if clip then
			local length = MoveAnims.length(clip.body)
			clip.shape = clip.shape or "cut"
			clip.keys = { { 0, table.unpack(kind.hold.idle) }, { length, table.unpack(kind.hold.idle) } }
		else
			clip = assert(kind.moves[name], `{id}: {style.kind} has no clip {name}`)
		end
		local extra = { clip.rip }
		for _, more in clip.more or {} do
			table.insert(extra, more[3])
		end
		local blows, last = #extra + 1, step == count
		combo[step], boxes[step], hitAt[step] = clip, clip.box or box(clip.shape, style.reach), clip.hit
		if #extra > 0 then
			strokes[step] = extra
		end
		if not last then
			gaps[step] = clip.gap
		end
		damage[step] = math.max(math.round(dps * clip.gap * clip.power * (if shots then RANGED else 1) / blows), 1)
		if shots then
			shots[step] = shotOf(clip, last)
		end
		-- the last hit stops the time once, on its last blow, and longest
		hitstop[step] = if last
			then 0.07
			elseif clip.slam then 0.06
			else math.clamp((0.03 + 0.01 * band) / blows, 0.04, 0.06)
		shake[step] = if last then 0.2 + 0.05 * style.tier elseif clip.slam then 0.2 else 0
	end
	local final = combo[count]
	StyleMoves.DATA[id] = {
		hits = count,
		gaps = gaps,
		endLag = final.done,
		reset = math.max(table.unpack(gaps)) + 0.6,
		hitAt = hitAt,
		strokes = strokes,
		shots = shots,
		damage = damage,
		box = boxes[1],
		boxes = boxes,
		push = 40 + 3 * style.tier,
		pull = style.pull,
		hitstop = hitstop,
		shake = shake,
		finale = true,
	}
	StyleMoves.SETS[id] = {
		hold = kind.hold,
		block = if body then body.block else nil,
		combo = combo,
		summon = if band == 4 then kind.moves.summon else nil,
		draw = kind.moves.draw,
		away = kind.moves.away,
		length = style.reach,
		stance = if body then body.stance else nil,
	}
end

return StyleMoves
