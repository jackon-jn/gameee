--!strict
-- Text pages for Readable world props (books, boards, shrine, racks) and the player attributes they may grant.
local Readables = {}

export type Page = { action: string, title: string, lines: { string }, grant: string? }

Readables.GRANTS = { ShrineWindSlash = true } :: { [string]: boolean }

Readables.PAGES = {
	NarratorBook = {
		action = "Read",
		title = "The Narrator's Book",
		lines = {
			"Welcome, dear reader, to a town that is written as it is lived.",
			"Your own story is still unwritten, a blank page waiting for a hand.",
			"Wander the streets, and see what the ink decides to say.",
		},
	},
	TownMap = {
		action = "View Map",
		title = "Map of the Town",
		lines = {
			"The altar stands at the very heart of the town.",
			"West: the Forge and the market. South-east: the Training Ground and Wind Shrine.",
			"East: the Guild Hall, the library and the Club Court. North-west, inside the gate: the inn and the café.",
			"Past the gate, a bridge leads on to the Wilds.",
			"In the south, the falls come down from the overlook; a winding path climbs to it.",
		},
	},
	MemoryBook = {
		action = "Read",
		title = "A Newcomer's Memory Book",
		lines = {
			"First, take the north stairs down from the terrace and strike the anvil at the Forge.",
			"Then visit the altar and say good day to the Book.",
			"Next, try your arm in the Training Ground; the Wind Shrine waits beyond it.",
			"When you are ready, walk out through the north gate.",
		},
	},
	QuestBoard = {
		action = "View Quests",
		title = "Notices and Rumours",
		lines = {
			"Wanted: sharp eyes. Old runes are said to hide in plain sight.",
			"A bridge of ghosts is seen in the fog, but only when the fog is thick.",
			"On certain nights the stars fall. Bring a keen eye and a steady hand.",
		},
	},
	Bulletin = {
		action = "Read",
		title = "Town Bulletin",
		lines = {
			"The weather turns without warning. Mind the rain and the fog.",
			"Falling stars are rare, so make a wish if you see one.",
			"The bell tolls when night comes. More events are coming soon.",
		},
	},
	BookClub = {
		action = "Read",
		title = "The Book Club",
		lines = {
			"The guild we call the Book Club will open its doors soon.",
			"Until then, keep your quill sharp and your friends close.",
			"Its banners will hang in the Club Court, east of this hall.",
		},
	},
	WindShrine = {
		action = "Learn Wind Slash",
		title = "The Wind Shrine",
		lines = {
			"A breeze circles you and leaves a faint mark upon your hand.",
			"The wind has noticed you. The technique will awaken soon.",
		},
		grant = "ShrineWindSlash",
	},
	YardRack = {
		action = "Inspect",
		title = "Practice Weapons",
		lines = {
			"Wooden swords and worn spears rest here, scuffed by many students.",
			"Better blades await their maker. Forge your own at the anvil.",
		},
	},
	ForgeRack = {
		action = "Inspect",
		title = "Blades Awaiting a Maker",
		lines = {
			"These blades have no owner yet, only a place on the rack.",
			"Forge your own at the anvil, and it may be you who completes them.",
		},
	},
	Storage = {
		action = "Open",
		title = "Post and Vault",
		lines = {
			"The post and the vault will keep your things safe.",
			"They open once the town's ledgers are ready.",
		},
	},
} :: { [string]: Page }

return Readables
