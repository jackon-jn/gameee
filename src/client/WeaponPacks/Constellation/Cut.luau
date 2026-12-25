--!strict
-- The cuts of Constellation: a stab is a streak of starlight that shoots along the shaft, a sweep draws a band of night
-- sky with a golden edge, and small stars stay hanging where it went.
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

-- A stab from `from` to `to` in the space of `body`, `seconds` long until the head arrives.
function Cut.stab(body: BasePart, from: Vector3, to: Vector3, seconds: number, wide: number, near: boolean)
	local host = Sky.host()
	local main = Sky.piece(host, "thrust")
	local heart = Sky.piece(host, "thrust", Sky.PALE)
	local sides = {}
	for index = 1, 4 do -- short lines that fly beside it
		local angle = index * math.pi / 2 + math.random()
		table.insert(sides, {
			piece = Sky.piece(host, "link", if index % 2 == 0 then Sky.CYAN else Sky.GOLD),
			off = Vector3.new(math.cos(angle), math.sin(angle), 0) * (0.55 + math.random() * 0.5) * wide,
			late = math.random() * 0.3,
		})
	end
	local small = specks(host, if near then 2 else 5)
	local share = if near then 0.24 else 1
	local place = body.CFrame
	local shoot, life = seconds, seconds + 0.24
	Sky.run(life + 0.4, function(t)
		if body.Parent and t < shoot then
			place = body.CFrame -- it goes with the fighter until it strikes, then it stays in the air
		end
		local head = 1 - (1 - math.clamp(t / shoot, 0, 1)) ^ 2
		local tail = Sky.ease(t, shoot * 0.7, life) * 0.97
		local clear = Sky.ease(t, life - 0.12, life)
		local a = place:PointToWorldSpace(from:Lerp(to, tail))
		local b = place:PointToWorldSpace(from:Lerp(to, head))
		Sky.line(main, a, b, wide * share * (1 - 0.5 * tail), if near then 0.35 + 0.65 * clear else clear)
		Sky.line(heart, a, b, wide * 0.4 * share, clear)
		for _, side in sides do
			local first = math.clamp((t / shoot - side.late) * 1.1, 0, 1)
			local last = math.clamp((t / shoot - side.late) * 0.75 - 0.25, 0, first)
			Sky.line(
				side.piece,
				place:PointToWorldSpace(from:Lerp(to, 0.15 + last * 0.95) + side.off),
				place:PointToWorldSpace(from:Lerp(to, 0.15 + first * 0.95) + side.off * 0.8),
				0.16 * wide * share,
				if first - last < 0.02 or near then 1 else 0.15 + 0.85 * last
			)
		end
		for index, speck in small do
			local s = index / (#small + 1)
			if speck.late == math.huge and head > s then
				local out = Vector3.new(math.random() - 0.5, math.random() - 0.4, math.random() - 0.5)
				speck.at = place:PointToWorldSpace(from:Lerp(to, s)) + out * wide * 0.9
				speck.size, speck.late = (0.5 + math.random() * 0.7) * (if near then 0.5 else 1), t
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
	local band, inner = Sky.piece(host, "night"), Sky.piece(host, "veil")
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
		Sky.arc(
			band,
			frame,
			arc.radius,
			tail,
			head,
			0.15 * wide,
			wide * grown,
			if near then 0.3 + 0.7 * clear else clear
		)
		-- the softer sky behind it stays a moment longer
		local slow = math.max(-half, math.min(tail, head) - math.rad(8))
		Sky.arc(
			inner,
			frame,
			arc.radius * 0.93,
			math.max(slow, head - LONGEST),
			math.max(head - math.rad(6), slow),
			0.1 * wide,
			wide * 0.8 * grown,
			0.35 + 0.65 * Sky.ease(t, shoot * 0.8, life + 0.05)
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
