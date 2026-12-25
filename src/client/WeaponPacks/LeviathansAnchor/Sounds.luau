--!strict
-- The sounds of the Leviathan's Anchor: { id, volume, lowest pitch, highest pitch, end, start } in seconds of the file. All
-- six numbers are needed: the shared player stays silent without them. Volumes come from the measured peak of each file.
local Kit = require(script.Parent.Parent.Parent.FireballFx.Kit)

local ROLES: { [string]: { { number } } } = {
	-- the weight of the anchor
	leviathansanchor_swing = {
		{ 134066185188186, 0.46, 0.8, 0.86, 0.68, 0 },
		{ 121196317531915, 0.23, 0.74, 0.8, 0.7, 0 },
		{ 71623268794847, 0.46, 0.84, 0.9, 0.9, 0 },
	},
	-- the sea it cuts loose
	leviathansanchor_wave = {
		{ 105830065218185, 0.75, 0.86, 0.94, 1.6, 0.14 },
		{ 83206053811382, 0.72, 0.84, 0.92, 1.6, 0.1 },
		{ 75153966045944, 0.68, 0.84, 0.92, 1.7, 0.15 },
	},
	leviathansanchor_chain = {
		{ 9113760351, 0.32, 0.72, 0.8, 1.2, 0 },
		{ 9113760343, 0.4, 0.72, 0.8, 1, 0 },
	},
	leviathansanchor_haul = { { 9113763820, 0.18, 0.72, 0.78, 2, 1 } },
	leviathansanchor_hit = {
		{ 9119479420, 1.2, 0.9, 1, 1.4, 0.4 },
		{ 9119479412, 1.55, 0.9, 1, 1.5, 0.2 },
		{ 9119479600, 1.8, 0.9, 1, 1.8, 0.56 },
	},
	leviathansanchor_thump = { { 9113551598, 1.8, 1, 1.1, 1.6, 0.28 } },
	leviathansanchor_slam = { { 9120611188, 1.5, 0.86, 0.92, 2.6, 0.08 } },
	leviathansanchor_crash = { { 9120611160, 2.3, 0.84, 0.88, 4, 0.08 } },
	leviathansanchor_boom = { { 140444772783725, 0.36, 0.9, 0.95, 2, 0 } },
	leviathansanchor_surge = { { 9120607006, 0.42, 0.8, 0.86, 2.2, 0.2 } },
	-- a whale's voice: its loudest moment falls on the blow of the beast
	leviathansanchor_call = { { 9113906939, 1.6, 0.7, 0.74, 4.4, 1.55 } },
}

for role, variants in ROLES do
	Kit.SOUNDS[role] = variants
end

return {}
