--!strict
-- Headless spec for the Chronicler's lines and the rules of the server's book (`lune run test`).
local Chronicle = require(script.Parent.Chronicle)
local WorldLayout = require(script.Parent.WorldLayout)

return function()
	local text, style = Chronicle.text("zone", "Millbrook")
	assert(text == "A new place drew breath on the page: Millbrook." and style == "prose", "zone line fills its arg")
	assert(Chronicle.text("nope") == nil, "unknown id gives nil")
	local long = Chronicle.text("zone", string.rep("x", 100)) :: string
	assert(#long < 100, "the argument is cut to ARG_MAX")
	assert(select(2, Chronicle.text("golemFell")) == "fable", "a boss defeat is a Fable banner")
	assert(select(2, Chronicle.text("nightFalls")) == "fable", "a night notice is a Fable banner")
	assert(Chronicle.text("trapFell", "the Hollow") ~= nil, "the trap notice names where you fell")
	for id, line in Chronicle.LINES do
		assert(#line.text > 0 and (line.style == "prose" or line.style == "fable"), id .. " has text and a style")
	end

	-- One book per server. The told line carries a whole sentence, so it is cut far later than an argument.
	assert(#(Chronicle.text("told", string.rep("x", 140)) :: string) == 140, "a told line is not cut to ARG_MAX")

	-- A bad note is named, never an error.
	local at: Chronicle.Data = { boss = "Thornmaw", place = "Hub", x = 0, z = 0 }
	local function with(key: string, value: any): any
		local copy: any = table.clone(at)
		copy[key] = value
		return copy
	end
	assert(Chronicle.problem("rally", at) == nil and Chronicle.problem("quiet", {}) == nil, "good notes pass")
	for what, case in
		{
			["unknown kind"] = { "party", at },
			["no kind"] = { nil, at },
			["no data"] = { "rally", nil },
			["data is text"] = { "rally", "Hub" },
			["missing boss"] = { "rally", { place = "Hub", x = 0, z = 0 } },
			["number for a boss"] = { "rally", with("boss", 7) },
			["unknown place"] = { "rally", with("place", "Atlantis") },
			["nan"] = { "rally", with("x", 0 / 0) },
			["endless"] = { "rally", with("z", math.huge) },
			["share above one"] = {
				"bossFell",
				{ boss = "a", place = "Hub", x = 0, z = 0, seconds = 1, ["credit:5"] = 40 },
			},
		} :: { [string]: { any } }
	do
		assert(Chronicle.problem(case[1], case[2]) ~= nil, `{what} is a problem`)
	end

	-- The same event has one key; another boss or another place is another event.
	assert(Chronicle.key("rally", at) == Chronicle.key("rally", with("x", 50)), "the same rally")
	assert(Chronicle.key("rally", at) ~= Chronicle.key("rally", with("boss", "Mirefang")), "another boss")
	assert(Chronicle.key("rally", at) ~= Chronicle.key("rallyFailed", at), "another kind")

	-- About: the doer, whoever struck last or most, and everybody with a share; nobody else.
	local fight: Chronicle.Data = {
		boss = "Thornmaw",
		place = "Hub",
		x = 0,
		z = 0,
		seconds = 9,
		last = 1,
		most = 2,
		["credit:3"] = 0.1,
		["credit:4"] = 0,
	}
	for userId, about in { true, true, true, false, false } do
		assert(Chronicle.isAbout(fight, userId) == about, `player {userId}`)
	end

	-- Who hears: loud lines at once, soft ones after a silence, and distance only counts for those it is not about.
	local kinds, gap = Chronicle.KINDS, Chronicle.SOFT_GAP
	assert(Chronicle.hears(kinds.bossFell, false, nil, 0), "a fallen boss is heard everywhere")
	assert(Chronicle.hears(kinds.bossSighted, true, nil, 0), "your own sighting comes at once")
	assert(not Chronicle.hears(kinds.bossSighted, false, 10, gap - 1), "a sighting by others waits for a silence")
	assert(Chronicle.hears(kinds.bossSighted, false, 1200, gap), "within range after a silence")
	assert(not Chronicle.hears(kinds.bossSighted, false, 1201, gap), "out of range")
	assert(not Chronicle.hears(kinds.bossSighted, false, nil, gap), "no character, no distance")
	assert(not Chronicle.hears(kinds.debtPaid, false, 1, math.huge), "a debt is private")
	assert(not Chronicle.hears(kinds.quiet, false, nil, gap - 1), "the quiet remark waits too")

	assert(Chronicle.tone(200, 0) == "order" and Chronicle.tone(0, 0) == "neutral", "heroes and strangers")
	assert(Chronicle.tone(-50, 0) == "chaos" and Chronicle.tone(200, 80) == "chaos", "a bounty beats a good name")
	assert(Chronicle.tone(nil, nil) == "neutral", "no standing yet")

	-- Places: any case, village ids, and the nearest landmark in open country, which is never a secret spot.
	assert(
		(Chronicle.place("hub") :: any).id == "Hub" and Chronicle.place("villageMillbrook"),
		"the ids the callers use"
	)
	assert(Chronicle.place("Atlantis") == nil, "an unknown place")
	local place, near = Chronicle.where(at)
	assert(place and place.id == "Hub" and not near, "a named place is itself")
	place, near = Chronicle.where({ place = "Wilds", x = -1400, z = -1300 })
	assert(place and place.id == "AshenOssuary" and near, "open country is near a landmark")
	place, near = Chronicle.where({ place = "Wilds" })
	assert(place and place.id == "Wilds" and not near, "no spot, no landmark")
	for _, zone in WorldLayout.ZONES do
		local middle = (zone.min + zone.max) / 2
		local found = Chronicle.where({ place = "Wilds", x = middle.X, z = middle.Z }) :: Chronicle.Place
		assert(not string.find(found.id, "Mistfall") and not string.find(found.id, "Seedkeeper"), "secrets stay secret")
	end

	-- Omens: half as strong after OMEN_HALF; a fallen boss takes its place and its own earlier pages with it.
	local function page(kind: string, boss: string, where: string, when: number): Chronicle.Page
		return { kind = kind, data = { boss = boss, place = where, x = 0, z = 0 }, at = when }
	end
	local half = Chronicle.OMEN_HALF
	local failed = page("rallyFailed", "Thornmaw", "Hub", 0)
	assert(Chronicle.omens({ failed }, 0).Hub == 3 and Chronicle.omens({ failed }, half).Hub == 1.5, "a page fades")
	local both = Chronicle.omens({ failed, page("bossSighted", "Thornmaw", "hub", half) }, half)
	assert(both.Hub == 3.5 and both.hub == nil, "one place, however the callers spell it")
	local pages = {
		failed,
		page("bossSighted", "Thornmaw", "SunkenNave", 0),
		page("bossSighted", "Mirefang", "BarrowCamp", 0),
		page("bossFell", "Thornmaw", "Hub", 0),
		page("rally", "Mirefang", "Hub", 0),
	}
	local left = Chronicle.omens(pages, 0)
	assert(left.SunkenNave == nil and left.BarrowCamp == 2 and left.Hub == 1, "only what came after the fall counts")
	assert(next(Chronicle.omens({}, 0)) == nil, "a new server points nowhere")
end
