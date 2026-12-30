# SPDX-License-Identifier: GPL-3.0-or-later
extends "station_counter.gd"
## A port introduces the people with a story here. Their letters use the
## same saved correspondence as the captain's log and the quay encounter.
const POST=preload("personal_post.gd")
const Photos=preload("resident_portraits.gd")
const Words=preload("game_language.gd")
const WAX=Color("b15340")
const SHADE=[P.SOFT,P.BLUE,P.PEACH,P.PAPER,P.LILAC]
const DYE=[P.HEAD,OCEAN,RUST,HONEY,PLUM]
const STAGES=["Invitation","Choose your reply","Collect a postcard","Last letter","Postcard kept"]
const TAGS=["Here","Under way","New","Visit","Kept"]
const TRAVEL="Travel as a passenger or return to your ship to set course."
var cards:Array[Dictionary]=[]
var sender:=""
var origin:=""
var target:=""
var chosen_stop:=""
var goal:=-1
var part:=-1
var keepsake:=""
var title:=""
const Quay=preload("linden_supply/desk.gd")
var quay_second:=-1
# Draw commands keep a RID, not a strong reference to a local texture.
# Retain the original photograph for the lifetime of the open page.
var enclosure:Texture2D

func _process(dt:float):
 super._process(dt)
 if not is_visible_in_tree() or pc.page!=pc.REPLY or pc.letter_key!=Quay.KEY:return
 var now:int=pc.ship.flight.avionics.world.now
 if now==quay_second:return
 quay_second=now
 Quay.refresh(pc)

static func sign_text(source:String)->String:
 match source:
  "Here","Kept","Choose this path","Open journal","Read letter","Port stories":return Services.t(source)
  "Previous page","Next page","First letter","Postscript","Course set":return Words.t(source,"insets-paper")
  "Choose your reply","Keep the postcard","File in album":return Words.t(source,"insets-paper")
  "You can send your reply at the port.","Letter changed. Check your log.","Could not save. Your letter is unchanged.":
   return Words.t(source,"insets-paper")
  "Accept","Resume","Your ship":return Words.t(source,"voyage")
  "Visit","Set course":return Words.t(source,"passage")
  "Contact marked.":return Words.t(source,"conversation")
  "Tracking","Course plotted":return Words.t(source,"helm")
  "Route unavailable":return Words.t(source,"orchard")
  "Local flight":return Words.t(source,"online")
  "Cargo transfer":return Words.t(source,"landing")
  "Fuel":return Words.t(source,"station")
  "Return to your own ship.":return Words.t(source,"devices")
 return Words.t(source,"contact-signs")

static func writer(source:String)->String:
 return POST.display_writer(source)

# Translate only the labels in the actual transmission. Its destination, load
# and fuel reading come from the same snapshot as the representative's report.
static func ship_line(raw:String)->String:
 var fields:=raw.split(" · ")
 if fields.size() not in [3,4] or not fields[-1].begins_with("Fuel "):return raw
 fields[0]=sign_text(fields[0])
 if fields.size()==4 and Words.current()!="en":fields[1]=Words.t(fields[1].capitalize(),"mission")
 fields[-1]=sign_text("Fuel")+" "+fields[-1].trim_prefix("Fuel ")
 return " · ".join(fields)

static func notice_text(raw:String)->String:
 var parts:=raw.split(" · ",true,1)
 if parts.size()==2 and parts[0] in ["Course set","Course plotted","Tracking"]:
  return sign_text(parts[0])+" · "+parts[1]
 return sign_text(raw)

static func instruction_text(raw:String,port:String)->String:
 return POST.display_route(raw,port)

func letter_body(row:Dictionary)->String:
 var raw:String=row.body
 if row.get("correspondence",false):return raw
 if part<0:return sign_text(raw)
 if row.letter=="open":
  if part==2 and row.rank!=0:return instruction_text(raw,row.port)
  if part==3 and row.rank!=0:return sign_text("Your last letter is waiting at %s.")%row.port
  return raw
 if row.letter=="resume":return sign_text("Continue at %s. Your replies and any postcard you’ve collected are safe.")%target
 if row.letter in ["course","journal"]:
  var suffix:="\n\n"+TRAVEL
  var lead:=raw.trim_suffix(suffix)
  match part:
   1:lead=sign_text("Once you reach %s, open this letter in your journal and choose a reply.")%target
   2:lead=instruction_text(lead,target)
   3:lead=sign_text("Return to %s for a last letter.")%target
  return lead+("\n\n"+sign_text(TRAVEL) if raw.ends_with(suffix) else "")
 # The desk already adapted the letter. Its route is a separate label
 # because it contains the actual stop chosen for this flight.
 if row.choice>=0 or (row.letter=="" and row.name=="Your choice"):
  var lines:=raw.rsplit("\n\n",true,1)
  if lines.size()==2:
   var port:=target if row.choice>=0 else chosen_stop
   return lines[0]+"\n\n"+instruction_text(lines[1],port)
 return raw

# Only project the four visible rows. Leave the desk's operation, key,
# choice, original subject and private correspondence intact.
func display_card(source:Dictionary)->Dictionary:
 var card:=source.duplicate()
 if source.get("correspondence",false):return card
 if source.id=="staff":
  card.body=source.body.get_slice("\n",0)+"\n"+ship_line(source.body.get_slice("\n",1))
 elif source.has("rank"):
  card.name=POST.display_title(source.name)
  card.sender=writer(source.sender)
  card.measure=card.sender+"  ·  "+source.port
  card.tag=sign_text("Set aside" if source.withdrawn else TAGS[source.rank])
 elif part<0:
  card.name=sign_text(source.name);card.measure=sign_text(source.measure)
 elif source.choice>=0:
  card.name=Words.t(source.name,"insets-paper")
  card.measure=source.measure.get_slice("  /  ",1)
  card.tag=sign_text("Reply %d")%(source.choice+1)
 elif source.letter in ["course","journal"]:
  card.name=Words.t("Next  ·  %s","ferries")%target
  card.measure=sender+"  /  "+sign_text("Awaiting you")
 elif source.letter=="answer" and part==3:
  card.name=sign_text("Back at %s")%target
  card.measure=sender+"  ·  "+sign_text("Postscript")
 elif source.letter=="" and source.name=="Your choice":
  card.name=sign_text(source.name);card.measure=Words.t(source.measure,"insets-paper")
 elif source.letter=="" and source.name=="First letter":
  card.name=sign_text(source.name);card.measure=sender+"  ·  "+origin
 elif source.letter=="":
  card.name=sign_text(source.name)
  if source.measure.ends_with("  ·  Home again"):card.measure=sender+"  ·  "+sign_text("Home again")
  else:card.measure=chosen_stop+"  ·  "+sign_text("Souvenir")
 else:
  card.name=Words.t(source.name,"insets-paper") if part==2 and source.letter=="answer" else title
  card.measure=sender+"  ·  "+target
 return card

func present():
 var row:Dictionary=pc.items[pc.index]
 sender="";origin="";target="";chosen_stop="";goal=-1;part=-1;keepsake="";title=""
 var key:String=pc.letter_key if pc.page==pc.REPLY else row.get("key","")
 var book=pc.ship.flight.avionics.world.record
 if key!="" and not pc.ship.crew.bridge.guest and POST.ready(book,key):
  var tale:=POST.story(book.post,key)
  var state:Dictionary=book.post.get(key,{})
  title=POST.display_title(tale[0]);sender=writer(tale[1]);origin=POST.place(tale[2]);goal=POST.destination(tale,state)
  part=state.get("step",0)
  if row.choice>=0:goal=tale[6+int(row.choice)][2]
  elif part==0 and row.letter=="answer":goal=tale[4]
  target=POST.place(goal)
  if part>=2:
   var branch:Array=tale[6+int(state.path)]
   chosen_stop=POST.place(branch[2])
   if part>=3:keepsake=sign_text(branch[4])
 # Only the single itinerary faces a full letter. Lists, replies and their
 # confirmation overlay keep the normal shelf and action geometry.
 var body:="" if row.id=="staff" else letter_body(row)
 var correspondence:bool=pc.page==pc.REPLY and row.get("correspondence",false)
 enclosure=preload("supper/words.gd").photo() if correspondence and row.letter=="picture" else null
 if correspondence:
  sender=row.name
  origin=row.measure
 var illustrated:bool=pc.page==pc.REPLY and part==0 and pc.items.size()==1
 var travel:=sign_text(TRAVEL) if illustrated and row.letter=="course" and not pc.action.visible else ""
 arrange_counter(396.,PaperSpread.new(body,travel) if illustrated or correspondence else null)
 if pc.items.size()==1 and row.id=="staff":buttons[0].size.y=396
 cards.clear()
 for i in buttons.size():
  if not buttons[i].visible:continue
  var card:=display_card(pc.items[first+i])
  cards.append(card)
  buttons[i].accessibility_name=card.name+"  "+card.measure+"  "+card.get("tag","")
 for i in 2:arrows[i].accessibility_name=sign_text("Previous page" if i==0 else "Next page")
 var selected:Dictionary=cards[pc.index-first]
 if row.id!="staff":selected.body=body
 # The shared review sheet reads these controls before a reply is sent.
 pc.title.text=selected.name;pc.figures.text=selected.measure;pc.description.text=selected.body
 if pc.action.visible and row.has("letter"):pc.action.text=sign_text(pc.action.text)

func envelope(c:Vector2,tone:Color,ink:Color):
 draw_set_transform(c,-.13)
 box(Rect2(-29,-17,58,39),Color(ink,.17),Color.TRANSPARENT,6,0)
 box(Rect2(-29,-20,58,38),tone,ink,6,2)
 for dy in [-17,16]:
  draw_polyline(PackedVector2Array([Vector2(-27,dy),Vector2(0,1),Vector2(27,dy)]),ink,1.7,true)
 draw_circle(Vector2.ZERO,7,WAX,true,-1,true)
 draw_circle(Vector2.ZERO,4,Color("f7c58e"),false,1.,true)
 draw_set_transform(Vector2.ZERO)

static func badge_icon(contact:int)->String:
 match contact:
  POST.R.ENVOY:return "friends"
  POST.R.PATHFINDER:return "scan"
  POST.R.HAULER:return "market"
 return "station"

func portrait(c:Vector2,r:float,item:Dictionary):
 var person:Dictionary=item.person
 var tint:Color=person.uniform
 draw_circle(c,r+5.,P.CREAM,true,-1,true)
 draw_circle(c,r,tint.lerp(P.CREAM,.53),true,-1,true)
 # The first draw only requests a print. The shared studio queues the
 # redraw when the photo is ready. Never leave an icon behind its cutout.
 if not Photos._prints.has(Photos.key(person)):
  P.Icons.draw(self,badge_icon(item.contact),c,r*1.1,P.HEAD)
 Photos.draw(self,Rect2(c-Vector2.ONE*r,Vector2.ONE*2.*r),person)
 draw_circle(c,r,tint,false,2.,true)

func seal(c:Vector2,initial:String):
 for i in 22:draw_circle(c+Vector2.from_angle(i*TAU/22.)*32,5.5,WAX,true,-1,true)
 draw_circle(c,33,WAX,true,-1,true)
 draw_circle(c,29,P.PEACH,false,1.6,true)
 centered(c.x,c.y+11,initial.left(1),45,32,P.CREAM)

func letter_tile(i:int,row:Dictionary):
 var r:=buttons[i].get_rect()
 var c:=Vector2(149,r.get_center().y)
 var rank:int=row.rank
 var tag:String=row.tag
 var selected:bool=pc.index==first+i
 P.row(self,r,selected,false,false,21)
 envelope(c,P.CREAM if selected else SHADE[rank],DYE[rank])
 P.print_at(self,Vector2(201,c.y-3),row.name,323,23,INK,0,1000)
 P.print_at(self,Vector2(201,c.y+24),row.measure,452,19,P.HEAD,0,800)
 P.pill(self,Rect2(535,c.y-28,133,32),P.CREAM if selected or rank==3 else SHADE[rank])
 centered(601,c.y-6,tag,115,17,P.HEAD if selected else INK)

func story_card(row:Dictionary):
 var area:=counter_spread.prose if counter_spread else P.INSPECTOR
 var left:=area.position.x
 for i in roundi(area.size.x/28.):
  var x:=left+7.+i*28
  draw_line(Vector2(x,151),Vector2(x+13,144),WAX if i%2 else OCEAN,4.,true)
 seal(Vector2(left+37,208),sender)
 P.print_at(self,Vector2(left+91,205),sender,area.size.x-98,27,P.HEAD,0,1000)
 P.print_at(self,Vector2(left+91,231),origin,area.size.x-98,19,INK,0,800)
 if counter_spread:
  var y:=area.position.y-10.
  draw_dashed_line(Vector2(left,y),Vector2(area.end.x,y),P.RULE,2.,6.)
  counter_spread.draw_text(self,INK)
  if row.get("correspondence",false):
   if row.get("window",false) and row.letter=="picture":
    var image:=enclosure
    if image:
     # Same print Tisa hands the captain. Leave the shaped prose intact.
     var top:=area.position.y+counter_spread.paragraph.get_size().y+P.LIST_GAP
     var room:=counter_spread.action.end.y-top
     var size:=image.get_size()*minf((area.size.x-12.)/image.get_width(),room/image.get_height())
     if size.y>32.:
      var at:=Rect2(Vector2(area.get_center().x-size.x*.5,top),size)
      draw_rect(at.grow(5.),P.CREAM)
      draw_texture_rect(image,at,false)
   return
 else:
  divider(260)
  P.lines(self,Rect2(780,277,401,179),row.body,21,INK,750)
 var summary:=sign_text(STAGES[part])
 if row.letter!="open":summary+="  ·  "+target
 if part==4:summary=keepsake
 elif row.choice>=0:summary=sign_text("Your reply decides where you go next")
 elif part==0 and row.letter=="answer":summary=sign_text("No deadline")
 elif row.letter=="course":summary=sign_text("Start at the sender’s port")
 elif row.letter=="resume" or row.get("withdrawn",false):summary=sign_text("Set aside")+"  ·  "+target
 if message!="":summary=notice_text(message)
 var tint:=P.LILAC if part==4 else P.BLUE
 var status:=counter_spread.status if counter_spread else Rect2(780,468,401,52)
 P.pill(self,status,tint)
 P.Icons.draw(self,"assigned" if part==4 else "pin",Vector2(left+28,status.get_center().y),25,PLUM if part==4 else OCEAN)
 if counter_spread:
  PaperSpread.label(self,Rect2(left+49,status.position.y+2,status.size.x-65,status.size.y-4),summary,18,INK)
 elif P.face().get_string_size(summary,0,-1,18).x>331:
  P.lines(self,Rect2(832,471,331,47),summary,18,INK,900,HORIZONTAL_ALIGNMENT_CENTER)
 else:centered(997,501,summary,331,18)
 if not pc.action.visible and part>=0:
  var hint:="Postcard saved" if part==4 else "Read only" if row.letter=="" else "Return to your ship to set course"
  if counter_spread:PaperSpread.label(self,counter_spread.action,sign_text(hint),18,P.HEAD)
  else:centered(980,571,sign_text(hint),392,18,P.HEAD)

# The first sheet pairs the request with the actual journey. Compute the
# regions only when presenting an invitation, never by plotting a route.
func itinerary():
 var port:int=pc.local_port()
 var start:int=POST.R.CONTACTS[port].sector if port>=0 else pc.ship.flight.avionics.sector
 var finish:int=POST.R.CONTACTS[goal].sector
 var legs:=POST.R.passage(start,finish)
 var crossing:=sign_text("Local flight" if start==finish else "No direct route")
 if start!=finish and not legs.is_empty():
  crossing=sign_text("1 jump") if legs.size()==1 else sign_text("Jumps · %d")%legs.size()
 var panel:=buttons[0].get_rect()
 var middle:=panel.get_center().x
 var span:=panel.size.x*.5
 P.row(self,panel,true,false,false,25)
 P.pill(self,Rect2(middle-111,219,222,40),P.CREAM)
 centered(middle,246,crossing,208,20,P.HEAD)
 var path:=PackedVector2Array()
 for i in 49:
  var t:=i/48.
  path.append(Vector2(middle+(t-.5)*span,351-64*sin(t*PI)))
 for i in range(0,48,2):draw_line(path[i],path[i+1],P.SEA,2.5,true)
 envelope(path[24],P.CREAM,HONEY)
 for i in 2:
  var c:=path[48*i]
  var id:int=goal if i else port
  var kind:String=POST.R.CONTACTS[id].kind if id>=0 else "ship"
  var area:int=finish if i else start
  var ink:=P.HEAD if i else OCEAN
  draw_circle(c,54,P.CREAM,true,-1,true)
  draw_circle(c,46,P.SOFT if i else P.BLUE,true,-1,true)
  P.Icons.draw(self,"pin" if kind=="island" else kind,c,49,ink)
  var x:=c.x-span*.5+8.
  PaperSpread.label(self,Rect2(x,407,span-16,54),POST.place(id) if id>=0 else sign_text("Your ship"),23,INK)
  PaperSpread.label(self,Rect2(x,461,span-16,34),POST.R.NAMES[area],18,P.HEAD)
 draw_dashed_line(Vector2(panel.position.x+20,498),Vector2(panel.end.x-20,498),P.RULE,2.,6.)
 var instruction:="At the next port you’ll get to choose your reply." if pc.items[pc.index].letter=="answer" else "You’ll meet the writer at this port."
 PaperSpread.label(self,Rect2(panel.position.x+18,505,panel.size.x-36,78),sign_text(instruction),20,INK,800)

func staff_card(i:int,item:Dictionary):
 var r:=buttons[i].get_rect()
 var selected:bool=pc.index==first+i
 P.row(self,r,selected,false,false,22)
 var c:=r.get_center()
 if pc.items.size()==1:
  portrait(c-Vector2(0,40),114,item)
  centered(c.x,c.y+113,item.name,504,30,INK)
  centered(c.x,c.y+149,sign_text("Port representative"),500,22,P.HEAD)
  return
 var radius:=clampf(r.size.y*.37,28.,62.)
 portrait(Vector2(119+radius,c.y),radius,item)
 var x:=136+2*radius
 P.print_at(self,Vector2(x,c.y-4),item.name,662-x,25,INK)
 P.print_at(self,Vector2(x,c.y+24),sign_text("Port representative"),662-x,20,P.HEAD)

func report(row:Dictionary):
 heading(sign_text("Ship report"),"radio",P.BLUE,OCEAN)
 P.lines(self,Rect2(780,196,401,98),row.body.get_slice("\n",0),23,INK,800)
 divider(300)
 P.card(self,Rect2(780,317,401,149),P.BLUE,21,false)
 draw_circle(Vector2(816,352),22.,P.CREAM,true,-1,true)
 P.Icons.draw(self,"ship",Vector2(816,352),31,OCEAN)
 P.print_at(self,Vector2(851,360),row.measure,310,25,INK,0,1000)
 var signal_line:String=row.body.get_slice("\n",1)
 var fields:=signal_line.rsplit(" · ",true,2)
 if fields.size()==3:
  P.lines(self,Rect2(800,374,361,48),fields[0],19,INK,850)
  # Keep the fuel fraction together even with a long cargo or port name.
  var width:=minf(164.,ceilf(P.face().get_string_size(fields[2],0,-1,18).x)+24.)
  P.Icons.draw(self,"pin",Vector2(810,440),20,OCEAN)
  P.print_at(self,Vector2(829,447),fields[1],322.-width,18,INK)
  P.pill(self,Rect2(1161.-width,423,width,34),P.CREAM)
  centered(1161.-width*.5,447,fields[2],width-16.,18,P.HEAD)
 else:P.lines(self,Rect2(800,379,361,78),signal_line,20,INK,850)
 if message!="":P.lines(self,Rect2(780,474,401,54),notice_text(message),18,P.HEAD)

func _draw():
 if not visible or pc.items.is_empty() or pc.page not in [pc.LETTERS,pc.REPLY,pc.CONTACTS]:return
 if pc.index<first or pc.index>=first+cards.size():return
 var row:Dictionary=cards[pc.index-first]
 var contacts:bool=pc.page==pc.CONTACTS
 var reading:bool=pc.page==pc.REPLY
 var caption:String=(title if part>=0 else row.name) if reading else "Local contacts" if contacts else "Letters from residents"
 var place:String=pc.latest_label.text if contacts else sign_text("Port stories")
 paper(caption,"friends" if contacts else "chat",place)
 if reading and part>=0:
  for j in 4:
   var x:=749+j*38
   P.pill(self,Rect2(x,42,31,9),P.SUN if j<part else P.CREAM)
 for i in buttons.size():
  if not buttons[i].visible:continue
  var item:Dictionary=cards[i]
  if item.has("rank"):letter_tile(i,item)
  elif item.id=="staff":staff_card(i,item)
  elif counter_spread and not item.get("correspondence",false):itinerary()
  elif item.get("choice",-1)>=0:
   tile(i,item.name,item.measure,"course",P.BLUE,OCEAN,item.tag)
  else:
   var history:bool=item.get("letter","")==""
   tile(i,item.name,item.measure,"list" if history else item.get("symbol","chat"),P.LILAC if history else P.PEACH,PLUM if history else RUST)
 if row.id=="staff":report(row)
 elif part>=0 or (reading and row.get("correspondence",false)):story_card(row)
 else:
  heading(row.name,"chat")
  P.lines(self,Rect2(780,210,401,240),row.body,22,INK)
