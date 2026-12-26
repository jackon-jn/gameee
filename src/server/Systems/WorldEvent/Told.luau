--!strict
-- What the server's book hears of the bosses (docs/MVP-SPEC.md "One book per server"): one note when somebody first
-- meets a roaming one and one when any of them falls. Chronicle decides who reads which line. A note never fails.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BossCredit = require(ReplicatedStorage.Shared.BossCredit)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local Zones = require(ReplicatedStorage.Shared.ZoneDiscovery)
local Chronicle = require(script.Parent.Parent.Chronicle)

local Told = {}

local function note(boss: string, at: Vector3, place: string?): Chronicle.Data
	local zone = Zones.zoneAt(WorldLayout.ZONES, at)
	return { boss = boss, place = place or (if zone then zone.id else "Wilds"), x = at.X, z = at.Z }
end

-- `player` is the first to come near the boss `boss` (the name players read) in this life of it.
function Told.sighted(boss: string, at: Vector3, player: Player)
	local data = note(boss, at)
	data.who = player.UserId
	Chronicle.note("bossSighted", data)
end

-- The boss of `ledger` fell at `at`: how long the fight took, who struck last, who did the most and the share of the
-- damage of everyone who is paid (0 for those who only helped). `place` is the event's site. `forced`: an admin command
-- brought the boss, so its fall gives no story points.
function Told.fell(boss: string, at: Vector3, ledger: BossCredit.Ledger, place: string?, forced: boolean?)
	local data = note(boss, at, place)
	if forced then
		data.forced = "yes"
	end
	data.seconds = os.clock() - ledger.since
	if ledger.last then
		data.last = ledger.last
	end
	local top = 0
	for id, share in BossCredit.shares(ledger) do
		data["credit:" .. id] = share
		if share > top then
			top = share
			data.most = id
		end
	end
	Chronicle.note("bossFell", data)
end

return Told
