--!strict
-- What the Fate Cards sound like: a crisp card, the air it cuts and paper that snaps. The last card is drawn with a
-- rising breath, falls with a deep one, and lands like a door of stone. Volumes even out loudness measured in Studio.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)

local Voice = {}

-- id, volume, pitch from, to, end (s), skip (s)
Kit.SOUNDS.fatecards_flick = { -- a card leaves the fingers
	{ 137201903965319, 0.3, 0.97, 1.05, 0.46, 0 },
	{ 4839809962, 0.5, 0.96, 1.04, 0.4, 0.12 },
	{ 86421556030596, 0.55, 0.97, 1.05, 0.4, 0.12 },
}
Kit.SOUNDS.fatecards_air = { -- the air it cuts, loudest 0.1 s in
	{ 121196317531915, 0.22, 1.02, 1.08, 0.5, 0.1 },
	{ 81539192980480, 0.26, 0.98, 1.05, 0.45, 0 },
	{ 92333163118441, 0.3, 0.97, 1.04, 0.4, 0 },
}
Kit.SOUNDS.fatecards_deep = { { 134066185188186, 0.59, 0.97, 1.03, 0.68, 0 } } -- a heavy throw, loudest 0.23 s in
Kit.SOUNDS.fatecards_snap = { -- the card cracks
	{ 9114348888, 0.66, 0.98, 1.08, 0.25, 0 },
	{ 133749572213659, 0.53, 0.9, 1, 0.2, 0 },
}
Kit.SOUNDS.fatecards_body = { { 123695335665027, 0.4, 0.97, 1.04, 0.6, 0 } }
Kit.SOUNDS.fatecards_weight = { { 8646897783, 0.27, 0.86, 0.92, 0.5, 0 } }
Kit.SOUNDS.fatecards_nail = { { 9118613699, 0.15, 1.15, 1.3, 0.35, 0.08 } }
Kit.SOUNDS.fatecards_rise = { { 114016311047001, 0.32, 0.98, 1, 2, 0.1 } } -- the last card is drawn, loudest 0.7 s in
Kit.SOUNDS.fatecards_slam = { { 93530870983093, 0.28, 0.96, 1, 2.6, 0 } }
Kit.SOUNDS.fatecards_stone = { { 9118613699, 0.34, 0.86, 0.92, 2.1, 0.08 } }
Kit.SOUNDS.fatecards_ring = { { 110965964467275, 0.23, 0.92, 0.96, 1.8, 0 } } -- the leaf glitters down after it
Kit.SOUNDS.fatecards_deck = { { 128706455708345, 2.6, 0.97, 1.05, 0.48, 0 } }
Kit.SOUNDS.fatecards_page = {
	{ 97759787345448, 0.53, 0.97, 1.05, 0.7, 0.2 },
	{ 128266063262896, 0.95, 0.98, 1.05, 0.9, 0.25 },
}

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

-- Plays `sound` in `wait` seconds; with `stop` it fades out at that second from now.
local function after(
	wait: number,
	at: BasePart | Vector3,
	sound: string,
	volume: number?,
	pitch: number?,
	stop: number?
)
	task.delay(math.max(wait, 0), function()
		if typeof(at) == "Instance" and not at.Parent then
			return
		end
		local made = Kit.play(sound, at, { volume = volume or 1, pitch = pitch or 1 })
		if made and stop then
			task.delay(math.max(stop - wait - 0.09, 0), function()
				TweenService:Create(made, TweenInfo.new(0.09), { Volume = 0 }):Play()
			end)
		end
	end)
end

function Voice.swing(held: Held, step: number, clip: WeaponAnims.Clip, _heavy: boolean, speed: number)
	local stroke = SlashPath.strokes(clip)[1]
	local fastest = if stroke then (stroke.from + stroke.to) / 2 / speed else 0.2
	local pitch = 1 + (step - 1) * 0.015
	after(fastest - 0.02, held.root, "fatecards_flick", 1, pitch)
	if step == 3 or step == 5 then
		after(fastest - 0.2, held.root, "fatecards_deep", 1, if step == 5 then 0.92 else 1)
	else
		after(fastest - 0.08, held.root, "fatecards_air", if step == 6 then 0.7 else 1, pitch)
	end
	after(fastest + 0.12 / speed, held.root, "fatecards_page", 0.45, 1.1) -- the book turns a page
end

local lastHit = 0

function Voice.hit(at: Vector3, step: number, heavy: boolean, _last: boolean)
	if step == 6 then
		return -- sounds in `storm`
	end
	local now = os.clock()
	local also = now - lastHit < 0.05 -- one card through several bodies: the thumps would add up and clip
	lastHit = now
	after(0, at, "fatecards_body", if also then 0.4 else 0.9, if heavy then 0.92 else 1.05)
	after(0.1, at, "fatecards_snap", if also then 0.4 else 0.9)
	if heavy and not also then
		after(0, at, "fatecards_weight")
	end
end

function Voice.nail(at: Vector3)
	Kit.play("fatecards_nail", at, {})
	Kit.play("fatecards_snap", at, { volume = 0.5 })
end

-- The last card is drawn over `at`: its face shows at 0.66 s, it falls from 0.88 s and lands at 1.1 s.
function Voice.storm(at: Vector3)
	after(0, at, "fatecards_deck", 0.8)
	after(0, at, "fatecards_rise", 1, 1, 0.98)
	after(0.68, at, "fatecards_deep", 1.3, 0.8, 1.1)
end

function Voice.slam(at: Vector3)
	Kit.play("fatecards_slam", at, {})
	Kit.play("fatecards_stone", at, {})
	Kit.play("fatecards_weight", at, { volume = 0.42, pitch = 0.85 })
	after(0.13, at, "fatecards_snap", 1, 0.85)
	after(0.16, at, "fatecards_ring")
end

function Voice.struck(at: Vector3, kind: string)
	if kind == "guardBreak" then
		Kit.play("fatecards_weight", at, {})
		Kit.play("fatecards_snap", at, { volume = 1.3, pitch = 0.85 })
		after(0.05, at, "fatecards_deck")
		return
	end
	Kit.play("fatecards_snap", at, { volume = 1.1 })
	if kind == "parry" then
		-- the whole hand snaps shut on the blow, with a deep pulse under it
		Kit.play("fatecards_weight", at, { volume = 1.2, pitch = 0.75 })
		after(0.04, at, "fatecards_snap", 1.2, 0.8)
		Kit.play("fatecards_ring", at, { volume = 0.8, pitch = 1.05 })
	else
		Kit.play("fatecards_body", at, { volume = 0.8, pitch = 1.1 })
	end
end

-- Off the back, or closed and hung there again.
function Voice.stow(root: BasePart, away: boolean)
	after(0, root, "fatecards_page", if away then 0.8 else 1, if away then 0.9 else 1)
	if away then
		after(0.3, root, "fatecards_snap", 0.6, 0.8)
	end
end

function Voice.reveal(held: Held)
	after(0, held.root, "fatecards_rise", 0.75, 1.2, 0.95) -- grows until the deck streams
	after(0.34, held.root, "fatecards_flick", 0.9)
	after(0.45, held.root, "fatecards_deck", 0.65, 1.1)
	after(0.66, held.root, "fatecards_deck", 0.65, 1.2)
	after(0.97, held.root, "fatecards_body", 0.55, 0.9) -- the hands strike the book
	after(1.1, held.root, "fatecards_page", 0.6, 0.95)
	after(1.2, held.root, "fatecards_weight", 0.5)
	after(1.22, held.root, "fatecards_ring", 0.9, 1.1)
end

function Voice.raise(held: Held)
	after(0, held.root, "fatecards_deck", 0.7, 1.25)
	after(0.05, held.root, "fatecards_flick", 0.6)
end

return Voice
