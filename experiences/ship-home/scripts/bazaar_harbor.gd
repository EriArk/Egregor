# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Ground coordinates relative to the original captain berth, not the island centre.
const Hulls=preload("res://scripts/traffic_hulls.gd")
const Resident=preload("res://scripts/port_resident.gd")
const SpeakingAnchor=preload("conversations/aboard.gd").Rider
const FREIGHT:=Vector3(-14,0,-13)
const SHUTTLE:=Vector3(2,0,19)
const TOWER:=Vector3(12.6,0,7.3)
const DESKS:={"harbor_control":Vector3(9.9,0,7.3),"quay_freight":Vector3(-7.4,0,-10.5),"quay_shuttle":Vector3(7.1,0,14.8)}
const TRIM:=Color("f5e3be")
const TEAL:=Color("27857f")
const MINT:=Color("68f6df")
const LIGHT:=Color("fff0ae")
const OCHRE:=Color("ec9253")
const STEEL:=Color("324357")
const SEA:=Color("1c5263")
var flight
var art:ShipInterior
var floor_body:=StaticBody3D.new()
var shuttle:=Node3D.new()
var tug:=Node3D.new()
var beacon:=Node3D.new()
var baggage:=Node3D.new()
var crew:Array[Node3D]=[]
var dispatcher:Node3D
var service_time:=0.
var ready_for_duty:=false
var duty_active:=true
var pilot:Node3D
var berths:Dictionary={}

# The parked hull blocks the pedestrian layer. Release its footprint only once
# clear. On approach, leave the craft hovering until a pedestrian steps away.
func berth(p:Vector3,extent:Vector3) -> void:
 var guard:=CollisionShape3D.new()
 var box:=BoxShape3D.new();box.size=extent
 guard.shape=box;guard.disabled=true
 floor_body.add_child(guard);guard.position=p+Vector3.UP*1.13
 berths[p]=guard

func approach(p:Vector3,ship:Node3D,next:Vector3,dt:float) -> void:
 var guard:CollisionShape3D=berths[p]
 if next.y<5. and guard.disabled:
  if pilot and pilot.global_position.distance_squared_to(to_global(p))<5.*5.:
   next.y=5.
  elif ship.position.y>next.y:
   next.y=move_toward(ship.position.y,next.y,dt*6.)
 var lifted:=next.y>2.8
 if guard.disabled!=lifted:guard.set_deferred("disabled",lifted)
 ship.position=next

func obstruction(p:Vector3,extent:Vector3) -> void:
 var collider:=CollisionShape3D.new()
 var box:=BoxShape3D.new();box.size=extent
 collider.shape=box;floor_body.add_child(collider);collider.position=p

func pad(p:Vector3,r:float,paint:Color,code:String) -> void:
 var captain:=code=="A"
 var y:=.018 if captain else .086
 if not captain:
  art.cylinder(self,p-Vector3.UP*.6,r,1.28,STEEL,r+.2)
  art.cylinder(self,p+Vector3.UP*.055,r,.05,SEA)
  art.cylinder(self,p+Vector3.UP*.068,r-.34,.03,STEEL)
  var bounds:=CollisionShape3D.new()
  var shape:=CylinderShape3D.new();shape.radius=r;shape.height=1.06
  bounds.shape=shape;floor_body.add_child(bounds);bounds.position=p+Vector3.DOWN*.45
  # Give flight assistance clearance around the working flight stands.
  flight.solid(flight.BERTHS[flight.building_berth]+p+Vector3.UP*(flight.GROUND_Y+1.4),Vector3(r*2.,3.,r*2.))
 for i in 32:
  var a:=TAU*i/32.
  var v:=Vector3(sin(a),0,cos(a))
  var w:=Vector3(sin(a+.162),0,cos(a+.162))
  art.beam(self,p+v*(r-.48)+Vector3.UP*y,p+w*(r-.48)+Vector3.UP*y,.047,paint,i%4==0)
  if not captain:
   art.beam(self,p+v*(r-.93)+Vector3.UP*y,p+w*(r-.93)+Vector3.UP*y,.028,TRIM)
  if i%4==2:
   var inset:=p+v*(r-.27)+Vector3.UP*y
   art.cylinder(self,inset,.19,.09,SEA,.15)
   art.cylinder(self,inset+Vector3.UP*.068,.118,.064,LIGHT).material_override=art.material(LIGHT,true)
 for i in 2:
  var mark:=Label3D.new();add_child(mark)
  mark.position=p+Vector3.UP*(y+.028)+Vector3.BACK*((r-1.86)*(1 if i==0 else -1))
  mark.text=code;mark.rotation=Vector3(-PI/2,PI*i,0);mark.pixel_size=.014;mark.font_size=110
  mark.modulate=TRIM;mark.outline_size=0;mark.visibility_range_end=140
  mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func lane(a:Vector3,b:Vector3,paint:Color) -> void:
 var v:=a.direction_to(b);var side:=v.cross(Vector3.UP)
 var count:=ceili(a.distance_to(b)/1.1)
 for i in count:
  var p:=a.lerp(b,(i+.5)/count)
  var slab:=art.box(self,p-Vector3.UP*.102,Vector3(2.06,.256,a.distance_to(b)/count+.018),Color("64737a"))
  slab.rotation.y=atan2(v.x,v.z)
  for s:float in [-1.,1.]:
   art.beam(self,p+side*.89*s-v*.38+Vector3.UP*.04,p+side*.89*s+v*.38+Vector3.UP*.04,.032,paint,i%3==0)

func tower() -> void:
 # Raised glass gallery over a public service window, with a rotating roof aerial.
 for row in [[.08,2.35,.22,STEEL,2.35],[.31,2.14,.25,TEAL,2.02],[1.5,1.82,2.2,TRIM,1.65],
  [2.72,1.68,.42,TEAL,2.54],[3.04,2.61,.27,STEEL,2.64],[3.23,2.58,.13,OCHRE,2.58],
  [3.94,2.28,1.33,SEA,2.58],[4.71,2.88,.2,TRIM,2.8],[4.97,2.74,.34,TEAL,2.18],
  [5.19,2.,.16,STEEL,1.85],[5.42,.82,.44,TRIM,.65]]:
  art.cylinder(self,TOWER+Vector3.UP*row[0],row[1],row[2],row[3],row[4])
 for i in 16:
  var a:=TAU*(i+.5)/16
  var ray:=Vector3(sin(a),0,cos(a))
  art.beam(self,TOWER+ray*2.26+Vector3.UP*3.28,TOWER+ray*2.6+Vector3.UP*4.63,.067,TRIM)
  if i%2==0:
   var hook:=TOWER+ray*2.57+Vector3.UP*3.22
   art.beam(self,hook,hook+ray*.08,.12,LIGHT,true)
  art.beam(self,TOWER+ray*1.83+Vector3.UP*.36,TOWER+ray*1.7+Vector3.UP*2.56,.067,TEAL)
 art.box(self,TOWER+Vector3(-1.8,1.43,0),Vector3(.31,1.76,2.45),STEEL)
 art.box(self,TOWER+Vector3(-1.87,2.38,0),Vector3(1.78,.14,3.3),OCHRE)
 art.label(self,"BAZAAR   /   PORT",TOWER+Vector3(-1.97,1.94,0),-PI/2,43,TRIM)
 art.box(self,TOWER+Vector3(-2.52,.109,0),Vector3(.86,.22,2.3),STEEL)
 art.box(self,TOWER+Vector3(-3.17,.29,0),Vector3(.53,.59,2.55),TEAL)
 art.box(self,TOWER+Vector3(-3.17,.62,0),Vector3(.62,.085,2.66),TRIM)
 art.box(self,TOWER+Vector3(-3.24,.74,.64),Vector3(.22,.24,.61),STEEL)
 art.box(self,TOWER+Vector3(-3.36,.75,.64),Vector3(.04,.13,.47),MINT,false,true)
 obstruction(TOWER+Vector3.UP*2.4,Vector3(3.76,4.85,3.76))
 obstruction(TOWER+Vector3(-2.61,.44,0),Vector3(1.71,.91,2.6))
 flight.solid(flight.BERTHS[flight.building_berth]+TOWER+Vector3.UP*(flight.GROUND_Y+3.6),Vector3(5.7,7.2,5.7))

func service_cart(p:Vector3,paint:Color) -> void:
 art.box(self,p+Vector3.UP*.32,Vector3(1.6,.38,.84),paint)
 art.box(self,p+Vector3.UP*.51,Vector3(1.69,.08,.89),TRIM)
 for s:float in [-1.,1.]:
  for t:float in [-1.,1.]:
   art.cylinder(self,p+Vector3(.51*s,.17,.38*t),.18,.14,STEEL).rotation.x=PI*.5
  art.box(self,p+Vector3(.41*s,.78,0),Vector3(.68,.47,.71),SEA)
  art.box(self,p+Vector3(.41*s,.95,0),Vector3(.7,.08,.73),LIGHT)
 obstruction(p+Vector3.UP*.5,Vector3(1.63,1,.86))

func build(f) -> void:
 flight=f;art=f.art
 floor_body.collision_layer=f.WALK_LAYER;floor_body.collision_mask=0;add_child(floor_body)
 pad(Vector3.ZERO,9,MINT,"A")
 pad(FREIGHT,6.3,OCHRE,"B")
 pad(SHUTTLE,6.25,MINT,"C")
 berth(FREIGHT,Vector3(5.45,2.,4.75))
 berth(SHUTTLE,Vector3(5.15,1.75,3.15))
 lane(Vector3(-6,0,-6),Vector3(-9.6,0,-9),OCHRE)
 lane(Vector3(1,0,8.5),Vector3(1.4,0,13.35),MINT)
 lane(Vector3(6.8,0,-3),Vector3(10.5,0,-4.25),TRIM)
 lane(Vector3(6,0,6),Vector3(9.2,0,7.3),LIGHT)
 tower()
 service_cart(Vector3(-6.9,0,-11.45),OCHRE)
 service_cart(Vector3(8.,0,15.38),TEAL)
 for code:String in ["quay_freight","quay_shuttle"]:
  var v:Vector3=DESKS[code]+Vector3(1.15,0,0)
  var label:="B   /   CARGO" if code=="quay_freight" else "C   /   MARKET"
  var angle:=.55 if code=="quay_freight" else -2.56
  art.cylinder(self,v+Vector3.UP*.94,.064,1.88,STEEL)
  art.box(self,v+Vector3.UP*1.73,Vector3(1.94,.46,.12),SEA).rotation.y=angle
  art.label(self,label,v+Vector3.UP*1.73+Vector3.BACK.rotated(Vector3.UP,angle)*.067,angle,42,TRIM)

# Moving pieces must be added after the island's static geometry is merged.
func open() -> void:
 add_child(beacon);beacon.position=TOWER+Vector3.UP*5.6
 art.cylinder(beacon,Vector3.UP*.64,.075,1.28,STEEL)
 art.box(beacon,Vector3.UP*.86,Vector3(2.53,.48,.23),TRIM)
 art.box(beacon,Vector3(0,.86,.14),Vector3(2.17,.27,.05),TEAL)
 art.cylinder(beacon,Vector3.UP*1.4,.115,.22,OCHRE).material_override=art.material(OCHRE,true)
 add_child(shuttle);add_child(tug);add_child(baggage)
 Hulls.vessel(shuttle,art,"Courier");Hulls.vessel(tug,art,"Freighter")
 shuttle.scale=Vector3.ONE*.82;tug.scale=Vector3.ONE*.83
 art.box(baggage,Vector3.UP*.2,Vector3(.63,.41,.65),OCHRE)
 art.box(baggage,Vector3.UP*.43,Vector3(.66,.06,.68),TRIM)
 for unit in [shuttle,tug,beacon,baggage]:await art.batch_static(unit)
 for key:String in DESKS:
  var agent:Node3D=SpeakingAnchor.new() if key=="harbor_control" else Node3D.new()
  add_child(agent);crew.append(agent)
  if key=="harbor_control":dispatcher=agent
  agent.position=DESKS[key]+Vector3.UP*(.22 if key=="harbor_control" else 0.)
  agent.rotation.y=-PI/2 if key=="harbor_control" else (.63 if key=="quay_freight" else -2.66)
  var uniform:Color=TRIM if key=="harbor_control" else (OCHRE if key=="quay_freight" else TEAL)
  Resident.dress(agent,"Kimono_Female" if key=="harbor_control" else ("OldClassy_Male" if key=="quay_freight" else "Casual_Female"),uniform,Resident.STAFF_HEIGHT,"harbor/"+key)
 ready_for_duty=true

# The desk remains usable while the resident or the rig is out of view.
func on_dispatch_duty()->bool:
 if not ready_for_duty or not duty_active or is_queued_for_deletion():return false
 if not is_instance_valid(dispatcher) or dispatcher.is_queued_for_deletion() or dispatcher.get_parent()!=self:return false
 var citizen:=dispatcher.get_node_or_null("Chubrik") as Resident.Citizen
 return is_instance_valid(citizen) and not citizen.is_queued_for_deletion() and is_instance_valid(citizen.head) \
  and citizen.head.is_visible_in_tree() and nearby(dispatcher.global_position)=="harbor_control"

func nearby(p:Vector3) -> String:
 for key:String in DESKS:
  if p.distance_to(to_global(DESKS[key]))<1.9:return key
 return ""

func _process(dt:float) -> void:
 if not ready_for_duty or not is_visible_in_tree():return
 var camera:=get_viewport().get_camera_3d()
 var near:=camera!=null and camera.global_position.distance_squared_to(global_position)<105*105
 if duty_active!=near:
  duty_active=near
  for member in crew:
   if not is_instance_valid(member):continue
   member.visible=near;member.process_mode=Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED
 var world=flight.avionics.world
 var t:float=world.now+world.fraction
 beacon.rotation.y=fmod(t*1.3,TAU)
 # The small cargo lighter links B to the high freight cradle. It moves no
 # ledger balances. Only the existing dispatch simulation can sign a receipt.
 var id:int=flight.Regions.BAZAAR_CONTACT
 var report:Dictionary=flight.traffic.port_status(id)
 var busy:bool=report.occupied>0 if not report.is_empty() else not world.ports[str(id)].queue.is_empty()
 service_time=move_toward(service_time,1. if busy else 0.,dt*.23)
 var climb:=smoothstep(0.,1.,service_time)
 var at:=FREIGHT+Vector3.UP*1.19
 var high:Vector3=world.MOORING-Vector3.UP*(flight.GROUND_Y+4.)
 var lift:=Vector3(at.x,lerpf(at.y,high.y,smoothstep(0.,.64,climb)),at.z)
 approach(FREIGHT,tug,lift.lerp(high,smoothstep(.64,1.,climb)),dt)
 baggage.visible=busy and near
 baggage.position=Vector3(-7,0,-11).lerp(Vector3(-10.4,.12,-12.8),.5-.5*cos(t*1.45))
 # An island shuttle circles back to C each minute, with a boarding stop.
 var phase:=fmod(t,60.)
 var airborne:=smoothstep(18,26,phase)*(1.-smoothstep(51,59,phase))
 var loop:=TAU*clampf((phase-22.)/33.,0,1)
 var destination:=SHUTTLE+Vector3(35*sin(loop)*airborne,1.08+airborne*29,34*(1.-cos(loop))*airborne)
 approach(SHUTTLE,shuttle,destination,dt)
 shuttle.rotation.y=-PI/2-loop
