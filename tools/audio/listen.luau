--!strict
-- The listening window: paste this whole file into Studio's command bar (Edit mode). One click plays a sound at about its
-- game volume, another stops it. "*" marks the current pick
-- (for footsteps: the picks of PR #220, not merged yet). The X removes everything it made.
local CoreGui = game:GetService("CoreGui")

local NAME = "AudioListen"
-- { category, volume, { { id, title, picked } } }
local LIST: { { any } } = {
	{
		"Music: capital day",
		0.3,
		{
			{ 138946861322309, "Royal Gardens at Sunset", true },
			{ 73528937493115, "Celtic harp — Silver Meadow", false },
			{ 130287472031906, "Crown and Country", false },
		},
	},
	{
		"Music: capital night",
		0.3,
		{
			{ 121043273864795, "Nocturne Movement (Solo Strings Version)", true },
			{ 1838577407, "Moonlight Sonata (Solo Piano)", false },
			{ 117241753910639, "星の回廊 - Corridor of Stars", false },
		},
	},
	{
		"Music: forest and meadow",
		0.3,
		{
			{ 91529000620312, "Queen of the Luminous Woodのコピー", true },
			{ 1838199820, "Silent Valley - Alternative Version", false },
			{ 118810872212021, "Rolling Fields", false },
		},
	},
	{
		"Music: boss",
		0.5,
		{
			{ 1836964211, "Into Battle", true },
			{ 1843019392, "Daedalus (No Choir Version)", false },
			{ 1838608750, "Fight For Freedom (No Choir)", false },
		},
	},
	{
		"Music: eclipse",
		0.45,
		{
			{ 1844859347, "Holy Mission", true },
			{ 1840488311, "Monks Of The Temple", false },
			{ 104109598137117, "Dark Gothic Choir", false },
		},
	},
	{
		"Music: Noctis",
		0.35,
		{
			{ 1846795485, "Ruins Of Trust A", true },
			{ 1836285546, "Roof Of The World", false },
			{ 9042165354, "Shimmering at Dawn (c)", false },
		},
	},
	{
		"Music: tavern",
		0.5,
		{
			{ 80194136724318, "Medieval Folk Tavern Ambient Melody", true },
			{ 117317104791371, "The Bard Who Never Left the Tavern", false },
			{ 95631966166002, "Village Jig", false },
		},
	},
	{
		"Bell",
		1,
		{
			{ 9118150178, "Resonating Church Bells 1 (SFX)", true },
			{ 9113804573, "Church Bell Tolling 2 (SFX)", false },
			{ 9113803396, "Church Bells 3 (SFX)", false },
			{ 9113804189, "Church Bell Single Hits Double At Head 3 (SFX)", true },
		},
	},
	{
		"Harp chord",
		2.5,
		{
			{ 1840525342, "Harp Glissando (A)", true },
			{ 1840525370, "Harp Glissando (C)", false },
			{ 1842282396, "Harp Glissando 2", false },
		},
	},
	{
		"Crystal",
		1,
		{
			{ 9119447936, "Sparkle Bell Tree Wind Chimes 1 (SFX)", true },
			{ 9116420641, "Magic Tone Tonal Shimmer Shaking Rattle 2 (SFX)", false },
			{ 9120750794, "Wind Chimes 1 (SFX)", false },
		},
	},
	{
		"Waystone hum",
		0.25,
		{
			{ 9126203855, "Wave Tone Constant Clean Hum Random Pitch Be (SFX)", true },
			{ 9125604425, "Heavenly Presence High Frequency Feedback St (SFX)", false },
		},
	},
	{
		"Warp",
		1,
		{
			{ 9125647212, "Magic Whooshes Pass Bys Metallic Shimmering  (SFX)", true },
			{ 9125645227, "Magic Whooshes Growly Magic Whooshes Airy Gu (SFX)", false },
			{ 9113082700, "Airy Whoosh Blast 17 (SFX)", false },
		},
	},
	{
		"Morning birds",
		0.4,
		{
			{ 9116970949, "Morning Forest Birds 6 (SFX)", true },
			{ 9116970599, "Morning Forest Birds 8 (SFX)", false },
			{ 9119383684, "Sonoma Morning Birds California Chirping 2 (SFX)", false },
		},
	},
	{
		"Night crickets",
		1,
		{
			{ 9112764891, "Crickets Night 3 (SFX)", true },
			{ 9112765178, "Crickets Night 3 (SFX)", false },
			{ 9112764573, "Crickets Night 3 (SFX)", false },
		},
	},
	{
		"Fireplace",
		0.6,
		{
			{ 9112780462, "Fireplace Constant Burning Flame 4 (SFX)", true },
			{ 9112780193, "Fireplace Constant Burning Flame 1 (SFX)", false },
			{ 9112780438, "Fireplace Constant Burning Flame 2 (SFX)", false },
		},
	},
	{
		"Rain",
		0.35,
		{
			{ 9112794090, "Heavy Rain 4 (SFX)", true },
			{ 9112793875, "Heavy Rain 3 (SFX)", false },
			{ 9112853563, "Rain Heavy Rainfall Grass Wooden Roof 2 (SFX)", false },
		},
	},
	{
		"Market",
		0.35,
		{
			{ 9112766543, "Crowd Outdoor 3 (SFX)", true },
			{ 9112766533, "Crowd Outdoor 2 (SFX)", false },
			{ 9114012278, "Crowd Murmur 2 (SFX)", false },
		},
	},
	{
		"Fountain",
		0.5,
		{
			{ 9120557693, "Water Fountain 2 (SFX)", true },
			{ 9120557315, "Water Fountain 2 (SFX)", false },
			{ 9120557577, "Water Fountain 2 (SFX)", false },
		},
	},
	{
		"Stream",
		0.4,
		{
			{ 9120606601, "Water Stream 3 (SFX)", true },
			{ 9120606523, "Water Stream 1 (SFX)", false },
			{ 9119647415, "Stream Splatter 2 (SFX)", false },
		},
	},
	{
		"Waterfall",
		0.5,
		{
			{ 9116496581, "Medium Size Waterfall 2 (SFX)", true },
			{ 9120551109, "Waterfall Heavy Flow 2 (SFX)", false },
			{ 9120549564, "Waterfall Background Water Roar 1 (SFX)", false },
		},
	},
	{
		"Coast",
		0.5,
		{
			{ 9125394114, "Big Surf Ocean Wave Impact Some Foam Sizzle  (SFX)", true },
			{ 9119677305, "Surf Ocean Wave Impact On Zuma Beach 4 (SFX)", false },
			{ 9112870863, "Seagulls And Crows 1 (SFX)", false },
		},
	},
	{
		"Noctis wind",
		0.3,
		{
			{ 9114625552, "Gods Wind Spooky Eerie 3 (SFX)", true },
			{ 9114625745, "Gods Wind Spooky Eerie 2 (SFX)", false },
			{ 9113732197, "Cavernous Winds Empty Eerie Gusts Tonal 2 (SFX)", false },
		},
	},
	{
		"Snow wind",
		0.8,
		{
			{ 9113203961, "Attic Wind Whistley Cold Hollow 2 (SFX)", true },
			{ 9113203785, "Attic Wind Whistley Cold Hollow 1 (SFX)", false },
		},
	},
	{
		"Forge",
		0.4,
		{
			{ 9113447191, "Blacksmith Anvil Hammer Hits 13 (SFX)", true },
			{ 9113445644, "Blacksmith Anvil Hammer Hits 9 (SFX)", false },
			{ 9113445829, "Blacksmith Anvil Hammer Hits 12 (SFX)", false },
		},
	},
	{
		"Thunder",
		0.7,
		{
			{ 9120017047, "Thunder Distant Boom Thud Rapid Hits 5 (SFX)", true },
			{ 9120016256, "Thunder Cracks Big Rumbling Blasts Booming 3 (SFX)", false },
			{ 9119841491, "Synth Thunder Tubular Cracks Rolls 6 (SFX)", false },
		},
	},
	{
		"Page",
		1,
		{
			{ 70390414161353, "ui_page_turn_myth_1 (own work)", true },
			{ 9118835414, "Scrapbook Open And Turn Pages 2 (SFX)", false },
			{ 9118835420, "Scrapbook Open And Turn Pages 3 (SFX)", false },
			{ 9118837475, "Scrapbook Placing On Table Turning Pages 8 (SFX)", false },
		},
	},
	{
		"Quill",
		1,
		{
			{ 117783733322993, "ui_pen_scratch_myth_3 (own work)", true },
			{ 9117277523, "Pencil Scribbling 1 (SFX)", false },
			{ 9117277530, "Pencil Scribbling 3 (SFX)", false },
			{ 9117277300, "Pencil Scribbling 2 (SFX)", false },
		},
	},
	{
		"Footstep grass (stand-in; in PR #220, not merged yet)",
		1,
		{
			{ 9120062862, "stand-in: Tip Toe Of Object Onto Grass 7 (SFX)", true },
			{ 9120062559, "stand-in: Tip Toe Of Object Onto Grass 1 (SFX)", true },
			{ 9120063929, "stand-in: Tip Toe Of Object Onto Grass 22 (SFX)", true },
		},
	},
	{
		"Footstep dirt (stand-in; in PR #220, not merged yet)",
		1,
		{
			{ 9118686853, "stand-in: Rocks Dirt Impacts In Ground 30 (SFX)", true },
			{ 9118686201, "stand-in: Rocks Dirt Impacts In Ground 23 (SFX)", true },
			{ 9118687051, "stand-in: Rocks Dirt Impacts In Ground 34 (SFX)", true },
		},
	},
	{
		"Footstep cobble (in PR #220, not merged yet)",
		1,
		{
			{ 9114523161, "Foot Stomp 1 (SFX)", true },
			{ 9114523351, "Foot Stomp 2 (SFX)", true },
			{ 9114523345, "Foot Stomp 3 (SFX)", true },
		},
	},
	{
		"Footstep wood (stand-in; in PR #220, not merged yet)",
		1,
		{
			{ 9120879234, "stand-in: Wood Grab Muted Thuds 1 (SFX)", true },
			{ 9120880067, "stand-in: Wood Grab Muted Thuds 15 (SFX)", true },
			{ 9120880314, "stand-in: Wood Grab Muted Thuds 17 (SFX)", true },
		},
	},
	{
		"Footstep sand (stand-in; in PR #220, not merged yet)",
		1,
		{
			{ 9118768193, "stand-in: Sand Impacts 5 (SFX)", true },
			{ 9118768256, "stand-in: Sand Impacts 4 (SFX)", false },
			{ 9118767941, "stand-in: Sand Impacts 3 (SFX)", false },
		},
	},
	{
		"Footstep snow (stand-in; in PR #220, not merged yet)",
		1,
		{
			{ 9125965076, "stand-in: Snow Impact Big Hits Semi- Deep Stomping Jum (SFX)", true },
			{ 9125965499, "stand-in: Snow Impact Big Hits Semi- Deep Stomping Jum (SFX)", true },
			{ 9125965296, "stand-in: Snow Impact Big Hits Semi- Deep Stomping Jum (SFX)", true },
		},
	},
	{
		"Footstep water (in PR #220, not merged yet)",
		1,
		{
			{ 9117942768, "Puddle Impact Small Footsteps 1 (SFX)", true },
			{ 9117943083, "Puddle Impact Small Footsteps 3 (SFX)", true },
			{ 9117943121, "Puddle Impact Small Footsteps 2 (SFX)", true },
		},
	},
	{
		"Footstep ruin stone (candidate)",
		1,
		{
			{ 9119039998, "Shale Break 4 (SFX)", false },
			{ 9118691819, "Rocks Movement 1 (SFX)", false },
			{ 9119037874, "Shale Break 15 (SFX)", false },
		},
	},
	{
		"Sword swing (candidate)",
		1,
		{
			{ 9119749044, "Sword Swish 201 (SFX)", false },
			{ 9119749145, "Sword Swish 102 (SFX)", false },
			{ 9119749139, "Sword Swish 301 (SFX)", false },
		},
	},
	{
		"Hit flesh (candidate)",
		1,
		{
			{ 9119748927, "Sword Stab 1 (SFX)", false },
			{ 9119749037, "Sword Stab 2 (SFX)", false },
			{ 9113486315, "Body Hit 15 (SFX)", false },
		},
	},
	{
		"Hit metal (candidate)",
		1,
		{
			{ 9119747138, "Sword Impact 202 (SFX)", false },
			{ 9119747120, "Sword Impact 102 (SFX)", false },
			{ 9119747163, "Sword Impact 302 (SFX)", false },
		},
	},
	{
		"Block (candidate)",
		1,
		{
			{ 9119074309, "Shield Impacts 2 (SFX)", false },
			{ 9119075967, "Shield Impacts 19 (SFX)", false },
			{ 9116690449, "Metal Impacts 6 (SFX)", false },
		},
	},
	{
		"Parry (candidate)",
		1,
		{
			{ 9119072660, "Shield Clang As Hit Metal Sword Hubcap 1 (SFX)", false },
			{ 9119072674, "Shield Clang As Hit Metal Sword Hubcap 2 (SFX)", false },
			{ 9116651255, "Metal Hits 2 (SFX)", false },
		},
	},
	{
		"Windmill loop",
		0.6,
		{
			{ 9120930651, "Wood Movement Slow 1 (SFX)", true },
			{ 9120930641, "Wood Movement Slow 2 (SFX)", false },
			{ 9120930821, "Wood Movement Slow 5 (SFX)", false },
		},
	},
	{
		"Light rain",
		0.6,
		{
			{ 9112852671, "Rain Continuous Drizzle 2 (SFX)", false },
			{ 9112852668, "Rain Continuous Drizzle 1 (SFX)", true },
			{ 9112852739, "Rain Continuous Drizzle 3 (SFX)", false },
		},
	},
	{
		"Blizzard",
		0.6,
		{
			{ 9113286969, "Barstow Wind Light Blustery Low Howl 2 (SFX)", false },
			{ 9113287001, "Barstow Wind Light Blustery Low Howl 3 (SFX)", true },
			{ 9114057104, "Desert Wind Whistley Light Gusts 1 (SFX)", false },
		},
	},
}

local old = CoreGui:FindFirstChild(NAME)
if old then
	old:Destroy()
end
local gui = Instance.new("ScreenGui")
gui.Name = NAME
gui.Archivable = false

local player = Instance.new("AudioPlayer")
local output = Instance.new("AudioDeviceOutput")
local wire = Instance.new("Wire")
wire.SourceInstance = player
wire.TargetInstance = output
player.Parent, output.Parent, wire.Parent = gui, gui, gui

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(440, 460)
frame.Position = UDim2.fromOffset(20, 60)
frame.BackgroundColor3 = Color3.fromRGB(32, 28, 24)
frame.Parent = gui

local function button(parent: Instance, text: string): TextButton
	local made = Instance.new("TextButton")
	made.Size = UDim2.new(1, -8, 0, 24)
	made.BackgroundColor3 = Color3.fromRGB(56, 48, 40)
	made.TextColor3 = Color3.fromRGB(240, 228, 200)
	made.Font = Enum.Font.SourceSans
	made.TextSize = 16
	made.TextXAlignment = Enum.TextXAlignment.Left
	made.Text = " " .. text
	made.Parent = parent
	return made
end

local close = button(frame, "Listening window   [X close]")
local scroll = Instance.new("ScrollingFrame")
scroll.Position = UDim2.fromOffset(4, 30)
scroll.Size = UDim2.new(1, -8, 1, -34)
scroll.BackgroundTransparency = 1
scroll.CanvasSize = UDim2.new()
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.Parent = frame
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 2)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = scroll

local playing: TextButton? = nil
local order = 0
for _, category in LIST do
	order += 1
	local header = button(scroll, category[1])
	header.LayoutOrder = order
	header.AutoButtonColor = false
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.SourceSansBold
	for _, sound in category[3] do
		local id, title, picked = sound[1], sound[2], sound[3]
		local label = `{if picked then "*" else " "} {title}  ({id})`
		local row = button(scroll, label)
		order += 1
		row.LayoutOrder = order
		row.Activated:Connect(function()
			local was = playing
			playing = nil
			player:Stop()
			if was then
				was.BackgroundColor3 = Color3.fromRGB(56, 48, 40)
			end
			if was == row then
				return
			end
			playing = row
			row.BackgroundColor3 = Color3.fromRGB(128, 96, 40)
			player.Asset = `rbxassetid://{id}`
			player.Volume = category[2]
			player.TimePosition = 0
			player:Play()
			task.delay(1.5, function()
				if playing == row then
					row.Text = ` {label}  {string.format("%.1f s", player.TimeLength)}`
				end
			end)
		end)
	end
end

close.Activated:Connect(function()
	gui:Destroy()
end)
gui.Parent = CoreGui
