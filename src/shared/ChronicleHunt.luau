--!strict
-- The hunt (docs/MVP-SPEC.md, "The hunt"): a notice on the guild's board names a beast and the way it went, three signs
-- lead there, the sighting lights the beacon, and the kill is paid at the board. Numbers, texts and pure rules; the server
-- half is Journal/Hunt.
local C = require(script.Parent.WorldEventConfig)
local Rules = require(script.Parent.Journal)

export type Notice = { site: string, boss: string }
-- The save, inside the Journal key. Without a site there is no hunt; `day`, `paid` and `last` outlive the hunts.
export type Hunt = {
	site: string?,
	boss: string?,
	n: number, -- signs found; GOAL once the beast fell
	part: number, -- the hunter's reward part of that fight (BossCredit)
	called: boolean, -- its one rally is used
	day: number, -- Journal.dayKey of `paid`
	paid: number,
	last: number, -- os.time() of the last rally this player's hunts called
}

local Hunt = {}

Hunt.ID = "hunt" -- its row on the board, beside Journal.SIDE's
Hunt.SWAP = "swap" -- the row beside a running hunt that has another beast to go after instead
Hunt.TITLE = "The Captain's Hunt"
Hunt.SWAP_TITLE = "Drop your hunt for this one"
Hunt.GIVER = "Captain Ressa"
Hunt.SIGNS = 3
Hunt.GOAL = Hunt.SIGNS + 1 -- the signs and the beast
Hunt.GOLD = 150 -- for a whole part; the event pays its own chest on top
Hunt.CAP = 6 -- paid hunts a day
Hunt.NOTICE_LIFE = 900 -- seconds one notice hangs, unless its beast falls first
Hunt.WAIT = C.GAP.min -- seconds between two rallies one player calls: never more often than the world does by itself
Hunt.HOLD = 300 -- seconds from a notice's first taker in which the world lights no rally of its own: the way on foot
Hunt.SIGN_RANGE = 45 -- studs to a sign; a gallop covers 55 between two looks and still can't jump over it
Hunt.SIGHT = C.ARENA_RADIUS + 20 -- flat studs to the site's centre

-- What each beast did. Written by the captain: she wants it gone, and says why.
Hunt.BEASTS = {
	Thornmaw = "Thornmaw ate a mule last night, cart and all.",
	["Ashen Warden"] = "The Ashen Warden burned two of my patrol's tents.",
	Mirefang = "Mirefang chased three of my scouts up a tree.",
} :: { [string]: string }

type Sign = { at: Vector2, look: string, hint: string }
-- Per beacon site: which way the notice says the beast went, and the signs from the hub outwards. A sign's `hint` is the
-- way on from there. `look` is what stands there until the map has its own (tag HuntSign).
Hunt.SITES = {
	SunkenNave = {
		went = "It went north on the Pinehollow road.",
		signs = {
			{ at = Vector2.new(-190, -1000), look = "Tracks", hint = "It kept to the road north." },
			{
				at = Vector2.new(-434, -1606),
				look = "Cart",
				hint = "It left the road here and went northeast, uphill.",
			},
			{ at = Vector2.new(30, -2420), look = "Tracks", hint = "It sleeps in the old nave, north of here." },
		},
	},
	FrontierWatch = {
		went = "It went east, past the overgrown temple.",
		signs = {
			{ at = Vector2.new(620, -95), look = "Tracks", hint = "It took the road east, through the temple." },
			{ at = Vector2.new(1190, -76), look = "Cart", hint = "It went on due east, where the road turns south." },
			{ at = Vector2.new(1500, -40), look = "Tracks", hint = "It moved into the old fort just east of here." },
		},
	},
	BarrowCamp = {
		went = "It went west, then south on the well road.",
		signs = {
			{ at = Vector2.new(-770, 330), look = "Tracks", hint = "It left the road here and went southwest." },
			{ at = Vector2.new(-1100, 800), look = "Cart", hint = "It is still going southwest, over the hills." },
			{ at = Vector2.new(-1948, 1500), look = "Tracks", hint = "It dug itself in among the barrows, due south." },
		},
	},
	CinderScar = {
		went = "It went northwest on the Cinderhold road.",
		signs = {
			{ at = Vector2.new(-712, -330), look = "Tracks", hint = "It kept to the road northwest." },
			{ at = Vector2.new(-1312, -1222), look = "Cart", hint = "It left the road here and went west." },
			{ at = Vector2.new(-2080, -1650), look = "Tracks", hint = "It is lying in the burnt ground, due west." },
		},
	},
} :: { [string]: { went: string, signs: { Sign } } }

-- The hunt's words on the board and in the journal: the notice, from the first sign on the way that sign shows, and after
-- the kill where the pay is.
function Hunt.text(notice: Notice, n: number): string
	if n >= Hunt.GOAL then
		return `The beast is dead. {Hunt.GIVER} pays at the guild's board.`
	end
	local site = Hunt.SITES[notice.site]
	local sign = site.signs[n]
	return if sign then sign.hint else `{Hunt.BEASTS[notice.boss]} {site.went}`
end

-- Gold for a reward part (0 to 1).
function Hunt.pay(part: number): number
	return math.floor(Hunt.GOLD * math.clamp(part, 0, 1) + 0.5)
end

-- Whether a loaded or new hunt names a site the game still has and a beast that still comes there.
function Hunt.known(site: any, boss: any): boolean
	return type(site) == "string"
		and type(boss) == "string"
		and Hunt.SITES[site] ~= nil
		and Hunt.BEASTS[boss] ~= nil
		and table.find(C.BOSSES[site] or {}, boss) ~= nil
end

local function whole(value: any, max: number): number
	return if type(value) == "number" and value >= 0 and value <= max then math.floor(value) else 0
end

-- The saved hunt made safe, for a save without one, an old one or a broken one. `now` is os.time(); a new day pays again.
-- A kill without a part could never be paid and would block the next hunt for good, so it is no hunt.
-- Works on the table itself: Journal repairs on every look, and whoever holds the record must keep holding the saved one.
function Hunt.repair(saved: any, now: number): Hunt
	local hunt = if type(saved) == "table" then saved else {}
	local today = Rules.dayKey(now)
	local part = if type(hunt.part) == "number" and hunt.part >= 0 and hunt.part <= 1 then hunt.part else 0
	local known = Hunt.known(hunt.site, hunt.boss) and not (hunt.n == Hunt.GOAL and Hunt.pay(part) == 0)
	hunt.site = if known then hunt.site else nil
	hunt.boss = if known then hunt.boss else nil
	hunt.n = if known then whole(hunt.n, Hunt.GOAL) else 0
	hunt.part = if known then part else 0
	hunt.called = known and hunt.called == true
	hunt.paid = if hunt.day == today then whole(hunt.paid, Hunt.CAP) else 0
	hunt.day = today
	hunt.last = whole(hunt.last, now)
	return hunt
end

return Hunt
