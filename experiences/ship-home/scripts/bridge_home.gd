# SPDX-License-Identifier: GPL-3.0-or-later
extends "office_strip.gd"
## The ship stays on the left when browsing the captain's other pages.
## Every hotspot points at an actual computer entry, never a simulated command.
const Fleet=preload("fleet.gd")
const KEYS:=["flight-status","engineering","guest-seats","freight-pallet"]
const MODULE_ICONS:=["boost","shield","radar","radio","jump","extend"]
const LINKS:={"flight-status":"ship","clan-course":"station","field-atlas":"scan","logbook":"list","company":"market","signals":"radio","engineering":"tune","dispatch":"globe","local-credits":"bag","fuel-supply":"fuel","guest-seats":"friends","freight-pallet":"cargo","scout":"launch","buggy":"manual","office":"pin","passage-status":"course"}
var quick:Array[Button]=[]
var clan_art:Array[Texture2D]=[]
var second:=-1

func setup(computer):
 capacity=5
 super.setup(computer)
 for i in KEYS.size():
  quick.append(hit([Rect2(42,174,542,318),Rect2(606,174,630,194),Rect2(606,379,308,113),Rect2(926,379,310,113)][i],KEYS[i],inspect.bind(i)))

func inspect(i:int):
 var target:int=pc.items.find_custom(func(item):return item.id==KEYS[i])
 if target<0:return
 pc.select(target)
 if i==1:pc.activate()

func present():
 display(509,81,Vector2(610,326))
 var overview:bool=pc.items[pc.index].id=="flight-status"
 for i in quick.size():
  quick[i].visible=overview or i==0
  quick[i].accessibility_name=["Ship status","Open engineering","Passenger cabin","Freight pallet"][i]
 if pc.items[pc.index].id=="clan-course" and clan_art.is_empty():
  for name in ["island","station"]:
   var path:String="res://market/plaza/assets/transit/arrival-"+name+".jpg"
   if ResourceLoader.exists(path):clan_art.append(load(path))
 second=pc.ship.flight.avionics.world.now

func tick(now:int):
 if now==second:return
 second=now
 queue_redraw()

func card(row:Dictionary)->Array:
 var i:int=KEYS.find(row.id)
 var ink:Color=([S.AQUA,ICE,S.LILAC,S.GOLD][i] if i>=0 else S.LILAC if row.id=="clan-course" else ICE)
 var hint:String={"clan-course":"Private space","logbook":"Assignments","field-atlas":row.measure.get_slice("·",1).strip_edges(),"signals":"Transmissions","guest-seats":"Passengers"}.get(row.id,row.measure)
 if row.id=="signals" and not pc.ship.flight.avionics.world.calls.heard.is_empty():hint="%d new"%pc.ship.flight.avionics.world.calls.heard.size()
 if row.id=="flight-status":hint=pc.ship.flight.avionics.SECTORS[pc.ship.flight.avionics.sector]
 return [LINKS.get(row.id,row.get("symbol","course")),ink,row.name,hint]

func _draw():
 if not visible or pc.items.is_empty():return
 # Account and ship tabs occupy the header on this page.
 ribbon(false)
 var a=pc.ship.flight.avionics
 var row:Dictionary=pc.items[pc.index]
 var r:=quick[0].get_rect()
 box(r,WELL,S.LINE,17)
 dots(Rect2(61,199,510,213),S.AQUA)
 var hull:Dictionary=Fleet.MODELS[pc.ship.store.model]
 strong(Vector2(66,212),hull.title,248,27,S.INK)
 text(Vector2(322,210),pc.ship.flight.NAMES[pc.ship.flight.berth] if pc.ship.flight.mode==pc.ship.flight.Mode.BERTH else a.SECTORS[a.sector],238,18,S.AQUA,HORIZONTAL_ALIGNMENT_RIGHT)
 var centre:=Vector2(313,315)
 draw_set_transform(centre,0,Vector2(1,.44))
 for radius in [152.,194.,225.]:
  draw_arc(Vector2.ZERO,radius,.07,TAU-.07,84,Color(S.AQUA,.23),2,true)
 draw_set_transform(Vector2.ZERO)
 var plate:Texture2D=pc.ship_art.texture
 var extent:=Vector2(plate.get_size())
 extent*=minf(456./extent.x,195./extent.y)
 draw_texture_rect(plate,Rect2(centre-extent*.5,extent),false)
 for i in 3:
  var x:=66.+i*170
  var value:float=[a.hull,a.shield,a.fuel][i]
  var limit:float=a.TANK if i==2 else 100.
  var ink:Color=S.ROSE if value<limit*.2 else [S.AQUA,S.LILAC,S.GOLD][i]
  text(Vector2(x,447),["Hull","Shield","Fuel"][i],70,18,S.MUTED)
  text(Vector2(x+63,447),"%d / %d"%[floori(value),limit] if i==2 else "%d%%"%roundi(value),87,18,ink,HORIZONTAL_ALIGNMENT_RIGHT)
  gauge(Rect2(x,461,150,9),value,limit,ink)
 if row.id=="flight-status":
  systems(a)
 else:
  var data:=card(row)
  badge(Vector2(645,209),data[0],data[1],26)
  strong(Vector2(692,211),pc.title.text,527,26,S.INK)
  text(Vector2(692,241),pc.figures.text,529,20,data[1])
  if row.id=="clan-course" and clan_art.size()==2:
   for i in 2:
    var p:=Vector2(616+307*i,258)
    var art:=clan_art[i]
    var rect:=Rect2(p,Vector2(293,126))
    var crop:=Vector2(art.get_size())
    crop.y=minf(crop.y,crop.x*rect.size.y/rect.size.x)
    crop.x=crop.y*rect.size.x/rect.size.y
    draw_texture_rect_region(art,rect,Rect2((art.get_size()-crop)*.5,crop))
    box(Rect2(p+Vector2(8,87),Vector2(136 if i else 88,30)),Color(WELL,.9),S.LINE)
    text(p+Vector2(20,108),"Island" if i==0 else "Orbital station",132,16,S.AQUA if i==0 else S.LILAC)
   prose(Rect2(616,400,606,89),pc.description.text,20,S.INK)
   return
  prose(Rect2(616,411 if has_chart else 265,606,92 if has_chart else 222),pc.description.text,20,S.INK)

func systems(a):
 box(quick[1].get_rect(),FACE,S.LINE,17)
 strong(Vector2(628,212),"Ship systems",224,25,S.INK)
 var n:int=a.enabled.count(true)
 text(Vector2(891,211),"%d / %d online"%[n,a.MODULES.size()],277,19,S.AQUA if n==a.MODULES.size() else S.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
 S.Icons.draw(self,"next",Vector2(1201,205),24,S.AQUA)
 for i in a.MODULES.size():
  var pos:=Vector2(624.+i%3*199,228.+floori(i/3.)*62)
  var tone:Color=S.AQUA if a.enabled[i] else S.ROSE
  box(Rect2(pos,Vector2(190,53)),WELL,Color(tone,.3))
  S.Icons.draw(self,MODULE_ICONS[i],pos+Vector2(24,26),23,tone)
  text(pos+Vector2(44,33),a.MODULES[i],124,18,S.INK)
  draw_circle(pos+Vector2(173,26),5,tone)
 for i in [2,3]:
  var k:int=pc.items.find_custom(func(item):return item.id==KEYS[i])
  if k<0:continue
  var r:=quick[i].get_rect()
  var ink:Color=S.LILAC if i==2 else S.GOLD
  box(r,FACE.lerp(ink,.06),S.LINE,16)
  var p:=r.position
  badge(p+Vector2(44,42),"friends" if i==2 else "cargo",ink)
  strong(p+Vector2(84,47),pc.items[k].name,210,20,S.INK)
  text(p+Vector2(24,89),"%d / %d seats occupied"%[a.world.passengers(),a.world.seat_limit] if i==2 else pc.items[k].measure,260,19,ink)
