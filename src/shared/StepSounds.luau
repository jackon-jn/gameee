--!strict
-- Footstep, landing and jump sounds per floor material, used by the CharacterAnims effects (MoveFx). Every id is from a
-- licensed library (docs/CREDITS.md). Volumes started in Arczi's R6 movement pack. `Bass` is the deep layer under your
-- own steps on soft ground (THUD).
local StepSounds = {}

export type Kind = { volume: number, bass: number, pitch: number, sounds: { [string]: { number } } }

-- Stand-ins where the libraries have no real footstep (soft impacts on that material); the owner's ear decides.
local GRASS = { 9120062862, 9120062559, 9120063929 } -- Pro Sound Effects "Tip Toe Of Object Onto Grass"
local DIRT = { 9118686853, 9118686201, 9118687051 } -- Pro Sound Effects "Rocks Dirt Impacts In Ground"
local STONE = { 9114523161, 9114523351, 9114523345 } -- Pro Sound Effects "Foot Stomp"
local WOOD = { 9120879234, 9120880067, 9120880314 } -- Pro Sound Effects "Wood Grab Muted Thuds"
local SAND = { 9118768193 } -- Pro Sound Effects "Sand Impacts 5", the one clip of the set whose level is known (CLIPS)
local SNOW = { 9125965076, 9125965499, 9125965296 } -- Pro Sound Effects "Snow Impact"
local PUDDLE = { 9117942768, 9117943083, 9117943121 } -- Pro Sound Effects "Puddle Impact Small Footsteps"

-- One set of floors for steps, landings and jumps; the kinds differ in loudness and pitch.
local FLOORS: { [string]: { number } } = {
	Bass = DIRT, -- a soft ground thud
	Carpet = GRASS,
	Concrete = STONE,
	Dirt = DIRT,
	Glass = STONE,
	Grass = GRASS,
	Gravel = DIRT,
	Ladder = WOOD,
	Metal_Chainlink = STONE,
	Metal_Grate = STONE,
	Metal_Solid = STONE,
	Mud = PUDDLE,
	Sand = SAND,
	Snow = SNOW,
	Tile = STONE,
	Wood = WOOD,
}

StepSounds.step = {
	volume = 0.5,
	bass = 0.5,
	pitch = 0.9,
	sounds = FLOORS,
} :: Kind

StepSounds.land = {
	volume = 0.7,
	bass = 0.7,
	pitch = 0.85,
	sounds = FLOORS,
} :: Kind

StepSounds.jump = {
	volume = 0.55,
	bass = 0.5,
	pitch = 1,
	sounds = FLOORS,
} :: Kind

-- Floor sets soft enough for the dirt thud under your own steps; hard floors have none.
StepSounds.THUD = { Dirt = true, Grass = true, Gravel = true, Mud = true } :: { [string]: boolean }

-- Quiet clips: loudness times `gain`, starting `skip` seconds in (past the silent lead-in).
StepSounds.CLIPS = { [9118768193] = { gain = 3, skip = 0.12 } } :: { [number]: { gain: number, skip: number } }

-- Floor material name to sound set; anything not listed sounds like Concrete.
local SET: { [string]: string } = {
	Slate = "Concrete",
	Concrete = "Concrete",
	Brick = "Concrete",
	Cobblestone = "Concrete",
	Sandstone = "Concrete",
	Rock = "Concrete",
	Basalt = "Concrete",
	CrackedLava = "Concrete",
	Asphalt = "Concrete",
	Limestone = "Concrete",
	Pavement = "Concrete",
	Plastic = "Tile",
	SmoothPlastic = "Tile",
	Marble = "Tile",
	Neon = "Tile",
	Granite = "Tile",
	Wood = "Wood",
	WoodPlanks = "Wood",
	CorrodedMetal = "Metal_Solid",
	DiamondPlate = "Metal_Solid",
	Metal = "Metal_Solid",
	Foil = "Metal_Grate",
	Ground = "Dirt",
	Mud = "Mud",
	Grass = "Grass",
	LeafyGrass = "Grass",
	Fabric = "Carpet",
	Pebble = "Gravel",
	Snow = "Snow",
	Sand = "Sand",
	Salt = "Sand",
	Glass = "Glass",
	Ice = "Glass",
	Glacier = "Glass",
	ForceField = "Glass",
}

-- The set name for a floor material.
function StepSounds.set(material: string): string
	return SET[material] or "Concrete"
end

-- The pack's loudness and pitch scale: 0 standing, 1 at 16 studs/s, about 2 at 32 and above.
function StepSounds.pace(speed: number): number
	return (math.min(math.max(speed, 0), 32) / 16) ^ 1.01
end

-- The ids of one kind for a floor, or the Concrete ones when that kind has none.
function StepSounds.ids(kind: Kind, material: string): { number }
	return kind.sounds[StepSounds.set(material)] or kind.sounds.Concrete
end

return StepSounds
