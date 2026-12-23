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
	assert(math.abs((WeaponGuard.middle("SoulSword", 2.6))) < 0.1, "the aura follows the middle of the blade")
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
			-- No turn is baked for a block: a pommel that touched the leg ahead once threw the blade to the other side.
			local guard = if side == 1 then set.block else nil
			if guard then
				local held, slide, blocks = WeaponGuard.scene(id, set, guard, side)
				for split = -45, 45, 15 do
					for _, leg in { -1, 1 } do
						local swing = CFrame.new(leg, -1, 0) * CFrame.Angles(math.rad(-leg * split), 0, 0)
						table.insert(blocks, WeaponGuard.leg(swing * CFrame.new(-0.5 * leg, -1, 0)))
					end
				end
				assert(
					WeaponGuard.clear(held * CFrame.new(0, slide, 0), points, blocks, nil, 0.1),
					`{id} block: the weapon is in its owner`
				)
				local blade = held.UpVector
				assert(blade.X < -0.5 and blade.Y > 0.4, `{id} block: the blade is not diagonal across the body`)
			end
			for step, clip in WeaponAnims.clips(set) do
				if clip.body then
					continue -- real animation: the guard turns it live, by what it finds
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
end
