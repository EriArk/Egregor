# SPDX-License-Identifier: GPL-3.0-or-later
extends "office_strip.gd"
## The helm's live readouts and circuit selectors share the engineering model.
## All buttons are navigation only. Power changes still require the console.
const Fleet=preload("fleet.gd")
const BridgeWords=preload("bridge_words.gd")
const MODULE_ICONS:=["boost","shield","radar","radio","jump","extend"]
const LINKS:={"logbook":"list","dispatch":"globe","local-credits":"bag","fuel-supply":"fuel","guest-seats":"friends","freight-pallet":"cargo","scout":"launch","buggy":"manual","office":"pin","passage-status":"course","shared-dispatch":"radio"}
const SYSTEM_AREAS:=[Rect2(49,160,536,345),Rect2(603,420,626,166),Rect2(49,517,262,69),Rect2(322,517,263,69)]
# Left, right, up and down. Align the split pane with the nearest circuit row.
const NEIGHBOURS:=[[0,4,0,2],[3,1,8,1],[2,3,0,2],[2,1,0,3],
 [0,5,4,6],[4,5,5,7],[0,7,4,8],[6,7,5,9],[0,9,6,1],[8,9,7,1]]
var quick:Array[Button]=[]
var clan_art:Array[Texture2D]=[]
var second:=-1
const I=preload("res://scripts/interior.gd")
const grain=preload("res://assets/cabin/walnut-veneer.png")
const mesh=preload("res://assets/cabin/bronze-weave.png")
const cream=Color("fff3d7")
const ink=Color("153237")
const mute=Color("aec7bd")
const brass=I.BRASS
const gold=Color("ffda93")
const mint=I.SEA_GLASS
const night=Color("0c2026")
const seam=Color("0b161a")
const trim=Color("456762")
const blue=Color("b4d8ef")
func setup(computer):
 capacity=4
 super.setup(computer)
 for i in NEIGHBOURS.size():
  var r:Rect2=SYSTEM_AREAS[i] if i<4 else Rect2(621+(i-4)%2*296,222+((i-4)/2)*60,285,53)
  quick.append(hit(r,"",inspect.bind(i)))

func inspect(i:int):
 if pc.page!=0 or i>=pc.items.size():return
 pc.select(i)
 if i!=0:pc.activate()

func move_selection(dir:Vector2i):
 var step:=0 if dir.x<0 else 1 if dir.x>0 else 2 if dir.y<0 else 3
 pc.select(NEIGHBOURS[pc.index][step])

func present():
 var face:=BridgeWords.font()
 if heading_font.base_font!=face:heading_font.base_font=face
 var systems:bool=pc.page==0
 var single:bool=pc.page in [pc.CLAN,pc.BUSINESS]
 display(507,81,Vector2(910,332))
 if systems or single:
  for b in buttons+arrows:b.hide()
 else:
  for i in arrows.size():
   arrows[i].accessibility_name=BridgeWords.t("Previous page" if i==0 else "Next page")
  for i in buttons.size():
   if not buttons[i].visible:continue
   var data:=card(pc.items[first+i])
   buttons[i].accessibility_name=data[2]+"  "+data[3]
 for i in quick.size():
  quick[i].visible=systems
  if systems:
   var row:Dictionary=pc.items[i]
   var reading:String=row.measure
   if row.has("circuit"):
    var a=pc.ship.flight.avionics
    reading=BridgeWords.t("%d MW")%a.MODULE_MW[row.circuit] if a.enabled[row.circuit] else BridgeWords.t("Offline")
   quick[i].accessibility_name=BridgeWords.t(row.name)+" "+reading
 if pc.page==pc.CLAN and clan_art.is_empty():
  for name in ["island","station"]:
   var path:String="res://market/plaza/assets/transit/arrival-"+name+".jpg"
   if ResourceLoader.exists(path):clan_art.append(load(path))
 second=pc.ship.flight.avionics.world.now
 queue_redraw()

func tick(now:int):
 if now==second:return
 second=now
 queue_redraw()

func card(row:Dictionary)->Array:
 var symbol:String=LINKS.get(row.id,row.get("symbol","course"))
 if row.has("field_op"):symbol="launch" if row.field_op in ["fighter","fighter-bay"] else "manual"
 # The survey office's measure is a station name. Route,
 # wallet and supply reports already arrive in the captain's language.
 var title:String=row.name
 if row.id in ["office","logbook","passage-status","guest-seats","freight-pallet","hangar","scout"]:
  title=BridgeWords.t(title)
 return [symbol,mint,title,_measure(row.id,row.measure)]

func _measure(id:String,value:String)->String:
 return BridgeWords.t(value) if id in ["logbook","freight-pallet","hangar"] else value

func style_tab(button:Button,i:int,active:bool):
 # Language may change without a change of focus. Always use the source tab.
 var caption:=BridgeWords.t(pc.TABS[i])
 if button.text!=caption:button.text=caption
 var face:=BridgeWords.font()
 if button.get_theme_font("font")!=face:button.add_theme_font_override("font",face)
 if button.get_meta("bridge_active",-1)==int(active):return
 button.set_meta("bridge_active",int(active))
 var fill:=Color("f6e8c8") if active else Color("254950")
 var tone:=ink if active else cream
 for state in ["normal","hover","pressed","hover_pressed"]:
  var rim:=gold if state!="normal" else Color("c69c63") if active else trim
  var style:=S.frame(fill if state=="normal" else fill.lightened(.14),rim,12,4,11)
  style.border_width_bottom=4
  style.content_margin_left=38
  style.shadow_size=3;style.shadow_offset=Vector2(0,2);style.shadow_color=seam
  button.add_theme_stylebox_override(state,style)
  button.add_theme_color_override("font_"+state+"_color",tone)
 button.add_theme_color_override("font_color",tone)
 button.add_theme_font_size_override("font_size",21)
 S.mark(button,pc.TAB_ICONS[i],ink if active else brass,23,14)

func block(r,fill,border=Color.TRANSPARENT,radius=14,b=1,depth=0):
 var s=StyleBoxFlat.new()
 s.bg_color=fill;s.border_color=border;s.set_border_width_all(b)
 s.set_corner_radius_all(radius)
 if depth:s.shadow_size=depth;s.shadow_offset=Vector2(0,depth*.5);s.shadow_color=Color("020f11a0")
 draw_style_box(s,r)
func line(x1,y1,x2,y2,col,w=1.):
 draw_line(Vector2(x1,y1),Vector2(x2,y2),col,w,true)
# The strip's regular face needs the same CJK fallbacks as its headings.
func text(at:Vector2,value:String,width:float,px:int,tint:Color,align:=HORIZONTAL_ALIGNMENT_LEFT):
 var face:=heading_font.base_font
 while px>14 and face.get_string_size(value,align,-1,px).x>width:px-=1
 draw_string(face,at,value,align,width,px,tint)

func prose(r:Rect2,value:String,px:int,tone:Color):
 var face:=heading_font.base_font
 while px>14 and face.get_multiline_string_size(value,0,r.size.x,px).y>r.size.y:px-=1
 draw_multiline_string(face,r.position+Vector2(0,face.get_ascent(px)),value,0,r.size.x,px,-1,tone)

func label(x,y,value,sz,col=cream,align=0,bold=false,width:=-1.):
 var f:Font=heading_font if bold else heading_font.base_font
 while width>0 and sz>14 and f.get_string_size(value,0,-1,sz).x>width:sz-=1
 var extent:=f.get_string_size(value,0,-1,sz).x
 draw_string(f,Vector2(roundf(x-extent*align),roundf(y+sz*.34)),value,0,width,sz,col)
func edge(r,c=trim,rad=13):
 block(Rect2(r.position+Vector2(0,2),r.size),Color("92d2bd38"),Color.TRANSPARENT,rad,0)
 block(r,seam,seam,rad,1,2)
 block(r.grow(-2),night,c,rad-2,1)
func icon(x,y,key,sz,col=mint):
 S.Icons.draw(self,key,Vector2(x,y),sz,col)
func slotted(x,y):
 var p=Vector2(x,y)
 draw_circle(p,5.6,Color("211914"));draw_circle(p,4.5,brass)
 draw_arc(p,3.6,3.4,5.9,15,gold,1,true)
 line(x-2,y+2,x+2,y-2,Color("704331"),1.6)
func light(x,y,tone,rad=3.):
 for j in [3,2]:draw_circle(Vector2(x,y),j*rad,Color(tone,.032*j))
 draw_circle(Vector2(x,y),rad,tone)
func chassis():
 draw_rect(Rect2(0,0,1280,720),Color("0b1c1d"))
 draw_texture_rect(grain,Rect2(0,0,1280,720),false,Color("cbac93"))
 for x in [0,1]:
  var px=9+1261*x
  line(px,0,px,720,Color("251a13"),2)
  line(px+1,0,px+1,720,Color("d8a671aa"),1)
 block(Rect2(18,12,1244,696),Color("402e24"),Color("271812"),32,3,9)
 block(Rect2(20,14,1240,692),Color("16353b"),brass,30,2)
 block(Rect2(25,19,1230,682),Color("18393e"),Color("102729"),26,2)
 block(Rect2(28,22,1224,676),Color("17363b"),Color("47706b"),24,1)
 for y in [37,683]:slotted(42,y)
 var p=Vector2(81,57)
 draw_circle(p,24,seam);draw_circle(p,22,brass);draw_circle(p,20,night)
 icon(81,57,"terminal",26,mint)
 label(119,56,BridgeWords.t("Deck equipment" if pc.page==pc.DECK else "Ship computer"),31,cream,0,true,356)
 block(Rect2(525,46,230,22),seam,Color("59716b"),9)
 draw_texture_rect(mesh,Rect2(530,50,220,14),false,Color("bf9e84"))
 for i in 3:
  for j in 42:draw_circle(Vector2(537+5*j,52+i*5),1.35,Color("120f0d"))
 for x in [496,784]:line(x-11,57,x+11,57,brass)
 edge(Rect2(829,30,250,47),Color("836e4d"),17)
 icon(855,53,"bag",22,gold)
 text(Vector2(875,60),pc.account.text,184,20,gold,HORIZONTAL_ALIGNMENT_RIGHT)

func vessel(r:Rect2,a):
 var craft:Texture2D=pc.ship_art.texture
 edge(r,Color("947f5e"),20)
 var cx=r.get_center().x
 var cy=r.get_center().y-3
 var cy0=r.position.y+32
 var scale_factor=(r.size.y-102)/210.
 for y in range(214,int(r.end.y)-60,18):
  for x in range(78,567,18):
   draw_circle(Vector2(x,y),.93,Color(mint,.16))
 draw_set_transform(Vector2(cx,cy),0,Vector2(1,.405*scale_factor))
 for i in 4:
  draw_circle(Vector2.ZERO,215.-i*29.,Color(mint,.017))
 for radius in [121.,163.,203.,227.]:
  draw_arc(Vector2.ZERO,radius,0,TAU,150,Color(mint,.25),1.4,true)
 for i in 100:
  var k=Vector2.from_angle(i*.01*TAU)
  draw_line(k*223,k*(231 if i%5 else 236),Color(brass,.57 if i%5==0 else .29),1.6,true)
 draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
 var extent=craft.get_size()
 extent*=minf((r.size.x-89)/extent.x,(r.size.y-132)/extent.y)
 var middle=Vector2(cx,cy)
 draw_texture_rect(craft,Rect2(middle-extent*.5,extent),false)
 var model:Dictionary=Fleet.MODELS[pc.ship.store.model]
 strong(Vector2(71,202),model.title,220,26,cream)
 text(Vector2(293,200),pc.items[0].measure,270,18,mint,HORIZONTAL_ALIGNMENT_RIGHT)
 var dx:float=(r.size.x-26)/3.
 for i in 3:
  var x:=r.position.x+22+i*dx
  var y:=r.end.y-51
  var value:float=[a.hull,a.shield,a.fuel][i]
  var limit:float=a.TANK if i==2 else 100.
  var t:Color=S.ROSE if value<limit*.2 else [mint,blue,gold][i]
  label(x,y,BridgeWords.t(["Hull","Shield","Fuel"][i]),18,mute)
  label(x+dx-20,y,"%d / %d"%[floori(value),limit] if i==2 else "%d%%"%roundi(value),18,t,1,true)
  gauge(Rect2(x,y+17,dx-20,8),value,limit,t)

func instruments(a):
 vessel(quick[0].get_rect(),a)
 edge(Rect2(603,160,626,249),trim,17)
 label(626,191,BridgeWords.t("Components"),23,cream,0,true)
 label(1201,191,BridgeWords.t("%d / %d MW")%[a.reactor_draw(),a.REACTOR_MW],20,gold,1,true)
 for i in a.MODULES.size():
  var r:=quick[4+i].get_rect()
  var x:=r.position.x
  var y:=r.get_center().y
  var missing:bool=a.world.devices.circuit_fault(a,i)!=""
  var tint:Color=mint if a.enabled[i] and not missing else S.ROSE
  block(r,Color("18373b"),Color("305459"),11)
  icon(x+24,y,MODULE_ICONS[i],22,tint)
  var status:String=BridgeWords.t("No mod") if missing else (BridgeWords.t("%d MW")%a.MODULE_MW[i] if a.enabled[i] else BridgeWords.t("Off"))
  var room:=minf(80.,heading_font.base_font.get_string_size(status,0,-1,17).x)
  label(x+45,y,BridgeWords.t(a.MODULES[i]),18,cream,0,false,196.-room)
  label(x+249,y,status,17,tint,1,false,80.)
  light(x+265,y,tint)
 edge(quick[1].get_rect(),trim,16)
 label(626,454,BridgeWords.t("Power distribution"),22,cream,0,true)
 label(1165,454,BridgeWords.t("Auto" if a.auto_power() else "Manual"),18,mint,1)
 icon(1196,454,"next",20,brass)
 for i in 3:
  var x:=627+i*194
  var tint:Color=[mint,gold,blue][i]
  label(x,502,BridgeWords.t(["Systems","Engines","Weapons"][i]),18,mute,0,false,112)
  label(x+164,502,"%d / 4"%a.pips[i],18,tint,1,true)
  for j in 4:block(Rect2(x+42*j,527,37,25),tint if j<a.pips[i] else Color("214047"),Color.TRANSPARENT,5,0)
 for i in 2:
  var r:=quick[2+i].get_rect()
  block(r,Color("254950"),trim,13)
  var x:=r.position.x
  icon(x+31,551,"modules" if i==0 else "tune",26,gold)
  if not i:
   var count:int=pc.KITS.filter(func(key):return key in a.installed).size()
   label(x+55,539,BridgeWords.t("Outfitting"),20,cream,0,true,171)
   label(x+55,564,BridgeWords.t("%d / %d installed")%[count,pc.KITS.size()],16,mint,0,false,171)
  else:
   label(x+55,539,BridgeWords.t("Deck equipment"),20,cream,0,true,171)
   label(x+55,564,BridgeWords.t("Cabin & bays"),16,mint,0,false,171)
  icon(r.end.x-23,551,"next",18,brass)
 block(quick[pc.index].get_rect().grow(1),Color("ffd8860c"),gold,20 if pc.index==0 else 14,3)

func destination(row:Dictionary):
 var clan:bool=pc.page==pc.CLAN
 var tint:=mint if clan else gold
 edge(Rect2(49,167,1180,416),trim,20)
 badge(Vector2(109,231),"station" if clan else "work",tint,31)
 strong(Vector2(165,231),BridgeWords.t(row.name) if clan else row.name,620,33,cream)
 text(Vector2(166,262),BridgeWords.t(row.measure) if clan else row.measure,660,21,tint)
 prose(Rect2(81,287,1093,80),BridgeWords.t(row.body) if clan else row.body,22,S.INK)
 if clan:
  for i in clan_art.size():
   var p:=Vector2(80+566*i,354)
   var art:=clan_art[i]
   var rect:=Rect2(p,Vector2(553,202))
   var crop:=Vector2(art.get_size())
   crop.y=minf(crop.y,crop.x*rect.size.y/rect.size.x)
   crop.x=crop.y*rect.size.x/rect.size.y
   draw_texture_rect_region(art,rect,Rect2((art.get_size()-crop)*.5,crop))
   block(Rect2(p+Vector2(14,148),Vector2(173 if i else 108,38)),Color(WELL,.92),trim)
   text(p+Vector2(31,174),BridgeWords.t("Island" if i==0 else "Orbital station"),145 if i else 80,19,cream)
  return
 if pc.ship.crew.bridge.guest:return
 var b:Dictionary=pc.ship.flight.avionics.world.company.book
 for i in 3:
  var r:=Rect2(78+i*378,375,363,167)
  block(r,Color("18373b"),trim,15)
  if b.is_empty():
   badge(r.position+Vector2(45,47),["station","cargo","ship"][i],mint,23)
   strong(r.position+Vector2(25,106),pc.Business.t(["Find a workroom","Pack an order","Make a delivery"][i]),305,22,cream)
   text(r.position+Vector2(25,137),pc.Business.t(["On an island wharf","Choose a local buyer","Fly or hire a pilot"][i]),305,18,mute)
  else:
   badge(r.position+Vector2(45,47),["station","friends","ship"][i],mint,23)
   text(r.position+Vector2(83,54),pc.Business.t(["Home port","Employees","Pilot deliveries"][i]),240,19,mute)
   strong(r.position+Vector2(25,123),[pc.Business.name_at(b.home),str(int(b.hand)+int(b.pilot)),str(b.runs)][i],310,26,cream)

func readouts(id:String):
 var world=pc.ship.flight.avionics.world
 if id=="guest-seats":
  var deck=pc.ship.studio.mission_deck
  var seats:int=world.seat_limit
  var taken:int=world.passengers()
  for table in ceili(seats/4.):
   var x:=817+table*184 if seats>4 else 906
   block(Rect2(x,282,149,66),Color("24454a"),brass,14)
   icon(x+74,315,"friends",32,cream)
   for j in 4:
    var seat:=table*4+j
    if seat>=seats:break
    var occupied:bool=deck.BOARDING_ORDER.find(seat)<taken
    var pos:=Vector2(x+12+69*(j%2),222 if j<2 else 361)
    block(Rect2(pos,Vector2(55,47)),mint if occupied else Color("16353b"),mint if occupied else trim,12)
    if occupied:icon(pos.x+27,pos.y+23,"user",23,ink)
  label(982,446,BridgeWords.t("Available seats   %d")%(seats-taken),19,mint,.5)
  return
 var counters:Array
 if id=="logbook":
  counters=[["tune","Service receipts",str(world.record.maintenance.size())],["cargo","Delivery receipts",str(world.deliveries.size())],["station","Survey reports",str(world.survey.reports.size())]]
 for i in counters.size():
  var value:Array=counters[i]
  label_box(Rect2(81+374*i,350,360,94),value[0],BridgeWords.t(value[1]),value[2],mint)

func _draw():
 if not visible or pc.items.is_empty():return
 chassis()
 var row:Dictionary=pc.items[pc.index]
 if pc.page==0:
  instruments(pc.ship.flight.avionics)
 elif pc.page in [pc.CLAN,pc.BUSINESS]:
  destination(row)
 else:
  ribbon(false)
  var data:=card(row)
  edge(Rect2(46,161,1188,330),trim,19)
  badge(Vector2(109,219),data[0],data[1],26)
  strong(Vector2(157,220),data[2],720,26,cream)
  text(Vector2(155,256),_measure(row.id,pc.figures.text),1003,20,gold)
  var body:String=pc.description.text
  if row.id in ["office","logbook","guest-seats","freight-pallet","hangar","scout"]:body=BridgeWords.t(body)
  prose(Rect2(81,277,531 if has_chart else 670 if row.id=="guest-seats" else 1100,191),body,20,S.INK)
  if not has_chart:readouts(row.id)
