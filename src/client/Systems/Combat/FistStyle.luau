--!strict
-- The bare-hand style's body (spec: docs/anims/fists.md): which Shared.FistClips clip plays on a character holding a
-- `bare` weapon, how the clips fade over the movement pose, and the block. Systems/Combat starts the clips; CharacterAnims
-- asks for the stance's own idle and strides and calls pose() once its whole-body pose is ready.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MoveAnims = require(ReplicatedStorage.Shared.MoveAnims)
local Weapons = require(ReplicatedStorage.Shared.Weapons)

local FistStyle = {}

local FADE_IN, FADE_OUT = 0.05, 0.1 -- seconds, one-shot clips
local BLOCK_IN, BLOCK_OUT = 0.1, 0.15

-- Seconds each clip plays before it fades (the pack cuts its blows at the attack lock), and when the fists leave a trail.
local fists = Weapons.DATA.Fists
type Shot = { stop: number, trail: { number }? }
local SHOTS: { [string]: Shot } = {
	punch1 = { stop = fists.gaps[1], trail = { 0.06, 0.22, 0.43, 0.55 } },
	punch2 = { stop = fists.endLag, trail = { 0.06, 0.28, 0.42, 0.55 } },
	lunge = { stop = Weapons.skillTime(fists.skill), trail = { 0.38, 0.55 } },
	fistEquip = { stop = MoveAnims.length("fistEquip") },
	blockHit = { stop = MoveAnims.length("blockHit") },
	guardBreak = { stop = Weapons.GUARD.broken },
	hurt1 = { stop = MoveAnims.length("hurt1") },
	hurt2 = { stop = MoveAnims.length("hurt2") },
}

type Playing = { name: string, t: number, w: number, over: boolean }
type Body = { shots: { Playing }, block: number }
local bodies: { [Model]: Body } = setmetatable({}, { __mode = "k" }) :: any

local function bodyOf(char: Model): Body
	local b = bodies[char]
	if not b then
		b = { shots = {}, block = 0 }
		bodies[char] = b
	end
	return b
end

-- The character fights bare-handed: it holds a Tool whose weapon is `bare`.
function FistStyle.on(char: Model): boolean
	local tool = char:FindFirstChildOfClass("Tool")
	local name = tool and tool:GetAttribute("Weapon")
	local data = if type(name) == "string" then Weapons.DATA[name] else nil
	return data ~= nil and data.bare == true
end

-- Clip names for standing, walking and running.
function FistStyle.gaits(char: Model): (string, string, string)
	if FistStyle.on(char) then
		return "fistIdle", "fistWalk", "fistRun"
	end
	return "idle", "walk", "run"
end

-- Starts a one-shot clip; whatever was playing fades out under it.
function FistStyle.play(char: Model, name: string)
	local b = bodyOf(char)
	for _, shot in b.shots do
		shot.over = true
	end
	table.insert(b.shots, { name = name, t = 0, w = 0, over = false })
end

function FistStyle.clear(char: Model)
	bodies[char] = nil
end

-- Steps the clips and lays them over `pose`. `frozen` holds the clip clocks (hit-stop). Second result: trails on.
function FistStyle.pose(
	char: Model,
	pose: MoveAnims.Pose,
	blocking: boolean,
	frozen: boolean,
	weight: number,
	dt: number
): (MoveAnims.Pose, boolean)
	local b = bodyOf(char)
	b.block = math.clamp(b.block + (if blocking then dt / BLOCK_IN else -dt / BLOCK_OUT), 0, 1)
	pose = MoveAnims.mix(pose, MoveAnims.sample("block", 0), b.block * weight)
	local trail = false
	for i = #b.shots, 1, -1 do
		local shot = b.shots[i]
		local info = SHOTS[shot.name]
		if not frozen then
			shot.t += dt
		end
		shot.over = shot.over or shot.t >= info.stop
		shot.w = math.clamp(shot.w + (if shot.over then -dt / FADE_OUT else dt / FADE_IN), 0, 1)
		if shot.over and shot.w <= 0 then
			table.remove(b.shots, i)
		end
	end
	for _, shot in b.shots do
		pose = MoveAnims.mix(pose, MoveAnims.sample(shot.name, shot.t), shot.w * weight)
		local windows = SHOTS[shot.name].trail
		if windows and not shot.over then
			for k = 1, #windows, 2 do
				trail = trail or (shot.t >= windows[k] and shot.t <= windows[k + 1])
			end
		end
	end
	return pose, trail and weight > 0.5
end

return FistStyle
