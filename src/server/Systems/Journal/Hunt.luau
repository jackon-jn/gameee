--!strict
-- The hunt's server half (docs/MVP-SPEC.md, "The hunt"): the one notice on the guild's board, the signs a hunter passes,
-- and the sighting that asks WorldEvent for a rally. The journal owns the saved record (ChronicleHunt.Hunt), calls `step`
-- once a second for each player, and pays at the board.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local C = require(ReplicatedStorage.Shared.WorldEventConfig)
local Rules = require(ReplicatedStorage.Shared.ChronicleHunt)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local Chronicle = require(script.Parent.Parent.Chronicle)
local Inventory = require(script.Parent.Parent.Inventory)
local HuntSigns = require(script.Parent.HuntSigns)

export type Sighting = (player: Player, siteId: string, bossId: string) -> boolean

local notice: Rules.Notice? = nil
local pinned = 0 -- os.clock() when the notice went up
local followed: number? = nil -- os.clock() when its first hunter took it
local lastSite: string? = nil -- of the world event running now, else of the last one
local offered: { [Player]: Rules.Notice } = setmetatable({}, { __mode = "k" }) :: any -- the notice each player read last

local Hunt = {}

-- Set by WorldEvent (Journal.onSighting): starts the rally for a hunter at the lair, or says no.
Hunt.sighting = nil :: Sighting?

local siteAt: { [string]: Vector2 } = {}
for _, site in WorldLayout.WILD_SITES do
	siteAt[site.id] = site.at
end

-- Drawn like a rally (WorldEventConfig.picks), so the places and the omens of the server's own book weigh in.
local function draw(player: Player, shut: { [string]: boolean }): Rules.Notice
	local rank = player:GetAttribute("ReaderRank")
	local picks = C.picks(if type(rank) == "number" then rank else 1, lastSite, shut, Chronicle.omens())
	local pick = C.draw(picks, math.random())
	return { site = pick.site, boss = pick.boss }
end

-- The notice on the board, drawn when somebody reads it. The whole server hunts the same beast; only who hunts at that site
-- (`own`) already reads another one, and that leaves the server's notice and its HOLD alone.
local function offer(player: Player, own: string?): Rules.Notice
	if notice == nil or os.clock() - pinned > Rules.NOTICE_LIFE then
		notice = draw(player, {})
		pinned = os.clock()
		followed = nil
	end
	local shown = notice :: Rules.Notice
	if own and shown.site == own then
		local read = offered[player]
		shown = if read and read.site ~= own and read.site ~= lastSite then read else draw(player, { [own] = true })
	end
	offered[player] = shown
	return shown
end

-- May this hunter take a notice? Until their rally is lit a hunt can be swapped: somebody idling in the lair must not be
-- able to end it for good.
local function free(hunt: Rules.Hunt): boolean
	return hunt.paid < Rules.CAP and not hunt.called and hunt.n < Rules.GOAL
end

-- One row of Journal.Data's side list: `hunt` when it runs, nil for a notice.
local function row(id: string, title: string, shown: Rules.Notice, hunt: Rules.Hunt?): { [string]: any }
	local n = if hunt then hunt.n else 0
	return {
		key = `side:{id}`,
		id = id,
		title = title,
		giver = Rules.GIVER,
		text = Rules.text(shown, n),
		-- The place the map marks: nil while it is only a notice, and again once the beast is dead and the board pays.
		site = if hunt and n < Rules.GOAL then shown.site else nil,
		kind = "golem", -- the client's picture of a beast
		goal = Rules.GOAL,
		n = n,
		state = if hunt then "active" else "open",
		gold = if hunt and n >= Rules.GOAL then Rules.pay(hunt.part) else Rules.GOLD,
	}
end

-- The hunt in the side list: the running one, and for a reader at the board who may take it the notice.
function Hunt.rows(player: Player, hunt: Rules.Hunt, atBoard: boolean): { { [string]: any } }
	local rows = {}
	local site, boss = hunt.site, hunt.boss
	if site and boss then
		table.insert(rows, row(Rules.ID, Rules.TITLE, { site = site, boss = boss }, hunt))
	end
	if atBoard and free(hunt) then
		local shown = offer(player, site)
		table.insert(rows, if site then row(Rules.SWAP, Rules.SWAP_TITLE, shown) else row(Rules.ID, Rules.TITLE, shown))
	end
	return rows
end

local function clear(hunt: Rules.Hunt)
	hunt.site, hunt.boss, hunt.n, hunt.part, hunt.called = nil, nil, 0, 0, false
end

-- Takes the notice the player read last, with `swap` in place of their running hunt. Nothing happens without a notice, when
-- a world event has come to its site since, when the hunt can't be dropped any more, or after the day's last paid one.
function Hunt.take(player: Player, hunt: Rules.Hunt, swap: boolean)
	local read = offered[player]
	if not read or read.site == lastSite or not free(hunt) or swap ~= (hunt.site ~= nil) then
		return
	end
	clear(hunt)
	hunt.site, hunt.boss = read.site, read.boss
	offered[player] = nil
	if read == notice and not followed then
		followed = os.clock()
	end
end

-- Is a hunter on the way to the beast of the notice? Then a rally elsewhere would shut the lair in front of them. Only the
-- first taker counts, so nobody can hold the world's rallies back for longer than HOLD.
function Hunt.onTrail(): boolean
	return notice ~= nil and followed ~= nil and os.clock() - followed < Rules.HOLD
end

-- One second of a hunter at `at`. True when the record changed.
function Hunt.step(player: Player, hunt: Rules.Hunt, at: Vector3): boolean
	local site, boss = hunt.site, hunt.boss
	if not site or not boss or hunt.n >= Rules.GOAL then
		return false
	end

	local state = workspace:GetAttribute("EventState")
	local here = workspace:GetAttribute("EventSite") == site and (state == "Gathering" or state == "Active")
	if hunt.called and not here then
		clear(hunt) -- its rally ended and WorldEvent paid this hunter nothing
		return true
	end

	local found = false
	local signs = HuntSigns.of(site)
	for _, sign in signs do
		local known = Rules.SITES[site].signs[sign.order]
		if known and sign.order > hunt.n and (sign.at - at).Magnitude <= Rules.SIGN_RANGE then
			hunt.n = sign.order
			found = true
			Chronicle.note(
				"huntSign",
				{
					who = player.UserId,
					hint = known.hint,
					tracks = if sign.look == "Tracks" then "yes" else nil,
					cart = if sign.look == "Cart" then "yes" else nil,
				} :: any
			)
		end
	end

	local centre = siteAt[site]
	if here or Vector2.new(at.X - centre.X, at.Z - centre.Y).Magnitude > Rules.SIGHT then
		return found
	end
	if hunt.n == 0 and #signs > 0 then
		Chronicle.note("huntLost", { who = player.UserId, place = site })
		return found
	end
	local sighting = Hunt.sighting
	local rested = os.time() - hunt.last >= Rules.WAIT
	if not (rested and sighting and sighting(player, site, boss)) then
		Chronicle.note("huntEarly", { who = player.UserId, place = site })
		return found
	end
	hunt.called, hunt.last, hunt.n = true, os.time(), Rules.SIGNS
	return true
end

-- The beast of `site` fell and the player is paid for it. True when that was their hunt: another beast in the same place is
-- not the one of the notice. EventBoss still names it, because WorldEvent pays out before it leaves "Active".
function Hunt.felled(hunt: Rules.Hunt, site: string, part: number): boolean
	if hunt.site ~= site or hunt.boss ~= workspace:GetAttribute("EventBoss") or hunt.n >= Rules.GOAL then
		return false
	end
	hunt.n, hunt.part = Rules.GOAL, part
	return true
end

-- Pays a finished hunt and makes room for the next. The gold paid, or nil when it isn't finished or the purse is full.
function Hunt.handIn(player: Player, hunt: Rules.Hunt): number?
	local gold = Rules.pay(hunt.part)
	if not hunt.site or hunt.n < Rules.GOAL or not Inventory.addGold(player, gold) then
		return nil
	end
	clear(hunt)
	hunt.paid += 1
	return gold
end

function Hunt.start()
	workspace:GetAttributeChangedSignal("EventState"):Connect(function()
		if workspace:GetAttribute("EventState") == "Gathering" then
			lastSite = workspace:GetAttribute("EventSite") :: any
			if notice and notice.site == lastSite then
				notice = nil
			end
		end
	end)
	HuntSigns.build()
end

return Hunt
