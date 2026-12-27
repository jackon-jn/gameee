--!strict
-- Personal loot, client half (docs/MVP-SPEC.md "Personal loot"): draws each of the local player's own drops as a
-- thin glow pillar with a turning gem, and asks the server for it once the character walks within reach (after the
-- pillar has stood a moment, so it is seen). A taken drop plays a chime and shows one toast with all it held. Only
-- the owner is ever told about a drop, so no one else sees it. Nothing is replicated.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local C = require(ReplicatedStorage.Shared.WorldEventConfig)
local GlowConfig = require(ReplicatedStorage.Shared.GlowConfig)
local Items = require(ReplicatedStorage.Shared.Items)
local Net = require(ReplicatedStorage.Shared.Net)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)
local Banners = require(script.Parent.Banners)

local LOOK = GlowConfig.LOOT
local ASK_EVERY = 0.6 -- seconds between asks for one drop
local SPIN_RANGE = 250 -- studs: gems farther away stand still

type Shown = { at: Vector3, label: string, pillar: Part, gem: Part, askAt: number, warned: boolean }

-- The Bag picture of what a label names: the server writes labels from the items' own names.
local pictureOf: { [string]: string } = { gold = "Gold" }
for id, item in Items do
	pictureOf[item.name] = id
end

local player = Players.LocalPlayer
local shown: { [string]: Shown } = {}

local function part(parent: Instance, size: Vector3, color: Color3, transparency: number): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = size
	p.Transparency = transparency
	p.Parent = parent
	return p
end

local Loot = {}

function Loot.start()
	local folder = Instance.new("Folder")
	folder.Name = "PersonalLoot"
	folder.Parent = workspace

	Net.onClient("Loot.Show", function(id: string, at: Vector3, label: string, rarity: string)
		if shown[id] then
			return
		end
		local color = (LOOK :: any)[rarity] or LOOK.gold
		local pillar = part(folder, Vector3.new(LOOK.width, LOOK.height, LOOK.width), color, LOOK.transparency)
		pillar.CFrame = CFrame.new(at + Vector3.new(0, LOOK.height / 2, 0))
		local gem = part(folder, Vector3.new(1.4, 1.4, 1.4), color, 0)
		gem.CFrame = CFrame.new(at + Vector3.new(0, 2.5, 0))
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = color, 12, 1.2
		light.Parent = gem
		local askAt = os.clock() + C.SHOW_BEFORE_TAKE
		shown[id] = { at = at, label = label, pillar = pillar, gem = gem, askAt = askAt, warned = false }
	end)

	Net.onClient("Loot.Taken", function(id: string, paid: boolean)
		local s = shown[id]
		if not s then
			return
		end
		if paid then
			s.pillar:Destroy()
			s.gem:Destroy()
			shown[id] = nil
			Sounds.play("Reveal", nil, 0.6)
			-- "35 gold", "2 x Wolf Pelt" and "Wolf Pelt" count up in one toast; a list of several goods stays as it is
			local many, name = string.match(s.label, "^(%d+) x?%s*(.+)$")
			if string.find(s.label, ",", 1, true) then
				Banners.toast(`+ {s.label}`, nil, Theme.GOLD)
			else
				local goods = name or s.label
				Banners.gain(goods, tonumber(many) or 1, nil, Theme.GOLD, pictureOf[goods])
			end
		elseif not s.warned then
			s.warned = true
			Banners.toast("Your bag is full", "Make room and walk back to it", Theme.EMBER)
		end
	end)

	local nextCheck = 0
	RunService.Heartbeat:Connect(function()
		if next(shown) == nil then
			return
		end
		local now = os.clock()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local spin = CFrame.Angles(0, now * 1.6, 0)
		for _, s in shown do
			if (s.at - root.Position).Magnitude < SPIN_RANGE then
				s.gem.CFrame = CFrame.new(s.at + Vector3.new(0, 2.5 + math.sin(now * 2) * 0.4, 0)) * spin
			end
		end
		if now < nextCheck then
			return
		end
		nextCheck = now + 0.2
		for id, s in shown do
			if now >= s.askAt and (s.at - root.Position).Magnitude <= C.TAKE_RANGE - 1 then
				s.askAt = now + ASK_EVERY
				Net.fireServer("Loot.Take", id)
			end
		end
	end)
end

return Loot
