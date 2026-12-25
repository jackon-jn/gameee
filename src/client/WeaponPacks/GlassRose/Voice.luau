--!strict
-- The sounds of the Glass Rose: light, dry swings, thick dark glass that cracks and breaks, stems that creak as they
-- grow. Never a bell. Each line is { sound id, volume, slowest, fastest, seconds until it is cut, seconds skipped }.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Client = script.Parent.Parent.Parent
local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local Kit = require(Client.FireballFx.Kit)

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

local Voice = {}

Kit.SOUNDS.glassrose_cut = {
	{ 121672836281779, 0.5, 0.98, 1.06, 0.4 },
	{ 73169372469367, 0.5, 0.98, 1.06, 0.4 },
	{ 126859041169218, 0.5, 0.98, 1.06, 0.4 },
}
Kit.SOUNDS.glassrose_crack = {
	{ 9114592103, 0.4, 0.95, 1.05, 0.5 },
	{ 9114592510, 0.4, 0.95, 1.05, 0.5 },
	{ 9114592252, 0.4, 0.95, 1.05, 0.5 },
}
Kit.SOUNDS.glassrose_hit = {
	{ 103847158104780, 0.5, 0.95, 1.05, 0.5 },
	{ 103542464561281, 0.5, 0.95, 1.05, 0.5 },
	{ 95593418251215, 0.5, 0.95, 1.05, 0.5 },
}
Kit.SOUNDS.glassrose_grow = {
	{ 9125407481, 0.5, 0.9, 1, 1 },
	{ 9125407023, 0.5, 0.9, 1, 1 },
}
Kit.SOUNDS.glassrose_frost = { { 9114858583, 0.4, 0.95, 1.02, 1.1 } }
Kit.SOUNDS.glassrose_shatter = { { 9114590265, 0.8, 0.85, 0.9, 2.4 } }
Kit.SOUNDS.glassrose_blow = { { 17806433611, 0.8, 0.85, 0.9, 2 } }
Kit.SOUNDS.glassrose_debris = { { 9114031948, 0.35, 0.95, 1, 2.4 }, { 9114601524, 0.35, 0.95, 1, 2.4 } }
Kit.SOUNDS.glassrose_leaf = { { 9114518245, 0.4, 1, 1.05, 0.6 }, { 9114518260, 0.4, 1, 1.05, 0.6 } }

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
		local played = Kit.play(`glassrose_{sound}`, at, { volume = volume or 1, pitch = pitch or 1 })
		if played and stop then
			task.delay(stop, function()
				TweenService:Create(played, TweenInfo.new(0.09), { Volume = 0 }):Play()
			end)
		end
	end)
end

function Voice.swing(held: Held, step: number, clip: WeaponAnims.Clip, _heavy: boolean, speed: number)
	for i, stroke in SlashPath.strokes(clip) do
		if step == 7 and i > 1 then
			break -- the rest sounds in `storm`
		end
		local beat = math.max((stroke.from + stroke.to) / 2 / speed - 0.09, 0)
		after(beat, held.root, "cut", if step == 7 then 0.7 else 1, 1 + (i - 1) * 0.05 + (step - 1) * 0.015)
		if step < 7 then
			after(stroke.from / speed + 0.12, held.root, "crack", if step >= 5 then 1 else 0.7, 1.05 - step * 0.02)
		end
	end
	if step == 5 then
		after(0, held.root, "leaf", 1)
	end
end

function Voice.hit(at: Vector3, step: number, heavy: boolean, _last: boolean)
	if step < 7 then
		after(0, at, "hit", if heavy or step >= 5 then 1.25 else 1, if step >= 5 then 0.9 else 1)
	end
end

-- The clock starts with Storm.call.
function Voice.storm(at: Vector3)
	after(0.03, at, "crack", 1.6, 0.75)
	after(0.05, at, "grow", 1.2, 0.95)
	after(0.12, at, "leaf", 1.2)
	after(0.32, at, "frost", 1, 0.9)
	after(0.55, at, "grow", 1, 1.12)
	after(1.12, at, "crack", 1.1, 0.8)
	after(1.23, at, "blow")
	after(1.25, at, "shatter")
	after(1.6, at, "debris", 1)
end

function Voice.stow(root: BasePart, away: boolean)
	if away then
		after(0.1, root, "leaf", 0.8)
		after(0.18, root, "crack", 0.35, 1.1, 0.25)
	else
		after(0.02, root, "cut", 0.7, 1.05)
		after(0.2, root, "crack", 0.8, 1.05, 0.3)
	end
end

function Voice.reveal(held: Held)
	local at = held.root
	after(0, at, "crack", 0.9, 0.8)
	after(0.05, at, "grow", 1, 1)
	after(0.3, at, "leaf", 1)
	after(0.58, at, "frost", 0.8, 1.05)
	after(0.9, at, "hit", 1.3, 0.85)
	after(1.02, at, "cut", 1, 0.95)
	after(1.18, at, "debris", 0.6)
end

function Voice.raise(held: Held)
	after(0, held.root, "crack", 0.8, 0.9, 0.3)
	after(0.02, held.root, "leaf", 0.8)
end

function Voice.struck(at: Vector3, kind: string)
	if kind == "parry" then
		after(0, at, "blow", 0.7, 1.1)
		after(0.05, at, "debris", 0.8)
	elseif kind == "guardBreak" then
		after(0, at, "shatter", 0.6, 1.05)
	else
		after(0, at, "hit", 1.2, 0.8)
	end
end

return Voice
