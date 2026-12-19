# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Read-only guidance. The pin follows Journal proof, never the pilot's target.
const Mail=preload("letter_desk.gd")
const Through=preload("orchard_passage.gd")
const GOLD=Color("ffda83")
const MINT=Color("74f4d2")
const LILAC=Color("d4baff")
const INK=Color("0d2532")
var ship
var providers:Array=[]
var marker:=Vector3.INF
var caption:=""
var age:=0.
var last_site:=-1
var last_key:=""

func _ready():
 mouse_filter=MOUSE_FILTER_IGNORE
 set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 hide()

func available()->bool:
 return (ship.cabin_ready and not ship.paused and not ship.suspended_for_focus and not ship.transit_locked
  and not ship.editing and not ship.riding and not ship.foot.wheel and not ship.contact_ring.visible
  and not (ship.training.visible and not ship.training.intro) and not ship.dock.visible and not ship.eva.active and not ship.harbour.active and not ship.flight.expedition.away()
  and not ship.crew.seat and not ship.comms.visible and not ship.quick.visible and ship.instruments.page==""
  and not ship.echoes.on_crown() and not ship.computer.visible and not ship.galley.visible
  and not ship.fabricator.visible and not ship.fitting.active and not ship.survey.visible
  and ship.fishing.phase==ship.fishing.Phase.AWAY and not ship.mine.active and not ship.garden.active)

func _process(delta:float):
 if not available() or (ship.flight.market and ship.flight.market.modal):
  hide();age=0.;return
 var site:int=ship.passage_site() if ship.outside else -1
 var tracker=ship.job_tracker
 var key:String=ship.store.tracked_job
 var job:Dictionary=tracker.current if key!="" and tracker.key==key and tracker.pilot_id==ship.profile else {}
 age-=delta
 if last_site!=site or last_key!=key or age<=0:
  age=.4;last_site=site;last_key=key
  providers.clear()
  if site>=0 and not ship.crew.bridge.guest:givers(site)
 caption=""
 marker=objective(job) if not job.is_empty() else Vector3.INF
 visible=marker.is_finite() or not providers.is_empty()
 if visible:queue_redraw()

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
 if berth==f.lab.SITE:
  var open:=false
  var hand_in:=false
  for id in ship.survey.JOBS:
   if ship.survey.complete(id):continue
   if not ship.survey.accepted(id):open=true
   elif ship.survey.ready(id):hand_in=true
  if open or hand_in:offer(f.lab.keeper,LILAC,1.65,hand_in)
  var e:Dictionary=w.expedition
  if (e.is_empty() or (e.phase=="done" and e.slot!=int(w.now/w.Trip.SHIFT))) and w.Trip.budget(w)>=w.Trip.grant({"role":"researcher","phase":"ready","carrier":"reed"}):
   providers.append({"point":f.lab.to_global(f.lab.FIELD_OFFICE)+Vector3.UP*.65,"ink":MINT,"deliver":false})
 # Follow the person walking behind the dispatch counter, not the building.
 var room=f.station_rooms.get(berth)
 var counter=room.workbench.worker if room and room.workbench else f.quay_workers.get(berth)
 if counter and counter.is_visible_in_tree() and f.berth==berth and freight_available(site):
  offer(counter.person,MINT)
 # The local contact actually has to offer this letter. No badges on idle crew.
 var resident=room.resident if room and f.berth==berth else null
 if resident==null and not objects.has("letters"):return
 for id in Mail.available(w.record,site)[0]:
  var step:int=w.record.post.get(id,{}).get("step",0)
  if step!=0:continue
  var tone:=GOLD if id in Mail.Post.Stories.TALES else MINT
  if ship.orchard.visitor_key==id and objects.has("letters"):offer(objects.letters,tone)
  if resident!=null:
   offer(resident,tone)
   break

func objective(job:Dictionary)->Vector3:
 var goal:int=job.goal
 var f=ship.flight
 var a=f.avionics
 if goal<0 or goal>=a.CATALOG.size() or a.transit>0:return Vector3.INF
 var site:int=ship.passage_site()
 var orbital:bool=job.has("plan") and not a.world.orbital.ready() and a.sector==a.CATALOG[goal].sector and a.range_to(goal)<8.
 if ship.walker.seated or ship.fighter.active:
  if f.mode!=f.Mode.FLYING or orbital:return Vector3.INF
  var sector:int=a.CATALOG[goal].sector
  if sector!=a.sector:
   var legs:Array=a.Regions.passage(a.sector,sector)
   if legs.is_empty():return Vector3.INF
   caption="Jump · "+str(a.SECTORS[legs[0]])
   return f.to_global(f.location+a.corridor_axis(a.sector,legs[0])*1000.)
  if not a.contact_present(goal):return Vector3.INF
  var survey=a.world.survey
  if job.key.begins_with("chart/") and goal==survey.active and not survey.ready() and a.range_to(goal)<500:
   return f.to_global(f.location+survey.bearing(f,survey.next_cell()))
  return f.to_global(a.position_of(goal))
 if ship.outside:
  if site<0:return Vector3.INF
  if site==goal:return shore(job)
  if f.berth==ship.visit_berth():return ship._station_target("dock_lift")
  var pier:int=a.world.Line.pier_for(site)
  if pier>=0:return ship.lines[pier].gate_world(site)
  if f.island_depots.has(ship.visit_berth()):return f.to_global(f.island_depots[ship.visit_berth()])
  return Vector3.INF
 var lower:bool=ship.walker.position.y<ship.Art.LOWER_Y*.5
 var leave:bool=(site==goal and not (job.key.begins_with("chart/") and not a.world.survey.ready())) or orbital
 if lower!=leave:return Vector3(ship.Art.LIFT.x,ship.Art.LOWER_Y if lower else 0.,ship.Art.LIFT.y)+Vector3.UP*.25
 return ship._station_target("dock_lift" if leave else "pilot")

func shore(job:Dictionary)->Vector3:
 var f=ship.flight
 var w=f.avionics.world
 var berth:int=ship.visit_berth()
 var room=f.station_rooms.get(berth)
 if job.key in ship.survey.JOBS:
  if berth==f.lab.SITE:return ship._station_target("biologist")
  if job.key==ship.survey.FISH:return ship._station_target("fish")
  if ship.hare.visible and ship.hare.animal.visible:return ship.hare.target()
  return Vector3.INF
 if job.key==Through.CASE and ship.orchard.objects.has("met"):return ship.orchard.focus("met")
 if job.has("letter"):
  if job.letter==ship.orchard.visitor_key and ship.orchard.objects.has("letters"):return ship.orchard.focus("letters")
  if room and room.resident and f.berth==berth:return ship._station_target("port_crew")
  # On a pier without a representative, the letter is read directly in Journal.
  return Vector3.INF
 if job.key.begins_with("case/"):
  var e:Dictionary=w.expedition
  if e.is_empty():return Vector3.INF
  if e.phase=="ready" or (e.phase=="packed" and e.carrier=="reed"):return ship.lines[1].gate_world(job.goal)
  if job.goal==w.Trip.LAB:return ship._station_target("field_office")
  var camp=ship.field_camp
  for i in camp.SITES.size():
   if e.phase=="field" and (int(e.need)&~int(e.samples))&(1<<i):return camp.to_global(camp.SITES[i]+Vector3.UP*.25)
  return ship._station_target("field_desk")
 if job.key.begins_with("chart/"):
  if not w.survey.ready():return ship._station_target("dock_lift")
  if room and room.survey_desk.is_finite():return ship._station_target("survey_desk")
 if job.has("lot"):
  if room and room.workbench:return ship._station_target("loading_bay")
  if f.quay_desks.has(berth):return f.to_global(f.quay_desks[berth])
 if f.island_depots.has(berth):return f.to_global(f.island_depots[berth])
 return Vector3.INF

func _draw():
 var cam:=get_viewport().get_camera_3d()
 if not cam:return
 var u:=clampf(minf(size.x/1280.,size.y/720.),.65,1.6)
 var view:=size/u
 draw_set_transform(Vector2.ZERO,0,Vector2.ONE*u)
 for giver in providers:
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
 if not fly and distance<1.15:return
 var ray:=cam.to_local(marker)
 var mid:=view*.5
 var cushion:=Vector2(96 if caption!="" else 50,126 if fly else 93)
 var limit:Vector2=(mid-cushion).max(Vector2(1,1))
 var v:=cam.unproject_position(marker)/u-mid if ray.z<-.01 else Vector2(ray.x,-ray.y).normalized()*view.length()
 if ray.z>=-.01 and v.length_squared()<.001:v=Vector2.DOWN*view.y
 var overshoot:=maxf(absf(v.x)/limit.x,absf(v.y)/limit.y)
 var centre:=mid+v/maxf(1.,overshoot)
 if overshoot>1:
  var tip:=v.normalized()
  var side:=tip.orthogonal()*5.
  draw_colored_polygon(PackedVector2Array([centre+tip*21,centre+tip*14+side,centre+tip*14-side]),GOLD)
 var shape:=PackedVector2Array([centre+Vector2.UP*10,centre+Vector2.RIGHT*10,centre+Vector2.DOWN*10,centre+Vector2.LEFT*10,centre+Vector2.UP*10])
 draw_polyline(shape,INK,5.,true)
 draw_polyline(shape,GOLD,2.6,true)
 var text:String=caption if caption!="" else ship.flight.Regions.range_text(distance)
 var font:=ThemeDB.fallback_font
 var width:=font.get_string_size(text,0,-1,16).x
 var pos:=centre+Vector2(-width*.5,-21 if v.y>0 else 32)
 draw_string_outline(font,pos,text,0,-1,16,5,INK)
 draw_string(font,pos,text,0,-1,16,GOLD)
