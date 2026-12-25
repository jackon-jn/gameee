--!strict
-- The words of the server's book (docs/MVP-SPEC.md, "One book per server"): lines per kind of note, per reader (`self`:
-- it is about them, `other`) and per tone. Only the server reads this and sends the finished line.
-- {braces} are filled from the note; a line whose braces the note cannot fill is passed over. {at} is {place} with its
-- "at", "in" or "near". `foot` is a footnote; `when` names something only this reader did (struckLast, didMost, helped).
-- A line says who, where and what it cost. Refused in review: moods, lists of three, riddles, lines for any game.
local Chronicle = require(script.Parent.Chronicle)

export type Entry = { text: string, foot: string?, when: string? }
type ByTone = { neutral: { Entry }, order: { Entry }, chaos: { Entry } }

local ChronicleWords = {}

ChronicleWords.NOBODY = "a traveller" -- a player who has left

-- Bosses and places that read wrong without "the".
ChronicleWords.THE = {
	["Shard of Oryndal"] = true,
	["Ashen Warden"] = true,
	["Starlight Abyss"] = true,
	["Crimson Mire"] = true,
	["Hilltop Shrine"] = true,
	["White Royal Castle"] = true,
	["Solarian Sanctum"] = true,
	["Noctis Cathedrals"] = true,
	["Whisperdeep Cave"] = true,
	["Sablevein Mine"] = true,
	["Golden World Tree"] = true,
	["Forest Well"] = true,
	["Overgrown Temple"] = true,
	["Sealed Catacombs"] = true,
	["Crystal Mine Gate"] = true,
	["Stormwatch Light"] = true,
	["Solarian Dominion"] = true,
	["Sylvana Wildwood"] = true,
	["Noctis Reach"] = true,
	["Draconic Ashlands"] = true,
	["Wyvern Roost"] = true,
	["Sunwatch Tower"] = true,
	["Silverrun Bridge"] = true,
	["Mosswater Bridge"] = true,
	["Barrow Camp"] = true,
	["Dawn Meadow Camp"] = true,
} :: { [string]: boolean }

local LINES: { [string]: { self: ByTone?, other: ByTone? } } = {
	bossSighted = {
		self = {
			neutral = {
				{ text = "You found {boss} {at}. The page has your name and the place, in that order." },
				{ text = "{boss}, {at}. Yours is the first name beside it." },
				{ text = "Finding {boss} {at} has cost you a quiet walk.", foot = "It was going well." },
			},
			order = {
				{ text = "You found {boss} {at}. Good eyes. I have left room under your name for how it ends." },
				{ text = "{boss}, {at}, and you found it. People in town would come along if you asked them." },
			},
			chaos = {
				{ text = "{boss}, {at}. It has probably seen you as well." },
				{ text = "You found {boss} {at}. I have started two versions of this page." },
			},
		},
		other = {
			neutral = {
				{ text = "{who} has found {boss} {at}." },
				{ text = "{boss} is {at}. That is all anybody has reported." },
				{ text = "{who} went for a walk and met {boss} {at}." },
			},
			order = {
				{ text = "{who} found {boss} {at} and could use company." },
				{ text = "{boss} is {at}. I would want you there for this one." },
				{ text = "Word from {who}: {boss}, {at}. Go if you can." },
			},
			chaos = {
				{ text = "{boss} is {at}. I am telling you in case you were going there to hide." },
				{ text = "{who} found {boss} {at}. Brave, or holding the map upside down." },
				{ text = "Something large is awake {at}. Fine, it is {boss}. I was trying to be gentle." },
			},
		},
	},
	rally = {
		self = {
			neutral = {
				{ text = "The beacon {at} is lit because of you. {boss} is on its way there." },
				{ text = "{boss} is coming to {place}. You got there first, which was the idea." },
				{
					text = "You called, and now there is a fire {at}. {boss} will have seen it.",
					foot = "So has everybody else.",
				},
			},
			order = {
				{ text = "You called it in time. {boss} is coming to {place}, and others are reading this too." },
				{ text = "The beacon is lit {at} because you asked. Wait for company before {boss} gets there." },
			},
			chaos = {
				{ text = "You lit a beacon {at} for {boss}. Most people would have gone home." },
				{ text = "{boss} is coming to {place}, and you are the one who called it. Stand somewhere sensible." },
			},
		},
		other = {
			neutral = {
				{ text = "The beacon is lit {at}. {boss} is on its way there." },
				{ text = "{who} had the beacon lit {at}. {boss} is on its way." },
				{ text = "{boss} is coming to {place}.", foot = "The guards are staying in town." },
				{ text = "Needed {at}: anybody with a weapon. {boss} is due when the beacon burns down." },
			},
			order = {
				{ text = "{boss} is coming to {place}. Bring somebody who can set a broken arm." },
				{ text = "The beacon is lit {at} for {boss}. Go now.", foot = "Whoever does their share is paid." },
				{ text = "{who} lit the beacon {at} and should not have to face {boss} alone." },
				{ text = "{place} needs you before {boss} gets there. I will keep the page open." },
			},
			chaos = {
				{ text = "{boss} is coming to {place}, and somebody lit a beacon so that it finds the way." },
				{ text = "There is a beacon {at}. {boss} is invited. So are you.", foot = "They pay, if you hit it." },
				{ text = "{who} lit a beacon {at} on purpose. {boss} is coming to see why." },
				{ text = "The plan is to run to {place} and be there when {boss} is. That is the whole plan." },
			},
		},
	},
	bossFell = {
		self = {
			neutral = {
				{ text = "{boss} fell {at} after {time}. {share} of the wounds were yours." },
				{ text = "{last} struck last {at}. {share} of the work on {boss} was yours." },
				{ text = "The last blow on {boss} was yours. It took {time}, {at}.", when = "struckLast" },
				{ text = "Nobody did more to {boss} than you. {place} is quiet again.", when = "didMost" },
				{ text = "{boss} fell {at} after {time}, and you were in it." },
				{
					text = "{boss} fell {at}. You helped the ones who fought it, and that counts here.",
					when = "helped",
				},
				{ text = "{time} {at}, and {boss} is down. Your part of that was {share}." },
			},
			order = {
				{ text = "{boss} is down {at}. {share} of the work was yours. Thank you." },
				{ text = "You gave {boss} the last blow {at}. I wrote that one slowly.", when = "struckLast" },
				{
					text = "{boss} is down and {place} is safe. You did more for that than anybody.",
					when = "didMost",
				},
				{ text = "{last} got the last blow on {boss} {at}. Your {share} got it that far." },
				{ text = "{boss} fell {at} after {time}. You were part of it, and the page says so." },
				{
					text = "{boss} is down {at}. You looked out for the people fighting it, and I saw that.",
					when = "helped",
				},
			},
			chaos = {
				{ text = "{boss} is dead {at} and {share} of that is on your hands. Wipe them before town." },
				{
					text = "You finished {boss} {at}. It looked surprised. So did I.",
					foot = "Books can.",
					when = "struckLast",
				},
				{
					text = "Nobody hurt {boss} more than you did. I have moved my chair back a little.",
					when = "didMost",
				},
				{ text = "{last} struck last {at}. {share} of {boss} was yours, if they start telling it otherwise." },
				{ text = "{boss} fell {at} after {time}. You were in it. Between you, you made a mess of the place." },
				{
					text = "{boss} is dead {at}. You did the useful part while the others collected the bruises.",
					when = "helped",
				},
			},
		},
		other = {
			neutral = {
				{ text = "{boss} fell {at} after {time}. {last} struck last." },
				{ text = "Nobody did more to {boss} {at} than {most}. {last} ended it." },
				{ text = "{boss} fell {at}. It took {time}.", foot = "It comes back, if you missed it." },
				{ text = "{boss} is dead {at}. It held out for {time}." },
				{ text = "{time} of fighting {at}, and {boss} is down." },
				{ text = "{last} put down {boss} {at}. The whole business took {time}." },
			},
			order = {
				{ text = "{boss} is down {at}. {last} finished it and {most} did the heavy part." },
				{ text = "{boss} is down {at}. It took {time}, and the way there is open again." },
				{ text = "{last} finished {boss} {at}. Say well done if you pass them." },
				{ text = "{boss} fell {at}. Whoever fought it has earned a seat by Brenna's fire." },
				{ text = "You can sleep now. {boss} fell {at} after {time}." },
				{ text = "{most} wore {boss} down {at}, and {last} was there for the end of it." },
			},
			chaos = {
				{ text = "{boss} is dead {at}. {last} hit it last, {most} hit it most. I bet wrong." },
				{ text = "{boss} lasted {time} {at}. I have had longer arguments with my own margins." },
				{ text = "{last} killed {boss} {at}. I would give them some room today." },
				{
					text = "{boss} is dead {at}, and nobody has said who is going to move it.",
					foot = "It will not be me.",
				},
				{ text = "It took {time} to kill {boss} {at}. I closed my covers for the middle part." },
				{ text = "They tell me {boss} is dead {at}. I would still poke it with something long." },
			},
		},
	},
	rallyFailed = {
		other = {
			neutral = {
				{
					text = "{boss} left {place} undefeated. The beacon has burnt out.",
					foot = "It may come back there.",
				},
				{ text = "{boss} walked away from {place}. Nobody was paid." },
			},
			order = {
				{ text = "{boss} left {place} on its own feet. It will be back, and next time we start sooner." },
				{ text = "Nobody brought {boss} down {at}. I have kept the page open for another try." },
			},
			chaos = {
				{ text = "{boss} waited {at}, got bored and left. I find that worse than a fight." },
				{
					text = "{boss} walked out of {place}. It knows what we look like now.",
					foot = "Some of us more than others.",
				},
			},
		},
	},
	eclipseBegins = {
		other = {
			neutral = {
				{ text = "The moon has covered the sun. This page was written by candle.", foot = "The good candle." },
				{ text = "Eclipse over Aevrathos. This book will be hard to read until the moon moves on." },
			},
			order = {
				{ text = "The moon is over the sun. It will pass. Until then, keep your lantern lit in Aevrathos." },
				{ text = "Eclipse over Aevrathos. If you are with somebody new, walk beside them for a while." },
			},
			chaos = {
				{ text = "The sun has gone from over Aevrathos. People with a bounty tend to like this part." },
				{
					text = "Eclipse. The guards in Aevrathos can still see you. I asked.",
					foot = "They asked who wanted to know.",
				},
			},
		},
	},
	eclipseEnds = {
		other = {
			neutral = {
				{ text = "The sun is back over Aevrathos. The candle burnt down two fingers." },
				{ text = "The moon has moved on. Aevrathos has its sun back, and the book is short one candle." },
			},
			order = {
				{ text = "There is the sun again. Aevrathos is still where you left it." },
				{ text = "The eclipse is over. Hang up the lantern and go and see who stayed out in it." },
			},
			chaos = {
				{ text = "The sun is back over Aevrathos. It has not said where it went.", foot = "It looks rested." },
				{ text = "The eclipse is over. Whatever you did in the dark, Aevrathos can see it now." },
			},
		},
	},
	stormBreaks = {
		other = {
			neutral = {
				{
					text = "A storm has broken over Aevrathos. The ink runs, so this line is short.",
					foot = "The rest of it is in a puddle.",
				},
				{ text = "Storm over Aevrathos. Thunder Eels bite in this, if you do not mind the wet." },
			},
			order = {
				{ text = "Storm over Aevrathos. Get the new ones under a roof, then go out in it if you like." },
				{ text = "Storm coming down on Aevrathos. The roofs in Millbrook will hold. They have before." },
			},
			chaos = {
				{ text = "Storm over Aevrathos. The lightning has not picked anybody yet. Try to look short." },
				{ text = "A storm is on Aevrathos. If this line smears, you never read it and I never wrote it." },
			},
		},
	},
	-- "a lost traveller" instead of {name}: all of them are called Lost Traveller.
	travellerHome = {
		self = {
			neutral = {
				{ text = "You walked a lost traveller home to {place}. The guards can stop looking." },
				{ text = "A lost traveller is back in {place}. It cost you the walk out and the walk home." },
			},
			order = {
				{
					text = "You brought a lost traveller home to {place}. I wrote down both of you.",
					foot = "They asked how to spell you.",
				},
				{ text = "It was out of your way, and a lost traveller is home in {place} because of it." },
			},
			chaos = {
				{
					text = "You walked a lost traveller to {place} and nothing of theirs is missing. I checked twice.",
					foot = "Three times, now.",
				},
				{
					text = "A lost traveller is back in {place}, and it was you who brought them. I had bet against it.",
				},
			},
		},
		other = {
			neutral = {
				{ text = "{who} brought a lost traveller home to {place}." },
				{
					text = "A lost traveller is back in {place}. {who} knew the way.",
					foot = "They had been walking in a circle.",
				},
			},
			order = {
				{ text = "{who} went out of their way and brought a lost traveller home to {place}." },
				{ text = "{who} is back in {place} with a lost traveller. Somebody pour them both something warm." },
			},
			chaos = {
				{ text = "{who} brought a lost traveller home to {place}. Both of them still have their boots." },
				{
					text = "{who} came into {place} with a lost traveller. The traveller counted their coins, and they were all there.",
				},
			},
		},
	},
	guardDowned = {
		self = {
			neutral = {
				{ text = "The guards at {place} put you down. Their report is shorter than this line." },
				{ text = "The guards at {place} caught you. What your purse can't cover goes on the ledger." },
			},
			order = {
				{ text = "The guards at {place} brought you in. It is dealt with. I would not dwell on it." },
				{ text = "You lost to the guards at {place} today. I still have more good lines about you than bad." },
			},
			chaos = {
				{
					text = "The guards at {place} won and wrote you a fine. I hope you walk back in the rain.",
					foot = "With a hole in one boot.",
				},
				{ text = "The guards at {place} went home with your bounty and you with the bruises." },
			},
		},
		other = {
			neutral = {
				{
					text = "{who} argued with the guards at {place} and lost.",
					foot = "The guards did not say much.",
				},
				{ text = "The guards at {place} have {who}. The bounty is off the books." },
			},
			order = {
				{ text = "The guards at {place} brought {who} in. The bounty is cleared, so let them be." },
				{ text = "{who} is with the guards at {place}. Be kind when they come out." },
			},
			chaos = {
				{ text = "The guards at {place} caught {who}. Keep walking and look at something else." },
				{ text = "The guards at {place} said halt and {who} did not. They are discussing it now." },
			},
		},
	},
	-- {hint} is the sign's own sentence (ChronicleHunt), up to 50 letters.
	huntSign = {
		self = {
			neutral = {
				{
					text = "The tracks are fresh and about the size of a door. {hint}",
					foot = "It doesn't knock.",
					when = "tracks",
				},
				{ text = "Somebody's cart, in more pieces than it had this morning. {hint}", when = "cart" },
				{ text = "You found its trail. {hint}" },
			},
			order = {
				{ text = "Good eyes. Its tracks are still fresh. {hint}", when = "tracks" },
				{ text = "The carter got away. So did the thing that chased the cart. {hint}", when = "cart" },
				{ text = "The captain will want to hear about this one. {hint}" },
			},
			chaos = {
				{ text = "Its feet are bigger than your plans. {hint}", when = "tracks" },
				{ text = "That was a turnip cart. Now it is soup. {hint}", foot = "Cold soup.", when = "cart" },
				{ text = "I could tell you to turn around, but you have that look. {hint}" },
			},
		},
	},
	huntLost = {
		self = {
			neutral = {
				{
					text = "There is no beast {at}, and you have seen none of its tracks. The captain said which way it went.",
				},
				{
					text = "Nothing {at}. Its tracks start closer to town.",
					foot = "I would have said so. You were running.",
				},
			},
			order = {
				{ text = "Nothing is here yet. Go back to the road the captain named and look for its tracks." },
				{ text = "You skipped the tracks. Find one on the way here and the beast will not be far." },
			},
			chaos = {
				{ text = "You walked past every track it left. The beast would like you to try again." },
				{ text = "An empty lair and no tracks behind you. I have seen better hunts from geese." },
			},
		},
	},
	huntEarly = {
		self = {
			neutral = {
				{ text = "Nothing {at} yet. Give it a few minutes.", foot = "It was never on time." },
				{ text = "The tracks end {at} and the beast is still out. It comes back here to sleep." },
			},
			order = {
				{ text = "You got here before the beast did. Stay close and rest a little." },
				{ text = "It is out hunting too. Wait {at}, and stand where you can see all the ways in." },
			},
			chaos = {
				{ text = "You are early, and the beast doesn't know it has an appointment." },
				{ text = "Nobody home {at}. You could tidy up while you wait." },
			},
		},
	},
	debtPaid = {
		self = {
			neutral = {
				{
					text = "{gold} gold of debt, settled. The ledger has struck out your line.",
					foot = "It used a ruler.",
				},
				{ text = "Your debt is paid, {gold} gold. People in the villages will talk to you again." },
			},
			order = {
				{ text = "That was {gold} gold and your debt is closed. Go through Millbrook and say good morning." },
				{
					text = "Your debt is settled, {gold} gold of it. Marrow says the flock never minded.",
					foot = "Sheep don't keep ledgers.",
				},
			},
			chaos = {
				{ text = "Your debt is gone, {gold} gold of it. The ledger looked disappointed." },
				{
					text = "{gold} gold, and the town forgets you ever owed it. I forget nothing, but I am only a book.",
				},
			},
		},
	},
	-- The word can go up or down, and the reader's tone may be a moment behind it.
	standing = {
		self = {
			neutral = {
				{ text = "The towns have a new word for you: {to}.", foot = "The old one can still be read." },
				{ text = "Somebody in town has crossed out your old word and written {to}." },
			},
			order = {
				{ text = "They asked me in town for one word about you. I said {to}, and nobody argued." },
				{ text = "The towns call you {to} now. I have changed it on every page." },
			},
			chaos = {
				{ text = "The word for you in town is {to}. I have heard them say it with a straight face." },
				{
					text = "Your name is up in town with {to} next to it. The paint is still wet.",
					foot = "They spelled you right.",
				},
			},
		},
	},
	chapterDone = {
		other = {
			neutral = {
				{ text = "{who} has closed the chapter called {title}." },
				{ text = "{who} got to the end of {title}. It took longer to do than to write." },
			},
			order = {
				{ text = "{who} has finished {title}. If you see them, ask how it went." },
				{ text = "{title} is closed, and {who} closed it. I had been hoping they would." },
			},
			chaos = {
				{ text = "{who} closed {title}. I felt the draught from here.", foot = "It is a heavy cover." },
				{ text = "{who} got out of {title} in one piece. I had a page ready in case they did not." },
			},
		},
	},
	-- A fish has no "a" or "the" here: one of them is called The Unwritten.
	rareFish = {
		self = {
			neutral = {
				{ text = "{fish}, landed {at}. The book does not print most fish." },
				{ text = "Caught by you: {fish}. You may want to sit down.", foot = "Mind the fish." },
			},
			order = {
				{ text = "{fish}, {at}, on your line. I would have believed you without looking." },
				{ text = "You waited, and up it came: {fish}. It gets a page to itself." },
			},
			chaos = {
				{ text = "{fish}, {at}, on your line. It had not planned on being famous." },
				{ text = "{fish}. You caught it, so you can explain it to the others." },
			},
		},
		other = {
			neutral = {
				{ text = "{fish}, landed {at} by {who}." },
				{ text = "{who} has landed a fish worth a line: {fish}.", foot = "Reed Perch are not." },
			},
			order = {
				{ text = "{who} has something to show you {at}: {fish}." },
				{ text = "{fish}, on {who}'s line. They waited a long time for that one.", foot = "So did the fish." },
			},
			chaos = {
				{ text = "{fish} is out of the water {at}. {who} did that." },
				{ text = "{who} caught something that should have stayed down: {fish}." },
			},
		},
	},
	firstVisit = {
		self = {
			neutral = {
				{ text = "You are the first to reach {place} since this book was opened." },
				{ text = "{place}: one visitor so far, and it is you." },
			},
			order = {
				{ text = "Nobody in this book had set foot {at} before you. I started a fresh page for it." },
				{ text = "{place}, and you got there first. The others will be glad of the directions." },
			},
			chaos = {
				{ text = "You are the first one {at}. Nobody has told me what happens to the first one." },
				{ text = "{place}: no names in the book before yours. I did wonder why." },
			},
		},
		other = {
			neutral = {
				{ text = "{who} is the first to reach {place} since this book was opened." },
				{
					text = "{who} has been to {place}. Nobody else in this book has.",
					foot = "It has been there all along.",
				},
			},
			order = {
				{ text = "{who} reached {place} first. Ask them for the way, if you want to go." },
				{ text = "There is a page for {place} now. {who} went there to start it." },
			},
			chaos = {
				{ text = "{who} went to {place} first. Let us see how that goes, and then you can follow." },
				{ text = "{who} has reached {place}. Nobody in this book had, and nobody had asked them to." },
			},
		},
	},
	-- An idle server gets one of these every four minutes, so there are more of them. They hold whatever happens.
	quiet = {
		other = {
			neutral = {
				{ text = "Four minutes without a line. The book still points at {place}." },
				{
					text = "If I had to underline one name in here, it would be {place}. It could use a second opinion.",
				},
				{ text = "Four minutes without a line. The pen is still wet.", foot = "It is a good pen." },
				{ text = "Nobody in Aevrathos has done anything worth ink for four minutes." },
				{ text = "Nothing to report. Brenna's fire is lit and the anvil is cold. Somebody could change that." },
				{
					text = "Sister Olwen recommends a long walk. Sister Olwen has not moved from the plaza.",
				},
				{ text = "The Fogwhisker bites only in fog. That is the news.", foot = "It does have whiskers." },
				{ text = "There is work on the notice board in town. There is none on this page." },
				{
					text = "Captain Ressa says Dawn Giant. The book says Shard of Oryndal. It is the same rock.",
					foot = "Do not call it a rock to its face.",
				},
				{
					text = "The night-priests under the Noctis Cathedrals have still not left their post. Somebody could tell them.",
				},
				{
					text = "Bell buoys run from the Southern Shore to the Inkdeep. Follow the noise, if you own something that floats.",
				},
				{ text = "Tobin the Courier is through another pair of boots. The waystones would have been quicker." },
			},
			order = {
				{ text = "It is calm now. I still wonder about {place}, if you want to see for yourself." },
				{ text = "I keep turning back to the pages about {place}. Go and see why, when you have a moment." },
				{ text = "Sister Olwen would tell you to walk somewhere, and Sister Olwen would be right." },
				{ text = "Nothing has gone wrong in Aevrathos for a while. I am letting the ink dry properly." },
				{ text = "Brenna keeps the fire lit for whoever comes by. It might as well be you." },
				{ text = "Captain Ressa has a whole road to watch and nobody to talk to. Stop by the plaza." },
				{
					text = "Every ring of the Golden World Tree is a warden's name. I have been meaning to tell you that.",
				},
				{
					text = "Marrow would like you to say hello to the animals. It costs nothing.",
					foot = "Mind where you step.",
				},
				{
					text = "Moon Carp come up at night, in ponds and lakes. Take somebody along. It gets cold.",
					foot = "They are worth it.",
				},
				{ text = "If you have never stood under the old windmill in the Golden Vale, now would be the time." },
				{
					text = "All of Tobin's parcels are still in one piece. I am very pleased with that.",
					foot = "One of them smells of fish.",
				},
			},
			chaos = {
				{ text = "My pages lean towards {place}. I did not bind them that way." },
				{ text = "I keep writing {place} without meaning to." },
				{
					text = "Nothing for four minutes. I do not trust it.",
					foot = "Or you, but that is an older matter.",
				},
				{ text = "It is so quiet that I can hear Marrow counting the flock. The number keeps changing." },
				{ text = "The board in town says ghosts build a bridge in thick fog. I only copy these things down." },
				{ text = "Captain Ressa is bored. You would know better than I do if that is a problem." },
				{
					text = "The wooden swords on the training ground are in a neat row again. I did not see who did it.",
					foot = "Very neat.",
				},
				{ text = "The town bell rings when night comes. I have never found out who pulls the rope." },
				{ text = "The bell buoys go all the way out to the Inkdeep. Somebody had to hang the last one." },
				{
					text = "No news. I read my own first page again and it had changed.",
					foot = "The spelling is better.",
				},
				{
					text = "The Drowned King is a fish. The last person who asked did not believe me.",
					foot = "They had met it.",
				},
				{ text = "Tobin says one of the waystones hums. Tobin takes the others." },
			},
		},
	},
}
ChronicleWords.LINES = LINES

local function withThe(name: string): string
	return if ChronicleWords.THE[name] then "The " .. name else name
end

local function inSentence(name: string): string
	return if string.sub(name, 1, 4) == "The " then "the" .. string.sub(name, 4) else name
end

local function timeText(seconds: number): string
	if seconds < 90 then
		return `{math.max(2, math.floor(seconds))} seconds`
	end
	return `{math.floor(seconds / 60 + 0.5)} minutes`
end

-- What each {brace} reads for one reader. `nameOf` gives the name Roblox shows for a UserId, nil when they have left.
function ChronicleWords.values(data: Chronicle.Data, reader: number, nameOf: (number) -> string?): { [string]: string? }
	local values: { [string]: string? } = {}
	for key, value in data do
		if type(value) == "string" then
			values[key] = value
		end
	end
	for _, key in { "who", "last", "most" } do
		local userId = data[key]
		if type(userId) == "number" then
			values[key] = nameOf(userId) or ChronicleWords.NOBODY
		end
	end
	if data.most == data.last then
		values.most = nil -- a line that names both would name one player twice
	end
	if data.last == reader then
		values.last = nil -- the reader is "you", never a name
		values.struckLast = "yes"
	end
	if data.most == reader then
		values.most = nil
		values.didMost = "yes"
	end
	if type(data.boss) == "string" then
		values.boss = withThe(data.boss)
	end
	local place, near = Chronicle.where(data)
	if place then
		local name = withThe(place.name)
		values.place = name
		values.at = `{if near then "near" elseif place.wide then "in" else "at"} {inSentence(name)}`
	end
	if type(data.seconds) == "number" then
		values.time = timeText(data.seconds)
	end
	if type(data.gold) == "number" then
		values.gold = tostring(math.floor(data.gold))
	end
	local share = data["credit:" .. reader]
	if type(share) == "number" and share > 0 then
		values.share = `{math.max(1, math.floor(share * 100 + 0.5))}%`
	elseif share then
		values.helped = "yes"
	end
	return values
end

-- The text with its braces filled, or nil when a value is missing. The "the" of a boss or a place and "a traveller" follow
-- their spot in the sentence; other names (a chapter, a player) stay as they are.
local function fill(text: string, values: { [string]: string? }): string?
	local complete = true
	local filled = string.gsub(text, ".?.?{%a+}", function(part: string): string
		local before = string.match(part, "^[^{]*") :: string
		local key = string.match(part, "{(%a+)}") :: string
		local found = values[key]
		if not found then
			complete = false
			return part
		end
		local value: string = found
		local opens = before == "" or string.match(before, "^[%.%?!] $") ~= nil
		if opens and value == ChronicleWords.NOBODY then
			value = "A" .. string.sub(value, 2)
		elseif not opens and (key == "boss" or key == "place") then
			value = inSentence(value)
		end
		return before .. value
	end)
	return if complete then filled else nil
end

local function length(text: string): number
	return utf8.len(text) or #text
end

-- The finished line for one reader, or nil when no line fits or the kind has none for this role (a chapter's reader hears
-- of it from MemoryBook). `used` is the reader's memory of the lines they have had: the one they have waited longest for
-- comes next, and `roll` (0 to 1) decides between lines they never had.
function ChronicleWords.compose(
	kind: string,
	about: boolean,
	tone: Chronicle.Tone,
	values: { [string]: string? },
	used: { [string]: number },
	now: number,
	roll: number
): string?
	local byRole = ChronicleWords.LINES[kind]
	local byTone = if about then byRole.self else byRole.other
	if not byTone then
		return nil
	end
	local entries = byTone[tone]
	local start = math.floor(roll * #entries)
	local best: Entry?, bestLine = nil, ""
	for i = 0, #entries - 1 do
		local entry = entries[(start + i) % #entries + 1]
		local line = if entry.when and not values[entry.when] then nil else fill(entry.text, values)
		local older = not best or (used[entry.text] or -math.huge) < (used[best.text] or -math.huge)
		if line and older and length(line) <= Chronicle.TOLD_MAX then
			best, bestLine = entry, line
		end
	end
	if not best then
		return nil
	end
	used[best.text] = now
	local foot = if best.foot then fill(best.foot, values) else nil
	local full = if foot then `{bestLine}\n* {foot}` else bestLine
	return if length(full) <= Chronicle.TOLD_MAX then full else bestLine
end

return ChronicleWords
