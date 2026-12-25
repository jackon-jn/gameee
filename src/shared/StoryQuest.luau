--!strict
-- The intro story: data only (docs/spec/SYSTEMS.md "StoryQuest"). The server owns the step; rewards are gold. The first
-- four steps are chapter 1; the last three teach gathering (docs/MVP-SPEC.md "Gathering"). Steps are only ever added at
-- the end: the saved number is the place in this list.
local GatheringConfig = require(script.Parent.GatheringConfig)

export type Step = {
	id: string,
	title: string,
	hint: string,
	gold: number,
	goal: number?, -- how many hits or items finish it; the tracker counts them
	item: string?, -- the item it asks the player to own
}

local IRON = GatheringConfig.TIERS[2] -- what the first tool upgrade costs, so the steps gather exactly that

local StoryQuest = {}

StoryQuest.DONE = 8 -- the saved `step` once every step is finished
StoryQuest.DUMMY_HITS = 3 -- hits on the training dummies that finish step 3
StoryQuest.HIT_GAP = 0.4 -- seconds between two hits that count for one player
StoryQuest.HIT_RANGE = 40 -- studs: the nearest player this close to a hit dummy is the one who hit it
StoryQuest.STABLE_RANGE = 50 -- studs (flat) from HubLayout.STORY[4] the player may be when claiming the stag
StoryQuest.PROMPT_RANGE = 20 -- studs from a shrine or stable part the server accepts a prompt use

StoryQuest.STEPS = {
	{
		id = "Bloodline",
		title = "Awaken your blood",
		hint = "Touch the Bloodline Shrine and learn your line.",
		gold = 25,
	},
	{
		id = "WindSlash",
		title = "Learn Wind Slash",
		hint = "Find the Wind Shrine behind Crystal Falls.",
		gold = 25,
	},
	{
		id = "Dummies",
		title = "Test your edge",
		hint = "Strike the training dummies 3 times.",
		gold = 40,
		goal = StoryQuest.DUMMY_HITS,
	},
	{ id = "Mount", title = "Claim the rune stag", hint = "Walk to the Mount Stable on the west side.", gold = 60 },
	{
		id = "Wood",
		title = "Cut your first timber",
		hint = "Take the Axe to the trees by the light.",
		gold = 75,
		goal = IRON.cost.Timber,
		item = "Timber",
	},
	{
		id = "Ore",
		title = "Mine iron ore",
		hint = "Take the Pickaxe to Whisperdeep Cave. Iron veins stand at its mouth and inside.",
		gold = 75,
		goal = IRON.cost.IronOre,
		item = "IronOre",
	},
	{
		id = "Tool",
		title = "Forge an Iron tool",
		hint = `Hold the Pickaxe or the Axe at the Blacksmith's anvil. It costs {IRON.gold} gold.`,
		gold = 100,
	},
} :: { Step }

-- Player attribute / saved unlock flag names.
StoryQuest.FLAG_WIND = "WindSlash"
StoryQuest.FLAG_MOUNT = "Mount"

-- A saved step clamped to 1..DONE, so a corrupt save cannot index past the data.
function StoryQuest.clamp(step: any): number
	if type(step) ~= "number" or step ~= step then
		return 1
	end
	return math.clamp(math.floor(step), 1, StoryQuest.DONE)
end

return StoryQuest
