--!strict
-- The four-step intro story: data only (docs/spec/SYSTEMS.md "StoryQuest"). The server owns the step; rewards are gold.
export type Step = { id: string, title: string, hint: string, gold: number }

local StoryQuest = {}

StoryQuest.DONE = 5 -- the saved `step` once every step is finished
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
		hint = "Speak to the Wind Shrine in the training yard.",
		gold = 25,
	},
	{ id = "Dummies", title = "Test your edge", hint = "Strike the training dummies 3 times.", gold = 40 },
	{ id = "Mount", title = "Claim the rune stag", hint = "Walk to the Mount Stable on the west side.", gold = 60 },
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
