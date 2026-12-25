--!strict
-- What the Inkdragon sounds like: a wet brush, heavy cloth and dark air, never steel. The dragon is a breath and a wave.
-- The storm (Show) and the block (init) play their roles from this list too.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Parent.Parent.FireballFx.Kit)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

-- { id, volume, lowest pitch, highest pitch, length, quiet lead-in }
local ROLES: { [string]: { { number } } } = {
	ink_swing = { -- the air of a light cut
		{ 136133613173391, 0.4, 0.86, 0.92, 0.6, 0 },
		{ 106835229871188, 0.4, 0.86, 0.92, 0.6, 0 },
		{ 140553108821312, 0.4, 0.86, 0.92, 0.6, 0 },
	},
	ink_sweep = { { 112688122823094, 0.6, 0.84, 0.9, 1.6, 0 } }, -- the air of a heavy one
	ink_brush = { -- the wet stroke over it
		{ 71623268794847, 0.25, 0.94, 1.04, 0.8, 0 },
		{ 120255813105306, 0.25, 0.94, 1.04, 0.8, 0 },
		{ 120754047680463, 0.25, 0.94, 1.04, 0.8, 0 },
	},
	ink_hit = {
		{ 9113520514, 0.5, 0.86, 0.94, 0.7, 0 },
		{ 96026354956904, 0.5, 0.86, 0.94, 0.7, 0 },
		{ 75621804779623, 0.5, 0.86, 0.94, 0.7, 0 },
	},
	ink_heavy = { { 9120318095, 0.6, 0.94, 1.02, 1.8, 0 } }, -- the low body of a heavy hit
	ink_rise = { { 105830065218185, 0.5, 0.8, 0.84, 2, 0 } }, -- ink climbs
	ink_dragon = { { 118898560719890, 0.7, 0.86, 0.92, 2, 0 } },
	ink_wave = { { 92008007713196, 0.6, 0.8, 0.86, 3, 0 } },
	ink_burst = { { 9119477732, 0.9, 0.84, 0.9, 3, 0 } },
	ink_boom = { { 9113551598, 0.6, 1, 1.06, 2.4, 0 } },
}
for role, variants in ROLES do
	Kit.SOUNDS[role] = variants :: any
end

local EARLY = 0.04 -- s: the air is heard just before the fastest frame

local Voice = {
	swing = function(held: Held, step: number, clip: WeaponAnims.Clip, heavy: boolean, speed: number)
		local trail = clip.trail
		if trail == nil then
			return
		end
		task.delay(math.max(trail[1] - EARLY, 0) / speed, function()
			if not held.root.Parent then
				return
			end
			local quick = math.clamp(speed, 0.85, 1.2)
			if heavy then
				Kit.play("ink_sweep", held.root, { pitch = quick })
				Kit.play("ink_brush", held.root, { pitch = 0.8 * quick, volume = 1.3 })
			else
				Kit.play("ink_swing", held.root, { pitch = quick * (if step == 3 then 0.9 else 1) })
				Kit.play("ink_brush", held.root, { pitch = quick })
			end
		end)
	end,
	hit = function(at: Vector3, _step: number, heavy: boolean)
		Kit.play("ink_hit", at, { pitch = if heavy then 0.82 else 1, volume = if heavy then 1.3 else 1 })
		if heavy then
			Kit.play("ink_heavy", at)
		end
	end,
	reveal = function(held: Held)
		Kit.play("ink_rise", held.root)
		task.delay(0.6, Kit.play, "ink_brush", held.root, { pitch = 0.75, volume = 1.4 }) -- the stroke along the hand
		task.delay(0.8, Kit.play, "ink_dragon", held.root, { pitch = 1.35, volume = 0.45 }) -- the small dragon
	end,
	stow = function(root: BasePart, away: boolean)
		Kit.play("ink_brush", root, { pitch = if away then 0.85 else 1.1, volume = 0.8 })
		if not away then
			Kit.play("ink_swing", root, { volume = 0.6 })
		end
	end,
	raise = function(held: Held)
		Kit.play("ink_brush", held.root, { pitch = 0.9 })
	end,
}

return Voice
