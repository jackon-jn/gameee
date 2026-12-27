--!strict
-- The townsfolk who give the side requests (docs/MVP-SPEC.md "Townsfolk"): where each one stands, how they look and
-- what they say at each step of their request. Pure data: the server Townsfolk system spawns them, the client
-- Dialogue box speaks for them. In a line, {n}, {goal} and {gold} become the request's progress, goal and reward.
local Townsfolk = {}

Townsfolk.TALK_RANGE = 12 -- studs: the Talk prompt's reach
Townsfolk.SERVER_RANGE = 18 -- studs from the NPC that the server accepts for Take and Hand in (prompt reach + slack)

export type Lines = {
	offer: string, -- before the request is taken (the request's own text follows it)
	waiting: string, -- taken, not done
	ready: string, -- done, not handed in (the Hand in choice names the gold)
	thanks: string, -- handed in
}
export type Person = {
	id: string, -- the Journal.SIDE request id, and the `Giver` attribute of the NPC_Anchor they stand on
	name: string,
	title: string,
	skin: Color3,
	shirt: Color3,
	trousers: Color3,
	lines: Lines,
}

-- Said by anyone when the player already carries Journal.MAX_ACTIVE_SIDE requests.
Townsfolk.FULL = "You look busy enough already. Finish one of your other errands, then come and see me."

Townsfolk.PEOPLE = {
	{
		id = "smith",
		name = "Brenna",
		title = "the Smith",
		skin = Color3.fromRGB(214, 170, 132),
		shirt = Color3.fromRGB(122, 58, 40),
		trousers = Color3.fromRGB(64, 48, 38),
		lines = {
			offer = "Mind the sparks, traveller.",
			waiting = "Still cold over there? {goal} blades is all I ask. You have struck {n} of {goal}.",
			ready = "Hear that ring? That is my anvil singing again. You have earned your pay.",
			thanks = "Come by whenever you like. The fire is always lit.",
		},
	},
	{
		id = "courier",
		name = "Tobin",
		title = "the Courier",
		skin = Color3.fromRGB(236, 196, 160),
		shirt = Color3.fromRGB(70, 104, 140),
		trousers = Color3.fromRGB(92, 76, 58),
		lines = {
			offer = "Oh! Sorry, I am all parcels today.",
			waiting = "Any good stones yet? {n} of {goal} so far. My feet are counting on you.",
			ready = "Every trip and not a scratch? You must tell me your secret.",
			thanks = "I will take the kind stones first, thanks to you.",
		},
	},
	{
		id = "pilgrim",
		name = "Sister Olwen",
		title = "the Pilgrim",
		skin = Color3.fromRGB(196, 150, 112),
		shirt = Color3.fromRGB(226, 218, 196),
		trousers = Color3.fromRGB(150, 134, 108),
		lines = {
			offer = "Peace on your road, child.",
			waiting = "Keep walking. The road remembers every step: {n} of {goal} metres.",
			ready = "There is the dust on your boots. You have walked well, child.",
			thanks = "May the long way always find you.",
		},
	},
	{
		id = "shepherd",
		name = "Marrow",
		title = "the Shepherd",
		skin = Color3.fromRGB(160, 112, 78),
		shirt = Color3.fromRGB(110, 132, 74),
		trousers = Color3.fromRGB(104, 84, 60),
		lines = {
			offer = "Ho there. Mind you don't step on anyone.",
			waiting = "Said hello to {n} of {goal} so far? They are shy, but they mean well.",
			ready = "They told me you were kind. The flock sends its thanks.",
			thanks = "Wave to the woolly ones for me if you pass them.",
		},
	},
	{
		id = "golem",
		name = "Captain Ressa",
		title = "of the Watch",
		skin = Color3.fromRGB(226, 186, 150),
		shirt = Color3.fromRGB(46, 62, 92),
		trousers = Color3.fromRGB(52, 46, 44),
		lines = {
			offer = "Stand easy. You look like you can swing a blade.",
			waiting = "The giant still walks the road. Bring it down and the town will owe you.",
			ready = "The road is quiet for the first time in weeks. The town owes you.",
			thanks = "If anything else that size shows up, you are my first call.",
		},
	},
} :: { Person }

Townsfolk.BY_ID = {} :: { [string]: Person }
for _, person in Townsfolk.PEOPLE do
	Townsfolk.BY_ID[person.id] = person
end

export type Passerby = {
	id: string, -- the `Giver` attribute of the NPC_Anchor they stand on
	name: string,
	title: string,
	skin: Color3,
	shirt: Color3,
	trousers: Color3,
	chat: { string }, -- one is said at each talk, in turn
}

-- People who only talk: no request, no choices.
Townsfolk.PASSERSBY = {
	foreman = {
		id = "foreman",
		name = "Hesk",
		title = "the Foreman",
		skin = Color3.fromRGB(176, 128, 96),
		shirt = Color3.fromRGB(96, 84, 70),
		trousers = Color3.fromRGB(50, 46, 42),
		chat = {
			"Shift's over. It has been over for a good while.",
			"Take what's lying in the yard. Leave the door be.",
			"If you hear tapping, that isn't one of mine.",
		},
	},
	ferryman = {
		id = "ferryman",
		name = "Oda",
		title = "the Ferryman",
		skin = Color3.fromRGB(214, 172, 138),
		shirt = Color3.fromRGB(62, 84, 98),
		trousers = Color3.fromRGB(54, 50, 46),
		chat = {
			"Tide's fine. It's the walk from here I wouldn't fancy.",
			"Mind the planks. The third one has opinions.",
			"I count them out and I count them back. Mostly.",
		},
	},
	hilltraveller = {
		id = "hilltraveller",
		name = "Wim",
		title = "the Traveller",
		skin = Color3.fromRGB(198, 150, 116),
		shirt = Color3.fromRGB(122, 98, 66),
		trousers = Color3.fromRGB(66, 62, 54),
		chat = {
			"Blisters on both feet. The view had better be worth it.",
			"I left before the bread was out. Don't tell my sister.",
			"Wind picks up past the bend. Hold on to your hat.",
		},
	},
	stallkeeper = {
		id = "stallkeeper",
		name = "Odile",
		title = "the Stallkeeper",
		skin = Color3.fromRGB(232, 194, 160),
		shirt = Color3.fromRGB(120, 58, 52),
		trousers = Color3.fromRGB(58, 48, 44),
		chat = {
			"Pears went first today. They always do.",
			"Mind the crate, it's only got three good corners.",
			"If the rain holds off I might break even.",
		},
	},
} :: { [string]: Passerby }

-- A line with its {n}, {goal} and {gold} filled in.
function Townsfolk.fill(line: string, n: number, goal: number, gold: number): string
	return (line:gsub("{n}", tostring(math.floor(n))):gsub("{goal}", tostring(goal)):gsub("{gold}", tostring(gold)))
end

return Townsfolk
