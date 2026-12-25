--!strict
-- The sounds of the Glass Rose: light, dry swings, thick dark glass that cracks and breaks, stems that creak as they
-- grow. Never a bell. Each line is { sound id, volume, slowest, fastest, seconds until it is cut, seconds skipped }.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Client = script.Parent.Parent.Parent
local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local Kit = require(Client.FireballFx.Kit)

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

local Voice = {}

-- { id, volume, pitch from, pitch to, end, start }, measured in Play with an AudioAnalyzer (docs/CREDITS.md has the names).
-- cut: the light dry swing. crack: thorn glass splitting. hit: the thud in the body, chip: the glass on top of it,
-- deep: the weight under a heavy blow.
-- swell: the deep breath under everything that grows, grow: its creak, frost: the crackle of glass getting thick.
local ROLES: { [string]: { { number } } } = {
	cut = {
		{ 90730501876010, 0.42, 0.96, 1.04, 0.19, 0.03 },
		{ 89527283165323, 0.42, 0.96, 1.04, 0.17, 0.03 },
		{ 70386769744304, 0.7, 0.96, 1.04, 0.3, 0.03 },
	},
	crack = {
		{ 9114592252, 0.55, 0.78, 0.88, 1.05, 0.6 },
		{ 9114592509, 0.65, 0.78, 0.88, 1.05, 0.64 },
		{ 9114592567, 0.55, 0.86, 0.96, 1.05, 0.61 },
	},
	hit = {
		{ 111044884172919, 0.5, 1.02, 1.1, 0.6, 0.01 },
		{ 80067573243829, 0.6, 0.98, 1.06, 0.75, 0.2 },
		{ 89793822354088, 0.75, 0.94, 1.04, 0.33, 0.01 },
		{ 101597503251258, 0.4, 0.98, 1.08, 0.36, 0.01 },
	},
	chip = {
		{ 134429275459040, 0.34, 0.92, 1, 0.45, 0.01 },
		{ 138690892117059, 0.8, 0.92, 1, 0.5, 0.05 },
		{ 125293251682439, 0.45, 0.95, 1.05, 0.45, 0.01 },
	},
	swell = { { 96811551539558, 0.55, 0.96, 1.04, 1.75, 0.15 } },
	grow = {
		{ 9120878890, 0.7, 0.9, 1, 1.5, 0.19 },
		{ 9120878912, 0.7, 0.9, 1, 1.5, 0.05 },
	},
	frost = { { 9114858588, 0.34, 0.8, 0.86, 1.3, 0.4 } },
	shatter = { { 77897897178502, 1.05, 0.88, 0.92, 3.4, 0.04 } },
	deep = { { 119515941138720, 0.5, 0.78, 0.84, 0.6, 0.01 } },
	blow = { { 126207665869498, 0.58, 0.68, 0.72, 1.2, 0.01 } },
	debris = { { 17806433611, 0.6, 0.9, 0.96, 3, 0.7 } },
	leaf = { { 9114518245, 0.4, 0.85, 0.95, 0.75, 0.17 } },
}

for role, rows in ROLES do
	Kit.SOUNDS[`glassrose_{role}`] = rows
end
task.spawn(function() -- a sound nobody holds is thrown out and then comes too late for a swing
	local folder = Instance.new("Folder")
	folder.Name = "GlassRoseSounds"
	local all: { Instance } = {}
	for _, rows in ROLES do
		for _, row in rows do
			local sound = Instance.new("Sound")
			sound.SoundId = `rbxassetid://{row[1]}`
			sound.Parent = folder
			table.insert(all, sound)
		end
	end
	folder.Parent = SoundService
	ContentProvider:PreloadAsync(all)
end)

-- Everything together: measured on films, a combo at -18 LUFS and the bursting rose about 5 dB above it.
local LEVEL = 0.47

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
		local played = Kit.play(`glassrose_{sound}`, at, { volume = (volume or 1) * LEVEL, pitch = pitch or 1 })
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
		local strong = heavy or step >= 5
		after(0, at, "hit", if strong then 1.25 else 0.9, if strong then 0.86 else 1)
		after(0.015, at, "chip", if strong then 1.2 else 0.8, if strong then 0.92 else 1)
		if strong then
			after(0, at, "deep", if step == 6 then 1.2 else 0.9)
		end
	end
end

-- The clock starts with Storm.call.
function Voice.storm(at: Vector3)
	after(0.02, at, "hit", 1.1, 0.72)
	after(0.05, at, "grow", 1.1, 0.95, 0.5)
	after(0.1, at, "swell", 1.1, 0.95)
	after(0.34, at, "frost", 1, 1, 0.55)
	after(0.6, at, "grow", 0.9, 1.1, 0.4)
	after(1.13, at, "crack", 1.3, 0.85)
	after(1.24, at, "blow", 1.2)
	after(1.25, at, "shatter", 1.2)
	after(1.5, at, "debris", 1.2)
end

function Voice.stow(root: BasePart, away: boolean)
	if away then
		after(0.1, root, "leaf", 0.8)
		after(0.18, root, "crack", 0.35, 1.1, 0.2)
	else
		after(0.02, root, "cut", 0.8, 1.05)
		after(0.2, root, "crack", 0.8, 1.05, 0.25)
	end
end

function Voice.reveal(held: Held)
	local at = held.root
	after(0, at, "crack", 0.9, 0.9)
	after(0.02, at, "swell", 0.8, 1.1)
	after(0.05, at, "grow", 0.9, 1, 0.55)
	after(0.3, at, "leaf", 1)
	after(0.55, at, "frost", 0.8, 1.05, 0.35)
	after(0.9, at, "hit", 1.3, 0.85)
	after(0.92, at, "chip", 1, 0.9)
	after(1.02, at, "cut", 1, 0.95)
end

function Voice.raise(held: Held)
	after(0, held.root, "crack", 0.8, 0.9, 0.25)
	after(0.02, held.root, "cut", 0.6, 0.85)
end

function Voice.struck(at: Vector3, kind: string)
	if kind == "parry" then
		after(0, at, "blow", 0.75, 1.3)
		after(0.03, at, "chip", 1.3, 0.9)
	elseif kind == "guardBreak" then
		after(0, at, "shatter", 0.6, 1.05)
	else
		after(0, at, "hit", 1.1, 0.8)
		after(0.02, at, "chip", 0.9, 0.85)
	end
end

return Voice
