--!strict
-- The horse's body (art/mounts/horse.py), one mesh for every coat. The legs run as every four-legged creature's do
-- (Shared.Quadruped).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HorseBones = require(ReplicatedStorage.Shared.HorseBones)
local MountConfig = require(ReplicatedStorage.Shared.MountConfig)
local Quadruped = require(ReplicatedStorage.Shared.Quadruped)
local Skinned = require(script.Parent.Skinned)

local MESH = "rbxassetid://114415891775125"
-- Quadruped's stride for these two speeds looks right at the horse's own trot and gallop, which are much faster.
local TROT_AS, GALLOP_AS = 10.9, 30

-- A rear, on top of the standing pose: how far each joint turns at its height, in radians. The hind legs' turns are
-- worked out for Look's tilt, so the hooves stay flat on the ground.
local REAR: { [string]: number } = {
	Neck = -0.25,
	Head = -0.2,
	HipL = -0.84,
	KneeL = -0.52,
	HockL = 0.85,
	ToeL = -0.1,
	HipR = -0.68,
	KneeR = -0.59,
	HockR = 0.86,
	ToeR = -0.2,
	ShoulderL = 0.35,
	ElbowL = 1.1,
	WristL = -1.4,
	ShoulderR = 0.7,
	ElbowR = 0.7,
	WristR = -1.2,
}
local PAW_AT = 9 -- radians a second the fore legs beat the air with
local PAW_BY = 0.25

export type Body = { model: Model, bones: Skinned.Bones, phase: number, down: { boolean } }

local Horse = {}

local kind = Skinned.kind("Horse", MESH, HorseBones)
Horse.load = kind.load

function Horse.build(coat: string): Body?
	local model, bones = kind.build(coat)
	return if model then { model = model, bones = bones, phase = 0, down = { true, true, true, true } } else nil
end

-- One frame of the legs, neck and tail at `speed`. `rear`: 0 on four legs to 1 at its height; `leap`: 0 on the ground
-- to 1 in a jump. Returns how many hooves came down.
function Horse.pose(body: Body, row: MountConfig.Mount, speed: number, rear: number, leap: number, dt: number): number
	local trot, gallop = row.trot, row.gallop
	local as = if speed <= trot
		then TROT_AS * speed / trot
		else math.map(math.min(speed, gallop), trot, gallop, TROT_AS, GALLOP_AS)
	body.phase = Quadruped.advance(body.phase, as, dt)
	local clock = os.clock()
	local pose = Quadruped.pose(HorseBones.bones, { speed = as, phase = body.phase, clock = clock, leap = leap })
	if rear > 0 then
		for name, angle in REAR do
			pose[name] *= CFrame.Angles(angle * rear, 0, 0)
		end
		local paw = PAW_BY * rear * math.sin(clock * PAW_AT)
		pose.ShoulderL *= CFrame.Angles(paw, 0, 0)
		pose.ShoulderR *= CFrame.Angles(-paw, 0, 0)
	end
	Skinned.pose(body.bones, pose)

	local steps = 0
	for leg in Quadruped.LEGS do
		local _, _, _, down = Quadruped.foot(leg, body.phase, as)
		if down and not body.down[leg] then
			steps += 1
		end
		body.down[leg] = down
	end
	return steps
end

return Horse
