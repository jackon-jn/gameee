--!strict
-- The sounds of the Magma Heart: { id, volume, pitch from, pitch to, end, start } in seconds of the file. All public
-- Roblox sounds (docs/CREDITS.md). Volumes are set from the measured peak of each file.
local Kit = require(script.Parent.Parent.Parent.FireballFx.Kit)

local ROLES: { [string]: { { number } } } = {
	-- the weight of the axe
	magmaheart_swing = {
		{ 84002783731517, 0.4, 0.95, 1.01, 0.7, 0.17 },
		{ 121196317531915, 0.4, 0.92, 0.98, 0.7, 0.06 },
		{ 92069966831247, 0.4, 0.95, 1.01, 0.9, 0.09 },
	},
	magmaheart_swing_heavy = {
		{ 84002783731517, 0.5, 0.82, 0.87, 0.7, 0.02 },
		{ 121196317531915, 0.5, 0.78, 0.83, 0.7, 0.03 },
		{ 92069966831247, 0.5, 0.8, 0.85, 0.9, 0.05 },
	},
	magmaheart_flame = { -- the lava it throws
		{ 129681329812319, 0.6, 0.9, 0.96, 0.8, 0.21 },
		{ 102348163113009, 0.6, 0.9, 0.96, 1.3, 0.09 },
	},
	magmaheart_hit_stone = {
		{ 9118613208, 0.45, 0.9, 0.96, 1.4, 0.12 },
		{ 9118613863, 0.45, 0.9, 0.96, 1.4, 0.12 },
		{ 9119041618, 0.45, 0.9, 0.96, 1.4, 0.13 },
	},
	magmaheart_hit_heat = {
		{ 134526200875251, 0.56, 0.92, 0.98, 1, 0.07 },
		{ 121652772516733, 0.37, 0.92, 0.98, 1.2, 0.1 },
	},
	magmaheart_slam = {
		{ 87209512433641, 0.4, 0.95, 1, 2.6, 0.5 },
		{ 124281267202132, 0.58, 0.95, 1, 1.4, 0.24 },
	},
	magmaheart_crack = {
		{ 122957771907615, 0.4, 0.94, 1, 1.2, 0.03 },
		{ 90630300413449, 0.6, 0.94, 1, 2.5, 0.05 },
	},
	magmaheart_burst = { { 73607717437226, 0.52, 0.96, 1, 1.9, 0.25 } },
	magmaheart_gush = { { 81886744378230, 0.6, 0.94, 0.98, 4.2, 0.06 } },
	magmaheart_roar = { { 78709310575131, 0.45, 0.92, 0.96, 3.8, 0.1 } },
	magmaheart_rubble = { { 9114431341, 0.6, 0.95, 1, 6, 0.17 } },
	magmaheart_scrape = { { 9118666385, 1.6, 0.95, 1, 2, 0 } },
	magmaheart_forge = { { 99890621767511, 0.5, 1, 1, 5.5, 1.8 } },
	magmaheart_ignite = { { 103911273184692, 0.5, 0.96, 1.02, 1.6, 0.23 } },
	magmaheart_raise = { { 86183360052690, 0.35, 0.96, 1.02, 1.2, 0.02 } },
	magmaheart_block = { { 9118614998, 0.6, 0.94, 1, 1.6, 0.18 } },
	magmaheart_parry = { { 9118617342, 0.5, 0.96, 1.02, 0.9, 0.07 } },
}

local LOUD = 0.68 -- the full mix, first person too, stays 1 dB under the top

for role, variants in ROLES do
	for _, one in variants do
		one[2] *= LOUD
	end
	Kit.SOUNDS[role] = variants
end

return {}
