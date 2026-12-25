--!strict
-- The sounds of Zero Second: a short dry cut, a second small one when the cut lands, and a summon that goes quiet
-- before its ten cuts land. All from Roblox's public library (docs/CREDITS.md).
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local Numbers = require(ReplicatedStorage.Shared.WeaponPacks.ZeroSecond)

local Kit = require(script.Parent.Parent.Parent.FireballFx.Kit)

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

local STORM = 6
local CLICK = 1.13 -- the sword is back in its sheath and time starts again

-- id, volume, pitch from, pitch to, second it ends, second it starts
Kit.SOUNDS.zerosecond_cut = {
	{ 73092726819790, 0.23, 0.97, 1.05, 0.66, 0.06 },
	{ 138197788197920, 0.2, 0.97, 1.05, 0.61, 0.1 },
	{ 83608346371642, 0.235, 0.97, 1.05, 0.66, 0.12 },
}
Kit.SOUNDS.zerosecond_hit =
	{ { 105869039864784, 0.148, 0.97, 1.04, 0.8, 0 }, { 132354344865638, 0.135, 0.97, 1.04, 0.7, 0.01 } }
Kit.SOUNDS.zerosecond_land =
	{ { 81987632785789, 0.155, 0.97, 1.05, 0.8, 0.05 }, { 102007042444066, 0.155, 0.97, 1.05, 0.8, 0.05 } }
Kit.SOUNDS.zerosecond_freeze = { { 9120061266, 0.44, 1, 1, 1.15, 0.03 } }
Kit.SOUNDS.zerosecond_iai = { { 99190005176058, 0.48, 1, 1, 0.9, 0 } }
Kit.SOUNDS.zerosecond_rapid = { { 118948126704998, 0.42, 1, 1, 1.6, 0 } }
Kit.SOUNDS.zerosecond_final = { { 122932269047953, 0.38, 1, 1, 1.9, 0.04 } }
Kit.SOUNDS.zerosecond_deep = { { 123215208581793, 0.95, 1, 1, 0.76, 0.02 } }
Kit.SOUNDS.zerosecond_click = { { 84520031569511, 0.34, 0.9, 0.93, 0.29, 0 } }
Kit.SOUNDS.zerosecond_parry = { { 88860023597642, 0.4, 1, 1, 1.1, 0.03 } }
Kit.SOUNDS.zerosecond_draw = { { 96135627921199, 0.26, 0.98, 1.03, 0.8, 0.02 } }
Kit.SOUNDS.zerosecond_vanish = { { 86477582722910, 0.36, 1, 1.03, 0.9, 0 } }

local Voice = {}

-- Loads every sound and keeps one of each: a sound that still has to load is heard long after its blow.
function Voice.warm()
	local kept = {}
	for role, variants in Kit.SOUNDS do
		if role:match("^zerosecond_") then
			for _, variant in variants do
				local sound = Instance.new("Sound")
				sound.Name = "ZeroSecondKept"
				sound.SoundId = `rbxassetid://{variant[1]}`
				sound.Parent = SoundService
				table.insert(kept, sound)
			end
		end
	end
	ContentProvider:PreloadAsync(kept)
end

-- `sound` after `wait` seconds, faded out by second `stop` (both counted from now)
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
		local made = Kit.play(`zerosecond_{sound}`, at, { volume = volume or 1, pitch = pitch or 1 })
		if made and stop then
			task.delay(math.max(stop - wait - 0.09, 0), function()
				TweenService:Create(made, TweenInfo.new(0.09), { Volume = 0 }):Play()
			end)
		end
	end)
end

function Voice.swing(held: Held, step: number, clip: WeaponAnims.Clip, _heavy: boolean, speed: number)
	if step == STORM then
		return
	end
	for i, stroke in SlashPath.strokes(clip) do
		local fastest = (stroke.from + stroke.to) / 2 / speed
		after(
			fastest - 0.08,
			held.root,
			"cut",
			if step >= 4 then 1.08 else 1,
			(if step >= 4 then 0.92 else 1) + 0.05 * (i - 1)
		)
	end
end

function Voice.hit(at: Vector3, step: number, heavy: boolean, _last: boolean)
	if step ~= STORM then
		after(0, at, "hit", if heavy then 1.1 else 1, if heavy then 0.9 else 1)
	end
end

-- a cut that hung in the air lands
function Voice.land(at: Vector3, big: boolean)
	after(0, at, "land", if big then 1.2 else 1, if big then 0.92 else 1)
end

function Voice.storm(at: Vector3, sword: BasePart)
	local burst = Numbers.powers.burst.storm
	after(0, sword, "iai")
	after(0.1, sword, "vanish")
	after(0.16, at, "freeze", 1, 1, 1.02)
	after(CLICK - 0.03, sword, "click")
	after(CLICK, at, "rapid", 1, 1, burst.delay)
	after(burst.delay - 0.02, at, "final")
	after(burst.delay - 0.02, at, "deep")
end

function Voice.reveal(held: Held)
	for i = 1, 7 do
		after(0.06 + 0.105 * (i - 1), held.root, "land", 0.7 + 0.08 * i, 0.9 + 0.05 * i, 0.06 + 0.105 * (i - 1) + 0.16)
	end
	after(0.86, held.root, "vanish")
	after(1.04, held.root, "draw", 1.25)
	after(1.05, held.root, "deep", 0.45, 1.15)
end

function Voice.stow(root: BasePart, away: boolean)
	if away then
		after(0, root, "click", 0.6)
	else
		after(0.12, root, "draw", 0.8)
	end
end

function Voice.raise(held: Held)
	after(0, held.root, "cut", 0.55, 1.12)
end

function Voice.struck(at: Vector3, kind: string)
	if kind == "parry" then
		after(0, at, "parry")
		after(0.3, at, "land")
		after(0.36, at, "land", 1.1, 0.92)
	elseif kind == "guardBreak" then
		after(0, at, "hit", 1.05, 0.8)
		after(0.03, at, "deep", 0.33)
	else
		after(0, at, "hit", 0.9, 1.12)
	end
end

return Voice
