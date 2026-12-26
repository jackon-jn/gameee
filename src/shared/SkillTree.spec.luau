--!strict
local Bosses = require(script.Parent.Bosses)
local Mana = require(script.Parent.Mana)
local SeaMonsterData = require(script.Parent.SeaMonsterData)
local SkillTree = require(script.Parent.SkillTree)
local StoryQuest = require(script.Parent.StoryQuest)
local WorldLayout = require(script.Parent.WorldLayout)

local P = SkillTree.POWER

local function entries(...: string): { { id: string } }
	local list = {}
	for _, id in { ... } do
		table.insert(list, { id = id })
	end
	return list
end

local function same(a: { string }, b: { string }): boolean
	return table.concat(a, ",") == table.concat(b, ",")
end

local function shape()
	assert(#SkillTree.NODES == 24 and #SkillTree.BRANCHES == 4, "24 nodes in 4 branches")
	local seen: { [string]: boolean } = {}
	for _, branch in SkillTree.BRANCHES do
		local nodes, numbers, roots = 0, 0, 0
		for _, node in SkillTree.NODES do
			if node.branch == branch then
				nodes += 1
				numbers += if node.number then 1 else 0
				roots += if #node.needs == 0 then 1 else 0
			end
		end
		assert(nodes == 6 and numbers <= 1 and roots == 1, `{branch}: 6 nodes, one root, at most one number node`)
	end
	for _, node in SkillTree.NODES do
		assert(not seen[node.id] and SkillTree.BY_ID[node.id] == node, `{node.id} is there once`)
		assert(P[node.id], `{node.id} has its numbers`)
		assert(#node.text <= 90 and #node.name <= 14, `{node.id}: one short line`)
		-- Every node comes after the ones it needs, so the lines cannot form a circle and every node can be reached.
		for _, id in node.needs do
			assert(
				seen[id] and SkillTree.BY_ID[id].branch == node.branch,
				`{node.id} needs an earlier node of its branch`
			)
		end
		seen[node.id] = true
	end
	for id in P do
		assert(SkillTree.BY_ID[id], `{id} is a node`)
	end
end

-- The whole tree at once is more than anybody can carry, and even that stays under three times as strong: the most
-- damage one kind of attack gains, times how much longer the health lasts when every blow is dodged and warded.
-- Four things are not in that product, because what they give hangs on the foe and the fight. Each has its bound below:
-- Mirror gives back under half of a blow and at most 40; the two heals give at most 1% of full health a second each;
-- Stagger slows one foe for at most a third of the time; one mana rune gives less a second than resting does.
local function strength()
	local weapon = (1 + P.parry_2.share) * (1 + P.ailment_6.share)
	local skill = 1 + P.mana_3.share
	local lasting = 1 + P.ailment_3.share
	local tough = 1 / ((1 - P.dodge_1.share) * (1 - P.mana_5.share))
	local most = math.max(weapon, skill, lasting) * tough
	assert(most > 1.5 and most <= 3, `the tree makes a player {most} times as strong`)
	for id, power in P do
		for key, value in power do
			assert(value > 0 and value < math.huge, `{id}.{key} is a sane number`)
		end
		assert((power.share or 0) <= 0.5 and (power.heal or 0) <= 0.05, `{id} stays small`)
		assert(not power.heal or power.heal / power.every <= 0.01, `{id} heals at most 1% a second`)
		local times = if id == "mana_1" then P.mana_4.times else 1
		assert(not power.mana or power.mana * times / power.every < Mana.REGEN, `{id} gives less mana than resting`)
	end
	assert(P.parry_6.share < 0.5 and P.parry_6.most <= 40, "Mirror stays small")
	assert(P.parry_4.lasts / P.parry_4.every <= 1 / 3, "Stagger never holds a foe slow")
end

local function points()
	local none, first = SkillTree.earned({})
	assert(none == 0 and first == "Find 3 places (0 so far)", "an empty book has no points and says what gives one")
	local three, second = SkillTree.earned(entries("zone:Hub", "zone:DawnMeadow", "zone:Wilds"))
	assert(three == 1 and second == "Finish the first chapter (0 so far)", "three places give the first point")
	assert(
		SkillTree.earned(entries("way:Castle", "fish:x", "error:y", "lore:z", "seal:cyber")) == 0,
		"other entries give nothing"
	)

	-- Every id a milestone names is one the game really writes.
	local zones: { [string]: boolean } = {}
	local count = 0
	for _, zone in WorldLayout.ZONES do
		zones["zone:" .. zone.id] = true
		count += 1
	end
	local foes: { [string]: boolean } = { ["boss:StoneGolem"] = true }
	for id in Bosses.MINI do
		foes["mini:" .. id] = true
	end
	foes["mini:" .. SeaMonsterData.KINDS.Blotwyrm.name] = true
	local withoutBosses, all = 0, 0
	for _, milestone in SkillTree.MILESTONES do
		all += 1
		if milestone.prefix == "zone:" then
			assert(milestone.need <= count, `{milestone.text}: the world has {count}`)
		elseif milestone.prefix == "story:" then
			assert(milestone.need <= #StoryQuest.STEPS, `{milestone.text}: the quest has {#StoryQuest.STEPS} steps`)
		else
			assert(zones[milestone.prefix] or foes[milestone.prefix], `{milestone.prefix} exists`)
			assert(milestone.need == 1, "one entry")
		end
		withoutBosses += if foes[milestone.prefix] then 0 else 1
	end
	assert(all > SkillTree.MAX_TAKEN and withoutBosses >= SkillTree.MAX_TAKEN - 1, "one easy boss is enough for all")

	local full: { { id: string } } = {}
	for id in zones do
		table.insert(full, { id = id })
	end
	for id in foes do
		table.insert(full, { id = id })
	end
	for _, step in StoryQuest.STEPS do
		table.insert(full, { id = "story:" .. step.id })
	end
	local most, hint = SkillTree.earned(full)
	assert(most == SkillTree.MAX_TAKEN and hint == nil, "points stop at twelve")
end

local function taking()
	assert(SkillTree.refusal({}, 1, "parry_1") == nil, "a root can be taken with one point")
	assert(SkillTree.refusal({}, 0, "parry_1") == "No points left.", "not without a point")
	assert(
		SkillTree.refusal({}, 5, "parry_9") ~= nil and SkillTree.refusal({}, 5, "") ~= nil,
		"unknown ids are refused"
	)
	assert(SkillTree.refusal({ "parry_1" }, 5, "parry_1") == "Taken.", "not twice")
	assert(SkillTree.refusal({ "dodge_1" }, 5, "parry_2") == "Take Second Wind first.", "not without its line")
	assert(SkillTree.refusal({ "parry_1" }, 5, "parry_2") == nil, "the arm opens behind the root")
	assert(SkillTree.refusal({ "parry_1", "parry_2" }, 5, "parry_5") ~= nil, "each arm needs its own")
	assert(
		SkillTree.refusal({ "parry_1", "parry_2" }, 5, "parry_6") == "Take Stagger or Steady Heart first.",
		"the tip"
	)
	assert(SkillTree.refusal({ "parry_1", "parry_3", "parry_5" }, 5, "parry_6") == nil, "either arm opens the tip")

	-- Taking whatever is allowed never passes the twelve, whatever the points say.
	local taken: { string } = {}
	for _ = 1, 3 do
		for _, node in SkillTree.NODES do
			if SkillTree.refusal(taken, math.huge, node.id) == nil then
				table.insert(taken, node.id)
			end
		end
	end
	assert(#taken == SkillTree.MAX_TAKEN, "twelve at most")
	assert(SkillTree.refusal(taken, math.huge, "mana_1") == "You carry all 12 runes.", "the thirteenth is refused")

	assert(SkillTree.resetPrice(false) == 0, "the first reset is free")
	assert(SkillTree.resetPrice(true) == 100, "and each one after it costs 100 gold")
end

local function cleaning()
	for _, broken in { false, 7, "x", {}, { taken = "parry_1" }, { taken = { a = {} }, freeUsed = "yes" } } :: { any } do
		local fixed = SkillTree.clean(broken)
		assert(#fixed.taken == 0 and fixed.freeUsed == false, "a malformed tree is an empty one")
	end
	assert(#SkillTree.clean(nil).taken == 0, "and so is a missing one")

	local good = SkillTree.clean({ taken = { "mana_1", "parry_1", "mana_2" }, freeUsed = true })
	assert(same(good.taken, { "mana_1", "parry_1", "mana_2" }) and good.freeUsed, "a good tree is kept as it is")

	local mixed = SkillTree.clean({ taken = { "parry_1", "ghost", 5, "parry_1", "parry_2" } :: { any } })
	assert(same(mixed.taken, { "parry_1", "parry_2" }), "unknown ids and repeats are dropped")

	local cut = SkillTree.clean({ taken = { "parry_1", "parry_4", "dodge_6", "parry_3" } })
	assert(same(cut.taken, { "parry_1", "parry_3" }), "a node no line leads to is dropped, the rest stays")

	local turned = SkillTree.clean({ taken = { "parry_6", "parry_4", "parry_2", "parry_1" } })
	assert(#turned.taken == 4, "the saved order does not matter")

	local all = {}
	for _, node in SkillTree.NODES do
		table.insert(all, node.id)
	end
	local capped = SkillTree.clean({ taken = all })
	assert(
		#capped.taken == 12 and capped.taken[1] == "parry_1" and capped.taken[12] == "dodge_6",
		"the first twelve stay"
	)
	local again = SkillTree.clean(capped)
	assert(same(again.taken, capped.taken), "a second pass changes nothing")
end

return function()
	shape()
	strength()
	points()
	taking()
	cleaning()
end
