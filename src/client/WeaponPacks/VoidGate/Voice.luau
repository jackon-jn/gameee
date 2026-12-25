--!strict
-- What the Void Gate sounds like: a low cut that is swallowed by the near door and comes back out of the far one, deeper
-- and hollow. Doors open on a pull of air and shut with a dull clap. Loudness and peaks were measured, volumes even them
-- out (docs/anims/voidgate.md).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)

local Voice = {}

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

-- Seconds of each blow at normal speed: the blade reaches the near door; it comes out of the far one.
local SEAMS = { { 0.38, 0.36 }, { 0.38, 0.36 }, { 0.2, 0.28 }, { 0.52, 0.5 }, { 0.72, 0.69 }, { 0.25, 9 } }

-- Plays `sound` in `wait` seconds; with `stop` it fades out at that second from now.
local function after(
	wait: number,
	at: BasePart | Vector3,
	sound: string,
	volume: number?,
	pitch: number?,
	stop: number?
)
	task.delay(math.max(wait, 0), function()
		if typeof(at) == "Instance" and not at.Parent then
			return
		end
		local made = Kit.play(sound, at, { volume = volume or 1, pitch = pitch or 1 })
		if made and stop then
			task.delay(math.max(stop - wait - 0.09, 0), function()
				TweenService:Create(made, TweenInfo.new(0.09), { Volume = 0 }):Play()
			end)
		end
	end)
end

function Voice.swing(held: Held, step: number, _clip: WeaponAnims.Clip, _heavy: boolean, speed: number)
	local seam = SEAMS[step]
	if not seam then
		return
	end
	local near, far = seam[1] / speed, seam[2] / speed
	local pitch = if step == 5 then 0.86 elseif step == 4 then 0.93 else 1 + (step - 1) * 0.03
	after(near - 0.15, held.root, "voidgate_cut", 1, pitch, near + 0.05) -- swallowed by the door
	after(near - 0.12, held.root, "voidgate_air", if step >= 4 then 1.2 else 0.9, pitch)
	if step < 6 then
		after(near - 0.16, held.root, "voidgate_open", if step >= 4 then 1 else 0.7, 1 + step * 0.03)
		after(far, held.root, "voidgate_far", if step >= 4 then 1.15 else 0.9, pitch)
		if step == 4 then
			after(far + 0.1, held.root, "voidgate_far", 0.9, 1.08)
		end
		after(near + 0.24, held.root, "voidgate_shut", if step == 5 then 1.1 else 0.6, 1.1 - step * 0.03)
	end
end

function Voice.hit(at: Vector3, step: number, heavy: boolean, _last: boolean)
	if step == 6 then
		return -- sounds in `storm`
	end
	Kit.play("voidgate_hit", at, { volume = if heavy then 1.2 else 1, pitch = if step == 5 then 0.9 else 1 })
	if step >= 4 then
		Kit.play("voidgate_deep", at, { volume = if step == 5 then 1.2 else 0.8 })
	end
end

-- The summon at `at`: the seconds of its cuts, of the great one, and at which everything shuts.
function Voice.storm(at: Vector3, beats: { number }, all: number, shuts: number)
	after(0, at, "voidgate_open", 1.3, 0.8)
	after(0, at, "voidgate_hold", 1, 1, shuts - 0.02)
	for i, beat in beats do
		after(beat - 0.1, at, "voidgate_far", 1, 0.94 + i * 0.07)
		after(beat, at, "voidgate_hit", 0.8, 0.96 + i * 0.05)
	end
	after(all - 0.12, at, "voidgate_cut", 1.4, 0.8)
	after(all - 0.08, at, "voidgate_far", 1.2, 0.8)
	after(shuts, at, "voidgate_shut", 1.4, 0.8)
	after(shuts, at, "voidgate_blow")
	after(shuts + 0.05, at, "voidgate_tail")
end

-- Off the back, or put there again.
function Voice.stow(root: BasePart, away: boolean)
	if away then
		after(0, root, "voidgate_shut", 0.6, 1.15)
	else
		after(0, root, "voidgate_open", 0.8, 1.1)
		after(0.12, root, "voidgate_air", 0.7, 1.05)
	end
end

function Voice.reveal(held: Held)
	after(0, held.root, "voidgate_open", 1.1, 0.95)
	after(0.12, held.root, "voidgate_cut", 0.9, 0.95, 0.5)
	after(0.36, held.root, "voidgate_open", 0.8, 1.08)
	after(0.45, held.root, "voidgate_far", 0.9, 0.95)
	after(0.6, held.root, "voidgate_cut", 1.1, 0.86)
	after(0.62, held.root, "voidgate_air", 1.2, 0.85)
	after(1.04, held.root, "voidgate_deep", 0.9)
	after(1.04, held.root, "voidgate_shut", 0.9, 0.9)
	after(1.06, held.root, "voidgate_tail", 0.6, 1.1)
end

function Voice.raise(held: Held)
	after(0, held.root, "voidgate_open", 0.9, 0.9)
	after(0.05, held.root, "voidgate_shut", 0.5, 1.2)
end

-- The eye was struck: "blockHit", "parry" or "guardBreak".
function Voice.struck(at: Vector3, kind: string)
	if kind == "guardBreak" then
		after(0, at, "voidgate_break", 1.2)
		after(0, at, "voidgate_shut", 1.4, 0.75)
	elseif kind == "parry" then
		after(0, at, "voidgate_guard", 1, 1.12)
		after(0, at, "voidgate_open", 1.2, 1.2)
		after(0.05, at, "voidgate_far", 1.1, 1.05)
	else
		after(0, at, "voidgate_guard")
		after(0.04, at, "voidgate_open", 0.8, 0.85)
	end
end

return Voice
