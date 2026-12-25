--!strict
-- The great vase of the fifth blow: its plates rise round a foe with open gaps, gold runs up the gaps and closes it, it
-- bursts, the plates stop in the air, and gold pulls every one of them through the foe into the axe.
local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local Shards = require(script.Parent.Shards)
local Shapes = require(script.Parent.Shapes)
local ViewAngle = require(Client.ViewAngle)
local Wave = require(script.Parent.Wave)

local TALL = 6 -- studs, height of the piece
local RISES = 0.4 -- seconds until the last plate stands
local CLOSES = 0.3 -- seconds before the burst the gaps begin to close
local STOPS = 0.2 -- seconds after the burst the plates hang still

local Vase = { TALL = TALL, HOME = 0.62 }

local plates: { string } = {}
local seams: { string } = {}
for name in Shapes do
	if string.sub(name, 1, 5) == "Plate" then
		table.insert(plates, name)
	elseif string.sub(name, 1, 4) == "Seam" then
		table.insert(seams, name)
	end
end
table.sort(plates)
table.sort(seams)
Vase.plates, Vase.seams = plates, seams

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- `frame` turned so that the front half of the vase looks along its LookVector.
function Vase.facing(frame: CFrame): CFrame
	local one = Shapes.Plate02F
	return if one and one.middle.Z > 0 then frame * CFrame.Angles(0, math.pi, 0) else frame
end

export type Build = {
	frame: CFrame, -- on the ground under the foe
	size: number, -- times the piece
	burst: number, -- seconds from now
	beats: { number }, -- seconds from now at which it shudders
	from: () -> Vector3, -- the head of the axe
	full: boolean, -- with its gold, or only every other plate (for a second and a third foe)
}

function Vase.build(b: Build)
	local size, burst = b.size, b.burst
	local frame = Vase.facing(b.frame)
	local heart = b.frame * Vector3.new(0, 0.45 * TALL * size, 0)
	local start = b.from()
	local function shudder(age: number): number
		local most = 0
		for _, beat in b.beats do
			if age > beat then
				most = math.max(most, 1 - (age - beat) / 0.18)
			end
		end
		return math.max(most, (age - burst + 0.12) / 0.12) -- and it trembles right before it bursts
	end
	for i, name in plates do
		if not b.full and i % 2 == 0 then
			continue
		end
		local middle = Shards.middle(name)
		local out = (middle * Vector3.new(1, 0, 1)).Unit
		local wait = 0.02 + 0.24 * middle.Y / TALL
		local spin = Shards.turned()
		local angle = i * 2.4
		-- where it hangs after the burst: round the foe, never far, so that all of it stays in the picture
		local far = 1.5 + 1.1 * ((i * 7) % 5) / 5
		local thread: Part? = nil
		local home = 0.03 * (i % 6) + STOPS + 0.06
		local life = burst + math.min(home + 0.26, Vase.HOME)
		Shards.show(name, wait, life - wait, function(part, since)
			local age = since + wait
			local up = Shards.spring(since / (RISES - 0.12))
			local open = 1 - smooth((age - burst + CLOSES) / (CLOSES - 0.08))
			local shake = shudder(age) * 0.07 * size
			local flat = middle * size
			local seat = frame * CFrame.new(flat + out * (0.55 * open * size))
			local scale = 0.35 + 0.65 * math.min(up, 1)
			local at: CFrame
			if age < burst then
				-- out of the broken head, low round the foe and up into its place
				local low = frame
					* CFrame.Angles(0, 1.6 * (1 - up), 0)
					* CFrame.new(flat * Vector3.new(1.25, 0.1, 1.25) + Vector3.yAxis * 0.4)
				local k = math.min(up, 1)
				local pos = start:Lerp(low.Position, math.min(k * 2, 1)):Lerp(seat.Position, k * k)
				at = seat.Rotation:Lerp(seat.Rotation * spin, math.max(1 - up, 0)) + pos
				at += Vector3.new(math.sin(age * 91 + i), 0, math.cos(age * 83 + i)) * shake
			else
				local blown = age - burst
				local gone = 1 - (1 - math.min(blown / STOPS, 1)) ^ 3
				local swing = frame:VectorToWorldSpace(out)
				local hang = frame * (flat * Vector3.new(1, 0.9, 1)) + swing * (far * size * gone)
				hang += Vector3.yAxis * (0.7 * math.sin(angle) * gone)
				local turn = seat.Rotation:Lerp(seat.Rotation * spin, 0.45 * gone + 0.25 * blown)
				local back = math.clamp((age - burst - home) / (life - burst - home), 0, 1) ^ 1.7
				local to = b.from()
				-- first into the foe, then out of it to the axe
				local way = hang:Lerp(heart, back):Lerp(heart:Lerp(to, back), back)
				at = turn + way
				scale = 1 - 0.82 * back
				if back > 0 and not thread and i % 2 == 1 then
					local line = Kit.trail(way, Shards.GOLD, 0.5, 0.2)
					thread = line
					task.delay(life - age, Kit.dropTrail, line)
				elseif thread then
					thread.CFrame = CFrame.new(way)
				end
			end
			part.Size = Shapes[name].size * (size * scale)
			part.CFrame = at
			local near = (at.Position - workspace.CurrentCamera.CFrame.Position).Magnitude
			part.LocalTransparencyModifier = if near < (if ViewAngle.first() then 3.4 else 2) then 1 else 0
			Shards.glow(part, if age < burst then 0.25 + 1.1 * (1 - open) else math.max(1.6 - 2 * (age - burst), 0.7))
		end)
	end
	if not b.full then
		return
	end
	for _, name in seams do
		local band = (tonumber(string.sub(name, 5, 5)) or 1) - 1
		local wait = 0.3 + 0.1 * band
		Shards.show(name, wait, burst - wait, function(part, since)
			local age = since + wait
			local k = smooth(since / 0.16)
			local shake = shudder(age) * 0.05 * size
			-- each band grows up from its own foot
			local foot = band * TALL / 5
			local grown = CFrame.new(0, foot * size * (1 - k), 0)
			Shards.put(
				part,
				frame * grown + Vector3.xAxis * (math.sin(age * 97) * shake),
				size * 1.01,
				size * k,
				size * 1.01
			)
			Shards.glow(part, 1.5 + 1.6 * math.max(1 - since / 0.3, 0) + 2.4 * smooth((age - burst + 0.25) / 0.25))
		end)
	end
	-- three streams of gold carry the plates home
	for i = 1, 3 do
		local turn = i * 2.09
		local wait = burst + STOPS
		Wave.stream(wait, Vase.HOME - STOPS, 2, function(u, age)
			local k = math.clamp(age / 0.3 - 0.7 * (1 - u), 0, 1)
			local ring = b.frame * Vector3.new(math.cos(turn) * 3 * size, 1.2 + i, math.sin(turn) * 3 * size)
			local at = ring:Lerp(heart, k):Lerp(heart:Lerp(b.from(), k), k)
			local thin = math.clamp((Vase.HOME - STOPS - age) / 0.12, 0, 1)
			return at, 0.26 * size * math.sin(math.clamp(u, 0, 1) * math.pi) ^ 0.7 * thin
		end)
	end
end

return Vase
