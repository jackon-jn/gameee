--!strict
-- The shark's body (art/mounts/shark.py): its tail beats faster and wider with speed, and the whole body bends into a turn.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SharkBones = require(ReplicatedStorage.Shared.SharkBones)
local Skinned = require(script.Parent.Skinned)

local MESH = "rbxassetid://0" -- PLACEHOLDER: the mesh once it is uploaded
local BEAT, BEAT_BY_SPEED = 2.2, 0.13 -- radians a second of the tail's beat when still, and more for each stud a second
local SWAY, SWAY_FAST = 0.5, 1 -- how much of WAVE it swings by, still and at full speed
-- The wave that runs down the body: radians to each side, and radians behind the head.
local WAVE: { [string]: { by: number, behind: number } } = {
	Head = { by = 0.05, behind = 0 },
	Mid = { by = 0.03, behind = 0.5 },
	Tail1 = { by = 0.12, behind = 1.1 },
	Tail2 = { by = 0.2, behind = 1.8 },
	Tail3 = { by = 0.32, behind = 2.6 },
}
-- Radians of bend for each radian a second of turning. The tail lags on the inside of the curve.
local BEND: { [string]: number } = { Head = 0.12, Tail1 = -0.08, Tail2 = -0.1, Tail3 = -0.1 }
local MAX_TURN = 2.5
local FIN_IDLE, FIN_BANK, FIN_LEAP = 0.08, 0.14, 0.45 -- radians the fins paddle, bank in a turn and spread in a leap

export type Body = { model: Model, bones: Skinned.Bones, phase: number }

local Shark = {}

local kind = Skinned.kind("Shark", MESH, SharkBones)
Shark.load = kind.load

function Shark.build(coat: string): Body?
	local model, bones = kind.build(coat)
	return if model then { model = model, bones = bones, phase = 0 } else nil
end

-- One frame. `share`: 0 still to 1 at its top speed; `turn`: radians a second to the left; `leap`: 0 in the water to 1
-- in the air.
function Shark.pose(body: Body, speed: number, share: number, turn: number, leap: number, dt: number)
	body.phase = (body.phase + dt * (BEAT + BEAT_BY_SPEED * speed)) % (2 * math.pi)
	local sway = SWAY + (SWAY_FAST - SWAY) * share
	local bend = math.clamp(turn, -MAX_TURN, MAX_TURN)
	local pose: { [string]: CFrame } = {}
	for name, wave in WAVE do
		local yaw = wave.by * sway * math.sin(body.phase - wave.behind) + (BEND[name] or 0) * bend
		pose[name] = CFrame.Angles(0, yaw, 0)
	end
	local paddle = FIN_IDLE * (1 - share) * math.sin(os.clock() * 1.7)
	pose.FinL = CFrame.Angles(0, 0, paddle + FIN_BANK * bend - FIN_LEAP * leap)
	pose.FinR = CFrame.Angles(0, 0, -paddle + FIN_BANK * bend + FIN_LEAP * leap)
	Skinned.pose(body.bones, pose)
end

return Shark
