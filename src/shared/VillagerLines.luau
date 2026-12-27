--!strict
-- What the villagers say when spoken to (docs/MVP-SPEC.md "Village people"): per people, lines that fit the hour, the
-- sky, the player's name and what they did last. A line is never said to the same player twice within five minutes.
-- Each entry is { condition, text }; "" fits any time. {name} is the traveller the player brought.
export type Line = { string }

local VillagerLines = {}

VillagerLines.REPEAT = 300 -- seconds

local LINES: { [string]: { Line } } = {
	humans = {
		{ "", "Morning or not, the oven wants wood." },
		{ "", "You look like you skipped a meal. Sit, if you've got time." },
		{ "", "Mind the flour. It gets in everything, me included." },
		{ "", "My knee says rain. My knee is wrong about half the time." },
		{ "", "If you're walking past the mill, shout for Dela. She never hears the first one." },
		{ "", "We had a goose loose all week. Don't ask who won." },
		{ "", "That's a long way to carry a sword. Your back must hate you." },
		{ "", "Somebody borrowed my good ladle. I know it was Cole." },
		{ "", "The wheat came in heavy. My arms can tell you exactly how heavy." },
		{ "", "I'd offer you stew but it's mostly turnip this week." },
		{ "", "Wipe your boots if you're going in the inn. She checks." },
		{ "", "Road's been quiet. I like it quiet." },
		{ "", "You from the city? You walk like it." },
		{ "", "There's a loaf cooling on the sill. I've counted it." },
		{ "morning", "First batch is out. Burnt my thumb on it." },
		{ "morning", "Up early. Good, the dough doesn't wait for anyone." },
		{ "morning", "Cold start today. The ovens helped." },
		{ "day", "Sun's right on the wheat. Perfect, if you don't have to stand in it." },
		{ "day", "Half the day gone and I've sharpened one scythe." },
		{ "day", "Bread and onion under the big table, same as every noon." },
		{ "evening", "Feet up soon. You should think about yours." },
		{ "evening", "Smell that? Someone's frying the last of the mushrooms." },
		{ "evening", "The inn's lit. The soup's cheap if you laugh at his jokes." },
		{ "night", "Bit late to be knocking about, isn't it?" },
		{ "night", "Keep your voice down, the baker sleeps light." },
		{ "rain", "Get under the awning before you drip on the loaves." },
		{ "rain", "Good for the wheat. Terrible for the washing." },
		{ "snow", "Snow on the ricks. The cows look offended." },
		{ "snow", "Stamp that snow off out there, not on my floor." },
		{ "storm", "Shutters are banging. Get the hens in before the next one." },
		{ "storm", "Count after the flash. I got to two and came indoors." },
		{ "fog", "Couldn't see the mill from my own door today." },
		{ "starfall", "Stars coming down again. Gran used to make us wear pots." },
		{ "clear", "Not a cloud. I put the sheets out, so watch it turn." },
		{ "hero", "There you are. I saved you the end crust, it's the best bit." },
		{ "hero", "My boy tries to stand like you now. Looks ridiculous." },
		{ "hero", "Folk talk about you at the oven. Mostly kindly." },
		{ "shady", "You'll get your bread. Coin on the board first." },
		{ "shady", "I've heard things. I'll keep my flour between us." },
		{ "shady", "Your bread's wrapped. No need to stay." },
		{ "boss", "Did you hear that out past the fields? Don't go alone." },
		{ "boss", "The hens won't come out. Something big is about." },
		{ "boss", "Bar your door tonight, if you've got one." },
		{ "crowd", "Two of you at once. I haven't got two chairs." },
		{ "crowd", "Your friend's treading on the herb bed." },
		{ "newcomer", "New here? Eat first, then ask your questions." },
		{ "newcomer", "First week is the worst. You find where the good water is." },
		{ "carried", "You carried {name} home on your back. Sit down, for pity's sake." },
		{ "carried", "Word is {name} didn't walk a step. Your shoulders all right?" },
		{ "led", "{name} got in safe, I hear. That was you, was it?" },
		{ "led", "You walked {name} all the way back. Have a bun." },
		{ "paid", "Heard you squared up with the Watch. That's an end of it." },
		{ "arrested", "They had you on your knees, didn't they? Get up and get fed." },
		{ "struck", "You hit one of ours. I'm not going to pretend I didn't see." },
	},
	["elves and fairies"] = {
		{ "", "The elder pine was a sapling when my mother learned to speak." },
		{ "", "Walk softly on the third bridge. It remembers heavy feet." },
		{ "", "You move quickly. Is something behind you, or only your habit?" },
		{ "", "Moss has taken the north steps again. We let it keep them." },
		{ "", "I was listening to the birches. They have nothing urgent to say." },
		{ "", "Amber glass is poured in autumn and cools until spring." },
		{ "", "A fairy has tied your bootlace to mine. Stand still a moment." },
		{ "", "We count a guest as settled after one full winter." },
		{ "", "The sap ran late this year. I am trying not to take it to heart." },
		{ "", "You may rest against that trunk. She does not mind." },
		{ "", "My sister speaks to the larches. They mostly disagree with her." },
		{ "", "Lanterns are trimmed at dusk. You are welcome to watch." },
		{ "", "I have been mending this basket since the last new moon." },
		{ "", "Somewhere above us a child is pretending to be an owl." },
		{ "morning", "The dew is still on the low boughs. Good morning to you." },
		{ "morning", "Forgive me, I wake slowly. So does the rowan." },
		{ "morning", "The wrens began before the light did." },
		{ "day", "At this hour the sun finds the lowest branches." },
		{ "day", "The resin softens at noon. It is the time to gather it." },
		{ "day", "Sit in the willow's shade a while. The work will keep." },
		{ "evening", "The fairies are lighting up. Do not tell them they are early." },
		{ "evening", "Dusk suits the pines. They look less stern." },
		{ "evening", "We gather soon beneath the mother tree. You may stand near." },
		{ "night", "You walk at night as we do. Keep to the lantern side." },
		{ "night", "Hush a little. The oak sleepers are sensitive." },
		{ "rain", "Hear how the needles take the rain before the ground does." },
		{ "rain", "Under the yew, please. It keeps one dry for an hour or so." },
		{ "snow", "Snow quiets the whole wood. I find I whisper in it." },
		{ "snow", "The fairies are leaving footprints. Very small, very many." },
		{ "storm", "Stand clear of the tall ones while the sky is angry." },
		{ "storm", "The bridges sway in this. Hold the rope, not your pride." },
		{ "fog", "The fog makes elders of the young trees." },
		{ "starfall", "A star fell past the crown. My grandmother would have bowed." },
		{ "clear", "A clear sky after the thaw is worth climbing for." },
		{ "hero", "The grove spoke well of you before I did." },
		{ "hero", "I will light the second lantern. It is not done for many." },
		{ "hero", "The little ones saved you an acorn cup. Please look pleased." },
		{ "shady", "Say what you came to say. Then the path is behind you." },
		{ "shady", "The hawthorn closes around those who cut it. Remember that." },
		{ "shady", "I would prefer you did not stand under our homes." },
		{ "boss", "The roots are trembling. Something large is walking the valley." },
		{ "boss", "The fairies will not fly. Please do not go out past the cedars." },
		{ "boss", "Every bird has gone quiet to the same side." },
		{ "crowd", "You brought company. The bridge will take one of you at a time." },
		{ "crowd", "Two voices together. The owls will complain." },
		{ "newcomer", "You are new as a spring shoot. Do not be offended, I was too." },
		{ "newcomer", "Learn the ash first. It forgives a beginner's knife." },
		{ "carried", "You bore {name} on your own back. The alders will hear of it." },
		{ "carried", "{name} says your shoulder is bony, and that they are grateful." },
		{ "led", "{name} came home under your care. We do not forget such walks." },
		{ "led", "You kept pace with {name} the whole way. That is patience." },
		{ "paid", "Your debt to the Watch is closed. The bark heals over." },
		{ "arrested", "The guard brought you low today. Winter does that to tall pines." },
		{ "struck", "You raised a hand beneath these boughs. We saw it, all of us." },
	},
	beastfolk = {
		{ "", "Fish this long! Fine, this long. Still a good fish." },
		{ "", "I'll trade you a knot for a story. Short knot, short story." },
		{ "", "Careful, that plank bites. Ask my tail." },
		{ "", "You smell like the road. Not an insult. Mostly." },
		{ "", "Nim says I count fish twice. Nim is very observant." },
		{ "", "Two eels and a promise, and that boat was mine." },
		{ "", "Don't sit on the net. I just untangled it, look at me." },
		{ "", "Sharp sword. Ever gutted a perch with it? Want to?" },
		{ "", "Everything here's for sale but the cat, and we're still talking." },
		{ "", "River's low. Somebody's been filling too many buckets." },
		{ "", "I had a hat like that. Lost it to an otter." },
		{ "", "Ears up, friend, you're standing in my bait." },
		{ "", "Cheap rope today. Yesterday it was cheaper, you missed it." },
		{ "", "If Rook offers you a smoked anything, smell it first." },
		{ "morning", "Up with the gulls! Ugly birds. Punctual, though." },
		{ "morning", "Morning catch is in. Point before someone else does." },
		{ "morning", "Too early to haggle. Ha! No it isn't." },
		{ "day", "Sun's on the racks. Fish dries, I dry, we all dry." },
		{ "day", "Midday price is the best price. So is every price." },
		{ "day", "Shade under the stilts is taken. By me. Want to rent some?" },
		{ "evening", "Boats are in. Now comes the lying about the boats." },
		{ "evening", "Stew's on. Bring a bowl or cup your paws." },
		{ "evening", "I'm closing. Unless you've got coin, then I'm opening." },
		{ "night", "Night fishing. Quiet, or the big one files a complaint." },
		{ "night", "Can't sleep either? Sit. I'll show you a knot." },
		{ "rain", "Wet? Around here we call that Tuesday, and Wednesday." },
		{ "rain", "Rain brings the trout up. Rain brings my cough up too." },
		{ "snow", "Snow on the jetty. Walk flat-footed or go swimming." },
		{ "snow", "My paws are numb and there are still nets to haul." },
		{ "storm", "Tie your boat twice. I tied mine once, last time." },
		{ "storm", "Thunder sends the pups under the table. Me too, nearly." },
		{ "fog", "Lost my own boat in this. It was tied to my foot." },
		{ "starfall", "Falling stars! Catch one and I'll give you a fair price. Fair." },
		{ "clear", "Bright water, bad fishing. They can see my face." },
		{ "hero", "My favourite customer! Don't tell the last one." },
		{ "hero", "Good catch put by for you. It's even the fresh end." },
		{ "hero", "Kits keep asking if you're real. I charge them to look." },
		{ "shady", "For you, double. Danger tax, I just invented it." },
		{ "shady", "Paws where I can see 'em. Yours, not mine." },
		{ "shady", "The boats are not for you today. Swim." },
		{ "boss", "Something big out there. I'd sell tickets, but I like my customers alive." },
		{ "boss", "Hear that? My fur heard it first." },
		{ "boss", "Haul the boats up. Whatever it is, it isn't buying." },
		{ "crowd", "A whole crowd! Well, two. I've sold to less." },
		{ "crowd", "Your pal's sniffing my bucket. Pal pays for sniffs." },
		{ "newcomer", "New face! Lesson one is free: never buy my cousin's boots." },
		{ "newcomer", "You're fresh off the path. I can tell, you still pay asking price." },
		{ "carried", "You lugged {name} home like a sack of roe! I'd have charged." },
		{ "carried", "Heard {name} rode your back the whole way. Comfy, was it?" },
		{ "led", "{name} followed you home and nobody got lost. Show-off." },
		{ "led", "You walked {name} back for free? We need to talk." },
		{ "paid", "Paid the Watch, eh? Painful. I felt it from here." },
		{ "arrested", "Saw you kneeling up there. Lovely posture." },
		{ "struck", "You swung at one of ours. No jokes. Watch yourself." },
	},
	dwarves = {
		{ "", "Twelve nails short. Someone can't count." },
		{ "", "That blade wants a stone. Half an hour, no less." },
		{ "", "Slate's a finger thick. Anything thinner cracks." },
		{ "", "Wipe your feet. I laid that floor." },
		{ "", "Good boots. Bad laces." },
		{ "", "Three ingots a week. Four if Durm shuts up." },
		{ "", "Door's low on purpose." },
		{ "", "You're standing in the spark line." },
		{ "", "I measured it twice. It's the wall that's wrong." },
		{ "", "Iron's honest. Tin lies." },
		{ "", "Borin snores through two walls. Thick walls." },
		{ "", "Don't lean on the barrel. It's full, and it's mine." },
		{ "", "Sixty years on one anvil. It's got a dip now." },
		{ "", "Ask short. I've got a quench waiting." },
		{ "morning", "Fire's up. Took nine strikes." },
		{ "morning", "Early. Fine. Hold this." },
		{ "morning", "Porridge, two bowls, then hammers." },
		{ "day", "Noon. One loaf, one cheese, no talking." },
		{ "day", "Heat's right. Give me a minute." },
		{ "day", "Forty hinges by dark. I'm at thirty." },
		{ "evening", "Tools down at the bell. Mine are nearly down." },
		{ "evening", "Broth's ladled to the line. I checked the line." },
		{ "evening", "Count's done. Nothing missing, for once." },
		{ "night", "Late. The forge is banked." },
		{ "night", "Lower your voice. Stone carries it." },
		{ "rain", "Rain on slate. Holds. I set it." },
		{ "rain", "Damp rusts. Wipe that sword." },
		{ "snow", "Snow. Chisel sticks to the glove." },
		{ "snow", "Good weather for forge work. Bad for everything else." },
		{ "storm", "Lightning likes a raised hammer. Lower it." },
		{ "storm", "Loud out. Good. Nobody hears me miss." },
		{ "fog", "Can't see five paces. Don't need to." },
		{ "starfall", "Sky iron tonight. Bring me any piece over a fist." },
		{ "clear", "Dry air. Good day to temper." },
		{ "hero", "Your name's cut over the forge door. Small letters." },
		{ "hero", "Sit. That stool's for two people, and you're one." },
		{ "hero", "Best edge I've got. For you." },
		{ "shady", "Coin first. Then talk. Less talk." },
		{ "shady", "Hands off the bench." },
		{ "shady", "Door's behind you. Four paces." },
		{ "boss", "Ground shook three times. Big." },
		{ "boss", "Shutters barred. You should be inside." },
		{ "boss", "Heavy thing out east or west. Either way, heavy." },
		{ "crowd", "Two of you. Half the room." },
		{ "crowd", "Your friend touched the tongs." },
		{ "newcomer", "New. Don't touch anything orange." },
		{ "newcomer", "First rule. Return the hammer." },
		{ "carried", "You hauled {name} in. Good back." },
		{ "carried", "{name} on your shoulders, the whole road. That's work." },
		{ "led", "You brought {name} in. One went out, one came back." },
		{ "led", "{name}'s home. Your doing. Noted." },
		{ "paid", "Fine's paid. Ledger's shut." },
		{ "arrested", "Saw them put you down. Get up slower next time you're tempted." },
		{ "struck", "You hit a neighbour. I count that." },
	},
}
VillagerLines.LINES = LINES

local DEEDS = { carried = true, led = true, paid = true, arrested = true, struck = true }

-- Danger comes first, then your news, then the welcome for a player who keeps order.
local function rank(condition: string): number
	return if condition == "boss" then 4 elseif DEEDS[condition] then 3 elseif condition == "hero" then 2 else 1
end

-- The line to say, or nil when every fitting one was said lately. `tags` holds what is true right now; a player of bad
-- name ("shady") hears nothing friendly. `said` is this player's memory: text to the time it was said. `roll` in 0..1.
function VillagerLines.pick(
	race: string,
	tags: { [string]: boolean },
	said: { [string]: number },
	now: number,
	roll: number
): string?
	local lines = LINES[race]
	if not lines then
		return nil
	end
	local best, found = 0, {}
	for _, line in lines do
		local condition, text = line[1], line[2]
		if tags.shady then
			if condition ~= "shady" and condition ~= "boss" and condition ~= "struck" then
				continue
			end
		elseif condition ~= "" and not tags[condition] then
			continue
		end
		if now - (said[text] or -math.huge) < VillagerLines.REPEAT then
			continue
		end
		local r = rank(condition)
		if r > best then
			best, found = r, {}
		end
		if r == best then
			table.insert(found, text)
		end
	end
	if #found == 0 then
		return nil
	end
	local chosen = found[math.min(#found, math.floor(roll * #found) + 1)]
	said[chosen] = now
	return chosen
end

return VillagerLines
