# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## A dedicated helm camera renders the atlas. All marks are projected from its 3D space.
const Symbols:=preload("res://scripts/bridge_symbols.gd")
const R:=preload("res://scripts/egregore_regions.gd")
const Field:=preload("res://scripts/atlas_field.gd")
const BASE:=Vector2(1152,648)
const MAP_SCALE:=R.MAP_SCALE
const INK:=Color("edece2")
const GOLD:=Color("ffc778")
const SEA:=Color("7ce3d0")
const DIM:=Color("acbfc9")
const PANEL:=Color("0b1927f4")
const BORDER:=Color("38505e")
const PREV:=Rect2(870,199,110,43)
const NEXT:=Rect2(991,199,115,43)
const PLUS:=Rect2(39,520,49,42)
const MINUS:=Rect2(94,520,49,42)
var region:=0
var focus:=0
var pins:Dictionary[int,Vector2]={}
var region_pins:Dictionary[int,Vector2]={}
var helm
var scene:=Field.new()
var camera:=Camera3D.new()
var yaw:=0.04
var elevation:=0.43
var distance:=117.0
var goal:=117.0
var pivot:=Vector3.ZERO
var down:Dictionary[int,Vector2]={}
var dragged:=false
# Edits belong to the chart until confirmed. Orbit and zoom never move a committed mark.
var editing:=false
var draft:=Vector3.ZERO
var survey_fix:=false
const LOWER:=Rect2(870,312,48,43)
const RAISE:=Rect2(1058,312,48,43)
var islands:Dictionary[int,MeshInstance3D]={}

func setup(owner_helm) -> void:
 helm=owner_helm
 set_anchors_and_offsets_preset(PRESET_FULL_RECT);mouse_filter=MOUSE_FILTER_IGNORE;hide()
 add_child(scene);scene.hide()
 add_child(camera);camera.cull_mask=Field.LAYER;camera.near=.0003;camera.far=320
 camera.fov=48
 var env:=Environment.new();env.background_mode=Environment.BG_SKY;env.sky=Sky.new()
 var sky_ink:=ShaderMaterial.new();sky_ink.shader=preload("res://shaders/atlas_sky.gdshader")
 env.sky.sky_material=sky_ink;camera.environment=env

func is_detail() -> bool:return helm.page=="Local"

func show_page(fresh:bool) -> void:
 if scene.get_child_count()==0:
  scene.ready_field()
  # Share the authored terrain meshes, including the shoreline and relief of each island.
  for id:int in helm.f.chart_islands:
   var model:=MeshInstance3D.new()
   model.mesh=helm.f.chart_islands[id][0];model.layers=Field.LAYER
   model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
   scene.add_child(model);islands[id]=model
   if R.CONTACTS[id].kind=="relic":
    for hoop in helm.f.trails[R.CONTACTS[id].site].rotors:
     scene.instance(model,hoop.mesh,null,hoop.position)
     model.get_child(-1).basis=hoop.basis
   for surface in helm.f.chart_islands[id].slice(1):
    scene.instance(model,surface,null,Vector3.ZERO)
 scene.show();show();camera.make_current()
 if is_detail() and not fresh:browse(helm.a,region)
 if fresh:
  browse(helm.a,helm.a.sector)
  yaw=.04;elevation=.43;distance=117;pivot=Vector3.ZERO
 goal=sector_distance() if is_detail() else 117.0
 update_view(0.0);queue_redraw()

func stow() -> void:
 if visible and camera.current and is_instance_valid(helm.pilot) and helm.pilot.seated:helm.pilot.pilot_camera.make_current()
 scene.hide();hide();down.clear();dragged=false;pins.clear();region_pins.clear()

func browse(a,sector:int) -> void:
 helm.cursor=0;editing=false;survey_fix=false
 region=posmod(sector,R.NAMES.size())
 var ids:Array[int]=a.chart_contacts(region)
 var current:int=a.target if region==a.sector else a.arrival_target
 focus=current if current in ids else ids[0]
 if is_detail():
  goal=sector_distance()
  var ap=helm.f.autopilot
  if ap.mark_sector==region:
   editing=true;draft=ap.mark;survey_fix=ap.survey_entry
 pins.clear();queue_redraw()

func step(a,by:int) -> void:
 if editing:
  change_height(by)
  return
 helm.cursor=0
 var ids:Array[int]=a.chart_contacts(region)
 focus=ids[posmod(ids.find(focus)+by,ids.size())];queue_redraw()

func edit(pos:Vector3) -> void:
 if not pos.is_finite():return
 if not editing:helm.cursor=0
 editing=true;survey_fix=false;draft=pos
 queue_redraw()

func change_height(by:int) -> void:
 edit(draft+Vector3.UP*by*25)

func discard() -> void:
 editing=false;survey_fix=false;helm.cursor=0
 queue_redraw()

func move_mark(move:Vector2,dt:float) -> void:
 # Project screen motion onto the sector's horizontal plane. Speed follows map scale.
 var start:Vector3=draft if editing else reference()-R.ORIGINS[region]
 var right:=Vector3(cos(yaw),0,-sin(yaw))
 var forward:=Vector3(sin(yaw),0,cos(yaw))
 var speed:=clampf(distance*.36/MAP_SCALE,32,18000)
 var pos:Vector3=start+(right*move.x+forward*move.y*(-1 if elevation<0 else 1))*speed*dt
 var cap:=sqrt(maxf(0,R.FLIGHT_RADIUS*R.FLIGHT_RADIUS-pos.y*pos.y))-.5
 var flat:=Vector2(pos.x,pos.z).limit_length(maxf(0,cap))
 edit(Vector3(flat.x,pos.y,flat.y))

func pick_position(p:Vector2) -> void:
 var height:float=draft.y if editing else reference().y-R.ORIGINS[region].y
 var at:=p*ui_scale()+ui_offset()
 var origin:=camera.project_ray_origin(at)
 var direction:=camera.project_ray_normal(at)
 var hit=Plane(Vector3.UP,R.CENTRES[region].y+height*MAP_SCALE).intersects_ray(origin,direction)
 if hit==null or absf(direction.y)<.015:
  helm.a.say("Tilt the atlas to place a waypoint");return
 var local:Vector3=(hit-R.CENTRES[region])/MAP_SCALE
 local.y=height
 if local.length()>R.FLIGHT_RADIUS:
  helm.a.say("Outside flight space");return
 edit(local)

func point(world:Vector3) -> Vector3:
 return R.atlas_position(region,world)

func marker(id:int) -> Vector3:return point(helm.a.position_of(id))

func reference() -> Vector3:
 return helm.f.location if region==helm.a.sector else R.ORIGINS[region]+helm.a.ENTRY_OFFSET

func sector_bounds() -> AABB:
 var bounds:=AABB(point(reference()),Vector3.ZERO)
 for id in helm.a.chart_contacts(region):bounds=bounds.expand(marker(id))
 return bounds

func sector_distance() -> float:return maxf(.32,sector_bounds().size.length()*1.48)

func zoom(change:float) -> void:
 var minimum:=.016
 if is_detail() and islands.has(focus):minimum=islands[focus].mesh.get_aabb().size.length()*MAP_SCALE*1.16
 goal=clampf(goal*exp(change),minimum,185)
 if not is_detail() and goal<22:
  helm.open("Local")
 elif is_detail() and goal>24:
  helm.open("Chart")

func rotate_by(delta:Vector2) -> void:
 yaw=wrapf(yaw+delta.x,-PI,PI)
 elevation=clampf(elevation+delta.y,-1.43,1.43)

func update_view(dt:float) -> void:
 var a=helm.a
 if not focus in a.chart_contacts(region):browse(a,region)
 var stick:Vector2=helm.pilot.sticks.look_stick()
 var keys:Vector2=helm.pilot.sticks.move_stick()
 if is_detail() and keys.length_squared()>.001 and dt>0:move_mark(keys,dt)
 rotate_by((stick if is_detail() else (stick+keys).limit_length())*dt*1.8)
 var triggers:=Input.get_axis("pilot_fire","pilot_thrust")
 if Input.is_physical_key_pressed(KEY_X):triggers=-1
 elif Input.is_physical_key_pressed(KEY_Z):triggers=1
 if absf(triggers)>.05:zoom(triggers*dt*1.75)
 var blend:=1-exp(-dt*9)
 distance=exp(lerpf(log(distance),log(goal),blend))
 var dest:Vector3=R.CENTRES[region]* (1.0-smoothstep(22,90,goal))
 if is_detail():
  var extent:=sector_bounds()
  var near_focus:=1.0-smoothstep(.23,.88,goal/sector_distance())
  var aim:=point(R.ORIGINS[region]+draft) if editing else marker(focus)
  dest=extent.get_center().lerp(aim,near_focus)
  if editing:
   var offset:=aim-dest
   dest=aim-offset.limit_length(distance*.26)
 pivot=pivot.lerp(dest,blend)
 var normal:=Vector3(sin(yaw)*cos(elevation),sin(elevation),cos(yaw)*cos(elevation))
 var right:=Vector3(cos(yaw),0,-sin(yaw))
 var look:=pivot+right*distance*.19
 camera.position=look+normal*distance;camera.look_at(look,Vector3.UP)
 camera.rotate_object_local(Vector3.BACK,.095)
 camera.near=clampf(distance*.0006,.00015,.09)
 scene.field.visible=not is_detail() or distance>21
 for id in islands:
  var model:=islands[id]
  model.visible=is_detail() and R.CONTACTS[id].sector==region and id in a.chart_contacts(region)
  if model.visible:
   model.position=marker(id)
   if R.CONTACTS[id].kind=="relic":model.position+=Vector3.UP*helm.f.GROUND_Y*MAP_SCALE
   elif R.CONTACTS[id].has("site"):model.position+=R.ISLAND_OFFSET*MAP_SCALE
   var extent_m:=model.mesh.get_aabb().size.x
   model.scale=Vector3.ONE*maxf(MAP_SCALE,minf(distance,.9)*.042/extent_m)
 queue_redraw()

func ui_scale() -> float:return minf(size.x/BASE.x,size.y/BASE.y)
func ui_offset() -> Vector2:return (size-BASE*ui_scale())*.5
func to_ui(p:Vector2) -> Vector2:return (p-ui_offset())/ui_scale()
func project(p:Vector3) -> Vector2:return to_ui(camera.unproject_position(p))

func label(at:Vector2,value:String,color:Color,px:int) -> void:
 draw_string(ThemeDB.fallback_font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

# Leave the same inset on either side of the contact card, including the
# longest generated place names and the current survey objective.
func contact_label(y:int,value:String,ink:Color,px:int)->void:
 var font:=ThemeDB.fallback_font
 while px>13 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>235.:px-=1
 draw_string(font,Vector2(870,y),value,HORIZONTAL_ALIGNMENT_LEFT,235.,px,ink)

const ACTION_SYMBOLS:={
 "Back":"back","Prev":"back","Next":"next","Explore cluster":"chart",
 "Plot route":"course","Set course":"course","Track contact":"radar",
 "Fly on autopilot":"auto","Disengage autopilot":"manual","Charge drive":"charge",
 "Set waypoint":"pin","Clear waypoint":"clear","Clear course":"clear",
 "Cancel charge":"clear","Back to contacts":"list"
}

func button(rect:Rect2,what:String,active:bool=false) -> void:
 draw_rect(rect,Color("263c47") if active else PANEL)
 draw_rect(rect,GOLD if active else BORDER,false,1.4)
 var centre:=rect.get_center()
 var font:=ThemeDB.fallback_font
 var symbol:String=ACTION_SYMBOLS.get(what,"")
 if symbol.is_empty():
  var w:=font.get_string_size(what,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x
  label(centre+Vector2(-w*.5,8),what,INK,24)
  return
 Symbols.draw(self,symbol,Vector2(rect.position.x+22,centre.y),23,GOLD if active else SEA)
 var width:=font.get_string_size(what,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x
 var px:=mini(19,floori(19*(rect.size.x-49)/maxf(1,width)))
 label(Vector2(rect.position.x+42,centre.y+px*.36),what,INK,px)

func line3(path:PackedVector3Array,ink:Color,width:float=1.3) -> void:
 var pts:=PackedVector2Array()
 for p in path:
  if camera.is_position_behind(p):
   if pts.size()>1:draw_polyline(pts,ink,width,true)
   pts.clear()
  else:pts.append(project(p))
 if pts.size()>1:draw_polyline(pts,ink,width,true)

# Offset overlapping pictograms only. Flight coordinates and trajectories stay at their anchors.
func pin_clear(p:Vector2,ship:Vector2) -> bool:
 if not Rect2(14,85,816,484).has_point(p) or p.distance_squared_to(ship)<26*26:return false
 for existing:Vector2 in pins.values():
  if p.distance_squared_to(existing)<27*27:return false
 return true

func pin_location(anchor:Vector2,ship:Vector2) -> Vector2:
 if pin_clear(anchor,ship):return anchor
 for radius in [34,64]:
  for i in 8:
   var candidate:Vector2=anchor+Vector2.LEFT.rotated(i*PI/4)*radius
   if pin_clear(candidate,ship):return candidate
 return anchor

func orbit_plot() -> void:
 var a=helm.a
 var bounds:=sector_bounds()
 var pivot_xz:=bounds.get_center()
 var radius:=maxf(.04,bounds.size.length()*.55)
 # Distance circles and vertical stems make the out-of-plane component visible at any bearing.
 for j in range(1,4):
  var circle:=PackedVector3Array()
  for k in 65:
   var angle:=TAU*k/64
   circle.append(Vector3(pivot_xz.x,R.CENTRES[region].y,pivot_xz.z)+Vector3(cos(angle),0,sin(angle))*radius*j/3.0)
  line3(circle,Color("344457"))
 var ship:=point(reference())
 var player:=Vector2.INF if camera.is_position_behind(ship) else project(ship)
 pins.clear()
 if not editing and R.clusters.links.has(focus) and R.CONTACTS[focus].sector==region:
  var group:Array=R.clusters.links[focus]
  for id:int in group.slice(1):line3([marker(group[0]),marker(id)],Color(SEA,.47),1.5)
 for id in a.chart_contacts(region):
  var item:Dictionary=a.CATALOG[id]
  var pos:=marker(id)
  if R.moving(item):
   var orbit:=PackedVector3Array()
   for vertex in a.trajectory(id,48):orbit.append(point(vertex))
   line3(orbit,Color("637b8c"))
  if camera.is_position_behind(pos):continue
  var p:=project(pos)
  if not Rect2(0,72,850,512).has_point(p):continue
  var icon_pos:=pin_location(p,player)
  pins[id]=icon_pos
  line3([pos,Vector3(pos.x,R.CENTRES[region].y,pos.z)],DIM)
  var color:Color=GOLD if id==focus and not editing else R.TINTS[region]
  if item.kind=="fauna":color=Color("bca2eb")
  if item.kind=="hostile":color=Color("ff9e91")
  if icon_pos!=p:draw_line(p,icon_pos,Color(color,.5),1.1,true)
  var key:String=Symbols.contact(item.kind)
  draw_circle(icon_pos,11,PANEL)
  Symbols.draw(self,key,icon_pos,21,color)
  if id==a.world.orbital.destination():
   draw_arc(icon_pos,15,0,TAU,32,GOLD,1.6,true)
   draw_circle(icon_pos+Vector2(11,-11),4,GOLD)
 if player.is_finite():
  var p:=player
  draw_arc(p,7,0,TAU,20,SEA,2,true)
  if region==a.sector:
   var tip:=project(ship-helm.f.attitude.z*MAP_SCALE)
   draw_line(p,p+p.direction_to(tip)*13,SEA,2,true)
  if not editing and pins.has(focus):draw_dashed_line(p,pins[focus],Color("c89f6f"),1.5,6,true)
 if editing:
  var fix:=point(R.ORIGINS[region]+draft)
  var ground:=Vector3(fix.x,R.CENTRES[region].y,fix.z)
  var ink:=SEA if helm.f.autopilot.problem(helm.f,region,draft)=="" else Color("ff9a92")
  line3([ship,fix],ink,1.8)
  line3([ground,fix],DIM,1.2)
  if not camera.is_position_behind(fix):
   var centre:=project(fix)
   draw_arc(centre,11,0,TAU,32,ink,2,true)
   for axis in [Vector2.RIGHT,Vector2.UP,Vector2.LEFT,Vector2.DOWN]:
    draw_line(centre+axis*6,centre+axis*17,ink,1.7,true)
   label(centre+Vector2(18,-13),"Survey entry" if survey_fix else "Waypoint",ink,17)
 elif pins.has(focus):
  var p:Vector2=pins[focus]
  draw_arc(p,14,0,TAU,30,GOLD,2,true)
  var name_text:String=a.CATALOG[focus].name
  var wide:=ThemeDB.fallback_font.get_string_size(name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
  var left:=clampf(p.x-wide*.5,10,830-wide)
  var y:=p.y-22 if p.y>113 else p.y+36
  draw_rect(Rect2(left-4,y-18,wide+8,23),PANEL)
  label(Vector2(left,y),name_text,INK,18)

func field_caption(at:Vector2,caption:String,ink:Color,px:int,offset:float) -> Rect2:
 var font:=ThemeDB.fallback_font
 var width:=font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
 var pos:=Vector2(clampf(at.x-width*.5,10,830-width),at.y+offset)
 # A continuous dark edge keeps names legible as bright arcs pass behind them.
 draw_string_outline(font,pos,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px,5,Color("071220ed"))
 label(pos,caption,ink,px)
 return Rect2(pos.x-4,pos.y-px,width+8,px+6)

func regional_plot() -> void:
 var a=helm.a
 var end:int=preview_destination()
 var path:=R.passage(a.sector,end)
 for i in R.NAMES.size():
  for j in range(i+1,R.NAMES.size()):
   if R.linked(i,j):line3([R.CENTRES[i],R.CENTRES[j]],Color("526572"),1.3)
 var active:int=a.sector
 for leg in path:
  line3([R.CENTRES[active],R.CENTRES[leg]],GOLD if reviewing_course() else DIM,2.4)
  active=leg

 region_pins.clear()
 var source:=project(Vector3.ZERO)
 var clear_source:=Rect2(88,138,666,435).has_point(source)
 var caption_area:=Rect2(source-Vector2(82,59),Vector2(164,30))
 for i in R.NAMES.size():
  var pos:Vector3=R.CENTRES[i]
  if camera.is_position_behind(pos):continue
  var p:=project(pos)
  region_pins[i]=p
  draw_circle(p,5,R.TINTS[i])
  draw_arc(p,14 if i==region else 9,0,TAU,32,GOLD if i==region else R.TINTS[i],2,true)
  if not Rect2(0,69,846,518).has_point(p):continue
  var tag:=field_caption(p,R.NAMES[i],INK,19,37. if p.y<546. else -22.)
  if tag.intersects(caption_area) or caption_area.grow(16.).has_point(p):clear_source=false
 if clear_source:field_caption(source,"Cradle of Worlds",GOLD,17,-36.)

func preview_destination() -> int:
 var a=helm.a
 return a.CATALOG[a.arrival_target].sector if region==a.sector and a.route>=0 else region

func reviewing_course() -> bool:
 var a=helm.a
 return a.route>=0 and preview_destination()==a.CATALOG[a.arrival_target].sector

func controls() -> Array[String]:
 var a=helm.a
 if is_detail():
  if editing:
   var point_actions:Array[String]=[]
   var ap=helm.f.autopilot
   var same:bool=region==ap.mark_sector and draft==ap.mark and survey_fix==ap.survey_entry
   if not same:point_actions.append("Set waypoint")
   if helm.f.mode==helm.f.Mode.FLYING:
    point_actions.append("Disengage autopilot" if same and ap.active() else "Fly on autopilot")
   if same:point_actions.append("Clear waypoint")
   point_actions.append("Back to contacts")
   return point_actions
  var flyable:bool=a.CATALOG[focus].has("site") or a.CATALOG[focus].has("drift")
  var actions:Array[String]=["Plot route" if region!=a.sector else ("Set course" if flyable else "Track contact")]
  if helm.f.mode==helm.f.Mode.FLYING and flyable:
   actions.append("Disengage autopilot" if helm.f.autopilot.active() else "Fly on autopilot")
  return actions
 var options:Array[String]=["Explore cluster"]
 if reviewing_course():options.append("Clear course")
 elif region!=a.sector:options.append("Plot route")
 if reviewing_course():options.append("Cancel charge" if a.charge>0 else "Charge drive")
 if helm.f.mode==helm.f.Mode.FLYING and (region!=a.sector or reviewing_course() or helm.f.autopilot.active()):
  options.append("Disengage autopilot" if helm.f.autopilot.active() else "Fly on autopilot")
 return options

func act(index:int) -> void:
 var a=helm.a
 if is_detail():
  if editing:
   var options:=controls()
   if index<0 or index>=options.size():return
   match options[index]:
    "Back to contacts":discard()
    "Clear waypoint":
     a.clear_course()
     if helm.f.autopilot.mark_sector<0:discard()
    "Disengage autopilot":helm.f.autopilot.manual(helm.f)
    _:
     if helm.f.autopilot.set_mark(helm.f,region,draft,survey_fix,options[index]=="Fly on autopilot"):helm.open("")
   return
  if index==0:helm.commit_waypoint()
  elif index==1 and controls().size()>1:
   if helm.f.autopilot.active():helm.f.autopilot.manual(helm.f)
   elif helm.f.autopilot.engage(helm.f,focus):helm.open("")
  return
 var options:=controls()
 if index<0 or index>=options.size():return
 match options[index]:
  "Explore cluster":helm.open("Local")
  "Clear course":a.clear_course()
  "Charge drive","Cancel charge":a.jump()
  "Plot route":a.plot(R.GATE_CONTACT[region])
  "Disengage autopilot":helm.f.autopilot.manual(helm.f)
  "Fly on autopilot":
   var goal:int=a.arrival_target if reviewing_course() else R.GATE_CONTACT[region]
   if helm.f.autopilot.mark_sector==region or (reviewing_course() and helm.f.autopilot.mark_sector>=0):
    if helm.f.autopilot.resume(helm.f):helm.open("");return
   elif helm.f.autopilot.engage(helm.f,goal):helm.open("");return
 helm.cursor=clampi(helm.cursor,0,controls().size()-1)

func row(i:int) -> Rect2:return Rect2(870,383+i*50,236,45)

func _draw() -> void:
 if not visible or helm==null:return
 draw_set_transform(ui_offset(),0,Vector2.ONE*ui_scale())
 if is_detail():orbit_plot()
 else:regional_plot()
 draw_rect(Rect2(0,0,BASE.x,69),PANEL)
 Symbols.draw(self,"chart",Vector2(43,35),32,SEA)
 label(Vector2(73,46),"Egregore atlas",INK,34)
 label(Vector2(331,44),R.NAMES[region] if is_detail() else "Regional field",SEA,20)
 button(Rect2(1004,14,114,41),"Back")
 draw_rect(Rect2(846,91,283,493 if controls().size()>3 else 469),PANEL)
 draw_rect(Rect2(846,91,283,3),R.TINTS[region])
 label(Vector2(870,131),R.NAMES[region],INK,28)
 label(Vector2(870,164),"CURRENT CLUSTER" if region==helm.a.sector else "ENERGY CLUSTER",R.TINTS[region],16)
 if is_detail() and editing:
  label(Vector2(870,206),"SECTOR COORDINATES",DIM,15)
  label(Vector2(870,230),"X %+.0f   Z %+.0f"%[draft.x,draft.z],INK,17)
 else:button(PREV,"Prev");button(NEXT,"Next")
 var a=helm.a
 if is_detail() and editing:
  var issue:String=helm.f.autopilot.problem(helm.f,region,draft)
  Symbols.draw(self,"scan" if survey_fix else "pin",Vector2(881,267),25,SEA)
  label(Vector2(905,276),"Survey entry" if survey_fix else "Waypoint",INK,23)
  var metres:=reference().distance_to(R.ORIGINS[region]+draft)
  Symbols.draw(self,"clock",Vector2(880,294),19,SEA)
  label(Vector2(898,300),R.range_text(metres)+"   ·   "+R.cruise_time(metres)+" cruise",SEA,16)
  button(LOWER,"−");button(RAISE,"+")
  label(Vector2(927,340),"Alt %+.0f m"%draft.y,INK,16)
  if issue!="":label(Vector2(870,375),issue,Color("ffaaa2"),15)
 elif is_detail():
  var item:Dictionary=a.CATALOG[focus]
  contact_label(280,item.name,INK,23)
  var kind:String=str(item.get("role",item.kind)).to_upper()
  if item.kind=="belt":kind="BELT   /   %d ASTEROIDS"%item.plan.rocks.size()
  if item.kind=="wreck":kind="WRECK   /   %d DECKS   /   %d ROOMS"%[item.plan.decks,item.plan.rooms.size()]
  if item.kind=="island":kind="ISLAND  /  "+("OPEN PAD" if item.has("site") else "FLYBY")
  if item.kind=="relic":kind="RELIC  /  %d DECKS  /  OPEN PAD"%item.decks
  if R.Relics.is_ark(item):kind="RUINS  /  %d TIERS  /  OPEN PAD"%item.decks
  if item.has("cluster"):kind=str(R.CONTACTS[item.cluster[0]].name)+"  ·  Open pad"
  if helm.f.climates.has(focus):
   kind=helm.f.climates[focus].title(a.orbit_time)
   if item.get("site",-1)==12:kind="PvE  ·  "+kind
  contact_label(305,kind,SEA,16)
  var m:=reference().distance_to(a.position_of(focus))
  label(Vector2(870,337),R.range_text(m)+"   ·   "+R.cruise_time(m)+" cruise",INK,19)
  var survey=a.world.survey
  if survey.active==focus or survey.reports.has(str(focus)):
   var y:=389+50*controls().size()
   survey.draw_grid(self,Rect2(870,y,64,64),focus,helm.f.location,-helm.f.attitude.z)
   label(Vector2(949,y+26),"N ↑",INK,16)
   label(Vector2(949,y+52),"Survey chart",SEA,17)
  if a.world.districts.has(focus) and focus!=a.world.orbital.destination():
   var d:Dictionary=a.world.districts[focus]
   var report:String=helm.f.traffic.port_summary(focus) if region==a.sector else ""
   contact_label(362,report if report!="" else d.tier+"   ·   "+d.title,GOLD,16)
  elif region!=a.sector:label(Vector2(870,362),"From jump entry",DIM,16)
  elif focus==a.world.orbital.destination():
   contact_label(362,("Deliver" if a.world.orbital.ready() else "Spacewalk")+"   ·   "+a.world.orbital.job.title,GOLD,16)
  elif item.has("drift"):contact_label(362,"Spacewalk   ·   "+item.plan.seams,DIM,16)
  elif R.Relics.is_ark(item) or item.has("cluster"):contact_label(362,helm.f.trails[item.site].title,DIM,16)
  elif item.kind=="relic":label(Vector2(870,362),"Circuit  %d / %d    ·    Open pad" % [helm.f.trails[item.site].power,helm.f.trails[item.site].circuit.size()],DIM,16)
  elif item.has("site"):
   var status:String=helm.f.traffic.port_summary(focus)
   if status!="":label(Vector2(870,362),status,DIM,16)
 else:
  var dest:=preview_destination()
  var path:=R.passage(a.sector,dest)
  var summary:="Tank  %d / 100"%floori(a.fuel)
  if not path.is_empty():
   summary="%d jumps  ·  %d fuel"%[path.size(),path.size()*int(a.JUMP_COST)]
   if path.size()==1:summary="1 jump  ·  %d fuel"%int(a.JUMP_COST)
  label(Vector2(870,282),summary,INK,22)
  if path.size()>0:
   label(Vector2(870,315),"Next   "+R.NAMES[path[0]],GOLD,17)
   label(Vector2(870,342),"Next leg  %d   /   tank  %d"%[int(a.JUMP_COST),floori(a.fuel)],DIM,17)
  else:label(Vector2(870,315),"Choose a local destination",DIM,17)
 if not is_detail() and a.route>=0:
  var issues:PackedStringArray=a.drive_blockers("jump")
  var message:String="Shift ready" if issues.is_empty() else issues[0]
  if a.charge>0:message="Charging %d%%"%roundi(a.charge/3*100)
  if a.transit>0:message="In transit"
  label(Vector2(870,370),message,GOLD,16)
 var actions:=controls()
 for i in actions.size():button(row(i),actions[i],helm.cursor==i)
 button(PLUS,"+");button(MINUS,"−")
 draw_rect(Rect2(0,589,1152,59),PANEL)
 var pad:bool=helm.prompts!=null and helm.prompts.gamepad
 var hints:="RS  Orbit     LT / RT  Zoom     LB / RB  Cluster" if pad else "Drag  Orbit     Scroll  Zoom     [ / ]  Cluster"
 if is_detail():
  hints=("LS  Mark    RS  Orbit    LT / RT  Zoom" if pad else "Click  Mark    Drag  Orbit    Scroll  Zoom")
  hints+=("    ← →  Height" if editing else "    ← →  Contact")
  hints+=("    LB / RB  Region" if pad else "    [ / ]  Region")
 if pad:
  hints=hints.replace("LT / RT",helm.prompts.glyph("category_pair")).replace("LB / RB",helm.prompts.glyph("tab_pair"))
 hints+="     ↑ ↓  Action" if controls().size()>1 else ""
 var confirm:String="East" if pad and helm.prompts.family=="generic" else helm.shortcut("land")
 hints+="     "+confirm+"  Confirm"
 var font_width:=ThemeDB.fallback_font.get_string_size(hints,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x
 label(Vector2(32,626),hints,DIM,mini(19,floori(19*1080/maxf(1,font_width))))
 if a.reply_time>0 and a.reply!="":label(Vector2(162,547),a.reply,GOLD,17)

func tap(p:Vector2) -> void:
 if Rect2(1004,14,114,41).has_point(p):
  if is_detail() and editing:discard()
  else:helm.open("Chart" if is_detail() else "")
  return
 if is_detail() and editing:
  if LOWER.has_point(p):change_height(-1);return
  if RAISE.has_point(p):change_height(1);return
 if PLUS.has_point(p):zoom(-.48);return
 if MINUS.has_point(p):zoom(.48);return
 if not (is_detail() and editing) and (PREV.has_point(p) or NEXT.has_point(p)):
  var direction:=-1 if PREV.has_point(p) else 1
  if is_detail():step(helm.a,direction)
  else:browse(helm.a,region+direction)
  return
 for i in controls().size():
  if row(i).has_point(p):helm.cursor=i;act(i);return
 if p.x>844 or p.y<71 or p.y>584:return
 var marks:=pins if is_detail() else region_pins
 var closest:=-1;var best:=24.0
 for i in marks:
  var gap:=p.distance_to(marks[i])
  if gap<best:best=gap;closest=i
 if closest>=0:
  if is_detail():discard();focus=closest
  else:browse(helm.a,closest);helm.open("Local")
 elif is_detail():pick_position(p)

func pointer(e:InputEvent) -> bool:
 if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
  zoom(-.19 if e.button_index==MOUSE_BUTTON_WHEEL_UP else .19);return true
 var index:=-1
 if e is InputEventScreenTouch or e is InputEventScreenDrag:index=e.index
 if e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT):
  var p:=to_ui(e.position)
  if e.pressed:
   if down.is_empty():dragged=false
   else:dragged=true
   down[index]=p
  elif down.has(index):
   down.erase(index)
   if not dragged:tap(p)
  return true
 if (e is InputEventScreenDrag or e is InputEventMouseMotion) and down.has(index):
  var p:=to_ui(e.position);var prior:Vector2=down[index]
  if down.size()>=2:
   for other in down:
    if other!=index:
     var old:=prior.distance_to(down[other]);var span:=p.distance_to(down[other])
     if minf(old,span)>3:zoom(log(old/span))
     break
  elif dragged or p.distance_to(prior)>3:rotate_by((p-prior)*.007)
  else:return true
  dragged=true;down[index]=p;return true
 return false
