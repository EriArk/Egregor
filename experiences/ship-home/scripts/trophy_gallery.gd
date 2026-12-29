# SPDX-License-Identifier: GPL-3.0-or-later
extends "station_counter.gd"
## Only the live account collection feeds the display. The controls below
## inspect the page, while the ship's usual action revalidates a pin.
const H=preload("instrument_hardware.gd")
const METAL={"cup":P.SUN,"medal":P.BLUE,"plaque":P.SEA}
const DYE={"cup":HONEY,"medal":OCEAN,"plaque":P.HEAD}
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
 pc.action.text=Services.t("Refresh collection" if empty else ("Clear shelf" if pinned else "Display on shelf"))
 pc.action.disabled=false
 if pinned:pc.notice.text="On display in the cabin"
 elif cabinet.pending and not empty:pc.notice.text="Checking award…"
 prepare_archive()
 var wide:bool=cabinet.pages.size()>1 or cabinet.more!=""
 for i in 2:
  var b:=arrows[i]
  b.visible=wide and not cabinet.pending
  b.disabled=cabinet.pages.size()<=1 if i==0 else cabinet.more==""
  b.position=Vector2(43 if i==0 else 1192,248);b.size=Vector2(44,62)
 var pitch:=1074./mini(buttons.size(),pc.items.size())
 for i in buttons.size():
  var b:=buttons[i]
  b.visible=not empty and i<pc.items.size()
  if not b.visible:continue
  b.accessibility_name=pc.items[i].name
  b.position=Vector2(109+i*pitch,132)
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
    draw_line(top,Vector2(0,6),P.ROSE,12,true)
   draw_circle(Vector2(0,19),48,shade)
   draw_circle(Vector2(0,16),46,colour)
   draw_circle(Vector2(0,16),38,shine,false,2.,true)
   S.Icons.draw(self,"assigned",Vector2(0,16),42,shade)
  "plaque":
   H.plate(self,Rect2(-56,-54,112,112),12,shine,shade)
   box(Rect2(-49,-47,98,98),P.CREAM,colour,9)
   S.Icons.draw(self,"cup",Vector2(0,-9),46,colour)
   for y in [25,33]:draw_line(Vector2(-24,y),Vector2(24,y),colour,2.)
 H.plate(self,Rect2(-73,65,146,22),6,Color("ad744d"),Color("4e3027"))
 H.plate(self,Rect2(-39,70,78,11),3,shine,shade)
 draw_set_transform(Vector2.ZERO)

func _draw():
 if not visible or pc.page!=pc.TROPHIES or pc.items.is_empty():return
 archive(Services.t("Trophy cabinet"),"cup",Services.t("Shelf %02d")%pc.ship.trophies.pages.size())
 P.card(self,Rect2(92,102,1096,376),P.CREAM,32)
 P.pill(self,Rect2(107,448,1066,12),Color("c18b5e"))
 var row:Dictionary=pc.items[pc.index]
 if row.id=="empty":
  archive_stamp(Vector2(640,222),"cup",HONEY,62)
  centered(640,338,Services.t(row.name),980,29)
  centered(640,387,Services.t("Earn awards in supported games to display them here."),923,21,P.MUTED)
  return
 for i in buttons.size():
  if not buttons[i].visible:continue
  var item:Dictionary=pc.items[i]
  var tone:Color=METAL[item.shape]
  var r:=buttons[i].get_rect()
  var c:=r.get_center()
  P.row(self,r,i==pc.index,false,false,24)
  exhibit(c-Vector2(0,26),item.shape,tone)
  P.lines(self,Rect2(r.position.x+14,r.end.y-65,r.size.x-28,57),item.name,21,P.DARK,950,HORIZONTAL_ALIGNMENT_CENTER)
  if item.id==pc.ship.store.trophy_key:
   archive_stamp(r.position+Vector2(27,27),"pin",DYE[item.shape],18)
 P.card(self,Rect2(67,497,1146,94),P.CREAM,23,false)
 P.print_at(self,Vector2(96,537),row.name,829,28,P.DARK,0,1000)
 P.print_at(self,Vector2(96,570),row.measure+"   ·   "+Services.t(row.body),829,20,P.MUTED)
 P.pill(self,Rect2(961,519,221,49),P.PAPER)
 centered(1071,552,Services.t(str(row.shape).capitalize()),201,22,DYE[row.shape])
