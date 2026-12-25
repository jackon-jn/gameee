--!strict
-- The sounds of the Leviathan's Anchor: { id, volume, lowest pitch, highest pitch, ends at, starts at }.
local Kit = require(script.Parent.Parent.Parent.FireballFx.Kit)

local LOUD = 0.55

local ROLES: { [string]: { { number } } } = {
	leviathansanchor_swing = {
		{ 134066185188186, 0.5, 0.8, 0.86 },
		{ 121196317531915, 0.4, 0.74, 0.8 },
	},
	leviathansanchor_wave = {
		{ 105830065218185, 0.6, 0.86, 0.94 },
		{ 83206053811382, 0.6, 0.84, 0.92 },
		{ 75153966045944, 0.6, 0.84, 0.92 },
	},
	leviathansanchor_chain = {
		{ 9113760351, 0.6, 0.72, 0.8 },
		{ 9113760343, 0.6, 0.72, 0.8 },
	},
	leviathansanchor_haul = { { 9113763820, 0.6, 0.72, 0.78 } },
	leviathansanchor_hit = {
		{ 9119479420, 0.6, 0.9, 1 },
		{ 9119479412, 0.6, 0.9, 1 },
		{ 9119479600, 0.6, 0.9, 1 },
	},
	leviathansanchor_thump = { { 9113551598, 0.7, 1, 1.1, 0.7 } },
	leviathansanchor_slam = { { 9120611188, 0.8, 0.86, 0.92, 2.2 } },
	leviathansanchor_crash = { { 9120611160, 1, 0.84, 0.88, 3 } },
	leviathansanchor_boom = { { 140444772783725, 0.8, 0.9, 0.95 } },
	leviathansanchor_surge = { { 9120607006, 0.7, 0.8, 0.86 } },
	leviathansanchor_call = { { 9113906939, 0.8, 0.7, 0.74 } },
}

for role, variants in ROLES do
	for _, variant in variants do
		variant[2] *= LOUD
	end
	Kit.SOUNDS[role] = variants
end

return {}
