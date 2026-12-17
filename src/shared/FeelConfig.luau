--!strict
-- Game-feel numbers (camera shake, hit-stop tiers, hit radius) used by src/client/Feel.luau; pure data, checked by FeelConfig.spec.
local FeelConfig = {}

FeelConfig.SHAKE = {
	maxOffset = 1.1, -- studs of camera offset at trauma 1
	maxRollDeg = 1.5, -- degrees of camera roll at trauma 1
	decay = 1.2, -- trauma lost per second
	frequency = 30, -- noise speed
}
FeelConfig.SCALE = 1 -- global multiplier on every shake: a future "reduce shake" setting sets it to 0..1

-- Tiers follow .claude/skills/game-feel (trauma 0..1, hit-stop seconds).
FeelConfig.TIERS = {
	small = { trauma = 0.15, hitstop = 0 },
	medium = { trauma = 0.35, hitstop = 0.05 },
	large = { trauma = 0.8, hitstop = 0.12 },
} :: { [string]: { trauma: number, hitstop: number } }

FeelConfig.HIT_RADIUS = 14 -- studs: the local character must be this close to a damaged dummy or boss to get hit feedback
FeelConfig.BOSS_HIT_TIER = "medium"
FeelConfig.BOSS_DEATH_TIER = "large"
FeelConfig.BOSS_DEATH_RADIUS = 60 -- studs within which a boss death is felt

return FeelConfig
