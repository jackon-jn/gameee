--!strict
-- The cuts of Constellation: a stab is a long blade of night sky that shoots past the shoulder and out through the
-- foe, a sweep draws a band of the same sky, and small stars stay hanging where it went.
local Sky = require(script.Parent.Sky)

local Cut = {}

type Speck = { piece: Sky.Piece, at: Vector3, size: number, late: number }

local function specks(host: Part, amount: number): { Speck }
	local list = {}
	for index = 1, amount do
		table.insert(list, {
			piece = Sky.piece(host, "star", if index % 3 == 0 then Sky.CYAN else nil),
			at = Vector3.zero,
			size = 0,
			late = math.huge,
		})
	end
	return list
end

-- small stars open one after another and go out
local function twinkle(list: { Speck }, t: number)
	for _, speck in list do
		local age = t - speck.late
		if age > 0 then
			local open = math.min(age / 0.05, 1)
			Sky.star(
				speck.piece,
				speck.at,
				speck.size * open * (1 - Sky.ease(age, 0.1, 0.42) * 0.7),
				Sky.ease(age, 0.12, 0.45)
			)
		end
	end
end

-- Two thinner blades run beside the big one: `side` and `high` in its widths, `late` a share of its way.
local BESIDE = { { side = 0.62, high = 0.3, late = 0.16 }, { side = -0.5, high = 0.42, late = 0.3 } }

-- A stab from `from` to `to` in the space of `body`, `seconds` long until the head arrives.
function Cut.stab(body: BasePart, from: Vector3, to: Vector3, seconds: number, wide: number, near: boolean)
	local host = Sky.host()
	local sky, main = Sky.piece(host, "veil", nil, true), Sky.piece(host, "lance")
	local thread = Sky.piece(host, "chain")
	local thin = {}
	for index in BESIDE do
		thin[index] = Sky.piece(host, "lance")
	end
	local small = specks(host, if near then 3 else 7)
	local share = if near then 0.4 else 1
	local least = if near then 0.35 else 0
	local across = CFrame.lookAt(from, to)
	local place = body.CFrame
	local shoot, life = seconds, seconds + 0.3
	Sky.run(life + 0.4, function(t)
		if body.Parent and t < shoot then
			place = body.CFrame -- it goes with the fighter until it strikes, then it stays in the air
		end
		local function on(s: number, side: number, high: number): Vector3
			return place:PointToWorldSpace(
				from:Lerp(to, s) + (across.RightVector * side + across.UpVector * high) * wide * share
			)
		end
		local head = 1 - (1 - math.clamp(t / shoot, 0, 1)) ^ 2
		local tail = Sky.ease(t, shoot * 0.9, life + 0.05) * 0.9
		local clear = math.max(least, Sky.ease(t, life - 0.16, life))
		local full = wide * share * math.min(head * 3, 1)
		Sky.line(main, on(tail, 0, 0), on(head, 0, 0), full * (1 - 0.55 * tail), clear)
		Sky.line(sky, on(tail * 0.8, 0, 0), on(head * 0.94, 0, 0), full * 1.7, 0.35 + 0.65 * Sky.ease(t, shoot, life))
		sky.beam.Width0 = 0 -- the sky runs out to a point where the stab began
		Sky.line(thread, on(tail * 0.5, 0, 0.1), on(head, 0, 0), full * 0.5, Sky.ease(t, life - 0.05, life + 0.15))
		for index, spot in BESIDE do
			local go = math.clamp(head * 1.2 - spot.late, 0, 1)
			local last = math.min(tail * 1.1 + 0.12, 1)
			-- they close on the point
			local open = 1 - go * 0.75
			Sky.line(
				thin[index],
				on(last, spot.side, spot.high),
				on(go * 0.93, spot.side * open, spot.high * open),
				full * 0.42,
				if go * 0.93 - last < 0.05 then 1 else clear
			)
		end
		for index, speck in small do
			local s = index / (#small + 1)
			if speck.late == math.huge and head > s then
				local out = Vector3.new(math.random() - 0.5, math.random() - 0.3, math.random() - 0.5)
				speck.at = place:PointToWorldSpace(from:Lerp(to, s)) + out * wide * 1.1
				speck.size, speck.late = (0.8 + math.random() * 0.9) * (if near then 0.5 else 1), t
			end
		end
		twinkle(small, t)
		return true
	end, function()
		host:Destroy()
	end)
end

export type Arc = {
	frame: CFrame, -- in the space of `body`: X the middle of the swing, Y where it moves
	radius: number,
	sweep: number, -- radians
	seconds: number, -- until the head arrives
	wide: number,
}

local LONGEST = math.rad(165) -- one beam cannot bend further

-- A sweep: the band runs along the arc, its tail closes on its head.
function Cut.arc(body: BasePart, arc: Arc, near: boolean)
	local host = Sky.host()
	local band, inner = Sky.band(host, "night"), Sky.band(host, "veil")
	local small = specks(host, if near then 4 else 9)
	local place = body.CFrame
	local shoot, life = arc.seconds, arc.seconds + 0.26
	local half = arc.sweep / 2
	local wide = arc.wide * (if near then 0.5 else 1)
	Sky.run(life + 0.45, function(t)
		if body.Parent and t < shoot * 0.6 then
			place = body.CFrame
		end
		local frame = place * arc.frame
		local run = math.clamp(t / shoot, 0, 1)
		local head = -half + arc.sweep * (1 - (1 - run) ^ 1.6)
		local tail = -half + arc.sweep * Sky.ease(t, shoot * 0.45, life) * 0.98
		tail = math.max(tail, head - LONGEST)
		local clear = Sky.ease(t, life - 0.14, life)
		local grown = math.min((head - tail) / math.rad(50), 1)
		Sky.sweep(band, frame, arc.radius, tail, head, wide * grown, if near then 0.25 + 0.75 * clear else clear)
		-- the softer sky behind it stays a moment longer
		local slow = math.max(-half, math.min(tail, head) - math.rad(8))
		Sky.sweep(
			inner,
			frame,
			arc.radius * 0.93,
			math.max(slow, head - LONGEST),
			math.max(head - math.rad(6), slow),
			wide * 0.8 * grown,
			0.3 + 0.7 * Sky.ease(t, shoot * 0.8, life + 0.05)
		)
		for index, speck in small do
			local angle = -half + arc.sweep * (index - 0.5) / #small
			if speck.late == math.huge and head > angle then
				local reach = arc.radius * (0.86 + math.random() * 0.2)
				speck.at = (frame * CFrame.new(math.cos(angle) * reach, math.sin(angle) * reach, 0)).Position
					+ Vector3.yAxis * (math.random() - 0.3) * 0.8
				speck.size, speck.late = (0.55 + math.random() * 0.8) * (if near then 0.5 else 1), t
			end
		end
		twinkle(small, t)
		return true
	end, function()
		host:Destroy()
	end)
end

return Cut
