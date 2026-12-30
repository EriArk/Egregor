# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Free conversation only. The caller owns presence, quest dialogue, the
## profile's visit counter and the speaker's voice. No scene or world RNG.
const Language = preload("../game_language.gd")
const Siskin = preload("../siskin/voices.gd")
const Jobs = preload("../vocations/catalogue.gd")
const DOMAIN := "neighbour-talk"
# In the same order as each island's route list. Table uses atoll/ too.
const CAST := {
	"neighbour": ["Nila", "Vesi", "Min", "Yara", "Timo", "Piri", "Lumi", "Io"],
	"ranger": ["Fern", "Tess", "Nox", "Rue"],
	"botanist": ["Ibis", "Rue", "Theo", "Uma"],
	"citizen": ["Neri", "Pia", "Fenn", "Rui", "Orla", "Eli", "Mara", "Kai"],
}
const KINDS := ["neighbour", "ranger", "botanist", "citizen", "ferry", "passenger",
		"port", "specialist", "worker", "crew", "settler", "guest"]
const ROLES := ["botanist", "fitter", "cartographer", "baker", "courier", "astronomer"]
const MOODS := ["warm", "curious", "quiet", "pleased"]
# English role labels passed by passenger_ferry and transit_exchange, and
# the three real settler outfits. Translated screen labels are not keys.
const ALIASES := {
	"field_botanist": "botanist", "botany": "botanist", "grower": "gardener",
	"yard_fitter": "fitter", "dock_engineer": "mechanic", "post_runner": "courier",
	"postman": "courier", "dockhand": "stevedore", "field_researcher": "researcher",
	"lab_technician": "researcher", "orchard_field_team": "researcher",
	"orchard_keeper": "gardener", "shift_foreman": "miner",
	"pump_keeper": "fitter", "net_maker": "fisher", "clerk": "official",
	"weather_reader": "meteorologist", "innkeeper": "hotel_worker",
	"porter": "stevedore", "station_crew": "relief_crew", "survey_team": "surveyor",
	# Shared interests for other vocation keys. A topic is not an assignment.
	"agronomist": "farmer", "plant_breeder": "farmer",
	"pearl_diver": "diver", "oceanographer": "diver", "fishery_keeper": "aquafarmer",
	"pastry_chef": "cook", "cheesemaker": "cook", "butcher": "cook", "restaurateur": "cook",
	"driller": "geologist", "prospector": "geologist", "crystallographer": "geologist",
	"mining_drone_operator": "geologist", "metallurgist": "turner", "welder": "turner",
	"carpenter": "turner", "chemist": "researcher", "physicist": "researcher",
	"biologist": "researcher", "archaeologist": "researcher", "ecologist": "researcher",
	"anomaly_researcher": "researcher", "local_physicist": "researcher",
	"electronics_assembler": "repairer", "electrician": "repairer", "plumber": "repairer",
	"installer": "repairer", "mechanism_restorer": "repairer", "builder": "architect",
	"design_engineer": "architect", "interior_designer": "architect", "captain": "pilot",
	"tram_driver": "pilot", "navigator": "pilot", "patrol_pilot": "pilot",
	"engine_engineer": "shipwright", "shield_specialist": "shipwright",
	"dock_operator": "shipwright", "nurse": "doctor", "surgeon": "doctor", "pharmacist": "doctor",
	"rescuer": "doctor", "childcare_worker": "teacher",
	"lecturer": "teacher", "instructor": "teacher", "museum_worker": "librarian",
	"lost_archivist": "librarian", "wholesaler": "shopkeeper", "sales_agent": "shopkeeper",
	"procurement_officer": "shopkeeper", "appraiser": "shopkeeper", "antique_dealer": "shopkeeper",
	"hairdresser": "tailor", "florist": "tailor", "melody_collector": "musician",
	"photographer": "artist", "actor": "writer", "journalist": "writer", "radio_host": "writer",
	"manager": "mayor", "diplomat": "mayor", "lawyer": "mayor", "police_officer": "guard",
	"mercenary": "guard", "investigator": "guard", "firefighter": "guard", "inspector": "guard",
	"island_keeper": "guard", "expedition_organizer": "tour_guide", "trail_guide": "tour_guide",
	"reserve_keeper": "tour_guide", "unstable_cartographer": "cartographer",
	"glow_breeder": "beacon_keeper", "species_relocator": "veterinarian", "current_catcher": "pilot",
}
const CRAFT_JOBS := {
	"fisher": "fishery", "herder": "range", "miner": "mine", "glassblower": "glass",
	"official": "council", "hotel_worker": "lodge", "weaver": "loom", "meteorologist": "research",
}

const TALES := {
	"neighbour/Nila": [
		["I take the bread over the high bridge to the café. Know that climb?", "Going up, I hug the basket. Coming down, I try to beat it to the café!"],
		["Ever held a loaf right up to your ear?", "The crust crackles all the way to the café."],
	],
	"neighbour/Vesi": [
		["Quick, left or right? Which way’s the next boat going to turn?", "I play that game a lot. Even if I guess wrong, I wave."],
		["A wake looks like a big letter V from the bridge.", "Try watching both tips at once. I always lose one."],
	],
	"neighbour/Min": [
		["I know a shortcut to the square. Trouble is, it misses the bakery.", "So I take the long way. Even after lunch. Especially after lunch."],
		["Know that striped window at the bakery? It’s my favourite landmark.", "I’ll say “Meet me by the clock” and then stand at the bakery wondering where you are."],
	],
	"neighbour/Yara": [
		["I like a seat by the canal at the café.", "If the conversation dries up, you can always say, “Look at that boat!”"],
		["Do your hands get in on the conversation too?", "Before I get to the good bit, I slide my cup well out of range."],
	],
	"neighbour/Timo": [
		["Want to know the time? Look up in the square.", "I look down. My feet know when it's lunchtime."],
		["I give myself exactly one minute to cross the square.", "If I’m going to get there early, I make the last three steps this small."],
	],
	"neighbour/Piri": [
		["Know how I can tell we’ve picked a good café?", "We get so wrapped up in the conversation I keep sipping from an empty cup."],
		["Want a trick for remembering names? Say the name as you wave goodbye.", "Try it on me. Piri. Two little syllables."],
	],
	"neighbour/Lumi": [
		["I don’t go out for my walk till I see the bakery windows light up.", "In the canal, the light stretches like warm dough."],
		["From the low bridge at night I see the strangest thing.", "A boat goes by upside down. By the time I look up, the real one’s halfway past."],
	],
	"neighbour/Io": [
		["One hand or two when you wave at a passing boat?", "Both, for me. From the boat I must look like a windmill on the bridge."],
		["There you are! Which bridge do you like better?", "I go out on the low one and back on the high one. You’d swear it was a different lagoon."],
	],
	"ranger/Fern": [
		["That raven above the board, have you two met?", "I give him a nod before every round. Can’t seem to break the habit."],
		["Three bridges in a loop. You’d have to work pretty hard to get lost.", "I manage it now and then. I get to thinking, and there’s that raven again."],
	],
	"ranger/Tess": [
		["Can you smell the stores down by the wharf?", "Rope, timber… and if I’m hungry, whatever I fancy for supper."],
		["I count sacks in pairs. Left, right, left, right.", "Then I catch myself marching all the way back."],
	],
	"ranger/Nox": [
		["Those five lamps count the moths we bring down. Guess what I count.", "Seconds. How many I can go without blinking."],
		["Once I spot a closed bud through the Bloom finder, I can’t take my eye off the lens.", "Then it’s just me and that first petal. Which of us is going to move first?"],
	],
	"ranger/Rue": [
		["At night I start my round on the bridge I usually take last.", "I know exactly where Raven lodge is. Then that beak comes into view and I think, oh, am I here already?"],
		["Walk a few steps with me. Softly, so we can hear the bridge.", "I know every creak on my own. With two of us I lose my place."],
	],
	"botanist/Ibis": [
		["Have you ever tried to draw a ray just as it turns?", "No matter where I start, I end up with a blanket."],
		["The big rays hunt by the basalt off the pier.", "I could watch for hours. My elbows disagree."],
	],
	"botanist/Rue": [
		["You can scan the pollen cup above the orchid.", "I always hold my breath. One sneeze…"],
		["See that dust all over my notes? Orchid pollen.", "I can find the orchid page with my eyes shut. It makes my nose itch."],
	],
	"botanist/Theo": [
		["Whether you order a sample at the lab or down on the quay, it comes off the same shelf.", "So I carry labels for both. Guess which pocket I keep them in.", "Whichever side’s away from the water. Oh. I’ve turned round."],
		["Look at the curve of an orchid petal. Ever seen that same curve on a ray’s fin?", "I catch myself tracing it in the air when I’m thinking."],
	],
	"botanist/Uma": [
		["Pick a destination at the telescope. See how both halves of the roof turn with it?", "Sometimes I’m so busy watching the roof I forget the eyepiece."],
		["I look up from a speck in a sample tube and there’s the whole sky.", "Then it’s back to the speck. By evening my eyes have travelled further than my feet."],
	],
	"citizen/Neri": [
		["First thing I read in a survey report? The last page.", "I want to know they got home. Once I know that, I can enjoy the view along the way."],
		["Between the hall and the archives, I stop by the sphere.", "I pick one tiny spot and wonder who lives there."],
	],
	"citizen/Pia": [
		["I collect hellos at the forum. Just walking across, you hear all sorts.", "My favourite’s the one you can’t hear. A little nod, then a grin from ear to ear."],
		["I rehearse my questions all the way to the hall. Every word.", "Then I open my mouth and out comes a question I’ve never heard before."],
	],
	"citizen/Fenn": [
		["How far from the pier to the garden? Two tunes, give or take.", "Well, one tune. I hum it twice."],
		["Ever noticed how a tune changes going uphill?", "Mine gets a lot more rests."],
	],
	"citizen/Rui": [
		["For a map, I head to the archives. For a good story, I go to the forum.", "On the way back I work out where to point on the map when it’s my turn to tell it."],
		["See that little island on the sphere? I could cover it with the tip of my pencil.", "Now try fitting all the paths you know on that little patch."],
	],
	"citizen/Orla": [
		["See those tiny worlds turning? I’ve picked a favourite.", "The slowest one. Somebody’s got to cheer it on."],
		["Three regions fit on that sphere.", "I can barely fit one on the back of an envelope."],
	],
	"citizen/Eli": [
		["The old springs feed this fountain. Listen to the water for a moment.", "I try to hear one splash to the very end. Another always cuts in."],
		["Give me a good book and a seat by the fountain and I’m in no hurry.", "Unless the wind turns. Then I’ve got about two seconds to finish the page before it turns that too."],
	],
	"citizen/Mara": [
		["My favourite part of an Iris ticket? It gets you back, too.", "I do like the sound of that word. Back."],
		["When I walk to the pier, I try out names from the atlas.", "Some you have to whisper. Others you want to sing."],
	],
	"citizen/Kai": [
		["By the landing pad there are two ways down to the lake, one through each gate.", "Some days I don’t decide which one till I’m right between them."],
		["I make a point of taking tiny steps through the garden.", "Otherwise my feet make it to the hall while I’m still back at the lake."],
	],
	"neighbour": [
		["I tell the time by the clock in the square.", "And then I forget it crossing the canal."],
		["There’s a seat by the canal I’m rather fond of.", "Sit still and the whole lagoon moves past you."],
	],
	"ranger": [
		["Each bridge sounds a little different to me.", "Three bridges make a fine little song."],
		["There's a trick to a long patrol.", "Put the nicer sock on your less happy foot."],
	],
	"botanist": [
		["I use little arrows in the margins to show where my notes continue.", "At the bottom of the page, two of them point straight at each other."],
		["The orchid, the rays, the telescope, the lab… Of those four, I know which one I’d scan first.", "Ask me again tomorrow, though, and I’ll pick a different one."],
	],
	"citizen": [
		["I like to look at the sphere from the other side.", "It puts somebody else's home in the middle."],
		["When I’ve got too much on my mind, I take the long way past the fountain.", "Halfway round, all I can think about is which way the spray’s going to blow."],
	],
	"ferry": [
		["On the ferry I sit facing the way we came.", "That buys me a few more waves goodbye."],
		["My ticket goes where I can check it with one little pat.", "Every single time, I pat the other pocket first."],
		["There’s a moment on every crossing I’d hate to miss.", "When the pier’s small enough to pick up between finger and thumb."],
	],
	"passenger": [
		["I keep telling myself I’ll stay awake for the best bit of the view.", "If only the ship wouldn’t hum quite so softly…"],
		["I usually take an aisle seat if I can.", "The captain might stop for a chat. Like now."],
		["Do you unpack the minute you get home?", "I let my bag get a good night’s sleep first. It’s had a long trip too."],
	],
	"port": [
		["Ever watch two people spot each other in a crowd at Arrivals?", "They walk nearly all the way. Then, with three steps left, they run. Suitcases and all."],
		["You could blindfold me and I’d still know a station by its hum.", "Takes half a day off before it stops ringing in my ears."],
		["I can tell at a glance who’s about to ask me the way.", "They turn till the tip of their nose lines up with the arrow on the sign."],
	],
	"specialist": [
		["A window is all I need for a long journey.", "I sketch the view on my palm with a finger."],
		["The last thing I pack is my favourite tool.", "As soon as the bag’s shut, I need that tool for one last little job."],
		["You can tell a lot about a place by the first question people ask when they get there.", "In my case, you’d better stick around for the answer. I always ask where to get breakfast."],
	],
	"worker": [
		["I start the day with my tools lined up in order of size.", "By evening my favourites have all worked their way to the front."],
		["When I'm stuck I wash my hands.", "The answer usually comes halfway through drying them."],
		["I whistle when my hands are busy.", "If I miss a note I have to start the whole song again."],
	],
	"crew": [
		["I like the hush just after I’ve read the last log entry to the next watch.", "We lean over the page together and check the figures one last time."],
		["When I hear a loose rattle, I check my pockets first.", "Saves a lot of crawling around on the floor."],
		["I know a good crew by the way they pass a cup.", "Handle first. Even half asleep."],
	],
	"settler": [
		["The first thing I'd find a place for is a hook.", "Somewhere to hang my coat and say I'm home."],
		["I keep trying to guess where the first footpaths will appear.", "I’ll bet the first corner we cut is on the way to the kitchen."],
		["I measure a room with my arms wide open.", "If I can turn around, there's room to dance."],
	],
	"guest": [
		["I’m so keen to say hello first that I open my mouth long before we’re in earshot.", "So I turn it into a yawn. Oh, now I really do need to yawn."],
		["I only remember half the tune I keep whistling.", "I make up the rest as I go. That half gets better every time."],
		["Want to know what I never leave home without?", "An empty pocket. Just in case."],
	],
	"port/0": [
		["All the way to Arrivals I rehearse a lovely little speech.", "The door opens and all that comes out is “HELLO!”"],
		["When I hear the piano in Arrivals, I let it do the welcoming.", "I can fit my whole speech in the gap between tunes. With time to spare."],
	],
	"port/7": [
		["I’m supposed to sketch the whole coastline of Glass Atoll.", "First thing I draw? Two little bridges. Then I give them an island to stand on."],
		["Have you seen those spotless maps up in the loft?", "Mine grow whole new islands every time I use the eraser."],
	],
	"port/8": [
		["Know the sound I wait for at the freight desk?", "That little clunk when the lid fits a crate packed to the brim."],
		["I’ve got a running bet with the scales. I have to name the weight before I look.", "I do all right till somebody brings in a crate of ore."],
	],
	"sella": [
		["Can you tell which of these two little trees will bear red apples?", "That one. I picked it out. The one with the golden apples was Nila’s choice."],
		["I keep shifting the little one out of the sun.", "Listen to me. “The little one.” As if the other one’s all grown up."],
	],
	"engineer": [
		["The arm? It’s holding up, Captain.", "I’ll keep it still till we get to the clinic at Lantern Biostation."],
	],
	"crewmate": [
		["You’ve no idea what a relief it was to pick up your signal.", "Keep talking, will you? I could listen to another voice for hours."],
	],
	"survivor": [
		["Captain, could we talk about something ordinary for a minute?", "What do you have for breakfast when you’re home?"],
	],
	"field": [
		["Water, sand, pollen… See? I’ve counted off all three on my fingers again.", "And every time the lab asks for two, so I have to put one finger back up."],
		["Know what I like about this sample case? The catch goes click, just like that.", "If anyone asks, I’m just double-checking it."],
	],
	"job/botanist": [
		["I like cuttings that lean a little.", "They remember which way the light came in."],
		["You can spend all day waiting for a new leaf to open.", "Turn your back to put the watering can down and there it is, wide open."],
	],
	"job/fitter": [
		["I know a dozen different sounds a pump can make.", "My favourite’s that low, steady hum. I could fall asleep to it."],
		["I sort spare sealing rings on my fingers, from little finger to thumb.", "For a minute I’m wearing more rings than anyone in town."],
	],
	"job/cartographer": [
		["My pencil slows to a crawl wherever the water gets shallow.", "I can almost feel a pilot leaning over my shoulder, checking the figures."],
		["The hardest part of a map is the lettering.", "Why do the smallest islands get the longest names?"],
	],
	"job/baker": [
		["My favourite loaf is the crooked one.", "More corners to pinch off while it's warm."],
		["I can dust a whole bench with flour in one sweep.", "And the tip of my nose. Every time."],
	],
	"job/courier": [
		["I keep the corners of letters tucked in.", "Someone might have drawn a tiny heart there."],
		["I have a soft spot for envelopes where the address wanders uphill.", "I picture somebody on a long trip, writing on one knee. Then the boat takes a turn."],
	],
	"job/astronomer": [
		["Want to see a really faint star? Look just a little to one side of it.", "There it is. Look straight at it again and… where’d it go?"],
		["My favourite moment at the telescope starts with what looks like one star.", "You ease it into focus and a sliver of darkness appears between two stars."],
	],
	"craft/fishery": [
		["I can mend a net with my eyes nearly shut.", "A hole in my sock, though…"],
	],
	"craft/nursery": [
		["The smallest pot gets the best spot in the nursery.", "I remember how hard it is to see over tall neighbours."],
	],
	"craft/range": [
		["I can tell who’s beside me in the herd just by the sound of chewing.", "Some chew fast, some take all day. One stops to listen the minute I stop talking."],
	],
	"craft/lodge": [
		["A guest can forget which door is theirs.", "But they always remember the way to breakfast."],
	],
	"craft/mine": [
		["A little ore dust always gets into my cuffs.", "In the light it looks like I've sewn on stars."],
	],
	"craft/research": [
		["I keep a page for what I couldn't explain.", "It's the first one I turn to in the morning."],
	],
	"craft/glass": [
		["See that tiny bubble in the side of my glass cup? It’s why this one’s my favourite.", "I blew that cup. There’s still a little of my breath in there."],
	],
	"craft/coolant": [
		["After a shift with the pump, my thumb keeps tapping out the rhythm.", "I’ll be stirring my tea and there it goes against the cup."],
	],
	"craft/loom": [
		["See the bends in the stripes I weave? Those are the old paths I used to walk.", "One more bend in the thread and I’m nearly home."],
	],
	"craft/homes": [
		["When I slice a loaf, I cut the first piece good and thick.", "Around here we save it for whoever knocks."],
	],
	"craft/council": [
		["My handwriting gets much prettier when I fill in the names on a form.", "Everybody reads their own name twice. I want it to look nice both times."],
	],
	"craft/exchange": [
		["One length of string does the whole parcel. See that loop in the knot?", "Even with your hands numb from the cold, you can hook a finger through there and pull."],
	],
	"job/surveyor": [
		["I read every label on a sample box twice.", "The first time I check the name. The second time I try to picture where they took the sample."],
	],
	"job/mechanic": [
		["I can tell how well a docking collar fits with my eyes shut.", "One soft click and I’m smiling. Can’t help it."],
	],
	"job/commuter": [
		["On the way back I always switch sides of the ferry.", "Why settle for seeing my favourite view just once?"],
	],
	"job/researcher": [
		["I write in pencil out in the field.", "A wet notebook is tricky enough without the ink running."],
	],
	"job/gardener": [
		["I crouch down till I’m nose to nose with the cuttings.", "You’d be amazed how big a new bud looks from there."],
	],
	"job/archivist": [
		["I can spend a whole break on an old timetable.", "I plan tiny journeys in the margins."],
	],
	"job/stevedore": [
		["Sometimes the handholds on a crate are wide enough for my hands even with my gloves on.", "I’d shake the hand of whoever cut those."],
	],
	"job/attendant": [
		["Ask me for directions and I’ll stand shoulder to shoulder with you before I point.", "Otherwise I say “left” and we’ve got two to choose from."],
	],
	"job/dispatcher": [
		["Even on a break I’m tracing routes on the table with my finger.", "Move my cup an inch and I’ve got a whole island in the wrong place."],
	],
	"job/clockmaker": [
		["Just one turn of that little wheel, I tell myself. Then I lose track of time.", "Go on, laugh. I make clocks for a living."],
	],
	"job/lock_keeper": [
		["I can watch the water slip past the lock gate for hours.", "There’s always one little eddy trying to sneak back the way it came."],
	],
	"table/orchard": [
		["With pear and honey in my cup I nibble my turnover very slowly.", "It takes practice to get the last bite and the last sip just right."],
	],
	"table/autumn": [
		["I always break a pumpkin bun as evenly as I can.", "One half in each hand. Go on, pick a hand."],
	],
	"table/reed": [
		["Know what goes best with rice dumplings? Reed mint.", "Warm in the cup, cool on the tongue. Every sip."],
	],
	"table/prism": [
		["Bet I can eat a crystal wafer without making a sound.", "CRUNCH. You win."],
	],
	"table/fen": [
		["Look at the colour the cloudberries leave in the bottom of my cup.", "If I turn it slowly enough, I can keep that last drop going round."],
	],
	"table/steppe": [
		["If nobody’s claimed the heel of the millet loaf, it’s mine.", "It fits so neatly in the palms of my hands."],
	],
	"table/ember": [
		["A cake straight off the hearth makes a lovely hand warmer.", "If I can keep from eating it till the other hand’s warm too."],
	],
	"place/table": [
		["I like it when we’re elbow to elbow at the table.", "You barely have to lift a dish to pass it along."],
	],
	"place/garden": [
		["I never mind waiting for someone in a garden.", "I follow a vein on a leaf with my eyes. At every fork I get to choose which way to go."],
	],
	"place/quay": [
		["I like the slow swing of a rope at the quay.", "After a while I start swaying too."],
	],
	"place/workshop": [
		["I can lose a whole afternoon clearing my workbench.", "I pick something up to put it away and think, “I could finish this in five minutes.”"],
	],
	"place/gallery": [
		["When I watch someone work, I keep an eye on their hands.", "Next thing I know, my own hands are trying out a trick I’ve just picked up."],
	],
	"fish": [
		["See that one? I’m trying to keep my eye on it.", "Oh, I blinked. Back to the beginning."],
	],
	"tank": [
		["An empty tank’s fun. You can fill it with anything you like in your head.", "I’m thinking one very small fish with a ridiculously grand tail."],
	],
	"water": [
		["I could finish this water in one gulp.", "But as long as there’s a sip left, I’ve got a good excuse to stay on my feet."],
	],
	"meal": [
		["Sometimes all it takes is the smell of a hot meal.", "For a second I’m back in my own kitchen, wondering what I came in for."],
	],
	"activity/watching_boats": [
		["I pick out one ripple behind a boat and follow it as far as I can.", "How long do you reckon it lasts after I lose sight of it?"],
	],
	"activity/at_the_bakery": [
		["I slow down by that striped window for the smell of fresh bread.", "One more deep breath and I’ll go. Well, maybe two."],
	],
	"activity/meeting_friends": [
		["At the café I sit where I can see my friends come in.", "There’s that second when they spot you and their whole face lights up."],
	],
	"activity/on_the_square": [
		["Can you see the hour hand moving on that clock?", "I watch it for ages. Then I look away for a second and it’s moved."],
	],
	"activity/taking_bread_to_the_cafe": [
		["That bread warms my hands right through the basket.", "I almost wish the bridge were a little longer."],
	],
	"job/farmer": [
		["I rub a few grains between my palms.", "My hands smell of the field all the way home."],
	],
	"job/beekeeper": [
		["I can spend ages watching one bee choose a flower.", "I'm like that at a pastry counter."],
	],
	"job/mushroom_grower": [
		["I think mushroom caps look like tiny umbrellas.", "Just the right size for a beetle."],
	],
	"job/diver": [
		["I love the way light moves underwater.", "Even a stone looks like it's breathing."],
	],
	"job/aquafarmer": [
		["I lean over to watch the fish till the tip of my nose nearly touches the water.", "Then one comes up for a good look at me. Who’s watching whom here?"],
	],
	"job/cook": [
		["Want to know how I tell if they like the food? I listen.", "Just for a moment after the first bite, the whole table goes quiet."],
	],
	"job/miller": [
		["I brush the flour off my sleeves before I go home.", "There's always a little cloud left for the doorstep."],
	],
	"job/barista": [
		["I warm both hands on my first cup of coffee before I take a sip.", "My fingers wake up before I do."],
	],
	"job/geologist": [
		["I look for stripes in stone.", "Sometimes there's a whole landscape in one small piece."],
	],
	"job/turner": [
		["When I’m done smoothing an edge, I run a scrap of cloth over it.", "If it catches so much as a thread, I’m not done after all."],
	],
	"job/architect": [
		["I draw a table first when I sketch a room.", "Then I see how many chairs I can squeeze in."],
	],
	"job/repairer": [
		["As I take things apart, I lay the little pieces out in a ring.", "One glance at a gap in that ring and I know it’s time to look under the bench."],
	],
	"job/pilot": [
		["I know every turn on the way back, but there’s one I always look forward to.", "As soon as I come round it, I start looking for home."],
	],
	"job/shipwright": [
		["When a ship leaves the yard, I follow her with my eyes for as long as I can.", "There’s a point where I stop seeing all the separate parts and think, oh, she’s a beauty."],
	],
	"job/doctor": [
		["I like to ask how someone slept.", "Sometimes I get an entire dream in reply."],
	],
	"job/teacher": [
		["The first “why?” I can usually answer. The second takes a little thought.", "By the third, I’m pulling up a chair. Now I want to know, too."],
	],
	"job/librarian": [
		["I use scraps of paper as bookmarks.", "Sometimes I get to read an old shopping list too."],
	],
	"job/shopkeeper": [
		["Ask me what a cup’s worth and the first thing I’ll do is turn it upside down.", "There’s often a little mark on the base that tells me who made it."],
	],
	"job/tailor": [
		["I enjoy the last little snip.", "Then I step back and tilt my head. Both ways."],
	],
	"job/cleaner": [
		["I start at the far corner and work towards the door.", "Then I admire the floor before the first footprint."],
	],
	"job/musician": [
		["I collect little tunes from ordinary sounds.", "Try a spoon, a cup and a very patient neighbour."],
	],
	"job/artist": [
		["Sometimes I’ll watch a little patch of sunlight creep across a room.", "I keep thinking, just a little further and it’ll catch the rim of that cup…"],
	],
	"job/writer": [
		["I take a sentence for a walk and say it out loud a few times.", "If I keep tripping over the same word, I leave it behind."],
	],
	"job/mayor": [
		["Before a meeting I try to say my bit in one breath.", "It leaves more room to listen."],
	],
	"job/accountant": [
		["When the totals in both columns match, I get out my ruler.", "I celebrate by drawing one perfectly straight line under the lot."],
	],
	"job/guard": [
		["Most of the time I’d swear I can’t hear the clock ticking.", "Let it miss one tick, though, and I turn round to look."],
	],
	"job/tour_guide": [
		["My favourite part of showing someone around?", "When they spot something I've walked past a hundred times."],
	],
	"job/beacon_keeper": [
		["I like the pause between two flashes.", "I can close my eyes and still know when the next one comes."],
	],
	"job/rift_tuner": [
		["When two signals settle, I let my shoulders drop.", "That’s when I realise I’ve had them up round my ears."],
	],
	"job/anchor_tuner": [
		["When I’m checking a platform, I plant my boots well apart.", "If one boot’s lower than the other, I give the anchor another tweak."],
	],
	"job/veterinarian": [
		["I hold out my hand and let the animal have a good long sniff.", "When that little nose comes to rest against my palm, I can breathe again."],
	],
	"job/grove_gardener": [
		["I tap a crystal branch with my tuning fork. It’s the fork you hear first.", "I hum along to keep it company till the branch answers."],
	],
	"job/relief_crew": [
		["Before a shift I take a minute to stand still and think of nothing.", "That’s when I remember what I meant to ask the person I’m taking over from."],
	],
}

const GREETINGS := {
	"shortage": [
		"The bakery’s running short. It’s the lab supplies they need.",
		"I keep hoping the next delivery’s from the lab. The bakery could use it.",
	],
	"event/market_open": [
		"I like having the floating market open.",
	],
	"event/workshop_running": [
		"The workshop is running. I can breathe a little easier.",
	],
	"event/shared": [
		"My favourite sound after a toast is all those cups touching down.",
	],
	"event/homeward": [
		"I’m going home. I could say that all the way there.",
	],
	"event/transfer": [
		"I like that little patch of quiet between one ferry and the next.",
	],
	"event/shift": [
		"I’m on my way to work. Time for a chat before the shift starts?",
	],
	"morning": [
		"Morning! Just in time to keep me company.",
		"Morning! There, that came out almost awake.",
	],
	"day": [
		"Hello! How's your day going?",
		"Hello! Just the excuse I needed for a break.",
	],
	"evening": [
		"Evening already! Where did the day go?",
		"Evening! No rush, I’ve got a minute.",
	],
	"night": [
		"Another night owl, then?",
		"I like a quiet voice this late.",
	],
	"again": [
		"Oh, hello again!",
		"Got time for another chat? I have.",
		"Good to see a familiar face.",
		"We do keep running into each other!",
	],
	"hello": [
		"Oh, hello! Got a moment?",
		"Hello! Glad you stopped.",
		"Can I tell you something?",
		"Hello there. I was just thinking…",
	],
}


# All lookups use authored keys. Never print a raw label, address, ID, job
# or piece of speech supplied by a scene. Only the English source is public.
static func _key(value: Variant) -> String:
	if not (value is String or value is StringName):
		return ""
	return str(value).strip_edges().to_lower().replace(" ", "_").replace("-", "_")


static func _number(value: Variant) -> int:
	if value is int:
		return value
	return -1


static func _person(identity: String, kind: String, context: Dictionary) -> String:
	var index: int = _number(context.get("index", -1))
	if CAST.has(kind):
		var names: Array = CAST[kind]
		if index < 0 or index >= names.size():
			index = names.find(identity.get_file())
		return kind + "/" + str(names[index]) if index >= 0 else ""
	if kind == "port":
		for port: int in [0, 7, 8]:
			if identity == "station/%d/contact" % port:
				return "port/%d" % port
		if index in [0, 7, 8]:
			return "port/%d" % index
	if kind in ["ferry", "passenger"]:
		match identity:
			"orchard/gardener/0": return "sella"
			"lark/0": return "engineer"
			"lark/1": return "crewmate"
		if identity.begins_with("evac-") or identity.begins_with("drift-rescue/"):
			return "survivor"
		if identity.begins_with("orchard-field-"):
			return "field"
	var job: String = _key(context.get("job", ""))
	var craft: String = _key(context.get("craft", ""))
	var role: int = _number(context.get("role", context.get("job", -1)))
	if kind == "worker" and craft.is_empty() and identity.contains("/maker/"):
		craft = identity.get_file()
	if TALES.has("craft/" + craft):
		return "craft/" + craft
	if TALES.has("craft/" + job):
		return "craft/" + job
	if job.is_empty() and kind == "settler" and identity.get_file() in ["fitter", "attendant", "botany"]:
		job = identity.get_file()
	job = ALIASES.get(job, job)
	if CRAFT_JOBS.has(job):
		return "craft/" + str(CRAFT_JOBS[job])
	if TALES.has("job/" + job):
		return "job/" + job
	if role >= 0 and role < ROLES.size():
		return "job/" + str(ROLES[role])
	return ""


static func _occasion(kind: String, context: Dictionary) -> String:
	if kind == "neighbour" and _yes(context.get("shortage")):
		return "shortage"
	if kind == "passenger":
		var state: String = _key(context.get("state", ""))
		if state == "aquarium" and context.get("fish") is bool:
			return "fish" if _yes(context.fish) else "tank"
		if state in ["meal", "water"]:
			return state
	var event: String = _key(context.get("event", ""))
	if event in ["transfer", "homeward", "shift"] and kind in ["ferry", "passenger"]:
		return "event/" + event
	if event in ["market_open", "workshop_running", "shared"] \
			and kind in ["guest", "specialist", "settler", "worker", "crew"]:
		return "event/" + event
	return ""


static func _yes(value: Variant) -> bool:
	return value is bool and value


# An alias selects an anecdote, never a duty. The window seat supplies the
# manifest role directly. A cabin party label cannot identify a specialist.
static func _work_line(kind: String, person: String, context: Dictionary) -> String:
	if _yes(context.get("journey")) or _yes(context.get("autopilot")) or context.has("event"):
		return ""
	if kind == "specialist" and not context.has("job"):
		var role := _number(context.get("role"))
		if role < 0 or role >= ROLES.size() or person != "job/" + str(ROLES[role]):
			return ""
		# Leave the fitter at the blower and the baker glazing fruit.
		# The repair and bread lines describe different actions.
		match ROLES[role]:
			"botanist": return Jobs.line("botanist", "work", 1) # Watering cuttings.
			"cartographer": return Jobs.line("cartographer", "work", 1) # Shallows.
			"courier": return Jobs.line("courier", "work", 1) # Keeping papers dry.
			"astronomer": return Jobs.line("astronomer", "work", 1) # Timing the sky chart.
	if kind == "ferry" and person == "job/courier" and _yes(context.get("mail_run")) \
			and context.get("job") == "Post runner":
		return Jobs.line("postman", "work", 0)
	if kind == "port" and person == "job/dispatcher" and _yes(context.get("dispatch_duty")):
		return Jobs.line("dispatcher", "work", 0)
	return ""


static func _context(kind: String, context: Dictionary) -> String:
	var place: String = _key(context.get("place", ""))
	var biome: String = _key(context.get("biome", ""))
	if kind == "neighbour":
		var activity: String = _key(context.get("activity", ""))
		if TALES.has("activity/" + activity):
			return "activity/" + activity
	# Table Isle is an island group. Only a supper uses the table setting.
	if CAST.has(kind):
		return ""
	if place == "table" and TALES.has("table/" + biome):
		return "table/" + biome
	if TALES.has("place/" + place):
		return "place/" + place
	return ""


static func _opening(context: Dictionary, occasion: String, turn: int) -> String:
	if GREETINGS.has(occasion) and turn % 2 == 0:
		return occasion
	var hour: Variant = context.get("hour")
	if (hour is float or hour is int) and hour >= 0 and hour < 24 and turn % 2 == 0:
		if hour < 5 or hour >= 22:
			return "night"
		if hour < 12:
			return "morning"
		if hour < 17:
			return "day"
		return "evening"
	if turn == 0:
		return "hello"
	return "again" if turn % 3 == 1 else ""


static func mood(identity: String, kind: String, visit: int) -> String:
	if kind == "passenger" and identity in Siskin.RIDERS:
		return "warm" if identity == Siskin.RIDERS[0] else "quiet"
	if identity in ["lark/0", "lark/1"] or identity.begins_with("evac-") or identity.begins_with("drift-rescue/"):
		return "worried" if visit <= 0 else "quiet"
	var tone := (kind + "/" + identity).hash() % MOODS.size()
	return MOODS[(tone + maxi(visit, 0) % MOODS.size()) % MOODS.size()]


static func pages(identity: String, kind: String, visit: int, context: Dictionary = {}) -> Array:
	if kind not in KINDS:
		kind = "guest"
	var turn := maxi(0, visit)
	if kind == "passenger" and identity in Siskin.RIDERS:
		return Siskin.cabin_lines(identity, turn)
	var speaker_hash := (kind + "/" + identity).hash()
	var person := _person(identity, kind, context)
	var local := _context(kind, context)
	var occasion := _occasion(kind, context)
	var personal: Array = TALES.get(person, [])
	var shared: Array = TALES[kind]
	# Peers in the same trade can start with different anecdotes. Keep this
	# order when the same specialist goes from the cabin to the quay.
	if personal.size() == 2 and (person.begins_with("job/") or person == "field") and identity.hash() % 2 == 1:
		personal = [personal[1], personal[0]]
	var tale: Array
	# A named introduction is heard only once. Follow it with a personal
	# sequel, then rotate through local stories in this speaker's order.
	if turn < personal.size():
		tale = personal[turn]
	else:
		var offset := turn - personal.size()
		var count := shared.size() + int(not personal.is_empty())
		var slot := offset % count
		if TALES.has(occasion) and offset % 3 == 0:
			tale = TALES[occasion][0]
		elif slot == shared.size():
			tale = personal.back()
		elif not local.is_empty() and slot == 0:
			tale = TALES[local][0]
		else:
			tale = shared[(speaker_hash + slot) % shared.size()]
	var result: Array = []
	var hello := _opening(context, occasion, turn)
	if person in ["engineer", "crewmate", "survivor"]:
		hello = ""
	elif hello == "hello" and (CAST.has(kind) or person.begins_with("port/") or kind == "guest"):
		hello = ""
	elif hello == "again" and (personal.size() == 2 or TALES.has(occasion)):
		hello = ""
	if tale.size() == 2 and GREETINGS.has(hello):
		var options: Array = GREETINGS[hello]
		var start := (speaker_hash + (turn >> 1) % options.size()) % options.size()
		result.append(Language.t(options[start], DOMAIN))
	# One quiet return after the personal stories. Preserve the greeting
	# and replace the whole anecdote with a line already translated by Jobs.
	if turn > 0 and turn == personal.size() and occasion.is_empty() and person.begins_with("job/"):
		var work := _work_line(kind, person, context)
		if not work.is_empty():
			result.append(work)
			return result
	for line: String in tale:
		result.append(Language.t(line, DOMAIN))
	return result
