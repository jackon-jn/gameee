--!strict
-- The cuts of Constellation: a stab is a streak of starlight that shoots along the shaft, a sweep draws a band of night
-- sky with a golden edge, and small stars stay hanging where it went.
local Sky = require(script.Parent.Sky)

local Cut = {}

local DEEP = Color3.fromRGB(120, 150, 255) -- makes the pale heart of the stab picture blue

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

-- Lines that start in a wide ring at the shoulder and close on the point: `at` 0 to 1 round the ring.
type Ray = { piece: Sky.Piece, side: Vector3, late: number, wide: number }

local function rays(host: Part, amount: number, frame: CFrame, wide: number): { Ray }
	local list = {}
	local turn = math.random() * math.pi
	for index = 1, amount do
		local angle = turn + (index + math.random() * 0.4) / amount * math.pi * 2
		local big = index % 2 == 0
		table.insert(list, {
			piece = Sky.piece(
				host,
				if big then "thrust" else "link",
				if big then DEEP elseif index % 4 == 1 then Sky.CYAN else Sky.GOLD
			),
			side = (frame.RightVector * math.cos(angle) + frame.UpVector * math.sin(angle))
				* (1.15 + math.random() * 0.45)
				* wide,
			late = math.random() * 0.25,
			wide = (if big then 0.62 else 0.2) * wide,
		})
	end
	return list
end

-- A stab from `from` to `to` in the space of `body`, `seconds` long until the head arrives.
function Cut.stab(body: BasePart, from: Vector3, to: Vector3, seconds: number, wide: number, near: boolean)
	local host = Sky.host()
	local main = Sky.piece(host, "thrust", DEEP)
	local heart = Sky.piece(host, "thrust", Sky.GOLD)
	local ring = rays(host, if near then 6 else 9, CFrame.lookAt(from, to), wide * (if near then 0.8 else 1))
	local small = specks(host, if near then 2 else 5)
	-- two crescents of night sky turn round the shaft like a drill: they show the stab past the fighter's own back
	local coil = { Sky.band(host, "night"), Sky.band(host, "night") }
	local begin = math.random() * math.pi * 2
	local share = if near then 0.22 else 1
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
		Sky.line(main, a, b, wide * share * (1 - 0.5 * tail), if near then 0.45 + 0.55 * clear else clear)
		Sky.line(heart, a, b, wide * 0.38 * share, if near then 0.3 + 0.7 * clear else clear)
		for _, ray in ring do
			local age = t / shoot - ray.late
			local first = 1 - (1 - math.clamp(age * 0.9, 0, 1)) ^ 2
			local last = math.clamp(age * 0.8 - 0.45, 0, first)
			local function on(s: number): Vector3
				-- the ring closes late, so the lines bend round the point like a drill
				return place:PointToWorldSpace(from:Lerp(to, 0.2 + 0.85 * s) + ray.side * (1 - s * s * 0.92))
			end
			Sky.line(
				ray.piece,
				on(last),
				on(first),
				ray.wide * (if near then 0.35 else 1),
				if first - last < 0.03 then 1 else math.max(if near then 0.5 else 0.1, last)
			)
		end
		local way = CFrame.lookAt(place:PointToWorldSpace(from), place:PointToWorldSpace(to))
		local gone = Sky.ease(t, shoot, life + 0.12)
		for index, band in coil do
			local late = math.clamp(head * 1.15 - index * 0.12, 0, 1)
			local frame = way
				* CFrame.new(0, 0, -(to - from).Magnitude * (0.25 + 0.6 * late))
				* CFrame.Angles(math.rad(24), math.rad(if index == 1 then 18 else -18), 0)
			local spin = begin + index * math.pi - head * 4.2 - t * 3
			local grown = math.min(late * 2.5, 1)
			Sky.sweep(
				band,
				frame,
				wide * (2 - 0.65 * late) * (if near then 0.75 else 1),
				spin,
				spin + math.rad(150) * grown * (1 - 0.6 * gone) + 0.01,
				wide * 0.72 * grown * (1 - 0.7 * gone),
				if near then 0.4 + 0.6 * gone else gone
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
