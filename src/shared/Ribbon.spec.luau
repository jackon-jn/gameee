--!strict
-- Headless spec for Ribbon (`lune run test`): it keeps its length, hangs, trails behind a runner, stays out of the body.
local Ribbon = require(script.Parent.Ribbon)

return function()
	local spacing = 0.24
	local r = Ribbon.new(12, spacing, CFrame.new())
	local function run(seconds: number, speed: number, dt: number, torso: CFrame?, turn: number?)
		for _ = 1, math.round(seconds / dt) do
			local knot = r.knot * CFrame.Angles(0, 0, (turn or 0) * dt) + Vector3.new(0, 0, speed * dt)
			Ribbon.step(r, dt, knot, torso)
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
	run(2, 0, 1 / 60, CFrame.new(500.9, -0.5, 0))
	for i = 4, #r.points do
		local p = r.points[i] - Vector3.new(500.9, -1.5, 0)
		assert(math.abs(p.X) > 0.8 or math.abs(p.Z) > 0.4 or math.abs(p.Y) > 1.9, `point {i} is in the body: {p}`)
	end
	Ribbon.step(r, 1 / 60, CFrame.new(0, 0, 0))
	run(2, 0, 1 / 60, CFrame.new(-0.9, -2, 0)) -- tied right beside the head, as on the back
	for i = 4, #r.points do
		local far = (r.points[i] - Vector3.new(-0.9, -0.5, 0)).Magnitude
		assert(far > 0.6, `point {i} is in the head: {far}`)
	end
	for _, frame in Ribbon.frames(r) do
		assert(math.abs(frame.RightVector:Dot(frame.UpVector)) < 0.01, "square joints")
	end
end
