--!strict
-- Numbers for how a body feels: falls (tiers, damage, movement hold), death timing, and the camera (bob, tilt, view
-- angle, height). Values come from Arczi's R6 movement pack (docs/CREDITS.md). Contract: docs/MVP-SPEC.md "Body feel".
local BodyConfig = {
	SMALL_DROP = 4, -- studs fallen; more than this shakes the camera and stops the feet for a moment
	LARGE_DROP = 15, -- more than this hurts
	DAMAGE_PER_STUD = 1.5, -- for each stud past SMALL_DROP
	GRAVITY = 196.2,
	FALL_SLACK = 1.15, -- a drop may be this much longer than the landing speed explains
	SMALL_HOLD = 0.5, -- seconds the feet stop after a small landing
	LARGE_HOLD = 0.1, -- the pack's R6 value

	DEATH_SCREEN = 4.5, -- seconds the death screen shows
	DEATH_FADE = 1.1, -- seconds of the white fade that ends in the respawn

	-- Head bob per gait: height and side in studs, frequency in radians per second.
	BOB = {
		walk = { height = 0.009, side = 0.05, frequency = 7 },
		run = { height = 0.009, side = 0.05, frequency = 15 },
		crouch = { height = 0.009, side = 0.05, frequency = 5 },
		idle = { height = 0.012, side = 0.012, frequency = 0.9 },
	},
	BOB_PITCH = 0.6,
	BOB_ROLL = 0.8,
	STRAFE_SWAY = 0.06, -- studs the camera slides while strafing
	MOUSE_TILT = 0.18,
	MOUSE_TILT_MAX = 3.5, -- degrees
	LAND_DIP = 0.18, -- studs at most
	LAND_DIP_TIME = 0.25,

	-- Degrees added to the normal view angle, and how far the camera drops, per stance.
	FOV = { sprint = 20, crouch = -8, crawl = -15 },
	LOWER = { crouch = -1.5, crawl = -2.8 },
	VIGNETTE = { crouch = 0.3, crawl = 0.55 }, -- opacity of the dark edge
	STANCE_TIME = 0.4,
}

-- Studs of a real fall: the height lost, but never more than the landing speed explains, so teleports, lifts and slow
-- glides do not count.
function BodyConfig.fallDrop(height: number, landingSpeed: number): number
	return math.max(0, math.min(height, landingSpeed ^ 2 / (2 * BodyConfig.GRAVITY) * BodyConfig.FALL_SLACK))
end

function BodyConfig.fallTier(drop: number): "none" | "small" | "large"
	return if drop > BodyConfig.LARGE_DROP then "large" elseif drop > BodyConfig.SMALL_DROP then "small" else "none"
end

function BodyConfig.fallDamage(drop: number): number
	if drop <= BodyConfig.LARGE_DROP then
		return 0
	end
	return math.floor((drop - BodyConfig.SMALL_DROP) * BodyConfig.DAMAGE_PER_STUD)
end

-- Camera shake of a landing: size (the pack's magnitude, 0 to 2) and seconds.
function BodyConfig.fallShake(drop: number): (number, number)
	local tier = BodyConfig.fallTier(drop)
	if tier == "none" then
		return 0, 0
	elseif tier == "small" then
		return 0.15, 0.35
	end
	return math.min(0.2 + drop / 10, 2), math.min(0.3 + drop / 50, 0.7)
end

return BodyConfig
