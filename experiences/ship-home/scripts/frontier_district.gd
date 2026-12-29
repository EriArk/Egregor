# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A settled Atlas echo or completed colony, at FieldLanding local zero.
## The host owns admission, interaction at the quay, lighting time and return.
const Room = preload("districts/inside/workshop.gd")
const Works = preload("districts/works/public_works.gd")
const Survey = preload("districts/survey.gd")
const Block = preload("districts/block.gd")
const People = preload("districts/neighbours.gd")
const Biome = preload("island_biome.gd")
var desk := Vector3.INF
var approach := Vector3.INF
## From the walkable west side of the Quay console to the shop. Field-local
## floor coordinates, including the two changes of grade in the long street.
var waypoints := PackedVector3Array()
var boarding := PackedVector3Array()
var threshold:=Transform3D.IDENTITY
var to_table:=PackedVector3Array()
var to_shop:=PackedVector3Array()
var works: Works
var _day:=1.
var plan: Survey
var people: People
var _climate: Biome
var _shade: ShaderMaterial
var _ink: ShaderMaterial
var _leaves:Array[ShaderMaterial]=[]
var _wheel: MeshInstance3D
var _lamps: Array[OmniLight3D] = []
var _time := 0.
var _last := -.5
var _speed := .4
var _wind := 1.
var _interval := .033

static func reserved(p:Vector2, margin:=0.) -> bool:
 return Survey.reserved(p,margin)

func build(coast:Survey.Coast,entry:Dictionary,walk_layer:int,art:ShipInterior,climate:Biome) -> void:
 if plan:return
 name="FrontierDistrict"
 _climate=climate
 plan=Survey.new(coast,entry)
 var block:=Block.new(plan.style,climate)
 block.plan=plan
 desk=block.build(self,{"plots":plan.plots,"road":plan.road},art,walk_layer)
 approach=block.approach
 _directions()
 _wheel=block.wheel
 _ink=block.street.ink
 _leaves=block.garden.materials
 block.contact_map.finish(self,_ink,plan.terrain)
 _shade=block.contact_map.shade
 plan.terrain.clear()
 # Keep the houses, footings and piers at the same horizon. Bring the
 # carved shutters and planter boxes into focus when approaching on foot.
 for model:GeometryInstance3D in block.street.find_children("*","GeometryInstance3D",false,false):
  if model.visibility_range_end>250.:model.visibility_range_end=250.
  if model.has_meta("parcel"):model.lod_bias=1.62
 for lamp:OmniLight3D in block.street.find_children("*","OmniLight3D",false,false):
  _lamps.append(lamp)
 people=People.new()
 people.name="Residents"
 add_child(people)
 people.populate(block)
 _speed=.38+.041*(climate.tile_seed%9)
 _ink.set_shader_parameter("grain_tint",{
  "terrace":Vector3(.93,.87,.87),"basin":Vector3(.88,.89,1.),"estuary":Vector3(.84,.87,.92)
 }[plan.style])
 illuminate(1.)

func _directions() -> void:
 waypoints=PackedVector3Array([Vector3(11.15,0.,0.),Vector3(7.38,0.,0.),
  Vector3(6.6,0.,-3.4),Vector3(5.09,0.,-6.42)])
 threshold=Room.door(plan)
 to_shop=waypoints.duplicate()
 # The porch sometimes faces the returning side of a gallery. Take the
 # actual street node, even when its centre is just beyond a turn.
 var bay:=plan.plots.find_custom(func(lot):return lot.kind=="workshop")
 var node:Array=plan.road[plan.plots[bay].road_node]
 var turn:=Vector3(node[0],node[1]+.2,node[2])
 for p in plan.route:
  to_shop.append(p)
  if p.distance_squared_to(turn)<=1.:break
 if to_shop[-1].distance_squared_to(turn)>.002:to_shop.append(turn)
 to_shop.append(threshold*Vector3(0.,0.,.61))
 var slot:=plan.plots.find_custom(func(lot):return lot.kind=="depot")
 var road:Array=plan.road[slot]
 var exit:=Vector3(road[0],road[1]+.2,road[2])
 for p in plan.route:
  waypoints.append(p)
  if p.distance_squared_to(exit)<=1.:break
 waypoints.append(approach)

# Called on the host's existing half-second sky tick. The material is local
# to this street. Never bind a retired field to the home islands' light list.
func illuminate(day:float,now:=-1.) -> void:
 if not plan:return
 _day=day
 if works:works.illuminate(day)
 if now>=0. and absf(now-_time)>.6:_time=now
 _ink.set_shader_parameter("daylight",day)
 var filter:=Vector3(.19,.26,.48).lerp(Vector3.ONE,day)
 for leaf in _leaves:leaf.set_shader_parameter("light_filter",filter)
 # Project the eaves onto both decking and relief in the same direction
 # as the field's key light. Reuse the current weather without advancing it.
 var a:=(_climate.hour(now)-6.)*TAU/24. if now>=0. else PI*.5
 var weather:=_climate.weather
 var lift:=absf(sin(a))*.82+.08
 var offset:=Vector2(-cos(a),-.45)*minf(4.8,2.18/lift)/Vector2(40.,24.)
 var opacity:=day*smoothstep(.08,.43,lift)*(1.-.82*weather.cloud)
 var projection:=Vector3(offset.x,offset.y,opacity)
 _ink.set_shader_parameter("sun",projection)
 _shade.set_shader_parameter("sun",projection)
 _ink.set_shader_parameter("wet",weather.rain)
 _wind=.51+.74*weather.wind.length()
 var warm:=1.-smoothstep(.19,.94,day)+weather.rain*.17
 for lamp in _lamps:
  lamp.visible=warm>.014
  lamp.light_energy=1.91*warm

func show_works(fraction:float) -> void:
 if not works:
  works=Works.new()
  add_child(works)
  works.build(plan,_ink,_wheel.layers)
  works.illuminate(_day)
 works.set_progress(fraction)

func _process(delta:float) -> void:
 if not plan or not is_visible_in_tree():return
 _time+=delta
 if _time>=_last and _time-_last<_interval:return
 if absf(_time-_last)>.24 or int(_time*4.)!=int(_last*4.):
  var eye:=get_viewport().get_camera_3d()
  if eye:
   var dist:=eye.global_position.distance_squared_to(to_global(approach))
   _interval=.033 if dist<484. else .082
   people.duty(dist<(3025. if people.visible else 2401.))
   if people.visible:people.observe(eye.global_position)
 var elapsed:=clampf(_time-_last,0.,.2)
 _last=_time
 if works:works.tick(elapsed,_wind)
 _wheel.rotation.z=fposmod(_wheel.rotation.z+elapsed*_speed*_wind,TAU)
 if people.visible:
  people.pose(_time,elapsed)
  _ink.set_shader_parameter("feet",people.visitor.position)
