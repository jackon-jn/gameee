--!strict
-- When a toast may show (client Banners). Held toasts wait in order; none is dropped.
local ToastRule = {}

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

return ToastRule
