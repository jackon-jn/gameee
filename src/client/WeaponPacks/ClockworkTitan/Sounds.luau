--!strict
-- Every sound of the Clockwork Titan: a deep swing with a rocket behind it, brass locks and gear teeth, and a heavy
-- strike that ends in steam. Sources and owners are in docs/CREDITS.md.
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local Worn = require(script.Parent.Worn)

type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

-- id, volume, lowest and highest pitch, where it ends and starts (seconds).
local ROLES: { [string]: { { any } } } = {
	clockworktitan_swing = {
		{ "rbxassetid://123204222756944", 1, 0.96, 1.04, 1.2, 0 },
		{ "rbxassetid://80548499912922", 1, 0.96, 1.04, 1.2, 0 },
	},
	clockworktitan_jet = { { "rbxassetid://88397275477275", 1, 0.95, 1.05, 1, 0 } },
	clockworktitan_hit = {
		{ "rbxassetid://96018251153710", 1, 0.96, 1.04, 1, 0 },
		{ "rbxassetid://81199721754541", 1, 0.96, 1.04, 1, 0 },
	},
	clockworktitan_deep = { { "rbxassetid://82583897896393", 1, 0.95, 1.03, 1.6, 0 } },
	clockworktitan_tooth = { { "rbxassetid://136812821144238", 1, 0.97, 1.03, 0.6, 0 } },
	clockworktitan_rise = { { "rbxassetid://112828827236390", 1, 1, 1, 1.6, 0 } },
	clockworktitan_ignite = { { "rbxassetid://9118774614", 1, 1, 1, 1.4, 0 } },
	clockworktitan_drop = { { "rbxassetid://139048208305901", 1, 1, 1, 0.8, 0 } },
	clockworktitan_press = { { "rbxassetid://101000932369918", 1, 1, 1, 2, 0 } },
	clockworktitan_steam = { { "rbxassetid://9125579343", 1, 0.95, 1.05, 1.2, 0 } },
	clockworktitan_debris = { { "rbxassetid://9120379114", 1, 1, 1, 2, 0 } },
}
for role, rows in ROLES do
	(Kit.SOUNDS :: any)[role] = rows
end

local PEAK = 0.12 -- seconds into the swing sound where it is loudest

local Sounds = {}

function Sounds.play(role: string, at: Vector3 | BasePart, volume: number, pitch: number?)
	local sound = Kit.play(role, at, { volume = volume, pitch = pitch or 1 })
	local row = ROLES[role][1]
	if sound then
		-- Every sound ends in a fade, never in a cut.
		local lasts = math.max((row[5] - row[6]) / sound.PlaybackSpeed - 0.1, 0)
		local fade = TweenInfo.new(0.25, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, lasts)
		TweenService:Create(sound, fade, { Volume = 0 }):Play()
	end
end

local function after(wait: number, root: BasePart, role: string, volume: number, pitch: number?)
	task.delay(math.max(wait, 0), function()
		if root.Parent then
			Sounds.play(role, root, volume, pitch)
		end
	end)
end

local voice = {}

function voice.swing(held: Held, step: number, clip: WeaponAnims.Clip, heavy: boolean, speed: number)
	for _, stroke in SlashPath.strokes(clip) do
		local fastest = (stroke.from + stroke.to) / 2 / speed
		after(
			fastest - PEAK,
			held.root,
			"clockworktitan_swing",
			if heavy then 0.6 else 0.45,
			if heavy then 0.86 else 0.95
		)
		after(stroke.from / speed - 0.05, held.root, "clockworktitan_jet", if step == 2 then 0.45 else 0.28)
	end
	after(0.02, held.root, "clockworktitan_tooth", 0.16, 0.85 + 0.08 * step)
end

function voice.hit(at: Vector3, step: number, heavy: boolean, last: boolean)
	Sounds.play("clockworktitan_hit", at, if heavy then 0.6 else 0.5, if heavy then 0.9 else 1)
	Sounds.play("clockworktitan_tooth", at, 0.25, 0.9 + 0.08 * step)
	if heavy or last then
		Sounds.play("clockworktitan_deep", at, 0.6)
	end
end

function voice.reveal(held: Held)
	after(0, held.root, "clockworktitan_rise", 0.5)
	for lock, wait in Worn.LOCKS do
		after(wait, held.root, "clockworktitan_tooth", 0.35, 0.8 + 0.05 * lock)
	end
	after(Worn.LIT, held.root, "clockworktitan_ignite", 0.5)
	after(Worn.LANDED, held.root, "clockworktitan_deep", 0.8)
	after(Worn.LANDED, held.root, "clockworktitan_steam", 0.35)
end

function voice.stow(root: BasePart, away: boolean)
	for lock = 1, 3 do
		after(
			lock * 0.09 - 0.05,
			root,
			"clockworktitan_tooth",
			0.3,
			if away then 1.15 - 0.1 * lock else 0.85 + 0.1 * lock
		)
	end
	if not away then
		after(0.3, root, "clockworktitan_steam", 0.2)
	end
end

function voice.raise(held: Held)
	after(0.03, held.root, "clockworktitan_tooth", 0.35, 0.8)
	after(0.12, held.root, "clockworktitan_tooth", 0.4, 0.95)
end

Sounds.voice = voice
return Sounds
