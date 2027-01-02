# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Read-only guidance. The pin follows Journal proof, never the pilot's target.
const L=preload("game_language.gd")
const Shore=preload("shore_text.gd")
const Mail=preload("letter_desk.gd")
const Through=preload("orchard_passage.gd")
const Dinner=preload("supper/journal.gd")
const Paper=preload("world_paper.gd")
const GOLD=Color("ffda83")
const MINT=Color("74f4d2")
const LILAC=Color("d4baff")
const INK=Color("0d2532")
var ship
var path:=preload("mission_path.gd").new()
var plaque:=preload("res://addons/avatar/deck_ui.gd").frame(Color("102931e6"),Color.TRANSPARENT,0,0,10,0)
var stop_badge:=Paper.frame(Paper.CREAM,Paper.LINE,0,0,13,1)
var status:=""
var suppressed:=false
var focused:=false
var pointing_pier:=false
var providers:Array=[]
var marker:=Vector3.INF
var caption:=""
var age:=0.
var last_site:=-1
var last_key:=""

func text(source:String)->String:
 return L.t(source,"mission") if ship.desktop_input else source

func _ready():
 path.ship=ship
 mouse_filter=MOUSE_FILTER_IGNORE
 set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 hide()

func available()->bool:
 return (ship.cabin_ready and not (ship.get(&"speech") and ship.speech.visible) and not ship.paused and not ship.suspended_for_focus and not ship.transit_locked
  and not ship.editing and not ship.riding and not ship.foot.wheel and not ship.contact_ring.visible
  and not (ship.training.visible and not (ship.training.intro or ship.training.voyage)) and not ship.dock.visible and not ship.eva.active and not ship.harbour.active and not ship.flight.expedition.away()
  and not ship.crew.seat and not ship.comms.visible and not ship.quick.visible and ship.instruments.page==""
  and not ship.echoes.on_crown() and not ship.computer.visible and not ship.galley.visible
  and not ship.fabricator.visible and not ship.fitting.active and not ship.survey.visible
  and ship.fishing.phase==ship.fishing.Phase.AWAY and not ship.mine.active and not ship.garden.active)

func _process(delta:float):
 if not available() or (ship.flight.market and ship.flight.market.modal):
  if pointing_pier:
   pointing_pier=false;marker=Vector3.INF;path.reset()
  hide();age=0.;return
 var site:int=ship.passage_site() if ship.outside else -1
 var tracker=ship.job_tracker
 var key:String=ship.store.tracked_job
 var job:Dictionary=tracker.current if key!="" and tracker.key==key and tracker.pilot_id==ship.profile else {}
 if ship.training.voyage:
  var guide:Dictionary=ship.training.trip.waypoint()
  if not guide.is_empty():job=guide
 if last_site!=site or last_key!=key or age<=0:
  age=.4;last_site=site;last_key=key
  providers.clear()
  if site>=0 and not ship.crew.bridge.guest:givers(site)
 age-=delta
 path.reset()
 caption="";status="";suppressed=false
 var pier:=false
 var stop:=path.local_stop()
 focused=key!="" or not job.is_empty() or stop!=""
 if stop!="":
  marker=path.from_map(stop)
  if stop=="berth" and ship.visit_berth()!=ship.flight.berth:status=transport_hint()
 elif not job.is_empty():marker=objective(job)
 elif not focused and site>=0 and ship.companion.pier_goal():
  marker=remembered_pier()
  pier=marker.is_finite()
 else:marker=Vector3.INF
 if ship.outside and ship.kit.visible and ship.kit.current_mark.is_finite() and (ship.kit.current_warning or ship.kit.guided_sample!="" or job.has("sample")):suppressed=true
 if not path.manual and tracker.quiet_deck():suppressed=true
 visible=not suppressed and (marker.is_finite() or not focused and not providers.is_empty())
 pointing_pier=pier and visible and is_visible_in_tree()
 if visible:queue_redraw()

# A remembered pier is a local suggestion. Never replace a pending pin,
# even before its coordinates arrive, or change the player's course.
func remembered_pier()->Vector3:
 var a=ship.flight.avionics
 if a.route>=0 or a.arrival_target>=0 or a.itinerary.active():return Vector3.INF
 if ship.training.voyage or ship.training.lesson!="" or ship.training.visible:return Vector3.INF
 if not ship.kit.available() or ship.kit.guided_sample!="" or ship.kit.current_mark.is_finite():return Vector3.INF
 var trail=ship.island_trail()
 if trail and trail.destination>=0:return Vector3.INF
 path.step=Shore.t(ship,"Fish from pier")
 return path.toward(path.station("fish"))

func offer(node,colour:Color,offset:=1.56,deliver:=false):
 if is_instance_valid(node) and node.is_visible_in_tree():
  providers.append({"point":node.global_position+Vector3.UP*offset,"node":node,"height":offset,"ink":colour,"deliver":deliver})

func freight_available(site:int)->bool:
 var pc=ship.computer
 if pc.use_shared_freight():
  var feed=pc.captain_freight
  if not feed.ready_manifest or feed.writing or feed.profile!=ship.profile or feed.site!=site or not feed.active.is_empty():return false
  for packet in feed.offers:
   var lot:Dictionary=pc.freight.network(packet)
   if not lot.is_empty() and lot.stage==0 and lot.source==site:return true
  return false
 var w=ship.flight.avionics.world
 if w.cargo_contract()!="":return false
 for job in w.jobs.values():
  if job.phase=="open" and site in [job.source,job.dest]:return true
 return false

func givers(site:int):
 var f=ship.flight
 var w=f.avionics.world
 var berth:int=ship.visit_berth()
 var objects:Dictionary=ship.orchard.objects
 if site==Through.ORCHARD and not Through.journey(w).has("met"):offer(objects.get("met"),GOLD)
 if site==Through.ATOLL and Through.journey(w).has("arrived") and not Through.journey(w).has("thanks"):offer(objects.get("thanks"),GOLD,1.65,true)
 if berth==f.lab.SITE:
  var open:=false
  var hand_in:=false
  for id in ship.survey.JOBS:
   if ship.survey.complete(id):continue
   if not ship.survey.accepted(id):open=true
   elif ship.survey.ready(id):hand_in=true
  if open or hand_in:offer(f.lab.keeper,LILAC,1.65,hand_in)
  var e:Dictionary=w.expedition
  if (e.is_empty() or (e.phase=="done" and e.slot!=int(w.now/w.Trip.SHIFT))) and w.Trip.funding_problem(w,"researcher")=="":
   providers.append({"point":f.lab.to_global(f.lab.FIELD_OFFICE)+Vector3.UP*.65,"ink":MINT,"deliver":false})
 # Follow the person walking behind the dispatch counter, not the building.
 var room=f.station_rooms.get(berth)
 var counter=room.workbench.worker if room and room.workbench else f.quay_workers.get(berth)
 if counter and counter.is_visible_in_tree() and f.berth==berth:
  var chapter=ship.training.trip.payday
  if room and chapter.shipment_here(site) and chapter.facts.get("visits",{}).get(str(site))!="thanks":
   offer(counter.person,MINT,1.65,true)
  elif freight_available(site):offer(counter.person,MINT)
 # The local contact actually has to offer this letter. No badges on idle crew.
 var resident=room.resident if room and f.berth==berth else null
 if resident==null and not objects.has("letters"):return
 for id in Mail.available(w.record,site)[0]:
  var step:int=w.record.post.get(id,{}).get("step",0)
  if step!=0:continue
  var tone:=GOLD if id in Mail.Post.Stories.TALES else MINT
  if ship.orchard.visitor_key==id and objects.has("letters"):offer(objects.letters,tone)
  if is_instance_valid(resident):
   offer(resident,tone)
   break

func transport_hint()->String:
 if not ship.store.recall.is_empty():return "Your ship is on its way."
 if ship.flight.avionics.world.passage.get("phase") in ["visiting","transfer"]:return "Follow your ticket to the ferry pier."
 return "Use local transport or call your ship."

func waiting(note:String)->Vector3:
 status=note
 return Vector3.INF

func objective(job:Dictionary)->Vector3:
 var f=ship.flight
 var a=f.avionics
 var site:int=ship.passage_site()
 if ship.outside and site<0:
  if a.world.Line.travelling(a.world.passage):
   if a.world.now>=a.world.Line.arrival(a.world.passage):
    path.step="Gangway"
    return path.station("ferry_gangway")
   return waiting("In transit. Check your ticket.")
  return waiting("Updating waypoint…")
 if job.has("frontier") or job.has("waybill"):
  # Atlas addresses do not belong to the local contact array. Give the
  # helm back to the pilot without ever plotting a local port for them.
  if ship.walker.seated or ship.fighter.active:return Vector3.INF
  if job.has("frontier") and job.frontier==ship.store.frontier.order and not ship.store.frontier.towing and ship.store.frontier.port(ship):return Vector3.INF
  if not ship.outside:return path.aboard("pilot")
  if f.berth==ship.visit_berth():return path.boarding()
  return Vector3.INF
 if job.has("station"):
  if ship.outside:
   if ship.visit_berth()!=f.berth:status=transport_hint()
   return path.boarding()
  return path.aboard(job.station)
 var goal:int=job.goal
 if job.has("siskin") and goal<0:return Vector3.INF
 if job.has("workshop"):
  if goal<0:return Vector3.INF
  if job.ink=="aboard" and f.mode==f.Mode.BERTH and site==goal:
   if ship.walker.seated:return waiting(preload("workrooms/desk.gd").t("Ship computer · My business"))
   if ship.outside:return path.boarding()
   return path.aboard("computer")
 if goal<0 or goal>=a.CATALOG.size():return waiting("Updating waypoint…")
 if a.transit>0:return waiting("Jump in progress…")
 var spacewalk:bool=(job.has("plan") and not a.world.orbital.ready()) or (job.has("siskin") and a.eva_stop(goal))
 var orbital:bool=spacewalk and a.sector==a.CATALOG[goal].sector and a.range_to(goal)<8.
 if ship.walker.seated or ship.fighter.active:
  if f.mode==f.Mode.BERTH and site==goal:
   if job.has("letter"):return waiting("Journal → Open letter")
   if job.has("lot"):return waiting("Open port services for freight.")
   if not job.key.begins_with("chart/") or a.world.survey.ready():return waiting("Take the boarding lift ashore.")
  if f.mode!=f.Mode.FLYING or orbital:return Vector3.INF
  var sector:int=a.CATALOG[goal].sector
  if sector!=a.sector:
   var legs:Array=a.Regions.passage(a.sector,sector)
   if legs.is_empty():return waiting("Check the route in the atlas.")
   caption=text("Jump")+" · "+str(a.SECTORS[legs[0]])
   return f.to_global(f.location+a.corridor_axis(a.sector,legs[0])*1000.)
  if not a.contact_present(goal):return waiting("Waiting for a signal…")
  var survey=a.world.survey
  if job.key.begins_with("chart/") and goal==survey.active and not survey.ready() and a.range_to(goal)<500:
   return f.to_global(f.location+survey.bearing(f,survey.next_cell()))
  # Leave the selected pad to the existing sight and port controller.
  if not ship.fighter.active and a.target==goal and (f.guiding_to_pad() or ship.instruments.canopy.approach):
   suppressed=true
   if f.clearance()=="Request docking clearance":status="Request docking clearance."
  return f.to_global(a.position_of(goal))
 if ship.outside:
  if site==goal:
   var point:=shore(job)
   if not point.is_finite() and status=="":status="Updating waypoint…"
   return point
  if f.berth==ship.visit_berth():return path.boarding()
  status=transport_hint()
  return path.transport(goal)
 if job.has("letter") and site==goal:
  var room=f.station_rooms.get(f.berth)
  if not (room and is_instance_valid(room.resident)) and job.letter!=ship.orchard.visitor_key:return waiting("Journal → Open letter")
 var leave:bool=(site==goal and not (job.key.begins_with("chart/") and not a.world.survey.ready())) or orbital
 if leave and job.has("lot") and path.freight_stop()=="":leave=false;status="Open port services for freight."
 return path.aboard("dock_lift" if leave else "pilot")

func shore(job:Dictionary)->Vector3:
 var f=ship.flight
 var w=f.avionics.world
 var berth:int=ship.visit_berth()
 var room=f.station_rooms.get(berth)
 if job.has("workshop") and f.workrooms.has(berth):
  path.step=preload("workrooms/desk.gd").t("Packing bench")
  return path.toward(f.workrooms[berth].target())
 if job.has("refit") and room:
  var stop:Vector3=room.desk_point("port_service",room.to_local(ship.walker.global_position))
  if not stop.is_finite():stop=room.SERVICE_COUNTER
  path.step=preload("yard_work/report.gd").t("Lantern shipyard")
  return path.toward(room.to_global(stop))
 if job.has("siskin") and room and is_instance_valid(room.resident) and room.resident.is_visible_in_tree():
  return path.toward(room.resident.global_position)
 if job.has("dinner"):
  path.step=Dinner.t("Gazebo")
  return path.toward(Dinner.waypoint(ship,job))
 if job.has("grass"):
  status=ship.search_scene.heading()
  if ship.search_scene.remaining>0.:caption=text("%d m")%ceili(ship.search_scene.remaining)
  return path.toward(ship.search_scene.waypoint(ship))
 if job.has("sample"):
  var sample=ship.kit.local_sample(job.sample)
  if not is_instance_valid(sample) or ship.kit.exhausted(job.sample):return Vector3.INF
  path.step="Flowers" if job.sample in ship.garden.PLANTS else "Ore seam"
  return path.toward(sample.global_position)
 if job.key in ship.survey.JOBS:
  if berth==f.lab.SITE:
   path.step="Dr. Neri"
   if not is_instance_valid(f.lab.keeper):return Vector3.INF
   return path.toward(path.station("biologist"),"loading_bay")
  if job.key==ship.survey.FISH:
   path.step="Fishing pier"
   if f.fishing_spots.has(berth):return path.toward(path.station("fish"))
  if ship.hare.visible and ship.hare.animal.visible:return path.toward(ship.hare.target())
  return Vector3.INF
 if job.key==Through.CASE:
  var m:=Through.journey(w)
  if job.goal==Through.ATOLL and not m.has("arrived"):
   return waiting(Through.progress(ship,w,m))
  var visit:="thanks" if job.goal==Through.ATOLL else "met"
  var person=ship.orchard.objects.get(visit)
  if not is_instance_valid(person) or not person.is_visible_in_tree():return waiting("Updating waypoint…")
  path.step=Through.t(ship,"Canal garden" if visit=="thanks" else "Sella")
  if visit=="met":
   # The side of the fishing deck has a lip. Reach Reed along the
   # centre of the ramp before turning towards the gardener.
   var pier:Vector3=f.fishing_spots[berth]
   var foot:Vector3=f.to_local(ship.walker.global_position)-pier
   if foot.z< -6. or (foot.z< -4.7 and absf(foot.x)>1.):
    path.step="Fishing pier"
    return f.to_global(pier+Vector3(0,.45,-5.1))
  return path.toward(ship.orchard.focus(visit))
 if job.has("letter"):
  if job.letter==ship.orchard.visitor_key and ship.orchard.objects.has("letters"):return path.toward(ship.orchard.focus("letters"))
  if room and is_instance_valid(room.resident) and room.resident.is_visible_in_tree() and f.berth==berth:
   path.step="Port crew"
   return path.toward(path.station("port_crew"),"loading_bay")
  return waiting("Journal → Open letter")
 if job.key.begins_with("case/"):
  var e:Dictionary=w.expedition
  if e.is_empty():return Vector3.INF
  if e.phase=="ready" or (e.phase=="packed" and e.carrier=="reed"):
   path.step="Ferry pier"
   return path.toward(ship.lines[1].gate_world(job.goal),"pier")
  if job.goal==w.Trip.LAB:return path.toward(path.station("field_office"),"loading_bay")
  var camp=ship.field_camp
  for i in camp.SITES.size():
   if e.phase=="field" and (w.Trip.open_samples(e)&~int(e.samples))&(1<<i):return path.toward(camp.to_global(camp.SITES[i]+Vector3.UP*.25))
  return path.toward(path.station("field_desk"))
 if job.key.begins_with("chart/"):
  if not w.survey.ready():return path.boarding()
  if room and room.survey_desk.is_finite():return path.toward(path.station("survey_desk"),"loading_bay")
 if job.has("lot"):
  if f.berth!=berth:
   status=transport_hint()
   return path.transport()
  if path.freight_stop()=="":status="Open port services for freight.";return path.boarding()
  return path.dispatch()
 if f.island_depots.has(berth):return path.toward(f.to_global(f.island_depots[berth]))
 return Vector3.INF

# The pier can lie exactly behind a lift or an NPC. Keep this optional
# callout clear of the current action, including its controller badge.
static func clear_pier(point:Vector2,action:Rect2,width:float,view:Vector2)->Vector2:
 var span:=Vector2(width*.5+26.,52.)
 if not action.grow_individual(span.x,span.y,span.x,span.y).has_point(point):return point
 var above:=action.position.y-29.
 var below:=action.end.y+56.
 if above>=129.:
  point.y=above if above>190. else above-24.
 elif below<view.y-90.:point.y=below
 else:point.x=clampf(action.end.x+span.x,52.,view.x-52.)
 return point

func _draw():
 var cam:=get_viewport().get_camera_3d()
 if not cam:return
 var u:=clampf(minf(size.x/1280.,size.y/720.),.65,1.6)
 var view:=size/u
 draw_set_transform(Vector2.ZERO,0,Vector2.ONE*u)
 for giver in providers:
  if focused:break
  var point:Vector3=giver.point
  if giver.has("node"):
   if not is_instance_valid(giver.node) or not giver.node.is_visible_in_tree():continue
   point=giver.node.global_position+Vector3.UP*giver.height
  if point.distance_squared_to(ship.walker.global_position)>32.*32. or cam.is_position_behind(point):continue
  if marker.distance_squared_to(point)<1.0:continue
  var xy:=cam.unproject_position(point)/u
  if not Rect2(Vector2(15,25),view-Vector2(30,65)).has_point(xy):continue
  draw_circle(xy,15,INK,true,-1,true)
  draw_circle(xy,12.5,giver.ink,true,-1,true)
  draw_colored_polygon(PackedVector2Array([xy+Vector2(-5,10),xy+Vector2(5,10),xy+Vector2(0,18)]),giver.ink)
  if giver.deliver:draw_string(ThemeDB.fallback_font,xy+Vector2(-10,7),"?",HORIZONTAL_ALIGNMENT_CENTER,20,21,INK)
  else:
   draw_line(xy+Vector2(0,-8),xy+Vector2(0,2),INK,4,true)
   draw_circle(xy+Vector2(0,6),2,INK,true,-1,true)
 if not marker.is_finite():return
 var fly:bool=ship.walker.seated or ship.fighter.active
 var origin:Vector3=ship.fighter.global_position if ship.fighter.active else Vector3.ZERO if fly else ship.walker.global_position
 var distance:=origin.distance_to(marker)
 if not fly:
  if distance<.65:return
  if distance<2.4 and (ship.prompts.strip.visible or ship.prompts.bubble.is_visible_in_tree()) and ship._station()!="":
   var target=ship._station_target(ship._station())
   if target is Vector3 and target.distance_to(marker)<1.4:return
 var ray:=cam.to_local(marker)
 var mid:=view*.5
 var cushion:=Vector2(96 if caption!="" else 50,126 if fly else 93)
 var limit:Vector2=(mid-cushion).max(Vector2(1,1))
 var v:=cam.unproject_position(marker)/u-mid if ray.z<-.01 else Vector2(ray.x,-ray.y).normalized()*view.length()
 if ray.z>=-.01 and v.length_squared()<.001:v=Vector2.DOWN*view.y
 var overshoot:=maxf(absf(v.x)/limit.x,absf(v.y)/limit.y)
 var centre:=mid+v/maxf(1.,overshoot)
 if not fly and overshoot<=1. and not ship.walker.sight.active and absf(centre.x-mid.x)<86.:
  # The pilot often stands directly between the camera and the next door.
  # Only lift the screen marker. Keep the bearing and distance in world space.
  var crown:Vector3=origin+Vector3.UP*(ship.walker.AVATAR_EYE_HEIGHT+.44)
  if not cam.is_position_behind(crown):
   var top:=cam.unproject_position(crown).y/u
   centre.y=minf(centre.y,maxf(top-23.,148.))
 if centre.x<440. and centre.y<164. and (ship.job_tracker.visible or ship.training.visible):
  centre.y=214. if ship.training.visible else 159.
 var label:String=caption
 if label=="":label=text("%.1f km")%(distance/1000.) if distance>=1000 else text("%d m")%maxi(1,roundi(distance))
 if not fly and path.step!="":
  var vertical:="↑ " if path.floor_change>0 else ("↓ " if path.floor_change<0 else "")
  label=vertical+text(path.step)+" · "+label
 var font:Font=ship.training.trip.font()
 var width:=font.get_string_size(label,0,-1,16).x
 if pointing_pier and ship.prompts.bubble.is_visible_in_tree():
  var action:Rect2=ship.prompts.bubble.get_global_rect()
  var local:=Rect2((action.position-global_position)/u,action.size/u)
  centre=clear_pier(centre,local,width,view)
 if overshoot>1:
  var tip:=v.normalized()
  var side:=tip.orthogonal()*5.
  draw_colored_polygon(PackedVector2Array([centre+tip*21,centre+tip*14+side,centre+tip*14-side]),GOLD)
 var shape:=PackedVector2Array([centre+Vector2.UP*10,centre+Vector2.RIGHT*10,centre+Vector2.DOWN*10,centre+Vector2.LEFT*10,centre+Vector2.UP*10])
 draw_polyline(shape,INK,5.,true)
 draw_polyline(shape,GOLD,2.6,true)
 var pos:=centre+Vector2(-width*.5,-25. if centre.y>190. else 39.)
 if not fly and pos.y>=mid.y-42. and pos.y<view.y-86.:
  if centre.x<mid.x:pos.x=minf(pos.x,mid.x-85.-width)
  else:pos.x=maxf(pos.x,mid.x+85.)
 pos.x=clampf(pos.x,16.,view.x-width-16.)
 draw_style_box(plaque if fly else stop_badge,Rect2(pos+Vector2(-9,-19),Vector2(width+18,26)))
 draw_string(font,pos,label,0,-1,16,GOLD if fly else Paper.HEAD)
