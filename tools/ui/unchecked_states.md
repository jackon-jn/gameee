# UI states still to check in a playtest

Not yet run. Use a shared test window, never the live place. After each state run `tools/ui/hud_overlap.luau` in the
client datamodel and take one picture. Sizes: 667x375 (touch) and 1920x1080 (mouse); run the overlap script also at
749x388, 844x390 and 932x430 where the state is a HUD state.

Open a world prompt without walking to it (client datamodel; change the words, list first):

```lua
local root = game.Players.LocalPlayer.Character.HumanoidRootPart
for _, p in workspace:GetDescendants() do
	if p:IsA("ProximityPrompt") and (p.ActionText .. " " .. p.ObjectText):lower():find("read") then
		root.CFrame = CFrame.new(p.Parent:GetPivot().Position + Vector3.new(0, 3, 4))
		task.wait(1)
		p:InputHoldBegin()
		task.wait(p.HoldDuration + 0.1)
		p:InputHoldEnd()
		return p:GetFullName()
	end
end
```

| State | How to reach it | Passes when |
|---|---|---|
| Readable open | prompt "read" | paper card inside the screen, no HUD box over it, closes and HUD returns |
| Keeper prompt | prompt of a shop or fishing keeper | one prompt, clear of the thumb buttons; dialogue opens; no choice buttons |
| Arrest box | server: `player:SetAttribute("Bounty", 100)`, then a guard's prompt | price shown, hold pays, box closes if the bounty changes |
| Board | take out the board on water | its keys or buttons clear of hotbar and vitals |
| Stag | summon the mount | key bar above the vitals; narrator card stands above the key bar |
| Fishing | cast, hook, reel, land a fish | shake, meter, reel and catch card never cover each other |
| Map card | open the map, pick a marker | card inside the screen, close button 44 px or more on touch |
| Ranking tab | open the book (J, or "..." on touch), tab Ranks; switch Today and the other page; shut the book and open it again | rows or the empty note show on every open and switch, never a blank page |
| Banner at 26 | walk into a place not yet found | banner clear of minimap, menu and narrator strip |
| Quest card | take a quest, track it | card clear of minimap and menu; forge hint does not show with it on touch |
| Forge hint | first character, then open a dialogue, then a narrator line | hint hidden while either is up, back after |
| Dialogue at 1080p | talk to anyone with the mouse | line 20, speaker 26, hint 16, box under 720 wide |
| Crosshair | hide the HUD (`Cinematic` true), unlock the mouse, set it nil | crosshair stays off |
| Travel shot | travel between two waystones; die during one | no HUD over the shot, HUD back every time |
| Repair price | wear limb gear, open its card; then `Wanted` | this player's price; none and "No repairs while you are Wanted" |
| PC slots | 1920x1080, read `AbsoluteSize` of the hotbar slots | 64 px |
| Two players | Server & Clients, 2 clients | each sees only their own dialogue, hint and cards |
| Hunt mark | take the hunt at the request board; open the map and watch the minimap, at PC size and 667x375 | one beast mark above the place (rim of the minimap when far); none for a notice or after the kill; only the beacon ring when a rally burns there |
| Healer and board pins | open the world map, at PC size and 667x375 | "Healer" and "Request board" pins stand on their buildings and open their cards |
| Keeper and board marks | walk to the hub board and a village, at PC size and 667x375 | the minimap shows the board and the keeper, clear of its rim and texts |

Also watch for: a first character that appears without body parts (seen once; a respawn fixed it).
