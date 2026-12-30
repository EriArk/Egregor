# SPDX-License-Identifier: GPL-3.0-or-later
extends MeshInstance3D
const Traits = preload("res://scripts/pilot_traits/effects.gd")
## Transparent flight symbology, projected onto a fixed patch of the bow glazing.
const Symbols:=preload("res://scripts/bridge_symbols.gd")
const PIXELS:=Vector2i(900,390)
const GLASS:=Vector2(2.24,0.97067)
const INK:=Color("a5ffe1")
const TARGET:=Color("a2dcff")
const SHADOW:=Color("112e34cd")
const FIELD:=Rect2(50,94,800,216)
var screen:=SubViewport.new()
var drawing:=Control.new()
var flight
var pilot
var open_pad:=-1
const Orders=preload("helm_orders.gd")
var radio_text:=preload("ship_call_layout.gd").new()
var instruction:=""
var stand_fraction:=0.0
var approach:=false
var peripheral:=false
var projected:=false:
 set(value):
  if projected==value:return
  projected=value
  material_override.albedo_color=Color(1,1,1,0 if projected else 1)
var age:=0.0

func configure(simulation,walker) -> void:
 flight=simulation
 pilot=walker
 var plane:=QuadMesh.new()
 plane.size=GLASS
 mesh=plane
 position=Vector3(0,1.23,-1.26)
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 screen.size=PIXELS
 screen.disable_3d=true
 screen.transparent_bg=true
 screen.render_target_update_mode=SubViewport.UPDATE_DISABLED
 screen.gui_disable_input=true
 add_child(screen)
 drawing.size=Vector2(PIXELS)
 screen.add_child(drawing)
 drawing.draw.connect(paint)
 var coating:=StandardMaterial3D.new()
 coating.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 coating.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 coating.albedo_texture=screen.get_texture()
 material_override=coating
 hide()

func update_projection(dt:float,active:bool) -> void:
 var just_enabled:=active and not visible
 visible=active
 # The forward director owns the normal view. Retain glass projection for
 # free look, combat, survey work and the peripheral view behind the drawers.
 if not active:
  screen.render_target_update_mode=SubViewport.UPDATE_DISABLED
  approach=false
  return
 var systems=flight.avionics
 var mark:bool=flight.autopilot.mark_sector==systems.sector
 open_pad=flight.nearby_open_pad() if not mark and systems.charge==0 and systems.transit==0 else -1
 approach=open_pad>=0 or (not mark and systems.route<0 and systems.target==systems.Regions.BERTH_CONTACT[flight.destination] and flight.in_approach(flight.destination))
 if projected:
  age=1.0;screen.render_target_update_mode=SubViewport.UPDATE_DISABLED;return
 age+=dt
 if just_enabled or age>=1.0/20.0:
  age=0
  drawing.queue_redraw()
  screen.render_target_update_mode=SubViewport.UPDATE_ONCE

# Perspective intersection starts at the seated eye and ends on the ship's glass.
func glass_point(eye:Vector3,local_ray:Vector3) -> Vector2:
 var at:=Vector2(eye.x,eye.y)+Vector2(local_ray.x,local_ray.y)*eye.z/maxf(0.001,-local_ray.z)
 return Vector2(PIXELS)*0.5+Vector2(at.x,-at.y)*Vector2(PIXELS)/GLASS

func stroke(points:PackedVector2Array,color:Color,width:=2.4) -> void:
 var daylight:=clampf(flight.local_air,0,1)
 drawing.draw_polyline(points,Color(SHADOW,lerpf(SHADOW.a,1.0,daylight)),width+lerpf(1.4,5.0,daylight),true)
 drawing.draw_polyline(points,color,width,true)

func instruction_font()->Font:
 return Orders.L.font_for(Orders.L.current())

func text_at(at:Vector2,value:String,color:Color,size:int) -> void:
 var font:=instruction_font()
 var daylight:bool=flight.local_air>0.1
 drawing.draw_string_outline(font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,5 if daylight else 3,Color("081e27") if daylight else SHADOW)
 drawing.draw_string(font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func flight_symbol(systems) -> String:
 if flight.remote_helm:return "manual"
 if flight.mode==flight.Mode.BERTH or flight.mode==flight.Mode.DEPARTING:return "launch"
 if flight.mode==flight.Mode.LANDING:return "pad"
 if systems.transit>0 or systems.charge>0:return "jump"
 if flight.autopilot.active():return "auto"
 if systems.route>=0:return "course"
 if systems.world.survey.guiding_cell(flight)>=0:return "scan"
 if flight.autopilot.mark_sector==systems.sector:return "pin"
 if approach or flight.guiding_to_pad():return "pad"
 if systems.deployed:return "focus"
 return "cruise"

func draw_order(at:Vector2,px:int) -> void:
 # Only unknown layouts emit face arrows. Draw them as a button cluster,
 # preserving measured advance and text alignment on the glass.
 var start:=0
 var point:=at
 var font:=instruction_font()
 for i in instruction.length():
  if instruction[i] not in Symbols.FACE_DIRECTIONS:continue
  var prefix:=instruction.substr(start,i-start)
  if not prefix.is_empty():text_at(point,prefix,TARGET,px)
  point.x+=font.get_string_size(prefix,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
  var advance:=font.get_string_size(instruction[i],HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
  Symbols.face(drawing,instruction[i],point+Vector2(advance*0.5,-px*0.36),px*0.51,INK)
  point.x+=advance;start=i+1
 if start<instruction.length():text_at(point,instruction.substr(start),TARGET,px)

func paint() -> void:
 if not visible:return
 var systems=flight.avionics
 if not peripheral and stand_fraction>=0.18:
  drawing.draw_rect(Rect2(277,352,346,38),Color("#10262ced"))
  Symbols.draw(drawing,"exit",Vector2(303,370),27,INK)
  var leaving:=Orders.t("Hold to leave seat")
  var length:=instruction_font().get_string_size(leaving,0,-1,27).x
  text_at(Vector2(329,379),leaving,INK,mini(27,floori(27.*286./maxf(1.,length))))
  drawing.draw_rect(Rect2(277,385,346*stand_fraction,5),INK)
 elif not peripheral and not systems.deployed and not instruction.is_empty():
  var font:=instruction_font()
  var width:=font.get_string_size(instruction,HORIZONTAL_ALIGNMENT_LEFT,-1,30).x
  var px:=mini(30,floori(30*(PIXELS.x-74)/maxf(1,width)))
  width=font.get_string_size(instruction,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
  var origin:=Vector2((PIXELS.x-width-39)*0.5,372)
  drawing.draw_rect(Rect2(origin-Vector2(10,19),Vector2(width+59,38)),Color("#091e29ee") if flight.local_air>0.1 else Color("#10262cbd"))
  Symbols.draw(drawing,flight_symbol(systems),origin+Vector2(14,0),30,INK)
  draw_order(origin+Vector2(39,px*.36),px)
 if flight.mode!=flight.Mode.FLYING or systems.transit>0:return
 var eye:=to_local(pilot.pilot_camera.global_position)
 var local_basis:Basis=flight.attitude.transposed()
 var nose:=glass_point(eye,Vector3.FORWARD)
 var forward:Vector3=-flight.attitude.z
 if not peripheral:
  var heading:=fposmod(rad_to_deg(atan2(forward.x,-forward.z)),360.0)
  var top:=46.0
  var sun:float=clampf(flight.local_air,0,1)
  if sun>0:drawing.draw_rect(Rect2(401,7,98,37),Color(0.04,0.12,0.15,sun*.97))
  text_at(Vector2(412,top-9),"%03d°"%posmod(roundi(heading),360),INK,28)
  stroke([Vector2(445,top),Vector2(450,top+6),Vector2(455,top)],INK)
  for step in range(-3,4):
   var mark:=floori(heading/5)*5+step*5
   var x:float=450+(mark-heading)*6
   stroke([Vector2(x,top+12),Vector2(x,top+(24 if posmod(mark,10)==0 else 18))],INK,2)
   if posmod(mark,10)==0 and absf(mark-heading)>=7.5:
    text_at(Vector2(x-16,top+45),"%02d"%floori(posmod(mark,360)/10.0),INK,18)
 var up:=local_basis*Vector3.UP
 var pitch:=rad_to_deg(asin(clampf(-up.z,-1,1)))
 var bank:=atan2(up.x,up.y)
 var horizon:=Vector2.RIGHT.rotated(bank)
 var down:=Vector2(-horizon.y,horizon.x)
 for step in range(-1,2):
  var rung:=roundi(pitch/10.0)*10+step*10
  if absi(rung)>80:continue
  var center:=nose+down*(eye.z*PIXELS.y/GLASS.y*tan(deg_to_rad(pitch-rung)))
  var span:=80.0 if rung==0 else 52.0
  for side in [-1,1]:
   var inside:Vector2=center+horizon*side*25.0
   var outside:Vector2=center+horizon*side*span
   if FIELD.has_point(inside) and FIELD.has_point(outside):
    stroke([inside,outside,outside+down*(5.0 if rung>=0 else -5.0)],INK,2)
  var label_pos:=center+horizon*(span+10)
  if FIELD.grow(-16).has_point(label_pos):text_at(label_pos+Vector2(0,6),"%+d"%rung,INK,17)
 if not systems.deployed:stroke([nose+Vector2(-13,0),nose+Vector2(-5,0),nose+Vector2(0,5),nose+Vector2(5,0),nose+Vector2(13,0)],INK,2)
 var velocity:Vector3=local_basis*flight.velocity
 if velocity.length()>Traits.value(Traits.helm(flight),"pilot","drift_error",1.0) and velocity.z<0:
  var path:=glass_point(eye,velocity)
  if FIELD.grow(-18).has_point(path):
   drawing.draw_arc(path,9,0,TAU,24,SHADOW,5,true)
   drawing.draw_arc(path,9,0,TAU,24,INK,2.4,true)
   for direction in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
    stroke([path+direction*9,path+direction*18],INK,2)
 if systems.deployed and open_pad<0:
  fire_sight(systems,eye,local_basis)
 else:
  navigation(systems,eye,local_basis)
 # Reading a side panel keeps the ladder and bearing, without clipped forward text.
 if peripheral:return
 var survey=systems.world.survey
 if survey.active>=0 and not survey.hint.is_empty() and not survey.ready():
  var strip_width:float=ThemeDB.fallback_font.get_string_size(survey.hint,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
  drawing.draw_rect(Rect2(95,94,107,145),Color("0b202ab8"))
  drawing.draw_rect(Rect2(95,239,maxf(107,strip_width+16),27),Color("0b202ab8"))
  survey.draw_grid(drawing,Rect2(103,122,84,84),survey.active,flight.location,forward)
  text_at(Vector2(103,115),"N   SURVEY",INK,16)
  text_at(Vector2(103,232),"%d / %d"%[survey.surveyed(survey.mask),survey.REQUIRED],INK,21)
  text_at(Vector2(103,259),survey.hint,INK,18)
 var redundant:bool=(flight.autopilot.active() and systems.reply.begins_with("Autopilot · ")) or (survey.guiding_cell(flight)>=0 and systems.reply.begins_with("Survey entry · "))
 if systems.reply_time>0 and not redundant and not (systems.deployed and (systems.reply.contains(" shield  ") or systems.reply.begins_with("Shield down"))):
  radio_text.set_message(Orders.feedback(systems.reply),instruction_font(),PIXELS.x-208)
  for i in radio_text.lines.size():
   text_at(Vector2(104,306-22*(radio_text.lines.size()-1-i)),radio_text.lines[i],INK,radio_text.px)
 elif systems.deployed and systems.incoming<=0 and not instruction.is_empty() and (systems.route>=0 or systems.CATALOG[systems.target].kind!="hostile"):
  # The weapon reticle uses the bottom of the glass. Reuse the idle
  # feedback line to explain why the selected drive cannot engage.
  draw_order(Vector2(104,306),19)
 if systems.incoming>0 or systems.flare_time>0:
  var warning:String="INBOUND  %.1f s"%systems.incoming if systems.incoming>0 else "INTERCEPTED"
  text_at(Vector2(565,350),warning,Color("ff997e"),24)
 if approach and (not systems.deployed or open_pad>=0):
  var pad:Vector3=flight.landing_point(open_pad if open_pad>=0 else flight.destination)
  var delta:Vector3=pad-flight.location
  # Downward landing view is horizontal even while the pilot pitches.
  var bow:=Vector2(forward.x,forward.z).normalized()
  var flat:=Vector2(delta.x,delta.z)
  var offset:=Vector2(flat.dot(Vector2(-bow.y,bow.x)),-flat.dot(bow))
  # The inner circle corresponds to the ship's manual 8 m touchdown tolerance.
  var centre:=Vector2(690,183)
  var target:=centre+offset.limit_length(29)*1.65
  var ready:bool=flight.clearance()==""
  var pad_ink:=INK if ready else TARGET
  drawing.draw_arc(centre,48,0,TAU,48,SHADOW,4,true)
  drawing.draw_arc(centre,48,0,TAU,48,TARGET,1.8,true)
  drawing.draw_arc(centre,13.2,0,TAU,32,pad_ink,2,true)
  stroke([centre+Vector2(-7,5),centre+Vector2(0,-6),centre+Vector2(7,5)],INK,2)
  stroke([target+Vector2(-6,0),target+Vector2(6,0)],pad_ink,2)
  stroke([target+Vector2(0,-6),target+Vector2(0,6)],pad_ink,2)
  text_at(Vector2(107,341),"PAD ΔH  %+.1f m"%-delta.y,INK,22)
  text_at(Vector2(585,341),"V/S  %+.1f m/s"%flight.velocity.y,INK,22)
  text_at(Vector2(356,341),"OFFSET  %.1f m"%flat.length(),pad_ink,22)
 elif systems.route<0 and flight.autopilot.mark_sector==systems.sector and survey.guiding_cell(flight)<0 and not systems.deployed and systems.incoming<=0 and systems.flare_time<=0:
  var delta:Vector3=systems.course_vector()
  if delta.length()>2:
   var closing:float=flight.velocity.dot(delta.normalized())
   var cue:="CLOSING  %d m/s"%roundi(closing)
   if closing < -1:cue="OPENING  %d m/s"%roundi(-closing)
   elif closing>1 and delta.length()<=closing*closing/28+closing*.4:cue="BRAKE"
   text_at(Vector2(582,341),cue,TARGET,21)

func navigation(systems,eye:Vector3,local_basis:Basis) -> void:
 var ray:Vector3=local_basis*systems.course_vector()
 if open_pad>=0:ray=local_basis*(flight.landing_point(open_pad)-flight.location)
 if systems.route<0 and systems.sector==flight.autopilot.mark_sector and ray.length()<2:return
 var aim:=glass_point(eye,ray)
 var target_on_glass:bool=ray.z<0 and FIELD.grow(-15).has_point(aim)
 if target_on_glass:
  stroke([aim+Vector2.UP*15,aim+Vector2.RIGHT*15,aim+Vector2.DOWN*15,aim+Vector2.LEFT*15,aim+Vector2.UP*15],TARGET,3)
 else:
  var direction:=Vector2(ray.x,-ray.y).normalized()
  if direction.length_squared()<0.001:direction=Vector2.RIGHT
  var half:=FIELD.size*0.5-Vector2.ONE*14
  var target_point:=FIELD.get_center()+direction/maxf(absf(direction.x)/half.x,absf(direction.y)/half.y)
  var wing:=direction.orthogonal()*8
  stroke([target_point-direction*14+wing,target_point,target_point-direction*14-wing],TARGET,3)
  if ray.z>=0:text_at(target_point+Vector2(-20,26),"AFT",TARGET,19)

func corners(at:Vector2,radius:float,arm:float,ink:Color) -> void:
 for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
  var tip:Vector2=at+corner*radius
  stroke([tip-Vector2(corner.x*arm,0),tip,tip-Vector2(0,corner.y*arm)],ink,2)

func ring(at:Vector2,radius:float,start:float,end:float,ink:Color) -> void:
 drawing.draw_arc(at,radius,start,end,32,SHADOW,5,true)
 drawing.draw_arc(at,radius,start,end,32,ink,2.3,true)

func fire_sight(a,eye:Vector3,local_basis:Basis) -> void:
 var seeker_rack:bool=a.group==a.Group.MISSILES
 var pulse:bool=a.group==a.Group.PULSE
 var acquired:bool=a.tracking()
 var locked:bool=a.lock_id>=0 and a.lock_id==a.hostile_id
 var present:bool=a.hostile_id>=0 and a.disabled_time<=0 and (locked or a.target==a.hostile_id)
 var center:=glass_point(eye,Vector3.FORWARD)
 var contact:=center
 var on_glass:=false
 if present:
  var ray:Vector3=local_basis*(a.position_of(a.hostile_id)-flight.location)
  contact=glass_point(eye,ray)
  on_glass=ray.z<0 and FIELD.grow(-16).has_point(contact)
  if on_glass:corners(contact,12,6,TARGET)
 var mode:String="GIMBAL" if a.gimballed else "FIXED"
 var status:String=a.GROUP_NAMES[a.group].to_upper()+"   /   "+mode
 if seeker_rack:
  status="SEEKER   /   %d"%a.missiles
  var point:Vector2=contact if acquired and on_glass else center
  var radius:float=lerpf(30,18,a.seeker)
  corners(point,radius,8,INK)
  if a.seeker>0.01:ring(point,radius+5,-PI/2,-PI/2+TAU*a.seeker,INK)
  var hint:="NO LOCK"
  if a.missile_time>0:hint="IN FLIGHT"
  elif a.missiles==0:hint="EMPTY"
  elif a.seeker>=1:hint="LOCK"
  elif a.seeker>0:hint="ACQUIRING  %d%%"%floori(a.seeker*100)
  text_at(Vector2(200,350),hint,TARGET,22)
 else:
  var depth:=500.0
  if acquired:
   depth=a.muzzle().distance_to(a.pulse_mark() if pulse else a.position_of(a.hostile_id))
  var bore:Vector3=local_basis*(a.muzzle()-flight.location+a.gun_ray()*depth)
  var point:=glass_point(eye,bore)
  if bore.z<0 and FIELD.grow(-18).has_point(point):
   if pulse:
    for side in [0.0,PI]:ring(point,10,side-0.76,side+0.76,INK)
   else:
    for direction in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
     stroke([point+direction*5,point+direction*14],INK)
   if a.gimballed and acquired:drawing.draw_circle(point,2.2,INK,true,-1,true)
  if pulse and acquired and on_glass:
   var predicted:Vector3=local_basis*(a.pulse_mark()-flight.location)
   var lead:=glass_point(eye,predicted)
   if predicted.z<0 and FIELD.grow(-12).has_point(lead):
    ring(lead,4,0,TAU,INK)
    if lead.distance_to(contact)>18:stroke([contact.direction_to(lead)*14+contact,lead+lead.direction_to(contact)*6],INK,1.5)
    var offset:=Vector2(24,-27) if lead.x<740 else Vector2(-76,-27)
    if lead.y<130:offset.y=34
    stroke([lead+lead.direction_to(lead+offset)*7,lead+offset*0.75],INK,1.6)
    text_at(lead+offset+Vector2(0,5),"LEAD",INK,18)
  if present and not on_glass:text_at(Vector2(350,350),"OFF GLASS",TARGET,19)
 text_at(Vector2(60,381),status,INK,23)
