--!strict
-- Client: the sounds of Golden Repair. Deep game swings, real pottery and plates for the shards, and
-- reversed whooshes that end in a click for the gold that pulls them home.
local Kit = require(script.Parent.Parent.Parent.FireballFx.Kit)

-- id, volume, lowest and highest pitch, where it ends and where it starts in seconds.
local ROLES: { [string]: { { number } } } = {
	goldenrepair_swing = {
		{ 84002783731517, 0.4, 0.95, 1.01, 0.7, 0.17 },
		{ 121196317531915, 0.4, 0.92, 0.98, 0.7, 0.06 },
		{ 92069966831247, 0.4, 0.95, 1.01, 0.9, 0.09 },
	},
	goldenrepair_swing_heavy = {
		{ 84002783731517, 0.5, 0.82, 0.87, 1, 0.02 },
		{ 121196317531915, 0.5, 0.78, 0.83, 1, 0.03 },
		{ 92069966831247, 0.5, 0.8, 0.85, 1.1, 0.05 },
	},
	goldenrepair_gleam = {
		{ 9126220986, 0.3, 0.7, 0.74, 1.2, 0.01 },
		{ 9126221312, 0.3, 0.7, 0.74, 1.2, 0.02 },
	},
	goldenrepair_hit = {
		{ 9119605242, 0.6, 0.8, 0.86, 1, 0.01 },
		{ 9119603829, 0.6, 0.8, 0.86, 1, 0.005 },
		{ 9119604238, 0.6, 0.8, 0.86, 1, 0.005 },
	},
	goldenrepair_break = {
		{ 9117859890, 0.5, 0.94, 1, 1.5, 0.33 },
		{ 9117859288, 0.5, 0.94, 1, 1.7, 0.41 },
		{ 9117859711, 0.5, 0.94, 1, 1.5, 0.17 },
	},
	goldenrepair_break_heavy = {
		{ 9117859012, 0.6, 0.84, 0.9, 3, 0.17 },
		{ 9117859676, 0.6, 0.84, 0.9, 3, 1.3 },
		{ 9117860112, 0.6, 0.84, 0.9, 3.4, 1.34 },
	},
	goldenrepair_slam = {
		{ 87209512433641, 0.4, 0.95, 1, 2.6, 0.5 },
		{ 124281267202132, 0.5, 0.95, 1, 1.4, 0.24 },
	},
	goldenrepair_pull = {
		{ 9118161043, 0.5, 1, 1.05, 2.95, 2.5 },
		{ 9118160677, 0.5, 1, 1.05, 2.3, 1.85 },
	},
	goldenrepair_build = { { 9125626856, 0.4, 0.8, 0.84, 3, 1.75 } },
	goldenrepair_set = {
		{ 9113560114, 0.5, 0.86, 0.92, 0.8, 0.01 },
		{ 9113560118, 0.5, 0.86, 0.92, 0.8, 0.06 },
		{ 9113560108, 0.5, 0.86, 0.92, 0.8, 0.08 },
	},
	goldenrepair_seam = { { 9126219292, 0.4, 0.62, 0.66, 2, 0.01 } },
	goldenrepair_burst = { { 9117652909, 0.7, 0.8, 0.86, 4, 0.42 }, { 9117652897, 0.7, 0.8, 0.86, 4, 0.52 } },
	goldenrepair_boom = { { 9113551995, 0.6, 0.95, 1, 3.4, 1.1 }, { 9113552058, 0.6, 0.95, 1, 2.6, 0.32 } },
	goldenrepair_block = {
		{ 9119604749, 0.6, 0.76, 0.82, 1.2, 0 },
		{ 9118614998, 0.6, 0.95, 1, 1.6, 0.18 },
	},
}
local LOUD = 0.55 -- the whole weapon, so its loudest mix stays under full scale

for role, variants in ROLES do
	for _, one in variants do
		one[2] *= LOUD
	end
	Kit.SOUNDS[role] = variants
end

return {}
