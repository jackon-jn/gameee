--!strict
-- How each kind of weapon calls an ability (pure data): the body moves every ability shares, where it leaves from, and
-- small differences in feel. Damage never depends on the weapon. Spec: docs/anims/casting.md.
-- Rows have the columns of a weapon clip (Shared.WeaponAnims).
local WeaponAnims = require(script.Parent.Parent.WeaponAnims)
local WeaponStyles = require(script.Parent.Parent.WeaponStyles)

type Row = WeaponAnims.Row
export type Clip = { keys: { Row }, hit: number, hold: number? }
export type Style = {
	from: string, -- where it gathers: "hand" | "blade" | "ground" | "tip" | "head" | "beside"
	offset: Vector3, -- the same place in root space (right, up, back), for the server
	speed: number, -- of what it throws
	size: number, -- of its blast
	range: number, -- of its aim
	pierce: number, -- enemies a throw passes through before it stops
	draw: Clip, -- take it out; waits at `hold`
	low: Clip, -- the same for something that will be thrown up at the sky: held by the hip; waits at `hold`
	throw: Clip,
	lob: Clip,
	raise: Clip, -- an underhand swing up at the sky; waits at `hold`, the rest of the clip pulls it down
}

local Casting = {}

Casting.LIMIT = 0.15 -- no number of a weapon is further from bare hands than this share
Casting.LOB = 40 -- studs a lob reaches
Casting.SKY = 64 -- studs above the ground: a ring that opens in the sky
Casting.PLACE_REACH = 60 -- studs away an ability that is placed while held can be steered
Casting.PLACE_SPEED = 32 -- studs a second it follows the aim

local function rest(t: number, spin: number?): Row
	return { t, 0, 5, 0, 0, 0, 5, 0, 0, 0, 0, 0, spin or 0, 0, 0 }
end

Casting.STYLES = {
	-- The open palm; a full turn, then the arm whips over.
	Fists = {
		from = "hand",
		offset = Vector3.new(1.4, 1.4, -1.4),
		speed = 1,
		size = 1,
		range = 1,
		pierce = 0,
		draw = {
			hit = 0.16,
			hold = 0.2,
			keys = {
				rest(0),
				{ 0.08, 20, 40, 0, 0, -20, 20, 0, 6, -20, 0, 10, 0, 0, 0 },
				{ 0.2, 78, 34, 0, 0, -18, 26, 0, -3, -14, 0, 16, 0, 0, 0 },
				rest(0.42),
			},
		},
		throw = {
			hit = 0.3,
			keys = {
				rest(0),
				{ 0.1, 30, 80, 0, 0, 30, 60, 0, -4, 20, 0, 0, 110, 0.2, 0 },
				{ 0.21, -30, 70, 0, 0, 80, 20, 0, -10, -38, 0, 18, 290, 0.3, 0 },
				{ 0.3, 98, 2, 0, 0, -40, 30, 0, 16, 42, 0, 34, 360, 0, 0 },
				{ 0.44, 72, -18, 0, 0, -46, 26, 0, 20, 50, 0, 34, 360, 0, 0 },
				rest(0.66, 360),
			},
		},
		lob = {
			hit = 0.36,
			keys = {
				rest(0),
				{ 0.09, -34, 24, 0, 0, -34, 24, 0, 18, 0, 0, 10, 0, -0.4, 0 },
				{ 0.24, 176, 12, 0, 0, 168, 12, 0, -18, 0, 0, 12, 0, 1.6, 0 },
				{ 0.36, 74, 4, 0, 0, 66, 6, 0, 24, 0, 0, 26, 0, 1.2, 0 },
				{ 0.52, 34, 10, 0, 0, 26, 12, 0, 20, 0, 0, 20, 0, 0, 0 },
				rest(0.72),
			},
		},
		low = {
			hit = 0.16,
			hold = 0.22,
			keys = {
				rest(0),
				{ 0.1, 26, 34, 0, 0, -8, 24, 0, 4, -10, 0, 12, 0, 0, 0 },
				{ 0.22, -16, 30, 0, 0, 34, 24, 0, 18, -30, 0, 30, 0, -0.5, 0 },
				rest(0.46),
			},
		},
		raise = {
			hit = 0.24,
			hold = 0.26,
			keys = {
				rest(0),
				{ 0.09, -40, 26, 0, 0, 44, 22, 0, 26, -36, 0, 34, 0, -0.7, 0 },
				{ 0.26, 172, 10, 0, 0, 34, 42, 0, -9, -8, 0, 22, 0, 0, 0 },
				{ 0.36, 178, 6, 0, 0, 60, 40, 0, -14, -12, 0, 20, 0, 0.2, 0 },
				{ 0.48, 40, 6, 0, 0, -40, 34, 0, 28, 22, 0, 34, 0, 0, 0 },
				{ 0.62, 30, 8, 0, 0, -34, 30, 0, 24, 18, 0, 30, 0, 0, 0 },
				rest(0.84),
			},
		},
	},
	-- Fire runs up the blade and is flung off its point with a cut.
	Sword = {
		from = "blade",
		offset = Vector3.new(1.2, 2.6, -2),
		speed = 1.12,
		size = 1,
		range = 1,
		pierce = 0,
		draw = {
			hit = 0.18,
			hold = 0.24,
			keys = {
				rest(0),
				{ 0.1, 30, -20, -20, 40, 40, 0, 0, 4, 24, 0, 10, 0, 0, 0 },
				{ 0.24, 74, 20, -10, -22, -14, 24, 0, -4, -18, 0, 20, 0, 0, 0 },
				rest(0.46),
			},
		},
		throw = {
			hit = 0.26,
			keys = {
				rest(0),
				{ 0.14, 118, 62, 30, -30, 50, 10, 0, -10, -48, 0, 20, 0, 0.2, 0 },
				{ 0.26, 82, -20, 40, 74, -30, 40, 0, 16, 44, 0, 34, 0, 0, 0 },
				{ 0.4, 48, -40, 40, 80, -40, 40, 0, 18, 56, 0, 34, 0, 0, 0 },
				rest(0.62),
			},
		},
		lob = {
			hit = 0.34,
			keys = {
				rest(0),
				{ 0.12, 10, 26, 0, 70, 10, 20, 0, 20, -20, 0, 20, 0, -0.4, 0 },
				{ 0.24, 80, 10, 0, 70, -20, 34, 0, 0, 0, 0, 24, 0, 0.9, 0 },
				{ 0.34, 160, 4, 0, 40, -36, 40, 0, -14, 14, 0, 20, 0, 1.3, 0 },
				{ 0.5, 172, 4, 0, 10, -26, 30, 0, -12, 12, 0, 16, 0, 0.3, 0 },
				rest(0.74),
			},
		},
		low = {
			hit = 0.16,
			hold = 0.22,
			keys = {
				rest(0),
				{ 0.1, 24, 30, 0, 30, -8, 24, 0, 4, -10, 0, 12, 0, 0, 0 },
				{ 0.22, -14, 28, 0, 22, 36, 26, 0, 16, -28, 0, 30, 0, -0.45, 0 },
				rest(0.46),
			},
		},
		raise = {
			hit = 0.26,
			hold = 0.28,
			keys = {
				rest(0),
				{ 0.09, -34, 24, 0, 16, 42, 24, 0, 24, -32, 0, 34, 0, -0.6, 0 },
				{ 0.28, 172, 6, 0, 84, 20, 40, 0, -8, -6, 0, 22, 0, 0, 0 },
				{ 0.38, 184, 6, 0, 50, 60, 30, 0, -14, -10, 0, 20, 0, 0.3, 0 },
				{ 0.5, 56, 0, 0, 72, -34, 34, 0, 28, 16, 0, 36, 0, 0, 0 },
				{ 0.64, 48, 2, 0, 74, -30, 30, 0, 24, 14, 0, 32, 0, 0, 0 },
				rest(0.88),
			},
		},
	},
	-- The point goes into the ground; fire comes up around it and leaves with a wide heave.
	Greatsword = {
		from = "ground",
		offset = Vector3.new(0.8, -0.6, -3.4),
		speed = 0.92,
		size = 1.14,
		range = 1,
		pierce = 0,
		draw = {
			hit = 0.24,
			hold = 0.3,
			keys = {
				rest(0),
				{ 0.12, 120, -14, 0, 0, 120, -10, 0, -10, 0, 0, 14, 0, 0.3, 0 },
				{ 0.24, 46, -18, 0, 30, 46, -14, 0, 16, 0, 0, 26, 0, 0, 0 },
				{ 0.3, 48, -18, 0, 32, 48, -14, 0, 12, 0, 0, 24, 0, 0, 0 },
				rest(0.56),
			},
		},
		throw = {
			hit = 0.34,
			keys = {
				rest(0),
				{ 0.18, 34, 48, 0, 46, 30, -30, 0, 14, -58, 0, 24, 0, 0, 0 },
				{ 0.34, 86, -16, 30, 70, 80, 20, 0, 10, 40, 0, 38, 0, 0.2, 0 },
				{ 0.5, 104, -40, 40, 60, 60, 40, 0, 2, 66, 0, 34, 0, 0, 0 },
				rest(0.76),
			},
		},
		lob = {
			hit = 0.38,
			keys = {
				rest(0),
				{ 0.16, 10, 6, 0, 60, 10, 0, 0, 26, 0, 0, 22, 0, -0.5, 0 },
				{ 0.38, 146, -8, 0, 60, 146, -8, 0, -16, 0, 0, 26, 0, 1.1, 0 },
				{ 0.54, 164, -8, 0, 20, 164, -8, 0, -14, 0, 0, 20, 0, 0.3, 0 },
				rest(0.82),
			},
		},
		low = {
			hit = 0.2,
			hold = 0.28,
			keys = {
				rest(0),
				{ 0.12, 34, -10, 0, 40, 34, -10, 0, 6, -8, 0, 14, 0, 0, 0 },
				{ 0.28, 22, -4, 0, 24, 22, -14, 0, 22, -26, 0, 34, 0, -0.6, 0 },
				rest(0.54),
			},
		},
		raise = {
			hit = 0.28,
			hold = 0.32,
			keys = {
				rest(0),
				{ 0.12, 6, -2, 0, 14, 6, -16, 0, 30, -30, 0, 38, 0, -0.8, 0 },
				{ 0.32, 160, -10, 0, 80, 160, -10, 0, -8, 0, 0, 24, 0, 0, 0 },
				{ 0.42, 176, -10, 0, 40, 176, -10, 0, -16, 0, 0, 22, 0, 0.4, 0 },
				{ 0.56, 48, -12, 0, 62, 48, -12, 0, 30, 0, 0, 38, 0, 0, 0 },
				{ 0.7, 44, -12, 0, 60, 44, -12, 0, 26, 0, 0, 34, 0, 0, 0 },
				rest(0.96),
			},
		},
	},
	-- Fire sits on the point and leaves with a thrust.
	Spear = {
		from = "tip",
		offset = Vector3.new(1, 1.2, -4),
		speed = 1.15,
		size = 0.88,
		range = 1.05,
		pierce = 1,
		draw = {
			hit = 0.18,
			hold = 0.24,
			keys = {
				rest(0),
				{ 0.1, 20, 30, 0, 20, 30, 0, 0, 6, -30, 0, 14, 0, 0, 0 },
				{ 0.24, 50, 8, 0, 44, 60, -10, 0, 4, -24, 0, 26, 0, 0, 0 },
				rest(0.46),
			},
		},
		throw = {
			hit = 0.26,
			keys = {
				rest(0),
				{ 0.15, -34, 24, 0, 100, 70, 0, 0, -4, -54, 0, 30, 0, 0, 0 },
				{ 0.26, 92, 0, 0, 90, -30, 24, 0, 18, 44, 0, 42, 0, 0, 0 },
				{ 0.4, 88, 0, 0, 90, -34, 24, 0, 18, 46, 0, 42, 0, 0, 0 },
				rest(0.62),
			},
		},
		lob = {
			hit = 0.34,
			keys = {
				rest(0),
				{ 0.16, 150, 40, 0, -40, 80, 6, 0, -18, -36, 0, 24, 0, 0.8, 0 },
				{ 0.34, 112, 0, 0, 60, -30, 24, 0, 18, 30, 0, 36, 0, 1.2, 0 },
				{ 0.48, 70, -8, 0, 80, -34, 24, 0, 22, 38, 0, 34, 0, 0.1, 0 },
				rest(0.74),
			},
		},
		low = {
			hit = 0.17,
			hold = 0.24,
			keys = {
				rest(0),
				{ 0.1, 20, 26, 0, 40, -6, 24, 0, 4, -10, 0, 14, 0, 0, 0 },
				{ 0.24, -12, 24, 0, 34, 38, 28, 0, 18, -30, 0, 32, 0, -0.5, 0 },
				rest(0.48),
			},
		},
		raise = {
			hit = 0.24,
			hold = 0.28,
			keys = {
				rest(0),
				{ 0.09, -32, 20, 0, 30, 44, 26, 0, 26, -34, 0, 36, 0, -0.7, 0 },
				{ 0.28, 174, 6, 0, 88, 24, 44, 0, -8, -8, 0, 22, 0, 0, 0 },
				{ 0.38, 180, 6, 0, 88, 40, 40, 0, -12, -10, 0, 20, 0, 0.5, 0 },
				{ 0.5, 40, 6, 0, 0, 36, 10, 0, 24, 8, 0, 34, 0, 0, 0 },
				{ 0.64, 38, 6, 0, 0, 34, 10, 0, 20, 6, 0, 30, 0, 0, 0 },
				rest(0.88),
			},
		},
	},
	-- Fire circles the staff's head and goes where the staff points.
	Staff = {
		from = "head",
		offset = Vector3.new(1.2, 2.4, -2.4),
		speed = 1,
		size = 1,
		range = 1.15,
		pierce = 0,
		draw = {
			hit = 0.18,
			hold = 0.24,
			keys = {
				rest(0),
				{ 0.1, 30, 10, 0, 30, 20, 20, 0, 6, 16, 0, 8, 0, 0, 0 },
				{ 0.24, 66, 14, 0, -40, 20, 34, 0, -4, -8, 0, 14, 0, 0, 0 },
				rest(0.46),
			},
		},
		throw = {
			hit = 0.24,
			keys = {
				rest(0),
				{ 0.13, 100, 34, 0, -70, 66, 6, 0, -10, -34, 0, 18, 0, 0, 0 },
				{ 0.24, 92, 0, 0, 64, -24, 34, 0, 12, 26, 0, 30, 0, 0, 0 },
				{ 0.42, 90, 0, 0, 68, -26, 34, 0, 12, 28, 0, 30, 0, 0, 0 },
				rest(0.62),
			},
		},
		lob = {
			hit = 0.34,
			keys = {
				rest(0),
				{ 0.14, 30, 20, 0, 40, 30, 20, 0, 16, -16, 0, 16, 0, -0.3, 0 },
				{ 0.34, 150, 6, 0, 30, 60, 40, 0, -12, 10, 0, 20, 0, 0.7, 0 },
				{ 0.5, 118, 4, 0, 60, 40, 40, 0, 10, 12, 0, 22, 0, 0.1, 0 },
				rest(0.74),
			},
		},
		low = {
			hit = 0.17,
			hold = 0.24,
			keys = {
				rest(0),
				{ 0.1, 30, 14, 0, 30, 14, 24, 0, 4, -8, 0, 10, 0, 0, 0 },
				{ 0.24, -8, 20, 0, 40, 40, 30, 0, 14, -24, 0, 26, 0, -0.4, 0 },
				rest(0.48),
			},
		},
		raise = {
			hit = 0.24,
			hold = 0.28,
			keys = {
				rest(0),
				{ 0.09, -28, 18, 0, 36, 46, 28, 0, 22, -28, 0, 30, 0, -0.6, 0 },
				{ 0.28, 160, 8, 0, 60, 120, 40, 0, -8, 0, 0, 16, 0, 0, 0 },
				{ 0.38, 172, 8, 0, 40, 140, 40, 0, -12, 0, 0, 16, 0, 0.2, 0 },
				{ 0.5, 58, 6, 0, -30, 40, 20, 0, 18, 6, 0, 26, 0, 0, 0 },
				{ 0.64, 56, 6, 0, -30, 36, 20, 0, 16, 6, 0, 24, 0, 0, 0 },
				rest(0.88),
			},
		},
	},
	-- The book floats and its pages turn; the fire floats beside its reader, who conducts with the free hand.
	Book = {
		from = "beside",
		offset = Vector3.new(-2.2, 1.8, -1),
		speed = 1,
		size = 1,
		range = 1.08,
		pierce = 0,
		draw = {
			hit = 0.16,
			hold = 0.22,
			keys = {
				rest(0),
				{ 0.1, 40, 6, 0, 0, 30, 0, 0, 5, 10, 0, 6, 0, 0, 0 },
				{ 0.22, 58, 6, 0, 0, 30, 46, 0, -2, 8, 0, 10, 0, 0, 0 },
				rest(0.44),
			},
		},
		throw = {
			hit = 0.22,
			keys = {
				rest(0),
				{ 0.12, 50, 10, 0, 0, 40, 86, 0, -6, 30, 0, 10, 0, 0, 0 },
				{ 0.22, 54, 10, 0, 0, 94, -14, 0, 9, -26, 0, 22, 0, 0, 0 },
				{ 0.38, 54, 10, 0, 0, 88, -20, 0, 9, -28, 0, 22, 0, 0, 0 },
				rest(0.58),
			},
		},
		lob = {
			hit = 0.32,
			keys = {
				rest(0),
				{ 0.12, 48, 10, 0, 0, -20, 30, 0, 10, 10, 0, 10, 0, 0, 0 },
				{ 0.32, 60, 10, 0, 0, 166, 14, 0, -10, -8, 0, 14, 0, 0.4, 0 },
				{ 0.48, 54, 10, 0, 0, 90, 4, 0, 8, -16, 0, 18, 0, 0, 0 },
				rest(0.7),
			},
		},
		low = {
			hit = 0.16,
			hold = 0.22,
			keys = {
				rest(0),
				{ 0.1, 50, 8, 0, 0, 24, 30, 0, 4, 8, 0, 10, 0, 0, 0 },
				{ 0.22, 62, 10, 0, 0, -16, 32, 0, 14, 26, 0, 24, 0, -0.4, 0 },
				rest(0.46),
			},
		},
		raise = {
			hit = 0.24,
			hold = 0.26,
			keys = {
				rest(0),
				{ 0.09, 64, 10, 0, 0, -38, 28, 0, 22, 30, 0, 28, 0, -0.6, 0 },
				{ 0.26, 66, 10, 0, 0, 170, 12, 0, -8, 4, 0, 14, 0, 0, 0 },
				{ 0.36, 66, 10, 0, 0, 178, 10, 0, -12, 6, 0, 14, 0, 0.2, 0 },
				{ 0.48, 50, 10, 0, 0, 36, 8, 0, 20, -14, 0, 24, 0, 0, 0 },
				{ 0.62, 50, 10, 0, 0, 32, 10, 0, 18, -12, 0, 22, 0, 0, 0 },
				rest(0.84),
			},
		},
	},
} :: { [string]: Style }

-- The dive has one body for everyone: the weapon stays close. `rise` waits at its top, `fall` head first, then the landing.
Casting.DIVE = {
	rise = {
		hit = 0.1,
		hold = 0.34,
		keys = {
			rest(0),
			{ 0.1, -30, 30, 0, 30, -30, 30, 0, 28, 0, 0, 0, 0, -0.9, 0 },
			{ 0.22, -14, 14, 0, 60, -14, 14, 0, -6, 0, 0, 30, 0, 0, 0 },
			{ 0.34, -22, 10, 0, 60, -22, 10, 0, -10, 0, 0, 34, 0, 0, 0 },
			rest(0.6),
		},
	},
	fall = {
		hit = 0.3,
		hold = 0.42,
		keys = {
			rest(0),
			{ 0.16, 60, 40, 0, 30, 60, 40, 0, 20, 0, 0, 20, 0, 0.6, 60 },
			{ 0.42, -28, 32, 0, 60, -28, 32, 0, 0, 0, 0, 16, 0, 0, 152 },
			rest(0.7, 0),
		},
	},
	land = {
		hit = 0.05,
		keys = {
			rest(0),
			{ 0.07, 24, 30, 0, 30, -60, 50, 0, 44, 16, 0, 44, 0, -1.5, 0 },
			{ 0.24, 20, 30, 0, 30, -56, 46, 0, 38, 14, 0, 40, 0, -1.3, 0 },
			rest(0.56),
		},
	},
} :: { [string]: Clip }
-- Head first and back up again is one whole turn forward.
Casting.DIVE.fall.keys[4][15] = 360

-- The other kinds of recipe-tree weapons cast like the nearest of the six.
local LIKE: { [string]: string } = {
	Katana = "Sword",
	Daggers = "Sword",
	Gauntlets = "Sword",
	Axe = "Greatsword",
	Warhammer = "Greatsword",
	Scythe = "Greatsword",
	Bow = "Staff",
}

-- `weapon`: a kind ("Spear") or the id of a recipe-tree weapon.
function Casting.style(weapon: string?): Style
	local made = WeaponStyles.DATA[weapon or ""]
	local kind = if made then made.class or made.kind else weapon or "Fists"
	return Casting.STYLES[LIKE[kind] or kind] or Casting.STYLES.Fists
end

-- The body move of a phase: "draw", "low", "throw", "lob", "raise" (by weapon) or "rise", "fall", "land" (a dive).
function Casting.clip(weapon: string?, phase: string): Clip?
	return Casting.DIVE[phase] or (Casting.style(weapon) :: any)[phase]
end

-- The dive: up fast, a short look out of the caster's own eyes, then straight down onto the chosen place at one speed. The
-- client that moves the body and the server that follows it use the same numbers ---------------------------------------

Casting.FORCE = "DiveForce" -- the LinearVelocity on the root that carries a dive
Casting.RISE = 0.32 -- seconds up
Casting.HEIGHT = 60 -- studs up
Casting.LOW = 20 -- under a lower roof it does not stop to look round: a short leap of LEAP studs at most
Casting.LEAP = 60
Casting.HOVER = 2 -- seconds to choose; then it dives by itself
Casting.STAND = 3 -- studs from the ground to the middle of a body that stands on it
local DIVE_SPEED = 260 -- further than this in LONGEST seconds: faster still
local SHORTEST, LONGEST = 0.12, 0.9
local DEEP = 400 -- studs under a place in which its ground is looked for
local UP = Vector3.yAxis

-- What a ray meets first: where, and which way that surface faces. Nil: nothing.
export type Ray = (from: Vector3, move: Vector3) -> (Vector3?, Vector3?)

-- Up: starts fast, slows to nothing at the top; its integral over RISE is `height`.
function Casting.riseSpeed(age: number, height: number): Vector3
	return UP * (2 * height / Casting.RISE * math.max(0, 1 - age / Casting.RISE))
end

-- How long the way down from `from` to `to` takes. The speed is the same all the way.
function Casting.diveTime(from: Vector3, to: Vector3): number
	return math.clamp((to - from).Magnitude / DIVE_SPEED, SHORTEST, LONGEST)
end

-- The velocity `dt` seconds before the next look, for a body that has `left` to go: full speed until the last step.
function Casting.diveStep(left: Vector3, speed: number, dt: number): Vector3
	local far = left.Magnitude
	return if far < 0.01 then Vector3.zero else left.Unit * math.min(speed, far / math.max(dt, 1 / 240))
end

-- The place above the wished one, at most `reach` studs from the start.
function Casting.diveOver(origin: Vector3, wish: Vector3, reach: number): Vector3
	local out = (wish - origin) * Vector3.new(1, 0, 1)
	return origin + (if out.Magnitude > reach then out.Unit * reach else out)
end

-- The ground a diver at `body` lands on who points at `aim`: under the point (an enemy, a roof, a slope), at most `reach`
-- studs from the start, and in front of anything that stands in the way.
function Casting.divePlace(body: Vector3, origin: Vector3, aim: Vector3, reach: number, ray: Ray): Vector3
	local over = Casting.diveOver(origin, aim, reach)
	local near = (over - aim) * Vector3.new(1, 0, 1)
	local from = if near.Magnitude < 1 then aim + UP * 3 else Vector3.new(over.X, math.max(body.Y, aim.Y), over.Z)
	local place = ray(from, -UP * DEEP) or from - UP * Casting.STAND
	local way = place + UP * Casting.STAND - body
	local block, normal = ray(body, way)
	if block and normal and (block - body).Magnitude < way.Magnitude - 1 then
		local before = block + normal * 2
		place = ray(before, -UP * DEEP) or before - UP * Casting.STAND
	end
	return place
end

-- What is thrown ------------------------------------------------------------------------------------------------------

-- One flight, the same for the server that flies it and the client that shows it before it is thrown.
export type Flight = {
	velocity: Vector3, -- at the start
	gravity: number,
	range: number, -- studs of flight at the starting speed; then it ends in the air
	radius: number, -- how near to a body it hits
	burst: number?, -- radius of its blast; nil: it only hits
}

-- By ability: how it flies when thrown or lobbed, from the hand to `aim` (for a lob the ground it lands on), grown to
-- `big` (0 to 1).
Casting.FLIGHTS = {
	["Ember Bolt"] = function(style: Style, lob: boolean, big: number, from: Vector3, aim: Vector3): Flight
		if lob then
			local time = 0.6 + (aim - from).Magnitude / 90
			local velocity = Casting.lobSpeed(from, aim, time, 90)
			return {
				velocity = velocity,
				gravity = 90,
				range = velocity.Magnitude * (time + 0.6),
				radius = 1.4,
				burst = (5 + 6 * big) * style.size,
			}
		end
		local way = aim - from
		return {
			velocity = (if way.Magnitude > 0.1 then way.Unit else Vector3.zAxis) * (135 - 35 * big) * style.speed,
			gravity = 0,
			range = 130 * style.range,
			radius = (1.1 + big) * style.size,
			burst = if big > 0.35 then (4 + 7 * big) * style.size else nil,
		}
	end,
} :: { [string]: (style: Style, lob: boolean, big: number, from: Vector3, aim: Vector3) -> Flight }

-- The throw that lands on `to`: speed at the start, for a lob of `time` seconds under `gravity`.
function Casting.lobSpeed(from: Vector3, to: Vector3, time: number, gravity: number): Vector3
	return (to - from) / time + Vector3.new(0, gravity * time / 2, 0)
end

return Casting
