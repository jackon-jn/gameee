--!strict
-- When a toast may show, and the queue of those that wait (client Banners). The player's own messages wait as long as it
-- takes. News of the world has a `lasts` in seconds: it is old after that, and dropped.
local ToastRule = {}

export type Entry = { title: string, body: string?, color: Color3?, big: boolean?, lasts: number?, at: number }

ToastRule.MAX = 3 -- on screen at once; a phone has room for one
ToastRule.NEXT = 1 -- seconds between two held toasts

-- `narrated`: the narrator's first line has gone up and come down. Every wait ends by itself: the title lets a player on
-- without a save after a while, a save that never loads ends in a kick, and the server ends each first arrival.
function ToastRule.held(player: any, narrated: boolean): boolean
	return player:GetAttribute("IntroDone") ~= true -- the title screen covers it
		or player:GetAttribute("IntroSeen") == nil -- no save yet, so nobody knows whether this is a first arrival
		or player:GetAttribute("Cinematic") == true
		or (player:GetAttribute("FirstArrival") == true and not narrated)
end

-- Whether the next waiting toast may show, with `up` on screen and `since` seconds after the last one.
function ToastRule.nextMay(up: number, phone: boolean, since: number): boolean
	return up == 0 or (not phone and up < ToastRule.MAX and since >= ToastRule.NEXT)
end

-- Whether a new toast shows at once, with `up` on screen and `waiting` others in the queue. On a PC only news queues
-- behind them: an answer to a key press that comes seconds later looks like a dead key.
function ToastRule.atOnce(held: boolean, phone: boolean, up: number, waiting: number, lasts: number?): boolean
	if held then
		return false
	elseif phone then
		return up == 0 and waiting == 0
	end
	return waiting == 0 or lasts == nil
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
		if other.title == entry.title and other.body == entry.body then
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
