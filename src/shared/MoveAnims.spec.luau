--!strict
-- Checks the movement clips: loops close, strides line up on the phase, ranges stay as big as the reference, a stride
-- turns toward the move direction, and mixing keeps the parts a clip does not pose.
local AnimSets = require(script.Parent.AnimSets)
local MoveAnims = require(script.Parent.MoveAnims)
local Weapons = require(script.Parent.Weapons)

local function pitchOf(pose: CFrame): number
	local v = pose:VectorToWorldSpace(Vector3.new(0, -1, 0))
	return math.deg(math.atan2(-v.Z, -v.Y))
end

local function gap(a: CFrame, b: CFrame): (number, number)
	local _, angle = (a:Inverse() * b):ToAxisAngle()
	return (a.Position - b.Position).Magnitude, math.deg(math.abs(angle))
end

return function()
	for _, name in
		{
			"idle",
			"walk",
			"run",
			"crouchWalk",
			"crawl",
			"crawlIdle",
			"fall",
			"climb",
		}
	do
		local length = MoveAnims.length(name)
		local a, b = MoveAnims.sample(name, 0), MoveAnims.sample(name, length - 1e-4)
		for part, cf in a :: any do
			local d, deg = gap(cf, (b :: any)[part])
			assert(d < 0.12 and deg < 8, `{name} {part}: the loop jumps {d} studs, {deg} degrees`)
		end
	end

	-- Ranges of the run and walk, seen from the side.
	local function range(name: string, part: string): (number, number)
		local lo, hi = math.huge, -math.huge
		for i = 0, 199 do
			local pitch = pitchOf((MoveAnims.stride(name, i / 200) :: any)[part])
			lo, hi = math.min(lo, pitch), math.max(hi, pitch)
		end
		return lo, hi
	end
	for _, side in { "Left", "Right" } do
		local lo, hi = range("run", `{side}Shoulder`)
		assert(hi - lo > 100, `run {side} arm swings only {hi - lo} degrees`)
		lo, hi = range("run", `{side}Hip`)
		assert(lo < -60 and hi > 45, `run {side} leg swings only {lo} to {hi}`)
		lo, hi = range("walk", `{side}Hip`)
		assert(lo < -40 and hi > 25, `walk {side} leg swings only {lo} to {hi}`)
	end

	-- Every stride: left leg in front at a quarter, right leg at three quarters.
	for _, name in { "walk", "run", "crouchWalk" } do
		local a, b = MoveAnims.stride(name, 0.25), MoveAnims.stride(name, 0.75)
		assert(pitchOf(a.LeftHip :: CFrame) > pitchOf(a.RightHip :: CFrame) + 30, `{name}: left leg not in front`)
		assert(pitchOf(b.RightHip :: CFrame) > pitchOf(b.LeftHip :: CFrame) + 30, `{name}: right leg not in front`)
	end

	-- Running straight ahead the front leg reaches well past the torso, and no leg slides far off the hip.
	for _, name in { "walk", "run" } do
		local reach = -math.huge
		for i = 0, 99 do
			local pose = MoveAnims.steer(MoveAnims.stride(name, i / 100), 0, -1, (MoveAnims.LEAN :: any)[name])
			local hip = pose.LeftHip :: CFrame
			reach = math.max(reach, pitchOf((pose.Root :: CFrame) * hip))
			assert(hip.Position.Magnitude < 0.9, `{name}: left leg {hip.Position.Magnitude} studs off the hip`)
		end
		assert(reach > 25, `{name}: the front leg reaches only {reach} degrees ahead`)
	end

	-- Bare hands (Shared.FistClips): when a blow lands (Shared.Weapons), its fist is well in front of the chest.
	local function fist(name: string, side: number, t: number): number
		local pose = MoveAnims.sample(name, t)
		local arm = (if side > 0 then pose.RightShoulder else pose.LeftShoulder) :: CFrame
		local hand = (pose.Root :: CFrame) * CFrame.new(side, 0.5, 0) * arm * Vector3.new(0.5 * side, -1.5, 0)
		return -hand.Z
	end
	local fists = Weapons.DATA.Fists
	assert(fist("punch1", -1, fists.hitAt[1]) > 1.8, "punch 1: left fist not out at the hit")
	assert(fist("punch2", 1, fists.hitAt[2]) > 1.8, "punch 2: right fist not out at the hit")
	assert(fist("lunge", 1, fists.skill.windup) > 2.8, "lunge: right fist not out at the hit")

	-- Clips that do not loop hold their ends.
	local last = MoveAnims.sample("jump", MoveAnims.length("jump"))
	assert(gap(last.Root :: CFrame, MoveAnims.sample("jump", 9).Root :: CFrame) < 1e-6, "jump does not hold its end")

	-- Moving right the legs turn right of the torso and the body leans right; forward it only leans forward.
	local run = MoveAnims.stride("run", 0.25)
	local right = MoveAnims.steer(run, 1, 0, 0.2)
	assert((right.Root :: CFrame).UpVector.X > 0.1, "no lean to the right")
	local toe = ((right.LeftHip :: CFrame) * (run.LeftHip :: CFrame):Inverse()).LookVector
	assert(toe.X > 0.5, "legs do not turn right")
	local ahead = MoveAnims.steer(run, 0, -1, 0.2)
	local straight = (ahead.LeftHip :: CFrame) * (run.LeftHip :: CFrame):Inverse()
	assert(math.abs(straight.LookVector.X) < 1e-4, "legs turn while moving straight")
	assert((ahead.Root :: CFrame).UpVector.Z < (run.Root :: CFrame).UpVector.Z - 0.05, "no lean forward")

	-- The normal landing has no arm keys: the arms under it stay.
	local fall = MoveAnims.sample("fall", 0)
	local mixed = MoveAnims.mix(fall, MoveAnims.sample("landNormal", 0.1), 1)
	assert(gap(mixed.LeftShoulder :: CFrame, fall.LeftShoulder :: CFrame) < 1e-6, "landing drops the arms")

	assert(MoveAnims.landing(2) == "landNormal", "small step down")
	assert(MoveAnims.landing(7) == "landShort", "jump")
	assert(MoveAnims.landing(40) == "landLong", "long fall")

	-- The sprint start: its legs lead at the same phases as the stride, and mirroring swaps the sides.
	local l = MoveAnims.LAUNCH
	local lead, leadAt, lead2, lead2At = -math.huge, 0, -math.huge, 0
	for i = 0, 100 do
		local strides = i / 100 * MoveAnims.length("sprintStart") / l.stride
		local pose = MoveAnims.launch(strides, false)
		local lp, rp = pitchOf(pose.LeftHip :: CFrame), pitchOf(pose.RightHip :: CFrame)
		if lp - rp > lead then
			lead, leadAt = lp - rp, (l.from + strides) % 1
		end
		if rp - lp > lead2 then
			lead2, lead2At = rp - lp, (l.from + strides) % 1
		end
		local other = MoveAnims.launch(strides, true)
		assert(math.abs(pitchOf(other.RightHip :: CFrame) - lp) < 1e-3, "sprint start: mirror")
	end
	assert(math.abs(leadAt - 0.25) < 0.1, `sprint start: left leg leads at phase {leadAt}`)
	assert(math.abs(lead2At - 0.75) < 0.1, `sprint start: right leg leads at phase {lead2At}`)

	-- The dash kick: from the time it counts as out until its end, the right leg pushes off behind, away from the dash, and
	-- the body leans into the dash.
	for _, deg in { 0, 90, -90, 180 } do
		local yaw = math.rad(deg)
		local way = CFrame.Angles(0, yaw, 0).LookVector
		for t = AnimSets.DASH.kickAt, MoveAnims.length("dashKick"), 0.02 do
			local pose = MoveAnims.kick(t, yaw)
			local root = pose.Root :: CFrame
			local leg = (root * (pose.RightHip :: CFrame)):VectorToWorldSpace(Vector3.new(0, -1, 0))
			assert(leg:Dot(way) < -0.85, `dash kick: leg not behind at {t}, {deg} degrees: {leg:Dot(way)}`)
			assert(root.UpVector:Dot(way) > 0.5, `dash kick: no lean at {t}, {deg} degrees: {root.UpVector:Dot(way)}`)
		end
	end
end
