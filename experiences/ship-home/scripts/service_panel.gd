# SPDX-License-Identifier: GPL-3.0-or-later
extends "captain_strip.gd"
## Selecting a gauge only selects the service. The wallet owns all quotes.
const Plant=preload("ship_plant.gd")
const Labels=preload("ship_service/labels.gd")
const TINTS=[S.AQUA,ICE,S.GOLD,S.ROSE]
const METERS=["Fuel","Hull","Fighter","Missiles"]
const SERVICE=[1,2,2,3]
var gauges:Array[Button]=[]
var systems:Array[Button]=[]
var values:Array=[]
var icons:=["boost","boost","work","shield","course"]

func setup(computer):
 super.setup(computer)
 for i in 4:
  gauges.append(hit(Rect2(727,231+70*i,486,63),"",pc.select.bind(SERVICE[i])))
 for i in Plant.PARTS.size():
  var x:=62 if i%2==0 else 494
  var y:=224+104*floori(i*.5)
  systems.append(hit(Rect2(x,y,185,70),"",pc.select.bind(2)))

# Rebind the spoken names on opening, including after a language change.
# The two compact diagrams share the full device names for screen readers.
func name_controls(dials:Array[Button],parts:Array[Button]):
 for i in dials.size():dials[i].accessibility_name=Labels.t(METERS[i])
 for i in parts.size():parts[i].accessibility_name=Labels.L.t(Plant.TITLES[i],"devices")

func present():
 if pc.instrument==self:pc.nameplate.text=Labels.t("Ship service")
 arrange(88,89)
 name_controls(gauges,systems)
 var a=pc.ship.flight.avionics
 var row:Dictionary=pc.items[pc.index]
 var checking:bool=pc.wallet.shift_step>=0 or row.has("shift")
 var repair:bool=not checking and row.id in ["repair","service"]
 var fuel:float=pc.wallet.Bill.tank_after(a.fuel,row.price) if not checking and row.id=="fuel" else a.TANK
 values=[
  [a.fuel,fuel if not checking and row.id in ["fuel","service"] else a.fuel,a.TANK],
  [a.hull,100. if repair else a.hull,100.],
  [a.plant.fighter,100. if repair else a.plant.fighter,100.],
  [a.missiles,a.RACK_SIZE if not checking and row.id in ["service","rearm"] else a.missiles,a.RACK_SIZE]]
 pc.wallet.select_service(row)

# Keep the console's typography and fit limits with the local CJK fallback.
func text(at:Vector2,value:String,width:float,px:int,tint:Color,align:=HORIZONTAL_ALIGNMENT_LEFT):
 var font:=heading_font.base_font
 while px>14 and font.get_string_size(value,align,-1,px).x>width:px-=1
 draw_string(font,at,value,align,width,px,tint)

func prose(r:Rect2,value:String,px:int,tone:Color):
 var font:=heading_font.base_font
 while px>14 and font.get_multiline_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,r.size.x,px).y>r.size.y:px-=1
 draw_multiline_string(font,r.position+Vector2(0,font.get_ascent(px)),value,HORIZONTAL_ALIGNMENT_LEFT,r.size.x,px,-1,tone)

func _draw():
 if not visible or pc.page!=pc.MAINTENANCE or values.is_empty():return
 var face:=Labels.L.font_for(Labels.L.current())
 if heading_font.base_font!=face:
  heading_font.base_font=face
  heading_font.fallbacks=face.fallbacks
 chrome()
 var a=pc.ship.flight.avionics
 var row:Dictionary=pc.items[pc.index]
 for i in 4:
  var choice:Dictionary=pc.items[i]
  var r:=buttons[i].get_rect()
  var selected:bool=i==pc.index
  var tint:Color=TINTS[i]
  box(r,S.BG.lerp(tint,.19 if selected else .05),tint if selected else S.LINE,16,3 if selected else 1)
  badge(r.position+Vector2(43,45),choice.symbol,tint)
  strong(r.position+Vector2(83,39),choice.verb,192,22,S.INK)
  text(r.position+Vector2(83,67),Labels.price(choice),192,19,tint)
 box(Rect2(42,192,658,328),WELL,S.LINE,18)
 dots(Rect2(62,216,620,284),S.AQUA)
 var c:=Vector2(370,355)
 for radius in [90,116,136]:draw_circle(c,radius,Color(ICE,.19),false,1.5,true)
 draw_texture_rect(pc.Ships.PLATES[pc.ship.store.model],Rect2(172,247,396,216),false)
 center(Vector2(370,228),pc.Ships.Fleet.MODELS[pc.ship.store.model].title,206,21,S.INK)
 for i in systems.size():
  var rect:=systems[i].get_rect()
  var state:float=a.plant.health[Plant.PARTS[i]]
  var tint:=S.AQUA if state>=100 else (S.ROSE if state<50 else S.GOLD)
  var d:=-1 if i%2==0 else 1
  var at:=rect.get_center()-Vector2(92*d,0)
  var anchors:=[Vector2(-111,-45),Vector2(5,-65),Vector2(-31,-9),Vector2(61,16),Vector2(-38,51)]
  if pc.ship.store.model==pc.Ships.Fleet.INDUSTRIAL:
   anchors=[Vector2(-105,-24),Vector2(2,-49),Vector2(-54,2),Vector2(74,12),Vector2(-19,48)]
  var target:Vector2=c+anchors[i]
  lead(PackedVector2Array([at,Vector2(target.x+d*27,at.y),target]),tint,state<100)
  box(rect,FACE,Color(tint,.5) if state<100 else S.LINE,12)
  S.Icons.draw(self,icons[i],rect.position+Vector2(24,24),23,tint)
  text(rect.position+Vector2(43,30),Labels.t(Plant.TITLES[i]),136,17,S.INK)
  box(Rect2(rect.position+Vector2(15,47),Vector2(92,6)),S.LINE,S.LINE,3)
  if state>0:box(Rect2(rect.position+Vector2(15,47),Vector2(maxf(3.,.92*state),6)),tint,tint,3)
  text(rect.position+Vector2(112,56),"%d%%"%floori(state),58,18,tint,HORIZONTAL_ALIGNMENT_RIGHT)
 box(Rect2(713,192,523,328),FACE,S.LINE,18)
 text(Vector2(748,222),Labels.t("Service estimate").to_upper(),254,17,S.INK)
 text(Vector2(998,222),Labels.t("Current    →    After"),194,17,S.MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
 for i in values.size():
  var v:Array=values[i]
  var r:=gauges[i].get_rect()
  var changed:bool=v[1]>v[0]
  var tint:Color=TINTS[SERVICE[i]] if changed else S.MUTED
  box(r,WELL,Color(tint,.55) if changed else S.LINE,10)
  S.Icons.draw(self,["fuel","ship","modules","launch"][i],r.position+Vector2(29,31),26,tint)
  text(r.position+Vector2(55,28),Labels.t(METERS[i]),150,20,S.INK)
  text(r.position+Vector2(208,28),Labels.reading(i,v),256,19,tint,HORIZONTAL_ALIGNMENT_RIGHT)
  var bar:=Rect2(r.position+Vector2(55,40),Vector2(410,8))
  box(bar,S.LINE,S.LINE,4)
  for k in [1,0]:
   if v[k]<=0:continue
   var ink:Color=tint if k==1 else (S.INK if changed else S.MUTED)
   box(Rect2(bar.position,Vector2(maxf(3,bar.size.x*v[k]/v[2]),8)),ink,ink,4)
 box(Rect2(42,533,1194,62),S.BG.lerp(TINTS[pc.index],.09),S.LINE,12)
 prose(Rect2(66,542,1146,49),row.measure if row.id=="service" else row.body,19,S.INK)
