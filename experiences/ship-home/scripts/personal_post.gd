# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Personal, local correspondence. Nothing here issues a fare, inventory item or global right.
const Stories=preload("harbor_stories.gd")
const R=preload("egregore_regions.gd")
const PORTS:=[0,1,2,8,9,10,11,12,13,14,15,16,17,18,19,20]
const WRITERS:=["Jori","Alma","Davi","Ena","Bo","Pia","Sil","Kito","Tavi","Ari","Im","Fia","Neri","Gus","Lou","Niko"]
# The occasion determines who is writing and what survived. The object and
# recipient stay bound to the original event even when recent receipts roll off.
const SOURCES:={
 "freight":["From the loading bay","I was counting the crates you delivered.","a wooden bird under a packing strap","a wedding invitation tucked into the manifest"],
 "passengers":["After landing","I met your passengers at the gate.","a tiny left mitten","a pocket atlas full of bad drawings"],
 "rescue":["All accounted for","I took the names of the people you brought back.","a dented lunch tin","a watch with a photograph inside"],
 "field":["After the survey","I opened the field case you filed.","a hand lens wrapped in a shopping list","a paper flower in the sample tray"],
 "recorder":["Between two voices","I transcribed the recorder you recovered.","a lullaby between the weather reports","a voice reading a shopping list"],
 "assay":["The sample drawer","I weighed your mineral samples.","a little carved fish","a glass bead shaped like a moon"],
 "power":["When the lights returned","I was on duty when you got the power back.","a child's drawing behind the fuse chart","a pressed leaf in the service book"],
 "aid":["Second ignition","Your repair got a ship moving again. I logged the restart.","a note in the log addressed to a missing friend","a sketch of two pilots in the margin"],
 "works":["A shift at Linden","I signed the works sheet after your contribution.","a folded paper ferry","a wish written on the back of a receipt"],
 "company":["The other end","I unloaded the shipment your pilot {pilot} brought us.","a hand-painted carton label","a thank-you note in three different hands"]
}
# Separate motives and witnesses by occupation, so a rescue does not
# encounter the same clerk or request as a shipment on the same route.
const LEADS:={
 "freight":["The knot is the one {kin} taught me. Who packed it? Try the depot at {port}.","A return label covers the sender's name. Under it are the initials of two people who stopped speaking years ago."],
 "passengers":["This used to belong to {kin}. Was anyone travelling alone? Ask around at {port}.","The ticket clerk remembers a pair of strangers who swapped seats halfway through the trip. One was carrying a gift."],
 "rescue":["It reminds me of {kin}. They used to volunteer at {port}. Would you check the old roster?","Two people took turns on a single shift for years. Each thought the other was looking after someone at home."],
 "field":["The notes are in my handwriting. The expedition was led by {kin}. Who else was there? Start at {port}.","A name was pencilled in below the official team. The same hand measured the footprints beside every sample."],
 "recorder":["I think I can hear {kin}. Could you check the signal against the old call at {port}?","You turn the volume down. Beneath the voices, someone taps a table, counting off the bars."],
 "assay":["That mark looks like the one {kin} leaves on everything. The assay office has contacts at {port}.","The trader remembers a second stone with a matching mark, sold for the price of a hot dinner."],
 "power":["I promised {kin} I'd keep a list of who helped when we went dark. The last page is at {port}.","The names stop in the middle of a line. Someone has drawn a little floor plan where a signature should be."],
 "aid":["I recognise the mark of {kin}. Could you ask who signed the last service sheet at {port}?","There are two signatures on the sheet. One belongs to a student who was thought to have left the trade."],
 "works":["The sketch reminds me of {kin}. Who drew it? Ask the crew changing shifts at {port}.","The foreman remembers someone coming in early every morning just to watch the light move under the pier."],
 "company":["I think {kin} started a game with your crew. Ask who had the empties at {port}.","Someone used the same blue pencil on eight different labels. Side by side they form a line of verse."]}

const LINKS:=["my sister","my oldest friend","my former apprentice","my neighbour"]
const ENDINGS:=[
 ["Pass it along","A family at {port} has been waiting for news. Let them tell the story.",
 "They recognise the little mark in the corner. Someone adds today's date. There is room for at least ten more dates before the page fills up.",
 "A dated page","Another date appeared yesterday. I know whose hand it is."],
 ["Keep it between us","Meet me at {port}. I'd rather tell you the rest in person.",
 "You listen over tea until the ferry lights come on. By the time you leave, the two of you have agreed on the parts you'll keep to yourselves.",
 "Two tea rings","I got a letter back. Just a circle left by a wet cup. I knew exactly what it meant."],
 ["Ask the night crew","Leave a description with the late shift at {port}.",
 "Three workers turn up, each claiming to have made it. One remembers the day, one the ink, and one the argument over lunch. All three sign the receipt.",
 "Three signatures","They still disagree about lunch. Now the three of them eat together."],
 ["Try the old address","Someone at {port} still gets mail for the former tenant.",
 "The tenant left a forwarding address on the back of the door. It's this very door, one floor up. You hear two people laughing through the ceiling.",
 "A bent door number","They cut a little slot in the stairwell for our letters. It's only a few steps, but I like the walk."]]
# One route is tied to the trade, the other follows a social connection.
# The trade-specific outcome has a visible effect in the album and a callback.
const TRADE:={
 "freight":["Trace the packing stamp","Check the reused cartons at {port}.","A packer recognises the notches. Each crossing, a different dockhand adds one. You get to cut the next.","A notched label","There's another notch. It came back by way of a port neither of us has seen."],
 "passengers":["Check lost property","Ask the ticket clerk at {port}.","The clerk brings out a box of sketches. Every passenger drew the person opposite. One picture is unmistakably you.","A pencil portrait","The artist apologises for the nose. I think it's a very good nose."],
 "rescue":["Visit the waiting room","Show the mark at the help desk in {port}.","A relative recognises it from a game the family used to play during long crossings. They teach you the rules before the reunion.","A paper counter","We finally played with all the pieces. Nobody wanted to win."],
 "field":["Repeat the survey","Check the field notebooks at {port}.","A volunteer shows you a second set of notes in the margins. Someone small was recording the heights of the scientists.","A paper ruler","She measured me again today. Apparently I'm shrinking."],
 "recorder":["Play the quiet channel","Ask the radio watch at {port} to separate the tracks.","A second voice joins the first, always two beats late. The radio watch knows that delay. Two siblings used to practise from opposite ends of a relay.","A strip of tape","We got them on the same channel. They still leave the gap."],
 "assay":["Split the sample","Compare the inclusions under a lamp at {port}.","Inside the stone is the same mark, repeated at every scale. The assayer stamps a copy on a thin sheet of copper for you.","A copper impression","We got a bigger lens. Still no end to it."],
 "power":["Test the old switch","Visit the relay room at {port}.","The switch lights a square in the floor. Under the panel, a handwritten list of the people who kept this place warm during the blackout.","A lamp stencil","One of them stopped by. We left a light on for her."],
 "aid":["Look up the mechanic","Check the repair bench at {port}.","The mechanic's old teacher wrote the same mark on every tool lent to a student. One space in the cabinet has been empty for thirty years.","A tool outline","It came back today, sharpened and oiled."],
 "works":["Meet the pier crew","Ask the Linden crew at {port} about the mark.","It is a tiny drawing of the ramp viewed from below. The work crew added a little star for every unfamiliar hand that helped them.","A star stencil","We missed a star. Come and see which one."],
 "company":["Check the return load","Ask the freight office at {port} about the empty crates.","The packers have been writing a poem on the bottoms of the boxes, one line per trip. You sign the last couplet.","A crate poem","The next load came back rhyming. The pilot denies everything."]}

const PENDING:=3

static func sender_port(site:int) -> bool:
 return site in R.PORT_CONTACT and site>=0 and site<R.CONTACTS.size()

static func occasion(posts:Dictionary,track:String,proof:String,site:int,at:int,pilot:="") -> void:
 if at<0 or track not in SOURCES or not sender_port(site) or proof=="":return
 var open:=0
 for key:String in posts:
  if key.begins_with("post/") and posts[key].step<4:open+=1
  if posts[key].get("proof","")==proof:return
 if open>=PENDING:return
 # A new job can bring the writer back once after their first exchange.
 var key:="post/"+track
 if posts.has(key):
  if posts[key].step!=4 or posts.has(key+"/reply"):return
  key+="/reply"
 posts[key]={"step":0,"at":at,"track":track,"proof":proof,"site":site,"pilot":pilot}

static func place(site:int) -> String:
 return R.CONTACTS[site].name

static func generate(posts:Dictionary,key:String) -> Array:
 var event:Dictionary=posts[key]
 var s:Array=SOURCES[event.track]
 var previous:Dictionary=posts["post/"+event.track]
 var first:int=str(previous.proof).sha256_text().left(7).hex_to_int()
 var seed_value:int=str(event.proof).sha256_text().left(7).hex_to_int()
 var writer:String=WRITERS[first%WRITERS.size()]
 var tie:String=LINKS[(first/17)%LINKS.size()]
 var house:int=event.site
 var pool:=PORTS.duplicate()
 pool.erase(house)
 var lead:int=pool.pop_at((seed_value/13)%pool.size())
 var title:String=s[0]
 var hello:String=str(s[1]).replace("{pilot}",event.pilot)
 var find:String=s[2+(seed_value/7)%2]
 var question:String="I found "+find+". "+LEADS[event.track][0].replace("{kin}",tie).replace("{port}",place(lead))
 var turn:String=LEADS[event.track][1]
 var offset:=seed_value%ENDINGS.size()
 if key.ends_with("/reply"):
  var old:Array=generate(posts,"post/"+event.track)
  var token:String=old[6+int(previous.path)][4]
  title="Re: "+title
  question="Do you remember %s? We heard from %s again. A parcel is waiting for you at %s."%[token.to_lower(),tie,place(lead)]
  turn="Inside is a copy of your first note, folded around %s. This time the return address is yours."%find
  offset=(first+2)%ENDINGS.size()
 var story:=[title,writer,house,hello+" "+question,lead,turn]
 for i in 2:
  var route:Array=ENDINGS[(offset+i)%ENDINGS.size()].duplicate()
  if i==0 and not key.ends_with("/reply"):route=TRADE[event.track].duplicate()
  var goal:int=pool.pop_at((seed_value/(27+i*37))%pool.size())
  if event.track=="works" and i==0 and not key.ends_with("/reply"):
   for stop in [19,15,1]:
    if stop!=house and stop!=lead:
     goal=stop;pool.erase(stop);break
  route[1]=route[1].replace("{port}",place(goal))
  route.insert(2,goal)
  story.append(route)
 return story

static func story(posts:Dictionary,key:String) -> Array:
 if key in Stories.TALES:return Stories.TALES[key]
 return generate(posts,key)

# Presentation only. The journal and the original port invitation share a
# writer, subject, route and keepsake without translating saved identities.
static func caption(source:String)->String:
 return preload("game_language.gd").t(source,"contact-signs")

static func display_writer(source:String)->String:
 const Words=preload("game_language.gd")
 if source in ["Ari","Tavi"]:return Words.t(source,"frontier-workshop")
 return caption(source) if source in WRITERS else Words.t(source,"letters-talk")

static func display_route(line:String,port:String)->String:
 if port.is_empty():return caption(line)
 return caption(line.replace(port,"{port}")).replace("{port}",port)

# Format the existing subject only. Never regenerate a letter for its caption.
static func display_title(subject:String) -> String:
 if subject.begins_with("Re: "):return caption("Re: %s")%caption(subject.trim_prefix("Re: "))
 return caption(subject)

static func ready(book,key:String) -> bool:
 if key in Stories.TALES:return key!="chime" or book.memories.has("arrived")
 return book.post.has(key)

# One stable key for authored stories, generated letters and their replies.
# The captain's existing correspondence is the only record of progress.
static func job_key(key:String)->String:
 return "letter/"+key

static func active(state:Dictionary)->bool:
 return state.get("step",0) in [1,2,3] and not state.get("withdrawn",false)

static func withdraw(book,key:String)->bool:
 if not active(book.post.get(key,{})):return false
 book.post[key].withdrawn=true
 return true

static func destination(t:Array,state:Dictionary) -> int:
 match int(state.get("step",0)):
  1:return t[4]
  2:return t[6+int(state.path)][2]
 return t[2]

# A signed-off route cannot be switched during travel. Step 3 leaves a
# postcard in the album even if the player never goes home for the epilogue.
static func act(book,key:String,step:int,choice:int,site:int,now:int) -> bool:
 if not ready(book,key) or not sender_port(site):return false
 var s:Dictionary=book.post.get(key,{"step":0})
 if not advance(story(book.post,key),s,step,choice,site,now):return false
 book.post[key]=s
 return true

static func advance(t:Array,s:Dictionary,step:int,choice:int,site:int,now:int)->bool:
 if s.get("withdrawn",false) or step!=s.step or step<0 or step>=4 or now<s.get("at",0):return false
 if destination(t,s)!=site:return false
 if step==1:
  if choice not in [0,1]:return false
  s.path=choice
 elif choice!=-1:return false
 s.at=now;s.step=step+1
 return true

static func integer(value:Variant,low:int,high:int) -> bool:
 return (value is float or value is int) and value>=low and value<=high and int(value)==value

static func valid(posts:Variant,now:int,memories:Dictionary) -> bool:
 if not posts is Dictionary or posts.size()>Stories.TALES.size()+2*SOURCES.size():return false
 var receipts:Dictionary={}
 var pending:=0
 for key in posts:
  var s:Variant=posts[key]
  if not key is String or not s is Dictionary or not integer(s.get("step"),0,4) or not integer(s.get("at"),0,now):return false
  if s.has("both") and (s.step!=4 or not is_same(s.both,true)):return false
  if s.has("withdrawn") and (not s.withdrawn is bool or not s.withdrawn or s.step<1 or s.step>3):return false
  if s.step>=2:
   if not integer(s.get("path"),0,1):return false
  elif s.has("path"):return false
  if key in Stories.TALES:
   if s.step==0 or (key=="chime" and not memories.has("arrived")):return false
   continue
  if not s.get("track") is String or s.track not in SOURCES:return false
  var base:String="post/"+s.track
  if key!=base:
   var prior:Variant=posts.get(base)
   if key!=base+"/reply" or not prior is Dictionary or prior.get("step")!=4:return false
  if not integer(s.get("site"),0,R.CONTACTS.size()-1) or not sender_port(int(s.site)):return false
  if not s.get("proof") is String or s.proof.is_empty() or s.proof.length()>112 or receipts.has(s.proof):return false
  if not s.get("pilot") is String or s.pilot.length()>32:return false
  receipts[s.proof]=true
  if s.step<4:pending+=1
 return pending<=PENDING

static func restore(posts:Dictionary) -> Dictionary:
 var copy:=posts.duplicate(true)
 for row:Dictionary in copy.values():
  for k in ["at","step","path","site"]:
   if row.has(k):row[k]=int(row[k])
 return copy
