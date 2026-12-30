# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Each row is one conversation. Repeat visits alternate between the two.
const LINES := {
	"Pip": [["Smell the honey? That’s a pear. A good one lets you know before you even pick it up.", "I had six this morning. Now I have five pears and a very good breakfast."], ["Settle something for me. Does a tomato count as fruit?", "And would six count as lunch? I’m packing mine now."]],
	"Moru": [["This bolt of blue cloth used to be twice as long.", "Sold it? No, that’s how long a scarf has to be to go round me twice."], ["Here, try this wool on your cheek. That’s how we test it.", "Soft, isn’t it? My two experts agree. Left cheek and right."]],
	"Nim": [["I've tucked a seed into every pocket of my apron.", "Come spring, please remind me to empty my pockets before laundry day."], ["Mind the lavender, there’s a bee asleep in it.", "I’ve moved the price tag to the next pot. She’s paid up till noon."]],
	"Bram": [["See that corner of the awning trying to take off?", "I tied my biggest book of knots to it. Never got so much use out of a book."], ["I leave this aisle wide enough for two carts.", "Or one friend telling a story with both hands."]],
	"Tavi": [["I’ve got till the kettle boils to count all the pigeons.", "Seven. Eight if that fat one’s two pigeons sharing a coat."], ["The fountain makes a fine clock.", "When the spray reaches my chair, it's time to move my chair."]],
	"Oru": [["One of my jars hums when the wind blows.", "I tuned the other two. Now my pickles sing in harmony."], ["Know what that shady spot under the table is good for?", "Cooling a pie. I tried hiding one there once. All I found later was the plate."]],
	"Moss": [["Shh. Hear the kettle sigh? That’s when you pour.", "Wait for the second whistle and the leaves start giving orders."], ["I put out a tiny cup for the steam.", "Silly, I know. But look how nicely it curls around the rim."]],
	"Wisp": [["Hold still a moment. You’ve got a thread on your shoulder.", "There. No charge. That thread escaped from my sleeve."], ["Every coat I make has a secret pocket.", "What for? That's up to whoever finds it."]],
	"Rook": [["This compass points to the nearest spoon.", "Utterly useless at sea. Quite wonderful at breakfast."], ["Have a look through this bit of blue glass. Go on.", "Even the dust’s gone up in value."]],
	"Vale": [["One square per stall on the rental plan. That coffee ring marks my desk.", "One day I’ll draw it in before the coffee gets there."], ["I like a tidy ledger. One line for each stall.", "The pigeon on the windowsill has requested a line for crumbs."]],
	"Kip": [["See the stripes on the sign? I painted those myself.", "The brush gave out halfway. See if you can tell where I switched to my tail."], ["If you hear something tapping under the counter, that's me.", "My feet know the tune before the rest of me does."]],
	"Sora": [["From the roof you can see the whole row of awnings.", "I tried counting them once. Then somebody opened a bag of millet."], ["I polished my bell till a beak appeared in it. Mine, of course.", "I bowed. So did the bird in the bell. Such lovely manners!"]],
	"Nell": [["I take the long way past the stalls on purpose.", "There's always one more good smell just around the corner."], ["Need a little peace? Try a bench in the garden.", "Sit at the sunny end. The other end squeaks loud enough to give you away."]],
	"Clover": [["Left ear, the kettle coming to the boil. Right ear, the fountain.", "I get the whole morning in stereo."], ["I was in a hurry until I saw that cloud.", "It looked like a carrot. You would've stopped too."]],
	"Finn": [["Just one lap of the park, I told myself.", "That was three laps ago. Oh, there’s another stall I meant to see!"], ["Hear those little clicks on the paving?", "New shoes. I'm getting to know them."]],
	"Lumi": [["Everyone thinks I like the cold. I like warm paving stones.", "Especially one for each foot."], ["I knitted myself a pair of mittens for the festival.", "Turns out a hot bun in each paw does the job. Good thing I’m the one selling them."]],
	"Ada": [["The tailor puts a light in the window before anyone else is up.", "I like walking past when the street is still blue."], ["I used to know every paving stone in town by sight.", "They put a new one in yesterday. We’re still on nodding terms."]],
	"Elm": [["I bought a bell so I'd hear my keys when they fell.", "Now when I shut the door and hear a little jingle inside, I know exactly what I left behind."], ["There’s a turn of the wind that makes the whole street smell of Moss’s tea.", "Funny how I always seem to turn with it."]],
	"Aki": [["Keep an eye on those flags along the green.", "The second I set my club down, the wind changes its mind."], ["We lost a ball in the flower bed last spring.", "Every white bud since then… For half a second I think we’ve grown another ball."]],
	"Ripple": [["Wait, the fountain’s nearly got the beat.", "Splash, splash… there! Now I can sing along."], ["That bench stays cool all afternoon.", "I've tested it very thoroughly. For science."]],
	"Stall keeper": [["This morning I turned the display to face the aisle.", "Best part of the job now, watching someone walk past smiling, then come back for another look."], ["See how I’ve put the little things in front and the tall ones behind?", "That’s the whole trick. Only took me all morning to work it out."]]
}
static func pages(speaker: String, visit: int) -> Array:
	var choices: Array = LINES.get(speaker, LINES["Stall keeper"])
	return choices[posmod(visit, choices.size())]
