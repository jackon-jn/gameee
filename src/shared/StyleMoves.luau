--!strict
-- Turns the recipe-tree weapons (Shared.WeaponStyles) and their clips (Shared.StyleClips) into the same data the base
-- weapons have: DATA goes into Weapons.DATA, SETS into WeaponAnims.SETS. All numbers come from the tier and the reach,
-- so a new weapon is one row in WeaponStyles.
local WeaponStyles = require(script.Parent.WeaponStyles)
local StyleClips = require(script.Parent.StyleClips) :: any

local RANGED = {
	Staff = { range = 50, cone = 30, speed = 75 },
	Bow = { range = 60, cone = 25, speed = 120 },
	Book = { range = 40, cone = 30, speed = 60 },
}

-- Weapons worn or held in the left hand (WeaponAnims.Set)
local HANDS: { [string]: any } = {
	Daggers = { leftWrist = 60 },
	Gauntlets = { wrist = 90, leftWrist = 90 },
	Bow = { leftWrist = 0, leftOnly = true },
}

local StyleMoves = { DATA = {} :: { [string]: any }, SETS = {} :: { [string]: any } }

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
	local dps = WeaponStyles.dps(style.tier)
	local band = WeaponStyles.band(style.tier)
	local combo, boxes, strokes = {}, {}, {}
	local gaps, hitAt, damage, hitstop, shake = {}, {}, {}, {}, {}
	local count = #style.moves
	for step, name in style.moves do
		local clip = assert(kind.moves[name], `{id}: {style.kind} has no clip {name}`)
		local extra = {}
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
		hitstop[step] = math.min((if last then 0.08 + 0.015 * band else 0.03 + 0.01 * band) / blows, 0.15)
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
		ranged = RANGED[style.kind],
	}
	local hands = HANDS[style.kind] or {}
	StyleMoves.SETS[id] = {
		hold = kind.hold,
		block = kind.block,
		combo = combo,
		summon = if band == 4 then kind.moves.summon else nil,
		length = style.reach,
		wrist = hands.wrist,
		leftWrist = hands.leftWrist,
		leftOnly = hands.leftOnly,
	}
end

return StyleMoves
