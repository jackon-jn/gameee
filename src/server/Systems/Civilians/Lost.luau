--!strict
-- The lost travellers on the server (docs/MVP-SPEC.md "Civilians and guards"): each waits off the road outside town
-- until a player leads or carries them into the hub. The model's `Leader` (a UserId) says who they follow or who
-- carries them, and `Carrier` is set only while carried: clients draw them in that player's arms.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Body = require(script.Parent.Body)
local Chronicle = require(script.Parent.Parent.Chronicle)
local ChronicleWords = require(ReplicatedStorage.Shared.ChronicleWords)
local Config = require(ReplicatedStorage.Shared.CivilianConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Reputation = require(script.Parent.Parent.Reputation)
local SurfConfig = require(ReplicatedStorage.Shared.SurfConfig)

local AIM_EVERY = 0.5 -- seconds between two looks at where the player went
local SET_DOWN = 3 -- studs before the carrier's feet
local THANKS = 6 -- seconds a rescued traveller stands there before they are gone

-- "Wait" at home, "Follow", "Carried", "Stay" (left on the way), "Safe" (just rescued), "Gone" (until the next one)
type Mode = "Wait" | "Follow" | "Carried" | "Stay" | "Safe" | "Gone"
type Traveller = {
	body: Body.Person,
	home: Vector3,
	mode: Mode,
	leader: Player?,
	untilAt: number, -- when Stay, Safe or Gone ends
	aimAt: number,
}

local Lost = {}

local travellers: { [string]: Traveller } = {}
local folder: Folder

local function setMode(t: Traveller, mode: Mode, leader: Player?)
	t.mode, t.leader, t.aimAt = mode, leader, 0
	t.body.model:SetAttribute("Leader", if leader then leader.UserId else nil)
	t.body.model:SetAttribute("Carrier", if leader and mode == "Carried" then leader.UserId else nil)
end

-- Out of the player's arms and onto the ground before them, or where they stand when a wall or a drop is in the way.
local function setDown(t: Traveller, state: string, now: number)
	local here = Body.at(t.body, now)
	local character = if t.mode == "Carried" and t.leader then t.leader.Character else nil
	if character then
		local ahead = character:GetPivot().LookVector * Vector3.new(SET_DOWN, 0, SET_DOWN)
		local spot = here + ahead
		local ground = Body.ground(spot.X, spot.Y, spot.Z)
		local blocked = workspace:Raycast(here + Vector3.new(0, 2, 0), ahead, Body.mapRays())
		if ground and not blocked and math.abs(ground.Y - here.Y) < SET_DOWN then
			here = ground
		end
	end
	Body.place(t.body, Body.ground(here.X, here.Y, here.Z) or here, state, now)
end

local function leave(t: Traveller, now: number)
	setDown(t, "Stay", now)
	setMode(t, "Stay", nil)
	t.untilAt = now + Config.LOST_RETURN
end

local function rescue(t: Traveller, player: Player, now: number)
	Reputation.deed(player, if t.mode == "Carried" then "carried" else "led", t.body.model.Name)
	setDown(t, "Safe", now)
	setMode(t, "Safe", nil)
	t.untilAt = now + THANKS
	-- NOBODY is the word the book capitalizes where a sentence opens with it
	Chronicle.note("travellerHome", { who = player.UserId, name = ChronicleWords.NOBODY, place = "Hub" })
	Net.fire("Civilians.News", player, "Rescued", Reputation.rescued(player))
end

-- What a player asked of a traveller; everything the client claimed is checked here.
function Lost.ask(w: Body.Walker, id: string, action: string, now: number)
	local t = travellers[id]
	if t == nil or t.mode == "Safe" or t.mode == "Gone" or w.busy then
		return
	end
	if t.leader ~= nil and t.leader ~= w.player then
		return
	end
	if (Body.at(t.body, now) - w.feet).Magnitude > Config.SERVER_RANGE then
		return
	end
	if action == "Stay" then
		if t.leader then
			leave(t, now)
		end
		return
	end
	for _, other in travellers do
		if other ~= t and other.leader == w.player then
			return
		end
	end
	if action == "Follow" then
		if t.mode ~= "Follow" then
			setDown(t, "Follow", now)
			setMode(t, "Follow", w.player)
		end
	elseif t.mode ~= "Carried" then
		Body.stand(t.body, "Carried", now)
		setMode(t, "Carried", w.player)
	end
end

-- Keeps FOLLOW_GAP behind the player, faster the further behind.
local function follow(t: Traveller, here: Vector3, feet: Vector3, now: number)
	if now < t.aimAt then
		return
	end
	t.aimAt = now + AIM_EVERY
	local body = t.body
	local away = here - feet
	local behind = away.Magnitude - Config.FOLLOW_GAP
	local slack = if body.speed > 0 then 1 else 3 -- a small step by the player does not set them off again
	if behind <= slack then
		if body.speed > 0 then
			Body.stand(body, "Follow", now, Body.yawTo(here, feet))
		end
		return
	end
	local speed = math.clamp(behind * 2, Config.WALK, Config.FOLLOW)
	if not Body.toward(body, feet + away.Unit * Config.FOLLOW_GAP, speed, "Follow", now) and body.speed > 0 then
		Body.stand(body, "Follow", now)
	end
end

local function step(t: Traveller, walkers: { [Player]: Body.Walker }, now: number)
	local mode, leader = t.mode, t.leader
	if leader then
		local w: Body.Walker? = walkers[leader]
		local here = Body.at(t.body, now)
		if w == nil or (w.feet - here).Magnitude > Config.LOSE_RANGE or (mode == "Carried" and w.busy) then
			leave(t, now)
		elseif mode == "Carried" then
			Body.carry(t.body, w.feet)
			here = w.feet
		else
			follow(t, here, w.feet, now)
		end
		if t.leader and SurfConfig.inHub(here) then
			rescue(t, leader, now)
		end
	elseif now >= t.untilAt then
		if mode == "Safe" then
			t.body.model.Parent = nil
			t.untilAt = now + Config.LOST_RESPAWN
			t.mode = "Gone"
		elseif mode == "Stay" or mode == "Gone" then
			Body.place(t.body, t.home, "Wait", now)
			setMode(t, "Wait", nil)
			t.body.model.Parent = folder
		end
	end
	Body.step(t.body, now)
end

function Lost.step(walkers: { [Player]: Body.Walker }, now: number)
	for _, t in travellers do
		step(t, walkers, now)
	end
end

function Lost.start(into: Folder, now: number)
	folder = into
	for i, at in Config.LOST do
		local home = Body.ground(at.X, at.Y, at.Z) or at
		local id = `Lost{i}`
		-- facing town, which is at the origin
		local body = Body.new(id, "Lost", Config.LOST_LOOK.name, 1, home, Body.yawTo(home, Vector3.zero), now)
		Body.place(body, home, "Wait", now)
		body.model.Parent = folder
		travellers[id] =
			{ body = body, home = home, mode = "Wait" :: Mode, leader = nil, untilAt = 0, aimAt = 0 } :: Traveller
	end
end

return Lost
