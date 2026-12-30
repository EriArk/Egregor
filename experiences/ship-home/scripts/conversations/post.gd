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
  "first":["How do you tell when an apple’s ready to pick? Go on, tell me.", "By the colour? Lucky you. I had to set a clock by the canal."],
  "again":[
   ["Mum chose the tree with the red apples. I went for gold.", "When did those two arrange to drop the lot on the very same second?"],
   ["One chime, nothing. Two… thump!", "How do you get a sound like that into an envelope?"]],
  "routes":[
   [
    ["I know the little girl on that tape. That’s me calling Mum.", "I even remember saying it. How can I, when I haven’t said it yet?"],
    ["Tap a glass with a spoon. Hear that tiny little ting?", "Out under the apple trees it sounded as loud as a bell."],
    ["I said it again into the recorder. Not one leaf so much as twitched.", "Well, I can make a noise all by myself. Crunch!"]],
   [
    ["Who’d think to write a timetable in lemon juice?", "Now I see a blank line and think, I wonder where that stop is."],
    ["They even put the bakery on that timetable.", "I’d have drawn a little loaf next to it."],
    ["Every evening Mum sits on that bench for exactly forty seconds.", "How far do you think she gets before she stands up again?"]]
  ]
 },
 "shoal":{
  "first":["My brother swears the whole shoal’s moved on.", "Fine. He can come down to the jetty and tell me whose noses those are."],
  "again":[
   ["Every third bell I haul in a net full of lovely fresh air.", "You’d think the fish could count."],
   ["Ever put on headphones to listen to the water under your boat?", "That hydrophone’s a wonder. I hear every little splash and not a word from my brother."]],
  "routes":[
   [
    ["The last knot was still loose and the first fish was already in the basket.", "That’s my kind of customer."],
    ["Round and round the baskets he rowed, counting fish as he went.", "How many brothers do you reckon the fish counted?"],
    ["“Eighty,” he says. Eight fish, each counted ten times.", "Eleven now. Before you ask, I did the counting."]],
   [
    ["Hear how quiet the boat is without that hum?", "Guess who misses it. The whole shoal."],
    ["A scrap of rubber hums and off they all go after it.", "I could hum till I sank and never get that kind of following."],
    ["“Turn left at Eda’s bucket.” That’s how they give directions here now.", "If I move it an inch I’ll have half the harbour lost."]]
  ]
 },
 "hem":{
  "first":["I do know how to count to seven. Especially when I’ve sewn all seven pockets myself.", "So how did my wife come home from the market with eight in her coat?"],
  "again":[
   ["Show me a single stitch and I’ll tell you a thing or two about the tailor.", "Mind you, I’d rather ask whoever stitched that tram token in myself."],
   ["Funny thing about a new pocket.", "Your hand finds it before you do."]],
  "routes":[
   [
    ["A pocket big enough for that ball of fur? At the size it is now?", "I’d have to start with the pocket and tailor a coat to fit it."],
    ["All that growing and it still sleeps on the same little square of lining.", "Well, I wouldn’t part with my old pillow either."],
    ["I counted six pockets when the coat came back. I’m done counting.", "That was good lining. It’ll make a lovely blanket."]],
   [
    ["Four little photographs for one tram token.", "And here I was expecting a ride."],
    ["By the last picture, all that would fit in the booth was a nose.", "I think that’s the best portrait of the lot."],
    ["Every time my wife goes out she gives that last picture a little pat.", "We hung it just right. The nose meets her hand on the way past."]]
  ]
 },
 "name":{
  "first":["I found Dad’s ship on the list of the missing. Then I found her again.", "That’s why I wrote to you. I couldn’t get the words out."],
  "again":[
   ["See that little kink in the weld? I’d know it anywhere.", "My handiwork. Never thought I’d be glad my hand slipped."],
   ["I keep thinking about how deep to cut the letters in the brass.", "Deep enough to read her name with your fingertips, I think."]],
  "routes":[
   [
    ["I keep counting the voices that answered the roll call. Six.", "Six people who can still remember what she was like afloat."],
    ["Two names will fit on one plate.", "I like to think of them side by side."],
    ["One of the old pupils taught me the last verse of that song about folding up the seats.", "I see why they left it till last. I’ll hum it for you. The words are filthy."]],
   [
    ["All that time, the bow of Dad’s ship was keeping the rain off a bus stop.", "I never once thought to look up."],
    ["I left the plate just above the bench.", "You can sit a while with her there."],
    ["Someone rings the bell at the bus stop at the end of every shift.", "For a second I’m waiting for the deck to move under my feet."]]
  ]
 },
 "loaf":{
  "first":["Give me flour and water and I’ll have the dough ready for you.", "But when do you take the loaf out? That’s always been my sister’s bit."],
  "again":[
   ["One jump between our kitchens. That’s next door, right?", "Now try getting half a loaf to your neighbour while it’s still hot."],
   ["Ever tried folding the smell of warm bread into a letter?", "I can barely fit it in a kitchen."]],
  "routes":[
   [
    ["He put a tube to the oven and listened to it like a doctor.", "That lad from the lab takes his bread seriously."],
    ["He counted every little pop the crust made.", "I’d lose count the minute I got a whiff of it."],
    ["He comes round on Sundays and we’re still arguing about the crust.", "I’d forgotten how much I missed a good Sunday argument."]],
   [
    ["Listen to those knocks in a row. You hear it saying “Iven” too, don’t you?", "I’m a little scared of what might happen if I answer."],
    ["Imagine pointing an observatory at an oven.", "I’d love to hear how they describe the crust."],
    ["Now my sister calls for the boring bit too. We sit and wait for the dough to rise.", "Turns out that was the bit I missed most."]]
  ]
 },
 "shadow":{
  "first":["Do both your shadows turn when you do?", "Oh. Just the one, then."],
  "again":[
   ["Want to know which way’s west? I don’t need a compass for that.", "I look down. Whichever way my other shadow insists on going."],
   ["We disagree on the best way to get past a cliff.", "I’m all for going round. She goes straight in."]],
  "routes":[
   [
    ["Remember how the shadow took its hat off?", "Who knew shadows wore hats?"],
    ["Easy when you unfold that map, will you?", "There’s a whole walk tucked into those creases, right down to the last turn."],
    ["Just the one shadow now. We agree on everything.", "What I wouldn’t give for a good argument about a cliff."]],
   [
    ["Two taps of her old stick and the shadow sat down beside him.", "How long do you suppose those two have had that signal?"],
    ["He knew it was his grandmother just from the way she walked.", "I wonder who’d know me by mine."],
    ["When the sun’s out, he sends me pictures of the two of them out walking.", "First thing I do is check which way they’re going."]]
  ]
 },
 "bell":{
  "first":["Foundry’s shut, but come midnight it still calls six of us by name.", "Last night I heard my own. That’ll wake you up."],
  "again":[
   ["These days my name’s the only one on the payroll.", "I could sign right across the page if I liked."],
   ["When somebody calls your name, do you ever find you’ve answered before you can think?", "Even when you know damn well the shop’s closed?"]],
  "routes":[
   [
    ["All right, I came in a whole bar early.", "You tell me how much longer a man’s supposed to wait."],
    ["Three old hands, two kids and me.", "Now that’s a sound worth getting up at midnight for."],
    ["Same time next year, they tell me.", "A year ought to be long enough to learn to count to four."]],
   [
    ["I had a fair idea how those bells would sound with my bass.", "But that old loading crane! Where’d it get a voice like that?"],
    ["The crane let us get halfway through the song before it opened its mouth.", "Now there’s somebody who knows when to come in."],
    ["We’re giving the crane a solo. It’s the only one of us with perfect pitch.", "Somebody else can carry it off the stage, though."]]
  ]
 },
 "rain":{
  "first":["I sell our garden rain by the jar. I get the odd return.", "But have you ever had anybody bring back a Tuesday?"],
  "again":[
   ["All right, say the rain did get out of the jar.", "Who put my seal back on without breaking it?"],
   ["I like the sound of rain on a lid.", "From either side, really."]],
  "routes":[
   [
    ["I’ve seen a lot of rain. First time I’ve seen it fall in a perfect rectangle.", "How on earth do you get rain to turn a corner like that?"],
    ["Did you see the herd line up along that strip of fresh grass?", "I can’t get my customers to queue half that neatly."],
    ["The field edition will be waterproof.", "I insist on that bit."]],
   [
    ["One pencil fixed a roof and kept two copies of a book dry.", "What do you suppose a roofer would charge for that?"],
    ["I keep thinking about that leaking window.", "Imagine reading by it and writing down the rain."],
    ["She wants her pencil back. There’s a flood in her next book.", "Please tell me there’s more than a stub left."]]
  ]
 },
 "beacon":{
  "first":["Same ship, same message every time. “Thank you for the light.”", "I’d be glad to pass the thanks along, if I knew who to give them to."],
  "again":[
   ["That beacon of mine hasn’t had so much as a bulb in it for years.", "Still, it’s good to hear the light got somebody through."],
   ["Who sends a repair receipt with a thank-you note?", "I keep going back to that bit. Maybe I’ve missed something."]],
  "routes":[
   [
    ["One more place set at the table. Mine.", "I’d forgotten what it felt like to be expected for supper."],
    ["In the morning they sent my old tin back, full to the brim.", "I can still feel the weight of it when I hold my hand like this."],
    ["They even remembered to save me the burnt potatoes. Nobody else will touch them.", "Best bit of the whole pan, if you ask me. You have to scrape it off."]],
   [
    ["You know what the pilots named that light? Supper.", "I’d set a course for Supper myself."],
    ["A lamp for the sill and good oil, too.", "Those pilots know what a light needs."],
    ["We hung the old beacon over the kitchen table in the end.", "Now I can find my supper in any weather."]]
  ]
 },
 "paw":{
  "first":["Suppose you found a boot on your doorstep every morning. What would you do?", "Before you say “wear them”, they’re all left boots."],
  "again":[
   ["At last, something came with one of the boots. A shipping label.", "I was rather hoping for the other boot."],
   ["Every morning I think, this time it’ll be a right boot.", "You’d think I’d know better."]],
  "routes":[
   [
    ["The smaller hare curled up right in the toe of a sea boot.", "Well, I’m not asking for that one back."],
    ["Two hares furnished a whole shed.", "I’d love to see what they’d do with a hat."],
    ["We put our old slippers out for them now. Much lighter.", "Imagine hauling a boot bigger than you on that little back."]],
   [
    ["The cobbler could account for every blade of that grass.", "The paw prints, though… Neither of us can make heads or tails of those."],
    ["Grass in a boot to teach someone to mend a seam.", "My foot would itch the whole lesson."],
    ["The apprentice has her own stall now. Guess what’s hanging over the door.", "A tiny boot. Left foot, of course. I’m something of an expert."]]
  ]
 },
 "margin":{
  "first":["Ever had to tip your head right over to read a shop sign?", "With the ones along the bottom of my map, I find it easier to turn the map upside down."],
  "again":[
   ["I can forgive the printer for putting a whole street in upside down.", "But how did the ink find out the shop had changed its hours?"],
   ["How much room do you leave at the bottom of a letter?", "Enough for a little shop, just in case someone wants to open one?"]],
  "routes":[
   [
    ["She pulled a second chair up to her desk. That was all.", "I’ve never had a lovelier invitation."],
    ["That little hand waving at me from the window in the print…", "I want to wave back with just the tip of one finger."],
    ["Every morning she draws the view from my window and I draw hers.", "If I were drawing yours tomorrow, what would you like to see?"]],
   [
    ["“What do you call the sky?” It took me a whole hour to answer that.", "Think that’s a long time? Try it. Where does your sky begin?"],
    ["Such careful block letters under the glass.", "I can almost see the hand that wrote them."],
    ["We’ve settled it. The sky is “the bit between us”.", "Good thing I left a little room in the margin."]]
  ]
 },
 "seat":{
  "first":["Is there a seat you always make a beeline for on the ferry?", "I know a scarf on Willow that’s very particular about its seat."],
  "again":[
   ["I put the scarf away in lost property. Next crossing, there we both are again.", "Guess which of us gets to sit by the window."],
   ["It’s that old ticket tucked into the fold I keep thinking about.", "What makes you keep a ticket when the crossing’s over?"]],
  "routes":[
   [
    ["That boy had to show the stranger beside him every last thing outside the window.", "I like to think Mum was saving that seat for him all along."],
    ["He only asked to borrow the scarf for one crossing.", "Sometimes that’s long enough to get talking."],
    ["He sent me a drawing of every single boat they passed.", "I keep trying to guess which one he pointed out first."]],
   [
    ["All it took was one red stripe sewn into the seat cushion.", "For once the scarf stayed in the drawer and let somebody else have the window."],
    ["She sat down and the very first thing she did was tell me her name.", "Just a name and somehow it felt less lonely there."],
    ["I took the window seat myself today. I think I made a friend.", "I nearly forgot to look out of the window."]]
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
