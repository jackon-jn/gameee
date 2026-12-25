--!strict
-- The summon of Raijin: the six drums leave the arch, grow round the enemy and beat a roll, two and two, each pair with
-- lightning through the middle. Then all strike at once and the thunder comes down.
local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local Drums = require(script.Parent.Drums)
local Storm = require(script.Parent.Storm)

local Roll = {}

local HIT = 1.25 -- shared storm.delay
local BEATS = { 0.4, 0.6, 0.8 } -- shared storm.beats
local LIFE = 2.6
local TURNS = { 30, 90, 150, 210, 270, 330 } -- degrees from the way of the blow; the near side stays open in the middle

export type Hear = { grow: () -> (), beat: (index: number) -> (), draw: () -> (), strike: () -> () }

function Roll.play(at: Vector3, way: Vector3, from: { CFrame }, target: Model?, near: boolean, hear: Hear)
	local host = Storm.host()
	local tall = 5
	local middle = at + Vector3.yAxis * 2.6
	if target and target.Parent then
		local box, high = Storm.bodyBox(target)
		tall = high
		middle = Vector3.new(at.X, math.clamp(box.Y, at.Y + 2, at.Y + high * 0.75), at.Z)
	end
	local big = math.clamp(tall / 5.4, 1, 3)
	local radius, size = 6.2 * big ^ 0.8, 1.95 * big ^ 0.85
	local ahead = Vector3.new(way.X, 0, way.Z)
	ahead = if ahead.Magnitude > 0.05 then ahead.Unit else Vector3.zAxis
	local drums, struck = {}, {}
	for index in TURNS do
		drums[index], struck[index] = Drums.new(host), -10
	end
	local spots: { CFrame } = table.clone(from)
	local beaten, drawn, done, broken = 0, false, false, false
	local least = if near then 0.2 else 0

	-- where drum `index` stands in the ring: low before the wielder's eye, high behind the enemy
	local function stand(index: number, t: number): CFrame
		local turn = CFrame.Angles(0, -math.rad(TURNS[index]) - 0.12 * Storm.ease(t, 0.2, HIT), 0)
		local out = turn * -ahead
		local high = -out:Dot(-ahead) * 1.9 * big + 0.5
		local spot = middle + out * radius * (1 + 0.16 * Storm.ease(t, 0.86, 1.2)) + Vector3.yAxis * high
		return CFrame.lookAt(spot, middle)
	end

	hear.grow()
	Storm.run(LIFE, function(t)
		for index, drum in drums do
			local go = Storm.ease(t, 0.02 * index, 0.24 + 0.02 * index)
			local goal = stand(index, t)
			local start = from[index] or goal
			local since = t - struck[index]
			local kick = if since < 0.3 then math.sin(since / 0.3 * math.pi) else 0
			local place = start:Lerp(goal, go) + Vector3.yAxis * math.sin(go * math.pi) * 2.2
			place *= CFrame.Angles(0, 0, (1 - go) * 3) * CFrame.new(0, 0, -kick * 0.8 * big)
			local swell = if since < 0.7 then math.sin(since * 50) * math.exp(-6 * since) else 0
			-- before the last blow the skins are drawn back and all the light gathers in the commas
			local held = Storm.ease(t, 0.86, 1.18)
			if t > HIT then
				held = 0
			end
			spots[index] = place
			local far = (place.Position - workspace.CurrentCamera.CFrame.Position).Magnitude
			local apart = Storm.ease(t, HIT + 0.3, HIT + 0.62)
			Drums.place(drum, place, (0.95 + (size - 0.95) * go) * (1 + 0.1 * kick + 0.15 * apart), {
				clear = math.max(1 - Storm.ease(far, size * 1.2, size * 1.2 + 3), apart),
				lit = math.max(kick, held, 0.3),
				swell = swell - held * 0.7,
			})
		end
		if beaten < #BEATS and t >= BEATS[beaten + 1] then
			beaten += 1
			hear.beat(beaten)
			for _, index in { beaten, beaten + 3 } do -- two that face each other
				struck[index] = t
				local face = spots[index]
				Storm.wave(face * CFrame.new(0, 0, -size * 0.7), size * 2.3, 0.28, least)
				Storm.bolt(face.Position, middle, 2.6 * big, 0.24, least)
			end
			Storm.burst(middle, (4.4 + beaten) * big, 0.24, least)
			Storm.shards(middle, Vector3.yAxis, 6, big)
		end
		if not drawn and t > 0.86 then
			drawn = true
			hear.draw()
		end
		if not done and t >= HIT then
			done = true
			hear.strike()
			for index in drums do
				struck[index] = t
				local face = spots[index]
				Storm.bolt(face.Position, middle, 3.2 * big, 0.34, least)
				Storm.wave(face * CFrame.new(0, 0, -size * 0.7), size * 2.6, 0.34, least)
			end
			local ground = Vector3.new(at.X, at.Y, at.Z)
			local sky = ground + Vector3.yAxis * 46 * big ^ 0.5 - ahead * 5
			Storm.bolt(sky, ground, 13 * big, 0.5, least)
			task.delay(0.07, function()
				Storm.bolt(sky + ahead * 4, ground, 9 * big, 0.4, least)
			end)
			Storm.burst(middle, 13 * big, 0.4, least)
			Storm.scorch(ground, 19 * big, 1.6)
			Storm.shards(ground + Vector3.yAxis, Vector3.yAxis, 26, 1.5 * big)
			Storm.clouds(ground + Vector3.yAxis, 12, 1.4 * big)
			Kit.flash(middle, Storm.GOLD, 26)
			local floor = Kit.floor(ground + Vector3.yAxis)
			if floor then
				Kit.fling(floor, 10, 34, big)
			end
		end
		-- short lightning still runs over the ground
		if done and t < HIT + 0.7 and math.random() < 0.16 then
			local turn = math.random() * math.pi * 2
			local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
			local root = at + out * (2 + math.random() * 5) * big
			Storm.bolt(root, root + out * 3 * big + Vector3.yAxis * (1 + math.random() * 2), 1.4 * big, 0.16, least)
		end
		if not broken and t > HIT + 0.36 then
			broken = true
			for index in drums do -- they burst into cloud
				Storm.clouds(spots[index].Position, 5, 1.05 * big)
				Storm.shards(spots[index].Position, Vector3.yAxis, 5, 0.9 * big)
			end
		end
		return true
	end, function()
		host:Destroy()
	end)
end

return Roll
