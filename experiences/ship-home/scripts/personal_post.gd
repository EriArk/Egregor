# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Personal, local correspondence. Nothing here issues a fare, inventory item or global right.
const Stories=preload("harbor_stories.gd")
const R=preload("egregore_regions.gd")
const PORTS:=[0,1,2,8,9,10,11,12,13,14,15,16,17,18,19,20]
const WRITERS:=["Jori","Alma","Davi","Ena","Bo","Pia","Sil","Kito","Tavi","Ari","Im","Fia","Neri","Gus","Lou","Niko"]
# The occasion determines who is writing and what survived. The object and
# recipient stay bound to the original event even when recent receipts roll off.
const Language=preload("game_language.gd")
const SOURCES:={
 "freight":["From the loading bay","I was checking your load against the manifest and look what turned up. Can you account for {find}?","a wooden bird caught under a strap","a wedding invitation tucked inside the manifest"],
 "passengers":["After landing","After I met your passengers at the gate I found {find} on a bench.","a tiny left mitten","a pocket atlas full of terrible drawings"],
 "rescue":["All accounted for","I took down the names of everyone you brought back. Once the room was empty I found {find}.","a dented lunch tin","a watch with a photograph inside"],
 "field":["After the survey","I’m sorting through your field case. Do we file {find} under local flora or personal effects?","a hand lens wrapped in a shopping list","a paper flower from the sample tray"],
 "recorder":["Between two voices","I’m transcribing the recorder you brought back. Listen past the static and you’ll hear {find}.","a lullaby between two weather reports","somebody reading out a shopping list"],
 "assay":["The sample drawer","My scales are out by a few grams. I suspect you forgot to declare {find} among the mineral samples.","a little carved fish","a glass bead shaped like a moon"],
 "power":["When the lights returned","When you brought the lights back on I was still on watch. The first thing I saw was {find}.","a child’s drawing behind the fuse chart","a leaf pressed in the maintenance log"],
 "aid":["Second ignition","Your repair held. I was logging the restart when I spotted {find}.","a note to a missing friend in the log","a sketch of two pilots in the margin"],
 "works":["A shift at Linden","The Linden crew have put your contribution on the books. I went to sign the sheet and found {find}.","a little ferry folded out of paper","a wish on the back of a receipt"],
 "company":["The other end","Give my regards to your pilot, {pilot}. I unloaded that last shipment myself and kept {find}.","a hand-painted label from one of the crates","a thank-you written in three different hands"]
}
const LEADS:={
 "freight":["{kin} taught me that knot. Ask at the depot in {port} who packed the crates.","The return label peels back to reveal two sets of initials. Nobody in the depot has seen those two speak in years."],
 "passengers":["{kin} used to own it. Was anybody travelling alone? Could you ask around at {port}?","The clerk remembers two strangers swapping seats halfway across. One had brought a present."],
 "rescue":["It reminds me of the days when {kin} volunteered at {port}. Would you check the old duty roster?","For years two volunteers shared a shift. Each took half so the other could look after someone at home. Each believed the other needed it."],
 "field":["I know my own handwriting, and {kin} led that expedition. Could you check at {port} who else went along?","Below the team roster someone has pencilled in a name. In the same hand, the length of the footprints beside each specimen."],
 "recorder":["I’d swear that’s {kin}. Could you compare it with the old call on file at {port}?","As you turn the volume down, you can make out a finger tapping time on a tabletop beneath the voices."],
 "assay":["That little stamp looks familiar. {kin} puts it on everything. The assay office knows people at {port}.","The trader once had another stone with the same mark. It went for the price of a hot meal."],
 "power":["I owe {kin} a list of everyone who pitched in during the blackout. The last page ended up at {port}.","The list stops halfway across a line. Where the next signature should be, someone has drawn a tiny floor plan."],
 "aid":["I know that mark. {kin} uses it. Would you ask at {port} who signed off on the last service?","There are two signatures. Half the shop was sure the apprentice who signed second had given up the trade."],
 "works":["There’s a drawing on it. {kin} draws like that. Will you ask who made it at the shift change in {port}?","The foreman remembers someone who came in early every morning to watch the sunlight slip under the pier."],
 "company":["I suspect {kin} has your crew in on a game. Who handled the empties at {port}?","Eight labels, all in the same blue pencil. Lay them side by side and you have a line of verse."]
}
const LINKS:=["my sister","my oldest friend","my former apprentice","my neighbour"]
const ENDINGS:=[
 ["Pass it along","There’s a family in {port} waiting for news. Let them tell it in their own words.","The family spot the little mark in the corner straight away. Below it they add today’s date. There’s space for another ten at least.","A dated page","There’s a new date on the page as of yesterday. I’d know that handwriting anywhere."],
 ["Keep it between us","Meet me in {port}. I’d like to tell you the rest in person.","The tea goes cold before the ferry lights come on. By then the two of you have settled how much of the story stays at this table.","Two tea rings","The reply came today. A wet cup had left a ring on a blank page. That told me all I needed to know."],
 ["Ask the night crew","Leave a description for the night shift at {port}. See who remembers it.","Three workers claim the credit. One remembers the date, one the ink, the third a blazing row over lunch. All three sign the receipt.","Three signatures","They still argue about that lunch. They’ve taken to doing it over lunch, the three of them."],
 ["Try the old address","Try the old address in {port}. Letters for the last tenant still turn up there.","On the back of the door the old tenant has left a new address. Same door, one floor up. Two people are laughing just above your head.","A bent door number","They cut us a letter slot on the landing. It’s only a few steps from here. I’ve grown rather fond of the walk."]
]
const TRADE:={
 "freight":["Trace the packing stamp","At {port}, look for the packing stamp on boxes that have made the crossing before.","‘See those notches?’ A packer hands you a knife. Every time the box makes the crossing, a different dockhand adds one. It’s your turn.","A notched label","Another notch! This time the box came back by way of a port neither of us has ever seen."],
 "passengers":["Check lost property","Ask the ticket clerk at {port} if anyone handed anything in after that crossing.","Everybody on that crossing drew the passenger opposite. The clerk tips the sketches onto the counter and there you are.","A pencil portrait","The artist asked me to apologise for the nose. Personally, I think it’s a very good nose."],
 "rescue":["Visit the waiting room","Show the mark at the information desk in {port}. Does anyone in the waiting room know it?","A relative recognises the mark from a game the family used to play on long crossings. By the time everyone’s back together, you know all the rules.","A paper counter","We finally had all the pieces. Funny, nobody was in any hurry to win."],
 "field":["Repeat the survey","Look through the field notebooks at {port}. Do you recognise the handwriting in pencil?","A volunteer shows you the margins. While the scientists were measuring specimens, the smallest member of the party was measuring the scientists.","A paper ruler","She measured me again today. If her figures are right, I’m getting shorter."],
 "recorder":["Play the quiet channel","Ask the radio watch at {port} to play the two voices separately.","The second voice comes in two beats late every time. The operator remembers a brother and sister practising together at opposite ends of the relay.","A strip of tape","We put them on the same channel. They still wait those two beats."],
 "assay":["Split the sample","Hold the samples under a lamp at {port} and compare the flecks inside.","The mark runs right through the stone. Magnify any part of it and there it is again. The assayer presses you a copy in copper foil.","A copper impression","We borrowed a stronger lens. I give up. It goes on forever."],
 "power":["Test the old switch","Try the old switch in the relay room at {port}. What does it light up?","The switch lights up one square of floor. Tucked underneath it is a list, in longhand, of everyone who kept the building warm through the blackout.","A lamp stencil","One of those names came by in person. We left the light on for her."],
 "aid":["Look up the mechanic","Look for the mechanic’s mark on the tools at the repair bench in {port}.","The mechanic’s teacher marked every tool he lent his students. One outline on the tool board has been waiting thirty years for a match.","A tool outline","It came back this morning. Whoever had it all those years had sharpened and oiled it."],
 "works":["Meet the pier crew","Show the drawing to the Linden crew at {port}. See if they recognise the spot.","From underneath, the ramp looks just like the drawing. The crew pencilled in a star for every stranger who stopped to help.","A star stencil","We’ve counted twice. One star short. Come and see whose."],
 "company":["Check the return load","Ask the freight office at {port} who handles the empty crates on the way back.","The packers have a poem going on the bottoms of the crates. One more line with every crossing. You put your name to the last couplet.","A crate poem","The next load came back in rhyme. Your pilot denies all involvement."]
}
const REPLIES:=[
 "Remember the postcard we called “{token}”? Word’s come from {kin} again. There’s a parcel for you at {port}.",
 "Someone has used a copy of your first note to wrap {find}. This time the return address is yours.",
 "Tucked into a copy of your first note is a little reel. You play it and hear {find}. The return address is yours.",
 "Your pilot {pilot} brought another load this morning."
]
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

# Keep the route and receipt canonical. Only compose prose in the reader's
# language, before inserting the real place, pilot or earlier keepsake.
static func _line(source:String,local:bool)->String:
 return Language.t(source,"letters-parcels") if local else source

static func _with_writer(line:String,tie:String)->String:
 var start:=line.find("{kin}")
 if start<0:return line
 var left:=line.left(start).strip_edges()
 if not left or left.right(1) in [".","?","!"]:tie=tie.left(1).to_upper()+tie.substr(1)
 return line.replace("{kin}",tie)

static func generate(posts:Dictionary,key:String,local:=false) -> Array:
 var event:Dictionary=posts[key]
 var s:Array=SOURCES[event.track]
 var previous:Dictionary=posts["post/"+event.track]
 var first:int=str(previous.proof).sha256_text().left(7).hex_to_int()
 var seed_value:int=str(event.proof).sha256_text().left(7).hex_to_int()
 var writer:String=WRITERS[first%WRITERS.size()]
 var tie:=_line(LINKS[(first/17)%LINKS.size()],local)
 var house:int=event.site
 var pool:=PORTS.duplicate()
 pool.erase(house)
 var lead:int=pool.pop_at((seed_value/13)%pool.size())
 var title:String=s[0]
 var find:=_line(s[2+(seed_value/7)%2],local)
 var sep:="" if local and Language.current() in ["zh_Hans","ja"] else " "
 var hello:=_line(s[1],local).replace("{find}",find).replace("{pilot}",event.pilot)
 var question:=_with_writer(_line(LEADS[event.track][0],local),tie).replace("{port}",place(lead))
 var turn:=_line(LEADS[event.track][1],local)
 var offset:=seed_value%ENDINGS.size()
 if key.ends_with("/reply"):
  var old:Array=generate(posts,"post/"+event.track)
  var token:String=old[6+int(previous.path)][4]
  title="Re: "+title
  hello=_line(REPLIES[3],local).replace("{pilot}",event.pilot) if event.track=="company" else ""
  var card:=caption(token) if local and Language.current()!="en" else token.to_lower()
  question=_with_writer(_line(REPLIES[0],local),tie).replace("{token}",card).replace("{port}",place(lead))
  turn=_line(REPLIES[2 if event.track=="recorder" else 1],local).replace("{find}",find)
  offset=(first+2)%ENDINGS.size()
 var story:=[title,writer,house,question if hello.is_empty() else hello+sep+question,lead,turn]
 for i in 2:
  var route:Array=ENDINGS[(offset+i)%ENDINGS.size()].duplicate()
  if i==0 and not key.ends_with("/reply"):route=TRADE[event.track].duplicate()
  var goal:int=pool.pop_at((seed_value/(27+i*37))%pool.size())
  if event.track=="works" and i==0 and not key.ends_with("/reply"):
   for stop in [19,15,1]:
    if stop!=house and stop!=lead:
     goal=stop;pool.erase(stop);break
  route[1]=route[1].replace("{port}",place(goal))
  for column in [2,4]:route[column]=_line(route[column],local)
  route.insert(2,goal)
  story.append(route)
 return story

static func story(posts:Dictionary,key:String) -> Array:
 if key in Stories.TALES:return Stories.TALES[key]
 return generate(posts,key)

# Only the text of the invitation, discovery, postcard and postscript
# is adapted here. A translated place or subject is never a route key.
static func reading(posts:Dictionary,key:String)->Array:
 if key not in Stories.TALES:return generate(posts,key,true)
 var text:Array=Stories.TALES[key].duplicate(true)
 for column in [3,5]:text[column]=Language.t(text[column],"letters-paper")
 for choice in [6,7]:
  for column in [3,5]:text[choice][column]=Language.t(text[choice][column],"letters-paper")
 return text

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
