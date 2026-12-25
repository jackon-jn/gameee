--!strict
-- The reeling minigame as a pure, whole-number simulation (docs/MVP-SPEC.md "Fishing"). The client plays it at
-- TICKS_PER_SECOND and reports only the ticks at which the button changed; the server runs the same seed through the
-- same code and decides the result. Whole numbers only, so every machine gets the same answer.
local FishingSim = {}

FishingSim.TICKS_PER_SECOND = 30
FishingSim.WIDTH = 10000 -- the track, in units
FishingSim.FULL = 3000 -- progress that lands the fish; 0 loses it
FishingSim.START = 1100
FishingSim.MAX_TICKS = 1200 -- 40 seconds, then the line snaps
local ACCEL, MAX_SPEED = 26, 330
local EDGE = 1800 -- the fish keeps this far from both ends, so a bar left resting on one does not land it

export type Params = {
	bar: number, -- width of the player's bar
	speed: number, -- the fish's top speed, units a tick
	calm: number, -- ticks between the fish's changes of mind: calm to 2 x calm
	gain: number, -- progress a tick with the fish inside the bar
	loss: number, -- and outside it
}
export type State = {
	params: Params,
	tick: number,
	bar: number, -- left edge
	velocity: number,
	fish: number,
	target: number,
	turnIn: number,
	progress: number,
	inside: boolean,
	seed: number,
	result: string?, -- "Won" or "Lost" once over
}

FishingSim.PARAMS = {
	Common = { bar = 3200, speed = 70, calm = 36, gain = 20, loss = 14 },
	Uncommon = { bar = 3000, speed = 90, calm = 32, gain = 18, loss = 14 },
	Rare = { bar = 2750, speed = 115, calm = 28, gain = 16, loss = 14 },
	Epic = { bar = 2500, speed = 140, calm = 24, gain = 14, loss = 14 },
	Legendary = { bar = 2250, speed = 165, calm = 22, gain = 12, loss = 14 },
	Mythic = { bar = 2050, speed = 190, calm = 20, gain = 10, loss = 14 },
} :: { [string]: Params }

-- Lehmer generator: stays well inside the whole numbers a double holds exactly.
local function nextRandom(state: State, below: number): number
	state.seed = state.seed * 48271 % 2147483647
	return state.seed % below
end

function FishingSim.new(params: Params, seed: number): State
	return {
		params = params,
		tick = 0,
		bar = (FishingSim.WIDTH - params.bar) // 2,
		velocity = 0,
		fish = FishingSim.WIDTH // 2,
		target = FishingSim.WIDTH // 2,
		turnIn = params.calm,
		progress = FishingSim.START,
		inside = true,
		seed = math.clamp(seed, 1, 2147483646),
		result = nil,
	}
end

function FishingSim.step(state: State, held: boolean)
	if state.result then
		return
	end
	local p = state.params
	state.tick += 1

	state.velocity = math.clamp(state.velocity + (if held then ACCEL else -ACCEL), -MAX_SPEED, MAX_SPEED)
	state.bar += state.velocity
	local limit = FishingSim.WIDTH - p.bar
	if state.bar <= 0 or state.bar >= limit then
		state.bar = math.clamp(state.bar, 0, limit)
		state.velocity = 0
	end

	state.turnIn -= 1
	if state.turnIn <= 0 then
		state.target = EDGE + nextRandom(state, FishingSim.WIDTH - 2 * EDGE + 1)
		state.turnIn = p.calm + nextRandom(state, p.calm + 1)
	end
	state.fish += math.clamp(state.target - state.fish, -p.speed, p.speed)

	state.inside = state.fish >= state.bar and state.fish <= state.bar + p.bar
	state.progress += if state.inside then p.gain else -p.loss
	if state.progress >= FishingSim.FULL then
		state.result = "Won"
	elseif state.progress <= 0 or state.tick >= FishingSim.MAX_TICKS then
		state.result = "Lost"
	end
end

-- True for a list the server may replay: whole ticks, rising, inside the game's length (which also bounds its size).
function FishingSim.validFlips(flips: any): boolean
	if type(flips) ~= "table" then
		return false
	end
	local count, last = 0, 0
	for key, tick in flips do
		count += 1
		if key ~= count or type(tick) ~= "number" or tick % 1 ~= 0 or tick <= last or tick > FishingSim.MAX_TICKS then
			return false
		end
		last = tick
	end
	return true
end

-- Plays the whole game. The button starts released and flips just before each listed tick is stepped. Always ends.
function FishingSim.replay(params: Params, seed: number, flips: { number }): (string, number)
	local state = FishingSim.new(params, seed)
	local held, at = false, 1
	while state.result == nil do
		if flips[at] == state.tick + 1 then
			held = not held
			at += 1
		end
		FishingSim.step(state, held)
	end
	return state.result :: string, state.tick
end

return FishingSim
