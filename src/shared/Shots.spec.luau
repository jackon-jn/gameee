--!strict
-- Headless spec for Shots and the shots of the ranged weapons (`lune run test`).
local Shots = require(script.Parent.Shots)
local Weapons = require(script.Parent.Weapons)
local WeaponStyles = require(script.Parent.WeaponStyles)

return function()
	for id, style in WeaponStyles.DATA do
		local data = Weapons.DATA[id]
		assert((data.shots ~= nil) == (style.ranged == true), `{id}: only a ranged weapon throws`)
		for step = 1, if data.shots then data.hits else 0 do
			local shot = (data.shots :: { Weapons.Shot })[step]
			assert(shot and shot.speed > 0 and shot.radius > 0, `{id} {step}: has a shot`)
			assert(shot.range >= 60, `{id} {step}: reaches far`)
			assert((data.damage[step] or 0) >= 1, `{id} {step}: hurts`)
		end
	end
	local shots = assert(Weapons.DATA.SunSpear.shots, "the staff throws")
	assert(shots[6].blast and not shots[1].blast, "the full spear bursts, a light one does not")

	-- who runs sideways is, for the server, up to 8 studs from where the thrower sees them
	local spear = shots[6].radius
	assert(Shots.width(spear, 28) >= 8, "the last blow strikes a runner beside its way")
	assert(Shots.width(spear, 3) == Shots.CLOSE, "but not who stands next to the thrower")
	assert(Shots.width(shots[1].radius, 100) == shots[1].radius, "a light shot stays thin")

	local eye, way = Vector3.zero, Vector3.new(0, 0, -1)
	local near, off = Vector3.new(0.5, 0, -40), Vector3.new(3, 0, -40)
	assert(Shots.pick(eye, way, { off, near }, 100) == near, "the foe nearest to the pointer")
	assert(Shots.pick(eye, way, { Vector3.new(10, 0, -40) }, 100) == nil, "not one far beside it")
	assert(Shots.pick(eye, way, { near }, 30) == nil, "not one behind the wall")
	assert(Shots.pick(eye, way, { Vector3.new(0, 0, 40) }, 100) == nil, "not one behind the eye")
end
