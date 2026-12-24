--!strict
-- What a player can look like: 14 picks from skin to name (docs/MVP-SPEC.md "Tome menu"). Data only; Shared.Dress
-- puts a look on a rig. The server accepts only ids from these lists (`valid`).
export type Look = {
	skin: string,
	eyes: string,
	mouth: string,
	mark: string,
	hair: string,
	hairColor: string,
	shirt: string,
	shirtColor: string,
	trousers: string,
	trousersColor: string,
	accessory: string,
	accent: string,
	first: string,
	last: string,
}
-- One list entry; the fields it has depend on its kind (docs/MVP-SPEC.md "Tome menu"). `asset` of a hair is the
-- catalog item (its thumbnail is the menu's swatch); `at` is the mesh's HairAttachment.
export type Option = {
	id: string,
	name: string,
	color: Color3?,
	image: string?,
	asset: number?,
	mesh: string?,
	texture: string?,
	scale: Vector3?,
	at: Vector3?,
	sleeve: string?,
	collar: boolean?,
	belt: boolean?,
}

local Looks = {}

local rgb = Color3.fromRGB
local v3 = Vector3.new

-- The art of the face, shirt and trousers lists: image ids (`rbxassetid://<id>`).
-- Looks.spec fails while one is empty. Mark None has no image on purpose.
local ART = {
	eyes = {
		Calm = "rbxassetid://129845395418212",
		Bright = "rbxassetid://127819444217841",
		Keen = "rbxassetid://77272646663562",
		Soft = "rbxassetid://93655980991852",
		Sly = "rbxassetid://123581535981040",
		Weary = "rbxassetid://86308892038331",
		Fierce = "rbxassetid://90642086321521",
		Closed = "rbxassetid://76435933972851",
	},
	mouth = {
		Level = "rbxassetid://72846360500809",
		Smile = "rbxassetid://127566930134999",
		Grin = "rbxassetid://120290331739894",
		Smirk = "rbxassetid://123337081511958",
		Frown = "rbxassetid://117805015722817",
		Open = "rbxassetid://76163711286502",
	},
	mark = {
		Freckles = "rbxassetid://72509334933851",
		BrowScar = "rbxassetid://95538862483981",
		CheekScar = "rbxassetid://108394270197980",
		WarPaint = "rbxassetid://73706055409233",
		Stitches = "rbxassetid://108326112146904",
	},
	shirt = {
		Tunic = "rbxassetid://124200578526456",
		Coat = "rbxassetid://119717681702232",
		Vest = "rbxassetid://89025152041338",
		Gambeson = "rbxassetid://131661144815110",
		Tabard = "rbxassetid://87385062626056",
	},
	trousers = {
		Plain = "rbxassetid://86397020078235",
		Booted = "rbxassetid://80784390144157",
		Wrapped = "rbxassetid://116033667812013",
		Patched = "rbxassetid://77890991616253",
	},
}

Looks.KINDS = {
	"skin",
	"eyes",
	"mouth",
	"mark",
	"hair",
	"hairColor",
	"shirt",
	"shirtColor",
	"trousers",
	"trousersColor",
	"accessory",
	"accent",
	"first",
	"last",
}

Looks.DEFAULT = {
	skin = "Sand",
	eyes = "Calm",
	mouth = "Level",
	mark = "None",
	hair = "Messy",
	hairColor = "Natural",
	shirt = "Tunic",
	shirtColor = "Royal",
	trousers = "Plain",
	trousersColor = "Charcoal",
	accessory = "None",
	accent = "Gold",
	first = "",
	last = "",
} :: Look

local function colors(entries: { { any } }): { Option }
	local options = {}
	for _, entry in entries do
		table.insert(options, { id = entry[1], name = entry[1], color = entry[2] })
	end
	return options
end

local function images(kind: string, ids: { string }, labels: { [string]: string }?): { Option }
	local options = {}
	for _, id in ids do
		table.insert(
			options,
			{ id = id, name = if labels and labels[id] then labels[id] else id, image = (ART :: any)[kind][id] }
		)
	end
	return options
end

local function hair(id: string, asset: number, mesh: number, texture: number, scale: Vector3, at: Vector3): Option
	return {
		id = id,
		name = id,
		asset = asset,
		mesh = `rbxassetid://{mesh}`,
		texture = `rbxassetid://{texture}`,
		scale = scale,
		at = at,
	}
end

local function names(ids: string, blank: boolean?): { Option }
	local options: { Option } = if blank then { { id = "", name = "" } } else {}
	for id in string.gmatch(ids, "%a+") do
		table.insert(options, { id = id, name = id })
	end
	return options
end

local PALETTE: { { any } } = {
	{ "Royal", rgb(33, 55, 110) },
	{ "Tan", rgb(142, 104, 66) },
	{ "Forest", rgb(62, 92, 58) },
	{ "Brick", rgb(112, 46, 34) },
	{ "Charcoal", rgb(45, 40, 38) },
	{ "Umber", rgb(74, 56, 42) },
	{ "Cream", rgb(198, 180, 146) },
	{ "Slate", rgb(78, 88, 104) },
	{ "Plum", rgb(84, 46, 84) },
	{ "Teal", rgb(34, 92, 88) },
}

local function shirt(id: string, sleeve: string, collar: boolean, belt: boolean): Option
	return { id = id, name = id, image = (ART :: any).shirt[id], sleeve = sleeve, collar = collar, belt = belt }
end

local EYES = { "Calm", "Bright", "Keen", "Soft", "Sly", "Weary", "Fierce", "Closed" }
local MOUTHS = { "Level", "Smile", "Grin", "Smirk", "Frown", "Open" }
local MARKS = { "Freckles", "BrowScar", "CheekScar", "WarPaint", "Stitches" }
local MARK_NAMES = { BrowScar = "Brow Scar", CheekScar = "Cheek Scar", WarPaint = "War Paint" }
local TROUSERS = { "Plain", "Booted", "Wrapped", "Patched" }

local marks = images("mark", MARKS, MARK_NAMES)
table.insert(marks, 1, { id = "None", name = "None", image = "" })

local hairColors = colors({
	{ "Ink", rgb(32, 30, 36) },
	{ "Chestnut", rgb(92, 56, 34) },
	{ "Copper", rgb(158, 78, 38) },
	{ "Wheat", rgb(206, 170, 106) },
	{ "Ash", rgb(150, 148, 146) },
	{ "Wine", rgb(110, 36, 46) },
	{ "Moss", rgb(74, 92, 58) },
})
table.insert(hairColors, 1, { id = "Natural", name = "Natural" }) -- no colour: keeps the hair's own texture

Looks.LISTS = {
	skin = colors({
		{ "Ivory", rgb(250, 224, 200) },
		{ "Sand", rgb(234, 184, 146) },
		{ "Honey", rgb(214, 160, 112) },
		{ "Amber", rgb(186, 128, 84) },
		{ "Umber", rgb(150, 98, 64) },
		{ "Walnut", rgb(112, 72, 48) },
		{ "Ebony", rgb(74, 48, 36) },
		{ "Ash", rgb(176, 178, 184) },
	}),
	eyes = images("eyes", EYES),
	mouth = images("mouth", MOUTHS),
	mark = marks,
	-- Hair made by Roblox (catalog type Hair Accessory).
	hair = {
		{ id = "None", name = "None", mesh = "", texture = "", scale = Vector3.one, at = Vector3.zero },
		hair("Messy", 26658141, 26400959, 26400954, v3(1, 1, 1.03), v3(0, 0.25, 0)),
		hair("Swept", 62743701, 82348216, 82348279, v3(1.05, 1.1, 1.1), v3(0, 0.22, 0.13)),
		hair("Short", 63690008, 83293901, 6858317867, v3(1, 1.05, 1), v3(0, 0.35, 0.25)),
		hair("Charmer", 376548738, 74878559, 382682502, v3(1.05, 1, 1.05), v3(0, 0.175, 0.05)),
		hair("Bun", 62724852, 81642452, 6858317942, v3(1.15, 1.2, 1.1), v3(0, 0.2, 0)),
		hair("Long", 376526888, 319354652, 376186990, v3(0.5, 0.5, 0.5), v3(0, 0.9, -0.02)),
		hair("Waves", 62234425, 81504052, 81504106, v3(1, 1.1, 1), v3(0, 0.2, 0.2)),
	},
	hairColor = hairColors,
	shirt = {
		shirt("Tunic", "Short", true, true),
		shirt("Coat", "Long", true, true),
		shirt("Vest", "None", false, true),
		shirt("Gambeson", "Long", true, false),
		shirt("Tabard", "Short", false, true),
	},
	shirtColor = colors(PALETTE),
	trousers = images("trousers", TROUSERS),
	trousersColor = colors(PALETTE),
	accessory = names("None Sash Scarf Cape Satchel Circlet"),
	accent = colors({
		{ "Gold", rgb(201, 164, 92) },
		{ "Leather", rgb(64, 42, 26) },
		{ "Bronze", rgb(120, 88, 50) },
		{ "Copper", rgb(96, 58, 36) },
		{ "Iron", rgb(128, 132, 138) },
		{ "Crimson", rgb(140, 36, 40) },
	}),
	-- The first entry of a name list is "no name chosen" (old saves): pickers skip it.
	first = names(
		"Aldric Brannoc Cassia Dorian Elowen Faron Galen Hesper Isolde Joren Kestrel Liora Maren Nerys Orin Perrin Quill Rowan Sable Tamsin Una Veyra Wren Yarrow",
		true
	),
	last = names(
		"Ashgrove Blackmere Coldwell Dawnmere Emberlain Fenwick Greymantle Hollowell Inkwright Kingsmere Larkspur Moorwood Nightvale Oakhart Pagewright Quillon Ravenscar Stillwater Thornbury Umberfield Vellum Winterbourne Yewdale Runewell",
		true
	),
} :: { [string]: { Option } }

function Looks.find(kind: string, id: any): any
	local options = Looks.LISTS[kind]
	if options then
		for _, entry in options do
			if entry.id == id then
				return entry
			end
		end
	end
	return nil
end

-- True when every part of `look` names something in the lists.
function Looks.valid(look: any): boolean
	if type(look) ~= "table" then
		return false
	end
	for _, kind in Looks.KINDS do
		if type(look[kind]) ~= "string" or not Looks.find(kind, look[kind]) then
			return false
		end
	end
	return true
end

-- A look with only known ids: a missing or unknown kind becomes its default, anything else in `raw` is dropped.
function Looks.clean(raw: any): Look
	local look = {} :: any
	for _, kind in Looks.KINDS do
		local id = if type(raw) == "table" then raw[kind] else nil
		look[kind] = if Looks.find(kind, id) then id else (Looks.DEFAULT :: any)[kind]
	end
	return look
end

-- "First Last", or "" until both are chosen.
function Looks.fullName(look: Look): string
	return if look.first ~= "" and look.last ~= "" then `{look.first} {look.last}` else ""
end

return Looks
