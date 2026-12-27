--!strict
-- How the body casts each Fire ability (key rows: see WeaponAnims). Simple stand-in poses of the prototype.
local Abilities = {}

-- stylua: ignore start
--    time   right arm            left arm         body            whole body
--           pitch out roll wrist pitch out roll   lean twist roll  stance spin lift flip

-- The sun winds up beside the head, then one flick.
Abilities["Flicked Sun"] = {
	hit = 0.5, track = 0.55, range = 100, keys = {
		{ 0, 0, 5, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0 },
		{ 0.12, 70, 20, 0, 0, 20, 20, 0, -4, -20, 0, 0.3, 0, 0, 0 },
		{ 0.42, 84, 26, 0, -20, 30, 16, 0, -10, -30, 0, 0.4, 0, 0, 0 },
		{ 0.5, 92, -6, 0, 40, -26, 20, 0, 12, 26, 0, 0.6, 0, 0, 0 },
		{ 0.66, 84, -10, 0, 10, -20, 18, 0, 8, 20, 0, 0.5, 0, 0, 0 },
		{ 0.9, 0, 5, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0 },
	},
}

-- The raised hand leads the flame.
Abilities["Gathering Flame"] = {
	hit = 0.16, track = 1.5, range = 70, keys = {
		{ 0, 0, 5, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0 },
		{ 0.18, 168, 8, 0, 0, -20, 18, 0, -6, 10, 0, 0.3, 0, 0, 0 },
		{ 0.6, 150, 14, 0, 0, -16, 20, 0, -2, -8, 0, 0.3, 0, 0, 0 },
		{ 1.3, 146, 2, 0, 0, -20, 20, 0, 4, 10, 0, 0.3, 0, 0, 0 },
		{ 1.55, 0, 5, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0 },
	},
}

-- Arms wide while the heat rises, then both hands down.
Abilities["Flashover"] = {
	charge = 1, hold = 0.3, hit = 0.2, range = 90, area = 22, grow = 23, keys = {
		{ 0, 0, 5, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0 },
		{ 0.12, 70, 74, 0, 0, 70, 74, 0, -20, 0, 0, 0.4, 0, 0, 0 },
		{ 0.3, 58, 84, 0, 0, 58, 84, 0, -26, 0, 0, 0.5, 0, 0.1, 0 },
		{ 0.42, -34, 26, 0, 0, -34, 26, 0, 26, 0, 0, 0.7, 0, 0, 0 },
		{ 0.7, 0, 5, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0 },
	},
}

-- Goes out low, stands up with open arms.
Abilities["Rekindle"] = {
	hit = 0.1, range = 70, keys = {
		{ 0, 0, 5, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0 },
		{ 0.1, 30, 10, 0, 0, 30, 10, 0, 20, 0, 0, 0.8, 0, -0.3, 0 },
		{ 0.42, 30, 10, 0, 0, 30, 10, 0, 20, 0, 0, 0.8, 0, -0.3, 0 },
		{ 0.55, 60, 70, 0, 0, 60, 70, 0, -14, 0, 0, 0.4, 0, 0, 0 },
		{ 0.85, 0, 5, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0 },
	},
}

-- A low lunge, arms trailing like flames.
Abilities["Leaping Fire"] = {
	hit = 0.08, track = 1, range = 36, keys = {
		{ 0, 0, 5, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0 },
		{ 0.06, -40, 14, 0, 0, -30, 20, 0, 16, -24, 0, 0.8, 0, 0, 0 },
		{ 0.16, 96, 10, 0, 0, -40, 22, 0, 26, 30, 0, 1, 0, 0, 0 },
		{ 0.45, 80, 14, 0, 0, 40, 22, 0, 18, -24, 0, 0.8, 0, 0, 0 },
		{ 0.7, 0, 5, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0 },
	},
}

-- The free arm is the neck of the dragon; the sword arm stays free, and a swing takes the pose over at once.
Abilities["Hand Dragon"] = {
	hit = 0.12, track = 2.2, range = 30, keys = {
		{ 0, 0, 5, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0 },
		{ 0.1, -24, 18, 0, 0, 96, 2, 0, 8, -18, 0, 0.3, 0, 0, 0 },
		{ 0.2, -16, 14, 0, 0, 90, 0, 0, 5, -16, 0, 0.3, 0, 0, 0 },
		{ 2.05, -16, 14, 0, 0, 92, 0, 0, 5, -16, 0, 0.3, 0, 0, 0 },
		{ 2.15, -20, 16, 0, 0, 104, -4, 0, 10, -24, 0, 0.4, 0, 0, 0 },
		{ 2.4, 0, 5, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0 },
	},
}

-- Curls up, then throws the chest open.
Abilities["White Heat"] = {
	hit = 0.3, range = 13, keys = {
		{ 0, 0, 5, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0 },
		{ 0.2, 70, -20, 0, 0, 70, -20, 0, 30, 0, 0, 0.9, 0, -0.3, 0 },
		{ 0.32, 40, 84, 0, 0, 40, 84, 0, -26, 0, 0, 0.7, 0, 0.1, 0 },
		{ 0.6, 30, 70, 0, 0, 30, 70, 0, -18, 0, 0, 0.5, 0, 0, 0 },
		{ 0.8, 0, 5, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0 },
	},
}

-- Arms wide to call the fire, then both hands to the chest.
Abilities["Devour"] = {
	hit = 0.2, range = 18, keys = {
		{ 0, 0, 5, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0 },
		{ 0.18, 80, 70, 0, 0, 80, 70, 0, -16, 0, 0, 0.5, 0, 0, 0 },
		{ 0.4, 70, -30, 0, 0, 70, -30, 0, 14, 0, 0, 0.6, 0, 0, 0 },
		{ 0.75, 0, 5, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0 },
	},
}

-- stylua: ignore end

return Abilities
