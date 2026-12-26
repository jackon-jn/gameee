--!strict
-- Numbers of the shared parry / perfect-dodge picture (client Systems/ImpactFrames); pure data, checked by ImpactConfig.spec.
local ImpactConfig = {}

ImpactConfig.GAP = 0.4 -- seconds before the same character shows another burst
ImpactConfig.ATTACKER_WINDOW = 0.2 -- seconds after a parry in which Combat.Hit names who was parried

ImpactConfig.PARRY_STOP = 0.06 -- seconds of hit-stop
ImpactConfig.DODGE_STOP = 0.04

ImpactConfig.CANVAS = 12 -- studs: the side of the billboard everything is drawn on
ImpactConfig.RING = { from = 2, to = 9, seconds = 0.18, split = 0.15 } -- diameters; split = the cool copy's offset
ImpactConfig.WARM = { 255, 236, 180 }
ImpactConfig.COOL = { 150, 220, 255 } -- the parry's second ring (the colour split)
ImpactConfig.DODGE = { 170, 210, 255 }

ImpactConfig.STREAKS = { full = 10, touch = 6 } -- fewer on phones
ImpactConfig.STREAK = { from = 1.5, to = 4.8, length = 1.4, width = 0.12, life = { 0.15, 0.25 } }

ImpactConfig.AFTERIMAGE = { count = 2, seconds = 0.25, length = 3, width = 0.25 }

return ImpactConfig
