--!strict
-- Turns the drawn weapons (Shared.WeaponStyles) and their clips (Shared.StyleClips) into the same data bare
-- hands have: DATA goes into Weapons.DATA, SETS into WeaponAnims.SETS. All numbers come from the tier and the reach,
-- so a new weapon is one row in WeaponStyles.
local WeaponStyles = require(script.Parent.WeaponStyles)
local StyleClips = require(script.Parent.StyleClips) :: any
local MoveAnims = require(script.Parent.MoveAnims)

local StyleMoves = { DATA = {} :: { [string]: any }, SETS = {} :: { [string]: any } }

-- Attacks that move the whole body, from real sword animation (Shared.SwordClips). Seconds are read off the clips: the
-- trail is where the blade is fast, the hit is where it passes in front.
local BODY: { [string]: { stance: string, moves: { [string]: any } } } = {
	Sword = {
		stance = "swordIdle",
		moves = {
			cutA = { body = "swordCutA", trail = { 0.2, 0.32 }, hit = 0.24, gap = 0.44, step = 3, power = 1 },
			cutB = { body = "swordCutB", trail = { 0.2, 0.34 }, hit = 0.25, gap = 0.48, step = 3, power = 1 },
			over = { body = "swordOver", trail = { 0.46, 0.62 }, hit = 0.53, gap = 0.72, step = 3, power = 1.1 },
			dash = { body = "swordDash", trail = { 0.25, 0.38 }, hit = 0.32, gap = 0.58, step = 8, power = 1.1 },
			slam = {
				body = "swordSlam",
				trail = { 0.6, 0.74 },
				hit = 0.68,
				gap = 0.94,
				step = 5,
				power = 1.77,
				shape = "round",
				slam = true,
			},
			-- the stab that throws the soul out of the body, the blade torn free, which pulls it back in, then the cut
			-- with the full blade
			drain = {
				body = "swordDrain",
				trail = { 0.14, 0.28 },
				hit = 0.26,
				rip = 0.9,
				more = { { 1.27, 1.38, 1.32 } },
				gap = 1.6,
				done = 1.7,
				step = 4,
				power = 1.2,
				shape = "thrust",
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

for id, style in WeaponStyles.DATA do
	local kind = StyleClips[style.kind]
	local body = BODY[style.kind]
	local dps = WeaponStyles.dps(style.tier)
	local band = WeaponStyles.band(style.tier)
	local combo, boxes, strokes = {}, {}, {}
	local gaps, hitAt, damage, hitstop, shake = {}, {}, {}, {}, {}
	local count = #style.moves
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
		combo[step], boxes[step], hitAt[step] = clip, box(clip.shape, style.reach), clip.hit
		if #extra > 0 then
			strokes[step] = extra
		end
		if not last then
			gaps[step] = clip.gap
		end
		damage[step] = math.max(math.round(dps * clip.gap * clip.power / blows), 1)
		-- the last hit stops the time once, on its last blow
		local stop = if last or clip.slam then 0.08 + 0.015 * band else (0.03 + 0.01 * band) / blows
		hitstop[step] = math.min(stop, 0.15)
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
		damage = damage,
		box = boxes[1],
		boxes = boxes,
		push = 40 + 3 * style.tier,
		hitstop = hitstop,
		shake = shake,
		finale = true,
	}
	StyleMoves.SETS[id] = {
		hold = kind.hold,
		block = kind.block,
		combo = combo,
		summon = if band == 4 then kind.moves.summon else nil,
		draw = kind.moves.draw,
		away = kind.moves.away,
		length = style.reach,
		stance = if body then body.stance else nil,
	}
end

return StyleMoves
