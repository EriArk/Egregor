# SPDX-License-Identifier: GPL-3.0-or-later
extends "captain_strip.gd"
## Only the live account collection feeds the display. The controls below
## inspect the page, while the ship's usual action revalidates a pin.
const H=preload("instrument_hardware.gd")
const METAL={"cup":S.GOLD,"medal":ICE,"plaque":S.AQUA}
const REASONS={"confirmed_win":"Confirmed win","verified_event":"Verified milestone","retroachievements":"RetroAchievements"}

func populate():
 var cabinet=pc.ship.trophies
 pc.latest_label.text="Cabin display"
 pc.atlas_count.text="Shelf %02d"%cabinet.pages.size()
 if cabinet.shelf.is_empty():
  pc.add_entry("Checking awards…" if cabinet.pending else cabinet.message,"","","empty")
 for item:Dictionary in cabinet.shelf:
  var source:String=item.get("game_id",item.key.get_slice("/",0))
  pc.add_entry(item.title,source.split(".")[-1].replace("-"," ").capitalize(),REASONS.get(item.get("criterion",""),"Earned"),item.key)
  pc.items.back().shape=item.shape

func turn(direction:int):
 pc.ship.trophies.browse(direction)

func present():
 pc.detail.hide()
 var cabinet=pc.ship.trophies
 var row:Dictionary=pc.items[pc.index]
 var empty:bool=row.id=="empty"
 var pinned:bool=row.id==pc.ship.store.trophy_key
 pc.action.visible=not cabinet.pending
 pc.action.text="Refresh collection" if empty else ("Clear shelf" if pinned else "Display on shelf")
 pc.action.disabled=false
 if pinned:pc.notice.text="On display in the cabin"
 elif cabinet.pending and not empty:pc.notice.text="Checking award…"
 var wide:bool=cabinet.pages.size()>1 or cabinet.more!=""
 for i in 2:
  var b:=arrows[i]
  b.visible=wide and not cabinet.pending
  b.disabled=cabinet.pages.size()<=1 if i==0 else cabinet.more==""
  b.position=Vector2(43 if i==0 else 1192,215);b.size=Vector2(44,127)
 var pitch:float=(1090. if wide else 1170.)/pc.items.size()
 for i in buttons.size():
  var b:=buttons[i]
  b.visible=not empty and i<pc.items.size()
  if not b.visible:continue
  b.accessibility_name=pc.items[i].name
  b.position=Vector2((97 if wide else 57)+i*pitch+6,135)
  b.size=Vector2(pitch-12,307)
 queue_redraw()

func exhibit(p:Vector2,shape:String,colour:Color):
 var shade:=colour.darkened(.48)
 var shine:=colour.lightened(.47)
 draw_set_transform(p)
 for r in [92,85,78]:draw_circle(Vector2.ZERO,r,Color(colour,.12),false,1.5,true)
 for side in [-1,1]:
  for i in 6:
   var theta:=.54+i*.213
   var point:=Vector2(-side*cos(theta),-sin(theta))*79.
   draw_line(point,point+Vector2(-side*7,-10),colour,3.,true)
 match shape:
  "cup":
   for side in [-1,1]:
    var handle:=PackedVector2Array()
    for i in 21:
     var t:=i/20.
     handle.append(Vector2(side*(35+sin(PI*t)*26-19*t),-36+t*55))
    draw_polyline(handle,shade,10,true);draw_polyline(handle,colour,6,true)
   H.plate(self,Rect2(-9,10,18,43),5,shade,colour)
   H.plate(self,Rect2(-31,46,62,10),4,shine,shade)
   draw_circle(Vector2(0,-10),41,colour)
   draw_rect(Rect2(-41,-43,82,36),colour)
   draw_line(Vector2(-28,-37),Vector2(-28,-5),shine,6,true)
   H.plate(self,Rect2(-46,-51,92,12),5,shine,shade)
   S.Icons.draw(self,"ship",Vector2(0,-10),33,shade)
  "medal":
   for side in [-1,1]:
    var top:=Vector2(40*side,-58)
    draw_line(top,Vector2(0,6),Color("305478"),28,true)
    draw_line(top,Vector2(0,6),S.ROSE,12,true)
   draw_circle(Vector2(0,19),48,shade)
   draw_circle(Vector2(0,16),46,colour)
   draw_circle(Vector2(0,16),38,shine,false,2.,true)
   S.Icons.draw(self,"assigned",Vector2(0,16),42,shade)
  "plaque":
   H.plate(self,Rect2(-56,-54,112,112),12,shine,shade)
   box(Rect2(-49,-47,98,98),FACE,colour,9)
   S.Icons.draw(self,"cup",Vector2(0,-9),46,colour)
   for y in [25,33]:draw_line(Vector2(-24,y),Vector2(24,y),colour,2.)
 H.plate(self,Rect2(-73,65,146,22),6,Color("ad744d"),Color("4e3027"))
 H.plate(self,Rect2(-39,70,78,11),3,shine,shade)
 draw_set_transform(Vector2.ZERO)

func _draw():
 if not visible or pc.page!=pc.TROPHIES or pc.items.is_empty():return
 chrome()
 H.bezel(self,Rect2(43,99,1192,394),28,H.COPPER)
 for y in [120,473]:
  for x in [65,1214]:H.screw(self,Vector2(x,y),x+y)
 H.plate(self,Rect2(85,450,1108,11),4,Color("b17850"),Color("543129"))
 var row:Dictionary=pc.items[pc.index]
 if row.id=="empty":
  S.Icons.draw(self,"cup",Vector2(642,222),92,S.MUTED)
  center(Vector2(642,320),row.name,980,29,S.INK)
  center(Vector2(642,373),"Earn awards in supported games to display them here.",923,21,S.MUTED)
  return
 for i in pc.items.size():
  var item:Dictionary=pc.items[i]
  var tone:Color=METAL[item.shape]
  var r:=buttons[i].get_rect()
  var c:=r.get_center()
  var chosen:bool=i==pc.index
  box(r,WELL.lerp(tone,.12 if chosen else .025),tone if chosen else S.LINE,14,2 if chosen else 1)
  exhibit(c-Vector2(0,22),item.shape,tone)
  center(c+Vector2(0,113),item.name,r.size.x-16,20,S.INK)
  if item.id==pc.ship.store.trophy_key:
   badge(r.position+Vector2(26,27),"pin",tone,16)
  H.lamp(self,Vector2(c.x,150),tone,chosen)
 strong(Vector2(54,545),row.name,895,29,S.INK)
 text(Vector2(54,581),row.measure+"   /   "+row.body,871,20,S.MUTED)
 text(Vector2(950,554),row.shape.to_upper(),267,23,METAL[row.shape],HORIZONTAL_ALIGNMENT_RIGHT)
