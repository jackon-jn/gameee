--!strict
-- The Chronicler's lines (docs/MVP-SPEC.md, "Chronicle"): the voice of the origin tome, shown as ink prose or as a
-- Fable banner. The server sends a line id and one argument; the client reads the text here. No book follows the player.
export type Line = { style: "prose" | "fable", text: string }

local Chronicle = {}

Chronicle.ARG_MAX = 40 -- characters of the argument a line may carry

Chronicle.LINES = {
	firstSteps = {
		style = "prose",
		text = "The final page of this world remains blank. Your first step shall be the opening sentence of this era.",
	},
	meadowEdge = {
		style = "prose",
		text = "The terrace ends, and the Meadows lie open below, a page of green waiting for its first line.",
	},
	meadowgate = {
		style = "prose",
		text = "The stone woke, and three roads showed: the cathedral ahead, a walking colossus, a glimmer in the falls.",
	},
	zone = { style = "prose", text = "A new place drew breath on the page: {arg}." },
	way = { style = "prose", text = "The stone woke under your hand, and the road to {arg} was written in." },
	seal = {
		style = "prose",
		text = "Here the ink stops. {arg} is sealed, its pages bound shut until the story is ready.",
	},
	golemSeen = {
		style = "prose",
		text = "The ground spoke first. Then the Shard of Oryndal rose from it, a mountain that had learned to walk.",
	},
	golemFell = { style = "fable", text = "[Fable, 'One Who Surpassed the Dawn Giant,' has begun its first line.]" },
	wardenFell = { style = "fable", text = "[Fable, 'Breaker of {arg},' has begun its first line.]" },
	inkDropped = {
		style = "prose",
		text = "Your ink spilled where you fell. Some of what you remembered stayed there.",
	},
	inkRecovered = {
		style = "prose",
		text = "You gathered the spilled ink, and {arg} lost lines found their way home.",
	},
	inkLost = { style = "prose", text = "The old stain dried before you came back for it. Those lines are gone." },
	chapter = { style = "fable", text = "[Chapter written: {arg}.]" },
	-- open-world pass (2026-12-21): short system notices in the Fable style
	trapFell = {
		style = "fable",
		text = "[Scenario: escape {arg}. The way out glows ahead, or touch Return to go home.]",
	},
	nightFalls = { style = "fable", text = "[Night falls. Something wakes in the southern reeds.]" },
	dawnBreaks = { style = "fable", text = "[Dawn breaks. What hunted in the dark sinks back into the mire.]" },
	bossPhase = { style = "fable", text = "[{arg} turns the page. Its next act begins.]" },
	delve = { style = "fable", text = "[Hidden scenario cleared: {arg}.]" },
} :: { [string]: Line }

-- The text of a line with its argument filled in, or nil for an unknown id.
function Chronicle.text(id: string, arg: string?): (string?, ("prose" | "fable")?)
	local line = Chronicle.LINES[id]
	if not line then
		return nil, nil
	end
	local filled = string.gsub(line.text, "{arg}", function()
		return string.sub(arg or "", 1, Chronicle.ARG_MAX)
	end)
	return filled, line.style
end

return Chronicle
