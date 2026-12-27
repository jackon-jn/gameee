--!strict
-- The skill tree's data and pure rules (docs/MVP-SPEC.md "Skill tree"): four branches of six rune nodes, at most twelve
-- taken. The server decides with these functions and the screen shows the same answers. A saved id is never renamed.
export type Node = {
	id: string, -- "<branch>_<n>"
	branch: string,
	n: number,
	name: string,
	text: string, -- the one line on the screen
	needs: { string }, -- any one of these opens it; empty = open from the start
	number: boolean, -- only raises a number; at most one in each branch
}
export type Saved = { taken: { string }, freeUsed: boolean }

local SkillTree = {}

SkillTree.MAX_TAKEN = 12
SkillTree.RESET_GOLD = 100 -- each reset after the free one
SkillTree.FIGHT_TIME = 8 -- seconds after the last blow given or taken before the tree can change again

SkillTree.BRANCHES = { "parry", "dodge", "ailment", "mana" }

-- What each node does, as numbers. Combat reads these and the texts below print them, so the two cannot disagree.
-- share = part of 1, heal = share of full health, lasts and every = seconds (every: not again before that).
SkillTree.POWER = {
	parry_1 = { stamina = 25 },
	parry_2 = { share = 0.2, lasts = 3 },
	parry_3 = { window = 0.05 },
	parry_4 = { share = 0.5, lasts = 2, every = 6 }, -- every: for each foe, whoever parries it
	parry_5 = { heal = 0.04, every = 4 },
	parry_6 = { share = 0.4, most = 40 },

	dodge_1 = { share = 0.35, every = 3 },
	dodge_2 = { window = 0.15 },
	dodge_3 = { stamina = 20 },
	dodge_4 = { every = 10 },
	dodge_5 = { share = 0.2, lasts = 3 },
	dodge_6 = { lasts = 1.5, every = 10 },

	ailment_1 = { share = 0.3, lasts = 2 },
	ailment_2 = { layers = 1 },
	ailment_3 = { share = 0.1 },
	ailment_4 = { layers = 1, range = 15 },
	ailment_5 = { heal = 0.04, every = 4 },
	ailment_6 = { share = 0.1, layers = 3 },

	mana_1 = { mana = 3, every = 2 },
	mana_2 = { mana = 5, hits = 3, every = 1.5 },
	mana_3 = { share = 0.05 },
	mana_4 = { times = 2, below = 20 },
	mana_5 = { share = 0.2, cost = 25, over = 0.25 },
	mana_6 = { mana = 15, every = 3 },
} :: { [string]: { [string]: number } }

-- Every branch has the same shape: one root, two arms, one tip that either arm reaches.
local SHAPE = { {}, { 1 }, { 1 }, { 2 }, { 3 }, { 4, 5 } } :: { { number } }

SkillTree.NODES = {} :: { Node } -- branch by branch, a node always after the ones it needs
SkillTree.BY_ID = {} :: { [string]: Node }

local function percent(share: number): string
	return `{math.round(share * 100)}%`
end

local function add(branch: string, n: number, name: string, text: string, number: boolean?)
	local needs = {}
	for _, parent in SHAPE[n] do
		table.insert(needs, `{branch}_{parent}`)
	end
	local id = `{branch}_{n}`
	local node: Node =
		{ id = id, branch = branch, n = n, name = name, text = text, needs = needs, number = number == true }
	table.insert(SkillTree.NODES, node)
	SkillTree.BY_ID[id] = node
end

local P = SkillTree.POWER
add("parry", 1, "Second Wind", `A parry gives back {P.parry_1.stamina} stamina.`)
add(
	"parry",
	2,
	"Opening",
	`Your next weapon hit on a foe you parried within {P.parry_2.lasts} s deals {percent(P.parry_2.share)} more.`
)
add("parry", 3, "Patient Hand", `The parry window is {P.parry_3.window} s longer.`, true)
add(
	"parry",
	4,
	"Stagger",
	`A foe you parry is {percent(P.parry_4.share)} slower for {P.parry_4.lasts} s, once in {P.parry_4.every} s for each foe.`
)
add("parry", 5, "Steady Heart", `A parry heals {percent(P.parry_5.heal)} of your health, once in {P.parry_5.every} s.`)
add("parry", 6, "Mirror", `A parry throws {percent(P.parry_6.share)} of the blow back, up to {P.parry_6.most} damage.`)

add(
	"dodge",
	1,
	"Slipstream",
	`A blow that lands in your dash is dodged: it hurts {percent(P.dodge_1.share)} less, once in {P.dodge_1.every} s.`
)
add("dodge", 2, "Long Step", `A dash counts as a dodge for {P.dodge_2.window} s longer.`, true)
add("dodge", 3, "Light Feet", `A dodged blow gives back {P.dodge_3.stamina} stamina.`)
add("dodge", 4, "Shake Off", `A dodged blow strips your ailments and slows, once in {P.dodge_4.every} s.`)
add("dodge", 5, "Tailwind", `After a dodged blow you run {percent(P.dodge_5.share)} faster for {P.dodge_5.lasts} s.`)
add("dodge", 6, "Unseen", `A dodged blow hides you for {P.dodge_6.lasts} s, once in {P.dodge_6.every} s.`)

add(
	"ailment",
	1,
	"Crosscurrent",
	`When two ailments react, the foe is {percent(P.ailment_1.share)} slower for {P.ailment_1.lasts} s.`
)
add("ailment", 2, "Kindling", `A reaction leaves {P.ailment_2.layers} layer of the older ailment behind.`)
add("ailment", 3, "Slow Poison", `Your lasting harm deals {percent(P.ailment_3.share)} more.`, true)
add(
	"ailment",
	4,
	"Spread",
	`A foe you fell passes {P.ailment_4.layers} layer of its ailment on, to a foe within {P.ailment_4.range} studs.`
)
add(
	"ailment",
	5,
	"Leech",
	`A reaction you cause heals {percent(P.ailment_5.heal)} of your health, once in {P.ailment_5.every} s.`
)
add(
	"ailment",
	6,
	"Weak Point",
	`Your weapon deals {percent(P.ailment_6.share)} more to a foe with {P.ailment_6.layers} layers of an ailment.`
)

add("mana", 1, "Echo", `A skill that hits gives back {P.mana_1.mana} mana, once in {P.mana_1.every} s.`)
add(
	"mana",
	2,
	"Blade and Book",
	`Every {P.mana_2.hits}rd weapon hit gives back {P.mana_2.mana} mana, once in {P.mana_2.every} s.`
)
add("mana", 3, "Bright Ink", `Your skills deal {percent(P.mana_3.share)} more.`, true)
add("mana", 4, "Last Page", `Below {P.mana_4.below} mana, Echo gives {P.mana_4.times} times as much.`)
add(
	"mana",
	5,
	"Ward",
	`A blow over {percent(P.mana_5.over)} of your health costs {P.mana_5.cost} mana and hurts {percent(P.mana_5.share)} less.`
)
add("mana", 6, "Deep Well", `Felling a foe gives back {P.mana_6.mana} mana, once in {P.mana_6.every} s.`)

-- Points: one for each line, counted from the Memory Book entries a save already holds. An entry id is written once in
-- a player's life, so no point can be earned twice, and nothing about points is saved. In the order the screen hints.
SkillTree.MILESTONES = {
	{ text = "Find 3 places", prefix = "zone:", need = 3 },
	{ text = "Finish the first chapter", prefix = "story:", need = 4 },
	{ text = "Find 6 places", prefix = "zone:", need = 6 },
	{ text = "Finish the whole story quest", prefix = "story:", need = 7 },
	{ text = "Find 10 places", prefix = "zone:", need = 10 },
	{ text = "Reach the Sylvana Wildwood", prefix = "zone:RealmSylvana", need = 1 },
	{ text = "Reach the Noctis Reach", prefix = "zone:RealmNoctis", need = 1 },
	{ text = "Fell Thornmaw", prefix = "mini:Thornmaw", need = 1 },
	{ text = "Find 15 places", prefix = "zone:", need = 15 },
	{ text = "Reach the Solarian Dominion", prefix = "zone:RealmSolarian", need = 1 },
	{ text = "Reach the Draconic Ashlands", prefix = "zone:RealmDraconic", need = 1 },
	{ text = "Fell Mirefang", prefix = "mini:Mirefang", need = 1 },
	{ text = "Fell the Ashen Warden", prefix = "mini:Ashen Warden", need = 1 },
	{ text = "Find 20 places", prefix = "zone:", need = 20 },
	{ text = "Fell the Shard of Oryndal", prefix = "boss:StoneGolem", need = 1 },
	{ text = "Fell the Blotwyrm", prefix = "mini:The Blotwyrm", need = 1 },
}

-- The points a Memory Book has earned, and the first milestone still open (nil once every point is earned).
function SkillTree.earned(entries: { { id: string } }): (number, string?)
	local points, hint = 0, nil :: string?
	for _, milestone in SkillTree.MILESTONES do
		local have = 0
		for _, entry in entries do
			if string.sub(entry.id, 1, #milestone.prefix) == milestone.prefix then
				have += 1
			end
		end
		if have >= milestone.need then
			points += 1
		elseif not hint then
			hint = if milestone.need > 1 then `{milestone.text} ({have} so far)` else milestone.text
		end
	end
	if points >= SkillTree.MAX_TAKEN then
		return SkillTree.MAX_TAKEN, nil
	end
	return points, hint
end

-- Whether a line leads to this node: it needs nothing, or one of the nodes it needs is taken.
function SkillTree.reached(taken: { string }, node: Node): boolean
	for _, id in node.needs do
		if table.find(taken, id) then
			return true
		end
	end
	return #node.needs == 0
end

-- Why `id` cannot be taken now, or nil when it can.
function SkillTree.refusal(taken: { string }, earned: number, id: string): string?
	local node = SkillTree.BY_ID[id]
	if not node then
		return "There is no such rune."
	elseif table.find(taken, id) then
		return "Taken."
	elseif #taken >= SkillTree.MAX_TAKEN then
		return `You carry all {SkillTree.MAX_TAKEN} runes.`
	elseif not SkillTree.reached(taken, node) then
		local names = {}
		for _, parent in node.needs do
			table.insert(names, SkillTree.BY_ID[parent].name)
		end
		return `Take {table.concat(names, " or ")} first.`
	elseif #taken >= earned then
		return "No points left."
	end
	return nil
end

function SkillTree.resetPrice(freeUsed: boolean): number
	return if freeUsed then SkillTree.RESET_GOLD else 0
end

-- A saved tree made whole: unknown ids, repeats, nodes no line leads to and everything past the twelfth are dropped,
-- which gives their points back. Points are not checked, so a later change to the milestones never takes a node away.
function SkillTree.clean(saved: any): Saved
	local own = if type(saved) == "table" then saved else {}
	local list = if type(own.taken) == "table" then own.taken else {}
	local taken: { string } = {}
	-- Each round opens the nodes behind the ones the round before kept, so the saved order does not matter.
	local before
	repeat
		before = #taken
		for _, id in list do
			local node = if type(id) == "string" then SkillTree.BY_ID[id] else nil
			if
				node
				and #taken < SkillTree.MAX_TAKEN
				and not table.find(taken, node.id)
				and SkillTree.reached(taken, node)
			then
				table.insert(taken, node.id)
			end
		end
	until #taken == before
	return { taken = taken, freeUsed = own.freeUsed == true }
end

return SkillTree
