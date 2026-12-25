--!strict
-- Headless spec for Ribbon (`lune run test`): it keeps its length, hangs, trails behind a runner, stays out of the body.
local Ribbon = require(script.Parent.Ribbon)
local WeaponGuard = require(script.Parent.WeaponGuard)

return function()
	local spacing = 0.24
	local r = Ribbon.new(12, spacing, CFrame.new())
	local function run(seconds: number, speed: number, dt: number, body: { WeaponGuard.Block }?, turn: number?)
		for _ = 1, math.round(seconds / dt) do
			local knot = r.knot * CFrame.Angles(0, 0, (turn or 0) * dt) + Vector3.new(0, 0, speed * dt)
			Ribbon.step(r, dt, knot, body)
			for i = 2, #r.points do
				local gap = (r.points[i] - r.points[i - 1]).Magnitude
				assert(math.abs(gap - spacing) < 0.02, `a piece is {gap} long`) -- also false for NaN
			end
		end
	end
	run(2, 0, 1 / 60)
	local low = r.points[12] - r.points[1]
	assert(low.Y < -1.4, `it hangs: {low}`)
	run(1.5, -20, 1 / 60) -- 20 studs a second towards -Z
	local behind = r.points[12] - r.points[1]
	assert(behind.Z > 0.9, `it trails behind: {behind}`)
	run(1, 0, 1 / 60, nil, 25) -- a hard spin
	run(1, 10, 1 / 15) -- a slow computer
	run(1.5, 0, 1 / 60)
	assert((r.points[12] - r.points[1]).Y < -1, "it settles again")
	Ribbon.step(r, 1 / 60, CFrame.new(500, 0, 0))
	assert((r.points[12] - Vector3.new(500, 0, 0)).Magnitude < 3, "it comes along when carried off")

	-- a person who runs, swings both arms and turns under it: no joint is ever in a limb, wherever the ribbon is tied
	local limb = Vector3.new(0.5, 1, 0.5)
	local worst = 0
	for _, tied in { Vector3.new(1.6, 1.2, -0.7), Vector3.new(-0.9, 1.5, 0.95), Vector3.new(0, 2.6, 0.2) } do
		local cloth = Ribbon.new(12, spacing, CFrame.new(tied))
		for i = 1, 600 do
			local t = i / 60
			local torso = CFrame.new(0, 0, -20 * t) * CFrame.Angles(0, math.sin(t * 2) * 2, 0.3 * math.sin(t * 5))
			local body = WeaponGuard.body()
			for _, side in { -1, 1 } do
				local swing = CFrame.Angles(side * math.sin(t * 11), 0, 0)
				table.insert(body, WeaponGuard.leg(CFrame.new(side * 0.5, -1, 0) * swing * CFrame.new(0, -1, 0)))
				local arm = CFrame.new(side * 1.5, 0.5, 0) * swing:Inverse() * CFrame.new(0, -0.5, 0)
				table.insert(body, { cf = arm, half = limb })
			end
			for _, block in body do
				block.cf = torso * block.cf
			end
			Ribbon.step(cloth, 1 / 60, torso * CFrame.new(tied), body)
			for k = 2, #cloth.points do
				for _, block in body do
					local push = WeaponGuard.push(cloth.points[k], block, 0)
					worst = math.max(worst, if push then push.Magnitude else 0)
				end
			end
		end
	end
	assert(worst < 0.02, `a ribbon is {worst} studs inside its owner`)
	for _, frame in Ribbon.frames(r) do
		assert(math.abs(frame.RightVector:Dot(frame.UpVector)) < 0.01, "square joints")
	end
end
