--!strict
-- Spawn hub anchors (docs/design/GRAND_HUB_PLAN.md). North = world -Z, east = +X, Y = 0 is the grass and the plaza
-- floor. Builders (tools/world/gh_*.luau) and systems read every hub position from here, never from a part's path.
-- Angles are degrees clockwise from north: H.polar(r, deg) = Vector2(r sin, -r cos) in (x, z).
local V2 = Vector2.new

local H = {}

function H.polar(r: number, deg: number): Vector2
	local a = math.rad(deg)
	return V2(r * math.sin(a), -r * math.cos(a))
end

H.HALF = 550 -- the safe zone is the 1,100 x 1,100 square centred on the origin
H.GROUND_Y = 0
H.PAVE_Y = 0.5 -- top of plaza and avenue paving
H.PLAZA_R = 140

-- Paved avenues: centreline from -> to, full width.
H.AVENUES = {
	north = { from = V2(0, -120), to = V2(0, -140), width = 48 }, -- plaza to the Book Tower stairs (stairs run -138 to -172)
	west = { from = V2(-130, 0), to = V2(-550, 0), width = 44 },
	east = { from = V2(130, 0), to = V2(550, 0), width = 44 },
	south = { from = V2(0, 130), to = V2(0, 550), width = 44 },
	northEast = { from = V2(96, -96), to = V2(389, -389), width = 24 }, -- road on to the hilltop shrine
}
-- Paved forecourt in front of the Book Tower (x0, z0, x1, z1).
H.FORECOURT = { x0 = -120, z0 = -176, x1 = 120, z1 = -118 }

H.GAZEBO = {
	stepRadii = { 48, 44, 40, 36, 32 }, -- outer radius of each of the 5 steps; the top platform is r = 32
	stepRise = 2.4, -- 5 x 2.4 = 12
	columnRadius = 28,
	columnAngles = { 30, 90, 150, 210, 270, 330 }, -- none on the north-south line, so the tower shows through
	columnHeight = 54, -- standing on the top step: Y 12 to 66
	archPeakY = 78, -- twin crossing gold arches, 30-210 and 150-330, spring from the capitals at Y 66
	pedestalWidth = 20, -- octagonal Waystone pedestal at the centre, top at Y 18
	pedestalTopY = 18,
	grimoireY = 24, -- the hovering 10-stud grimoire (sun and compass emblem); it is the hub Waystone
	grimoireSize = 10,
	bookY = 105, -- the Narrator's Book, open, 42 wide, rune rings and drifting pages around it
	bookWidth = 42,
	brazierAngles = { 45, 135, 225, 315 },
	brazierRadius = 46, -- on the bottom step's tread
}

-- Flush gold rune spawn pads around the foot of the steps; each faces away from the gazebo.
H.SPAWN_PADS = { radius = 60, angles = { 30, 90, 150, 210, 270, 330 }, size = 16 }
-- Tilted world-map kiosk outside the front-right (south-east) edge of the steps; front faces `facing`.
H.KIOSK = { at = V2(54, 31), facing = 120 }

H.BOOK_TOWER = {
	c = V2(0, -260),
	baseR = 90,
	topY = 1240,
	cloudY = { 420, 560 }, -- CloudBank layers hide everything above 420
	cloudR = { 140, 320 },
	stairs = { x0 = -24, x1 = 24, z0 = -138, z1 = -172, topY = 16 }, -- 48 wide, Y 0 at z0 up to 16 at z1
	portal = { at = V2(0, -173), w = 32, h = 45, sillY = 16 }, -- gold arch portal into the lobby
	lobby = { floorY = 16, r = 78, height = 60 },
	guardians = { V2(-40, -156), V2(40, -156) }, -- 40-stud statues on 6-stud plinths
	queueCircles = { V2(-70, -140), V2(70, -140) }, -- 1 to 4 players, r = 10
	queueR = 10,
	leaderboards = { V2(-104, -148), V2(104, -148) }, -- face south
}

-- Enterable buildings: centre, footprint (x, z), height, door side ("S" = faces +Z, "N" = faces -Z), door size.
H.BUILDINGS = {
	Blacksmith = { c = V2(-250, -92), size = V2(80, 65), height = 46, door = "S", doorSize = V2(22, 24) },
	PotionShop = { c = V2(-240, 82), size = V2(60, 52), height = 38, door = "N", doorSize = V2(20, 22) },
	MountStable = { c = V2(-372, 80), size = V2(56, 40), height = 30, door = "N", doorSize = V2(24, 22) },
	Tavern = { c = V2(242, -80), size = V2(64, 56), height = 40, door = "S", doorSize = V2(20, 22) },
	GuildHall = { c = V2(390, -92), size = V2(92, 72), height = 56, door = "S", doorSize = V2(22, 26) },
}

-- West wing.
H.FORGE_YARD = { x0 = -290, z0 = -59, x1 = -210, z1 = -23 } -- forge stage, enchanting pedestal, Finest plinths
H.HALL_OF_FAME = { V2(-166, -34), V2(-166, 34) } -- the two "Impossible Ledger" pedestals at the west avenue mouth
H.BULLETIN = { at = V2(-332, -34), facing = 180 }
H.HITCHING_POST = V2(-340, 32)
H.LAWN = { x0 = -450, z0 = 130, x1 = -150, z1 = 340 } -- kept completely clear: no props, trees or stalls

-- East wing.
H.BLOODLINE_SHRINE = { c = V2(170, -54), r = 14 } -- 5 elemental crystal pillars, 22 tall
H.ISLAND_PORTAL = { c = V2(306, -38), w = 24, h = 32, facing = 180 }
H.TRAINING_YARD = {
	c = V2(256, 96),
	size = V2(105, 85),
	opening = { x = 256, width = 24 }, -- in the north fence, facing the avenue
	dummies = { V2(236, 92), V2(256, 92), V2(276, 92) },
	archery = { V2(222, 126), V2(242, 126) },
	loadoutStand = V2(220, 66),
	windShrine = V2(290, 120),
}

-- South: playground, pond and the secrets.
H.PLAYGROUND = { x0 = 100, z0 = 200, x1 = 500, z1 = 530 }
H.BELL_TOWER = V2(150, 300)
H.POND = { c = V2(330, 400), r = 56, waterY = -3, bedY = -12 } -- terrain carves it; the ghost bridge crosses to the islet
H.POND_ISLET = { c = V2(352, 420), r = 9, topY = 2 }
H.SOUTH_GATE = V2(0, 520)

-- Story path (StoryQuest, GuidingLight): bloodline shrine -> wind shrine -> dummies -> west mount stable.
H.STORY = {
	H.BLOODLINE_SHRINE.c,
	H.TRAINING_YARD.windShrine,
	H.TRAINING_YARD.dummies[2],
	V2(-372, 54), -- in front of the stable door
}

return H
