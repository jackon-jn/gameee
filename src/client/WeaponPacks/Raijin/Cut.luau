--!strict
-- The cuts of Raijin: a thin violet crescent with a golden edge, and short lightning that tears out of that edge.
local Storm = require(script.Parent.Storm)

local Cut = {}

export type Arc = {
	frame: CFrame, -- in the space of `body`: X the middle of the swing, Y where it moves
	radius: number,
	sweep: number, -- radians
	seconds: number, -- until the head arrives
	wide: number,
}

local LONGEST = math.rad(165) -- one beam cannot bend further

function Cut.arc(body: BasePart, arc: Arc, near: boolean)
	local host = Storm.host()
	local band, under = Storm.band(host, "slash"), Storm.band(host, "slash", Storm.VIOLET)
	local place = body.CFrame
	local shoot, life = arc.seconds, arc.seconds + 0.2
	local half = arc.sweep / 2
	local wide = arc.wide * (if near then 0.5 else 1)
	local torn = 0
	local teeth = if near then 2 else 4
	Storm.run(life + 0.12, function(t)
		if body.Parent and t < shoot * 0.7 then
			place = body.CFrame
		end
		local frame = place * arc.frame
		local run = math.clamp(t / shoot, 0, 1)
		local head = -half + arc.sweep * (1 - (1 - run) ^ 1.6)
		local tail = -half + arc.sweep * Storm.ease(t, shoot * 0.5, life) * 0.98
		tail = math.max(tail, head - LONGEST)
		local clear = Storm.ease(t, life - 0.12, life)
		local grown = math.min((head - tail) / math.rad(50), 1)
		Storm.sweep(band, frame, arc.radius, tail, head, wide * grown, if near then 0.25 + 0.75 * clear else clear)
		local slow = math.max(-half, head - LONGEST, tail - math.rad(14))
		local late = Storm.ease(t, shoot * 0.9, life + 0.12)
		Storm.sweep(
			under,
			frame,
			arc.radius * 0.95,
			slow,
			math.max(head - math.rad(5), slow),
			wide * 0.62 * grown,
			0.35 + 0.65 * late
		)
		-- lightning leaves the edge behind the head, one tooth after another
		if torn < teeth and run > (torn + 0.8) / teeth then
			torn += 1
			local angle = head - math.rad(10)
			local on = function(turn: number, reach: number): Vector3
				return frame * Vector3.new(math.cos(turn) * reach, math.sin(turn) * reach, 0)
			end
			local long = (1.9 + math.random() * 1.6) * (if near then 0.5 else 1)
			Storm.bolt(
				on(angle, arc.radius * 0.99),
				on(angle + math.rad(16), arc.radius + long),
				long * 0.5,
				0.15,
				if near then 0.3 else 0
			)
		end
		return true
	end, function()
		host:Destroy()
	end)
end

return Cut
