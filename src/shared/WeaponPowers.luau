--!strict
-- What each recipe-tree weapon does beyond its blows: passives that work on every hit, and one power that goes off by
-- itself every `every` hits. There are no skill buttons. Shared by Server.Systems.Combat.Powers (which runs them) and
-- the client (effects and texts). Shares are parts of the hit's own damage; `power` is in seconds of the weapon's
-- damage a second; times in seconds, distances in studs.
local WeaponStyles = require(script.Parent.WeaponStyles)

local WeaponPowers = {}

export type Passive = {
	kind: string, -- a key of KINDS
	name: string,
	text: string,
	status: string?, -- dot and slow and mark: the name shown on the target
	share: number?,
	time: number?,
	chance: number?,
	below: number?, -- execute: under this share of the target's health
	max: number?, -- mark: most stacks
	count: number?, -- chain: most targets
	radius: number?,
}

export type Burst = {
	-- "ring" | "wave" | "rain" | "chain" | "pull" | "cuts", and for the remade weapons: "line" (all along a line at once),
	-- "hunt" (one strike after another, the same foe again if it is alone), "fall" (on the nearest foe), "back" (out and
	-- back again)
	kind: string,
	name: string,
	text: string,
	every: number,
	power: number, -- for each target struck (rain, chain and hunt: for each strike; back: each way)
	radius: number, -- wave, line and back: length
	width: number?, -- wave, line and back
	count: number?, -- rain, chain and hunt
	heal: number?, -- share of your health given back
	land: number?, -- cuts, line and fall: seconds until the blow comes down
}

export type Powers = { passives: { Passive }, burst: Burst }

WeaponPowers.HUNT_TIME = 0.3 -- seconds the flame of a hunt flies from one foe to the next
WeaponPowers.BACK_TIME = 0.42 -- seconds the pages fly out; the way back takes as long

-- The one idea each remade weapon is built on. No two may share one (spec), so no two feel alike.
WeaponPowers.IDEA = {
	doji = "demon head bites", -- the only one that turns the world dark
	dyrnwyn = "heavy chop",
	yuki = "late line",
	vasilisa = "hunting flame",
	noon = "column of light",
	baize = "returning pages",
} :: { [string]: string }

WeaponPowers.KINDS = {
	dot = true,
	slow = true,
	mark = true,
	chain = true,
	echo = true,
	leech = true,
	ward = true,
	crit = true,
	execute = true,
}

local function percent(share: number): string
	return `{math.round(share * 100)}%`
end

local function dot(name: string, status: string, share: number, time: number): Passive
	return {
		kind = "dot",
		name = name,
		status = status,
		share = share,
		time = time,
		text = `Hits leave {status}: {percent(share)} more damage over {time} s`,
	}
end
local function slow(name: string, share: number, time: number): Passive
	return {
		kind = "slow",
		name = name,
		status = "Slow",
		share = share,
		time = time,
		text = `Hits slow by {percent(share)} for {time} s`,
	}
end
local function mark(name: string, max: number, share: number): Passive
	return {
		kind = "mark",
		name = name,
		status = "Marked",
		max = max,
		share = share,
		time = 6,
		text = `Each hit marks: +{percent(share)} damage a mark, up to {max}`,
	}
end
local function chain(name: string, share: number, count: number): Passive
	return {
		kind = "chain",
		name = name,
		share = share,
		count = count,
		radius = 14,
		text = `Hits jump to {count} more for {percent(share)}`,
	}
end
local function echo(name: string, share: number): Passive
	return {
		kind = "echo",
		name = name,
		share = share,
		time = 0.35,
		text = `Every hit strikes again for {percent(share)}`,
	}
end
local function leech(name: string, share: number): Passive
	return { kind = "leech", name = name, share = share, text = `Heals you for {percent(share)} of the damage` }
end
local function ward(name: string, share: number): Passive
	return { kind = "ward", name = name, share = share, text = `You take {percent(share)} less damage` }
end
local function crit(name: string, chance: number, share: number): Passive
	return {
		kind = "crit",
		name = name,
		chance = chance,
		share = share,
		text = `{percent(chance)} chance of a hit with +{percent(share)}`,
	}
end
local function execute(name: string, below: number, share: number): Passive
	return {
		kind = "execute",
		name = name,
		below = below,
		share = share,
		text = `+{percent(share)} damage to foes under {percent(below)} health`,
	}
end

local function burst(
	every: number,
	kind: string,
	name: string,
	power: number,
	radius: number,
	text: string,
	more: { width: number?, count: number?, heal: number?, land: number? }?
): Burst
	local m: { width: number?, count: number?, heal: number?, land: number? } = more or {}
	return {
		every = every,
		kind = kind,
		name = name,
		power = power,
		radius = radius,
		text = text,
		width = m.width,
		count = m.count,
		heal = m.heal,
		land = m.land,
	}
end

WeaponPowers.DATA = {
	talos = {
		passives = { dot("Molten Ichor", "Burn", 0.2, 3) },
		burst = burst(8, "ring", "Bronze Stomp", 0.8, 7, "The ground rings with a wave of hot bronze"),
	},
	firebird = {
		passives = { crit("Bright Feather", 0.15, 0.5) },
		burst = burst(10, "wave", "Feather Fan", 0.8, 22, "A fan of burning feathers flies forward", { width = 9 }),
	},
	anansi = {
		passives = { slow("Sticky Thread", 0.3, 2) },
		burst = burst(10, "pull", "Web Snare", 0.7, 9, "Threads drag every foe near you together"),
	},
	simurgh = {
		passives = { leech("Healing Feather", 0.06) },
		burst = burst(8, "wave", "Wingbeat", 0.9, 24, "One beat of the great wings rolls forward", { width = 10 }),
	},
	butterfly = {
		passives = { dot("Obsidian Splinters", "Bleed", 0.25, 4) },
		burst = burst(6, "rain", "Night Swarm", 0.3, 16, "Six obsidian moths dive on your foes", { count = 6 }),
	},
	maui = {
		passives = { slow("Snared", 0.35, 2) },
		burst = burst(9, "pull", "Hauled Sun", 1, 12, "The hook hauls every foe near you in"),
	},
	sickle = {
		passives = { mark("Gate Toll", 7, 0.04) },
		burst = burst(7, "ring", "Seventh Gate", 1.1, 10, "The seventh hit opens the gate below"),
	},
	pike = {
		passives = { echo("Second Jaw", 0.35) },
		burst = burst(8, "wave", "River Rush", 1.1, 28, "A river breaks loose ahead of you", { width = 8 }),
	},
	xibalba = {
		passives = { dot("House of Knives", "Bleed", 0.35, 4) },
		burst = burst(8, "rain", "House of Bats", 0.3, 18, "Eight shadow bats fall on your foes", { count = 8 }),
	},
	leigong = {
		passives = { chain("Drum Spark", 0.35, 2) },
		burst = burst(5, "ring", "Duke's Drumbeat", 1, 12, "Every fifth hit beats the thunder drum"),
	},
	barque = {
		passives = { mark("Weighed Heart", 5, 0.06), ward("Night Deck", 0.1) },
		burst = burst(9, "wave", "Night Crossing", 1.3, 32, "The barque of night sails through", { width = 11 }),
	},
	ygg = {
		passives = { ward("Bark Skin", 0.2), leech("Living Sap", 0.05) },
		burst = burst(9, "ring", "World Bloom", 1, 13, "Roots burst up; you heal a tenth", { heal = 0.1 }),
	},
	keris = {
		passives = { dot("Naga Venom", "Venom", 0.4, 4), slow("Cold Coil", 0.25, 2) },
		burst = burst(12, "pull", "Naga Coil", 1.4, 12, "The serpent coils and crushes"),
	},
	impundulu = {
		passives = { chain("Arc Feather", 0.35, 3), leech("Storm Thirst", 0.05) },
		burst = burst(9, "rain", "Storm Nest", 0.45, 20, "Seven bolts fall from the nest", { count = 7 }),
	},
	tengu = {
		passives = { crit("Keen Wind", 0.2, 0.8), echo("After-Cut", 0.25) },
		burst = burst(8, "wave", "Gale Cutter", 1.4, 34, "The gale itself becomes the blade", { width = 12 }),
	},
	houyi = {
		passives = { dot("Sun Fire", "Burn", 0.4, 3), crit("Archer's Eye", 0.2, 0.6) },
		burst = burst(9, "rain", "Nine Suns", 0.4, 24, "Nine arrows of sun fall", { count = 9 }),
	},
	caladbolg = {
		passives = { echo("Hard Light", 0.35), mark("Hilltop", 6, 0.05) },
		burst = burst(10, "wave", "Rainbow Arc", 1.9, 40, "A rainbow that levels hills", { width = 14 }),
	},
	volva = {
		passives = { mark("Foretold", 8, 0.05), execute("Last Page", 0.3, 0.35) },
		burst = burst(8, "chain", "Prophecy Fulfilled", 0.8, 22, "Fate's thread ties six foes", { count = 6 }),
	},
	bakunawa = {
		passives = { slow("Deep Tide", 0.4, 2.5), leech("Moon Hunger", 0.08) },
		burst = burst(6, "pull", "Swallow the Moon", 1.9, 16, "The sea dragon swallows everything near"),
	},
	cave = {
		passives = { ward("Morning Light", 0.2), dot("Mirror Glare", "Burn", 0.45, 3) },
		burst = burst(9, "ring", "The Cave Opens", 1.9, 16, "Daylight breaks out; you heal", { heal = 0.12 }),
	},
	hfist = {
		passives = { ward("Guardian Hide", 0.25), slow("Fire Eater", 0.35, 2) },
		burst = burst(12, "ring", "Twin Guardian Roar", 2.1, 15, "Both guardians roar at once"),
	},
	surtr = {
		passives = {
			dot("Muspel Fire", "Burn", 0.5, 3),
			execute("End of Days", 0.3, 0.4),
			echo("Second Dusk", 0.25),
		},
		burst = burst(8, "wave", "Twilight of Fire", 2.4, 38, "A wall of fire ends the day", { width = 16 }),
	},
	samjogo = {
		passives = {
			dot("Sun Core", "Burn", 0.6, 4),
			crit("Three Talons", 0.25, 1),
			execute("Sunset", 0.35, 0.5),
		},
		burst = burst(10, "cuts", "Dawnbreaker", 3, 20, "Time stops, a web of cuts hangs in the air, then it breaks"),
	},
	labrys = {
		passives = { slow("Wrong Turning", 0.25, 1.5) },
		burst = burst(9, "ring", "Walls of the Maze", 0.9, 8, "The maze closes round your foes"),
	},
	arash = {
		passives = { crit("True Border", 0.12, 0.6) },
		burst = burst(7, "wave", "Dawn to Noon", 0.9, 32, "One arrow draws a border across the land", { width = 7 }),
	},
	kama = {
		passives = { leech("Third Weasel's Salve", 0.05) },
		burst = burst(
			6,
			"chain",
			"Three on One Wind",
			0.6,
			18,
			"Three weasels ride the wind from foe to foe",
			{ count = 3 }
		),
	},
	xingtian = {
		passives = { ward("Headless Stand", 0.18), mark("Old Grudge", 6, 0.05) },
		burst = burst(8, "ring", "War Dance", 1.3, 12, "Shield and axe beat the ground without a head to stop them"),
	},
	baize = {
		passives = { mark("Named Spirit", 7, 0.05), slow("Known Weakness", 0.3, 2) },
		burst = burst(
			8,
			"back",
			"Loose Pages",
			0.85,
			22,
			"The pages fly out as blades, then cut again on the way back",
			{ width = 14 }
		),
	},
	scylla = {
		passives = { dot("Salt Wound", "Venom", 0.4, 3), leech("Sailor's Toll", 0.06) },
		burst = burst(12, "chain", "One for Each Head", 0.75, 20, "Six heads strike, one foe each", { count = 6 }),
	},
	dagda = {
		passives = { crit("Killing End", 0.15, 0.8), leech("Cauldron's Fill", 0.07) },
		burst = burst(
			7,
			"ring",
			"Nine Fall, One Rises",
			1.7,
			15,
			"The dead end strikes them down; the living end heals you",
			{ heal = 0.12 }
		),
	},
	gae = {
		passives = { dot("Barbed Wound", "Venom", 0.5, 3), execute("Last Barb", 0.3, 0.4) },
		burst = burst(9, "pull", "Thirty Barbs", 2, 15, "The barbs open and drag every foe in"),
	},
	gram = {
		passives = { ward("Dragon-Blood Skin", 0.25), crit("Fafnir's Heart", 0.2, 0.9), echo("Twice Forged", 0.25) },
		burst = burst(
			8,
			"wave",
			"Dragon Furrow",
			2.4,
			38,
			"The dragon's own breath ploughs the ground ahead",
			{ width = 15 }
		),
	},
	pangu = {
		passives = { slow("Weight of Earth", 0.4, 2.5), mark("Rising Sky", 10, 0.05), crit("First Light", 0.25, 1) },
		burst = burst(
			10,
			"cuts",
			"Heaven and Earth Part",
			3,
			20,
			"Everything holds still, then the world splits into sky and ground"
		),
	},
	dyrnwyn = {
		passives = { crit("Honest Edge", 0.15, 0.5) },
		burst = burst(8, "wave", "Full Weight", 1.1, 11, "One heavy cut with the whole arm behind it", { width = 8 }),
	},
	stymph = {
		passives = { mark("Bronze Feather", 5, 0.05) },
		burst = burst(
			7,
			"rain",
			"Birds of the Lake",
			0.3,
			20,
			"The bronze birds rise and shoot their feathers",
			{ count = 5 }
		),
	},
	serket = {
		passives = { dot("Tail Sting", "Venom", 0.3, 3) },
		burst = burst(10, "ring", "Breath Withheld", 1, 9, "The scorpion turns once and its tail comes round"),
	},
	yuki = {
		passives = { crit("Still Water", 0.2, 0.6) },
		burst = burst(
			7,
			"line",
			"Single Draw",
			1.2,
			20,
			"The blade is drawn once, and the cut opens a moment later",
			{ width = 6, land = 0.4 }
		),
	},
	vasilisa = {
		passives = { dot("Burning Eyes", "Burn", 0.35, 3) },
		burst = burst(
			8,
			"hunt",
			"The Fire Goes Looking",
			0.4,
			22,
			"The flame leaves the lantern and hunts foes by itself",
			{ count = 5 }
		),
	},
	noon = {
		passives = { crit("Highest Sun", 0.15, 0.7), slow("Heatstroke", 0.3, 2) },
		burst = burst(
			8,
			"fall",
			"Stroke of Noon",
			1.7,
			9,
			"The light of midday falls on a foe in one burning column",
			{ land = 0.55 }
		),
	},
	sedna = {
		passives = { slow("Drowning Cold", 0.35, 2), ward("Seal Skin", 0.15) },
		burst = burst(
			8,
			"pull",
			"Keeper of the Deep",
			1.4,
			14,
			"The sea takes everything back, then the whale strikes"
		),
	},
	destinies = {
		passives = { mark("Written Down", 8, 0.05), execute("Last Line", 0.2, 0.4) },
		burst = burst(
			8,
			"rain",
			"So It Is Written",
			0.45,
			22,
			"The signs leave the clay and fall where they were written",
			{ count = 9 }
		),
	},
	hundred = {
		passives = { echo("Another Hand", 0.25), mark("Three Brothers", 9, 0.05), ward("Fifty Heads", 0.2) },
		burst = burst(12, "ring", "Three Hundred Rocks", 2.1, 16, "All the hands strike the ground at once"),
	},
	doji = {
		passives = { execute("Beheader", 0.3, 0.6), leech("Demon Blood", 0.08), crit("Clean Cut", 0.25, 1) },
		burst = burst(
			5,
			"cuts",
			"The Head Bites Back",
			1.5,
			20,
			"One cut nobody sees, then the demon king's head comes down",
			{ land = 1.4 }
		),
	},
	dokkae = {
		passives = { crit("Goblin Luck", 0.12, 0.5) },
		burst = burst(8, "rain", "Gold, Come Out", 0.3, 16, "Goblin fires drop out of nowhere", { count = 4 }),
	},
	carn = {
		passives = { crit("Out of the Shadow", 0.15, 0.5) },
		burst = burst(
			8,
			"chain",
			"Little White Hilt",
			0.45,
			16,
			"The shadow cloak passes from foe to foe",
			{ count = 3 }
		),
	},
	grendel = {
		passives = { leech("Hall Raider", 0.05) },
		burst = burst(9, "pull", "The Torn Door", 0.9, 11, "A great claw drags everyone out of the hall"),
	},
	stag = {
		passives = { mark("The Long Chase", 6, 0.05) },
		burst = burst(
			7,
			"wave",
			"To the New Land",
			0.8,
			26,
			"The stag runs ahead, stars on its antlers",
			{ width = 6 }
		),
	},
	oakfell = {
		passives = { mark("Deeper Notch", 6, 0.06) },
		burst = burst(8, "ring", "The Great Oak Falls", 1.1, 12, "The tree that hid the sun comes down"),
	},
	ankou = {
		passives = { slow("Creaking Axle", 0.3, 2), execute("Last of the Year", 0.2, 0.3) },
		burst = burst(8, "wave", "The Cart Comes By", 1.2, 26, "The cart of the dead rolls through", { width = 8 }),
	},
	naga = {
		passives = { dot("River Fire", "Burn", 0.4, 3), leech("Pearl of the Naga", 0.05) },
		burst = burst(
			8,
			"rain",
			"Lights on the Mekong",
			0.45,
			20,
			"Red fireballs rise from the river and come down",
			{ count = 7 }
		),
	},
	calibur = {
		passives = { ward("The Scabbard", 0.2), crit("Thirty Torches", 0.2, 0.8) },
		burst = burst(
			9,
			"pull",
			"Two Golden Serpents",
			2,
			15,
			"The serpents of the hilt wind round the foe and strike"
		),
	},
	gungnir = {
		passives = {
			mark("Never Misses", 9, 0.05),
			crit("Runes on the Point", 0.2, 0.8),
			execute("Odin Owns You All", 0.2, 0.4),
		},
		burst = burst(
			12,
			"wave",
			"The Wild Hunt",
			2.2,
			34,
			"Eight hooves and a pack of wolves ride over the field",
			{ width = 10 }
		),
	},
	quetz = {
		passives = { echo("Ninth Wind", 0.25), leech("Breath of Life", 0.08), slow("Rain Before Him", 0.35, 2) },
		burst = burst(
			10,
			"cuts",
			"Down the Temple Steps",
			3,
			20,
			"The feathered serpent winds down out of the sky and closes its jaws"
		),
	},
	kalevi = {
		passives = { ward("The Hedgehog's Advice", 0.08) },
		burst = burst(8, "ring", "Edge On", 0.5, 9, "The boards are swung edgewise and split the ground"),
	},
	kappa = {
		passives = { slow("Pulled Under", 0.2, 1.5) },
		burst = burst(8, "pull", "The Spilled Bowl", 0.6, 9, "The river turns and drags everyone in"),
	},
	catsith = {
		passives = { execute("Ninth Life", 0.2, 0.25) },
		burst = burst(8, "chain", "King of the Cats", 0.5, 16, "A black cat leaps from foe to foe", { count = 4 }),
	},
	nemea = {
		passives = { ward("No Blade Bites", 0.15) },
		burst = burst(9, "ring", "The Lion's Roar", 1, 12, "The mane opens and the roar throws everyone back"),
	},
	thoth = {
		passives = { mark("The First Page", 6, 0.05), echo("The Second Page", 0.12) },
		burst = burst(
			8,
			"chain",
			"Speech of the Birds",
			0.6,
			22,
			"The ibis reads the foes one after another",
			{ count = 5 }
		),
	},
	rabbit = {
		passives = { crit("Full Moon", 0.15, 0.6), leech("Elixir", 0.05) },
		burst = burst(9, "ring", "Pounding the Mochi", 1.3, 13, "The mallet comes down on the moon, and it rings"),
	},
	kronos = {
		passives = { slow("The Hours Stop", 0.3, 2), mark("Every Second Counts", 7, 0.05) },
		burst = burst(9, "pull", "The Clock Runs Back", 1.5, 14, "Time turns backwards and carries everyone with it"),
	},
	durandal = {
		passives = { ward("Relics in the Hilt", 0.15), crit("The Unbroken Edge", 0.18, 0.8) },
		burst = burst(10, "wave", "Oliphant", 1.8, 30, "The horn sounds, and the whole valley hears it", { width = 9 }),
	},
	omukade = {
		passives = {
			crit("The Third Arrow", 0.2, 0.9),
			dot("Centipede Venom", "Burn", 0.5, 3),
			execute("Between the Eyes", 0.2, 0.4),
		},
		burst = burst(
			10,
			"wave",
			"Seven Times Round the Mountain",
			2.2,
			34,
			"The great centipede runs over the field",
			{ width = 9 }
		),
	},
	wukong = {
		passives = {
			mark("Longer, Longer", 9, 0.05),
			echo("Hairs of the Monkey King", 0.25),
			ward("Gold-Banded Body", 0.2),
		},
		burst = burst(
			12,
			"cuts",
			"The Pillar That Holds the Sea",
			3,
			20,
			"Pillars come down all round, and then the great one"
		),
	},
	circe = {
		passives = { slow("The Drugged Cup", 0.2, 1.5) },
		burst = burst(8, "chain", "Swine, All of You", 0.5, 14, "The herd runs from foe to foe", { count = 3 }),
	},
	skofnung = {
		passives = { crit("The Bear Fights Beside Him", 0.12, 0.5) },
		burst = burst(8, "ring", "The Bear of Hrolf's Hall", 0.6, 10, "A great paw comes down with the blade"),
	},
	sibyl = {
		passives = { dot("Burned Unread", "Burn", 0.3, 3) },
		burst = burst(8, "ring", "The Price Stays the Same", 0.8, 11, "Another book burns, and the fire goes round"),
	},
	nue = {
		passives = { crit("Arrow in the Black Cloud", 0.15, 0.6) },
		burst = burst(
			8,
			"rain",
			"The Cloud Over the Palace",
			1,
			13,
			"The black cloud breaks open and lightning falls out of it",
			{ count = 5 }
		),
	},
	sampo = {
		passives = { leech("Flour, Salt and Gold", 0.04), mark("The Mill Turns", 6, 0.05) },
		burst = burst(9, "pull", "The Many-Coloured Lid", 0.9, 12, "The mill of stars turns and draws everyone in"),
	},
	nuada = {
		passives = { ward("Every Joint Restored", 0.12), echo("The Hand Moves Alone", 0.15) },
		burst = burst(
			9,
			"chain",
			"Knot Without End",
			1.2,
			20,
			"The silver line ties one foe to the next",
			{ count = 5 }
		),
	},
	nuhoko = {
		passives = { slow("Brine", 0.25, 2), mark("The Stirring", 7, 0.05) },
		burst = burst(9, "pull", "The First Island", 1.5, 14, "The sea is stirred, and everyone in it goes round"),
	},
	ammit = {
		passives = { execute("Heavier Than the Feather", 0.25, 0.35), leech("Eater of Hearts", 0.06) },
		burst = burst(10, "ring", "The Scales Tip", 1.9, 15, "The Devourer turns once round and closes her jaws"),
	},
	kunpeng = {
		passives = {
			ward("A Back Like a Mountain", 0.15),
			slow("Three Thousand Miles of Spray", 0.25, 2),
			crit("Ninety Thousand Up", 0.2, 0.8),
		},
		burst = burst(
			10,
			"wave",
			"The Fish Becomes a Bird",
			2.2,
			34,
			"The great fish leaves the sea with wings open",
			{ width = 10 }
		),
	},
	moye = {
		passives = {
			echo("Never One Without the Other", 0.25),
			mark("Yin and Yang", 9, 0.05),
			leech("What Went Into the Furnace", 0.05),
		},
		burst = burst(
			12,
			"cuts",
			"Two Dragons in the River",
			3,
			20,
			"Both swords let go of the hand and circle the field as dragons, then meet"
		),
	},
} :: { [string]: Powers }

function WeaponPowers.passive(id: string, kind: string): Passive?
	local powers = WeaponPowers.DATA[id]
	if powers then
		for _, passive in powers.passives do
			if passive.kind == kind then
				return passive
			end
		end
	end
	return nil
end

-- What one hit's damage is multiplied by, and whether it was a critical one. `roll` is 0..1, `marks` the marks already
-- on the target, `health` the share of health it has left.
function WeaponPowers.scale(id: string, roll: number, marks: number, health: number): (number, boolean)
	local factor, critical = 1, false
	local marked = WeaponPowers.passive(id, "mark")
	if marked then
		factor += math.min(marks, marked.max :: number) * (marked.share :: number)
	end
	local ending = WeaponPowers.passive(id, "execute")
	if ending and health < (ending.below :: number) then
		factor += ending.share :: number
	end
	local lucky = WeaponPowers.passive(id, "crit")
	if lucky and roll < (lucky.chance :: number) then
		factor *= 1 + (lucky.share :: number)
		critical = true
	end
	return factor, critical
end

-- The hit count after one more hit, and whether the power goes off (the count then starts again).
function WeaponPowers.charge(id: string, count: number): (number, boolean)
	local every = WeaponPowers.DATA[id].burst.every
	if count + 1 >= every then
		return 0, true
	end
	return count + 1, false
end

-- Damage of one strike of the weapon's power.
function WeaponPowers.burstDamage(id: string): number
	return math.round(WeaponPowers.DATA[id].burst.power * WeaponStyles.dps(WeaponStyles.DATA[id].tier))
end

return WeaponPowers
