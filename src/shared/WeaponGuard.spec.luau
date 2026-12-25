--!strict
-- No weapon in its owner or under the floor, in any stance or clip of any weapon, with the turns baked by
-- scripts/guard_bake.luau. A failure after changing a clip, a hold or a weapon's outline means: bake again.
local MoveAnims = require(script.Parent.MoveAnims)
local WeaponAnims = require(script.Parent.WeaponAnims)
local WeaponGuard = require(script.Parent.WeaponGuard)
local WeaponPacks = require(script.Parent.WeaponPacks)

local STEP = 1 / WeaponGuard.RATE
local BLOCK_HELD = 0.34 -- seconds into the block clip where Systems/Combat holds it
local JUMP = 85 -- degrees a weapon may turn in the hand from one frame to the next

local function degrees(turn: CFrame): number
	local cos = (turn.RightVector.X + turn.UpVector.Y - turn.LookVector.Z - 1) / 2
	return math.deg(math.acos(math.clamp(cos, -1, 1)))
end

-- Whole-body clips come with the sword already turned out of the body and off the floor (scripts/retarget.py).
local function checkBody(id: string, name: string, points: { number })
	for i = 0, math.floor(MoveAnims.length(name) * 60) do
		local pose = MoveAnims.sample(name, i / 60)
		local torso = pose.Root or CFrame.new()
		local blocks = WeaponGuard.body()
		blocks[2].cf = torso:Inverse()
			* CFrame.new(torso * Vector3.new(0, 1, 0))
			* (pose.Head or CFrame.new()).Rotation
			* CFrame.new(0, 0.5, 0)
		table.insert(
			blocks,
			WeaponGuard.leg(CFrame.new(-1, -1, 0) * (pose.LeftHip or CFrame.new()) * CFrame.new(0.5, -1, 0))
		)
		table.insert(
			blocks,
			WeaponGuard.leg(CFrame.new(1, -1, 0) * (pose.RightHip or CFrame.new()) * CFrame.new(-0.5, -1, 0))
		)
		local up = torso:VectorToObjectSpace(Vector3.yAxis)
		assert(
			WeaponGuard.clear(
				torso:Inverse() * MoveAnims.grip(pose),
				points,
				blocks,
				{ normal = up, at = -3 - torso.Position.Y }
			),
			string.format("%s %s at %.2f s: the weapon is in its owner or the floor", id, name, i / 60)
		)
		local arm = pose.RightShoulder
		if id == "SunSpear" and arm then -- the live guard must find nothing to do: its way out is a snap
			table.insert(blocks, WeaponGuard.sleeve(CFrame.new(1, 0.5, 0) * arm * CFrame.new(0.5, -0.5, 0)))
			local held = torso:Inverse() * MoveAnims.grip(pose)
			local free = WeaponGuard.out(held, WeaponGuard.solid(id) :: { Vector3 }, blocks, held.Position)
			assert(degrees(held:Inverse() * free) < 1, `{id} {name} at {i / 60} s: the staff snaps off the body`)
		end
	end
end

-- The held block: clear of the body with walking legs too, the blade diagonal across it and no higher than a raised hand.
local function checkBlock(id: string, name: string, points: { number })
	checkBody(id, name, points)
	local pose = MoveAnims.sample(name, BLOCK_HELD)
	local torso = pose.Root or CFrame.new()
	local held = torso:Inverse() * MoveAnims.grip(pose)
	local blocks = WeaponGuard.body()
	for split = -45, 45, 15 do
		for _, leg in { -1, 1 } do
			local swing = CFrame.new(leg, -1, 0)
				* torso.Rotation:Inverse()
				* CFrame.Angles(math.rad(-leg * split), 0, 0)
			table.insert(blocks, WeaponGuard.leg(swing * CFrame.new(-0.5 * leg, -1, 0)))
		end
	end
	assert(WeaponGuard.clear(held, points, blocks, nil), `{id} block: the weapon is in its owner`)
	if WeaponPacks[id] then
		return -- every pack blocks in its own way
	end
	local blade = MoveAnims.grip(pose)
	assert(blade.UpVector.X < -0.4 and blade.UpVector.Y > 0.3, `{id} block: the blade is not diagonal across the body`)
	assert(blade.Position.Y < 1.5, `{id} block: the hand is above the head`)
end

return function()
	assert(math.abs((WeaponGuard.middle("SoulSword", 2.6))) < 0.1, "the aura follows the middle of the blade")
	assert(math.abs((WeaponGuard.middle("SoulSword", 4.7))) < 0.1, "up to the point: this blade is straight")
	assert(WeaponGuard.middle("no such weapon", 1) == 0, "an unknown weapon is straight")
	local sword, ground = WeaponGuard.points("SoulSword") :: { number }, { normal = Vector3.yAxis, at = -3 }
	for tilt = 0, 350, 10 do -- a blade pointing into the ground comes out of it by the turn about the hand
		local held = CFrame.new(1, -1, 0) * CFrame.Angles(math.rad(tilt), 0, math.rad(tilt / 3))
		local free = CFrame.new(held.Position) * WeaponGuard.lift(held, sword, ground, 0) * held.Rotation
		assert(WeaponGuard.clear(free, sword, {}, ground, -0.02), `lift: still in the ground at {tilt} degrees`)
	end
	for id, set in WeaponAnims.SETS do
		local points = WeaponGuard.points(id)
		if not points then
			continue
		end
		if set.block then
			checkBlock(id, set.block, points)
		end
		for _, side in { 1, -1 } do
			if (side == 1 and set.leftOnly) or (side == -1 and not set.leftWrist) then
				continue
			end
			local function check(row: { number }, turn: CFrame, label: string)
				local held, slide, blocks, floor = WeaponGuard.scene(id, set, row, side)
				local at = CFrame.new(held.Position) * turn * held.Rotation * CFrame.new(0, slide, 0)
				assert(
					WeaponGuard.clear(at, points, blocks, floor),
					`{id} {label}: the weapon is in its owner or the floor`
				)
			end
			for move = 0, 1 do
				for k = 0, 7 do
					local row = WeaponAnims.holdRow(set.hold, move, k / 8)
					check(row, WeaponGuard.planned(id, side, move, nil, 0, 0), if move == 1 then "run" else "idle")
				end
			end
			for step, clip in WeaponAnims.clips(set) do
				if clip.body then
					checkBody(id, clip.body, points)
					continue
				end
				local length = WeaponAnims.length(clip)
				local last: CFrame? = nil
				for i = 0, math.ceil(length / STEP) do
					local label = string.format("clip %d at %.2f s", step, i * STEP)
					local turn = WeaponGuard.planned(id, side, 0, step, i * STEP, 1)
					check(WeaponAnims.sample(clip.keys, math.min(i * STEP, length)), turn, label)
					assert(
						not last or degrees(last:Inverse() * turn) < JUMP,
						`{id} {label}: the weapon jumps in the hand`
					)
					last = turn
				end
			end
		end
	end

	-- the last word: from any hold, however wrong, the staff ends outside its owner and near the hand
	local staff, body = WeaponGuard.solid("SunSpear") :: { Vector3 }, WeaponGuard.body()
	for _, leg in { -0.5, 0.5 } do
		table.insert(body, WeaponGuard.leg(CFrame.new(leg, -2, 0)))
	end
	local grip = Vector3.new(1.2, -0.4, -1.3)
	for yaw = 0, 330, 30 do
		for pitch = -90, 90, 15 do
			local held = CFrame.new(grip) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(pitch), 0, 0)
			local free = WeaponGuard.out(held, staff, body, grip)
			for _, point in staff do
				for _, block in body do
					assert(not WeaponGuard.push(free * point, block, -0.03), `out: in the body at {yaw}, {pitch}`)
				end
			end
			assert((free.Position - grip).Magnitude < 1.2, `out: it left the hand at {yaw}, {pitch}`)
		end
	end

	-- the way out of the body never leads under the floor, also on a slope
	for _, normal in { Vector3.yAxis, Vector3.new(0.3, 1, -0.2).Unit } do
		local floor = { normal = normal, at = -3 }
		local all = table.clone(body)
		table.insert(all, WeaponGuard.ground(floor))
		for yaw = 0, 330, 30 do
			for pitch = -90, 90, 15 do
				local aim = CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(pitch), 0, 0)
				local points = WeaponGuard.points("SunSpear") :: { number }
				aim = WeaponGuard.lift(CFrame.new(grip) * aim, points, floor, 0) * aim
				local free = WeaponGuard.out(CFrame.new(grip) * aim, staff, all, grip)
				for _, point in staff do
					assert(normal:Dot(free * point) > -3.05, `out: under the floor at {yaw}, {pitch}`)
				end
			end
		end
	end

	-- running legs do not throw a still blade from one side to the other
	for yaw = 0, 330, 30 do
		local held = CFrame.new(grip) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(-100), 0, 0)
		local seat = nil :: CFrame?
		for i = 0, 40 do
			local all = WeaponGuard.body()
			for _, side in { -1, 1 } do
				local swing = CFrame.Angles(math.sin(i * 0.35) * 0.9 * side, 0, 0)
				table.insert(all, WeaponGuard.leg(CFrame.new(0.5 * side, -2, 0) * swing))
			end
			local now = WeaponGuard.steady(seat or held, held, staff, all, grip, math.rad(45))
			assert(not seat or now.UpVector:Angle(seat.UpVector) < math.rad(75), `steady: it jumps at {yaw}, {i}`)
			seat = now
		end
	end

	-- on the way to the back it never flips to the other side when the two holds pass half a turn
	local axis, last = nil :: Vector3?, nil :: CFrame?
	for i = 0, 20 do
		local turn
		turn, axis = WeaponGuard.sweep(CFrame.new(), CFrame.Angles(math.rad(170 + i), 0, 0), 0.5, axis)
		assert(not last or degrees(last:Inverse() * turn) < 5, "the weapon flips on its way to the back")
		last = turn
	end
end
