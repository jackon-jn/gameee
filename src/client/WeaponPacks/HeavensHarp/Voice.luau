--!strict
-- Sounds of Heaven's Harp. A shot is a deep plucked string with air behind it, and each blow of the combo plucks the next
-- note of one scale, so that the six of them make a phrase; the last chord is all of them at once, with a wall of bass.
local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Kit = require(script.Parent.Parent.Parent.FireballFx.Kit)

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

local Voice = {}

-- { id, volume, pitch from, pitch to, end (s), skip (s) }; the volumes bring every role to its level in the mix, because the
-- recordings themselves differ up to nine times in loudness, and the skips cut the silence before a sound starts. The pitches
-- of pluck, ring and sweep are tuned to the string, which sounds at 102 Hz.
Kit.SOUNDS.heavensharp_pluck = { { 9120433172, 1.2, 1.07, 1.08, 2, 0.01 } }
Kit.SOUNDS.heavensharp_string = { { 9117323019, 0.5, 0.99, 1.01, 3, 0.05 } }
Kit.SOUNDS.heavensharp_bow = {
	{ 93346367723943, 0.57, 0.95, 1.03, 1, 0.08 },
	{ 103525597768071, 0.69, 0.95, 1.03, 1, 0.06 },
}
Kit.SOUNDS.heavensharp_air = {
	{ 119573908217733, 0.19, 0.94, 1, 1, 0.09 },
	{ 78273133575207, 0.19, 0.94, 1, 1, 0.01 },
	{ 90425047148501, 0.32, 0.94, 1, 1, 0.31 },
}
Kit.SOUNDS.heavensharp_hit = {
	{ 120917326002370, 0.25, 0.92, 0.97, 1, 0.03 },
	{ 120917326002370, 0.25, 0.98, 1.03, 1, 0.03 },
	{ 120917326002370, 0.25, 1.04, 1.09, 1, 0.03 },
}
Kit.SOUNDS.heavensharp_ring = { { 9117324437, 0.69, 1.055, 1.07, 2, 0.34 } }
Kit.SOUNDS.heavensharp_sweep = { { 1840525342, 1.01, 0.98, 0.98, 2.2, 0.28 } }
Kit.SOUNDS.heavensharp_roll = { { 9120704346, 0.5, 0.9, 0.95, 2, 0.16 } }
Kit.SOUNDS.heavensharp_boom = { { 9119382258, 0.38, 0.92, 0.96, 4, 0.12 } }
Kit.SOUNDS.heavensharp_snap = { { 76971233996141, 0.45, 0.95, 1.05, 1, 0.03 } }

-- The scale: D, A, D, E, A, D (an open fifth, so that every pair of notes is a chord)
local NOTE = { 0.5, 0.75, 1, 1.125, 0.75, 0.5 }
local RELEASE: { { number } } = { { 0.28 }, { 0.3 }, { 0.48, 0.68 }, { 0.5 }, { 0.78 }, { 1.22 } }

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

-- One plucked note: the string, its lower octave and what rings on.
local function pluck(wait: number, at: BasePart | Vector3, note: number, volume: number)
	after(wait, at, "heavensharp_pluck", volume, note)
	after(wait, at, "heavensharp_pluck", volume * 0.6, note * 1.5)
	after(wait, at, "heavensharp_string", volume * 0.7, note)
end

function Voice.swing(held: Held, step: number, _: any, heavy: boolean, speed: number)
	local releases: { number } = RELEASE[step] or {}
	for i, release in releases do
		local at, note = release / speed, NOTE[step]
		pluck(at, held.root, if i == 2 then note * 1.25 else note, if heavy then 1.2 else 0.6)
		after(at, held.root, "heavensharp_bow", if heavy then 1.2 else 0.6, if heavy then 0.85 else 1)
		after(at, held.root, "heavensharp_air", if heavy then 1.2 else 0.6, if heavy then 0.8 else 1)
	end
end

function Voice.hit(at: Vector3, step: number, heavy: boolean, _: boolean)
	if step == 6 then
		return -- the storm has its own
	end
	after(0, at, "heavensharp_hit", if heavy then 1.2 else 0.65, if heavy then 0.85 else 1)
	after(0, at, "heavensharp_ring", 0.6, NOTE[step])
	if heavy then
		after(0, at, "soul_thump")
	end
end

function Voice.storm(at: Vector3)
	after(0, at, "heavensharp_sweep")
	for i, beat in { 0.4, 0.65, 0.9 } do
		pluck(beat, at, ({ 0.5, 0.75, 1 })[i], 0.9)
		after(beat, at, "heavensharp_hit", 0.8, 1.1 - i * 0.08)
	end
	after(0.95, at, "heavensharp_roll")
	pluck(1.35, at, 0.5, 1.4)
	pluck(1.35, at, 0.375, 1.2)
	after(1.35, at, "heavensharp_boom")
	after(1.35, at, "heavensharp_hit", 1.4, 0.7)
end

function Voice.reveal(held: Held)
	for i, beat in { 0.34, 0.66 } do
		pluck(beat, held.root, ({ 0.5, 0.75 })[i], 0.8)
	end
	after(0.1, held.root, "heavensharp_sweep", 0.7)
	pluck(1.1, held.root, 0.5, 1.1)
	pluck(1.1, held.root, 1, 0.7)
	after(1.1, held.root, "heavensharp_hit", 0.8, 0.8)
end

function Voice.stow(root: BasePart, away: boolean)
	pluck(if away then 0.25 else 0.2, root, if away then 0.5 else 0.75, 0.6)
end

function Voice.raise(held: Held)
	after(0, held.root, "heavensharp_snap", 0.5, 0.7)
end

function Voice.struck(at: Vector3, kind: string)
	if kind == "parry" then
		pluck(0, at, 1, 1)
		pluck(0, at, 1.5, 0.8)
		after(0, at, "heavensharp_hit", 1, 1.1)
	elseif kind == "guardBreak" then
		after(0, at, "heavensharp_snap", 1, 0.8)
		after(0.07, at, "heavensharp_snap", 0.7, 1.1)
		after(0, at, "heavensharp_string", 1, 0.6)
	else
		after(0, at, "heavensharp_string", 0.7, 0.8, 0.35)
		after(0, at, "heavensharp_hit", 0.7, 1.05)
	end
end

-- Keeps one silent Sound of every id: a sound that nobody holds is loaded again at each use, and a pluck would come late.
function Voice.warm()
	local kept: { Instance } = {}
	for role, variants in Kit.SOUNDS do
		if string.find(role, "heavensharp_", 1, true) then
			for _, variant in variants do
				local sound = Instance.new("Sound")
				sound.Name = role
				sound.SoundId = `rbxassetid://{variant[1]}`
				sound.Parent = SoundService
				table.insert(kept, sound)
			end
		end
	end
	ContentProvider:PreloadAsync(kept)
end

return Voice
