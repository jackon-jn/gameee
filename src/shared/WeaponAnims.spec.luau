--!strict
-- Checks the weapon key poses (Shared.StyleClips via Shared.WeaponAnims) against the weapon data: keys in time
-- order, every clip starts and ends on the hold, each melee hit lands inside its trail window with the tip in front,
-- the trail sweeps a real arc, the sampler stays between its keys, and the body turn helpers keep the legs in place.
local MoveAnims = require(script.Parent.MoveAnims)
local WeaponAnims = require(script.Parent.WeaponAnims)
local Weapons = require(script.Parent.Weapons)

local function same(a: { number }, b: { number }, from: number): boolean
	for i = 1, WeaponAnims.CHANNELS do
		local off = math.abs(a[i + from] - b[i]) % 360 -- a full turn ends where it began
		if math.min(off, 360 - off) > 1e-6 then
			return false
		end
	end
	return true
end

return function()
	for name, data in Weapons.DATA do
		assert(WeaponAnims.SETS[name] or data.bare, `{name}: has poses`)
	end
	for name, set in WeaponAnims.SETS do
		local data = Weapons.DATA[name]
		assert(data, `{name}: has weapon data`)
		assert(#set.combo == data.hits, `{name}: one clip per combo hit`)
		assert(#set.hold.idle == WeaponAnims.CHANNELS and #set.hold.run == WeaponAnims.CHANNELS, `{name}: hold rows`)
		local clips = WeaponAnims.clips(set)
		for i, clip in clips do
			local label = if i > data.hits then `{name} drawn or put away {i - data.hits}` else `{name} hit {i}`
			local keys = clip.keys
			for k = 2, #keys do
				assert(keys[k][1] > keys[k - 1][1], `{label}: keys in time order`)
				assert(#keys[k] == WeaponAnims.CHANNELS + 1, `{label}: key {k} has every channel`)
			end
			assert(keys[1][1] == 0, `{label}: starts at 0`)
			assert(
				same(keys[1], set.hold.idle, 1) and same(keys[#keys], set.hold.idle, 1),
				`{label}: hold at both ends`
			)
			local len = WeaponAnims.length(clip)
			if i <= data.hits then
				local limit = if i < data.hits then data.gaps[i] else data.endLag
				-- A drawn weapon's clip runs on after its gap; the next one takes over from wherever it is.
				assert(clip.gap or len <= limit + 0.05, `{label}: clip ends about when the next click is allowed`)
				local hitAt = data.hitAt[i]
				local trail = assert(clip.trail, `{label}: has a trail window`)
				assert(
					trail[1] < hitAt and hitAt <= trail[2] and trail[2] < len,
					`{label}: hit inside the trail window`
				)
				local blade = set.length or 0
				if clip.shape == "shot" or clip.left then
					blade = 0 -- the right hand's tip is not what strikes
				end
				if blade > 0 and clip.body then
					local function tipOf(t: number): Vector3
						return (MoveAnims.grip(MoveAnims.sample(clip.body, t)) * CFrame.new(0, blade, 0)).Position
					end
					local tipAt = tipOf(hitAt)
					assert(tipAt.Z < -1.5, `{label}: tip in front at the hit ({tipAt})`)
					assert((tipOf(trail[2]) - tipOf(trail[1])).Magnitude > 1.5, `{label}: the trail sweeps an arc`)
				elseif blade > 0 then
					local tipAt = WeaponAnims.tip(WeaponAnims.sample(keys, hitAt), blade)
					assert(tipAt.Z < -1.5, `{label}: tip in front at the hit ({tipAt.Z})`)
					local from = WeaponAnims.tip(WeaponAnims.sample(keys, trail[1]), blade)
					local to = WeaponAnims.tip(WeaponAnims.sample(keys, trail[2]), blade)
					-- a full spin ends where it began
					assert(clip.shape == "round" or (to - from).Magnitude > 1.5, `{label}: the trail sweeps an arc`)
				end
			end
			-- The monotone sampler never leaves the range of the two keys around t.
			for k = 1, #keys - 1 do
				local a, b = keys[k], keys[k + 1]
				for s = 1, 9 do
					local row = WeaponAnims.sample(keys, a[1] + (b[1] - a[1]) * s / 10)
					for c = 1, WeaponAnims.CHANNELS do
						local lo, hi = math.min(a[c + 1], b[c + 1]), math.max(a[c + 1], b[c + 1])
						assert(row[c] >= lo - 1e-6 and row[c] <= hi + 1e-6, `{label}: no overshoot`)
					end
				end
			end
		end
	end

	-- The way back to the hold is the short one: the wrist does not unwind whole turns while the clip fades out.
	for name, set in WeaponAnims.SETS do
		local hold = WeaponAnims.holdRow(set.hold, 0, 0)
		for i, clip in WeaponAnims.clips(set) do
			local len = WeaponAnims.length(clip)
			local travel, last = 0, nil :: Vector3?
			for t = len - WeaponAnims.FADE_OUT, len, 1 / 60 do
				local row = WeaponAnims.over(hold, WeaponAnims.sample(clip.keys, t), WeaponAnims.clipWeight(clip, t))
				local blade = WeaponAnims.blade(WeaponAnims.arm(1, row[1], row[2], row[3]), row[4])
				if last then
					travel += math.deg(last:Angle(blade))
				end
				last = blade
			end
			assert(travel < 120, `{name} clip {i}: the blade turns {travel // 1} degrees on its way back to the hold`)
		end
	end
	-- Arms: a hanging arm (no pose) has its hand at the R6 grip point; left mirrors right.
	local hand = WeaponAnims.hand(1, CFrame.identity)
	assert((hand - Vector3.new(1.5, -1, 0)).Magnitude < 1e-6, "right grip point")
	local r = WeaponAnims.hand(1, WeaponAnims.arm(1, 40, 25, 30))
	local l = WeaponAnims.hand(-1, WeaponAnims.arm(-1, 40, 25, 30))
	assert((r - Vector3.new(-l.X, l.Y, l.Z)).Magnitude < 1e-6, "left arm mirrors right")
	-- Wrist 0 with the arm hanging points the blade forward; the grip weld is the R6 default there.
	local b = WeaponAnims.blade(CFrame.identity, 0)
	assert((b - Vector3.new(0, 0, -1)).Magnitude < 1e-6, "blade forward")
	local g = WeaponAnims.grip(0)
	assert((g.Position - Vector3.new(0, -1, 0)).Magnitude < 1e-6, "grip at the hand")
	assert((g:VectorToWorldSpace(Vector3.new(0, 1, 0)) - b).Magnitude < 1e-6, "grip +Y is the blade")
	-- A shaft that points back into the body has only the room up to it; one that passes beside it has all.
	local room = WeaponAnims.buttRoom(Vector3.new(0, 0, -2), Vector3.new(0, 0, -1))
	assert(math.abs(room - 1.35) < 1e-6, "room up to the body")
	assert(WeaponAnims.buttRoom(Vector3.new(1.6, 0, -2), Vector3.new(0, 0, -1)) == math.huge, "beside the body")
	assert(WeaponAnims.buttRoom(Vector3.new(0, 0, -2), Vector3.new(0, 0, 1)) == math.huge, "away from the body")
	-- Left reach puts the hand on a reachable point, and slides the shoulder toward a far one.
	local target = Vector3.new(0, -0.2, -1.2)
	local reach = WeaponAnims.hand(-1, WeaponAnims.leftReach(target))
	assert((reach - target).Magnitude < 0.2, "left hand reaches the point")
	-- A body turn with its hip counter leaves the hip joints' legs where they were.
	local body = WeaponAnims.body(15, 30, 5)
	for _, side in { 1, -1 } do
		local foot = CFrame.new(side, -1, 0) * WeaponAnims.hipCounter(side, body) * Vector3.new(0, -2, 0)
		local moved = body:PointToWorldSpace(foot)
		assert((moved - Vector3.new(side, -3, 0)).Magnitude < 1e-5, "legs stay put under a body turn")
	end
	assert(math.abs(WeaponAnims.stanceDrop(0)) < 1e-9 and WeaponAnims.stanceDrop(40) > 0, "stance drop")
end
