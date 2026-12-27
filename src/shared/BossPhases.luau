--!strict
-- Boss presentation data (docs/MVP-SPEC.md, "Open-world pass"): each boss's phase thresholds and the cue a phase
-- change plays (camera framing, lighting tint, stinger, VFX hook), and the limits of a telegraphed delayed attack.
-- Pure data. The server BossPhases system sets the model attribute BossPhase; the client BossPresentation plays the
-- cue and calls the VFX hooks registered with BossPresentation.onPhase (omivie's combat plugs in there).
local BossPhases = {}

export type Cue = {
	at: number, -- health fraction (0..1) at or below which this phase starts
	frame: number, -- seconds the camera pushes in on the boss (0 = no framing)
	tint: Color3, -- colour the screen leans toward while this phase lasts
	tintStrength: number, -- 0..1
	stinger: string, -- Sounds.IDS name played once
	vfx: string, -- id passed to the onPhase hooks; omivie's effects pick by it
}

local EMBER = Color3.fromRGB(255, 150, 90)
local MOSS = Color3.fromRGB(150, 220, 120)
local BLOOD = Color3.fromRGB(220, 80, 90)

-- Phases after the first, in order of `at` (highest first). Keys are the models' BossId attributes. In the last phase of
-- a fight that the whole server knows of, the sky goes dark too (server WorldEvent/Eclipse).
BossPhases.LIST = {
	StoneGolem = {
		{ at = 0.5, frame = 1.4, tint = EMBER, tintStrength = 0.35, stinger = "Rumble", vfx = "GolemAwaken" },
		{ at = 0.2, frame = 1.4, tint = BLOOD, tintStrength = 0.45, stinger = "Rumble", vfx = "GolemLast" },
	},
	Thornmaw = {
		{ at = 0.5, frame = 1, tint = MOSS, tintStrength = 0.25, stinger = "Rumble", vfx = "ThornmawRage" },
		{ at = 0.2, frame = 1, tint = BLOOD, tintStrength = 0.35, stinger = "Rumble", vfx = "ThornmawLast" },
	},
	["Ashen Warden"] = {
		{ at = 0.5, frame = 1, tint = EMBER, tintStrength = 0.3, stinger = "Rumble", vfx = "WardenIgnite" },
		{ at = 0.2, frame = 1, tint = BLOOD, tintStrength = 0.4, stinger = "Rumble", vfx = "WardenLast" },
	},
	Mirefang = {
		{ at = 0.5, frame = 1, tint = BLOOD, tintStrength = 0.3, stinger = "DistantHowl", vfx = "MirefangFrenzy" },
		{ at = 0.2, frame = 1, tint = BLOOD, tintStrength = 0.4, stinger = "DistantHowl", vfx = "MirefangLast" },
	},
} :: { [string]: { Cue } }

BossPhases.PRESENT_RANGE = 250 -- studs: clients this close to the boss play the cue
BossPhases.FRAME_PUSH = 4 -- studs the camera pushes toward its focus during the framing

-- Telegraphed delayed attacks (BossPhases.telegraph on the server, the ground ring on clients).
BossPhases.TELEGRAPH = {
	minDelay = 0.5, -- seconds between the warning and the hit
	maxDelay = 4,
	minRadius = 4,
	maxRadius = 80,
}

-- The phase (1 = none passed yet) a boss with `fraction` of its health is in.
function BossPhases.phaseAt(bossId: string, fraction: number): number
	local phase = 1
	local list: { Cue } = BossPhases.LIST[bossId] or {}
	for _, cue in list do
		if fraction <= cue.at then
			phase += 1
		end
	end
	return phase
end

-- The cue that starts `phase`, or nil for phase 1 and for a phase the boss does not have.
function BossPhases.cue(bossId: string, phase: number): Cue?
	local list = BossPhases.LIST[bossId]
	return if list then list[phase - 1] else nil
end

-- Clamps a telegraph request to the limits; nil when it is not a finite number pair.
function BossPhases.clampTelegraph(radius: number, delay: number): (number?, number?)
	if radius ~= radius or delay ~= delay or math.abs(radius) == math.huge or math.abs(delay) == math.huge then
		return nil, nil
	end
	local t = BossPhases.TELEGRAPH
	return math.clamp(radius, t.minRadius, t.maxRadius), math.clamp(delay, t.minDelay, t.maxDelay)
end

return BossPhases
