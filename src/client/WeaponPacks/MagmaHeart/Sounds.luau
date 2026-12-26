--!strict
-- The sounds of the Magma Heart: { id, volume, pitch from, pitch to, end, start } in seconds of the file. All public
-- Roblox sounds (docs/CREDITS.md). Volumes are set from the measured peak of each file.
local Kit = require(script.Parent.Parent.Parent.FireballFx.Kit)

local ROLES: { [string]: { { number } } } = {
	-- the weight of the axe
	magmaheart_swing = {
		{ 9126229490, 0.4, 0.95, 1.01, 0.7, 0 },
		{ 9114373678, 0.4, 0.92, 0.98, 0.7, 0 },
		{ 9126229927, 0.4, 0.95, 1.01, 0.9, 0 },
	},
	magmaheart_swing_heavy = {
		{ 9126229490, 0.5, 0.82, 0.87, 0.7, 0 },
		{ 9114373678, 0.5, 0.78, 0.83, 0.7, 0 },
		{ 9126229927, 0.5, 0.8, 0.85, 0.9, 0 },
	},
	magmaheart_flame = { -- the lava it throws
		{ 9114446852, 0.6, 0.9, 0.96, 0.8, 0 },
		{ 9114428740, 0.6, 0.9, 0.96, 1.3, 0 },
	},
	magmaheart_hit_stone = {
		{ 9118613208, 0.45, 0.9, 0.96, 1.4, 0.12 },
		{ 9118613863, 0.45, 0.9, 0.96, 1.4, 0.12 },
		{ 9119041618, 0.45, 0.9, 0.96, 1.4, 0.13 },
	},
	magmaheart_hit_heat = {
		{ 9120705982, 0.56, 0.92, 0.98, 1, 0 },
		{ 9120057087, 0.37, 0.92, 0.98, 1.2, 0 },
	},
	magmaheart_slam = {
		{ 9118587494, 0.4, 0.95, 1, 2.6, 0 },
		{ 9118690959, 0.58, 0.95, 1, 1.4, 0 },
	},
	magmaheart_crack = {
		{ 9118587973, 0.4, 0.94, 1, 1.2, 0 },
		{ 9114858583, 0.6, 0.94, 1, 2.5, 0 },
	},
	magmaheart_burst = { { 9114224721, 0.52, 0.96, 1, 1.9, 0 } },
	magmaheart_gush = { { 9114428537, 0.6, 0.94, 0.98, 4.2, 0 } },
	magmaheart_roar = { { 9114035117, 0.45, 0.92, 0.96, 3.8, 0 } },
	magmaheart_rubble = { { 9114431341, 0.6, 0.95, 1, 6, 0.17 } },
	magmaheart_scrape = { { 9118666385, 1.6, 0.95, 1, 2, 0 } },
	magmaheart_forge = { { 9118661753, 0.5, 1, 1, 5.5, 0 } },
	magmaheart_ignite = { { 9119805147, 0.5, 0.96, 1.02, 1.6, 0 } },
	magmaheart_raise = { { 9125883698, 0.35, 0.96, 1.02, 1.2, 0 } },
	magmaheart_block = { { 9118614998, 0.6, 0.94, 1, 1.6, 0.18 } },
	magmaheart_parry = { { 9118617342, 0.5, 0.96, 1.02, 0.9, 0.07 } },
}

local LOUD = 0.55 -- the full mix, first person too, stays 1 dB under the top

for role, variants in ROLES do
	for _, one in variants do
		one[2] *= LOUD
	end
	Kit.SOUNDS[role] = variants
end

return {}
