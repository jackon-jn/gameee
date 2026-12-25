--!strict
-- What the Moth Queen sounds like: light airy cuts with a wing behind them, dust instead of steel. The summon is a
-- flutter that grows, a held breath, and one deep beat of large wings. Loudness and peaks were measured, volumes even
-- them out (docs/anims/mothqueen.md).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)

local Voice = {}

-- id, volume, pitch from, to, end (s), skip (s)
Kit.SOUNDS.mothqueen_cut = { -- loudest 0.1 s in
	{ 120847059990228, 0.19, 0.97, 1.05, 0.27, 0.04 },
	{ 87361386733934, 0.19, 0.97, 1.05, 0.27, 0.04 },
	{ 122795737772215, 0.48, 0.98, 1.06, 0.42, 0.08 },
}
Kit.SOUNDS.mothqueen_air = { -- the weight under a cut, loudest 0.1 s in
	{ 116864843914183, 0.13, 1, 1.06, 0.2, 0.03 },
	{ 76040653896613, 0.12, 1, 1.06, 0.29, 0.04 },
	{ 89717434511711, 0.13, 0.95, 1, 0.17, 0 },
}
Kit.SOUNDS.mothqueen_wing = { -- a small wing beats once
	{ 9120778367, 1.1, 0.97, 1.05, 0.38, 0.02 },
	{ 9120771864, 0.42, 1.05, 1.12, 0.5, 0.05 },
}
Kit.SOUNDS.mothqueen_dart = { { 79833203443837, 0.26, 1.02, 1.08, 0.9, 0.1 } } -- the lunge, loudest 0.2 s in
Kit.SOUNDS.mothqueen_hit = {
	{ 122299281938901, 0.34, 1, 1.08, 0.6, 0.06 },
	{ 136833367092810, 0.43, 0.92, 0.98, 0.5, 0.08 },
}
Kit.SOUNDS.mothqueen_deep = { { 119699661856280, 0.3, 0.98, 1.04, 0.68, 0 } } -- the weight of a heavy blow
Kit.SOUNDS.mothqueen_dust = { { 101037194010824, 1, 1, 1.1, 0.9, 0.03 } } -- a soft puff
Kit.SOUNDS.mothqueen_puff = { { 112668720141878, 0.45, 0.96, 1.02, 0.9, 0 } }
Kit.SOUNDS.mothqueen_swarm = { { 9114876115, 3.2, 1, 1.04, 2.37, 0.12 } } -- grows for 1.1 s
Kit.SOUNDS.mothqueen_flutter = { { 9113444620, 1.7, 1, 1.05, 2.1, 0.3 } }
Kit.SOUNDS.mothqueen_scatter = { { 9113979007, 2, 0.97, 1.03, 1.37, 0.12 } } -- they fly off
Kit.SOUNDS.mothqueen_unfold = { { 123471442675487, 0.5, 0.94, 0.98, 1.03, 0.1 } } -- large wings open, loudest 0.26 s in
Kit.SOUNDS.mothqueen_beat = { { 139887585493497, 0.46, 0.98, 1, 0.99, 0.1 } } -- the deep beat, loudest 0.16 s in
Kit.SOUNDS.mothqueen_blow = { { 123734734402356, 0.38, 0.98, 1.02, 1.4, 0.02 } }
Kit.SOUNDS.mothqueen_gust = { { 71219485680485, 0.36, 0.98, 1.02, 2.4, 0.03 } }
Kit.SOUNDS.mothqueen_cloth = {
	{ 9113820125, 0.8, 0.95, 1.05, 0.4, 0.03 },
	{ 9113818802, 0.9, 0.95, 1.05, 0.4, 0.03 },
}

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
			break -- the dive sounds in `storm`
		end
		local fastest = (stroke.from + stroke.to) / 2 / speed
		local pitch = 1 + (i - 1) * 0.05 + (step - 1) * 0.015
		after(fastest - 0.1, held.root, "mothqueen_cut", 1, pitch)
		if step >= 5 then
			after(fastest - 0.2, held.root, "mothqueen_dart")
			after(fastest, held.root, "mothqueen_wing", 1.2, 0.85)
		else
			after(fastest - 0.1, held.root, "mothqueen_air", 1, pitch)
			after(fastest + 0.02, held.root, "mothqueen_wing", 0.6, pitch)
		end
	end
end

function Voice.hit(at: Vector3, step: number, _heavy: boolean, _last: boolean)
	if step == 6 then
		return -- sounds in `storm`
	end
	Kit.play("mothqueen_hit", at, { volume = if step == 5 then 1.3 else 1, pitch = if step == 5 then 0.9 else 1 })
	if step >= 4 then
		Kit.play("mothqueen_deep", at, { volume = if step == 5 then 1.2 else 0.8 })
	end
	Kit.play("mothqueen_dust", at, { volume = 0.7 })
end

-- The summon at `at`: `unfold` and `blow` are its seconds at which the queen opens her wings and at which the dive lands.
function Voice.storm(at: Vector3, unfold: number, blow: number)
	after(0, at, "mothqueen_puff")
	after(0, at, "mothqueen_hit", 1.1, 0.92)
	after(0.12, at, "mothqueen_flutter", 1, 1, blow - 0.12)
	after(0.1, at, "mothqueen_swarm", 1, 1, blow - 0.12)
	after(unfold - 0.1, at, "mothqueen_unfold", 1, 1, blow - 0.08)
	after(blow - 0.16, at, "mothqueen_beat")
	after(blow - 0.02, at, "mothqueen_blow")
	after(blow, at, "mothqueen_gust")
	after(blow + 0.12, at, "mothqueen_scatter")
end

-- Off the back, or folded onto it again.
function Voice.stow(root: BasePart, away: boolean)
	after(0, root, "mothqueen_cloth", if away then 0.8 else 1)
	if not away then
		after(0.05, root, "mothqueen_wing", 1.1)
	end
end

function Voice.reveal(held: Held)
	after(0, held.root, "mothqueen_scatter", 0.7)
	after(0.05, held.root, "mothqueen_swarm", 0.9, 1.05, 1.1)
	after(0.86, held.root, "mothqueen_unfold", 0.9, 1.05)
	after(1.0, held.root, "mothqueen_beat", 0.6, 1.12)
	after(1.2, held.root, "mothqueen_puff", 0.6, 1.1)
end

function Voice.raise(held: Held)
	after(0, held.root, "mothqueen_wing", 1.1, 0.95)
	after(0.04, held.root, "mothqueen_cloth", 0.7)
end

-- The cloak of wings was struck: "blockHit", "parry" or "guardBreak".
function Voice.struck(at: Vector3, kind: string)
	if kind == "guardBreak" then
		after(0, at, "mothqueen_puff", 1.3, 0.85)
		after(0, at, "mothqueen_scatter")
	elseif kind == "parry" then
		after(0, at, "mothqueen_beat", 0.8, 1.2)
		after(0, at, "mothqueen_puff", 1.1, 1.1)
	else
		after(0, at, "mothqueen_dust", 1.1, 0.8)
		after(0, at, "mothqueen_wing", 1, 0.8)
	end
end

return Voice
