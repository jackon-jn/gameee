--!strict
-- Numbers of the shared picture of a parry and of a dodge at the last moment (client Systems/ImpactFrames), and the rule
-- of when it shows. Checked by ImpactConfig.spec.
local ImpactConfig = {}

export type Look = {
	size: number, -- share of the full picture
	freeze: number, -- seconds the pose of who did it stands still (client Combat.freeze)
	ring: { number },
	second: { number }?, -- a second ring in this colour, a little beside the first
	sparks: { full: number, touch: number }, -- fewer on phones
	afterimages: number, -- streaks left behind the body
}

local PARRY: Look = {
	size = 1,
	freeze = 0.06,
	ring = { 255, 236, 180 },
	second = { 150, 220, 255 },
	sparks = { full = 10, touch = 6 },
	afterimages = 0,
}
local DODGE: Look = {
	size = 0.7,
	freeze = 0.04,
	ring = { 170, 210, 255 },
	sparks = { full = 6, touch = 4 },
	afterimages = 2,
}
ImpactConfig.LOOKS = { Parry = PARRY, Dodge = DODGE }

ImpactConfig.GAP = 0.4 -- seconds before the same character shows another picture or stands still again
ImpactConfig.ATTACKER_WINDOW = 0.2 -- seconds after a parry in which Combat.Hit names who was parried
ImpactConfig.CANVAS = 12 -- studs: the side of the billboard everything is drawn on
ImpactConfig.STREAKS = 10 -- in the pool of one picture: sparks and afterimages together
ImpactConfig.RING = { from = 2, to = 9, seconds = 0.18, split = 0.15 } -- diameters; split = the second ring's offset
-- The colour split: a red and a cyan copy of the ring, this many pixels to its left and right.
ImpactConfig.FRINGE = { red = { 255, 60, 60 }, cyan = { 60, 255, 255 }, pixels = 2.5, seconds = 0.05 }
ImpactConfig.SPARK = { from = 1.5, to = 4.8, length = 1.4, width = 0.35, life = { 0.15, 0.25 } }
ImpactConfig.AFTERIMAGE = { seconds = 0.25, length = 3, width = 0.6 }
-- For one's own body in first person: the picture is smaller and this many studs in front of the eyes.
ImpactConfig.FIRST = { size = 0.25, ahead = 4 }

export type Answer = { look: Look, rings: boolean, flash: boolean }

-- What to draw when a character's `Guard` ("kind|seq") or `Dodge` (a number) becomes `value`, `since` seconds after its
-- last picture; nil for nothing. Reduced Motion keeps the streaks only. The flash is on the whole screen, so only for
-- one's `own` character.
function ImpactConfig.answer(value: any, since: number, reduced: boolean, own: boolean): Answer?
	local look: Look? = if type(value) == "number"
		then DODGE
		elseif type(value) == "string" and string.match(value, "^parry|") then PARRY
		else nil
	if not look or since < ImpactConfig.GAP then
		return nil
	end
	return { look = look, rings = not reduced, flash = own and not reduced }
end

return ImpactConfig
