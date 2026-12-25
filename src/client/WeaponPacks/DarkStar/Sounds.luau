--!strict
-- The sounds of the Dark Star: very low, slow anime swings of a great weight, a breath that is sucked in before each blow
-- lands, and a deep boom. Every sound starts so that its loudest moment falls on the frame it belongs to.
local Client = script.Parent.Parent.Parent
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local Kit = require(Client.FireballFx.Kit)

local Sounds = {}

-- { id, volume, lowest pitch, highest pitch, where it ends, where it starts (seconds) }; several rows are versions of one sound
local ROLES: { [string]: { any } } = {
	star_swing = {
		{ 134066185188186, 0.54, 0.84, 0.9, 0.8, 0 },
		{ 139582422113357, 0.5, 0.86, 0.92, 0.9, 0.05 },
		{ 125214423747997, 0.5, 0.84, 0.9, 1, 0.05 },
	},
	star_swing_low = { { 89567193593793, 0.33, 0.8, 0.86, 1, 0.05 } },
	star_hit = {
		{ 99972181998608, 0.33, 0.86, 0.94, 0.9, 0 },
		{ 112891149928058, 0.35, 0.86, 0.94, 0.9, 0.08 },
		{ 116960797667774, 0.37, 0.84, 0.92, 0.9, 0 },
	},
	star_thud = { { 131676557250221, 0.41, 0.94, 1.04, 1.3, 0.05 } },
	star_gulp = { { 126040226110628, 0.4, 0.9, 1, 0.6, 0 } },
	star_breath = { { 113937961690986, 0.4, 1, 1.05, 1.25, 0.35 } },
	star_slam = { { 80574840621104, 0.36, 0.9, 0.96, 2, 0.12 } },
	star_open = { { 72594294649022, 0.35, 0.95, 1, 1.4, 0.05 } },
	star_beat = { { 121735188504074, 0.3, 0.96, 1, 1.1, 0.3 } },
	star_implode = { { 96643104586269, 0.37, 1, 1, 0.95, 0.5 } },
	star_burst = { { 102168970097249, 0.41, 0.92, 0.96, 2.6, 0 } },
	star_sub = { { 140444772783725, 0.32, 0.95, 1, 1.6, 0 } },
	star_glitter = { { 90789171931196, 0.3, 0.9, 1, 1, 0 } },
	star_rise = { { 9126102694, 0.5, 1, 1, 1.2, 0.1 } },
	star_block = { { 111429617292131, 0.6, 0.8, 0.88, 0.8, 0 } },
}
for role, rows in ROLES do
	local all = Kit.SOUNDS :: any
	all[role] = rows
end

-- Seconds into each sound at which it is loudest.
local PEAK, LOW_PEAK = 0.27, 0.2

-- Plays a sound of the hammer. The last 0.25 s fade out, for most of the files are longer than they may last here.
function Sounds.play(role: string, at: Vector3 | BasePart, volume: number, pitch: number?)
	local sound = Kit.play(role, at, { volume = volume, pitch = pitch or 1 })
	local row = ROLES[role][1]
	if sound then
		local lasts = math.max((row[5] - row[6]) / sound.PlaybackSpeed - 0.1, 0)
		local fade = TweenInfo.new(0.25, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, lasts)
		TweenService:Create(sound, fade, { Volume = 0 }):Play()
	end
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

-- Each blow sounds a little deeper than the one before: the head has grown heavier.
function voice.swing(held: Held, step: number, clip: WeaponAnims.Clip, heavy: boolean, speed: number)
	for _, stroke in SlashPath.strokes(clip) do
		local fastest = (stroke.from + stroke.to) / 2 / speed
		after(fastest - PEAK, held.root, "star_swing", if heavy then 1 else 0.85, 1.05 - step * 0.03)
		if heavy then
			after(fastest - LOW_PEAK, held.root, "star_swing_low", 0.9)
		end
	end
end

function voice.hit(at: Vector3, _step: number, heavy: boolean, last: boolean)
	Sounds.play("star_hit", at, if heavy then 1 else 0.75, if heavy then 0.9 else 1)
	Sounds.play("star_thud", at, if heavy then 1 else 0.7)
	if not last then
		Sounds.play("star_gulp", at, if heavy then 0.7 else 0.45)
	end
end

function voice.reveal(held: Held)
	after(0.05, held.root, "star_rise", 0.9)
	for i = 1, 7 do -- the plates lock, each a little higher
		after(0.4 + 0.075 * i, held.root, "star_thud", 0.3 + 0.03 * i, 1 + 0.05 * i)
	end
	after(0.93, held.root, "star_hit", 0.8, 0.9)
	after(0.95, held.root, "star_burst", 0.4, 1.1)
	after(1.07, held.root, "star_slam", 0.85)
end

function voice.stow(root: BasePart, away: boolean)
	after(0, root, "star_breath", if away then 0.45 else 0.8, if away then 0.85 else 1.1)
	if not away then
		after(0.12, root, "star_thud", 0.45, 1.1)
	end
end

function voice.raise(held: Held)
	after(0, held.root, "star_breath", 0.6, 0.9)
end

Sounds.voice = voice

return Sounds
