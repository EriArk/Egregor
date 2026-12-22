# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## A dedicated helm camera renders the atlas. All marks are projected from its 3D space.
const Symbols:=preload("res://scripts/bridge_symbols.gd")
const R:=preload("res://scripts/egregore_regions.gd")
const Field:=preload("res://scripts/atlas_field.gd")
const Card:=preload("atlas_card.gd")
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
const OVERVIEW:=1700.
const VICINITY:=156.
const PLOT:=Rect2(14,78,816,495)
const MAP_TAB:=Rect2(312,14,119,41)
const PLACES_TAB:=Rect2(439,14,146,41)
var directory:=preload("res://scripts/atlas_places.gd").new()
var places:=false
var ticket:=preload("passage_card.gd").new()
var archive:=preload("beacon_desk.gd").new()
const Sounding:=preload("atlas_sounding.gd")
var sounding:Sounding
const ALL:=Rect2(653,14,152,41)
const HOME:=Rect2(817,14,154,41)
# Cartographic inspection never changes the jump target or the active chart
# contact. Only regions bound to the flight network can enter the Local page.
var remote:=-1
var pointer_pos:=Vector2.INF
var candidate:=-1
var region:=0
var focus:=0
var pins:Dictionary[int,Vector2]={}
var region_pins:Dictionary[int,Vector2]={}
var helm
var scene:=Field.new()
var camera:=Camera3D.new()
var yaw:=0.04
var elevation:=.57
var distance:=OVERVIEW
var goal:=OVERVIEW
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
 add_child(camera);camera.cull_mask=Field.LAYER;camera.near=.0003;camera.far=4200
 camera.fov=48
 var env:=Environment.new();env.background_mode=Environment.BG_SKY;env.sky=Sky.new()
 var sky_ink:=ShaderMaterial.new();sky_ink.shader=preload("res://shaders/atlas_sky.gdshader")
 env.sky.sky_material=sky_ink;camera.environment=env

func is_detail() -> bool:return helm.page=="Local"

func start_sounding() -> void:
 if remote<0 or sounding or scene.catalog.ports.has(remote):return
 reset_pointer()
 sounding=Sounding.new()
 sounding.open(self)
 queue_redraw()

func end_sounding() -> void:
 if not sounding:return
 sounding.close(self)
 sounding=null
 update_view(0.)

func show_places(value:bool) -> void:
 places=value
 reset_pointer()
 down.clear();dragged=false
 scene.visible=not places
 if places:directory.enter(self)
 else:directory.search.close(self)
 queue_redraw()

func show_page(fresh:bool) -> void:
 directory.search.close(self)
 ticket.active=false
 archive.active=false
 end_sounding()
 places=false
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
 reset_pointer()
 remote=-1
 if is_detail() and not fresh:browse(helm.a,region)
 if fresh:
  browse(helm.a,helm.a.sector)
  if helm.f.expedition.region>=0:remote=helm.f.expedition.region
  yaw=.04;elevation=.57;distance=OVERVIEW;pivot=Vector3.ZERO
 goal=sector_distance() if is_detail() else (OVERVIEW if fresh else VICINITY)
 update_view(0.0);queue_redraw()

func stow() -> void:
 directory.search.close(self)
 ticket.active=false
 archive.active=false
 end_sounding()
 places=false
 if visible and camera.current and is_instance_valid(helm.pilot) and helm.pilot.seated:helm.pilot.pilot_camera.make_current()
 scene.hide();hide();down.clear();dragged=false;pins.clear();region_pins.clear()

func reset_pointer() -> void:
 pointer_pos=Vector2.INF;candidate=-1

func browse(a,sector:int) -> void:
 end_sounding()
 reset_pointer()
 remote=-1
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
 else:goal=VICINITY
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

func overview() -> void:
 browse(helm.a,helm.a.sector)
 goal=OVERVIEW

func reset_zoom() -> void:
 if goal<OVERVIEW*.85 or remote>=0:overview()
 else:browse(helm.a,helm.a.sector)

func inspect(id:int) -> void:
 end_sounding()
 if id<0 or id>=scene.catalog.positions.size():return
 var prior:=goal
 reset_pointer()
 if scene.catalog.ports.has(id):
  browse(helm.a,scene.catalog.ports[id])
 else:
  remote=id;helm.cursor=0
 goal=clampf(prior,55.,VICINITY)
 queue_redraw()

func nearest(p:Vector2,radius:float) -> int:
 if not PLOT.has_point(p):return -1
 # Project only on pointer input. The GPU draws the catalog in one batch.
 var best:=radius*radius
 var hit:=-1
 var world:=camera.global_transform.affine_inverse()
 var pixels:=camera.get_camera_projection().y.y*size.y*.5/ui_scale()
 var offset:=to_ui(size*.5)-p
 var points:=scene.catalog.positions
 var near:=-camera.near
 for i in points.size():
  var v:Vector3=world*points[i]
  if v.z>=near:continue
  var d:=(offset+Vector2(-v.x,v.y)*(pixels/v.z)).length_squared()
  if d<best:
   best=d
   hit=i
 return hit

func aim(move:Vector2,dt:float) -> void:
 if not pointer_pos.is_finite():pointer_pos=PLOT.get_center()
 pointer_pos=(pointer_pos+move*dt*405.).clamp(PLOT.position,PLOT.end-Vector2.ONE)
 candidate=nearest(pointer_pos,26.)
 helm.cursor=0

func zoom(change:float) -> void:
 if sounding:sounding.zoom(change);return
 if change<0 and candidate>=0:
  inspect(candidate);return
 reset_pointer()
 var minimum:=.016 if is_detail() else (55. if remote>=0 else 1.)
 if is_detail() and islands.has(focus):minimum=islands[focus].mesh.get_aabb().size.length()*MAP_SCALE*1.16
 goal=clampf(goal*exp(change),minimum,OVERVIEW*1.30)
 if not is_detail() and goal<22:
  helm.open("Local")
 elif is_detail() and goal>24:
  helm.open("Chart")

func rotate_by(delta:Vector2) -> void:
 if sounding:sounding.rotate_by(delta);return
 reset_pointer()
 yaw=wrapf(yaw+delta.x,-PI,PI)
 elevation=clampf(elevation+delta.y,-1.43,1.43)

func update_view(dt:float) -> void:
 if ticket.active:ticket.update(self,dt);return
 if archive.active:queue_redraw();return
 if places:
  directory.tick(self,dt)
  queue_redraw()
  return
 if sounding:
  sounding.update(self,dt)
  return
 var a=helm.a
 if not focus in a.chart_contacts(region):browse(a,region)
 var stick:Vector2=helm.pilot.sticks.look_stick()
 var keys:Vector2=helm.pilot.sticks.move_stick()
 if not is_detail():
  # Preserve keyboard orbit with or without a physical pad attached. The
  # left analog stick can now point at a specific region independently.
  var keyboard:=Input.get_vector("walk_key_left","walk_key_right","walk_key_forward","walk_key_back")
  if not keyboard.is_zero_approx():
   stick=(stick+keyboard).limit_length()
   keys=Vector2.ZERO
 if keys.length_squared()>.001 and dt>0:
  if is_detail():move_mark(keys,dt)
  else:aim(keys,dt)
 if stick.length_squared()>.001:
  rotate_by(stick*dt*1.8)
 var triggers:=Input.get_axis("pilot_fire","pilot_thrust")
 if Input.is_physical_key_pressed(KEY_X):triggers=-1
 elif Input.is_physical_key_pressed(KEY_Z):triggers=1
 if absf(triggers)>.05:zoom(triggers*dt*1.75)
 var blend:=1.-exp(-dt*9.)
 # Looking down onto the field makes it taller. Fit the poles at the full
 # overview without altering the scale of a close-up as the pilot orbits.
 var framing:=1.+.28*smoothstep(.55,1.29,absf(elevation))*smoothstep(1050.,OVERVIEW,goal)
 var previous:=distance
 distance=exp(lerpf(log(distance),log(goal*framing),blend))
 var target:Vector3=scene.catalog.positions[remote] if remote>=0 else R.CENTRES[region]
 var dest:=target*(1.-smoothstep(370.,OVERVIEW,goal))
 if is_detail():
  var extent:=sector_bounds()
  var near_focus:=1.0-smoothstep(.23,.88,goal/sector_distance())
  var aim:=point(R.ORIGINS[region]+draft) if editing else marker(focus)
  dest=extent.get_center().lerp(aim,near_focus)
  if editing:
   var offset:=aim-dest
   dest=aim-offset.limit_length(distance*.26)
 # Keep the aim inside the viewport while zooming by several orders of
 # magnitude from the entire ring to an island or a remote concentration.
 pivot=dest+(pivot-dest).limit_length(distance*.38)*(1.-blend) if dt>0. else pivot
 var normal:=Vector3(sin(yaw)*cos(elevation),sin(elevation),cos(yaw)*cos(elevation))
 var right:=Vector3(cos(yaw),0,-sin(yaw))
 var look:=pivot+right*distance*.19
 camera.position=look+normal*distance;camera.look_at(look,Vector3.UP)
 camera.rotate_object_local(Vector3.BACK,.095)
 camera.near=clampf(distance*.0006,.00015,.9)
 camera.far=4200. if not is_detail() or distance>21. else 64.
 if pointer_pos.is_finite() and not is_equal_approx(previous,distance):
  candidate=nearest(pointer_pos,26.)
 scene.field.visible=not is_detail() or distance>21
 if scene.field.visible:scene.set_zoom(distance)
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
 "Flight plan":"course","Resume trip":"course","Fuel stop":"fuel",
 "Launch & fly":"launch","Fly to region":"course","Return to network":"back","Target signal":"pin",
 "Beacons":"radio","Scan beacon":"scan","Open fragment":"chart","Show region":"pin",
 "Recording":"listen","Field notes":"list","Match echo":"scan",
 "Ride lightstream":"course","Fly to beacon":"auto","Plot to beacon":"course",
 "Map":"chart","Places":"list","Show on map":"pin",
 "On map":"pin","Shuttles":"ship",
 "Region signals":"scan","Region map":"chart","All signals":"radar","Inspect shape":"scan",
 "Overview":"globe","My ship":"ship","Inspect":"scan",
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
 var font:=Card.font()
 var caption:=Card.L.t(what,"passage") if what in ["Flight plan","Resume trip","Fuel stop"] else Card.t(what)
 var symbol:String=ACTION_SYMBOLS.get(what,"")
 if symbol.is_empty():
  Card.label(self,Vector2(rect.position.x+4,centre.y+8),caption,INK,24,rect.size.x-8,HORIZONTAL_ALIGNMENT_CENTER)
  return
 Symbols.draw(self,symbol,Vector2(rect.position.x+22,centre.y),23,GOLD if active else SEA)
 var width:=font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x
 var px:=mini(19,floori(19*(rect.size.x-49)/maxf(1,width)))
 Card.label(self,Vector2(rect.position.x+42,centre.y+px*.36),caption,INK,px,rect.size.x-49)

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

# Keep the consignment visible even after a manual diversion.
func freight_goal() -> Dictionary:
 var feed=helm.radio.feed
 if not feed or not is_instance_valid(feed.ship) or feed.ship.crew.bridge.guest:return {}
 var freight=feed.ship.computer.freight
 var lot:Dictionary=freight.manifest()
 if lot.is_empty():return {}
 return {"id":freight.destination(lot),"verb":"Unload" if lot.stage==2 else "Collect","cargo":lot.cargo}

func orbit_plot(freight:Dictionary={}) -> void:
 var a=helm.a
 # Only the selected moving contact needs an orbital trail.
 var ship:=point(reference())
 var player:=Vector2.INF if camera.is_position_behind(ship) else project(ship)
 pins.clear()
 if not editing and R.clusters.links.has(focus):
  var parent:int=R.clusters.links[focus][0]
  if parent!=focus:line3([marker(parent),marker(focus)],Color(SEA,.47),1.5)
 for id in a.chart_contacts(region):
  var item:Dictionary=a.CATALOG[id]
  var pos:=marker(id)
  if R.moving(item) and id==focus and not editing:
   var orbit:=PackedVector3Array()
   for vertex in a.trajectory(id,48):orbit.append(point(vertex))
   line3(orbit,Color("637b8c"))
  if camera.is_position_behind(pos):continue
  var p:=project(pos)
  if not Rect2(0,72,850,512).has_point(p):continue
  var icon_pos:=pin_location(p,player)
  pins[id]=icon_pos
  if id==focus and not editing:line3([pos,Vector3(pos.x,R.CENTRES[region].y,pos.z)],DIM)
  var color:Color=GOLD if id==focus and not editing else R.TINTS[region]
  if item.kind=="fauna":color=Color("bca2eb")
  if item.kind=="hostile":color=Color("ff9e91")
  if icon_pos!=p:draw_line(p,icon_pos,Color(color,.5),1.1,true)
  var key:String=Symbols.contact(item.kind)
  draw_circle(icon_pos,11,PANEL)
  Symbols.draw(self,key,icon_pos,21,color)
  if id==a.world.orbital.destination() or id==freight.get("id",-1):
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
 # Outline the glyphs only so the nearby field stays visible.
 draw_string_outline(font,pos,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px,5,Color("071220ed"))
 label(pos,caption,ink,px)
 return Rect2(pos.x-4,pos.y-px,width+8,px+6)

func marker_ring(pos:Vector2,r:float,ink:Color) -> void:
 draw_arc(pos,r,0,TAU,36,Color("09101ac8"),4,true)
 draw_arc(pos,r,0,TAU,36,ink,1.7,true)

func caption_fits(box:Rect2,taken:Array[Rect2],legs:Array[Vector2]) -> bool:
 if box.position.y<75. or box.end.y>580.:return false
 for other in taken:
  if other.intersects(box):return false
 var corners:=[box.position,Vector2(box.end.x,box.position.y),box.end,Vector2(box.position.x,box.end.y)]
 for i in range(1,legs.size()):
  for j in 4:
   if Geometry2D.segment_intersects_segment(legs[i-1],legs[i],corners[j],corners[(j+1)%4])!=null:return false
 return true

func is_fragment(id:int)->bool:
 return id==R.Optical.FRAGMENT and helm.a.world.lumi

func catalogue_title(id:int)->String:
 return R.Optical.TITLE if is_fragment(id) else scene.catalog.title(id)

func regional_plot() -> void:
 var a=helm.a
 region_pins.clear()
 if pointer_pos.is_finite():
  if candidate>=0:
   var at:=project(scene.catalog.positions[candidate])
   marker_ring(at,8.,GOLD)
   field_caption(at,catalogue_title(candidate),GOLD,16,-19. if at.y>112 else 32.)
  for dir in [Vector2.UP,Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT]:
   draw_line(pointer_pos+dir*4.,pointer_pos+dir*12.,INK,1.5,true)
  if candidate>=0:return
 var far:=distance>410.
 var legs:Array[Vector2]=[]
 # Only show the selected course. Inspection leaves the plotted route intact.
 var trip=helm.f.expedition
 if trip.away() or remote>=0:
  var start:Vector3=trip.eye(helm.f)
  var goal_pos:Vector3=scene.catalog.positions[remote] if remote>=0 else R.atlas_position(a.sector,helm.f.location)
  if trip.moving():goal_pos=trip.destination(helm.f)
  if not camera.is_position_behind(start):
   var p:=project(start)
   if PLOT.has_point(p):marker_ring(p,5.,SEA)
   if not camera.is_position_behind(goal_pos):
    var end:=project(goal_pos)
    if PLOT.has_point(p) and PLOT.has_point(end) and p.distance_to(end)>22:
     draw_line(p,end,Color(SEA,.48),1.5,true)
     var steps:int=trip.legs(start,goal_pos)
     for i in range(1,steps):draw_circle(p.lerp(end,float(i)/steps),2.,SEA)
 elif remote<0 and not far:
  var path:=R.passage(a.sector,preview_destination())
  if not path.is_empty():
   path.push_front(a.sector)
   for leg in path:
    if camera.is_position_behind(R.CENTRES[leg]):legs.clear();break
    legs.append(project(R.CENTRES[leg]))
   if legs.size()>1:draw_polyline(legs,GOLD if reviewing_course() else Color(SEA,.6),1.9,true)
 var taken:Array[Rect2]=[PLUS,MINUS,Rect2(644,520,180,50)]
 if distance>395.:taken.append(Rect2(25,86,218,97))
 var main:=remote if remote>=0 else region
 var ids:Array[int]=[main]
 if a.world.lumi and main!=R.Optical.FRAGMENT:ids.append(R.Optical.FRAGMENT)
 for relay in archive.Lore.FILES:
  if relay.id!=main and archive.Lore.stage(a,relay)>0:ids.append(relay.id)
 if not far:
  for id:int in scene.catalog.ports:
   if id!=main:ids.append(id)
 var anchors:Dictionary[int,Vector2]={}
 for id:int in ids:
  var pos:=scene.catalog.positions[id]
  if camera.is_position_behind(pos):continue
  var p:=project(pos)
  if not PLOT.has_point(p):continue
  var ink:Color=scene.catalog.colour(id)
  var relay:=archive.Lore.lookup(a,id)
  if not relay.is_empty():ink=archive.Lore.tint(archive.Lore.stage(a,relay))
  if is_fragment(id):ink=GOLD
  if scene.catalog.ports.has(id) or is_fragment(id):region_pins[id]=p
  var radius:float=(10. if far else 13.) if id==main else 7.
  marker_ring(p,radius,ink)
  if id==main:draw_circle(p,2.7,ink,true,-1.,true)
  anchors[id]=p
  taken.append(Rect2(p-Vector2.ONE*radius,Vector2.ONE*2.*radius))
 if not camera.is_position_behind(Vector3.ZERO):
  var core:=project(Vector3.ZERO)
  if PLOT.has_point(core) and distance>70.:
   anchors[-1]=core
   var r:=clampf(2200./distance,5.,70.)
   taken.append(Rect2(core-Vector2.ONE*r,Vector2.ONE*2.*r))
 # Prioritise the selected place and let less important names drop out
 # where neither side of the marker leaves enough space at this angle.
 for id:int in anchors:
  var p:=anchors[id]
  var title:="Cradle of Worlds" if id<0 else catalogue_title(id)
  var px:=18 if id==main else 16
  var color:=GOLD if id<0 else (INK if id==main else DIM)
  var width:=ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
  for y in ([-34.,47.] if id<0 else [37.,-23.]):
   var tag:=Rect2(clampf(p.x-width*.5,10.,830.-width),p.y+y-px,width,px+6.)
   if not caption_fits(tag.grow(2.),taken,legs):continue
   taken.append(field_caption(p,title,color,px,y).grow(3.))
   break

func draw_scale() -> void:
 # A jump span in the plane through the focus, using the actual camera FOV.
 if distance<22.:return
 var unit:=R.JUMP_RANGE*camera.get_camera_projection().y.y*size.y*.5/(distance*ui_scale())
 var step:=1.
 for factor in [10.,5.,2.,1.,.5,.25,.1,.05]:
  if unit*factor<=155.:
   step=factor
   break
 var length:=unit*step
 var start:=Vector2(810.-length,556.)
 draw_polyline([start+Vector2.UP*5,start,start+Vector2.RIGHT*length,start+Vector2(length,-5)],DIM,1.3,true)
 var text:="1 jump range" if step==1. else "%s× jump range"%String.num(step,2)
 var w:=ThemeDB.fallback_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
 draw_string_outline(ThemeDB.fallback_font,Vector2(810.-w,544),text,HORIZONTAL_ALIGNMENT_LEFT,-1,15,4,PANEL)
 label(Vector2(810.-w,544),text,DIM,15)

func fuel_line(y:int,need:int,port:=-1) -> void:
 var a=helm.a
 var reserve:bool=need>a.fuel and helm.f.autopilot.service_port(helm.f,port)
 var warning:bool=need>a.fuel and not reserve
 var message:="Fuel stop" if need>a.TANK else ("Refuel" if warning else "Autopilot")
 var shade:=Color("ffaaa2") if warning else SEA
 Symbols.draw(self,"fuel",Vector2(879,y-5),16,shade)
 draw_string(ThemeDB.fallback_font,Vector2(895,y),"Thrusters only · 0 fuel" if reserve else "%s · %d / %d fuel"%[message,floori(a.fuel),need],HORIZONTAL_ALIGNMENT_LEFT,213,14,shade)

func preview_destination() -> int:
 var a=helm.a
 return a.CATALOG[a.arrival_target].sector if region==a.sector and a.route>=0 else region

func reviewing_course() -> bool:
 var a=helm.a
 return a.route>=0 and preview_destination()==a.CATALOG[a.arrival_target].sector

func my_ship() -> void:
 var trip=helm.f.expedition
 if trip.region>=0:inspect(trip.region)
 else:browse(helm.a,helm.a.sector)

func travel_label()->String:
 return "Launch & fly" if helm.f.mode==helm.f.Mode.BERTH else "Fly to region"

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
  var flyable:bool=a.CATALOG[focus].has("site") or a.CATALOG[focus].has("drift") or a.CATALOG[focus].has("stand_off")
  var actions:Array[String]=["Plot route" if region!=a.sector else ("Set course" if flyable else "Track contact")]
  if helm.f.mode==helm.f.Mode.FLYING and flyable:
   actions.append("Disengage autopilot" if helm.f.autopilot.active() else "Fly on autopilot")
  if focus in R.BERTH_CONTACT and focus!=ticket.Plan.here(helm.f):
   actions.append("Resume trip" if a.itinerary.goal()==focus else "Flight plan")
  return actions
 if pointer_pos.is_finite():return ["Inspect"]
 var trip=helm.f.expedition
 if trip.moving():
  if trip.target!=a.sector:return ["Return to network","Overview"]
  return ["Overview"]
 if trip.away():
  var away_actions:Array[String]=["Return to network"]
  if remote>=0:
   away_actions.append("Region signals")
   if trip.region!=remote:away_actions.append(travel_label())
  if remote!=trip.region:away_actions.append("My ship")
  else:away_actions.append("Overview")
  return away_actions
 if is_fragment(remote):
  var route:="Fly to beacon" if helm.f.mode==helm.f.Mode.FLYING else "Plot to beacon"
  if helm.f.autopilot.active():route="Disengage autopilot"
  elif a.optical.in_range(a):route="Ride lightstream"
  return [route,"Region signals",travel_label(),"My ship","Overview"]
 if remote>=0:return ["Region signals",travel_label(),"My ship","Overview"]
 var options:Array[String]=["Explore cluster"]
 if reviewing_course():options.append("Clear course")
 elif region!=a.sector:options.append("Plot route")
 if reviewing_course():options.append("Cancel charge" if a.charge>0 else "Charge drive")
 if helm.f.mode==helm.f.Mode.FLYING and (region!=a.sector or reviewing_course() or helm.f.autopilot.active()):
  options.append("Disengage autopilot" if helm.f.autopilot.active() else "Fly on autopilot")
 options.append("Beacons")
 if a.itinerary.active():options.append("Resume trip")
 elif a.route>=0 and a.arrival_target in R.BERTH_CONTACT and helm.f.autopilot.mark_sector<0:options.append("Flight plan")
 return options

func short_for(id:int)->bool:
 var f=helm.f
 if id not in R.BERTH_CONTACT or f.autopilot.service_port(f,id):return false
 return helm.a.fuel<f.autopilot.fuel_needed(f,R.CONTACTS[id].sector,f.autopilot.contact_goal(f,id))

func act(index:int) -> void:
 var a=helm.a
 var names:=controls()
 if index<0 or index>=names.size():return
 if names[index]=="Resume trip":
  ticket.open(self,a.itinerary.goal(),true);return
 if names[index]=="Flight plan":
  ticket.open(self,focus if is_detail() else a.arrival_target);return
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
     if helm.f.autopilot.set_mark(helm.f,region,draft,survey_fix,options[index]=="Fly on autopilot"):a.manual_course.emit();helm.open("")
   return
  if index==0:helm.commit_waypoint()
  elif index==1 and controls().size()>1:
   if helm.f.autopilot.active():helm.f.autopilot.manual(helm.f)
   elif short_for(focus):ticket.open(self,focus)
   elif helm.f.autopilot.engage(helm.f,focus):a.manual_course.emit();helm.open("")
  return
 var options:=controls()
 if index<0 or index>=options.size():return
 match options[index]:
  "Fly to region","Launch & fly","Return to network":
   var dest:int=a.sector if options[index]=="Return to network" else remote
   if helm.f.expedition.request(helm.f,scene.catalog,dest):helm.open("");return
   queue_redraw()
  "Ride lightstream":
   helm.open("")
   helm.f.get_parent().harbour.begin(helm.f.get_parent())
  "Fly to beacon","Plot to beacon":
   var pilot=helm.f.autopilot
   var fly:bool=options[index]=="Fly to beacon"
   var ok:bool=pilot.engage(helm.f,R.BEACON) if fly else a.navigate_to(R.BEACON)
   if ok:helm.open("")
   elif not a.enabled[2]:a.say("Power sensors")
  "Inspect":inspect(candidate)
  "Beacons":archive.open(self)
  "Region signals":start_sounding()
  "My ship":my_ship()
  "Overview":overview()
  "Explore cluster":helm.open("Local")
  "Clear course":a.clear_course()
  "Charge drive","Cancel charge":a.jump()
  "Plot route":
   if a.navigate_to(R.GATE_CONTACT[region]):a.manual_course.emit()
  "Disengage autopilot":helm.f.autopilot.manual(helm.f)
  "Fly on autopilot":
   var goal:int=a.arrival_target if reviewing_course() else R.GATE_CONTACT[region]
   if helm.f.autopilot.mark_sector==region or (reviewing_course() and helm.f.autopilot.mark_sector>=0):
    if helm.f.autopilot.resume(helm.f):helm.open("");return
   elif short_for(goal):ticket.open(self,goal);return
   elif helm.f.autopilot.engage(helm.f,goal):helm.open("");return
 helm.cursor=clampi(helm.cursor,0,controls().size()-1)

func row(i:int,count:int=4) -> Rect2:
 # Reviewing a jump adds charge and autopilot. Keep the archive reachable
 # without covering the fuel warning above or the input legend below.
 if count>5:return Rect2(870,383+i*33,236,31)
 if count>4:return Rect2(870,383+i*40,236,36)
 return Rect2(870,383+i*50,236,45)

func _draw() -> void:
 if not visible or helm==null:return
 draw_set_transform(ui_offset(),0,Vector2.ONE*ui_scale())
 var pad:bool=helm.prompts!=null and helm.prompts.gamepad
 if ticket.active:ticket.face.draw(self,ticket);return
 if archive.active:archive.draw(self,pad);return
 var tab:String=helm.prompts.button_name(JOY_BUTTON_X) if pad else "Tab"
 var shipment:=freight_goal() if is_detail() and not places and not sounding else {}
 if not places and not sounding:
  if is_detail():orbit_plot(shipment)
  else:regional_plot()
 draw_rect(Rect2(0,0,BASE.x,69),PANEL)
 Symbols.draw(self,"chart",Vector2(38,35),30,SEA)
 Card.label(self,Vector2(66,45),Card.t("Egregore atlas"),INK,29,233)
 button(MAP_TAB,"Map",not places)
 button(PLACES_TAB,"Places",places)
 button(Rect2(1004,14,114,41),"Back")
 if places:
  directory.draw(self)
  draw_rect(Rect2(0,589,1152,59),PANEL)
  var show:String=helm.prompts.button_name(JOY_BUTTON_Y) if pad else "M"
  var use:String=helm.prompts.button_name(JOY_BUTTON_B) if pad else "Enter"
  var browse:=Card.t("↑ ↓  Browse     ← →  Fold / expand     %s  Select     %s  Show on map     %s  Map")%[use,show,tab]
  if directory.search.active:
   browse=Card.t("↑ ↓  Results     ← →  Filter     %s  Show on map     %s  Map")%[use,tab]
   if directory.search.field.has_focus():browse=Card.t("Enter  Show on map     ↓  Results     Esc  Back")
  var plan:=directory.plan_action(self)
  if directory.has_ferry(self) and not (directory.search.active and directory.search.field.has_focus()):
   browse+="     "+(helm.prompts.button_name(JOY_BUTTON_LEFT_STICK) if pad else "T")+"  "+Card.t("Shuttles")
  if plan!="":browse+="     "+(helm.prompts.glyph("next_item") if pad else "Ctrl+Enter")+"  "+Card.L.t(plan,"passage")
  if directory.card.limit>0:browse+="     "+Card.t("%s  Details")%("RS" if pad else "PgUp / PgDn")
  Card.label(self,Vector2(32,626),browse,DIM,18,1088)
  return
 if sounding:
  sounding.draw(self,pad,tab)
  return
 if is_detail():label(Vector2(655,43),R.NAMES[region],SEA,20)
 else:
  if remote<0 and not pointer_pos.is_finite():
   button(ALL,"Overview")
   button(HOME,"My ship")
  draw_scale()
  if distance>395.:
   draw_rect(Rect2(25,86,218,97),Color("081723b8"))
   for i in Field.Catalog.COLOURS.size():
    var dye:Color=Field.Catalog.COLOURS[i]
    var y:=106+i*28
    draw_rect(Rect2(39,y-5,10,10),dye)
    label(Vector2(61,y+6),Field.Catalog.COALITIONS[i],dye,16)
 draw_rect(Rect2(846,91,283,493 if controls().size()>3 else 469),PANEL)
 var selected:=candidate if candidate>=0 else remote
 if selected>=0:
  var settled:=scene.catalog.zones[selected]>=0
  var color:=scene.catalog.colour(selected)
  draw_rect(Rect2(846,91,283,3),color)
  contact_label(131,catalogue_title(selected),INK,28)
  var description:String=Field.Catalog.SIGNATURES[scene.catalog.signatures[selected]]
  if is_fragment(selected):description="Lumi  ·  Lightstream"
  elif settled:description=Field.Catalog.COALITIONS[Field.Catalog.ALLEGIANCE[scene.catalog.zones[selected]]]
  contact_label(164,description.to_upper(),color,16)
 else:
  draw_rect(Rect2(846,91,283,3),scene.catalog.colour(region))
  contact_label(131,R.NAMES[region],INK,28)
  var sector_name:String=Field.Catalog.SECTORS[scene.catalog.zones[region]]
  contact_label(164,("HERE   ·   " if region==helm.a.sector else "")+sector_name.to_upper()+" SECTOR",scene.catalog.colour(region),16)
 if is_detail() and editing:
  label(Vector2(870,206),"SECTOR COORDINATES",DIM,15)
  label(Vector2(870,230),"X %+.0f   Z %+.0f"%[draft.x,draft.z],INK,17)
 elif remote<0 and not pointer_pos.is_finite():button(PREV,"Prev");button(NEXT,"Next")
 var a=helm.a
 if selected>=0:
  var pos:=scene.catalog.positions[selected]
  var trip=helm.f.expedition
  var units:=pos.distance_to(trip.eye(helm.f))
  contact_label(212,"DISTANCE FROM SHIP",DIM,15)
  contact_label(243,"%.1f × jump range"%(units/R.JUMP_RANGE),INK,21)
  contact_label(283,"X %+.0f   Y %+.0f   Z %+.0f"%[pos.x,pos.y,pos.z],DIM,16)
  var zone:=scene.catalog.zones[selected]
  contact_label(310,Field.Catalog.SECTORS[zone]+" sector" if zone>=0 else "Wild   ·   Distortion %d%%"%roundi(scene.catalog.distortion[selected]*100.),DIM,16)
  if trip.moving():contact_label(343,trip.line(helm.f),SEA,15)
  elif trip.region==selected:
   contact_label(343,"Your ship  ·  Return free",SEA,17)
   contact_label(368,"Anchor  ·  "+R.NAMES[a.sector],DIM,15)
  elif scene.catalog.ports.has(selected):contact_label(343,"On jump network",SEA,17)
  else:
   var legs:int=trip.legs(trip.eye(helm.f),pos)
   contact_label(343,"%d jumps  ·  %d s  ·  %d fuel"%[legs,legs*trip.HOP,a.JUMP_COST],SEA if a.fuel>=a.JUMP_COST else GOLD,17)
   contact_label(368,"Via Prism Shoal beacon" if is_fragment(selected) else "Fly-by  ·  Free return",DIM,15)
 elif pointer_pos.is_finite():
  contact_label(240,"Point at a region",DIM,18)
 elif helm.f.expedition.away():
  contact_label(230,"Atlas flight",INK,22)
  contact_label(268,"Anchor · "+R.NAMES[a.sector],SEA,18)
  contact_label(302,"Return needs no fuel",DIM,17)
 elif is_detail() and editing:
  var issue:String=helm.f.autopilot.problem(helm.f,region,draft)
  Symbols.draw(self,"scan" if survey_fix else "pin",Vector2(881,267),25,SEA)
  label(Vector2(905,276),"Survey entry" if survey_fix else "Waypoint",INK,23)
  var metres:=reference().distance_to(R.ORIGINS[region]+draft)
  Symbols.draw(self,"clock",Vector2(880,294),19,SEA)
  label(Vector2(898,300),R.range_text(metres)+"   ·   "+R.cruise_time(metres)+" cruise",SEA,16)
  button(LOWER,"−");button(RAISE,"+")
  label(Vector2(927,340),"Alt %+.0f m"%draft.y,INK,16)
  if issue!="":contact_label(373,issue,Color("ffaaa2"),15)
  else:fuel_line(371,helm.f.autopilot.fuel_needed(helm.f,region,R.ORIGINS[region]+draft))
 elif is_detail():
  var item:Dictionary=a.CATALOG[focus]
  if item.has("site") or item.has("stand_off") or item.has("drift"):
   var ap=helm.f.autopilot
   fuel_line(258,ap.fuel_needed(helm.f,region,ap.contact_goal(helm.f,focus)),focus)
  contact_label(282,item.name,INK,22)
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
  if focus==shipment.get("id",-1):
   contact_label(362,shipment.verb+"   ·   "+shipment.cargo,GOLD,16)
  elif a.world.districts.has(focus) and focus!=a.world.orbital.destination():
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
   var port:int=a.arrival_target if reviewing_course() else R.GATE_CONTACT[dest]
   var entry:Dictionary=a.CATALOG[port]
   var ap=helm.f.autopilot
   if ap.mark_sector==dest or entry.has("site") or entry.has("drift") or entry.has("stand_off"):
    fuel_line(342,ap.route_fuel(helm.f,dest,port))
   else:contact_label(342,"Tank  %d / 100"%floori(a.fuel),DIM,17)
  else:label(Vector2(870,315),"Choose a local destination",DIM,17)
 if selected<0 and not pointer_pos.is_finite() and not is_detail() and a.route>=0:
  var issues:PackedStringArray=a.drive_blockers("jump")
  var message:String="Shift ready" if issues.is_empty() else issues[0]
  if a.charge>0:message="Charging %d%%"%roundi(a.charge/3*100)
  if a.transit>0:message="In transit"
  label(Vector2(870,370),message,GOLD,16)
 var actions:=controls()
 for i in actions.size():button(row(i,actions.size()),actions[i],helm.cursor==i)
 button(PLUS,"+");button(MINUS,"−")
 draw_rect(Rect2(0,589,1152,59),PANEL)
 var hints:="LS  Point    RS  Orbit    LT / RT  Zoom    LB / RB  Ports    L3  Recenter" if pad else "Click  Focus    Drag  Orbit    Scroll  Zoom    [ / ]  Ports    Home  Recenter"
 if is_detail():
  hints=("LS  Mark    RS  Orbit    LT / RT  Zoom" if pad else "Click  Mark    Drag  Orbit    Scroll  Zoom")
  hints+=("    ← →  Height" if editing else "    ← →  Contact")
  hints+=("    LB / RB  Region" if pad else "    [ / ]  Region")
 if pad:
  hints=hints.replace("LT / RT",helm.prompts.glyph("category_pair")).replace("LB / RB",helm.prompts.glyph("tab_pair"))
 hints+="     ↑ ↓  Action" if controls().size()>1 else ""
 var confirm:String="East" if pad and helm.prompts.family=="generic" else helm.shortcut("land")
 hints+="    "+confirm+"  Confirm    "+tab+"  Places"
 var font_width:=ThemeDB.fallback_font.get_string_size(hints,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x
 label(Vector2(32,626),hints,DIM,mini(19,floori(19*1080/maxf(1,font_width))))
 if a.reply_time>0 and a.reply!="":
  draw_string(ThemeDB.fallback_font,Vector2(162,547),a.reply,HORIZONTAL_ALIGNMENT_LEFT,667. if is_detail() else 467.,17,GOLD)

func tap(p:Vector2) -> void:
 if archive.active:archive.tap(self,p);return
 if PLACES_TAB.has_point(p):show_places(true);return
 if MAP_TAB.has_point(p):show_places(false);return
 if places:
  if Rect2(1004,14,114,41).has_point(p):helm.back()
  return
 if Rect2(1004,14,114,41).has_point(p):
  if sounding:end_sounding()
  elif pointer_pos.is_finite():reset_pointer()
  elif remote>=0:overview()
  elif is_detail() and editing:discard()
  else:helm.open("Chart" if is_detail() else "")
  return
 if not is_detail() and remote<0 and not pointer_pos.is_finite():
  if ALL.has_point(p):overview();return
  if HOME.has_point(p):my_ship();return
 if is_detail() and editing:
  if LOWER.has_point(p):change_height(-1);return
  if RAISE.has_point(p):change_height(1);return
 if PLUS.has_point(p):zoom(-.48);return
 if MINUS.has_point(p):zoom(.48);return
 if sounding:sounding.tap(self,p);return
 if remote<0 and not pointer_pos.is_finite() and not (is_detail() and editing) and (PREV.has_point(p) or NEXT.has_point(p)):
  var direction:=-1 if PREV.has_point(p) else 1
  if is_detail():step(helm.a,direction)
  else:browse(helm.a,region+direction)
  return
 var count:=controls().size()
 for i in count:
  if row(i,count).has_point(p):helm.cursor=i;act(i);return
 if p.x>844 or p.y<71 or p.y>584:return
 if not is_detail():
  reset_pointer()
  var id:=nearest(p,19.)
  if id>=0:
   if distance<350. and scene.catalog.ports.has(id) and region_pins.has(id):
    browse(helm.a,scene.catalog.ports[id]);helm.open("Local")
   elif id==remote:start_sounding()
   else:inspect(id)
  return
 var marks:=pins
 var closest:=-1;var best:=24.0
 for i in marks:
  var gap:=p.distance_to(marks[i])
  if gap<best:best=gap;closest=i
 if closest>=0:
  discard();focus=closest
 else:pick_position(p)

func pointer(e:InputEvent) -> bool:
 if ticket.active:return ticket.pointer(self,e)
 if archive.active:
  if e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT):
   if e.pressed:down[e.index if e is InputEventScreenTouch else -1]=to_ui(e.position)
   else:
    var finger:int=e.index if e is InputEventScreenTouch else -1
    var at:=to_ui(e.position)
    if down.has(finger) and at.distance_to(down[finger])<18.:tap(at)
    down.erase(finger)
  return e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag
 if places:return directory.pointer(self,e)
 if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
  reset_pointer()
  zoom(-.22 if e.button_index==MOUSE_BUTTON_WHEEL_UP else .22);return true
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
