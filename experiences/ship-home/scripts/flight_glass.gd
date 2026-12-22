# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const Deck=preload("res://addons/avatar/deck_ui.gd")
const Regions=preload("egregore_regions.gd")
const TEAL=Deck.AQUA
const GOLD=Deck.GOLD
const PALE=Deck.INK
const EDGE=Deck.LINE
const RED=Color("ff918d")
const DARK=Color("091c29f5")
var font:=ThemeDB.fallback_font

func box(x:float,y:float,w:float,h:float,tint:=EDGE,fill:=DARK):
 draw_style_box(Deck.frame(fill,tint,0,0,12),Rect2(x,y,w,h))

func label(x:float,y:float,text:String,tint:=PALE,px:=18,width:=-1):
 if width>0:
  while px>12 and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:px-=1
 draw_string(font,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_LEFT,width,px,tint)

func chart(m,centre:Vector2):
 var left:=centre.x-344
 var top:=centre.y-142
 box(left,top,688,284)
 label(left+24,top+36,"LOCAL ATLAS    /    JUMP RANGE   %d"%Regions.JUMP_RANGE,TEAL,16)
 label(left+514,top+36,"FUEL    %d"%m.fuel,GOLD,16)
 var path:=Regions.passage(m.sector,m.cursor)
 var positions:Array[Vector2]=[]
 for i in m.DEST+1:
  var offset:Vector3=Regions.CENTRES[i]-Regions.CENTRES[0]
  positions.append(Vector2(left+102+offset.x*7.9,top+167-offset.z*4.4))
 for i in positions.size():
  for j in i:
   if Regions.linked(i,j):
    draw_line(positions[j],positions[i],TEAL if i in path else EDGE,2.,true)
    var mid:Vector2=(positions[j]+positions[i])*.5
    var d:float=Regions.CENTRES[i].distance_to(Regions.CENTRES[j])
    label(mid.x-12,mid.y-12,"%.1f"%d,PALE,15)
 for i in positions.size():
  var p:=positions[i]
  draw_circle(p,14,DARK)
  draw_circle(p,8,Regions.TINTS[i],true,-1,true)
  if m.cursor==i:draw_arc(p,20,0,TAU,54,GOLD,2.,true)
  label(p.x-61,p.y+42,Regions.NAMES[i],GOLD if m.cursor==i else PALE,17)
 label(left+24,top+260,"FROM    "+Regions.NAMES[m.sector],TEAL,16)
 label(left+407,top+260,"%d  JUMPS     /     %d  FUEL"%[path.size(),path.size()*m.FlightSystems.JUMP_COST],GOLD,16)

func selector(m,centre:Vector2):
 var power:bool=m.panel=="power"
 var names:=["Shields","Engines","Equipment"] if power else ["Passing transport","Escape pod"]
 var x:=centre.x-246;var y:=centre.y-140
 box(x,y,492,280)
 label(x+24,y+39,"POWER   /   6 UNITS" if power else "CONTACTS   /   LOCAL",TEAL,17)
 for i in names.size():
  var line:=y+58+i*68
  box(x+18,line,456,56,GOLD if m.cursor==i else EDGE,Color("203949") if m.cursor==i else DARK)
  label(x+38,line+35,names[i],PALE,20)
  if power:
   for j in 4:draw_rect(Rect2(x+247+j*52,line+21,44,14),TEAL if j<m.pips[i] else EDGE)
  else:label(x+322,line+35,"SOS   ·   2 seats" if i else "In transit",GOLD if i else TEAL,17)

func reticle(m,c,extent:Vector2):
 var centre:=extent*.5
 var drone:bool=m.drill=="duel_sim"
 if m.impact>0:draw_rect(Rect2(Vector2.ZERO,extent),Color(TEAL if m.shell>0 else RED,m.impact*.58),false,32.)
 if m.frozen() or m.drill in ["power_sim","route_sim"] or (m.drill=="rings_sim" and m.step>2) or (drone and m.target<=0):return
 var camera:Camera3D=c.view.camera
 var pixel:Vector2=camera.unproject_position(m.goal)
 var target:=pixel*extent/Vector2(c.view.size)
 if camera.is_position_behind(m.goal):
  target=centre+Vector2(2000 if (m.goal-m.at).dot(m.basis.x)>0 else -2000,0)
 var p:=target.clamp(Vector2(75,124),extent-Vector2(75,169))
 var tint:=GOLD if drone and not m.locked else TEAL
 if p!=target:label(p.x-34,p.y+40,"TURN",GOLD,16)
 if drone:
  var radius:=extent.y*.5*tan(acos(.994))/tan(deg_to_rad(camera.fov*.5))
  draw_arc(centre,radius,0,TAU,72,Color(tint,.76),1.8,true)
  if m.pulse>.12:
   for s in [-1,1]:
    var a:=Vector2(centre.x+350*s,extent.y)
    var b:=p if m.hit>0 else centre
    draw_line(a,b,Color(TEAL,.28),10,true);draw_line(a,b,PALE,2,true)
  draw_rect(Rect2(p.x-49,p.y-58,98,6),DARK)
  draw_rect(Rect2(p.x-49,p.y-58,.98*m.target,6),TEAL if m.target>50 else GOLD)
 var outline:=PackedVector2Array()
 for i in 5:outline.append(p+Vector2.RIGHT.rotated(i*PI*.5)*(40 if drone else 19))
 draw_polyline(outline,Color(DARK,.9),5,true);draw_polyline(outline,tint,2,true)
 for side in [-1,1]:
  draw_line(centre+Vector2(10*side,0),centre+Vector2(30*side,0),PALE,2,true)
 draw_circle(centre,2.5,PALE)

func _draw():
 var c=get_parent()
 var m=c.model
 if not m:return
 var k:=minf(size.x/1152.,size.y/648.)
 if k<=0:return
 draw_set_transform(Vector2.ZERO,0,Vector2.ONE*k)
 var extent:=size/k;var mid:=extent*.5
 var title:String=m.LESSONS[m.drill][0]
 var series:bool=c.choice=="sortie_sim"
 box(26,24,360,78)
 label(46,52,"FLIGHT ACADEMY     /     "+("LEG %02d  ·  06"%(c.index+1) if series else "SIMULATOR"),TEAL,15)
 label(46,83,title,PALE,22,318)
 var x:=extent.x-350
 box(x,24,324,78)
 label(x+18,52,"SHIELD   %d%%"%m.shell,TEAL,15)
 label(x+174,52,"HULL   %d%%"%m.integrity,GOLD,15)
 label(x+18,83,"%.0f m/s"%m.velocity.length(),PALE,21)
 label(x+174,83,"Fuel   %d"%m.fuel if m.drill=="route_sim" else "%.0f m"%m.distance(),PALE,21)
 if m.panel!="":
  draw_rect(Rect2(Vector2.ZERO,extent),Color("03142070"))
  if m.panel=="chart":chart(m,mid)
  else:selector(m,mid)
 else:reticle(m,c,extent)
 var cue:Array=m.cue()
 if c.held>.35 and not m.frozen() and m.panel=="" and m.transition<=0:cue=["","Release flight controls","Centre both sticks and release thrust and fire to continue."]
 elif c.delay>0:cue=["","Leg complete","Next     /     "+m.LESSONS[m.RUN[c.index+1]][0]]
 elif c.credited and series:cue=["","Qualification complete","All six legs passed. Your academy record has been saved."]
 if cue[0]=="fly" and m.drill=="rings_sim" and m.step==2:
  var steer:String="LS" if c.joy else (c.mapping.caption(1,7) if c.mapping else "X")
  cue[2]="Slide right with "+steer+" to line up with the next ring."
 var btn:String=c.prompt(cue[0])
 var tone:=RED if m.failed!="" else (GOLD if m.complete else TEAL)
 var y:=extent.y-146
 x=mid.x-406
 box(x,y,812,102,tone)
 if btn!="":
  box(x+16,y+17,142,68,tone,Color("1e3a46"))
  label(x+87-minf(123,font.get_string_size(btn,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x)*.5,y+58,btn,tone,20,123)
 var n:=x+(179 if btn!="" else 24)
 label(n,y+43,cue[1],tone,24,603);label(n,y+76,cue[2],PALE,18,610)
 label(x+14,y+130,c.prompt("retry")+"   Retry",PALE,16)
 label(x+587,y+130,("Start" if c.joy else "P")+"   Return to academy",PALE,16)
