--!strict
-- Text pages for Readable world props (books, boards, shrine, racks) and the player attributes they may grant.
local Frontier = require(script.Parent.Frontier)
local WorldLayout = require(script.Parent.WorldLayout)

local Readables = {}

export type Page = { action: string, title: string, lines: { string }, grant: string?, lore: boolean? }

Readables.GRANTS = { ShrineWindSlash = true } :: { [string]: boolean }

Readables.PAGES = {
	PlateauGate = {
		action = "Read",
		title = "Cut into the Leaning Stone",
		lines = {
			"Water east: follow the pale sand and keep it under your feet.",
			"Where it forks under the arch, the chest side gets the morning shade.",
		},
		lore = true,
	},
	PlateauCistern = {
		action = "Read",
		title = "Scratched on the Cistern Rim",
		lines = {
			"Five rope marks on the north side, each worn two fingers deep.",
			"Under them a count in short strokes: forty-one days below the third course.",
			"And smaller: the pool up the river bed never once went dry.",
		},
		lore = true,
	},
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
			"A pillar of light stands north-east of town. Those who step in come home talking of islands.",
			"A gate is burning in the mountain north of Cinderhold. Follow the braziers, if you must.",
		},
	},
	Bulletin = {
		action = "Read",
		title = "Town Bulletin",
		lines = {
			"The weather turns without warning. Mind the rain and the fog.",
			"Falling stars are rare, so make a wish if you see one.",
			"The bell tolls at nightfall. The reed-cutters say something hunts the southern marsh only after dark.",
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
	-- Landmark lore (tools/world/MapBuilder/WorldPortals): reading one records it in the Memory Book.
	LoreRootHollow = {
		action = "Read",
		title = "The Root Hollow",
		lore = true,
		lines = {
			"Before the kingdoms, the World Tree drank from the first river.",
			"Its roots keep a hollow where the Sylvan wardens slept through the long winter.",
			"Lay a hand on the bark and the way below opens.",
		},
	},
	LoreRootHollowInner = {
		action = "Read",
		title = "The Wardens' Rest",
		lore = true,
		lines = {
			"Here the wardens laid down their bows and asked the Tree to remember them.",
			"Every ring of the trunk is one of their names.",
		},
	},
	LoreNoctisCrypt = {
		action = "Read",
		title = "The Crypt of Vigils",
		lore = true,
		lines = {
			"Noctis keeps its dead beneath the cathedral, and keeps watch over them.",
			"When the Blood Moon rises, the vigil candles light themselves.",
		},
	},
	LoreNoctisCryptInner = {
		action = "Read",
		title = "The Last Vigil",
		lore = true,
		lines = {
			"The night-priests swore to stand guard until the moon forgot its colour.",
			"None of them has left their post.",
		},
	},
	LoreSunVault = {
		action = "Read",
		title = "The Sun Vault",
		lore = true,
		lines = {
			"The Solarian kings sealed their first sunrise in gold and stone.",
			"Only those who walk the long road from the gate may stand in its light.",
		},
	},
	LoreSunVaultInner = {
		action = "Read",
		title = "The First Sunrise",
		lore = true,
		lines = {
			"The vault holds the morning the kingdom was crowned.",
			"Its light never sets; it only waits.",
		},
	},
	LoreDragonForge = {
		action = "Read",
		title = "The Dragon Forge",
		lore = true,
		lines = {
			"Cinderhold was built around a dragon's breath that never cooled.",
			"Its smiths still feed the fire below the walls.",
		},
	},
	LoreDragonForgeInner = {
		action = "Read",
		title = "The Banked Fire",
		lore = true,
		lines = {
			"The dragon gave its last flame so the forge would never go dark.",
			"Strike well here, and the anvil remembers.",
		},
	},
	LoreAbyssalDeep = {
		action = "Read",
		title = "The Abyssal Deep",
		lore = true,
		lines = {
			"Below the Starlight Abyss lies a deeper dark the stars never reached.",
			"The gate is sealed with a sigil no living hand has drawn.",
		},
	},
} :: { [string]: Page }

-- The World Map kiosk lists the regions from the Frontier data, so it stays right when a week opens one. A region keeps
-- its name to itself until the reader has a zone of it in `found` (ZonesDiscovered), as on the map.
function Readables.worldMapLines(found: { [string]: boolean }): { string }
	local seen = { cyber = true } -- the plateau has no zone to find, so nothing could ever reveal its name
	for _, zone in WorldLayout.ZONES do
		if found[zone.id] then
			seen[Frontier.regionAt((zone.min.X + zone.max.X) / 2, (zone.min.Z + zone.max.Z) / 2).id] = true
		end
	end
	local open, soon, sealed = {}, {}, {}
	local blank = false
	for _, region in Frontier.REGIONS do
		if not seen[region.id] then
			blank = true
		elseif Frontier.isOpen(region, Frontier.CURRENT_WEEK) then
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
	if blank then
		table.insert(lines, "The rest of the paper is blank until you have walked there.")
	end
	return lines
end
Readables.PAGES.LoreHalcyon = {
	action = "Read",
	title = "The Halcyon Isles",
	lore = true,
	lines = {
		"Before the first page was written, the makers of the world kept their drafts up here, out of the rain.",
		"The wind that carried you is the breath they held while they worked.",
		"Step off the edge when you are ready. It has never let anyone fall.",
	},
}
Readables.PAGES.LoreEmbermaw = {
	action = "Read",
	title = "The Embermaw",
	lore = true,
	lines = {
		"What the makers struck out had to go somewhere.",
		"It sank, line by line, until it found the fire under the mountains, and there it learned to burn without ending.",
		"Keep to the causeway. The ink down here is still wet.",
	},
}
Readables.PAGES.LoreTemple = {
	action = "Read",
	title = "The Temple of Light",
	lore = true,
	lines = {
		"Here the makers read each page aloud before they let it fall to the world.",
		"One draft was never read. It is said to sleep under the gold tree, where the small wind goes.",
	},
}
Readables.PAGES.LoreThrone = {
	action = "Read",
	title = "The Empty Throne",
	lore = true,
	lines = {
		"A king was written for this chair, and struck out before he could sit in it.",
		"The fire still keeps his place. What was his is yours, if your hand is steady.",
	},
}
Readables.PAGES.HillSignpost = {
	action = "Read",
	title = "Signpost",
	lines = {
		"Town is behind you. The hill road goes on up.",
		"Someone has scratched underneath: it is farther than it looks.",
	},
}
Readables.PAGES.RuneTable = {
	action = "Read",
	title = "Cut into the Pale Stone",
	lines = {
		"Three lines, each cut by a different hand.",
		"The first is worn almost smooth. The second has been gone over twice.",
		"The third is sharp, and there is still dust in the grooves.",
	},
}
Readables.PAGES.TempleTablet = {
	action = "Read",
	title = "Rules of the House",
	lines = {
		"Shoes off at the inner step.",
		"Speak beside the stone, not across it.",
		"Whoever trims the tree leaves the highest branch.",
		"Nobody has trimmed it for a long while.",
	},
}
Readables.PAGES.DoorSeal = {
	action = "Read",
	title = "The Crimson Seal",
	lines = {
		"Pressed once, while the wax was still soft.",
		"Three thin cuts cross it, all made from this side.",
		"Whoever made them stopped at three.",
	},
}
Readables.PAGES.LockStone = {
	action = "Read",
	title = "Notice beside the Lock",
	lines = {
		"The side tomb holds three names. One is missing.",
		"Do not ask the door which. It has been asked.",
	},
}
Readables.PAGES.MissingName = {
	action = "Read",
	title = "Tomb Wall",
	lines = {
		"HALDE, who kept the key.",
		"ORREN, who lent it.",
		"Under them the stone is scraped flat, and a sooty thumbprint shows that somebody still checks.",
	},
}
Readables.PAGES.SmallGrave = {
	action = "Read",
	title = "Small Marker",
	lines = {
		"No name. One line: liked the shade of the tall one.",
		"The two flowers were not picked in the same week.",
	},
}
Readables.PAGES.LockPlate = {
	action = "Read",
	title = "Iron Plate",
	lines = {
		"SHUT BY ORDER OF THE SHIFT.",
		"The lower gallery began to answer the picks.",
		"Nobody goes down until it stops.",
		"Scratched under it: it has not stopped. It has got more polite.",
	},
}
Readables.PAGES.AditTablet = {
	action = "Read",
	title = "Adit Notice",
	lines = {
		"Props are checked on the first day of each week.",
		"Violet stone is weighed before anyone eats.",
		"A chalk tally runs below. It ends in the middle of a week, with a full basket ticked.",
	},
}
Readables.PAGES.CalderaTablet = {
	action = "Read",
	title = "Cut on Both Faces",
	lines = {
		"This face: the fire under the keep is fed.",
		"The other face: the fire under the keep feeds.",
		"The same hand cut both.",
	},
}
Readables.PAGES.OutpostLog = {
	action = "Read",
	title = "Watch Log",
	lines = {
		"Day 12. Glow as usual. Stew thin.",
		"Day 30. Glow higher on the east lip.",
		"Day 31. East lip.",
		"Day 32. Moving our beds to the west side of the tower.",
	},
}
Readables.PAGES.HarbourLog = {
	action = "Read",
	title = "Harbour Log",
	lines = {
		"Skiffs out: two. Skiffs back: two.",
		"Passengers out: five. Passengers back: three.",
		"The ferryman has initialled it without comment.",
	},
}
Readables.PAGES.LandingSign = {
	action = "Read",
	title = "Signpost",
	lines = {
		"Cinderhold: east and uphill. Bring water.",
		"Home: the skiff south, then a long walk.",
		"Under both, in red paint: the last skiff does not wait.",
	},
}
Readables.PAGES.CartNote = {
	action = "Read",
	title = "Note on the Cart",
	lines = {
		"Axle broke here. Gone to the landing for another.",
		"Leave the slag.",
		"And on the back: who would take slag?",
	},
}
-- The pages of the special places. tools/world/MapBuilder/SpecialSites.luau gives each the part of the same name.
Readables.SITE_PAGES = {
	"RuneTable",
	"TempleTablet",
	"DoorSeal",
	"LockStone",
	"MissingName",
	"SmallGrave",
	"LockPlate",
	"AditTablet",
	"CalderaTablet",
	"OutpostLog",
	"HarbourLog",
	"LandingSign",
	"CartNote",
}
Readables.PAGES.WorldMap = { action = "View Map", title = "World Map", lines = Readables.worldMapLines({}) }

return Readables
