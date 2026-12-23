--!strict
-- The sounds of the soul sword: air and breath, with a low boom under the heavy blows. No ringing steel. Local only.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)

local Kit = require(script.Parent.Parent.Parent.FireballFx.Kit)

local Voice = {}

local function after(wait: number, root: BasePart, sound: string, volume: number, pitch: number)
	task.delay(math.max(wait, 0), function()
		if root.Parent then
			Kit.play(sound, root, { volume = volume, pitch = pitch })
		end
	end)
end

-- One attack: every stroke of its clip is heard when the blade moves, each a little higher than the one before. `whole`
-- is the blow of the blade full of souls.
function Voice.swing(
	root: BasePart,
	clip: WeaponAnims.Clip,
	heavy: boolean,
	volume: number,
	whole: boolean,
	speed: number
)
	local strokes = SlashPath.strokes(clip)
	for i, stroke in strokes do
		local last = heavy and i == #strokes
		local at = stroke.from / speed - 0.04
		local pitch = 1 + (i - 1) * 0.06
		after(at, root, if last then "whoosh_heavy" else "whoosh_light", volume, if whole then 0.7 else pitch)
		if last or i == 1 then
			after(at, root, "glow", volume * (if last then 0.6 else 0.35), pitch * 1.15)
		end
		if last and whole then
			after(at, root, "bass_boom", 0.45 * volume, 0.9)
		end
	end
end

-- The full blade is in someone: the soul is dragged out, then tears free after `rip` seconds.
function Voice.drain(root: BasePart, rip: number)
	after(0, root, "melt_away", 0.8, 0.65)
	after(rip, root, "glow", 0.9, 0.8)
	after(rip, root, "whoosh_heavy", 0.7, 1.2)
	after(rip, root, "bass_boom", 0.4, 1.1)
end

function Voice.hit(at: Vector3, heavy: boolean)
	Kit.play(if heavy then "hit_heavy" else "blade_hit", at, { pitch = if heavy then 0.9 else 1 })
	Kit.play("glow", at, { volume = if heavy then 0.7 else 0.4, pitch = 1.3 })
	if heavy then
		Kit.play("bass_boom", at, { volume = 0.45 })
	end
end

-- The sword forms out of light, or breaks up into it.
function Voice.stow(root: BasePart, away: boolean)
	if away then
		after(0, root, "melt_away", 0.6, 1.1)
	else
		after(0, root, "glow", 0.5, 1.3)
		after(0.05, root, "whoosh_light", 0.7, 1.1)
	end
end

-- The first draw (the summon clip): the soul is pulled out, lifted, and swept down as a sword.
function Voice.reveal(root: BasePart)
	after(0.2, root, "melt_away", 0.7, 0.75)
	after(0.45, root, "glow", 0.8, 0.8)
	after(0.6, root, "whoosh_heavy", 0.7, 0.8)
	after(1, root, "glow", 0.8, 1.2)
	after(1.38, root, "whoosh_heavy", 0.9, 0.9)
	after(1.46, root, "bass_boom", 0.7, 0.8)
end

return Voice
