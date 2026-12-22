# SPDX-License-Identifier: GPL-3.0-or-later
extends Control

const Icons=preload("bridge_symbols.gd")
const INK=Color("edfffa")
const JADE=Color("7cf6d0")
const SUN=Color("ffda88")
const ICE=Color("88dcff")
const ALERT=Color("ff9e90")
const GLASS=Color("091f2ceb")
const LINE=Color("335560")
var home

func setup(ship) -> void:
 home=ship
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 hide()

func _process(_dt:float) -> void:
 visible=not home.bay.filming and (home.rover.driving or home.fighter.active or home.crew.panel.camera_view)
 if visible:queue_redraw()

func label(at:Vector2,s:String,px:int,col:=INK,align:=HORIZONTAL_ALIGNMENT_LEFT,width:=-1.) -> void:
 draw_string(ThemeDB.fallback_font,at,s,align,width,px,col)

func rim(at:Vector2,r:float,col:Color,thick:=2.) -> void:
 draw_arc(at,r,0,TAU,64,col,thick,true)

func arc(at:Vector2,r:float,part:float,col:Color) -> void:
 draw_arc(at,r,PI*.78,PI*2.22,50,LINE,6.,true)
 if part>.001:draw_arc(at,r,PI*.78,PI*(.78+1.44*clampf(part,0.,1.)),50,col,6.,true)

func rail(x:float,y:float,width:float,col:Color) -> void:
 var polygon:=PackedVector2Array([Vector2(x,y),Vector2(x+width,y),Vector2(x+width-14,y+46),Vector2(x+14,y+46)])
 draw_colored_polygon(polygon,GLASS)
 draw_line(polygon[0],polygon[1],col,2,true)

func road(rover) -> void:
 var p:=Vector2(92,size.y-138)
 draw_circle(p,72,GLASS);rim(p,72,LINE)
 arc(p,61,absf(rover.speed)/7.,SUN)
 for i in 13:
  var dir:=Vector2.RIGHT.rotated(PI*(.78+1.44*i/12.))
  draw_line(p+dir*50,p+dir*55,INK if i*7<=absf(rover.speed)*12 else LINE,2.,true)
 label(p+Vector2(-47,7),str(roundi(absf(rover.speed)*3.6)),35,INK,HORIZONTAL_ALIGNMENT_CENTER,94)
 label(p+Vector2(-46,29),"km/h",15,SUN,HORIZONTAL_ALIGNMENT_CENTER,92)
 label(p+Vector2(-18,57),"R" if rover.speed<-.1 else "D" if rover.speed>.1 else "P",18,JADE,HORIZONTAL_ALIGNMENT_CENTER,36)
 var goal:Vector3=rover.route_vector()
 var heading:=atan2(-goal.x,goal.z)
 var tip:=Vector2(size.x*.5,52)
 rail(tip.x-141,28,282,JADE)
 var compass:=tip+Vector2(-103,0)
 rim(compass,15,LINE)
 var arrow:=PackedVector2Array()
 for pos:Vector2 in [Vector2(0,-12),Vector2(9,9),Vector2(0,5),Vector2(-9,9)]:
  arrow.append(compass+pos.rotated(heading))
 draw_colored_polygon(arrow,JADE)
 label(tip+Vector2(-77,5),"Carrier" if rover.returning() else "Survey flag",18)
 label(tip+Vector2(39,5),"%d m"%roundi(Vector2(goal.x,goal.z).length()),18,JADE,HORIZONTAL_ALIGNMENT_RIGHT,74)
 var cargo:String=rover.data().cargo
 var title:String={"tour":"Free drive","instruments":"Instruments","sampling":"Field team","samples":"Samples"}.get(cargo,"Buggy")
 var c:=Vector2(size.x-194,size.y-145)
 rail(c.x,c.y,178,SUN)
 Icons.draw(self,"course" if cargo=="tour" else "cargo",c+Vector2(34,23),24,SUN)
 label(c+Vector2(54,29),title,16)

func carrier(kite) -> void:
 var cam:Camera3D=kite.camera
 var b:=cam.to_local(home.exterior.global_position)
 var dir:=Vector2(b.x,-b.y).normalized()
 if dir.length_squared()<.01:dir=Vector2.DOWN
 var pos:=size*.5+dir*size.y
 if b.z<0:pos=cam.unproject_position(home.exterior.global_position)
 # A contact astern would otherwise sit over the Kite exhausts. Keep
 # the arrow on the compass rail until the carrier comes back into view.
 if b.z>=0:
  pos=Vector2(size.x-100,46)
  draw_circle(pos,16,GLASS);rim(pos,16,SUN,1.6)
  var tip:=pos+dir*11
  draw_polyline(PackedVector2Array([tip-dir.rotated(.48)*18,tip,tip-dir.rotated(-.48)*18]),SUN,2.5,true)
  draw_rect(Rect2(pos+Vector2(21,-13),Vector2(70,26)),GLASS)
  label(pos+Vector2(22,6),home.flight.Regions.range_text(kite.separation()),16,SUN,HORIZONTAL_ALIGNMENT_CENTER,68)
  return
 var bounds:=Rect2(Vector2(86,119),size-Vector2(172,308))
 var edge:=not bounds.has_point(pos)
 if edge:
  var center:=bounds.get_center()
  var half:=bounds.size*.5
  pos=center+dir/maxf(absf(dir.x/half.x),absf(dir.y/half.y))
  var tip:=pos+dir*23
  draw_polyline(PackedVector2Array([tip-dir.rotated(.61)*10,tip,tip-dir.rotated(-.61)*10]),SUN,2.5,true)
 draw_circle(pos,16,GLASS);rim(pos,16,SUN,1.6)
 Icons.draw(self,"ship",pos,21,SUN)
 var value:String=home.flight.Regions.range_text(kite.separation())
 var off:=Vector2(-51,-8) if dir.x<0 else Vector2(51,-8)
 draw_rect(Rect2(pos+off-Vector2(32,2),Vector2(65,21)),GLASS)
 label(pos+off+Vector2(-31,14),value,14,SUN,HORIZONTAL_ALIGNMENT_CENTER,62)

# Shared between the pilot and a remote crew member. Use the actual Kite
# camera. A target directly astern has no finite screen projection.
func patrol(cam:Camera3D,at:Vector3)->void:
 var pos:=cam.to_local(at)
 var dir:=Vector2(pos.x,-pos.y).normalized()
 if dir.length_squared()<.01:dir=Vector2.UP
 var screen:=cam.unproject_position(at) if pos.z<-.01 else size*.5+dir*size.length()
 var cue:=screen.clamp(Vector2(38,86),size-Vector2(38,196))
 if screen.distance_to(cue)>1.:
  draw_colored_polygon([cue+dir*13.,cue-dir*8.+dir.orthogonal()*8.,cue-dir*8.-dir.orthogonal()*8.],SUN)
 else:
  for i in 4:draw_arc(cue,19.,i*PI*.5+.26,i*PI*.5+1.32,12,SUN,2.5,true)

func sortie(kite,remote:=false) -> void:
 var a=home.flight.avionics;var plant=a.plant
 var cam:Camera3D=kite.camera
 var mid:=cam.unproject_position(kite.global_position-kite.global_basis.z*100.)
 var data:Dictionary=home.crew.telemetry if remote else {}
 var cell:float=data.get("cell",plant.cell)
 var frame:float=data.get("hull",plant.fighter)
 var color:=ALERT if cell<20. or frame<25. else JADE
 for side in [-1.,1.]:
  var start:float=0 if side>0 else PI
  draw_arc(mid,19,start-.70,start+.70,18,color,2.,true)
  draw_line(mid+Vector2(side*23,0),mid+Vector2(side*31,0),color,2.,true)
 draw_circle(mid,2,INK)
 var mark:bool=(data.has("alert") and data.alert[2]>0) if remote else a.designation>0.
 var raid:bool=a.raid.active(a) and a.disabled_time<=0. and kite.bearing(a.hostile_id).length()<720.
 if raid:
  var hp:float=a.npc_shield if a.npc_shield>0. else a.raid.hull
  var ink:=ICE if a.npc_shield>0. else ALERT
  var text:="Shield" if a.npc_shield>0. else "Hull"
  label(Vector2(size.x-227,94),"%s  %d%%     %d m"%[text,roundi(hp),roundi(kite.bearing(a.hostile_id).length())],17,ink)
  for i in 16:draw_rect(Rect2(size.x-227+i*12,106,10,4),ink if i*100.<hp*16 else LINE)
 if (mark or raid) and a.hostile_id>=0 and a.disabled_time<=0:
  patrol(cam,home.flight.to_global(a.position_of(a.hostile_id)))
 elif not remote and kite.contact>=0 and not kite.returning:
  var dest:Vector3=kite.global_position+kite.bearing(kite.contact)
  if not cam.is_position_behind(dest):
   var p:=cam.unproject_position(dest)
   var ink:=ALERT if a.hostile_id==kite.contact else ICE
   for i in 4:
    var axis:=Vector2.RIGHT.rotated(i*PI/2.)
    draw_polyline(PackedVector2Array([p+axis*6+axis.orthogonal()*15,p+axis*15+axis.orthogonal()*15,p+axis*15+axis.orthogonal()*6]),ink,2.,true)
 carrier(kite)
 if remote:return # Crew console already shows speed, cell and hull.
 var message:String=kite.caption()
 if message!="":
  rail(size.x*.5-196,22,392,color)
  label(Vector2(size.x*.5-181,51),message,18,INK,HORIZONTAL_ALIGNMENT_CENTER,362)
 var base:=Vector2(33,size.y-144)
 rail(base.x-15,base.y-17,246,ICE)
 Icons.draw(self,"boost",base+Vector2(17,6),28,ICE)
 label(base+Vector2(40,14),"%d m/s"%roundi(kite.speed.length()),22)
 for i in 8:draw_rect(Rect2(base+Vector2(130+i*10,-2),Vector2(7,17)),ICE if kite.charge>i*12.5 else LINE)
 var wing:=Vector2(size.x-250,base.y-17)
 rail(wing.x,wing.y,232,color)
 for i in 2:
  var val:float=plant.cell if i==0 else plant.fighter
  var tint:=ALERT if val<20 else color
  var at:=wing+Vector2(33+i*101,22)
  Icons.draw(self,"charge" if i==0 else "shield",at,27,tint)
  label(at+Vector2(17,7),"%d%%"%roundi(val),18,tint)
 var mode:="RECALL" if kite.returning else "FOLLOW" if kite.follow else "HOLD"
 rail(18,22,163,SUN)
 Icons.draw(self,"ship",Vector2(50,45),26,SUN)
 label(Vector2(74,51),mode,18,SUN)

func _draw() -> void:
 if home.crew.panel.camera_view:sortie(home.crew.wing,true)
 elif home.fighter.active:sortie(home.fighter)
 elif home.rover.driving:road(home.rover)
