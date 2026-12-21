--!strict
-- The journal's Stats tab: time played, distance, blades, trips, golems, quest gold, then have / total for each collection
-- and the chapters finished. Plain rows; the server counts everything.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Chapters = require(ReplicatedStorage.Shared.Chapters)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Ui = require(script.Parent.Ui)

local StatsTab = {}

function StatsTab.build(parent: Frame, ctx: Ui.Ctx): Ui.Tab
	local root = Instance.new("Frame")
	root.Name = "Stats"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Visible = false
	root.Parent = parent
	local list = Ui.list(root)
	list.Position = UDim2.fromOffset(12, 10)
	list.Size = UDim2.new(1, -24, 1, -20)
	local empty = Ui.text(root, "The journal is still being opened...", 17, { alignX = Enum.TextXAlignment.Center })
	empty.AnchorPoint = Vector2.new(0.5, 0.5)
	empty.Position = UDim2.fromScale(0.5, 0.5)
	empty.Size = UDim2.new(0.7, 0, 0, 60)

	local function row(order: number, name: string, value: string)
		local line = Instance.new("Frame")
		line.BackgroundColor3 = Ui.PAPER_DARK
		line.BackgroundTransparency = if order % 2 == 0 then 0.55 else 0.8
		line.BorderSizePixel = 0
		line.LayoutOrder = order
		line.Size = UDim2.new(1, -8, 0, 36)
		Theme.corner(line, 3)
		local left = Ui.text(line, name, 17)
		left.Position = UDim2.fromOffset(10, 0)
		left.Size = UDim2.new(0.6, -10, 1, 0)
		local right = Ui.text(line, value, 17, { bold = true, alignX = Enum.TextXAlignment.Right })
		right.Position = UDim2.fromScale(0.6, 0)
		right.Size = UDim2.new(0.4, -10, 1, 0)
		line.Parent = list
	end

	local function refresh(d: Ui.Data?)
		for _, child in list:GetChildren() do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end
		empty.Visible = d == nil
		if not d then
			return
		end
		local s = d.stats
		local minutes = math.floor((s.playtime or 0) / 60)
		local order = 0
		local function add(name: string, value: string)
			order += 1
			row(order, name, value)
		end
		add("Time played", `{minutes // 60} h {minutes % 60} m`)
		add("Distance walked", `{Ui.thousands(s.walked or 0)} m`)
		add("Blades struck", Ui.thousands(s.forged or 0))
		add("Waystone trips", Ui.thousands(s.travels or 0))
		add("Golems felled", Ui.thousands(s.golems or 0))
		add("Quest gold earned", `{Ui.thousands(s.questGold or 0)} gold`)
		for _, c in d.collections do
			add(c.name, `{c.have} / {c.total}`)
		end
		local _, counts = ctx.chapters()
		local finished = 0
		for i, chapter in Chapters.LIST do
			if counts[i] >= chapter.need then
				finished += 1
			end
		end
		add("Chapters finished", `{finished} / {#Chapters.LIST}`)
	end
	refresh(nil)

	return { root = root, update = refresh }
end

return StatsTab
