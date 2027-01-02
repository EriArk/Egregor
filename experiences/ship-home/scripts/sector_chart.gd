# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## A dedicated helm camera renders the atlas. All marks are projected from its 3D space.
const Symbols:=preload("res://scripts/bridge_symbols.gd")
const R:=preload("res://scripts/egregore_regions.gd")
const Field:=preload("res://scripts/atlas_field.gd")
const Card:=preload("atlas_card.gd")
const Paper:=preload("res://scripts/world_paper.gd")
const Pointer:=preload("res://scripts/menu_pointer.gd")
# Keep the projection and all touch targets in the same 16:9 chart units.
const BASE:=Paper.CANVAS*.9
const MAP_SCALE:=R.MAP_SCALE
const INK:=Paper.DARK
const GOLD:=Paper.GOLD
const SEA:=Paper.HEAD
const DIM:=Paper.MUTED
const PANEL:=Paper.CREAM
const BORDER:=Paper.RULE
const LIGHT:=Paper.CREAM
const BEAM:=Color("80efcf")
const STAR:=Paper.SUN
const HEADER:=Rect2(14,6,1124,61)
const FOOTER:=Rect2(14,590,1124,50)
const INFO:=Rect2(823,80,315,496)
const BACK:=Rect2(998,13,126,47)
const PREV:=Rect2(840,164,136,44)
const NEXT:=Rect2(984,164,137,44)
const PLUS:=Rect2(27,518,54,50)
const MINUS:=Rect2(89,518,54,50)
const LEGEND:=Rect2(26,88,217,100)
const BAR:=Rect2(568,517,237,51)
const OVERVIEW:=1700.
const VICINITY:=156.
const PLOT:=Rect2(14,78,795,498)
const MAP_TAB:=Rect2(303,13,133,47)
const PLACES_TAB:=Rect2(445,13,145,47)
var directory:=preload("res://scripts/atlas_places.gd").new()
var places:=false
var typing:Card.Composer
var ticket:=preload("passage_card.gd").new()
var archive:=preload("beacon_desk.gd").new()
const Sounding:=preload("atlas_sounding.gd")
var sounding:Sounding
const ALL:=Rect2(611,13,172,47)
const HOME:=Rect2(791,13,183,47)
# Cartographic inspection never changes the jump target or the active chart
# contact. Only regions bound to the flight network can enter the Local page.
var remote:=-1
var pointer_pos:=Vector2.INF
var candidate:=-1
var region:=0
var focus:=0
var pins:Dictionary[int,Vector2]={}
var region_pins:Dictionary[int,Vector2]={}
var tags:Dictionary[int,Rect2]={}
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
var hover:=Vector2.INF
var pressing:=""
var device:=-1
var pointer_from_pad:=false
# Edits belong to the chart until confirmed. Orbit and zoom never move a committed mark.
var editing:=false
var draft:=Vector3.ZERO
var survey_fix:=false
const LOWER:=Rect2(840,272,53,45)
const RAISE:=Rect2(1068,272,53,45)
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
 preload("atlas_sky_frame.gd").keep(env.sky)

func is_detail() -> bool:return helm.page=="Local"

func start_sounding(slot:=-1) -> void:
 if remote<0 or sounding or scene.catalog.ports.has(remote):return
 release_pointer()
 reset_pointer()
 sounding=Sounding.new()
 sounding.open(self,slot)
 queue_redraw()

func end_sounding() -> void:
 if not sounding:return
 release_pointer()
 sounding.close(self)
 sounding=null
 update_view(0.)

func _notification(what:int)->void:
 if what==NOTIFICATION_APPLICATION_FOCUS_OUT:release_pointer()

# MenuPad supplies direction pulses for lists and the route editor. The
# continuous field pointer and waypoint themselves still use analog input.
func field_controls()->bool:
 return not (places or ticket.active or archive.active)

func pointer_enabled()->bool:
 var ship=helm.f.get_parent()
 return ship==null or "menu_nav" not in ship or not ship.menu_nav or ship.menu_nav.pointer.mode!="Focus"

func digital_navigation()->bool:
 var ship=helm.f.get_parent()
 return ship!=null and "menu_nav" in ship and ship.menu_nav!=null and ship.menu_nav.context in ["Chart","Local"]

func composing()->bool:
 return typing!=null and typing.visible

func compose(entry:LineEdit)->void:
 release_pointer()
 if not typing:
  typing=Card.Composer.new()
  add_child(typing)
 move_child(typing,-1)
 typing.start(self,entry)

# Called by the helm before tab, scope and directory shortcuts. Pointer
# events stay with the single chart.pointer() path, including MenuPointer.
func composer_input(e:InputEvent)->bool:
 if not composing() or not (e is InputEventKey or e is InputEventJoypadButton):return false
 if not e.is_pressed() or e.is_echo():return true
 if e.is_action_pressed("ui_cancel") or e.is_action_pressed("cancel_ship"):finish_typing()
 elif e.is_action_pressed("pause_ship"):return false
 elif e.is_action_pressed("interact") or e.is_action_pressed("ui_accept"):typing.press(typing.cursor)
 elif e.is_action_pressed("previous_item"):typing.press(33)
 else:typing.handle(e)
 return true

func finish_typing()->void:
 if not composing():return
 typing.hide();typing.held=-1
 release_pointer()

func release_pointer()->void:
 down.clear();dragged=false;pressing="";device=-1;hover=Vector2.INF;pointer_from_pad=false
 directory.down=-1
 ticket.pressed.clear()
 if typing:typing.held=-1

func show_places(value:bool) -> void:
 if value==places:return
 places=value
 reset_pointer()
 release_pointer()
 scene.visible=not places
 if places:directory.enter(self)
 else:directory.search.close(self,true)
 queue_redraw()

func show_page(fresh:bool) -> void:
 ticket.leave_name(self)
 finish_typing()
 release_pointer()
 directory.search.close(self,true)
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
 if fresh and not is_detail():
  var book=helm.f.get_parent().store.frontier
  if book.focus>=0:
   inspect(floori(book.focus/6.))
   var trip=helm.f.expedition
   if trip.region==remote and trip.plan and not trip.moving():
    trip.choose(helm.f,book.bearing(remote,trip.plan.echoes,trip.selected))
  elif book.focus==-2:inspect(Field.Catalog.chart_id(helm.a.sector))
  book.focus=-1
 update_view(0.0);queue_redraw()

func stow() -> void:
 ticket.leave_name(self)
 finish_typing()
 directory.search.close(self,true)
 ticket.active=false
 archive.active=false
 end_sounding()
 places=false
 if visible and camera.current and is_instance_valid(helm.pilot) and helm.pilot.seated:helm.pilot.pilot_camera.make_current()
 release_pointer()
 scene.hide();hide();pins.clear();region_pins.clear();tags.clear()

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
  helm.a.say(Card.paper("Tilt the atlas to place a waypoint"));return
 var local:Vector3=(hit-R.CENTRES[region])/MAP_SCALE
 local.y=height
 if local.length()>R.FLIGHT_RADIUS:
  helm.a.say(Card.paper("Outside flight space"));return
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
 if pointer_from_pad and not Pointer.steering():release_pointer()
 if composing():typing.place(self)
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
 var stick:Vector2=Vector2.ZERO if Pointer.steering() else helm.pilot.sticks.look_stick()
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
 draw_string(Card.font(),at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

# Leave the same inset on either side of the contact card, including the
# longest generated place names and the current survey objective.
func contact_label(y:int,value:String,ink:Color,px:int)->void:
 Card.label(self,Vector2(PREV.position.x,y),value,ink,px,NEXT.end.x-PREV.position.x)

func side_sheet(tone:Color)->void:
 Paper.card(self,INFO)
 Paper.pill(self,Rect2(845,88,65,7),tone)

func confirm_key()->String:
 if helm.prompts and helm.prompts.gamepad:return helm.prompts.menu_key(true)
 return helm.shortcut("land") if helm.prompts and helm.prompts.bindings else "Enter"

func reply_box()->Rect2:
 return Rect2(154,517,648 if is_detail() else 404,51)

func switch_hint()->Array:
 var key:String=helm.prompts.button_name(JOY_BUTTON_RIGHT_STICK)
 return [key,Card.paper("Orbit" if Pointer.steering() else "Pointer")]

# One or two lines, measured with the same face as the keycaps. Avoid
# shrinking the whole legend into one tiny line for longer translations.
func legend(pairs:Array)->void:
 Paper.card(self,FOOTER,Paper.CREAM,21,false)
 var font:=Card.font()
 var span:=FOOTER.size.x-24.
 var widths:=PackedFloat32Array()
 var total:=0.
 for pair in pairs:
  var width:=maxf(32.,font.get_string_size(pair[0],0,-1,17).x+16)+font.get_string_size(pair[1],0,-1,17).x+23.
  widths.append(width)
  total+=width
 var split:=pairs.size()
 if total>span:
  split=1
  var before:=widths[0]
  while split<pairs.size() and before+widths[split]*.5<total*.5:
   before+=widths[split];split+=1
 for line in (1 if split==pairs.size() else 2):
  var first:=0 if line==0 else split
  var last:=split if line==0 else pairs.size()
  var used:=0.
  for i in range(first,last):used+=widths[i]
  var scale:=minf(1.,span/maxf(1.,used))
  var x:=FOOTER.get_center().x-used*scale*.5+7
  var y:=FOOTER.get_center().y if split==pairs.size() else FOOTER.position.y+13.+24.*line
  var height:=28. if split==pairs.size() else 21.
  for i in range(first,last):
   var key:String=pairs[i][0]
   var width:=maxf(32.,font.get_string_size(key,0,-1,17).x+16)*scale
   var chip:=Rect2(x,y-height*.5,width,height)
   if key in ["×","○","□","△","A","B","X","Y","↓","→","←","↑"] and pairs[i][1]!=Card.paper("Keyboard") and helm.prompts and helm.prompts.gamepad:
    Paper.Icons.pad_button(self,key,chip.get_center(),Paper.HEAD,Paper.CREAM)
   else:
    Paper.pill(self,chip,Paper.SOFT)
    Card.caption(self,chip,key,SEA,16)
   var cell:=widths[i]*scale
   Card.caption(self,Rect2(chip.end.x+5,y-11,cell-width-15,22),pairs[i][1],INK,17,HORIZONTAL_ALIGNMENT_LEFT)
   x+=cell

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

func button(rect:Rect2,what:String,active:bool=false,accepts:=true) -> void:
 var caption:=Card.L.t(what,"passage") if what in ["Flight plan","Resume trip","Fuel stop"] else Card.t(what)
 if caption==what:caption=Card.paper(what)
 var symbol:String=ACTION_SYMBOLS.get(what,"")
 var clear:=what in ["Clear waypoint","Clear course","Cancel charge"]
 var hot:=rect.has_point(hover) and (not composing() or rect==BACK)
 if rect==MAP_TAB or rect==PLACES_TAB:
  Card.tab(self,rect,caption,symbol,active,hot)
  return
 Card.command(self,rect,caption,symbol,active,hot,what=="Inspect" and candidate<0,clear,accepts)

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
 if not PLOT.grow(-15).has_point(p) or p.distance_squared_to(ship)<29*29:return false
 if PLUS.grow(16).has_point(p) or MINUS.grow(16).has_point(p):return false
 for existing:Vector2 in pins.values():
  if p.distance_squared_to(existing)<33*33:return false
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
 return {"id":freight.destination(lot),"verb":"Unload" if lot.stage==2 else "Collect","cargo":feed.ship.training.trip.payday.cargo_label(lot)}

func orbit_plot(freight:Dictionary={}) -> void:
 var a=helm.a
 # Only the selected moving contact needs an orbital trail.
 var ship:=point(reference())
 var player:=Vector2.INF if camera.is_position_behind(ship) else project(ship)
 pins.clear()
 if not editing and R.clusters.links.has(focus):
  var parent:int=R.clusters.links[focus][0]
  if parent!=focus:line3([marker(parent),marker(focus)],Color(BEAM,.47),1.5)
 for id in a.chart_contacts(region):
  var item:Dictionary=a.CATALOG[id]
  var pos:=marker(id)
  if R.moving(item) and id==focus and not editing:
   var orbit:=PackedVector3Array()
   for vertex in a.trajectory(id,48):orbit.append(point(vertex))
   line3(orbit,Color("637b8c"))
  if camera.is_position_behind(pos):continue
  var p:=project(pos)
  if not PLOT.has_point(p):continue
  var icon_pos:=pin_location(p,player)
  pins[id]=icon_pos
  if id==focus and not editing:line3([pos,Vector3(pos.x,R.CENTRES[region].y,pos.z)],LIGHT)
  var color:Color=STAR if id==focus and not editing else R.TINTS[region]
  if item.kind=="fauna":color=Color("bca2eb")
  if item.kind=="hostile":color=Color("ff9e91")
  if icon_pos!=p:draw_line(p,icon_pos,Color(color,.5),1.1,true)
  var key:String=Symbols.contact(item.kind)
  var lit:bool=id==focus and not editing
  draw_circle(icon_pos,14 if lit else 12,Paper.SUN if lit else Paper.CREAM,true,-1,true)
  Symbols.draw(self,key,icon_pos,22,Paper.HEAD if lit else Card.dye(color))
  if id==a.world.orbital.destination() or id==freight.get("id",-1):
   draw_arc(icon_pos,15,0,TAU,32,STAR,1.6,true)
   draw_circle(icon_pos+Vector2(11,-11),4,STAR)
 if player.is_finite():
  var p:=player
  draw_arc(p,7,0,TAU,20,BEAM,2,true)
  if region==a.sector:
   var tip:=project(ship-helm.f.attitude.z*MAP_SCALE)
   draw_line(p,p+p.direction_to(tip)*13,BEAM,2,true)
  if not editing and pins.has(focus):draw_dashed_line(p,pins[focus],Color("c89f6f"),1.5,6,true)
 if editing:
  var fix:=point(R.ORIGINS[region]+draft)
  var ground:=Vector3(fix.x,R.CENTRES[region].y,fix.z)
  var ink:=BEAM if helm.f.autopilot.problem(helm.f,region,draft)=="" else Color("ff9a92")
  line3([ship,fix],ink,1.8)
  line3([ground,fix],LIGHT,1.2)
  if not camera.is_position_behind(fix):
   var centre:=project(fix)
   draw_arc(centre,11,0,TAU,32,ink,2,true)
   for axis in [Vector2.RIGHT,Vector2.UP,Vector2.LEFT,Vector2.DOWN]:
    draw_line(centre+axis*6,centre+axis*17,ink,1.7,true)
   tags[-1]=field_caption(centre,Sounding.t("Survey entry" if survey_fix else "Waypoint"),ink,17,-22 if centre.y>128 else 38)
 elif pins.has(focus):
  var p:Vector2=pins[focus]
  draw_arc(p,16,0,TAU,30,STAR,2,true)
  var name_text:String=a.CATALOG[focus].name
  tags[focus]=field_caption(p,name_text,STAR,18,-24 if p.y>129 else 40)

func field_box(at:Vector2,width:float,px:int,offset:float)->Rect2:
 var w:=minf(width+18,PLOT.size.x-8)
 var left:=clampf(at.x-w*.5,PLOT.position.x+4,PLOT.end.x-w-4)
 return Rect2(left,at.y+offset-px-4,w,px+12)

func field_caption(at:Vector2,caption:String,ink:Color,px:int,offset:float) -> Rect2:
 var box:=field_box(at,Card.font().get_string_size(caption,0,-1,px).x,px,offset)
 Paper.pill(self,box,Paper.CREAM,ink,2)
 Card.caption(self,box.grow_individual(-7,0,-7,0),caption,Paper.DARK,px)
 return box

func marker_ring(pos:Vector2,r:float,ink:Color) -> void:
 draw_arc(pos,r,0,TAU,36,Color("09101ac8"),4,true)
 draw_arc(pos,r,0,TAU,36,ink,1.7,true)

func caption_fits(box:Rect2,taken:Array[Rect2],legs:Array[Vector2]) -> bool:
 if not PLOT.encloses(box):return false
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
   marker_ring(at,8.,STAR)
   tags[candidate]=field_caption(at,catalogue_title(candidate),STAR,16,-19. if at.y>112 else 32.)
  for dir in [Vector2.UP,Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT]:
   draw_line(pointer_pos+dir*4.,pointer_pos+dir*12.,LIGHT,1.5,true)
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
   if PLOT.has_point(p):marker_ring(p,5.,BEAM)
   if not camera.is_position_behind(goal_pos):
    var end:=project(goal_pos)
    if PLOT.has_point(p) and PLOT.has_point(end) and p.distance_to(end)>22:
     draw_line(p,end,Color(BEAM,.48),1.5,true)
     var steps:int=trip.legs(start,goal_pos)
     for i in range(1,steps):draw_circle(p.lerp(end,float(i)/steps),2.,BEAM)
 elif remote<0 and not far:
  var path:=R.passage(a.sector,preview_destination())
  if not path.is_empty():
   path.push_front(a.sector)
   for leg in path:
    if camera.is_position_behind(R.CENTRES[leg]):legs.clear();break
    legs.append(project(R.CENTRES[leg]))
   if legs.size()>1:draw_polyline(legs,STAR if reviewing_course() else Color(BEAM,.6),1.9,true)
 var taken:Array[Rect2]=[PLUS,MINUS,BAR]
 if distance>395.:taken.append(LEGEND)
 var main:=remote if remote>=0 else Field.Catalog.chart_id(region)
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
  if is_fragment(id):ink=STAR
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
  var title:=Card.paper("Cradle of Worlds") if id<0 else catalogue_title(id)
  var px:=18 if id==main else 16
  var color:Color=STAR if id<0 or id==main else LIGHT
  var width:=Card.font().get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
  for y in ([-34.,53.] if id<0 else [42.,-26.]):
   var tag:=field_box(p,width,px,y)
   if not caption_fits(tag.grow(2.),taken,legs):continue
   tags[id]=field_caption(p,title,color,px,y)
   taken.append(tags[id].grow(3.))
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
 var start:=Vector2(BAR.get_center().x-length*.5,553.)
 Paper.card(self,BAR,Paper.CREAM,17,false)
 draw_polyline([start+Vector2.UP*5,start,start+Vector2.RIGHT*length,start+Vector2(length,-5)],SEA,2.,true)
 var text:=Sounding.t("1 jump range") if step==1. else Sounding.t("%s× jump range")%String.num(step,2)
 Card.caption(self,Rect2(BAR.position.x+6,521,BAR.size.x-12,22),text,INK,16)

func fuel_line(y:int,need:int,port:=-1) -> void:
 var a=helm.a
 var reserve:bool=need>a.fuel and helm.f.autopilot.service_port(helm.f,port)
 var warning:bool=need>a.fuel and not reserve
 var message:=Card.L.t("Fuel stop","passage") if need>a.TANK else Sounding.t("Refuel" if warning else "Autopilot")
 var shade:=Paper.ROSE if warning else SEA
 var text:=Sounding.t("Thrusters only · 0 fuel") if reserve else Sounding.t("%s · %d / %d fuel")%[message,floori(a.fuel),need]
 Paper.pill(self,Rect2(840,y-21,281,29),Paper.PEACH if warning else Paper.SOFT)
 Symbols.draw(self,"fuel",Vector2(858,y-6),18,shade)
 Card.label(self,Vector2(875,y),text,shade,16,237.)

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
  var flyable:bool=a.pilot_stop(focus)
  var actions:Array[String]=["Plot route" if region!=a.sector else ("Set course" if flyable else "Track contact")]
  if helm.f.mode==helm.f.Mode.FLYING and flyable:
   actions.append("Disengage autopilot" if helm.f.autopilot.active() else "Fly on autopilot")
  if focus in R.BERTH_CONTACT and focus!=ticket.Plan.here(helm.f):
   actions.append("Resume trip" if a.itinerary.goal()==focus else "Flight plan")
  return actions
 if pointer_pos.is_finite():return ["Inspect"]
 var trip=helm.f.expedition
 if trip.moving():
  if trip.target!=Field.Catalog.chart_id(a.sector):return ["Return to network","Overview"]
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
   var dest:int=Field.Catalog.chart_id(a.sector) if options[index]=="Return to network" else remote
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
 # Five actions fit below a remote quote. The six-action route also
 # includes charging and the saved itinerary, with a shorter summary.
 var top:=331 if count>=6 else (344 if count==5 else 362)
 var pitch:=40 if count>=6 else (45 if count==5 else 51)
 return Rect2(PREV.position.x,top+i*pitch,NEXT.end.x-PREV.position.x,pitch-4)

func _draw() -> void:
 if not visible or helm==null:return
 draw_set_transform(ui_offset(),0,Vector2.ONE*ui_scale())
 var pad:bool=helm.prompts!=null and helm.prompts.gamepad
 if ticket.active:ticket.face.draw(self,ticket);return
 if archive.active:archive.draw(self,pad);return
 var tab:String=helm.prompts.button_name(JOY_BUTTON_X) if pad else "Tab"
 tags.clear()
 var shipment:=freight_goal() if is_detail() and not places and not sounding else {}
 if not places and not sounding:
  if is_detail():orbit_plot(shipment)
  else:regional_plot()
 Paper.card(self,HEADER)
 draw_circle(Vector2(47,36),21,Paper.SUN,true,-1,true)
 Symbols.draw(self,"chart",Vector2(47,36),28,INK)
 Paper.print_at(self,Vector2(79,45),Card.t("Egregore atlas"),212,26,SEA)
 button(MAP_TAB,"Map",not places)
 button(PLACES_TAB,"Places",places)
 button(BACK,"Back")
 if places:
  directory.draw(self)
  directory.draw_hints(self,pad,tab)
  return
 if sounding:
  sounding.draw(self,pad,tab)
  return
 if is_detail():Card.caption(self,Rect2(610,14,365,45),R.NAMES[region],SEA,22)
 else:
  if remote<0 and not pointer_pos.is_finite():
   button(ALL,"Overview")
   button(HOME,"My ship")
  draw_scale()
  if distance>395.:
   Paper.card(self,LEGEND,Paper.CREAM,21)
   for i in Field.Catalog.COLOURS.size():
    var dye:Color=Field.Catalog.COLOURS[i]
    var y:=109+i*29
    draw_circle(Vector2(47,y),8,dye,true,-1,true)
    draw_arc(Vector2(47,y),8,0,TAU,24,Card.dye(dye),1.4,true)
    Card.label(self,Vector2(65,y+6),Field.Catalog.COALITIONS[i],INK,17,166)
 var selected:=candidate if candidate>=0 else remote
 if selected>=0:
  var settled:=scene.catalog.zones[selected]>=0
  var color:=scene.catalog.colour(selected)
  side_sheet(color)
  contact_label(124,catalogue_title(selected),INK,28)
  var description:=Sounding.t(Field.Catalog.SIGNATURES[scene.catalog.signatures[selected]])
  if is_fragment(selected):description=Sounding.t("Lumi  ·  Lightstream")
  elif settled:description=Field.Catalog.COALITIONS[Field.Catalog.ALLEGIANCE[scene.catalog.zones[selected]]]
  contact_label(149,description,Card.dye(color),18)
 else:
  side_sheet(scene.catalog.colour(Field.Catalog.chart_id(region)))
  contact_label(124,R.NAMES[region],INK,28)
  var sector_name:String=Field.Catalog.SECTORS[scene.catalog.zones[Field.Catalog.chart_id(region)]]
  contact_label(149,(Sounding.t("HERE")+"   ·   " if region==helm.a.sector else "")+(Card.t("%s sector")%sector_name),SEA,17)
 if is_detail() and editing:
  contact_label(177,Sounding.t("SECTOR COORDINATES"),DIM,16)
  contact_label(201,"X %+.0f   Z %+.0f"%[draft.x,draft.z],INK,19)
 elif remote<0 and not pointer_pos.is_finite():button(PREV,"Prev");button(NEXT,"Next")
 var a=helm.a
 if selected>=0:
  var pos:=scene.catalog.positions[selected]
  var trip=helm.f.expedition
  var units:=pos.distance_to(trip.eye(helm.f))
  contact_label(185,Sounding.t("DISTANCE FROM SHIP"),DIM,15)
  contact_label(214,Sounding.t("%.1f × jump range")%(units/R.JUMP_RANGE),INK,21)
  contact_label(241,"X %+.0f   Y %+.0f   Z %+.0f"%[pos.x,pos.y,pos.z],DIM,16)
  var zone:=scene.catalog.zones[selected]
  contact_label(266,Card.t("%s sector")%Field.Catalog.SECTORS[zone] if zone>=0 else Sounding.t("Wild   ·   Distortion %d%%")%roundi(scene.catalog.distortion[selected]*100.),DIM,16)
  if trip.moving():
   var leg:String=trip.line(helm.f)
   leg=leg.replace(" ·   Jump "," ·   "+Card.paper("Jump")+" ")
   if leg.ends_with(" s"):leg=leg.left(-1)+Card.paper("s")
   contact_label(296,leg,SEA,16)
  elif trip.region==selected:
   contact_label(296,Sounding.t("Your ship  ·  Return free"),SEA,17)
   contact_label(322,Sounding.t("Anchor")+"  ·  "+R.NAMES[a.sector],DIM,15)
  elif scene.catalog.ports.has(selected):contact_label(296,Sounding.t("On jump network"),SEA,17)
  else:
   var legs:int=trip.legs(trip.eye(helm.f),pos)
   var cost:float=trip.cost(helm.f,selected)
   contact_label(296,Sounding.t("%d jumps  ·  %d s  ·  %d fuel")%[legs,legs*trip.HOP,cost],SEA if a.fuel>=cost else GOLD,17)
   var book=helm.f.get_parent().store.frontier
   var route:String=book.t("Expedition passage") if cost==0. else book.t("Landing  ·  Free return")
   contact_label(322,Sounding.t("Via Prism Shoal beacon") if is_fragment(selected) and cost>0. else route,DIM,15)
 elif pointer_pos.is_finite():
  contact_label(240,Sounding.t("Point at a region"),DIM,18)
 elif helm.f.expedition.away():
  contact_label(230,Sounding.t("Atlas flight"),INK,22)
  contact_label(268,Sounding.t("Anchor")+" · "+R.NAMES[a.sector],SEA,18)
  contact_label(302,Sounding.t("Return needs no fuel"),DIM,17)
 elif is_detail() and editing:
  var issue:String=helm.f.autopilot.problem(helm.f,region,draft)
  Symbols.draw(self,"scan" if survey_fix else "pin",Vector2(853,222),25,SEA)
  Card.label(self,Vector2(877,230),Sounding.t("Survey entry" if survey_fix else "Waypoint"),INK,22,240.)
  var metres:=reference().distance_to(R.ORIGINS[region]+draft)
  Symbols.draw(self,"clock",Vector2(853,251),19,SEA)
  Card.label(self,Vector2(877,257),range_caption(metres),SEA,17,240.)
  button(LOWER,"−");button(RAISE,"+")
  Card.caption(self,Rect2(896,272,169,45),Sounding.t("Alt %+.0f m")%draft.y,INK,18)
  if issue!="":contact_label(343,Card.paper(issue),Paper.ROSE,17)
  else:fuel_line(345,helm.f.autopilot.fuel_needed(helm.f,region,R.ORIGINS[region]+draft))
 elif is_detail():
  var item:Dictionary=a.CATALOG[focus]
  if a.pilot_stop(focus):
   var ap=helm.f.autopilot
   fuel_line(237,ap.fuel_needed(helm.f,region,ap.contact_goal(helm.f,focus)),focus)
  contact_label(269,preload("relic_words.gd").site_name(item.name) if item.kind=="relic" else item.name,INK,23)
  var kind:=Card.paper(str(item.get("role",str(item.kind).capitalize())))
  if item.kind=="station" or item.kind=="signal":kind=Card.t(str(item.kind).capitalize())
  if item.kind=="belt":kind=Card.paper("Belt · %d asteroids")%item.plan.rocks.size()
  if item.kind=="wreck":kind=Card.paper("Wreck · %d decks · %d rooms")%[item.plan.decks,item.plan.rooms.size()]
  if item.kind=="island":kind=Card.t("Island")+"  ·  "+(Card.paper("Open pad") if item.has("site") else Card.t("Flyby"))
  if item.kind=="relic":kind=Card.paper("Relic · %d decks · Open pad")%item.decks
  if R.Relics.is_ark(item):kind=Card.paper("Ruins · %d tiers · Open pad")%item.decks
  if item.has("cluster"):kind=str(R.CONTACTS[item.cluster[0]].name)+"  ·  "+Card.paper("Open pad")
  if helm.f.climates.has(focus):
   kind=helm.f.climates[focus].title(a.orbit_time)
   if item.get("site",-1)==12:kind="PvE  ·  "+kind
  contact_label(292,kind,SEA,17)
  var m:=reference().distance_to(a.position_of(focus))
  contact_label(318,range_caption(m),INK,19)
  var survey=a.world.survey
  if survey.active==focus or survey.reports.has(str(focus)) or survey.deferred.has(str(focus)):
   var y:=mini(516,370+51*controls().size())
   survey.draw_grid(self,Rect2(844,y,52,52),focus,helm.f.location,-helm.f.attitude.z)
   label(Vector2(915,y+21),"N ↑",INK,16)
   Card.label(self,Vector2(915,y+45),Sounding.t("Survey chart"),SEA,18,202.)
  if focus==shipment.get("id",-1):
   contact_label(345,Card.paper(shipment.verb)+"   ·   "+shipment.cargo,GOLD,16)
  elif a.world.districts.has(focus) and focus!=a.world.orbital.destination():
   var d:Dictionary=a.world.districts[focus]
   var report:String=helm.f.traffic.port_summary(focus) if region==a.sector else ""
   contact_label(345,report if report!="" else d.tier+"   ·   "+d.title,GOLD,16)
  elif region!=a.sector:contact_label(345,Sounding.t("From jump entry"),DIM,16)
  elif focus==a.world.orbital.destination():
   var job:Dictionary=a.world.orbital.job
   var label:String=a.world.orbital.Pay.OreWords.title(job) if job.family=="mining" else (Card.L.t(job.title,"dock") if job.has("message") else job.title)
   contact_label(345,(Card.L.t("Deliver","passage") if a.world.orbital.ready() else Card.t("Spacewalk"))+"   ·   "+label,GOLD,16)
  elif focus==R.SISKIN:
   var contact:=preload("letter_album.gd").ship_line(a.world.transmission(focus))
   contact_label(345,Card.t("Spacewalk") if a.eva_stop(focus) else contact,DIM,16)
  elif item.has("drift"):contact_label(345,Card.t("Spacewalk")+"   ·   "+item.plan.seams,DIM,16)
  elif R.Relics.is_ark(item) or item.has("cluster"):contact_label(345,helm.f.trails[item.site].title,DIM,16)
  elif item.kind=="relic":contact_label(345,Card.paper("Circuit %d / %d · Open pad") % [helm.f.trails[item.site].power,helm.f.trails[item.site].circuit.size()],DIM,16)
  elif item.has("site"):
   var status:String=helm.f.traffic.port_summary(focus)
   if status!="":contact_label(345,status,DIM,16)
 else:
  var dest:=preview_destination()
  var path:=R.passage(a.sector,dest)
  var summary:=Sounding.t("Tank  %d / 100")%floori(a.fuel)
  if not path.is_empty():
   summary=Card.paper("%d jumps · %d fuel")%[path.size(),path.size()*int(a.JUMP_COST)]
   if path.size()==1:summary=Card.paper("1 jump · %d fuel")%int(a.JUMP_COST)
  contact_label(239,summary,INK,22)
  if path.size()>0:
   contact_label(264,Sounding.t("Next   %s")%R.NAMES[path[0]],GOLD,17)
   var port:int=a.arrival_target if reviewing_course() else R.GATE_CONTACT[dest]
   var entry:Dictionary=a.CATALOG[port]
   var ap=helm.f.autopilot
   if ap.mark_sector==dest or a.pilot_stop(port):
    fuel_line(292,ap.route_fuel(helm.f,dest,port))
   else:contact_label(292,Sounding.t("Tank  %d / 100")%floori(a.fuel),DIM,17)
  else:contact_label(264,Sounding.t("Choose a local destination"),DIM,17)
 if selected<0 and not pointer_pos.is_finite() and not is_detail() and a.route>=0:
  var issues:PackedStringArray=a.drive_blockers("jump")
  var message:String=Sounding.t("Shift ready") if issues.is_empty() else issues[0]
  if a.charge>0:message=Sounding.t("Charging %d%%")%roundi(a.charge/3*100)
  if a.transit>0:message=Sounding.t("In transit")
  contact_label(319,Card.paper(message),GOLD,17)
 var actions:=controls()
 for i in actions.size():button(row(i,actions.size()),actions[i],helm.cursor==i)
 button(PLUS,"+");button(MINUS,"−")
 var hints:=orbit_hints(pad)
 var pair:String=helm.prompts.glyph("tab_pair") if pad else "[ ]"
 hints.push_front(["LS" if pad else Sounding.t("Click"),Sounding.t("Mark" if is_detail() else ("Point" if pad else "Focus"))])
 if is_detail():
  hints.append(["← →",Sounding.t("Height" if editing else "Contact")])
  hints.append([pair,Sounding.t("Region")])
 else:
  hints.append([pair,Sounding.t("Ports")])
  hints.append([helm.prompts.button_name(JOY_BUTTON_LEFT_STICK) if pad else "Home",Sounding.t("Recenter")])
 if actions.size()>1:hints.append(["↑ ↓",Sounding.t("Action")])
 hints.append([confirm_key(),Sounding.t("Confirm")])
 hints.append([tab,Card.t("Places")])
 legend(hints)
 if a.reply_time>0 and a.reply!="":
  var note:=reply_box()
  Paper.card(self,note,Paper.CREAM,18,false)
  var reply:String=Card.paper(a.reply)
  if a.reply in ["Already here","Return to the jump network first"]:reply=Card.t(a.reply)
  if a.reply=="Need %d fuel · Return passage is free"%int(a.JUMP_COST):
   reply=Card.paper("Need %d fuel · Return passage is free")%int(a.JUMP_COST)
  Paper.lines(self,note.grow_individual(-10,-3,-10,-3),reply,17,SEA,800,HORIZONTAL_ALIGNMENT_CENTER)

func range_caption(metres:float)->String:
 var range_text:=Card.t("%.1f km")%(metres/1000.) if metres>=1000. else Card.t("%d m")%roundi(metres)
 return range_text+"   ·   "+R.cruise_time(metres)+" "+Sounding.t("cruise")

func orbit_hints(pad:bool)->Array:
 var hints:Array=[]
 if not pad or not Pointer.steering():hints.append(["RS" if pad else Sounding.t("Drag"),Sounding.t("Orbit")])
 if pad and pointer_enabled():hints.append(switch_hint())
 hints.append([helm.prompts.glyph("category_pair") if pad else Sounding.t("Scroll"),Sounding.t("Zoom")])
 return hints

func tap(p:Vector2) -> void:
 if archive.active:archive.tap(self,p);return
 if PLACES_TAB.has_point(p):show_places(true);return
 if MAP_TAB.has_point(p):show_places(false);return
 if places:
  if BACK.has_point(p):helm.back()
  return
 if BACK.has_point(p):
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
 if not PLOT.has_point(p):return
 if not is_detail() and ((distance>395. and LEGEND.has_point(p)) or (distance>=22. and BAR.has_point(p))):return
 if helm.a.reply_time>0 and helm.a.reply!="" and reply_box().has_point(p):return
 var label_id:=-1
 for key:int in tags:
  if tags[key].has_point(p):
   if key<0 or is_detail():return
   label_id=key
   break
 if not is_detail():
  reset_pointer()
  var id:=label_id if label_id>=0 else nearest(p,19.)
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

# A press belongs to a layer, device and action. Never turn a drag from
# the sky into a command, or a second touch into a second activation.
func press_target(p:Vector2)->String:
 if archive.active:
  return "archive/"+str(archive.index)+"/"+archive.hit(self,p)
 if BACK.has_point(p):return "back/%d/%s/%s"%[remote,pointer_pos.is_finite(),editing]
 if PLACES_TAB.has_point(p):return "places"
 if MAP_TAB.has_point(p):return "map"
 if PLUS.has_point(p):return "zoom+"
 if MINUS.has_point(p):return "zoom-"
 if sounding:
  if PREV.has_point(p):return "signal-"
  if NEXT.has_point(p):return "signal+"
  var options:Array=sounding.actions(self)
  for i in options.size():
   if row(i).has_point(p):return "signal/%d/"%sounding.selected+str(options[i])
 else:
  if remote<0 and not pointer_pos.is_finite():
   if not is_detail():
    if ALL.has_point(p):return "overview"
    if HOME.has_point(p):return "ship"
   if is_detail() and editing:
    if LOWER.has_point(p):return "lower"
    if RAISE.has_point(p):return "raise"
   else:
    if PREV.has_point(p):return "prev"
    if NEXT.has_point(p):return "next"
  if PLOT.has_point(p) and helm.a.reply_time>0 and helm.a.reply!="" and reply_box().has_point(p):return ""
  var names:=controls()
  for i in names.size():
   if row(i,names.size()).has_point(p):return "%d/%d/%d/"%[region,focus,remote]+names[i]
 return "plot" if PLOT.has_point(p) else ""

func pointer(e:InputEvent) -> bool:
 if e.device==InputEvent.DEVICE_ID_EMULATION:return false
 if not (e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag):return false
 var p:=to_ui(e.position)
 if pointer_from_pad and e.device!=Pointer.DEVICE:release_pointer()
 pointer_from_pad=e.device==Pointer.DEVICE
 hover=p if e is InputEventMouse else Vector2.INF
 if composing():
  var back:bool=e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_RIGHT
  if back:finish_typing()
  else:
   var close_area:Rect2=ticket.face.hits.get("back",Rect2()) if ticket.active else BACK
   typing.pointer(self,e,close_area)
  return true
 if ticket.active:return ticket.pointer(self,e)
 if places:return directory.pointer(self,e)
 if e is InputEventMouseButton and e.pressed:
  if e.button_index==MOUSE_BUTTON_RIGHT:
   release_pointer();helm.back();return true
  if not archive.active and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
   reset_pointer()
   zoom(-.22 if e.button_index==MOUSE_BUTTON_WHEEL_UP else .22);return true
 var index:int=e.index if e is InputEventScreenTouch or e is InputEventScreenDrag else -1
 if not down.is_empty() and device!=e.device:return true
 if e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT):
  if e.pressed:
   if down.is_empty():
    dragged=false;device=e.device;pressing=press_target(p)
   else:dragged=true
   down[index]=p
  elif down.has(index):
   var start:Vector2=down[index]
   down.erase(index)
   if not dragged and not e.canceled and start.distance_to(p)<18. and pressing!="" and pressing==press_target(p):tap(p)
  return true
 if (e is InputEventScreenDrag or e is InputEventMouseMotion) and down.has(index):
  var prior:Vector2=down[index]
  if pressing!="plot":
   if p.distance_to(prior)>12.:dragged=true
   return true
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
