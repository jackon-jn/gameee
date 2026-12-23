--!strict
-- The sounds of the soul sword: dull, dry blows and torn breath (art/soulsword/sounds.py). No bells, no shimmer, no
-- ringing steel. Local only.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)

local Kit = require(script.Parent.Parent.Parent.FireballFx.Kit)

local Voice = {}

local RIP_LANDS = 0.3 -- seconds into its recording at which the soul slams home

local function after(wait: number, root: BasePart, sound: string, volume: number, pitch: number)
	task.delay(math.max(wait, 0), function()
		if root.Parent then
			Kit.play(sound, root, { volume = volume, pitch = pitch })
		end
	end)
end

-- One attack: every stroke of its clip is heard when the blade moves, each a little higher than the one before.
function Voice.swing(root: BasePart, clip: WeaponAnims.Clip, heavy: boolean, volume: number, speed: number)
	local strokes = SlashPath.strokes(clip)
	for i, stroke in strokes do
		local last = heavy and i == #strokes
		local pitch = 1 + (i - 1) * 0.06
		after(stroke.from / speed - 0.04, root, if last then "soul_swing_heavy" else "soul_swing", volume, pitch)
	end
end

-- The full blade is in someone: the soul is blasted out behind them, and slams back in after `rip` seconds.
function Voice.drain(root: BasePart, rip: number)
	after(0, root, "soul_blast", 1, 1)
	after(rip - RIP_LANDS, root, "soul_rip", 1, 1)
end

function Voice.hit(at: Vector3, heavy: boolean)
	Kit.play(if heavy then "soul_hit_heavy" else "soul_hit", at)
end

-- The sword comes off the back, or knocks against it again.
function Voice.stow(root: BasePart, away: boolean)
	after(0, root, if away then "soul_stow" else "soul_draw", 0.8, 1)
end

-- The first draw (the summon clip): souls gather, thicker and thicker, and the blade locks into the hand.
function Voice.reveal(root: BasePart)
	after(0, root, "soul_summon", 1, 1)
end

return Voice
