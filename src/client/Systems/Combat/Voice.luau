--!strict
-- The sounds of the soul sword: an anime blade, not a steel one. Short dark slashes with the souls whispering behind
-- them; the big blows swell before they land. No bells, no ringing steel. The sand staff keeps the slashes and has sand
-- where the sword has souls (`OWN`); its big moments sound in WeaponFx/Sandstorm. Local only.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)

local Kit = require(script.Parent.Parent.Parent.FireballFx.Kit)

local Voice = {}

local RIP_LANDS = 1.2 -- seconds into its sound at which the soul slams home
-- Seconds into each sound at which it is loudest: the blade is fastest in the middle of its stroke.
local PEAK, HEAVY_PEAK = 0.1, 0.28

-- What another weapon plays in place of a sound of the sword.
local OWN: { [string]: { [string]: string } } = {
	SunSpear = {
		soul_wail = "sand_hiss",
		soul_breath = "sand_hiss",
		soul_hit = "sand_hit",
		soul_swing_heavy = "sand_whoosh",
	},
}

local function own(id: string?, sound: string): string
	return (id and OWN[id] or {})[sound] or sound
end

local function after(wait: number, root: BasePart, sound: string, volume: number, pitch: number)
	task.delay(math.max(wait, 0), function()
		if root.Parent then
			Kit.play(sound, root, { volume = volume, pitch = pitch })
		end
	end)
end

-- One attack: every stroke of its clip is heard when the blade moves, each a little higher than the one before.
function Voice.swing(root: BasePart, id: string, clip: WeaponAnims.Clip, heavy: boolean, volume: number, speed: number)
	local strokes = SlashPath.strokes(clip)
	for i, stroke in strokes do
		local fastest = (stroke.from + stroke.to) / 2 / speed
		after(fastest - PEAK, root, "soul_swing", volume, 1 + (i - 1) * 0.06)
		if i == #strokes then
			after(fastest, root, own(id, "soul_wail"), if heavy then 0.8 else 0.45, 1)
			if heavy then
				after(fastest - HEAVY_PEAK, root, own(id, "soul_swing_heavy"), volume, 1)
			end
		end
	end
end

-- The full blade is in someone: the soul is blasted out behind them, and slams back in after `rip` seconds.
function Voice.drain(root: BasePart, rip: number)
	after(0, root, "soul_boom", 0.55, 1)
	after(0, root, "soul_thump", 0.8, 0.9)
	after(0.04, root, "soul_breath", 0.5, 0.95)
	after(rip - RIP_LANDS, root, "soul_rip", 1, math.max(RIP_LANDS / rip, 1)) -- a fast fighter rips faster
	after(rip, root, "soul_thump", 1, 1)
	after(rip, root, "soul_slam", 1, 1)
end

-- `last`: the cut that ends the combo. It has to be the loudest thing in it, with a breath of souls behind it.
function Voice.hit(at: Vector3, id: string, heavy: boolean, last: boolean)
	if heavy then
		local volume = if not last then 0.65 elseif OWN[id] then 0.45 else 1 -- the storm of the staff strikes later
		Kit.play(own(id, "soul_hit"), at, { volume = 1.4 * volume, pitch = 0.88 })
		Kit.play("soul_thump", at, { volume = 1.1 * volume })
		if last then
			Kit.play(own(id, "soul_breath"), at, { volume = 0.5 })
		end
	else
		Kit.play(own(id, "soul_hit"), at)
		Kit.play("soul_body", at)
	end
end

-- The sword comes off the back, or knocks against it again.
function Voice.stow(root: BasePart, id: string?, away: boolean)
	if away then
		after(0, root, "soul_body", 0.6, 0.8)
	else
		after(0, root, "soul_swing", 0.8, 0.9)
		after(0, root, own(id, "soul_breath"), 0.4, 1.15)
	end
end

-- The first draw (the summon clip): souls gather, thicker and thicker, and the blade locks into the hand.
function Voice.reveal(root: BasePart)
	after(0, root, "soul_summon", 1, 1)
	after(0.95, root, "soul_boom", 0.4, 1.1) -- the last soul is in
	after(1.3, root, "soul_swing", 1, 0.95) -- swept down
	after(1.12, root, "soul_swing_heavy", 0.8, 1)
	after(1.4, root, "soul_wail", 0.8, 1)
end

return Voice
