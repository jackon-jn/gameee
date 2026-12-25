--!strict
-- Every mount as data (docs/MVP-SPEC.md "Mount"): one row each, and the numbers they all share. A new mount of a kind
-- that exists is one row here plus a look for each of its skins. Pure: the server decides with it, the client rides and
-- draws with it.
local MountConfig = {}

export type Mount = {
	name: string, -- on the prompt
	short: string, -- on the touch button, and in lower case in toasts
	kind: "Land", -- the client file that moves it (src/client/Systems/Mount/<kind>.luau)
	unlock: string?, -- Player attribute that grants it; nil = only the save's `owned` does
	price: number?, -- gold at the stable; nil = not for sale
	trot: number, -- studs a second (a runner outside the hub does 16 to 26)
	gallop: number,
	accel: number, -- studs a second, each second
	turnRate: number, -- radians a second at a trot
	gallopTurn: number, -- share of that turn rate at a full gallop
	jump: number, -- upward studs a second
	seat: number, -- studs from the ground to the rider's root (the client seats the legs on the back)
	sounds: { call: string, jump: string, rear: string }, -- Sounds ids
	-- One of the two: look = a key of Ecosystem.LOOK, which Ecosystem.Visuals builds; coat = an image on the horse mesh.
	skins: { [string]: { look: string?, coat: string? } },
	skin: string, -- worn until another is chosen
}
export type Saved = { owned: { [string]: boolean }, selected: string, skins: { [string]: string } }

MountConfig.MOUNTS = {
	Stag = {
		name = "Rune stag",
		short = "Stag",
		kind = "Land",
		unlock = "MountUnlocked", -- the stable, step 4 of the story
		trot = 30,
		gallop = 52, -- a little under sword surfing (SurfConfig.SPEED), which cannot be used in the hub
		accel = 40,
		turnRate = 2.6,
		gallopTurn = 0.6,
		jump = 54, -- clears about 7 studs under normal gravity, over a player's own jump
		seat = 5.2,
		sounds = { call = "Whoosh", jump = "Whoosh", rear = "Whoosh" },
		skins = { Rune = { look = "Stag" } },
		skin = "Rune",
	},
	Horse = {
		name = "Horse",
		short = "Horse",
		kind = "Land",
		price = 500, -- about two mini-bosses
		trot = 30,
		gallop = 55,
		accel = 45,
		turnRate = 2.6,
		gallopTurn = 0.55,
		jump = 54,
		seat = 5.7,
		sounds = { call = "HorseNeigh", jump = "HorseSnort", rear = "HorseNeigh" },
		skins = {
			Black = { coat = "rbxassetid://92967348946327" },
			White = { coat = "rbxassetid://89753971094024" },
			Brown = { coat = "rbxassetid://136363177703288" },
			Zebra = { coat = "rbxassetid://113866443577092" },
		},
		skin = "Brown",
	},
} :: { [string]: Mount }
MountConfig.DEFAULT = "Stag"

MountConfig.STEEP = 0.55 -- ground whose normal points up less than this is a wall
MountConfig.FOV_ADD = 8 -- at a full gallop
MountConfig.STREAK_FROM = 0.85 -- share of the gallop speed at which wind streaks show

MountConfig.CALL_COOLDOWN = 3 -- seconds between calls
MountConfig.AWAY = 10 -- seconds without a mount after the server took one away (MountGuard)
MountConfig.CALL_AHEAD = 8 -- studs beside the caller where the mount appears
MountConfig.WAIT_TIME = 60 -- seconds a called mount waits before it leaves
MountConfig.LEASH = 120 -- studs from its caller at which it leaves
MountConfig.RIDE_RANGE = 10 -- studs: the Ride prompt's reach
MountConfig.SERVER_RANGE = 16 -- what the server accepts (prompt reach + slack)
MountConfig.DRAW_RANGE = 350 -- studs from the camera within which other riders' mounts are drawn
MountConfig.DETAIL_RANGE = 150 -- and within which their legs move, kick up dust and sound
MountConfig.STABLE_RANGE = 24 -- studs from the stable's prompt within which the server sells and changes mounts
MountConfig.REAR_TIME = 1.4 -- seconds a mount stands on its hind legs
MountConfig.REAR_COOLDOWN = 2.5 -- seconds from one rear to the next

-- True for a mount that exists and is the player's. `granted` says whether they hold an unlock attribute.
function MountConfig.owns(saved: Saved, id: string, granted: (attribute: string) -> boolean): boolean
	local row = MountConfig.MOUNTS[id]
	if not row then
		return false
	end
	return saved.owned[id] == true or (row.unlock ~= nil and granted(row.unlock))
end

-- Why a player with this much gold may not buy a mount, or nil when they may.
function MountConfig.refuse(saved: Saved, id: string, granted: (attribute: string) -> boolean, gold: number): string?
	local row = MountConfig.MOUNTS[id]
	if not row or not row.price then
		return "That mount is not for sale."
	elseif MountConfig.owns(saved, id, granted) then
		return "It is already yours."
	elseif gold < row.price then
		return `You need {row.price} gold.`
	end
	return nil
end

-- The mount and skin a player calls: the one they selected, else the first they own; nil when they own none.
function MountConfig.chosen(saved: Saved, granted: (attribute: string) -> boolean): (string?, string?)
	local id: string? = if MountConfig.owns(saved, saved.selected, granted) then saved.selected else nil
	if not id then
		for other in MountConfig.MOUNTS do
			if MountConfig.owns(saved, other, granted) and (not id or other < id) then
				id = other
			end
		end
	end
	if not id then
		return nil, nil
	end
	local row, skin = MountConfig.MOUNTS[id], saved.skins[id]
	return id, if skin and row.skins[skin] then skin else row.skin
end

function MountConfig.topSpeed(row: Mount, gallop: boolean): number
	return if gallop then row.gallop else row.trot
end

-- Speed after `dt` seconds toward `target`, never past it. Stopping is twice as quick as speeding up.
function MountConfig.nextSpeed(row: Mount, speed: number, target: number, dt: number): number
	if speed < target then
		return math.min(target, speed + row.accel * dt)
	end
	return math.max(target, speed - row.accel * 2 * dt)
end

-- How far the mount can turn in `dt` seconds: less the faster it goes.
function MountConfig.maxTurn(row: Mount, speed: number, dt: number): number
	local share = math.clamp(speed / row.gallop, 0, 1)
	return row.turnRate * (1 - (1 - row.gallopTurn) * share) * dt
end

return MountConfig
