--!strict
-- The sounds of Raijin: a drum of its own pitch for every blow, fast anime swings, one dry crack for every bolt and low
-- thunder after the last. Ids from Roblox's public library (docs/CREDITS.md).
local TweenService = game:GetService("TweenService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local SlashPath = require(game:GetService("ReplicatedStorage").Shared.SlashPath)

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

local Voice = {}

-- id, volume, pitch from, pitch to, end and start in seconds
local SOUNDS: { [string]: { { number } } } = {
	don = { { 9550752360, 0.4, 0.99, 1.01, 0.9, 0 } },
	ka = { { 118194962641406, 0.3, 0.98, 1.03, 0.4, 0 } },
	great = { { 116897140499024, 0.4, 0.98, 1.02, 1.8, 0 } },
	cut = {
		{ 86304581334927, 0.24, 0.94, 1.02, 0.5, 0 },
		{ 97524098940980, 0.27, 0.94, 1.02, 0.6, 0.05 },
		{ 88115836453036, 0.27, 0.94, 1.02, 0.5, 0.03 },
	},
	heavy = { { 96429298192150, 0.3, 0.94, 1.01, 0.9, 0 }, { 105037532433768, 0.26, 0.94, 1.01, 0.7, 0 } },
	whirl = { { 138269694368715, 0.2, 0.95, 1.02, 0.7, 0 }, { 79436225943098, 0.22, 0.95, 1.02, 0.9, 0.1 } },
	zap = {
		{ 9116277954, 0.2, 0.95, 1.06, 0.45, 0 },
		{ 9116279561, 0.2, 0.95, 1.06, 0.45, 0 },
		{ 9116276961, 0.2, 0.95, 1.06, 0.45, 0 },
	},
	hit = {
		{ 137400326597987, 0.25, 0.94, 1.02, 0.5, 0 },
		{ 7441129018, 0.32, 0.94, 1.02, 0.6, 0 },
		{ 139392561218428, 0.27, 0.94, 1.02, 0.6, 0 },
	},
	thunder = { { 106119082753414, 0.45, 0.97, 1.02, 1.6, 0 } },
	rumble = { { 9125404320, 0.24, 1, 1, 2.2, 0 } },
	ground = { { 73497918690760, 0.28, 0.95, 1.01, 1, 0 }, { 107670829150182, 0.26, 0.95, 1.01, 0.8, 0 } },
	air = { { 136386137421999, 0.3, 0.97, 1.05, 1, 0 } },
	broken = { { 102253615412982, 0.32, 0.9, 0.95, 1.4, 0 } },
}
for role, list in SOUNDS do
	(Kit.SOUNDS :: any)[`raijin_{role}`] = list
end

-- Plays `role` after `wait` seconds; `stop` (counted from now) fades it out early.
local function after(wait: number, at: BasePart | Vector3, role: string, volume: number?, pitch: number?, stop: number?)
	task.delay(math.max(wait, 0), function()
		if typeof(at) == "Instance" and not at.Parent then
			return
		end
		local made = Kit.play(`raijin_{role}`, at, { volume = volume or 1, pitch = pitch or 1 })
		if made and stop then
			task.delay(math.max(stop - wait - 0.12, 0), function()
				TweenService:Create(made, TweenInfo.new(0.12), { Volume = 0 }):Play()
			end)
		end
	end)
end

-- don, don, ka, ka, don, DON
local TONES = { 1.06, 1.16, 1, 1.12, 0.94, 0.8 }

-- The drum of a blow; louder when the blow lands.
local function drum(wait: number, at: BasePart | Vector3, step: number, volume: number)
	local small = step == 3 or step == 4
	after(wait, at, if small then "ka" else "don", volume, TONES[step] or 1)
end

function Voice.swing(held: Held, step: number, clip: any, _heavy: boolean, speed: number)
	local at = held.root
	for index, stroke in SlashPath.strokes(clip) do
		local fastest = (stroke.from + stroke.to) / 2 / speed
		if index == 1 then
			drum(stroke.from / speed, at, step, 0.55)
		end
		if step == 6 then
			after(fastest - 0.16, at, "heavy", 1.1, 0.95)
		elseif step == 5 then
			after(stroke.from / speed, at, "whirl")
			after(fastest - 0.1, at, "heavy", 0.7)
		else
			after(fastest - 0.1, at, "cut", 1, if step == 3 or step == 4 then 1.08 else 0.98)
		end
	end
end

function Voice.hit(at: Vector3, step: number, heavy: boolean, last: boolean)
	if step == 6 then
		return -- the summon has its own
	end
	drum(0, at, step, 1)
	after(0, at, "hit", if heavy then 1.1 else 0.85)
	after(0.02, at, "zap", if heavy then 1.2 else 0.9)
	if heavy or last then
		after(0.02, at, "thunder", 0.35, 1.3, 0.6)
	end
end

function Voice.reveal(held: Held)
	local at = held.root
	for index, wait in { 0.05, 0.25, 0.42, 0.56, 0.67, 0.76 } do
		after(wait, at, "don", 0.45 + index * 0.07, 1.3 - index * 0.05)
		after(wait + 0.02, at, "zap", 0.45, 1 + index * 0.04)
	end
	after(0.95, at, "thunder", 0.4, 1.2, 1.3)
	after(1.25, at, "great")
	after(1.25, at, "ground", 0.7)
	after(1.3, at, "rumble", 0.7, 1, 2.6)
end

function Voice.draw(at: BasePart)
	after(0.02, at, "don", 0.6, 1.2)
	after(0.18, at, "don", 0.8, 1)
	after(0.19, at, "zap", 0.7)
end

function Voice.stow(root: BasePart, away: boolean)
	after(if away then 0.05 else 0, root, "air", 0.7, if away then 0.9 else 1.05)
	if away then
		after(0.3, root, "ka", 0.5, 0.9)
	end
end

function Voice.raise(held: Held)
	after(0, held.root, "don", 0.6, 0.8)
	after(0, held.root, "air", 0.6, 1.2)
end

function Voice.struck(at: Vector3, kind: string)
	if kind == "parry" then
		after(0, at, "great", 1.1, 1.1)
		after(0.01, at, "thunder", 0.6, 1.25, 0.9)
		after(0, at, "zap", 1.2)
	elseif kind == "guardBreak" then
		after(0, at, "broken")
		after(0, at, "don", 0.9, 0.62)
		after(0.35, at, "ground", 0.5)
	else
		after(0, at, "don", 1, 0.75)
		after(0, at, "hit", 0.5, 0.9)
	end
end

-- The six drums leave the arch.
function Voice.grow(at: Vector3)
	after(0, at, "ground", 0.8)
	after(0.02, at, "air", 0.9, 0.8)
	after(0.1, at, "rumble", 0.8, 1, 1.2)
end

function Voice.beat(at: Vector3, index: number)
	after(0, at, "don", 0.8 + index * 0.12, 1.04 - index * 0.06)
	after(0.01, at, "zap", 0.7 + index * 0.1)
end

function Voice.strike(at: Vector3)
	after(0, at, "thunder", 1.1)
	after(0, at, "great", 1.3, 0.8)
	after(0, at, "don", 1.3, 0.7)
	after(0.02, at, "hit", 1.1, 0.8)
	after(0.12, at, "rumble", 1, 0.9, 2.2)
end

return Voice
