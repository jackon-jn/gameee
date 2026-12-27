--!strict
-- Island shop counters (docs/spec/SYSTEMS.md "PlayerIsland shops"): the owner escrows items out of the inventory into
-- up to six listings, visitors buy at the counter in one server step, and NPC customers buy Food or Potion stock.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local C = require(ReplicatedStorage.Shared.IslandCatalog)
local Items = require(ReplicatedStorage.Shared.Items)
local Net = require(ReplicatedStorage.Shared.Net)
local Inventory = require(script.Parent.Parent.Inventory)
local MemoryBook = require(script.Parent.Parent.MemoryBook)

local SHOP = C.SHOP
local NPC_TICK = 5 -- seconds between NPC checks

local Shop = {}

Net.declare("PlayerIsland.ShopView")

local ctx: any

local function whole(n: any, lo: number, hi: number): boolean
	return type(n) == "number" and n == n and n % 1 == 0 and n >= lo and n <= hi
end

local function counterPos(isle: any): Vector3?
	local piece = isle.counter
	local part = piece and piece.model.PrimaryPart
	return if part then part.Position else nil
end

local function nearCounter(player: Player, isle: any): boolean
	local at = counterPos(isle)
	local root = ctx.aliveRoot(player)
	return at ~= nil and root ~= nil and (root.Position - at).Magnitude <= C.NEAR_COUNTER
end

-- `opens` is true when the player asked for the window: a plain refresh never brings back one that they have closed.
local function view(player: Player, ownerId: number, isle: any, opens: boolean?)
	local rows = {}
	for _, row in isle.state.shop do
		table.insert(rows, { row.item, row.price, row.amount })
	end
	Net.fire("PlayerIsland.ShopView", player, ownerId, rows, opens == true)
end

-- Keeps only listings that are valid; a saved row never grants more than the escrow it came from.
local function sanitize(rows: any): { any }
	local kept: { any } = {}
	if type(rows) ~= "table" then
		return kept
	end
	for _, row in rows do
		if
			type(row) == "table"
			and type(row.item) == "string"
			and Items[row.item] ~= nil
			and whole(row.price, 1, SHOP.maxPrice)
			and whole(row.amount, 1, SHOP.maxAmount)
			and #kept < SHOP.maxListings
		then
			table.insert(kept, { item = row.item, price = row.price, amount = row.amount })
		end
	end
	return kept
end

-- Gives the stock back to the owner. Rows the inventory cannot take stay listed; true when none are left.
function Shop.release(isle: any): boolean
	local left = {}
	for _, row in isle.state.shop do
		if not Inventory.add(isle.owner, row.item, row.amount) then
			table.insert(left, row)
		end
	end
	isle.state.shop = left
	return #left == 0
end

-- Called when the counter piece exists (placed or rebuilt): clean the saved listings, add the browse prompt.
function Shop.attach(isle: any)
	isle.state.shop = sanitize(isle.state.shop)
	isle.shop = { nextAt = os.clock() + C.NPC.period * (0.7 + 0.6 * math.random()), sales = {} }
	local part = isle.counter.model.PrimaryPart
	part:SetAttribute("IslandShop", isle.owner.UserId)
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.ActionText = "Browse shop"
	prompt.ObjectText = isle.owner.DisplayName .. "'s shop"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	prompt.Triggered:Connect(function(player)
		if isle.counter and nearCounter(player, isle) then
			view(player, isle.owner.UserId, isle, true)
		end
	end)
end

-- Settles stock left in a shop that has no counter (the counter piece was dropped while rebuilding).
function Shop.settle(isle: any)
	if isle.counter == nil and #isle.state.shop > 0 then
		isle.state.shop = sanitize(isle.state.shop)
		Shop.release(isle)
	end
end

local function onList(player: Player, item: string, price: number, amount: number)
	local isle = ctx.isleOf(player.UserId)
	if not isle or not isle.counter or not nearCounter(player, isle) then
		return ctx.say(player, false, "Stand at your shop counter first")
	end
	local rows = isle.state.shop
	local merge: any = nil
	for _, row in rows do
		if row.item == item and row.price == price then
			merge = row
		end
	end
	if merge then
		if merge.amount + amount > SHOP.maxAmount then
			return ctx.say(player, false, "That listing is full")
		end
	elseif #rows >= SHOP.maxListings then
		return ctx.say(player, false, `A shop holds {SHOP.maxListings} listings`)
	end
	if Inventory.locked(player, item) then
		return ctx.say(player, false, "That item is locked in your bag")
	end
	if not Inventory.remove(player, item, amount) then
		return ctx.say(player, false, "You do not have that many")
	end
	if merge then
		merge.amount += amount
	else
		table.insert(rows, { item = item, price = price, amount = amount })
	end
	ctx.say(player, true, `Listed {amount} {Items[item].name}`)
	view(player, player.UserId, isle)
end

local function onUnlist(player: Player, index: number)
	local isle = ctx.isleOf(player.UserId)
	if not isle or not isle.counter or not nearCounter(player, isle) then
		return ctx.say(player, false, "Stand at your shop counter first")
	end
	local row = isle.state.shop[index]
	if not row then
		return ctx.say(player, false, "No such listing")
	end
	if not Inventory.add(player, row.item, row.amount) then
		return ctx.say(player, false, "Your inventory cannot hold that stack")
	end
	table.remove(isle.state.shop, index)
	ctx.say(player, true, `Took back {row.amount} {Items[row.item].name}`)
	view(player, player.UserId, isle)
end

local function onBuy(player: Player, ownerId: number, index: number, amount: number, item: string, price: number)
	local isle = ctx.isleOf(ownerId)
	if not isle or not isle.counter or isle.owner == player or not nearCounter(player, isle) then
		return ctx.say(player, false, "That shop is not available")
	end
	local row = isle.state.shop[index]
	-- The buyer names what they saw: a stale window must never buy a different row at a different price.
	if not row or row.item ~= item or row.price ~= price then
		view(player, ownerId, isle)
		return ctx.say(player, false, "That listing changed")
	end
	if row.amount < amount then
		return ctx.say(player, false, "Not enough stock")
	end
	local total = row.price * amount
	if Inventory.gold(player) < total then
		return ctx.say(player, false, "Not enough gold")
	end
	-- Item first (it can fail on a full stack), then the gold both ways; any failure undoes the earlier steps.
	if not Inventory.add(player, row.item, amount) then
		return ctx.say(player, false, "Your inventory cannot hold that many")
	end
	if not Inventory.spendGold(player, total) then
		Inventory.remove(player, row.item, amount)
		return ctx.say(player, false, "Not enough gold")
	end
	if not Inventory.addGold(isle.owner, total) then
		Inventory.addGold(player, total)
		Inventory.remove(player, row.item, amount)
		return ctx.say(player, false, "The seller cannot be paid right now")
	end
	MemoryBook.record(isle.owner, "shop:first", "Someone bought from your counter.")
	row.amount -= amount
	if row.amount <= 0 then
		table.remove(isle.state.shop, index)
	end
	ctx.say(player, true, `Bought {amount} {Items[row.item].name} for {total}`)
	ctx.say(isle.owner, true, `{player.DisplayName} bought {amount} {Items[row.item].name} (+{total} gold)`)
	view(player, ownerId, isle)
end

-- A small figure walks up to the counter and leaves; purely visual, the sale is already settled.
local function walkCustomer(isle: any)
	local at = counterPos(isle)
	local part = isle.counter and isle.counter.model.PrimaryPart
	if not at or not part then
		return
	end
	local ground = isle.origin.Y + 2
	local front = part.CFrame.LookVector
	local from = Vector3.new(at.X, ground, at.Z) + front * 30
	local to = Vector3.new(at.X, ground, at.Z) + front * 6
	local body = Instance.new("Part")
	body.Name = "Customer"
	body.Size = Vector3.new(2, 4, 1)
	body.Color = Color3.fromRGB(110 + math.random(0, 100), 90 + math.random(0, 100), 90 + math.random(0, 100))
	body.Material = Enum.Material.Fabric
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false
	body.CFrame = CFrame.lookAt(from, to)
	local head = Instance.new("Part")
	head.Shape = Enum.PartType.Ball
	head.Size = Vector3.new(1.6, 1.6, 1.6)
	head.Color = Color3.fromRGB(226, 190, 150)
	head.CanCollide = false
	head.CanQuery = false
	head.Massless = true
	head.CFrame = body.CFrame * CFrame.new(0, 2.8, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = body
	weld.Part1 = head
	head.Parent = body
	weld.Parent = body
	body.Parent = isle.folder
	task.spawn(function()
		local look = CFrame.lookAt(to, to + front * -1)
		TweenService:Create(body, TweenInfo.new(5, Enum.EasingStyle.Sine), { CFrame = look }):Play()
		task.wait(8)
		TweenService
			:Create(body, TweenInfo.new(5, Enum.EasingStyle.Sine), { CFrame = CFrame.lookAt(from, from + front) })
			:Play()
		task.wait(5.5)
		body:Destroy()
	end)
end

local function npcSale(isle: any)
	local now = os.clock()
	local state = isle.shop
	state.nextAt = now + C.NPC.period * (0.7 + 0.6 * math.random())
	local sales = {}
	for _, at in state.sales do
		if now - at < 3600 then
			table.insert(sales, at)
		end
	end
	state.sales = sales
	if #sales >= C.NPC.maxPerHour then
		return
	end
	local options = {}
	for i, row in isle.state.shop do
		local item = Items[row.item]
		if
			C.NPC.kinds[item.kind]
			and row.amount > 0
			and math.min(row.price, math.floor(item.sell * C.NPC.markup)) >= 1
		then
			table.insert(options, i)
		end
	end
	if #options == 0 then
		return
	end
	local row = isle.state.shop[options[math.random(#options)]]
	local price = math.min(row.price, math.floor(Items[row.item].sell * C.NPC.markup))
	if not Inventory.addGold(isle.owner, price) then
		return
	end
	MemoryBook.record(isle.owner, "shop:first", "Someone bought from your counter.")
	row.amount -= 1
	if row.amount <= 0 then
		table.remove(isle.state.shop, table.find(isle.state.shop, row))
	end
	table.insert(sales, now)
	ctx.say(isle.owner, true, `A visitor bought {Items[row.item].name} for {price} gold`)
	walkCustomer(isle)
end

function Shop.start(context: any)
	ctx = context

	Net.on("PlayerIsland.Shop", {
		check = function(_, userId: any)
			return whole(userId, 1, 2 ^ 53)
		end,
		perSecond = 4,
	}, function(player: Player, userId: number)
		local isle = ctx.isleOf(userId)
		if isle and isle.counter and nearCounter(player, isle) then
			view(player, userId, isle, true)
		end
	end)

	Net.on("PlayerIsland.ShopList", {
		check = function(_, item: any, price: any, amount: any)
			return type(item) == "string"
				and Items[item] ~= nil
				and Items[item].kind ~= "Gear" -- body gear is found, never sold
				and whole(price, 1, SHOP.maxPrice)
				and whole(amount, 1, SHOP.maxAmount)
		end,
		perSecond = 3,
	}, onList)

	Net.on("PlayerIsland.ShopUnlist", {
		check = function(_, index: any)
			return whole(index, 1, SHOP.maxListings)
		end,
		perSecond = 3,
	}, onUnlist)

	Net.on("PlayerIsland.ShopBuy", {
		check = function(_, ownerId: any, index: any, amount: any, item: any, price: any)
			return whole(ownerId, 1, 2 ^ 53)
				and whole(index, 1, SHOP.maxListings)
				and whole(amount, 1, SHOP.maxAmount)
				and type(item) == "string"
				and whole(price, 1, SHOP.maxPrice)
		end,
		perSecond = 3,
	}, onBuy)

	task.spawn(function()
		while true do
			task.wait(NPC_TICK)
			for _, isle in ctx.all() do
				if isle.counter and isle.shop and os.clock() >= isle.shop.nextAt and isle.owner.Parent == Players then
					npcSale(isle)
				end
			end
		end
	end)
end

return Shop
