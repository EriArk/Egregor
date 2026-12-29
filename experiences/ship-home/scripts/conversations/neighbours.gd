# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Free conversation only. The caller owns presence, quest dialogue, the
## profile's visit counter and the speaker's voice. No scene or world RNG.
const Language = preload("../game_language.gd")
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
		["Know the high bridge? I carry bread over it to the café.", "Uphill, I hug the basket. Downhill, it races me!"],
		["Ever held a loaf right up to your ear?", "The crust crackles all the way to the café."],
	],
	"neighbour/Vesi": [
		["I like to guess which way a boat will turn.", "If I get it wrong, I wave anyway."],
		["A wake looks like a big letter V from the bridge.", "I try to follow both ends at once. Go on, try it."],
	],
	"neighbour/Min": [
		["I take the long way to the square. Past the bakery.", "Even when I'm full. Especially then."],
		["That striped window is my favourite landmark.", "If I say “meet by the clock”, I end up there anyway."],
	],
	"neighbour/Yara": [
		["I like a seat by the canal at the café.", "There's always something to point at if you run out of words."],
		["Do you talk with your hands too?", "I push my cup out of reach before a good story."],
	],
	"neighbour/Timo": [
		["Want to know the time? Look up in the square.", "I look down. My feet know when it's lunchtime."],
		["I try to cross the square in exactly a minute.", "It's those last three tiny steps that give me away."],
	],
	"neighbour/Piri": [
		["What makes a good café? I'll tell you.", "You can sit for ages with an empty cup and a full table of talk."],
		["A little trick for remembering a name. Say it when you wave goodbye.", "Mine's Piri. Nice and short, see?"],
	],
	"neighbour/Lumi": [
		["I take my walks when the bakery windows start to glow.", "In the canal, the light stretches like warm dough."],
		["It's funny watching boats from the low bridge at night.", "I always spot the reflection first."],
	],
	"neighbour/Io": [
		["Do you ever wave at a boat with both hands?", "I do. From up on the bridge I must look like a little windmill."],
		["There you are! Which bridge do you like better?", "Out on the low one, back on the high. Two lagoons in one walk."],
	],
	"ranger/Fern": [
		["Have you seen the raven over the board?", "I nod to it before every round. Old habit."],
		["Three bridges, one loop. Hard to get lost.", "Unless you stop to think. I do that a lot."],
	],
	"ranger/Tess": [
		["I like the smell of the stores by the wharf.", "Rope, wood… and whatever I'm hoping for at supper."],
		["I count sacks in pairs. Left, right, left, right.", "Then I catch myself marching all the way back."],
	],
	"ranger/Nox": [
		["Five lamps to count moths. Guess what I count?", "How long I can watch without blinking."],
		["With the lens I look for blooms that are still closed.", "I like the moment just before a petal lets go."],
	],
	"ranger/Rue": [
		["On night patrol I walk the bridges the other way round.", "The lodge feels like a surprise that way."],
		["I like to tread softly and listen to the bridge.", "It sounds different with two of us."],
	],
	"botanist/Ibis": [
		["Ever watched a ray turn?", "I try to draw it. I always end up drawing a blanket."],
		["The big rays hunt by the basalt off the pier.", "I could watch for hours. My elbows disagree."],
	],
	"botanist/Rue": [
		["You can scan the pollen cup above the orchid.", "I always hold my breath. One sneeze…"],
		["Pollen clings to everything, even my notes.", "At least I know which page is about orchids."],
	],
	"botanist/Theo": [
		["The quay and our lab share samples.", "Guess which pocket I keep the dry labels in?", "The one farthest from the water, I hope."],
		["An orchid petal and a ray's fin have something in common.", "I follow the curves with my finger when I'm thinking."],
	],
	"botanist/Uma": [
		["The roof turns with the telescope.", "Sometimes I forget to look through the lens."],
		["I go from tiny samples to the whole sky and back.", "My eyes get a good stretch."],
	],
	"citizen/Neri": [
		["I read survey reports backwards.", "Once I know how it ends, I can enjoy the scenery."],
		["Between the hall and the archives, I stop by the sphere.", "I pick one tiny spot and wonder who lives there."],
	],
	"citizen/Pia": [
		["At the forum I listen for all the ways people say hello.", "My favourite? A little nod, then a big grin."],
		["I practise my questions on the way to the hall.", "Then I get there and ask something else entirely."],
	],
	"citizen/Fenn": [
		["I like that stretch from the pier to the garden.", "Just long enough to hum a tune twice."],
		["Ever noticed how a tune changes going uphill?", "Mine gets a lot more rests."],
	],
	"citizen/Rui": [
		["At the archives I like the maps. At the forum, the stories.", "I try to fit the two together on the walk between them."],
		["See how small the islands look on the sphere?", "Imagine drawing every path you know on one."],
	],
	"citizen/Orla": [
		["I like to watch the little worlds go round.", "I pick the slowest one. It needs someone cheering it on."],
		["Three regions fit on that sphere.", "I can barely fit one on the back of an envelope."],
	],
	"citizen/Eli": [
		["Old springs feed the fountain here.", "I try to hear where one splash ends and the next begins."],
		["The fountain is my favourite place to read.", "Unless the wind turns. Then I read very fast."],
	],
	"citizen/Mara": [
		["A ticket on the Iris covers the way back too.", "I like the sound of that. Back."],
		["When I walk to the pier, I try out names from the atlas.", "Some you have to whisper. Others you want to sing."],
	],
	"citizen/Kai": [
		["Two gates by the landing pad lead down to the lake.", "I'm fond of having a choice, even on a short walk."],
		["I slow down in the garden on purpose.", "Otherwise my feet are in the hall and my head's still by the lake."],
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
		["I draw little arrows in the margins of my notes.", "By the end of the page they're pointing at each other."],
		["Four things to scan and I have a favourite.", "Ask me tomorrow and it'll be a different one."],
	],
	"citizen": [
		["I like to look at the sphere from the other side.", "It puts somebody else's home in the middle."],
		["Sometimes I take the long way past the fountain.", "It's a good place to let a difficult thought float away."],
	],
	"ferry": [
		["On a ferry I like to face backwards.", "You can wave goodbye a little longer."],
		["I keep my ticket where I can feel it.", "Then I pat the wrong pocket. Every time."],
		["Which part of a crossing do you like best?", "For me it's when the pier starts to look like a toy."],
	],
	"passenger": [
		["I try to stay awake for the view.", "But there's something about the hum of a ship…"],
		["I like a seat on the aisle.", "Best chance of a chat with the captain."],
		["Do you unpack as soon as you get home?", "I let my bag sleep it off first."],
	],
	"port": [
		["I love watching people meet at the station.", "That last little run. Even with all the luggage."],
		["Every station has its own hum.", "It takes me a while to stop hearing it on my days off."],
		["I can tell when someone needs directions.", "They turn their whole body to read a sign."],
	],
	"specialist": [
		["A window is all I need for a long journey.", "I sketch the view on my palm with a finger."],
		["The hardest thing to pack is a favourite tool.", "I keep thinking of one last use for it."],
		["I learn a new place by the questions people ask.", "My first one's always about breakfast."],
	],
	"worker": [
		["I arrange my tools from big to small.", "By the end of the day they're in order of how much I like them."],
		["When I'm stuck I wash my hands.", "The answer usually comes halfway through drying them."],
		["I whistle when my hands are busy.", "If I miss a note I have to start the whole song again."],
	],
	"crew": [
		["I like the quiet part of a shift change.", "Two people looking at the same thing, just to be sure."],
		["When I hear a loose rattle, I check my pockets first.", "Saves a lot of crawling around on the floor."],
		["I know a good crew by the way they pass a cup.", "Handle first. Even half asleep."],
	],
	"settler": [
		["The first thing I'd find a place for is a hook.", "Somewhere to hang my coat and say I'm home."],
		["I like to think about where the paths will be.", "I bet the first shortcut will be to the kitchen."],
		["I measure a room with my arms wide open.", "If I can turn around, there's room to dance."],
	],
	"guest": [
		["I like being the first to say hello.", "Oh! I nearly forgot. Hello!"],
		["I keep trying to whistle a tune I half remember.", "The other half is getting better every time."],
		["Want to know what I never leave home without?", "An empty pocket. Just in case."],
	],
	"port/0": [
		["I practise my welcomes on the way to Arrivals.", "Then a door opens and out comes a great big “Hello!”"],
		["My favourite welcome is a piano playing somewhere nearby.", "I save my speech for the pause between tunes."],
	],
	"port/7": [
		["A scout should draw the whole coast, I know.", "But I always start with the bridges of Glass Atoll."],
		["Maps look so neat up in the loft.", "Mine have little islands of eraser crumbs."],
	],
	"port/8": [
		["The best sound at the freight desk?", "A lid settling perfectly on a full crate."],
		["I like to guess the weight before I read the scales.", "The ore almost always wins."],
	],
	"sella": [
		["I keep counting the leaves on these two little apple trees.", "Nila likes the red apples best."],
		["I'm trying to keep the little one in the shade.", "Funny how I think of one as the little one."],
	],
	"engineer": [
		["My arm's holding up, Captain.", "I'll rest it till we reach the clinic at Lantern Biostation."],
	],
	"crewmate": [
		["I'm glad we picked up your signal.", "I could listen to another voice for hours right now."],
	],
	"survivor": [
		["Can we talk about something ordinary, Captain?", "Like what you'd have for breakfast back home."],
	],
	"field": [
		["Water, sand, pollen… I always count three on my fingers.", "And the lab only wants two of them at a time."],
		["I like the click of a field case closing.", "I usually check it twice just to hear it again."],
	],
	"job/botanist": [
		["I like cuttings that lean a little.", "They remember which way the light came in."],
		["A new leaf takes forever to unfold.", "Unless I turn my back for a minute."],
	],
	"job/fitter": [
		["A pump can make a dozen different noises.", "My favourite is the one you can fall asleep to."],
		["I sort spare seals by slipping them on my fingers.", "For a minute I have the fanciest hands in town."],
	],
	"job/cartographer": [
		["My pencil always slows down at the shallows.", "That's where I picture a pilot leaning closer."],
		["The hardest part of a map is the lettering.", "Why do the smallest islands get the longest names?"],
	],
	"job/baker": [
		["My favourite loaf is the crooked one.", "More corners to pinch off while it's warm."],
		["I dust the bench with flour in a big arc.", "Somehow my nose is always in the way."],
	],
	"job/courier": [
		["I keep the corners of letters tucked in.", "Someone might have drawn a tiny heart there."],
		["I like delivering a letter with a wobbly address.", "I imagine someone writing on a knee on a long ride."],
	],
	"job/astronomer": [
		["I like faint stars best.", "You have to give your eyes time to meet them."],
		["Some stars only look single from a distance.", "I love that moment when one becomes two."],
	],
	"craft/fishery": [
		["I can mend a net with my eyes nearly shut.", "A hole in my sock, though…"],
	],
	"craft/nursery": [
		["The smallest pot gets the best spot in the nursery.", "I remember how hard it is to see over tall neighbours."],
	],
	"craft/range": [
		["I know the herd by the way they chew.", "Fast, slow, and the ones who stop to listen."],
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
		["My favourite cup has a tiny bubble in the glass.", "A little breath of mine, still there."],
	],
	"craft/coolant": [
		["I tap out the beat of a pump with my thumb.", "Even when I'm stirring my tea."],
	],
	"craft/loom": [
		["When I weave stripes I follow the old paths.", "A turn of the thread and I'm almost home."],
	],
	"craft/homes": [
		["I cut the first slice a little thicker.", "Around here we save it for whoever knocks."],
	],
	"craft/council": [
		["I like to write names in my best hand.", "It's the one bit everybody reads twice."],
	],
	"craft/exchange": [
		["I can tie a parcel with one long piece of string.", "I leave a loop for cold fingers."],
	],
	"job/surveyor": [
		["I read every label on a sample box twice.", "Once for work. Once to imagine the place."],
	],
	"job/mechanic": [
		["A docking collar ought to fit like a good lid.", "One soft click. That's my kind of music."],
	],
	"job/commuter": [
		["I sit on a different side of the ferry each way.", "That way I get to see my favourite view twice."],
	],
	"job/researcher": [
		["I write in pencil out in the field.", "A wet notebook is tricky enough without the ink running."],
	],
	"job/gardener": [
		["I like to check a cutting at eye level.", "A tiny bud looks enormous from down there."],
	],
	"job/archivist": [
		["I can spend a whole break on an old timetable.", "I plan tiny journeys in the margins."],
	],
	"job/stevedore": [
		["I like a crate with a good handhold.", "You can tell who thought about the next pair of hands."],
	],
	"job/attendant": [
		["If I point the way, I turn to face the same way as you.", "Then my left is your left. Much easier."],
	],
	"job/dispatcher": [
		["I draw routes with a finger when I'm thinking.", "Sometimes my cup becomes a whole island."],
	],
	"job/clockmaker": [
		["I can lose track of time watching a wheel turn.", "Yes, I know. A clockmaker!"],
	],
	"job/lock_keeper": [
		["I like to watch the water at a gate.", "There's always one little curl going its own way."],
	],
	"table/orchard": [
		["With pear and honey I take tiny bites of my turnover.", "I want the last sip and the last bite to meet."],
	],
	"table/autumn": [
		["I pull pumpkin buns apart right down the middle.", "Half for each hand. Easier to share that way."],
	],
	"table/reed": [
		["I like reed mint with rice dumplings.", "Even a warm sip feels cool."],
	],
	"table/prism": [
		["I try to eat a crystal wafer quietly.", "Crunch! So much for that."],
	],
	"table/fen": [
		["Cloudberries leave the prettiest colour in a cup.", "I turn mine slowly to watch the last drop run."],
	],
	"table/steppe": [
		["Give me the heel of the millet loaf any day.", "It's the perfect shape to cradle in both hands."],
	],
	"table/ember": [
		["I warm my fingers on a hearth cake.", "It’s hard to wait till the other hand gets a turn."],
	],
	"place/table": [
		["I like a crowded table.", "Nobody has to reach far to pass you something."],
	],
	"place/garden": [
		["A garden is a lovely place to wait.", "I pick a leaf and follow its veins with my eyes."],
	],
	"place/quay": [
		["I like the slow swing of a rope at the quay.", "After a while I start swaying too."],
	],
	"place/workshop": [
		["I can spend ages tidying a workbench.", "I keep finding things I want to finish."],
	],
	"place/gallery": [
		["I love watching another pair of hands work.", "There's always a little trick I haven't seen before."],
	],
	"fish": [
		["I'm trying to follow just one fish.", "I blink, and I have to start all over."],
	],
	"tank": [
		["A quiet tank leaves plenty to the imagination.", "I'd put a tiny fish with a very grand tail in here."],
	],
	"water": [
		["I take my water in little sips.", "It's a good excuse to stretch my legs a bit longer."],
	],
	"meal": [
		["I like a bit of home in a packed lunch.", "Just warming it up brings the whole kitchen back."],
	],
	"activity/watching_boats": [
		["I look at the water just behind the boats.", "How long do you think a ripple lasts?"],
	],
	"activity/at_the_bakery": [
		["I always slow down by the striped window.", "Just one more breath before I go."],
	],
	"activity/meeting_friends": [
		["The best seat at the café faces the door.", "You get to see a smile start."],
	],
	"activity/on_the_square": [
		["Look at the slow hand on the clock.", "I keep trying to catch it moving."],
	],
	"activity/taking_bread_to_the_cafe": [
		["The basket keeps my hands warm.", "I almost wish the bridge were a little longer."],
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
		["I can stare into the water until my nose nearly touches it.", "I wonder who's watching whom."],
	],
	"job/cook": [
		["I can tell when someone likes the food.", "There's a tiny pause after the first bite."],
	],
	"job/miller": [
		["I brush the flour off my sleeves before I go home.", "There's always a little cloud left for the doorstep."],
	],
	"job/barista": [
		["I warm my hands around the first cup of coffee.", "My fingers wake up before I do."],
	],
	"job/geologist": [
		["I look for stripes in stone.", "Sometimes there's a whole landscape in one small piece."],
	],
	"job/turner": [
		["I like an edge that's been smoothed just enough.", "It's a little kindness to the next hand that touches it."],
	],
	"job/architect": [
		["I draw a table first when I sketch a room.", "Then I see how many chairs I can squeeze in."],
	],
	"job/repairer": [
		["I set the smallest parts in a circle.", "A missing one leaves a very obvious gap."],
	],
	"job/pilot": [
		["Even on a familiar route I have a favourite turn.", "The one where I start looking for home."],
	],
	"job/shipwright": [
		["I like the moment a ship slips away from the yard.", "All those pieces. And now it's one beautiful shape."],
	],
	"job/doctor": [
		["I like to ask how someone slept.", "Sometimes I get an entire dream in reply."],
	],
	"job/teacher": [
		["I love a question that makes me stop and think.", "Especially a small voice asking why, again."],
	],
	"job/librarian": [
		["I use scraps of paper as bookmarks.", "Sometimes I get to read an old shopping list too."],
	],
	"job/shopkeeper": [
		["I always turn a thing over before I name a price.", "There's often a little maker's mark underneath."],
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
		["I watch the same patch of light as it moves.", "I try to catch it at its prettiest."],
	],
	"job/writer": [
		["I try out sentences while I'm walking.", "If I trip over a word, out it goes."],
	],
	"job/mayor": [
		["Before a meeting I try to say my bit in one breath.", "It leaves more room to listen."],
	],
	"job/accountant": [
		["When two columns add up, I draw a very straight line.", "That's my little celebration."],
	],
	"job/guard": [
		["I notice when familiar sounds go quiet.", "Even a clock I thought I couldn't hear."],
	],
	"job/tour_guide": [
		["My favourite part of showing someone around?", "When they spot something I've walked past a hundred times."],
	],
	"job/beacon_keeper": [
		["I like the pause between two flashes.", "I can close my eyes and still know when the next one comes."],
	],
	"job/rift_tuner": [
		["When two signals settle, I let my shoulders drop.", "I never notice them creeping up to my ears."],
	],
	"job/anchor_tuner": [
		["I stand with my feet apart when I check a platform.", "I like both boots to agree on what's level."],
	],
	"job/veterinarian": [
		["I like to let an animal have a good sniff of my hand.", "When that little nose relaxes, so do I."],
	],
	"job/grove_gardener": [
		["I tap a crystal branch and wait for the second note.", "I hum the first one to keep it company."],
	],
	"job/relief_crew": [
		["Before a shift I like a minute to do nothing.", "That's when I remember the one thing I forgot."],
	],
}

const GREETINGS := {
	"shortage": [
		"The bakery is short of lab supplies.",
		"I hope the lab supplies reach the bakery soon.",
	],
	"event/market_open": [
		"I like having the floating market open.",
	],
	"event/workshop_running": [
		"The workshop is running. I can breathe a little easier.",
	],
	"event/shared": [
		"I like the moment after a toast, when the cups come down.",
	],
	"event/homeward": [
		"I'm on my way home. I like saying that.",
	],
	"event/transfer": [
		"I like a moment to myself between ferries.",
	],
	"event/shift": [
		"I'm on my way to work. There's time for a chat.",
	],
	"morning": [
		"Morning! Still waking up over here.",
		"I do like an early hello.",
	],
	"day": [
		"Hello! How's your day going?",
		"A little daytime chat suits me fine.",
	],
	"evening": [
		"Evening already? Come say hello.",
		"Evenings are made for a little chat.",
	],
	"night": [
		"Another night owl, then?",
		"I like a quiet voice this late.",
	],
	"again": [
		"Oh, hello again!",
		"Back for a little chat?",
		"Good to see a familiar face.",
		"Nice to hear your voice again.",
	],
	"hello": [
		"Oh, hello! Got a moment?",
		"I'm glad you stopped to talk.",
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
	if identity in ["lark/0", "lark/1"] or identity.begins_with("evac-") or identity.begins_with("drift-rescue/"):
		return "worried" if visit <= 0 else "quiet"
	var tone := (kind + "/" + identity).hash() % MOODS.size()
	return MOODS[(tone + maxi(visit, 0) % MOODS.size()) % MOODS.size()]


static func pages(identity: String, kind: String, visit: int, context: Dictionary = {}) -> Array:
	if kind not in KINDS:
		kind = "guest"
	var turn := maxi(0, visit)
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
	for line: String in tale:
		result.append(Language.t(line, DOMAIN))
	return result
