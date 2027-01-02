# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## All four cockpit faces share a single texture. Only the forward sight updates at flight HUD rate.
const Symbols:=preload("res://scripts/bridge_symbols.gd")
const Language=preload("game_language.gd")
const Orders=preload("helm_orders.gd")
const REGIONS:=[Rect2(2,2,442,189),Rect2(2,195,442,189),Rect2(448,2,225,225),Rect2(677,2,225,225)]
var helm
var f
var a
var panel:=SubViewport.new()
var drawing:=Control.new()
var lenses:Array[MeshInstance3D]=[]
var guiding:=false
var assisted:=true
var landing:=false
var jumping:=false
var place:=""
var offset:=Vector3.ZERO
var target:=Vector2.ZERO
var speed:=0.0
var closing:=0.0
var heading:=0
var pitch:=0.0
var bank:=0.0
var steering:=0.0
var age:=0.0
var standby:=0.
var command:=""
var button:=Rect2()
var action_box:=StyleBoxFlat.new()
var hint_box:=StyleBoxFlat.new()
var centre:=Vector2.ZERO
var units:=1.0
var on_glass:=false
var aft:=false
var marked:=false

func bind(owner_helm) -> void:
 action_box.bg_color=Color(DEEP,.90)
 action_box.set_corner_radius_all(23)
 hint_box.bg_color=Color(DEEP,.92)
 hint_box.set_corner_radius_all(9)
 action_box.set_border_width_all(1)
 helm=owner_helm
 f=helm.f
 a=f.avionics
 mouse_filter=MOUSE_FILTER_IGNORE
 set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 panel.size=Vector2i(1356,582)
 panel.disable_3d=true
 panel.transparent_bg=true
 panel.gui_disable_input=true
 panel.render_target_update_mode=SubViewport.UPDATE_DISABLED
 add_child(panel)
 drawing.size=panel.size
 panel.add_child(drawing)
 drawing.draw.connect(paint_faces)
 for i in 4:
  var lens:=MeshInstance3D.new()
  var quad:=QuadMesh.new()
  var region:Rect2=REGIONS[i]
  quad.size=region.size*.001
  lens.mesh=quad
  lens.position.z=.007
  lens.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  var mat:=StandardMaterial3D.new()
  mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
  mat.albedo_texture=panel.get_texture()
  mat.uv1_scale=Vector3(region.size.x/904,region.size.y/388,1)
  mat.uv1_offset=Vector3(region.position.x/904,region.position.y/388,0)
  lens.material_override=mat
  var mount:Node3D=f.art.helm_keys[i] if i<2 else f.art.helm_dials[i-2]
  mount.add_child(lens)
  lenses.append(lens)
  lens.hide()

func set_active(active:bool,forward_view:bool,dt:float) -> void:
 # The actual bridge instruments remain readable from the aisle. Standby
 # snapshots use the same data and screen without enabling the flight HUD.
 var walking:bool=not active and not f.art.trim.industrial and helm.pilot.global_position.y>-.12 and helm.pilot.global_position.distance_squared_to(f.art.helm_root.global_position)<58.
 var lit:=active or walking
 if lenses[0].visible!=lit:
  for lens in lenses:lens.visible=lit
  standby=0.
 if walking:
  standby-=dt
  if standby<=0.:
   refresh()
   standby=.75
 var was:=guiding
 var cam:Camera3D=helm.pilot.pilot_camera
 # Keep the dedicated sight, survey grid, peripheral attitude ladder and stand timer.
 guiding=active and forward_view and not a.deployed and a.incoming<=0 and a.flare_time<=0 and helm.canopy.stand_fraction<.18 and cam.fov>77 and absf(helm.pilot.yaw)<.16 and absf(helm.pilot.pitch+.055)<.18
 if active and forward_view and f.expedition.away():guiding=true
 if guiding and not f.expedition.away() and a.world.survey.active>=0 and not a.world.survey.hint.is_empty() and not a.world.survey.ready():guiding=false
 if not guiding:
  if was:queue_redraw()
  button=Rect2()
  return
 age+=dt
 if was and age<1.0/30:return
 age=0
 read_flight()
 units=size.y/720.0
 if units<=0:return
 var nose:=cam.unproject_position(cam.global_position+Vector3.FORWARD)
 centre=nose-Vector2(640,336)*units
 var course:Vector3=-offset
 if landing:course+=Vector3.UP*f.GROUND_Y
 var ray:Vector3=f.attitude.transposed()*course
 aft=ray.z>=0
 steering=atan2(ray.x,-ray.z)
 var bounds:=Rect2(135,160,1010,215)
 target=(cam.unproject_position(f.to_global(f.location+course))-centre)/units if not aft else Vector2.ZERO
 on_glass=not aft and bounds.has_point(target)
 if not on_glass:
  var direction:=Vector2(ray.x,-ray.y)
  if direction.length_squared()<.001:direction=Vector2.RIGHT
  var half:=bounds.size*.5
  target=bounds.get_center()+direction/maxf(absf(direction.x)/half.x,absf(direction.y)/half.y)
 var forward:Vector3=-f.attitude.z
 heading=posmod(roundi(rad_to_deg(atan2(forward.x,-forward.z))),360)
 pitch=rad_to_deg(asin(clampf(forward.y,-1,1)))
 bank=atan2(f.attitude.x.y,f.attitude.y.y)
 queue_redraw()

func can_press(point:Vector2) -> bool:
 return guiding and not command.is_empty() and (f.expedition.away() or command==f.guidance.action(f)) and button.has_point((point-centre)/units)

func read_flight() -> void:
 assisted=f.guidance.simple
 if f.expedition.away():
  jumping=false;marked=true;landing=false
  speed=f.velocity.length();offset=-f.expedition.vector(f)
  place=f.expedition.title();closing=f.velocity.dot(-offset.normalized())
  return
 jumping=a.route>=0
 marked=f.autopilot.mark_sector==a.sector and not jumping
 landing=f.mode==f.Mode.LANDING or (f.mode==f.Mode.FLYING and not marked and not jumping and f.guiding_to_pad() and f.in_approach(f.destination))
 speed=f.velocity.length()
 offset=-a.course_vector()
 place=a.CATALOG[a.target].name
 if jumping:
  place=a.SECTORS[a.route]
  offset=-a.jump_axis()*1000
 elif landing:
  place=f.NAMES[f.destination]
  offset=f.location-f.landing_point(f.destination)
 elif marked or f.autopilot.active():place=f.autopilot.display_title(a)
 closing=f.velocity.dot(-offset.normalized())

func refresh() -> void:
 read_flight()
 drawing.queue_redraw()
 panel.render_target_update_mode=SubViewport.UPDATE_ONCE

func paint_faces() -> void:
 for id in REGIONS.size():
  drawing.draw_set_transform(REGIONS[id].position*1.5,0,Vector2.ONE*1.5)
  match id:
   0:navigation(drawing)
   1:systems(drawing)
   2,3:gauge(drawing,id==2)

func _draw() -> void:
 button=Rect2()
 if not guiding:return
 draw_set_transform(centre,0,Vector2.ONE*units)
 if f.expedition.away():
  command=f.expedition.command(f)
  if command!="":
   cue(self)
   if not assisted:scales(self)
   direction_marker()
  var line:String=a.reply if a.reply_time>0 and not f.expedition.moving() else f.expedition.line(f)
  fitted(self,640,87,line,18,ICE,780,true,4)
  return
 command=f.guidance.action(f)
 if assisted:cue(self)
 else:
  if f.mode==f.Mode.FLYING and a.transit<=0:scales(self)
  if landing:
   alignment(self)
   if command!="":draw_command(self,GREEN,439.)
  elif command!="" and f.guidance.contact_intent(f)!="":
   draw_command(self,BLUE,444.)
 var status:=""
 if a.incoming>0:status="INBOUND  ·  %d s   ·   "%ceili(a.incoming)+helm.next_action()
 elif a.retaliation>0 and a.retaliation<3.:status="Patrol focused on you  ·  %d s"%ceili(a.retaliation)
 elif f.autopilot.active():status=f.autopilot.readout(f)
 elif a.transit>0:status=Orders.t(a.shift_phase())
 elif a.charge>0:status=Orders.charging(a)
 elif f.mode==f.Mode.LANDING:
  var index:int=f.landing.METHODS.find(f.landing.method)
  if index>=0:status=f.landing.t(f.landing.NAMES[index])+"  ·  "+f.landing.status(f)
 elif a.reply_time>0:status=Orders.feedback(a.reply)
 elif a.hull<35:status=Orders.t("Hull low")
 elif a.fuel<a.JUMP_COST:status=Orders.t("Low fuel")
 elif a.cruise:status=Orders.t("Cruise")
 var watch_line:=""
 if f.mode==f.Mode.FLYING and not landing and a.transit<=0 and not a.raid.pulling and (status=="" or (a.cruise and status==Orders.t("Cruise"))) and not helm.ribbon_active():
  watch_line=f.deeds.watch.guide(f)
  # Without an active watch this is a drift and stopping-distance instrument.
  if watch_line!="" and f.deeds.watch.job!="" and helm.glass_first():watch_line=""
  if watch_line!="":status+=(" · " if status!="" else "")+watch_line
 if status!="" and not (f.landing.radio and f.landing.radio.visible and status==a.reply):
  fitted(self,640,125 if f.landing.radio and f.landing.radio.visible else 87,status,18,ICE,710,true,4)
 if a.optical.time>=0.:
  for x in [592,688]:
   draw_circle(Vector2(x,108),3.+5.*a.optical.reply,Color(GREEN,.27+.73*a.optical.reply),true,-1,true)
 # Assisted flight reserves its one button for the real pilot action.
 var assist_hint:=assisted and command=="Autopilot" and not landing and not marked
 if a.transit<=0 and (watch_line.is_empty() or f.deeds.watch.job=="") and (not button.has_area() or assist_hint):
  var hint:String=helm.flight_hint(assist_hint,true)
  if not hint.is_empty() and hint!=status:
   fitted(self,640,446,hint,18,GREEN,460,true,4)
 if f.mode==f.Mode.BERTH:
  if assisted and command!="":berth_hint(Orders.stand(helm))
  return
 if f.mode!=f.Mode.FLYING or a.transit>0 or offset.length()<1:return
 direction_marker()

# A passive key hint. Keep the launch command as the only touch target.
func berth_hint(s:String)->void:
 if s.is_empty():return
 var width:=minf(520.,Language.font_for(Language.current()).get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x)
 draw_style_box(hint_box,Rect2(626.-width*.5,413.,width+28.,36.))
 fitted(self,640,438,s,20,ICE,width,true)

func direction_marker()->void:
 if not jumping and not assisted:
  # Flight path marker remains distinct from the direction of the nose in a strafe.
  var v:Vector3=f.attitude.transposed()*f.velocity
  if v.z< -1:
   var cam:Camera3D=helm.pilot.pilot_camera
   var point:Vector2=(cam.unproject_position(cam.global_position+v)-centre)/units
   if Rect2(155,180,970,220).has_point(point) and point.distance_to(target)>42:
    ring(self,point,8,GREEN)
    for axis in [Vector2.LEFT,Vector2.UP,Vector2.RIGHT]:
     path(self,[point+axis*8,point+axis*15],GREEN,1.5)
 if not on_glass:
  var dir:=(target-Vector2(640,267)).normalized()
  var wing:=dir.orthogonal()*11
  path(self,[target-dir*18+wing,target,target-dir*18-wing],BLUE,3,true)
  if aft:label(self,target.x,target.y+26,"AFT",16,ICE,true,3)
  return
 if jumping:
  corridor(self)
  return
 marker(self)

func fitted(c:Control,x:float,y:float,s:String,px:int,ink:Color,width:float,mid:bool=false,edge:int=0) -> void:
 var font:=Language.font_for(Language.current())
 var length:=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
 var point:=mini(px,floori(px*width/maxf(1,length)))
 if point<px*.66:
  point=ceili(px*.66)
  while s.length()>1 and font.get_string_size(s+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,point).x>width:s=s.left(-1)
  s+="…"
 label(c,x,y,s,point,ink,mid,edge)

const ICE:=Color("e0fcff")
const BLUE:=Color("72daff")
const GREEN:=Color("77ffcc")
const IRIS:=Color("b7baff")
const DIM:=Color("83b5cc")
const DEEP:=Color("041721")
const LINE:=Color("225267")

func label(c:Control,x:float,y:float,s:String,px:int,ink:Color=ICE,mid:bool=false,edge:int=0) -> void:
 var font:=Language.font_for(Language.current())
 var at:=Vector2(x,y)
 if mid:at.x-=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
 if edge:c.draw_string_outline(font,at,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,edge,Color(DEEP,.9))
 c.draw_string(font,at,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

func path(c:Control,points:Array,ink:Color,w:float=2,glow:bool=false) -> void:
 var verts:=PackedVector2Array(points)
 if glow:
  c.draw_polyline(verts,Color(DEEP,.88),w+2,true)
  c.draw_polyline(verts,Color(ink,.14),w+7,true)
 c.draw_polyline(verts,ink,w,true)

func ring(c:Control,o:Vector2,r:float,ink:Color,w:float=2,start:float=0,end:float=360) -> void:
 c.draw_arc(o,r,deg_to_rad(start),deg_to_rad(end),64,ink,w,true)

func orbit(c:Control,o:Vector2,r:Vector2,ink:Color,w:float=2) -> void:
 var points:=[]
 for i in 65:points.append(o+Vector2.from_angle(i*TAU/64)*r)
 path(c,points,ink,w)

func meter(c:Control,x:int,y:int,w:int,value:float,ink:Color) -> void:
 c.draw_rect(Rect2(x,y,w,7),LINE)
 c.draw_rect(Rect2(x,y,w*value,7),ink)

# The crest is a pad on approach and a suspended island in flight.
func crest(c:Control,o:Vector2) -> void:
 var tint:=IRIS if jumping else GREEN if landing else BLUE
 ring(c,o,57,LINE,2)
 for i in 4:ring(c,o,58,tint,4,90*i+21,90*i+69)
 if jumping:
  orbit(c,o,Vector2(47,17),BLUE)
  ring(c,o,29,IRIS,3)
  for i in 3:
   var p:=o+Vector2.from_angle(i*TAU/3-PI/2)*29
   c.draw_circle(p,6,ICE)
  c.draw_circle(o,9,IRIS)
 elif landing:
  orbit(c,o+Vector2(0,18),Vector2(43,14),BLUE)
  orbit(c,o+Vector2(0,24),Vector2(37,13),LINE)
  label(c,o.x,o.y+8,"01",35,ICE,true)
  for x in [-34,34]:
   path(c,[o+Vector2(x,6),o+Vector2(x,-13),o+Vector2(x*.75,-21)],tint,3)
 else:
  orbit(c,o,Vector2(46,12),tint,3)
  for i in 3:
   var p:=o+Vector2(i*19-19,-2)
   path(c,[p+Vector2(-15,0),p+Vector2(0,-30 if i==1 else -17),p+Vector2(15,0)],GREEN,3)
  for i in 4:
   orbit(c,o+Vector2(0,12+i*7),Vector2(37-i*9,9-i*2),Color(BLUE,1-i*.16))
  for x in [-26,0,26]:path(c,[o+Vector2(x,12),o+Vector2(x*.4,34)],BLUE)

func navigation(c:Control) -> void:
 var kind:String=a.CATALOG[a.target].kind
 if jumping or landing or (kind=="island" and not marked):crest(c,Vector2(79,94))
 else:
  ring(c,Vector2(79,94),56,LINE,3)
  Symbols.draw(c,"pin" if marked else Symbols.contact(kind),Vector2(79,94),70,BLUE)
 if jumping:
  fitted(c,157,53,Orders.t("NEXT REGION" if assisted else "SHIFT DRIVE"),21,IRIS,268)
  fitted(c,155,99,place,31,ICE,270)
  if a.transit>0:
   fitted(c,157,138,Orders.t(a.shift_phase()),19,IRIS,258)
   meter(c,157,148,231,1.-a.transit/a.SHIFT_TIME,IRIS)
  else:fitted(c,157,144,Orders.t("Jump cost    %d")%a.JUMP_COST,25,ICE,260)
  return
 var distance:String=f.autopilot.distance(offset.length())
 var title:=Orders.t("DESTINATION") if assisted else "NAV  /  "+kind.to_upper()
 if marked:title="WAYPOINT"
 if f.expedition.away():title="SHIFT" if f.expedition.moving() else f.expedition.chart.title(f.expedition.region)
 if a.lock_id==a.target:title="LOCK"
 if a.target==a.hostile_id and a.target>=0:
  title="OFFLINE   %d s"%ceili(a.disabled_time) if a.disabled_time>0 else ("LOCK" if a.lock_id==a.target else "CONTACT")+"  /  SHIELD %d%%"%roundi(a.npc_shield)
  if a.designation>0 and a.disabled_time<=0:title="MARK %d s   /   SHIELD %d%%"%[ceili(a.designation),roundi(a.npc_shield)]
  if a.raid.active(a) and a.npc_shield<=0. and a.disabled_time<=0:title="HULL   %d%%"%roundi(a.raid.hull)
 if landing:
  title=f.landing.t("Pad 01" if kind=="station" else "Open pad").to_upper()
  if kind=="station":title+="  /  "+f.landing.t("Cleared" if a.permit==a.target else "Request").to_upper()
 if f.autopilot.active():title=(Orders.t("Auto")+"  /  "+f.autopilot.display_phase()).to_upper()
 fitted(c,157,53 if assisted else 38,title,21,GREEN if landing else BLUE,266)
 fitted(c,155,99 if assisted else 77,place,31,ICE,270)
 if assisted:
  fitted(c,157,144,distance,32,GREEN,260)
 else:
  path(c,[Vector2(156,92),Vector2(416,92)],LINE)
  label(c,156,125,"RANGE",19,DIM)
  fitted(c,269,125,distance,25,ICE,150)
  label(c,156,162,"CLOSING" if closing>=0 else "OPENING",19,DIM)
  label(c,269,162,"%d "%roundi(absf(closing))+Orders.t("m/s"),25,GREEN)

func systems(c:Control) -> void:
 if landing and a.incoming<=0:
  landing_instruments(c);return
 var o:=Vector2(85,94)
 for i in 3:
  var ink:Color=[BLUE,GREEN,IRIS][i]
  ring(c,o,53+i*6,ink,3,198+9*i,342-9*i)
  ring(c,o,53+i*6,ink,3,18+9*i,162-9*i)
 # Plan view of the saucer with aft nacelles and a lit canopy.
 ring(c,o,36,BLUE,3)
 ring(c,o,28,LINE,2)
 ring(c,o,18,ICE,2)
 ring(c,o,23,GREEN,5,224,316)
 for side in [-1,1]:
  var drive:=o+Vector2(side*21,30)
  path(c,[o+Vector2(side*17,0),o+Vector2(side*34,0)],BLUE,3)
  c.draw_rect(Rect2(drive-Vector2(6,9),Vector2(12,20)),DEEP)
  c.draw_rect(Rect2(drive-Vector2(6,9),Vector2(12,20)),BLUE,false,2)
  c.draw_rect(Rect2(drive+Vector2(-5,13),Vector2(10,4)),GREEN)
 if assisted:
  for i in 2:
   var tint:=GREEN if i else BLUE
   var val:float=a.hull if i else a.shield
   fitted(c,171,62+i*70,Orders.t("Hull" if i else "Shield"),29,ICE,144)
   label(c,325,62+i*70,"%d%%"%val,26,tint)
   meter(c,173,76+i*70,230,val/100,tint)
 else:
  label(c,85,24,"%d%%"%a.shield,20,BLUE,true,3)
  label(c,85,177,"%d%%"%a.hull,20,GREEN,true,3)
  for i in 3:
   var x:=178+i*81
   var tint:Color=[GREEN,BLUE,IRIS][i]
   for j in 4:c.draw_rect(Rect2(x,82-17*j,54,11),tint if j<int(a.pips[i]) else LINE)
   label(c,x+27,119,["SYS","ENG","WEP"][i],20,tint,true)
  if jumping:fitted(c,170,159,Orders.t("DRIVE  /  ACTIVE" if a.transit>0 or a.charge>0 else "DRIVE  /  READY" if a.blocker("jump")=="" else "DRIVE  /  BLOCKED"),21,IRIS,240)
  else:
   fitted(c,170,159,Orders.t("Fuel").to_upper(),20,DIM,64)
   meter(c,236,147,117,a.fuel/a.TANK,GREEN)
   label(c,362,158,"%d"%a.fuel,21,ICE)

func gauge(c:Control,engine:bool) -> void:
 var o:=Vector2(112.5,112.5)
 var tint:=GREEN if engine else BLUE
 var value:float=speed/(f.Regions.CRUISE_SPEED if a.cruise else 52.0 if a.boost>0 else 22.0)
 var readout:="%d"%roundi(speed)
 var title:="CRUISE" if a.cruise else "BOOST" if a.boost>0 else "SPEED"
 var unit:="m/s"
 if not engine:
  if a.deployed:
   title=["PULSE","BEAM","SEEKER"][a.group]
   var rack:bool=a.group==a.Group.MISSILES
   value=float(a.missiles)/a.RACK_SIZE if rack else a.weapon/100.0
   readout=str(a.missiles) if rack else "%d%%"%roundi(a.weapon)
   unit="left" if rack else "charge"
   tint=IRIS
   if a.heat>=60:
    unit="Heat %d%%"%roundi(a.heat)
    if a.heat>=80:tint=helm.RED
    if a.heat>=95:title="COOLING"
  elif jumping or (assisted and a.fuel<a.JUMP_COST):
   title="FUEL"
   value=a.fuel/a.TANK
   readout="%d"%floori(value*100)
   unit="%"
   tint=IRIS if a.fuel>=a.JUMP_COST else helm.RED
  elif landing:
   title="HEIGHT"
   readout="%d"%roundi(offset.y)
   unit="m"
   value=offset.y/f.ASSIST_WINDOW.z
  elif assisted:
   title="ETA"
   var eta:=roundi(offset.length()/closing) if closing>.1 else -1
   readout="—" if eta<0 else "%d"%mini(999,roundi(eta/60.0) if eta>=120 else eta)
   unit="min" if eta>=120 else "sec"
   value=eta/60.0
  else:
   title="THRUST"
   readout="%d%%"%roundi(absf(f.throttle)*100)
   value=absf(f.throttle)
   unit="REV" if f.throttle<0 else "FWD"
 value=clampf(value,0,1)
 ring(c,o,102,LINE,7,135,405)
 ring(c,o,102,Color(tint,.16),15,135,135+270*value)
 ring(c,o,102,tint,5,135,135+270*value)
 if not engine and a.deployed:
  ring(c,o,72,LINE,4,48,132)
  ring(c,o,72,helm.RED if a.heat>=80 else IRIS,4,48,48+.84*a.heat)
 if not assisted:
  for i in 33:
   var v:=Vector2.from_angle(deg_to_rad(135+i*270.0/32))
   path(c,[o+v*92,o+v*(78 if i%4==0 else 86)],tint if i/32.0<value else DIM,2)
 if landing:fitted(c,112,78,f.landing.t(title),19,tint,145.,true)
 else:fitted(c,112,78,Orders.t(title),19,tint,145.,true)
 label(c,112,137,readout,50 if readout.length()<4 else 42,ICE,true)
 label(c,112,169,Orders.t(unit),22,tint,true)

func marker(c:Control) -> void:
 var tint:=GREEN if landing else BLUE
 if landing:
  for i in 4:
   var corner:=Vector2.from_angle(i*PI/2+PI/4)
   var p:=target+corner*Vector2(102,50)
   path(c,[p-Vector2(signf(corner.x)*19,0),p,p-Vector2(0,signf(corner.y)*12)],tint,2,true)
  orbit(c,target,Vector2(39,16),GREEN)
  if a.CATALOG[a.target].kind=="station":label(c,target.x,target.y+5,"01",16,ICE,true,4)
 elif a.CATALOG[a.target].has("visitor") and offset.length()<135.:
  # Leave the actual pulsing lens clear even at close range.
  var span:=clampf(2150./maxf(offset.length(),1.),34.,91.)
  for s in [-1.,1.]:
   var tip:=target+Vector2(s*span,0)
   path(c,[tip+Vector2(7*s,-10),tip,tip+Vector2(7*s,10)],tint,2.,true)
 else:
  for i in 4:
   var rot:=i*PI/2
   path(c,[target+Vector2(-10,-18).rotated(rot),target+Vector2(0,-28).rotated(rot),target+Vector2(10,-18).rotated(rot)],tint,2.5,true)
  c.draw_circle(target,3,ICE)
 if assisted:return
 var p:=Vector2(640,336)
 for i in [-1,1]:
  path(c,[p+Vector2(i*39,0),p+Vector2(i*15,0),p+Vector2(i*8,6)],ICE,1.7,true)
 c.draw_circle(p,2,ICE)
 label(c,target.x,target.y+54,f.autopilot.distance(offset.length()),17,tint,true,4)

func cue(c:Control) -> void:
 # Route chevrons converge on the real pad. Keep the only command below the sightline.
 var p:=Vector2(640,461)
 var delta:=target-p
 var angle:=delta.angle()+PI/2
 for i in range(0 if jumping or command=="" or f.mode!=f.Mode.FLYING or a.CATALOG[a.target].has("visitor") else 3):
  var v:=p+delta*(.11+.15*i)
  if command=="Autopilot" and not landing and not marked and absf(v.y-439.)<19 and absf(v.x-640.)<204:continue
  var half:=13-i*2.0
  path(c,[v+Vector2(-half,6).rotated(angle),v+Vector2(0,-2).rotated(angle),v+Vector2(half,6).rotated(angle)],GREEN if landing else BLUE,3,true)
 var tint:=IRIS if jumping else GREEN if landing else BLUE
 # A shallow director above the console replaces the full scope.
 var o:=Vector2(640,558)
 orbit(c,Vector2(640,542),Vector2(106,44),Color(tint,.22),1.5)
 ring(c,o,87,Color(tint,.15),10,208,332)
 ring(c,o,87,tint,2,208,332)
 for i in range(-6,7):
  var radial:=Vector2.UP.rotated(deg_to_rad(i*10))
  path(c,[o+radial*87,o+radial*(77 if i%3==0 else 82)],tint)
 var caret:=o+Vector2.UP.rotated(clampf(steering,-1,1))*89
 c.draw_colored_polygon([caret+Vector2(-7,-6),caret+Vector2(7,-6),caret+Vector2(0,5)],ICE)
 if command!="":draw_command(c,tint,528.)

func draw_command(c:Control,tint:Color,y:float)->void:
 var tag:String=helm.shortcut("land")
 var keypad:bool=helm.prompts.gamepad
 var finger:bool=helm.prompts.touch
 var word:=command
 if command in ["Auto-land","Touch down","Landing options"]:word=f.landing.t("Landing options")
 elif command in ["Request pad","Cancel landing"]:word=f.landing.t(command)
 elif f.expedition.away():word=preload("frontier_log.gd").t(command)
 else:word=Orders.t(command)
 var extra:=clampf(Language.font_for(Language.current()).get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x-110.,0.,154.)
 button=Rect2(544-extra*.5,y-23.,192+extra,46)
 if action_box.border_color!=Color(tint,.75):
  action_box.border_color=Color(tint,.75)
  action_box.shadow_color=Color(tint,.16)
  action_box.shadow_size=8
 c.draw_style_box(action_box,button)
 var icon:=Vector2(571-extra*.5,y)
 if finger:
  var glyph:String=helm.canopy.flight_symbol(a)
  if command=="Flash lights back":glyph="scan"
  if command=="View chart fragment":glyph="chart"
  Symbols.draw(c,glyph,icon,26,tint)
 elif keypad:
  c.draw_circle(icon,16,tint,true,-1,true)
  if tag in Symbols.FACE_DIRECTIONS:Symbols.face(c,tag,icon,14,DEEP)
  else:label(c,icon.x,y+7,tag,20,DEEP,true)
 else:fitted(c,icon.x+7,y+6,tag,16,tint,58,true)
 fitted(c,658 if keypad or finger else 667,y+7,word,21,ICE,(132 if keypad or finger else 116)+extra,true)

func corridor(c:Control) -> void:
 for i in 4:
  var angle:=i*90
  ring(c,target,76,Color(DEEP,.78),4,angle+9,angle+81)
  ring(c,target,76,Color(IRIS,.20),8,angle+9,angle+81)
  ring(c,target,76,IRIS,2,angle+9,angle+81)
  ring(c,target,83,Color(BLUE,.58),1.5,angle+29,angle+61)
  path(c,[target+Vector2(-7,-43).rotated(i*PI/2),target+Vector2(0,-35).rotated(i*PI/2),target+Vector2(7,-43).rotated(i*PI/2)],GREEN,2,true)
 path(c,[target+Vector2.UP*17,target+Vector2.RIGHT*17,target+Vector2.DOWN*17,target+Vector2.LEFT*17,target+Vector2.UP*17],ICE,2,true)
 fitted(c,target.x,target.y-104,place,22,ICE,280,true,4)
 if assisted and a.blocker("jump")=="" and a.charge<=0 and not f.autopilot.active():
  label(c,640,443,"Ready",17,GREEN,true,4)

func scales(c:Control) -> void:
 # Heading ribbon and a sparse pitch ladder. Reserve the central cone for the pad.
 label(c,640,113,"%03d°"%heading,22,ICE,true,4)
 path(c,[Vector2(632,122),Vector2(640,130),Vector2(648,122)],BLUE,2,true)
 for i in range(-20,21):
  var x:=640+i*9
  var bearing:=posmod(heading+i,360)
  var major:=bearing%10==0
  path(c,[Vector2(x,140),Vector2(x,140+(13 if major else 7 if bearing%5==0 else 3))],ICE if major else BLUE,1.5)
  if major:label(c,x,172,"%03d"%bearing,14,ICE,true,3)
 var origin:=Vector2(640,336)
 var axis:=Vector2.RIGHT.rotated(bank)
 var down:=Vector2(-axis.y,axis.x)
 var middle:=roundi(pitch/5.0)*5
 for i in range(-10,11,5):
  var angle:=middle-i
  if absi(angle)>90:continue
  var row:=origin+down*((pitch-angle)*9)
  for side in [-1,1]:
   var edge:Vector2=row+axis*side*198
   var outer:Vector2=edge+axis*side*26
   if outer.y<188 or outer.y>426:continue
   var major:=angle%10==0
   path(c,[edge,edge-axis*side*(43 if major else 19)],Color(BLUE,.85),1.5,true)
   if major:label(c,outer.x,outer.y+5,"0" if angle==0 else "%+d"%angle,15,ICE,true,3)

func landing_instruments(c:Control)->void:
 # The reference vector is pad-relative, including the reversed orchard
 # approach. Do not project an arbitrary world heading onto every port.
 var deck:Basis=f.dock_basis(f.destination)
 var here:=deck.transposed()*offset
 var turn:Vector3=(deck.transposed()*f.attitude).get_euler()
 var good:bool=absf(turn.y)<.096 and absf(turn.z)<.063 and absf(turn.x)<.063
 var centred:=Vector2(here.x,here.z).length()<.52
 var o:=Vector2(79,94)
 var tint:=GREEN if good and centred else BLUE
 ring(c,o,61,LINE,3)
 path(c,[o+Vector2(-47,0),o+Vector2(47,0)],LINE,2.)
 path(c,[o+Vector2(0,-54),o+Vector2(0,46)],LINE,2.)
 for x in [-1,1]:
  for z in [-1,1]:
   var anchor:=o+Vector2(x,z)*26.
   ring(c,anchor,8.,tint,2.)
 var ship:=o+(Vector2(here.x,here.z)*4.).limit_length(33.)
 var marker:=PackedVector2Array()
 for point in [Vector2(0,-22),Vector2(14,15),Vector2(0,9),Vector2(-14,15)]:
  marker.append(ship+point.rotated(-turn.y))
 c.draw_colored_polygon(marker,ICE)
 fitted(c,152,38,"X %+.1f   Z %+.1f m"%[here.x,here.z],23,GREEN if centred else ICE,270.)
 fitted(c,152,76,"H %.1f   V/S %+.1f"%[here.y,f.velocity.y],23,GREEN if absf(f.velocity.y)<=1.8 else BLUE,270.)
 fitted(c,152,114,f.landing.t("Yaw")+"  %+.0f°    "%-rad_to_deg(turn.y)+f.landing.t("Roll")+"  %+.0f°"%-rad_to_deg(turn.z),22,GREEN if good else ICE,270.)
 var condition:String=f.landing.status(f)
 if condition=="":condition=f.landing.t("Pad 01" if a.CATALOG[a.target].kind=="station" else "Open pad")
 fitted(c,152,154,condition,24,tint,270.)

func alignment(c:Control) -> void:
 # Top-down vector from pad to hull, in pilot coordinates.
 var o:=Vector2(640,543)
 var forward:Vector3=-f.attitude.z
 var bow:=Vector2(forward.x,forward.z).normalized()
 if bow.is_zero_approx():bow=Vector2.UP
 var flat:=Vector2(offset.x,offset.z)
 var bearing:=Vector2(flat.dot(Vector2(-bow.y,bow.x)),-flat.dot(bow))
 var here:=o+bearing.limit_length(40)*1.45
 for x in [-1,1]:
  path(c,[o+Vector2(26*x,62),o+Vector2(10*x,-46)],Color(BLUE,.65),1.5)
 orbit(c,o,Vector2(49,29),GREEN,2.5)
 path(c,[o+Vector2(-14,0),o+Vector2(14,0)],GREEN)
 path(c,[o+Vector2(0,8),o+Vector2(0,-8)],GREEN)
 c.draw_colored_polygon([here+Vector2(0,-13),here+Vector2(-11,8),here+Vector2(0,3),here+Vector2(11,8)],ICE)
 label(c,640,491,f.landing.t("Pad 01" if a.CATALOG[a.target].kind=="station" else "Open pad").to_upper(),16,GREEN,true,4)
