--!strict
-- The sounds of Constellation: fast swings with a short airy tail, a soft deep pulse for every star, and the bull with
-- hooves, a heavy breath and one low blow with a clear crack. Ids from Roblox's public library (docs/CREDITS.md).
local TweenService = game:GetService("TweenService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local SlashPath = require(game:GetService("ReplicatedStorage").Shared.SlashPath)

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

local Voice = {}

-- id, volume, pitch from, pitch to, end and start in seconds
local SOUNDS: { [string]: { { number } } } = {
	cut = {
		{ 9119749145, 0.24, 0.97, 1.05, 0.5, 0 },
		{ 9113454836, 0.27, 0.97, 1.05, 0.6, 0 },
		{ 9113454821, 0.27, 0.97, 1.05, 0.5, 0 },
	},
	heavy = { { 9119749931, 0.3, 0.96, 1.03, 0.9, 0 }, { 9120728815, 0.26, 0.96, 1.03, 0.7, 0 } },
	whirl = { { 9119226670, 0.2, 0.97, 1.04, 0.7, 0 }, { 9119226279, 0.22, 0.97, 1.04, 0.9, 0 } },
	air = { { 9125648149, 0.3, 0.97, 1.05, 1, 0 } },
	star = { { 9116384799, 0.13, 0.98, 1.02, 0.6, 0 } },
	hit = {
		{ 9119747138, 0.25, 0.96, 1.04, 0.5, 0 },
		{ 9119748927, 0.32, 0.96, 1.04, 0.6, 0 },
		{ 9119746751, 0.27, 0.96, 1.04, 0.6, 0 },
	},
	crisp = {
		{ 9113764330, 0.2, 0.96, 1.05, 0.4, 0 },
		{ 9116618956, 0.2, 0.96, 1.05, 0.4, 0 },
		{ 9116676206, 0.2, 0.96, 1.05, 0.4, 0 },
	},
	deep = { { 9114036511, 0.32, 0.97, 1.03, 0.9, 0 } },
	burst = { { 9117982449, 0.36, 0.98, 1.02, 1.6, 0 } },
	rumble = { { 9125404320, 0.24, 1, 1, 2.2, 0 } },
	ground = { { 9114101585, 0.28, 0.97, 1.03, 1, 0 }, { 9118617342, 0.26, 0.97, 1.03, 0.8, 0 } },
	hooves = { { 9114127875, 0.3, 1.12, 1.15, 4, 0 } },
	hoof = { { 9114128509, 0.24, 0.95, 1.05, 0.7, 0 } },
	roar = { { 9116292585, 0.26, 1, 1.03, 3.2, 0 } },
	snort = { { 9113636194, 0.4, 0.96, 1, 2.2, 0.9 } },
	form = { { 9120503525, 0.26, 0.98, 1.02, 1.6, 0 } },
	aura = { { 9119816710, 0.24, 0.98, 1.02, 2, 0 } },
	parry = { { 9113224751, 0.34, 0.98, 1.02, 1.1, 0 } },
	broken = { { 9120961746, 0.32, 0.97, 1.02, 1.4, 0 } },
}
for role, list in SOUNDS do
	(Kit.SOUNDS :: any)[`constellation_{role}`] = list
end

-- Plays `role` after `wait` seconds; `stop` (counted from now) fades it out early.
local function after(wait: number, at: BasePart | Vector3, role: string, volume: number?, pitch: number?, stop: number?)
	task.delay(math.max(wait, 0), function()
		if typeof(at) == "Instance" and not at.Parent then
			return
		end
		local made = Kit.play(`constellation_{role}`, at, { volume = volume or 1, pitch = pitch or 1 })
		if made and stop then
			task.delay(math.max(stop - wait - 0.12, 0), function()
				TweenService:Create(made, TweenInfo.new(0.12), { Volume = 0 }):Play()
			end)
		end
	end)
end

function Voice.swing(held: Held, step: number, clip: any, _heavy: boolean, speed: number)
	local at = held.root
	for _, stroke in SlashPath.strokes(clip) do
		local fastest = (stroke.from + stroke.to) / 2 / speed
		if step == 6 then
			after(fastest - 0.16, at, "heavy", 1.1, 0.95)
		elseif step == 5 then -- round the body, then the long lunge
			after(stroke.from / speed, at, "whirl")
			after(0.4 / speed - 0.02, at, "heavy")
		elseif step == 3 or step == 4 then
			after(fastest - 0.12, at, "heavy", 0.75, 1.08)
			after(fastest - 0.06, at, "air", 0.8)
		else
			after(fastest - 0.1, at, "cut")
			after(fastest - 0.02, at, "air", 0.6, 1.1)
		end
	end
end

function Voice.hit(at: Vector3, step: number, heavy: boolean, last: boolean)
	if step == 6 then
		return -- the summon has its own
	end
	after(0, at, "crisp")
	after(0, at, "hit", if heavy then 1.1 else 0.9)
	after(0.02, at, "star", 1, 0.9 + step * 0.05) -- every star a little higher
	if heavy or last then
		after(0.01, at, "deep", 0.8)
	end
end

function Voice.reveal(held: Held)
	local at = held.root
	for index = 0, 4 do
		after(0.05 + index * 0.13, at, "star", 0.6 + index * 0.08, 0.85 + index * 0.07)
	end
	after(0.35, at, "aura", 0.8, 1, 1.7)
	after(0.92, at, "form")
	after(1.08, at, "deep", 0.6)
end

function Voice.draw(at: BasePart)
	after(0, at, "cut", 0.7, 1.1)
	after(0.18, at, "star", 0.9, 1.1)
end

function Voice.stow(root: BasePart, away: boolean)
	after(if away then 0.05 else 0, root, "air", 0.7, if away then 0.9 else 1.05)
end

function Voice.raise(held: Held)
	after(0, held.root, "star", 0.9, 0.9)
	after(0, held.root, "air", 0.6, 1.2)
end

function Voice.struck(at: Vector3, kind: string)
	if kind == "parry" then
		after(0, at, "parry")
		after(0, at, "deep", 0.7)
	elseif kind == "guardBreak" then
		after(0, at, "broken")
		after(0.02, at, "ground", 0.7)
	else
		after(0, at, "hit", 0.8, 0.9)
		after(0.03, at, "star", 1, 0.85)
	end
end

-- The spear is in the ground: the sky opens and the bull forms.
function Voice.open(at: Vector3)
	after(0, at, "ground")
	after(0.02, at, "deep", 0.8)
	after(0.08, at, "aura", 0.8, 1.05, 1.15)
	after(0.34, at, "snort")
end

function Voice.gallop(at: Vector3, seconds: number)
	after(0, at, "hooves", 1, 1, seconds)
	after(0.05, at, "rumble", 0.8, 1, seconds + 0.2)
	after(0.12, at, "roar", 0.8)
end

-- One heavy tread, on top of the running hooves.
function Voice.hoof(at: Vector3)
	after(0, at, "hoof")
end

function Voice.strike(at: Vector3)
	after(0, at, "burst")
	after(0, at, "crisp", 1.6, 0.85)
	after(0, at, "hit", 1.2, 0.8)
	after(0.02, at, "deep", 1.1, 0.9)
	after(0.15, at, "rumble", 0.7, 0.9, 1.4)
	after(0.35, at, "star", 0.8, 0.8)
	after(0.6, at, "star", 0.6, 0.95)
end

return Voice
