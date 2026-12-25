--!strict
-- The sounds of the Dawnbreaker: deep, slow anime swings for a heavy blade, and ice that cracks where light breaks.
-- No ringing steel and no bells. Every sound starts so that its loudest moment falls on the frame it belongs to.
local Client = script.Parent.Parent.Parent
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local Kit = require(Client.FireballFx.Kit)

local Sounds = {}

-- { id, volume, lowest pitch, highest pitch, seconds, skipped at the start }; several rows are versions of one sound
local ROLES: { [string]: { any } } = {
	dawn_swing = {
		{ 125914564702009, 0.4, 0.92, 0.98, 1.1, 0.2 },
		{ 101266427032050, 0.4, 0.92, 0.98, 1.1, 0.05 },
		{ 84894992438545, 0.4, 0.92, 0.98, 1.1, 0.16 },
	},
	dawn_swing_heavy = { { 122112361752859, 0.32, 0.84, 0.9, 1.6, 0 } },
	dawn_cut = { { 98749772820616, 0.2, 0.95, 1.03, 1, 0.08 } },
	dawn_deep = { { 106081762734494, 0.42, 0.78, 0.84, 1, 0 } },
	dawn_hit = { { 71128138474918, 0.4, 0.95, 1.02, 1, 0 }, { 135684905149041, 0.38, 0.95, 1.02, 1, 0 } },
	dawn_body = { { 9126009571, 0.4, 0.95, 1.05, 0.6, 0 } },
	dawn_crack = { { 76785701534748, 0.5, 0.9, 1, 1, 0.04 }, { 119574371160367, 0.4, 0.9, 1, 1, 0 } },
	dawn_break = { { 102991829571794, 0.45, 0.85, 0.9, 1.6, 0 } },
	dawn_boom = { { 18161765002, 0.32, 0.85, 0.9, 2.2, 0.02 } },
	dawn_rise = { { 104978317706432, 0.35, 1, 1, 1.35, 0.33 } },
	dawn_block = { { 80946006696161, 0.4, 0.88, 0.94, 1, 0.02 } },
}
for role, rows in ROLES do
	local all = Kit.SOUNDS :: any
	all[role] = rows
end

-- Seconds into each sound at which it is loudest.
local PEAK, HEAVY_PEAK, RISE_PEAK = 0.26, 0.1, 1.1

-- Everything together: at full level fast blows overlap and clip.
local LEVEL = 0.65

function Sounds.play(role: string, at: Vector3 | BasePart, volume: number, pitch: number?)
	Kit.play(role, at, { volume = volume * LEVEL, pitch = pitch or 1 })
end

local function after(wait: number, root: BasePart, role: string, volume: number, pitch: number?)
	task.delay(math.max(wait, 0), function()
		if root.Parent then
			Sounds.play(role, root, volume, pitch)
		end
	end)
end

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

local voice = {}

-- Each blow of the combo sounds a little deeper than the one before, as more of the blade is there.
function voice.swing(held: Held, step: number, clip: WeaponAnims.Clip, heavy: boolean, speed: number)
	for _, stroke in SlashPath.strokes(clip) do
		local fastest = (stroke.from + stroke.to) / 2 / speed
		after(fastest - PEAK, held.root, "dawn_swing", if heavy then 1 else 0.85, 1.04 - step * 0.02)
		after(fastest - PEAK, held.root, "dawn_cut", if heavy then 0.8 else 1)
		if heavy then
			after(fastest - HEAVY_PEAK, held.root, "dawn_swing_heavy", 1)
		end
	end
end

function voice.hit(at: Vector3, _step: number, heavy: boolean, last: boolean)
	Sounds.play("dawn_hit", at, if heavy then 1 else 0.7, if heavy then 0.88 else 1)
	Sounds.play("dawn_body", at, if heavy then 1 else 0.6)
	if heavy then
		Sounds.play("dawn_deep", at, 1)
	end
	if heavy and not last then
		Sounds.play("dawn_crack", at, 0.6, 0.9)
	end
end

function voice.reveal(held: Held)
	after(1.1 - RISE_PEAK, held.root, "dawn_rise", 0.9)
	after(0.62, held.root, "dawn_crack", 0.4, 1.1)
	after(1.1, held.root, "dawn_break", 0.7)
	after(1.1, held.root, "dawn_boom", 0.6)
	after(1.3, held.root, "dawn_swing_heavy", 0.8)
end

function voice.stow(root: BasePart, away: boolean)
	after(0, root, "dawn_swing", if away then 0.45 else 0.8, if away then 0.85 else 0.95)
	after(if away then 0.25 else 0.16, root, "dawn_crack", 0.3, 1.1)
end

function voice.raise(held: Held)
	after(0, held.root, "dawn_swing", 0.5, 1.05)
end

Sounds.voice = voice

return Sounds
