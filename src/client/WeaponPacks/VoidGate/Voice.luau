--!strict
-- What the Void Gate sounds like: a low cut that is swallowed by the near door and comes back out of the far one, deeper
-- and hollow. Doors open on a pull of air and shut with a dull clap. Loudness and peaks were measured, volumes even them
-- out (docs/anims/voidgate.md).
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)

local Voice = {}

-- Public Roblox sounds, chosen by measurement (docs/anims/voidgate.md): deep anime swings and slow heavy air, no steel.
-- { id, volume, pitch from, pitch to, end (s), skip (s) }; the volume evens out how loud each recording is.
-- the blade, on its way into a door
Kit.SOUNDS.voidgate_cut = {
	{ 136694799116695, 0.25, 0.94, 1.02, 0.9, 0 },
	{ 87664014193053, 0.5, 0.94, 1.02, 0.9, 0.02 },
	{ 137704256423050, 0.26, 0.86, 0.94, 0.63, 0.12 },
}
-- the weight of the haft
Kit.SOUNDS.voidgate_air = {
	{ 128243710043038, 0.3, 0.92, 1, 0.9, 0.18 },
	{ 112611832797358, 0.3, 0.92, 1, 0.9, 0.18 },
}
-- a hole opens
Kit.SOUNDS.voidgate_open = {
	{ 134847459602515, 0.26, 0.97, 1.05, 1.29, 0.1 },
	{ 80149824717704, 0.26, 0.97, 1.05, 1.23, 0.1 },
	{ 120680609141430, 0.26, 0.97, 1.05, 1.4, 0.1 },
}
-- and shuts
Kit.SOUNDS.voidgate_shut = {
	{ 84148183675350, 0.92, 0.97, 1.05, 1.06, 0.2 },
	{ 122456159353973, 0.45, 0.97, 1.05, 1.6, 0.3 },
	{ 100036024295984, 0.18, 0.97, 1.05, 1.35, 0.45 },
}
-- the blade, out of the far door
Kit.SOUNDS.voidgate_far = {
	{ 137704256423050, 0.28, 1, 1.08, 0.63, 0.12 },
	{ 135403507559402, 0.72, 0.96, 1.04, 1.2, 0.12 },
	{ 85398521321816, 0.24, 0.96, 1.04, 1.3, 0.6 },
}
Kit.SOUNDS.voidgate_hit = {
	{ 89417447908239, 0.2, 0.94, 1.02, 0.45, 0 },
	{ 123603846132649, 0.31, 0.94, 1.02, 0.74, 0 },
}
-- the body of a heavy blow
Kit.SOUNDS.voidgate_deep = {
	{ 105687390757163, 0.36, 0.96, 1.04, 1.6, 0 },
	{ 1837830084, 0.26, 0.96, 1.04, 1.4, 0 },
}
-- the ring of open doors
Kit.SOUNDS.voidgate_hold = { { 115844453107596, 0.7, 0.96, 1, 5, 0.1 } }
-- all doors shut at once
Kit.SOUNDS.voidgate_blow = { { 79846925854744, 0.26, 0.97, 1.02, 4.6, 0 } }
Kit.SOUNDS.voidgate_tail = { { 100622884640901, 0.35, 0.9, 1, 2, 0 } }
-- the eye of the block
Kit.SOUNDS.voidgate_guard = {
	{ 127154353843396, 0.22, 0.95, 1.03, 0.63, 0.08 },
	{ 121994768439334, 0.42, 0.95, 1.03, 1.19, 0 },
}
Kit.SOUNDS.voidgate_break = { { 113369851264002, 0.24, 0.95, 1, 1.5, 0 } }

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

-- Seconds of each blow at normal speed: the blade reaches the near door; it comes out of the far one.
local SEAMS = { { 0.38, 0.36 }, { 0.38, 0.36 }, { 0.2, 0.28 }, { 0.52, 0.5 }, { 0.72, 0.69 }, { 0.25, 9 } }

-- Loads every sound and keeps one of each: a sound that still has to load is heard long after its blow.
function Voice.warm()
	local kept: { Instance } = {}
	for role, variants in Kit.SOUNDS do
		if string.find(role, "^voidgate_") then
			for _, variant in variants do
				local sound = Instance.new("Sound")
				sound.Name = "VoidGateKept"
				sound.SoundId = `rbxassetid://{variant[1]}`
				sound.Parent = SoundService
				table.insert(kept, sound)
			end
		end
	end
	ContentProvider:PreloadAsync(kept)
end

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
	after(near - 0.15, held.root, "voidgate_cut", 0.75, pitch, near + 0.05) -- swallowed by the door
	after(near - 0.12, held.root, "voidgate_air", if step >= 4 then 0.95 else 0.7, pitch)
	if step < 6 then
		after(near - 0.16, held.root, "voidgate_open", if step >= 4 then 0.75 else 0.5, 1 + step * 0.03)
		after(far, held.root, "voidgate_far", if step >= 4 then 0.95 else 0.7, pitch)
		if step == 4 then
			after(far + 0.1, held.root, "voidgate_far", 0.7, 1.08)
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
	after(all - 0.05, at, "voidgate_cut", 1.2, 0.8) -- a breath of quiet after the last beat
	after(all - 0.03, at, "voidgate_far", 1, 0.8)
	after(shuts, at, "voidgate_shut", 1.1, 0.8)
	after(shuts, at, "voidgate_blow", 1)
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
		after(0, at, "voidgate_guard", 0.8)
		after(0.04, at, "voidgate_open", 0.8, 0.85)
	end
end

return Voice
