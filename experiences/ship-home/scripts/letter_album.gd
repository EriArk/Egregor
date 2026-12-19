# SPDX-License-Identifier: GPL-3.0-or-later
extends "station_counter.gd"
## A port introduces the people with a story here. Their letters use the
## same saved correspondence as the captain's log and the quay encounter.
const POST=preload("personal_post.gd")
const PORTRAIT={"Kimono_Female":1,"Casual_Female":2,"OldClassy_Male":3}
const WAX=Color("b15340")
const SHADE=[P.SOFT,P.BLUE,P.PEACH,P.PAPER,P.LILAC]
const DYE=[P.HEAD,OCEAN,RUST,HONEY,PLUM]
const STAGES=["Invitation","Choose a reply","Collect a postcard","Last letter","Postcard kept"]
var sender:=""
var origin:=""
var target:=""
var goal:=-1
var part:=-1
var keepsake:=""
var title:=""

func present():
 var row:Dictionary=pc.items[pc.index]
 arrange_counter()
 if pc.items.size()==1 and (row.id=="staff" or (pc.page==pc.REPLY and row.get("step")==0)):
  buttons[0].size.y=396
 sender="";origin="";target="";goal=-1;part=-1;keepsake="";title=""
 var key:String=pc.letter_key if pc.page==pc.REPLY else row.get("key","")
 var book=pc.ship.flight.avionics.world.record
 if key=="" or pc.ship.crew.bridge.guest or not POST.ready(book,key):return
 var tale:=POST.story(book.post,key)
 var state:Dictionary=book.post.get(key,{})
 title=tale[0];sender=tale[1];origin=POST.place(tale[2]);goal=POST.destination(tale,state)
 part=state.get("step",0)
 if row.choice>=0:goal=tale[6+int(row.choice)][2]
 elif part==0 and row.letter=="answer":goal=tale[4]
 target=POST.place(goal)
 if part>=3:keepsake=tale[6+int(state.path)][4]

func envelope(c:Vector2,tone:Color,ink:Color):
 draw_set_transform(c,-.13)
 box(Rect2(-29,-17,58,39),Color(ink,.17),Color.TRANSPARENT,6,0)
 box(Rect2(-29,-20,58,38),tone,ink,6,2)
 for dy in [-17,16]:
  draw_polyline(PackedVector2Array([Vector2(-27,dy),Vector2(0,1),Vector2(27,dy)]),ink,1.7,true)
 draw_circle(Vector2.ZERO,7,WAX,true,-1,true)
 draw_circle(Vector2.ZERO,4,Color("f7c58e"),false,1.,true)
 draw_set_transform(Vector2.ZERO)

func portrait(c:Vector2,r:float):
 var staff:Dictionary=pc.desk.Rooms.STAFF[pc.ship.flight.avionics.CATALOG[pc.local_port()].site]
 draw_circle(c,r,staff.color.lightened(.42),true,-1,true)
 if staff.model in PORTRAIT:draw_texture_rect(pc.desk.CAST[PORTRAIT[staff.model]],Rect2(c-Vector2.ONE*r,Vector2.ONE*2.*r),false)
 else:S.Icons.draw(self,"user",c,r,P.HEAD)

func seal(c:Vector2,initial:String):
 for i in 22:draw_circle(c+Vector2.from_angle(i*TAU/22.)*32,5.5,WAX,true,-1,true)
 draw_circle(c,33,WAX,true,-1,true)
 draw_circle(c,29,P.PEACH,false,1.6,true)
 centered(c.x,c.y+11,initial.left(1),45,32,P.CREAM)

func letter_tile(i:int,row:Dictionary):
 var r:=buttons[i].get_rect()
 var c:=Vector2(149,r.get_center().y)
 var rank:int=row.rank
 var tag:String="Set aside" if row.withdrawn else ["Here","Under way","New","Visit","Kept"][rank]
 var selected:bool=pc.index==first+i
 box(r,P.SOFT if selected else P.PAPER,P.SEA if selected else P.RULE,21,3 if selected else 1)
 envelope(c,P.CREAM if selected else SHADE[rank],DYE[rank])
 P.print_at(self,Vector2(201,c.y-3),row.name,323,23,INK,0,1000)
 P.print_at(self,Vector2(201,c.y+24),row.sender+"  ·  "+row.port,452,18,P.MUTED)
 P.pill(self,Rect2(535,c.y-28,133,32),P.CREAM if selected or rank==3 else SHADE[rank])
 centered(601,c.y-6,tag,115,17,DYE[rank])

func story_card(row:Dictionary):
 for i in 14:
  var x:=787.+i*28
  draw_line(Vector2(x,151),Vector2(x+13,144),WAX if i%2 else OCEAN,4.,true)
 seal(Vector2(817,208),sender)
 P.print_at(self,Vector2(871,205),sender,303,27,P.HEAD,0,1000)
 P.print_at(self,Vector2(871,231),origin,303,19,P.MUTED)
 divider(260)
 P.lines(self,Rect2(780,277,401,179),row.body,21,INK,750)
 var summary:String=STAGES[part] if row.letter=="open" else STAGES[part]+"  ·  "+target
 if part==4:summary=keepsake
 elif row.choice>=0:summary="Your reply sets the next stop"
 elif part==0 and row.letter=="answer":summary="No deadline"
 elif row.letter=="course":summary="Visit the writer to begin"
 elif row.letter=="resume" or row.get("withdrawn",false):summary="Set aside  ·  "+target
 if message!="":summary=message
 var tint:=P.LILAC if part==4 else P.BLUE
 P.pill(self,Rect2(780,468,401,52),tint)
 S.Icons.draw(self,"assigned" if part==4 else "pin",Vector2(808,494),25,PLUM if part==4 else OCEAN)
 if P.face().get_string_size(summary,0,-1,18).x>331:
  P.lines(self,Rect2(832,471,331,47),summary,18,INK,900,HORIZONTAL_ALIGNMENT_CENTER)
 else:centered(997,501,summary,331,18)
 if not pc.action.visible and part>=0:
  centered(980,571,"Postcard saved" if part==4 else "Read only" if row.letter=="" else "Return to your ship to set course",392,18,P.MUTED)

# The first sheet pairs the request with the actual journey. Compute the
# regions only when presenting an invitation, never by plotting a route.
func itinerary():
 var port:int=pc.local_port()
 var start:int=POST.R.CONTACTS[port].sector if port>=0 else pc.ship.flight.avionics.sector
 var finish:int=POST.R.CONTACTS[goal].sector
 var legs:=POST.R.passage(start,finish)
 var crossing:="Local flight" if start==finish else "1 jump" if legs.size()==1 else "%d jumps"%legs.size() if legs.size()>1 else "No direct route"
 var panel:=Rect2(99,198,587,396)
 box(panel,P.PAPER,P.RULE,25)
 P.pill(self,Rect2(298,219,188,40),P.CREAM)
 centered(392,246,crossing,175,20,P.HEAD)
 var path:=PackedVector2Array()
 for i in 49:
  var t:=i/48.
  path.append(Vector2(219+t*346,351-64*sin(t*PI)))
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
  S.Icons.draw(self,"pin" if kind=="island" else kind,c,49,ink)
  centered(c.x,442,POST.place(id) if id>=0 else "Your ship",230,23,INK)
  centered(c.x,471,POST.R.NAMES[area],225,18,ink)
 draw_dashed_line(Vector2(122,498),Vector2(661,498),P.RULE,2.,6.)
 var instruction:="Choose how to help at the next port." if pc.items[pc.index].letter=="answer" else "Visit this port to meet the writer."
 P.lines(self,Rect2(129,522,527,60),instruction,20,P.MUTED,800,HORIZONTAL_ALIGNMENT_CENTER)

func staff_card(i:int,item:Dictionary):
 var r:=buttons[i].get_rect()
 var selected:bool=pc.index==first+i
 box(r,P.SOFT if selected else P.PAPER,P.SEA if selected else P.RULE,22,3 if selected else 1)
 var c:=r.get_center()
 if pc.items.size()==1:
  portrait(c-Vector2(0,40),114)
  centered(c.x,c.y+113,item.name,504,30,INK)
  centered(c.x,c.y+149,"Port representative",500,22,P.HEAD)
  return
 var radius:=clampf(r.size.y*.37,28.,62.)
 portrait(Vector2(119+radius,c.y),radius)
 var x:=136+2*radius
 P.print_at(self,Vector2(x,c.y-4),item.name,662-x,25,INK)
 P.print_at(self,Vector2(x,c.y+24),"Port representative",662-x,20,P.HEAD)

func report(row:Dictionary):
 heading("Ship report","radio",P.BLUE,OCEAN)
 P.lines(self,Rect2(780,213,401,101),row.body.get_slice("\n",0),23,INK,800)
 divider(321)
 box(Rect2(780,344,401,122),P.BLUE,Color.TRANSPARENT,20,0)
 S.Icons.draw(self,"ship",Vector2(814,381),34,OCEAN)
 P.print_at(self,Vector2(844,388),row.measure,313,24,OCEAN)
 P.lines(self,Rect2(800,407,365,51),row.body.get_slice("\n",1),18,INK)
 note()

func _draw():
 if not visible or pc.items.is_empty() or pc.page not in [pc.LETTERS,pc.REPLY,pc.CONTACTS]:return
 var row:Dictionary=pc.items[pc.index]
 var contacts:bool=pc.page==pc.CONTACTS
 var reading:bool=pc.page==pc.REPLY
 var caption:String=title if reading else "Local contacts" if contacts else "Letters from residents"
 var place:String=pc.latest_label.text if contacts else "Port stories"
 paper(caption,"friends" if contacts else "chat",place)
 if reading and part>=0:
  for j in 4:
   var x:=749+j*38
   P.pill(self,Rect2(x,42,31,9),P.SUN if j<part else P.CREAM)
 for i in buttons.size():
  if not buttons[i].visible:continue
  var item:Dictionary=pc.items[first+i]
  if item.has("rank"):letter_tile(i,item)
  elif item.id=="staff":staff_card(i,item)
  elif reading and part==0 and pc.items.size()==1:itinerary()
  elif item.get("choice",-1)>=0:
   tile(i,item.name,item.measure.get_slice("  /  ",1),"course",P.BLUE,OCEAN,"Reply "+str(item.choice+1))
  else:
   var history:bool=item.get("letter","")==""
   tile(i,item.name,item.measure,"list" if history else item.get("symbol","chat"),P.LILAC if history else P.PEACH,PLUM if history else RUST)
 if row.id=="staff":report(row)
 elif part>=0:story_card(row)
 else:
  heading(row.name,"chat")
  P.lines(self,Rect2(780,210,401,240),row.body,22,INK)
