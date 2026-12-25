--!strict
-- The four villages (pure data): who lives there, how the place looks, how its people talk, when they are about and how
-- they answer a player who keeps order or sows chaos. Keys are WorldLayout.POI names (docs/spec/PHASE1.md).

export type Village = {
	race: string,
	accent: Color3, -- banners, doors, lantern glass
	roof: string,
	wall: string,
	materials: { string },
	speech: { style: string, greeting: string },
	hours: { wake: number, work: number, sleep: number }, -- WorldClock hours, 0 to 24
	toOrder: string,
	toChaos: string,
}

local Villages: { [string]: Village } = {
	villageMillbrook = {
		race = "humans",
		accent = Color3.fromRGB(70, 110, 170),
		roof = "steep thatch over timber gables",
		wall = "limewashed plaster in a dark timber frame",
		materials = { "thatch", "timber", "plaster", "fieldstone" },
		speech = {
			style = "plain and hearty, talks about weather and bread",
			greeting = "Morning. Mill's turning, so all's well.",
		},
		hours = { wake = 5, work = 7, sleep = 21 },
		toOrder = "Waves you over and offers a meal at the table.",
		toChaos = "Shutters close; the miller calls for the guard.",
	},
	villagePinehollow = {
		race = "elves and fairies",
		accent = Color3.fromRGB(226, 160, 60),
		roof = "tall curved moss roofs with pointed tips",
		wall = "woven living wood round the trunk",
		materials = { "bark", "moss", "woven wood", "amber glass" },
		speech = {
			style = "slow and formal, names the trees and seasons",
			greeting = "The pines saw you coming, traveller.",
		},
		hours = { wake = 8, work = 10, sleep = 2 },
		toOrder = "Lights a second lantern and shares a path through the boughs.",
		toChaos = "Voices stop; rope bridges are drawn up until you leave.",
	},
	villageRiverbend = {
		race = "river folk",
		accent = Color3.fromRGB(52, 140, 132),
		roof = "low overturned-boat roofs of tarred plank",
		wall = "weathered boards on stilts",
		materials = { "driftwood", "tarred plank", "rope", "river stone" },
		speech = {
			style = "quick and joking, everything is a bargain",
			greeting = "Ho there! Buying, selling or just dripping?",
		},
		hours = { wake = 4, work = 5, sleep = 20 },
		toOrder = "Cuts the price and saves you the good catch.",
		toChaos = "Doubles the price and pushes the boats off the bank.",
	},
	villageAshford = {
		race = "dwarves",
		accent = Color3.fromRGB(168, 62, 40),
		roof = "flat slate slabs weighted with stone",
		wall = "thick cut stone set half into the ground",
		materials = { "cut stone", "slate", "iron", "black oak" },
		speech = { style = "blunt and short, counts and measures", greeting = "State your business. Quickly." },
		hours = { wake = 6, work = 6, sleep = 23 },
		toOrder = "Nods, opens the forge and calls you by name.",
		toChaos = "Bars the doors and stands shoulder to shoulder.",
	},
}

return Villages
