# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Visual parts on two existing hardpoints. Nothing on the reserve station
## or the neighbouring reader is parented to a moving slide.
const Kit=preload("res://scripts/wayfarer_engine_kit.gd")
const FLOOR_DISTANCE:=1.94
const SILL_Y:=-2.58
const BERTH_Z:=3.94
const OUT_Z:=6.427
const TURN:=Basis(Vector3.UP,PI)
const BASE:="res://assets/wayfarer/"
var kit:=Kit.new()
var field:=Kit.new(true)
var home
var frames:Array[Node3D]=[]
var slides:Array[Node3D]=[]
var plugs:Array[Node3D]=[]
var shaft:Node3D
var liner:Node3D
var rail:Node3D
var fence:StaticBody3D
var trolley:Node3D
var claws:Array[Node3D]=[]
var lamp:OmniLight3D
var moving:Node3D
var index:=-1
var aperture:=0.
var contained:=true

func _node(parent:Node3D, label:String) -> Node3D:
 var group:=Node3D.new()
 group.name=label
 parent.add_child(group)
 return group

func bind(ship) -> void:
 home=ship
 var bays=ship.studio.mission_deck
 for base:Node3D in [bays.buggy_mount,bays.fighter_mount]:
  var lead:=_node(base,"PowerCoupler")
  var jet:bool=base==bays.fighter_mount
  lead.position=Vector3(.47 if jet else 0.,.764 if jet else .646,-1.695 if jet else -1.647)
  kit.fit(lead,"Connector",preload(BASE+"_plug.res"))
  frames.append(base)
  slides.append(base.get_node("Sled"))
  plugs.append(lead)
  var vehicle:Node3D=bays.parked_fighter if jet else bays.parked_buggy
  vehicle.visibility_changed.connect(_couple.bind(vehicle,lead))
  _couple(vehicle,lead)
 # A closed liner and a single set of actuators travel between the two
 # sockets. Their anchors, rather than the meshes, own transient visibility.
 shaft=_node(home.cabin,"LoaderWell")
 liner=kit.fit(shaft,"Cassette",preload(BASE+"_well.res"))
 rail=_node(shaft,"Railing")
 kit.fit(rail,"Rail",preload(BASE+"_gate.res"))
 fence=StaticBody3D.new()
 fence.collision_mask=0;fence.collision_layer=0
 shaft.add_child(fence)
 var shape:=CollisionShape3D.new()
 var block:=BoxShape3D.new()
 block.size=Vector3(2.79,1.1,3.018)
 shape.shape=block;shape.position.y=.55;fence.add_child(shape)
 shaft.hide()
 trolley=_node(home.exterior,"CaptureFrame")
 field.fit(trolley,"Rails",preload(BASE+"_trolley.res"))
 for side in [-1,1]:
  var hinge:=_node(trolley,"SkiPort" if side<0 else "SkiStarboard")
  hinge.position=Vector3(.37*side,.183,0.)
  var foot:=field.fit(hinge,"Shoe",preload(BASE+"_talon.res"))
  foot.scale.x=side
  claws.append(hinge)
 for mesh:MeshInstance3D in trolley.find_children("*","MeshInstance3D",true,false):
  mesh.layers=home.Exterior.OWNER_HULL_LAYER
 trolley.hide()
 lamp=OmniLight3D.new()
 home.exterior.add_child(lamp)
 lamp.name="BayFlood"
 lamp.position=Vector3(0,-.775,5.275)
 lamp.light_color=Color("ffe1b6")
 lamp.light_specular=.56
 lamp.omni_range=4.55
 lamp.light_cull_mask=home.Exterior.OWNER_HULL_LAYER|1
 lamp.layers=home.Exterior.OWNER_HULL_LAYER
 lamp.hide()

func _couple(parked:Node3D,lead:Node3D) -> void:
 lead.visible=parked.visible

func blocked(ground:bool, ignore_driver:=false) -> bool:
 var frame:=frames[0 if ground else 1]
 if not ignore_driver and not home.outside and _in_path(frame,home.walker.global_position):return true
 for actor in home.crew.bridge.visitors.actors.values():
  if not actor.shore and _in_path(frame,actor.root.global_position):return true
 for obj:Node3D in home.furnishings.get_children():
  var p:=frame.to_local(obj.global_position)
  if p.y<-.1 or p.y>2.22 or obj.has_meta(&"picture_size"):continue
  var ext:Vector2=home.art.footprint(obj.get_meta("item"))*.5
  var side:=Vector2(absf(obj.basis.x.x)*ext.x+absf(obj.basis.z.x)*ext.y,absf(obj.basis.x.z)*ext.x+absf(obj.basis.z.z)*ext.y)
  if absf(p.x)<1.34+side.x and absf(p.z)<1.5+side.y:return true
 return false

func _in_path(frame:Node3D, point:Vector3) -> bool:
 var p:=frame.to_local(point)
 return p.y>-.26 and p.y<2.27 and absf(p.x)<1.577 and absf(p.z)<1.684

func reserve(ground:bool) -> void:
 index=0 if ground else 1
 var bays=home.studio.mission_deck
 moving=bays.parked_buggy if ground else bays.parked_fighter
 shaft.global_transform=frames[index].global_transform
 shaft.hide()
 moving.hide()
 for body:StaticBody3D in moving.find_children("*","StaticBody3D",true,false):body.collision_layer=0

func _slot(amount:float) -> void:
 if is_equal_approx(amount,aperture):return
 aperture=amount
 if home.art.trim.industrial:return
 home.art.service_finish.set_shader_parameter("apertures",Vector2(amount,0.) if index==0 else Vector2(0.,amount))

func lower(t:float, inbound:bool) -> void:
 # Travel past the port side of the exit tube. At that section the edge
 # of the 2.641 m pallet is at x=-.52, clear of the tube's -.263 limit.
 var guard:=smoothstep(0.,.295,t)*(1.-smoothstep(1.63,1.88,t))
 var socket:=smoothstep(.04,.345,t)
 var sink:=smoothstep(.49,1.41,t)
 var slide:=smoothstep(1.674,2.34,t)
 var offset:=Vector3(0.,-FLOOR_DISTANCE*sink,6.34*slide)
 var side:=-1.84
 var start:=frames[index].global_position.x
 # Clear the shaft with both corners of the pallet before turning in.
 # At 2.24 s the trailing edge is already aft of the exit lift's rim.
 offset.x=lerpf(start,side,smoothstep(1.619,1.856,t))-start
 offset.x+=-side*smoothstep(2.24,2.472,t)
 var angle:=PI*smoothstep(1.619,1.862,t) if inbound and index==1 else 0.
 var pose:=Transform3D(Basis(Vector3.UP,angle),offset)
 var well_visible:=t<1.88
 shaft.visible=well_visible
 liner.visible=t<1.611
 rail.position.y=-.92*(1.-guard)
 rail.visible=guard>.12
 var target:=1 if guard>0. else 0
 if fence.collision_layer!=target:fence.collision_layer=target
 plugs[index].position.z=(-1.695 if index==1 else -1.647)-socket*.435
 _slot(smoothstep(.298,.488,t)*(1.-smoothstep(1.395,1.603,t)))
 var sled:=slides[index]
 sled.transform=pose
 moving.transform=pose
 moving.visible=t<2.475
 contained=moving.visible
 if not moving.visible:
  # The two deck reference frames meet behind the pressure door.
  # The unladen hardpoint locks back into its flush service position.
  sled.transform=Transform3D.IDENTITY
  moving.transform=Transform3D.IDENTITY
  plugs[index].hide()

func outer(t:float,inbound:bool,ground_y:float) -> void:
 var road:=index==0
 var inner:=smoothstep(1.65,1.96,t)*(1.-smoothstep(2.395,2.64,t))
 var opening:=smoothstep(2.706,3.217,t)
 var swage:=smoothstep(3.229,3.914,t)
 var release:=smoothstep(3.93,4.114,t)
 if road:
  swage*=1.-smoothstep(5.84,6.38,t)
  opening*=1.-smoothstep(6.394,6.812,t)
 else:
  swage*=1.-smoothstep(4.25,4.624,t)
  opening*=1.-smoothstep(4.85,5.262,t)
 home.exterior.set_inner_door(inner)
 home.exterior.set_bay(opening,swage if road else 0.,ground_y)
 lamp.visible=opening>.001
 lamp.light_energy=opening*1.18
 trolley.visible=not road and t>2.41 and t<5.27
 trolley.position=Vector3(0,SILL_Y,lerpf(BERTH_Z,OUT_Z,swage))
 trolley.basis=TURN if inbound else Basis.IDENTITY
 for i in claws.size():claws[i].rotation.z=(1.-2.*i)*release*1.235

func reset(park:bool) -> void:
 if index<0:return
 _slot(0.)
 shaft.hide();fence.collision_layer=0
 lamp.hide();trolley.hide()
 home.exterior.set_bay(0.,0.)
 home.exterior.set_inner_door(0.)
 slides[index].transform=Transform3D.IDENTITY
 plugs[index].position.z=-1.695 if index==1 else -1.647
 moving.transform=Transform3D.IDENTITY
 moving.visible=park
 for body:StaticBody3D in moving.find_children("*","StaticBody3D",true,false):body.collision_layer=1 if park else 0
 moving=null
 index=-1
 contained=true
