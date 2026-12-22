--!strict
-- No weapon in its owner or under the floor, in any stance or clip of any weapon, with the turns baked by
-- scripts/guard_bake.luau. A failure after changing a clip, a hold or a weapon's outline means: bake again.
local WeaponAnims = require(script.Parent.WeaponAnims)
local WeaponGuard = require(script.Parent.WeaponGuard)

local STEP = 1 / WeaponGuard.RATE
local JUMP = 85 -- degrees a weapon may turn in the hand from one frame to the next

local function degrees(turn: CFrame): number
	local cos = (turn.RightVector.X + turn.UpVector.Y - turn.LookVector.Z - 1) / 2
	return math.deg(math.acos(math.clamp(cos, -1, 1)))
end

return function()
	-- the aura follows the blade: the Oni-Cutter bends away near its point
	local hilt, point = WeaponGuard.middle("doji", 2.6), WeaponGuard.middle("doji", 5.27)
	assert(math.abs(hilt) < 0.1 and point < -0.35, "the middle of a curved blade follows its curve")
	assert(WeaponGuard.middle("no such weapon", 1) == 0, "an unknown weapon is straight")
	for id, set in WeaponAnims.SETS do
		local points = WeaponGuard.points(id)
		if not points then
			continue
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
			for step, clip in set.combo do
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
		-- a dragged blade touches the floor, stays out of its running owner and never snaps
		if set.hold.drag then
			local lastTrail: CFrame? = nil
			for k = 0, 60 do
				local row = WeaponAnims.holdRow(set.hold, 1, k / 60)
				local held, _, blocks, floor = WeaponGuard.scene(id, set, row, 1)
				floor.at += 0.25 * math.sin(k / 60 * math.pi * 4) -- the stride's bob
				table.remove(blocks) -- its own sleeve
				local way = Vector3.new(0.2, 0, 1)
				local laid, low = WeaponGuard.trail(held.Position, way, points, floor, math.rad(20))
				assert(math.abs(floor.normal:Dot(low) - floor.at) < 0.1, `{id}: a dragged blade leaves the floor`)
				assert(WeaponGuard.clear(laid, points, blocks, nil), `{id}: a dragged blade is in its owner`)
				assert(not lastTrail or degrees(lastTrail:Inverse() * laid) < 6, `{id}: a dragged blade snaps`)
				lastTrail = laid
			end
		end
	end
end
