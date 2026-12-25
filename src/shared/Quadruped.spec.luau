--!strict
-- Checks the four-legged gaits on the real hound rig: feet stay put on the ground, loops close, nothing jumps.
local Quadruped = require(script.Parent.Quadruped)
local HOUND = (require :: any)((script :: any).Parent.Parent.client.AbilityFx.Creatures.hound)

local PAWS = { "ToeL", "ToeR", "PawR", "PawL" } -- in the order of Quadruped.LEGS

local function at(speed: number, phase: number, clock: number?, more: any?): any
	local mood: any = { speed = speed, phase = phase % 1, clock = clock or 0 }
	for key, value in more or {} do
		mood[key] = value
	end
	return Quadruped.pose(HOUND.bones, mood)
end

local function angle(a: CFrame, b: CFrame): number
	local _, turn = (a:Inverse() * b):ToAxisAngle()
	return math.deg(math.abs(turn))
end

return function()
	for _, speed in { 0, 6, 14, 26 } do
		local _, _, stride = Quadruped.gait(speed)
		local air, worst, lowest = 0, 0, 9
		local before, seen = nil :: any, {} :: { [number]: number }
		for step = 0, 200 do
			local phase = step / 200
			local pose = at(speed, phase)
			local frames = Quadruped.place(HOUND.bones, pose)
			local down = 0
			for leg, name in PAWS do
				local _, lift, _, planted = Quadruped.foot(leg, phase, speed)
				local paw = frames[name].Position
				lowest = math.min(lowest, paw.Y)
				if planted then
					down += 1
					assert(math.abs(paw.Y - 0.3) < 0.12, `{name} floats at speed {speed}, phase {phase}: {paw.Y}`)
					local world = paw.Z - phase * stride -- the body has moved on by this much
					if seen[leg] then
						worst = math.max(worst, math.abs(world - seen[leg]))
					else
						seen[leg] = world -- where it came down
					end
				else
					seen[leg] = nil :: any
					assert(lift >= 0, "a foot swings above the ground")
				end
			end
			air += if down == 0 then 1 else 0
			if before then
				for name, cf in pose do
					local jump = angle(before[name], cf)
					assert(jump < 6, `{name} jumps {jump} degrees at speed {speed}, phase {phase}`)
				end
			end
			before = pose
		end
		assert(speed == 0 or worst < 0.2, `a planted paw slides {worst} studs at speed {speed}`)
		assert(lowest > 0.15, `a paw goes under the ground at speed {speed}: {lowest}`)
		if speed == 26 then
			assert(air > 30, "a dog's gallop has moments with no foot down")
		end
	end
	for name, cf in at(26, 0) do
		assert(angle(cf, at(26, 0.99999)[name]) < 0.5, `{name}: the gallop closes`)
	end
	local up, snap = Quadruped.place(HOUND.bones, at(0, 0)), Quadruped.place(HOUND.bones, at(0, 0, 0, { bite = 0.5 }))
	assert(snap.Head.Position.Y < up.Head.Position.Y - 1, "a snap takes the head down to the flame")
end
