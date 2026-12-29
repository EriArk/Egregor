# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The visitor owns the encounter. This catalogue only reads one authored
## letter. The desk still handles invitations, choices, resuming and filing.
const Stories=preload("../harbor_stories.gd")
const L=preload("../game_language.gd")
const DOMAIN:="letters-talk"

# Routes follow TALES[6] and TALES[7]. Each has a postcard, a recollection
# safe for either return visit, and a line pair for the filed postscript.
const LINES:={
 "chime":{
  "first":["How do you tell when an apple’s ripe?", "By the colour? I had to put a clock by the canal."],
  "again":[
   ["Mum picked the red tree. The golden one’s mine.", "How did they agree on the very same second?"],
   ["One chime, nothing. Two… thump!", "I wish I could put that sound in a letter."]],
  "routes":[
   [
    ["That little voice on the tape… it’s mine.", "How can I remember saying it if I haven’t said it yet?"],
    ["A spoon and a glass. Such a small sound.", "Funny how big it sounded out by the trees."],
    ["I said it again. Not a leaf moved.", "So I made my own noise. Crunch!"]],
   [
    ["Lemon juice! On a timetable!", "Now every blank line looks like a place to me."],
    ["They even put the bakery on that timetable.", "I’d have drawn a little loaf next to it."],
    ["Mum sits on that bench for forty seconds.", "I wonder where she goes in that time."]]
  ]
 },
 "shoal":{
  "first":["My brother says the shoal’s gone.", "Then whose little noses can I see from the jetty?"],
  "again":[
   ["Every third bell, an empty net.", "You’d think the fish could count."],
   ["Ever listened to the water under a boat?", "With a hydrophone I can shut my brother out, too."]],
  "routes":[
   [
    ["That first fish didn’t even wait for the last knot.", "That’s my kind of customer."],
    ["My brother counted fish all the way round the baskets.", "I’d love to know what the fish made of him."],
    ["Eighty, he said. Eight fish counted ten times.", "Eleven now. I counted."]],
   [
    ["Hear how quiet the boat is without that hum?", "Guess who misses it. The whole shoal."],
    ["A scrap of rubber, humming away.", "I couldn’t lead a shoal like that if I tried."],
    ["People give directions from my bucket now.", "I hardly dare move it."]]
  ]
 },
 "hem":{
  "first":["I can count to seven. I can sew a pocket.", "So where did the eighth one on my wife’s coat come from?"],
  "again":[
   ["You can tell a lot by a stitch.", "I’d like a word with whoever sewed in that tram token."],
   ["Funny thing about a new pocket.", "Your hand finds it before you do."]],
  "routes":[
   [
    ["Fit that great ball of wool in a pocket?", "I’d have to make a coat for the pocket."],
    ["Just a square of lining to sleep on.", "I understand. I like my old pillow, too."],
    ["Six pockets now. I’m leaving it at that.", "A blanket’s a fine use for good lining."]],
   [
    ["Four little photographs for one tram token.", "And here I was expecting a ride."],
    ["All you can see in the last picture is a nose.", "I think that’s the best portrait of the lot."],
    ["My wife pats that photo on her way out.", "A nose at just the right height."]]
  ]
 },
 "name":{
  "first":["My father’s ship is on the list of the lost. Twice.", "I had to put that in writing. It’s hard to say."],
  "again":[
   ["I’d know that crooked weld anywhere.", "That’s my work. Never thought I’d be glad of it."],
   ["I keep thinking about the letters cut into brass.", "You ought to be able to read a name with your fingers."]],
  "routes":[
   [
    ["Six voices answered. I keep counting them.", "That’s six people who remember her afloat."],
    ["Two names will fit on one plate.", "I like to think of them side by side."],
    ["I know the last verse of the seat-folding song now.", "I’ll spare you the words."]],
   [
    ["The bow of Dad’s ship, over a bus stop.", "I never thought to look up."],
    ["I left the plate just above the bench.", "You can sit a while with her there."],
    ["Someone rings the bell at the end of each shift.", "For a moment it feels like she’s about to sail."]]
  ]
 },
 "loaf":{
  "first":["I know what to do with flour and water.", "But only my sister knows when to take the bread out."],
  "again":[
   ["One jump sounds close, doesn’t it?", "Try sharing a hot loaf that way."],
   ["Ever tried folding the smell of warm bread into a letter?", "I can barely fit it in a kitchen."]],
  "routes":[
   [
    ["A listening tube against the oven!", "That lad at the lab really takes bread seriously."],
    ["He counted every little pop.", "I’d have lost count as soon as I smelled the crust."],
    ["We still argue about the crust on Sundays.", "I missed having someone to disagree with."]],
   [
    ["Can you hear my name in those knocks?", "I’m a little afraid to answer."],
    ["Imagine pointing an observatory at an oven.", "I’d love to hear how they describe the crust."],
    ["My sister calls while the dough rises now.", "Turns out I missed the waiting most."]]
  ]
 },
 "shadow":{
  "first":["Do both your shadows turn when you do?", "Oh. Just the one, then."],
  "again":[
   ["I can point west without a compass.", "I just look down to see which way we disagree."],
   ["We never quite see eye to eye about cliffs.", "I prefer to go round."]],
  "routes":[
   [
    ["Remember how the shadow took its hat off?", "Who knew shadows wore hats?"],
    ["I’d be very careful unfolding that map.", "There’s a whole walk tucked inside."],
    ["Just the one shadow now.", "I win every argument. What’s the fun in that?"]],
   [
    ["Two taps of her stick. That was all it took.", "I wonder how long they’ve known that signal."],
    ["He knew his grandmother by her walk.", "I hope someone knows my walk that well."],
    ["He sends me pictures of their walks in the sun.", "I always look to see which way they’re going."]]
  ]
 },
 "bell":{
  "first":["At midnight the foundry calls six names.", "It’s different when you hear your own."],
  "again":[
   ["I’m the whole payroll these days.", "Plenty of room for a signature."],
   ["You ever hear your name and answer out of habit?", "Even when you know the place is closed?"]],
  "routes":[
   [
    ["A bar early, was I?", "Well, I’d waited long enough."],
    ["Three old hands, two kids and me.", "Six sounds a lot better together."],
    ["Same time next year, they say.", "That ought to give me time to count to four."]],
   [
    ["I knew what the bells would sound like.", "But that crane! What a voice!"],
    ["The crane waited till halfway through to join in.", "That’s how you make an entrance."],
    ["We’re giving the crane a solo.", "Just don’t ask me to carry it offstage."]]
  ]
 },
 "rain":{
  "first":["I sell rain by the jar.", "Ever had someone bring back a Tuesday?"],
  "again":[
   ["I can see how rain might get out of a jar.", "It’s the unbroken seal that bothers me."],
   ["I like the sound of rain on a lid.", "From either side, really."]],
  "routes":[
   [
    ["A perfect rectangle of rain!", "I’d love to know how it did the corners."],
    ["Even the herd lined up along the green patch.", "I’ve never had such an orderly queue."],
    ["The field edition will be waterproof.", "I insist on that bit."]],
   [
    ["One pencil, two dry books.", "How much would you charge for a roof like that?"],
    ["I keep thinking about that leaking window.", "Imagine reading by it and writing down the rain."],
    ["A flood in her next book, she says.", "I hope there’s plenty of pencil left."]]
  ]
 },
 "beacon":{
  "first":["A ship keeps thanking me for the light.", "I’d like to know who deserves those thanks."],
  "again":[
   ["Years since that beacon had a bulb.", "Still, it’s good to know a light helped someone."],
   ["A repair receipt makes a funny sort of thank-you note.", "I keep coming back to that part of the letter."]],
  "routes":[
   [
    ["They set another place at the table.", "I’d forgotten how nice it is to be expected."],
    ["That old supper tin came back full.", "I can feel the weight of it just thinking about it."],
    ["They remembered I like the burnt potatoes.", "Best part of the pan, if you ask me."]],
   [
    ["Supper. That’s what the pilots call the light.", "I can’t think of a better name to steer by."],
    ["A lamp for the sill and good oil, too.", "Those pilots know what a light needs."],
    ["The old beacon’s over the kitchen table now.", "I can find my supper in any weather."]]
  ]
 },
 "paw":{
  "first":["What would you do with a boot a day?", "Before you say it, they’re all left ones."],
  "again":[
   ["There’s a shipping label in one of the boots.", "I’d rather have found its mate."],
   ["Every morning I think, this time it’ll be a right boot.", "You’d think I’d know better."]],
  "routes":[
   [
    ["A little hare curled up in the toe of a sea boot.", "I don’t think I want that one back."],
    ["Two hares furnished a whole shed.", "I’d love to see what they’d do with a hat."],
    ["We leave out old slippers now.", "Try hauling a boot when you’re smaller than one."]],
   [
    ["The cobbler explained the grass all right.", "It’s those paw prints I keep thinking about."],
    ["Grass in a boot to teach someone to mend a seam.", "My foot would itch the whole lesson."],
    ["A tiny left boot for her stall sign!", "Now that’s a left boot I’d recognise anywhere."]]
  ]
 },
 "margin":{
  "first":["Ever tilt your head to read a shop sign?", "For the ones on my map, it’s easier to turn the map."],
  "again":[
   ["I can forgive a printer for an upside-down street.", "But how does the ink know when a shop shuts?"],
   ["How much space would you leave at the foot of a letter?", "Just in case a shop wants to open there."]],
  "routes":[
   [
    ["She put a second chair beside her desk.", "I think that’s the nicest invitation I’ve ever seen."],
    ["A tiny hand waving from a printed window.", "I want to wave with just one finger."],
    ["We draw each other a new view every morning.", "What would you like outside your window?"]],
   [
    ["An hour to answer one little question about the sky.", "Go on, try it. Where does yours begin?"],
    ["Such careful block letters under the glass.", "I can almost see the hand that wrote them."],
    ["We call the sky the bit between us now.", "For once I’m glad I left a margin."]]
  ]
 },
 "seat":{
  "first":["Do you have a favourite seat on the ferry?", "I know a scarf that does."],
  "again":[
   ["I put the scarf in the lost property drawer.", "Guess which of us gets the window seat."],
   ["I keep thinking about that ticket in the fold.", "What makes you keep a ticket after a crossing?"]],
  "routes":[
   [
    ["That boy at the window, pointing everything out…", "I like to think Mum saved that seat for him."],
    ["He only asked to borrow the scarf for one crossing.", "Sometimes that’s long enough to get talking."],
    ["He drew every boat they passed.", "I wonder which one he pointed out first."]],
   [
    ["One red stripe on the cushion.", "And the scarf finally let someone else have the seat."],
    ["She sat down and introduced herself.", "Funny how a name can make a seat feel less lonely."],
    ["I tried the window seat myself.", "I nearly forgot to look outside."]]
  ]
 },
}

static func title(key:String)->String:
 if key not in LINES or key not in Stories.TALES:return ""
 return L.t(Stories.TALES[key][1],DOMAIN)

static func pages(key:String,state:Dictionary,visit:int)->Array:
 if key not in LINES or key not in Stories.TALES:return []
 var tale:Dictionary=LINES[key]
 var turn:=maxi(visit,0)
 var step:int=state.get("step",0)
 var path:int=state.get("path",-1)
 var pair:Array
 # Step 3 keeps the postcard even when set aside. Only step 4 has filed
 # the last letter. Never assume a route from a visit or a missing choice.
 if step in [3,4] and path in [0,1]:
  var route:Array=tale.routes[path]
  if turn%2==1:pair=route[1]
  else:pair=route[2 if step==4 else 0]
 elif step==0 and turn==0:
  pair=tale.first
 else:
  pair=tale.again[0 if turn%2==1 else 1]
 return [L.t(pair[0],DOMAIN),L.t(pair[1],DOMAIN)]
