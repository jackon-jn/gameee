--!strict
-- What the Demon Hands sound like: dull heavy air, a punch in the chest, and the low voice of the thing behind the
-- wielder. Every punch is heard twice, the second time bigger. Loudness and peaks were measured
-- (docs/anims/demonhands.md).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)

local ECHO = 0.09 -- seconds the demon arm comes after the wielder's own

local Voice = {}

-- id, volume, pitch from, to, end (s), skip (s)
Kit.SOUNDS.demonhands_air = { -- a fist through the air, loudest 0.08 s in
	{ 9120728815, 0.5, 0.97, 1.04, 0.4, 0.05 },
	{ 9120728883, 0.52, 0.97, 1.04, 0.4, 0.05 },
	{ 9120729339, 0.55, 0.97, 1.04, 0.4, 0.05 },
}
Kit.SOUNDS.demonhands_heave = { { 7655466603, 0.42, 0.95, 1, 0.5, 0.05 } } -- the big arm, loudest 0.15 s in
Kit.SOUNDS.demonhands_whirl = { { 101170533603090, 0.42, 0.97, 1.02, 0.85, 0.08 } } -- the wind-up, loudest 0.28 s in
Kit.SOUNDS.demonhands_hit = {
	{ 71854224710325, 0.23, 0.97, 1.05, 0.4, 0.1 },
	{ 123732376743848, 0.28, 0.97, 1.05, 0.4, 0.09 },
	{ 107296425487856, 0.48, 0.95, 1.02, 0.5, 0.2 },
}
Kit.SOUNDS.demonhands_deep = { -- the demon fist lands
	{ 82235785832022, 0.3, 0.9, 0.96, 0.5, 0.1 },
	{ 105976828307070, 0.3, 0.92, 0.98, 0.6, 0.12 },
}
Kit.SOUNDS.demonhands_growl = {
	{ 9114628321, 1, 0.8, 0.88, 1.35, 0.1 },
	{ 9114628818, 1, 0.8, 0.88, 1.6, 0.1 },
}
Kit.SOUNDS.demonhands_snarl = { { 9113973119, 0.9, 0.78, 0.86, 0.7, 0.2 } }
Kit.SOUNDS.demonhands_roar = { { 101674940179661, 0.36, 0.78, 0.82, 1.9, 0.18 } } -- loudest 0.4 s in
Kit.SOUNDS.demonhands_ground = { { 9084156351, 0.42, 0.92, 0.98, 1.2, 0.06 } } -- loudest 0.1 s in
Kit.SOUNDS.demonhands_blast = { { 98753363372264, 0.42, 0.86, 0.9, 1.6, 0.04 } } -- loudest 0.1 s in
Kit.SOUNDS.demonhands_rumble = { { 123723469243549, 0.6, 0.85, 0.9, 1.6, 0.2 } }
Kit.SOUNDS.demonhands_stones = { { 9118608146, 1.6, 0.8, 0.95, 0.9, 0 } }
Kit.SOUNDS.demonhands_dark = { { 133257551118600, 0.75, 0.86, 0.9, 1.5, 0 } } -- grows for 0.8 s

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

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

function Voice.swing(held: Held, step: number, clip: WeaponAnims.Clip, _heavy: boolean, speed: number)
	for i, stroke in SlashPath.strokes(clip) do
		if step == 6 and i > 1 then
			break -- the fists of the storm sound in `storm`
		end
		local fastest = (stroke.from + stroke.to) / 2 / speed
		local pitch = 1 + (step - 1) * 0.015
		after(fastest - 0.08, held.root, "demonhands_air", 1, pitch)
		if step == 5 then
			after(fastest - 0.32, held.root, "demonhands_whirl")
			after(fastest - 0.35, held.root, "demonhands_snarl", 0.8)
		elseif step == 3 then
			after(fastest - 0.25, held.root, "demonhands_whirl", 0.8, 1.1)
		else
			after(fastest + ECHO / speed - 0.15, held.root, "demonhands_heave", 0.8, pitch)
		end
	end
end

function Voice.hit(at: Vector3, step: number, _heavy: boolean, _last: boolean)
	if step == 6 then
		return -- sounds in `storm`
	end
	Kit.play("demonhands_hit", at, { volume = if step == 5 then 1.05 else 1 })
	after(if step == 5 then 0 else ECHO, at, "demonhands_deep", if step == 5 then 1.05 elseif step == 3 then 1 else 0.7)
	if step == 5 then
		after(0, at, "demonhands_ground")
		after(0.12, at, "demonhands_stones")
	end
end

-- The storm at `at`; its last fist lands at second `blow`. It holds its breath for a tenth of a second before that.
function Voice.storm(at: Vector3, blow: number)
	after(0, at, "demonhands_growl", 0.95, 0.9, blow - 0.1)
	local t, i = 0.1, 0
	while t < blow - 0.22 do -- fists fall faster and faster
		after(t, at, "demonhands_hit", 0.55 + 0.35 * t / blow, 0.95 + 0.12 * t / blow)
		if i % 3 == 0 then
			after(t, at, "demonhands_deep", 0.45)
		end
		t += 0.12 - 0.05 * t / blow
		i += 1
	end
	after(blow - 0.5, at, "demonhands_roar", 1, 1, blow - 0.06)
	after(blow - 0.1, at, "demonhands_blast")
	after(blow - 0.08, at, "demonhands_ground", 1.1, 0.85)
	after(blow, at, "demonhands_rumble")
	after(blow + 0.15, at, "demonhands_stones", 1.2)
end

-- Off the back, or folded onto it again.
function Voice.stow(root: BasePart, away: boolean)
	after(0, root, "demonhands_air", if away then 0.7 else 0.9, 0.85)
	if not away then
		after(0.05, root, "demonhands_snarl", 0.6)
	end
end

function Voice.reveal(held: Held)
	after(0, held.root, "demonhands_dark", 0.9)
	after(0.25, held.root, "demonhands_growl", 0.9)
	after(1, held.root, "demonhands_ground", 0.75)
	after(1.02, held.root, "demonhands_deep", 0.9)
	after(1.15, held.root, "demonhands_stones", 0.8)
end

function Voice.raise(held: Held)
	after(0, held.root, "demonhands_heave", 0.8, 0.9)
	after(0.05, held.root, "demonhands_snarl", 0.5)
end

-- The crossed demon arms were struck: "blockHit", "parry" or "guardBreak".
function Voice.struck(at: Vector3, kind: string)
	if kind == "guardBreak" then
		after(0, at, "demonhands_blast", 0.7)
		after(0, at, "demonhands_stones")
		after(0.05, at, "demonhands_snarl", 0.8)
	elseif kind == "parry" then
		after(0, at, "demonhands_deep", 1.1, 1.15)
		after(0, at, "demonhands_hit", 1, 1.15)
		after(0.05, at, "demonhands_snarl")
	else
		after(0, at, "demonhands_deep", 0.8, 0.85)
	end
end

return Voice
