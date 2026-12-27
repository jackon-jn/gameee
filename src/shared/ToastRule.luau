--!strict
-- When a toast may show, and the queue of those that wait (client Banners). The player's own messages wait as long as it
-- takes. News of the world has a `lasts` in seconds: it is old after that, and dropped.
local ToastRule = {}

-- `count`: goods gained, with their name as the title and maybe a Bag `icon`.
export type Entry = {
	title: string,
	body: string?,
	color: Color3?,
	big: boolean?,
	lasts: number?,
	at: number,
	count: number?,
	icon: string?,
}

ToastRule.MAX = 3 -- on screen at once; a phone has room for one
ToastRule.SECONDS = 4.5 -- on screen
local TALL, GAP = 54, 8 -- px: a toast with two lines, and between two
local GLANCE = 1.5 -- s: long enough to read a count that went up

-- How many toasts fit in `room` px: at least one.
function ToastRule.fit(room: number): number
	return math.clamp((room + GAP) // (TALL + GAP), 1, ToastRule.MAX)
end

-- Until when a toast stays whose count goes up at `now`: a full time again, or while others wait a glance, and never past
-- twice its time, so that they get their turn.
function ToastRule.till(born: number, till: number, now: number, waiting: number): number
	if waiting == 0 then
		return now + ToastRule.SECONDS
	end
	return math.max(till, math.min(now + GLANCE, born + 2 * ToastRule.SECONDS))
end

-- `narrated`: the narrator's first line has gone up and come down. Every wait ends by itself: the title lets a player on
-- without a save after a while, a save that never loads ends in a kick, and the server ends each first arrival.
function ToastRule.held(player: any, narrated: boolean): boolean
	return player:GetAttribute("IntroDone") ~= true -- the title screen covers it
		or player:GetAttribute("IntroSeen") == nil -- no save yet, so nobody knows whether this is a first arrival
		or player:GetAttribute("Cinematic") == true
		or (player:GetAttribute("FirstArrival") == true and not narrated)
end

-- Whether the next waiting toast may show, with `up` on screen: one by one, since a stack of them would cover the character
-- right when the player takes over.
function ToastRule.nextMay(up: number): boolean
	return up == 0
end

-- Whether a new toast shows at once, with `up` on screen and `waiting` others in the queue. On a PC only news waits its
-- turn: an answer to a key press that comes seconds later looks like a dead key.
function ToastRule.atOnce(held: boolean, phone: boolean, up: number, waiting: number, lasts: number?): boolean
	if held then
		return false
	end
	return (up == 0 and waiting == 0) or (not phone and lasts == nil)
end

function ToastRule.head(entry: Entry): string
	return if entry.count then `+{entry.count} {entry.title}` else entry.title
end

-- Adds newly gained goods to a toast of the same goods, up or waiting, so ten blows on a rock are one toast that counts.
-- False: they need a toast of their own (other goods, or a tip that the first does not carry).
function ToastRule.gather(old: Entry, new: Entry): boolean
	local had, more = old.count, new.count
	if not had or not more or old.title ~= new.title or (new.body and new.body ~= old.body) then
		return false
	end
	old.count = had + more
	return true
end

-- Queues a toast and returns the one that waits: the same words wait only once, with the newest age. `over` is the title
-- of a toast that this one makes untrue: that one goes, and this one waits first.
function ToastRule.add(queue: { Entry }, entry: Entry, over: string?): Entry
	for i = #queue, 1, -1 do
		if queue[i].title == over then
			table.remove(queue, i)
		end
	end
	for _, other in queue do
		local again = other.title == entry.title and other.body == entry.body and other.count == entry.count
		if ToastRule.gather(other, entry) or again then
			other.at = entry.at
			return other
		end
	end
	table.insert(queue, if over then 1 else #queue + 1, entry)
	return entry
end

-- Takes the next toast to show out of the queue, and the old news before it.
function ToastRule.take(queue: { Entry }, now: number): Entry?
	while #queue > 0 do
		local entry = table.remove(queue, 1) :: Entry
		if not entry.lasts or now - entry.at <= entry.lasts then
			return entry
		end
	end
	return nil
end

return ToastRule
