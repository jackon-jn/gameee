--!strict
-- The sounds of Zero Second: a short dry cut, a second small one when the cut lands, and a summon that goes quiet
-- before its ten cuts land. All from Roblox's public library (docs/CREDITS.md).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local Numbers = require(ReplicatedStorage.Shared.WeaponPacks.ZeroSecond)

local Kit = require(script.Parent.Parent.Parent.FireballFx.Kit)

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

local STORM = 6
local CLICK = 1.13 -- the sword is back in its sheath and time starts again

-- id, volume, pitch from, pitch to
Kit.SOUNDS.zerosecond_cut = {
	{ 103665094873090, 0.3, 0.97, 1.05 },
	{ 73092726819790, 0.3, 0.97, 1.05 },
	{ 110239846325090, 0.3, 0.97, 1.05 },
}
Kit.SOUNDS.zerosecond_hit = {
	{ 136949335117661, 0.26, 0.97, 1.04 },
	{ 131269460164420, 0.26, 0.97, 1.04 },
}
Kit.SOUNDS.zerosecond_land = {
	{ 72804570240728, 0.24, 0.97, 1.05 },
	{ 137032490034289, 0.24, 0.97, 1.05 },
}
Kit.SOUNDS.zerosecond_freeze = { { 119716429065189, 0.3, 1, 1 } }
Kit.SOUNDS.zerosecond_iai = { { 108867615584439, 0.4, 1, 1 } }
Kit.SOUNDS.zerosecond_rapid = { { 93879001011729, 0.3, 1, 1 } }
Kit.SOUNDS.zerosecond_final = { { 134196709157249, 0.4, 1, 1 } }
Kit.SOUNDS.zerosecond_deep = { { 9126009582, 0.45, 1, 1 } }
Kit.SOUNDS.zerosecond_click = { { 103523867942055, 0.35, 1, 1.03 } }
Kit.SOUNDS.zerosecond_parry = { { 120579968301210, 0.36, 1, 1 } }
Kit.SOUNDS.zerosecond_draw = { { 125941788452043, 0.3, 0.98, 1.03 } }
Kit.SOUNDS.zerosecond_vanish = { { 108529199788037, 0.3, 1, 1.03 } }

local Voice = {}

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
			if step >= 4 then 1.15 else 1,
			(if step >= 4 then 0.92 else 1) + 0.05 * (i - 1)
		)
	end
end

function Voice.hit(at: Vector3, step: number, heavy: boolean, _last: boolean)
	if step ~= STORM then
		after(0, at, "hit", if heavy then 1.2 else 1, if heavy then 0.9 else 1)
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
		after(0.06 + 0.105 * (i - 1), held.root, "land", 0.4 + 0.05 * i, 0.9 + 0.05 * i, 0.06 + 0.105 * (i - 1) + 0.16)
	end
	after(0.86, held.root, "vanish")
	after(1.04, held.root, "draw", 1.1)
	after(1.05, held.root, "deep", 0.5, 1.15)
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
		after(0, at, "hit", 1.3, 0.8)
		after(0.03, at, "deep", 0.5)
	else
		after(0, at, "hit", 0.9, 1.12)
	end
end

return Voice
