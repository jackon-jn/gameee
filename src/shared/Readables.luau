--!strict
-- Text pages for Readable world props (books, boards, shrine, racks) and the player attributes they may grant.
local Frontier = require(script.Parent.Frontier)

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
	MemoryBook = {
		action = "Read",
		title = "A Newcomer's Memory Book",
		lines = {
			"First, find the Forge on the west side of town and strike the anvil.",
			"Then come back to the gazebo and say good day to the Book.",
			"Next, try your arm in the Training Ground; the Wind Shrine waits beyond it.",
			"When you are ready, take the north-east gate over the river into the Wilds.",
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
			"Its banners will hang from this hall when it opens.",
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

-- The World Map kiosk lists the regions from the Frontier data, so it stays right when a week opens one.
local function worldMapLines(): { string }
	local open, soon, sealed = {}, {}, {}
	for _, region in Frontier.REGIONS do
		if Frontier.isOpen(region, Frontier.CURRENT_WEEK) then
			table.insert(open, region.name)
		elseif region.opensWeek then
			table.insert(soon, `{region.name} (week {region.opensWeek})`)
		else
			table.insert(sealed, region.name)
		end
	end
	local lines = { "The town stands at the heart of the continent." }
	local function add(label: string, names: { string })
		if #names > 0 then
			table.insert(lines, label .. table.concat(names, ", ") .. ".")
		end
	end
	add("Open now: ", open)
	add("Opening soon: ", soon)
	add("Still sealed: ", sealed)
	return lines
end
Readables.PAGES.WorldMap = { action = "View Map", title = "World Map", lines = worldMapLines() }

return Readables
