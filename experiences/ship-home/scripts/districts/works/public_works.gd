# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A second shift in the existing mill. The district owns admission, time,
## weather, reveal and lifetime. All coordinates are relative to its real lot.
const Survey = preload("../survey.gd")
const Biome = preload("res://scripts/island_biome.gd")
const ART := "res://assets/frontier/works/pw_"
const FAMILY := {
 "nursery":"conservatory", "research":"conservatory",
 "fishery":"condenser", "coolant":"condenser",
 "range":"mill", "loom":"mill", "homes":"mill",
 "mine":"kiln", "glass":"kiln",
 "council":"observatory", "lodge":"observatory",
 "exchange":"derrick"
}
# The mill's old roof equipment reaches 4.094 m. Support the new floor
# outside it. Axles in tools/frontier_works are measured from that floor.
const FOOT := 1.99
const FLOOR_Y := 4.17
const SOCKET := {
 "conservatory":Vector3(0.,.235,0.), "condenser":Vector3(0.,1.36,.435),
 "mill":Vector3(0.,1.91,.9), "kiln":Vector3(0.,1.71,0.),
 "observatory":Vector3(0.,1.962,0.), "derrick":Vector3(.938,2.655,.24)
}
const RATE := {
 "conservatory":.187, "condenser":.52, "mill":-.632,
 "kiln":.45, "observatory":.261, "derrick":.834
}
var craft: String
var family: String
var progress := 0.
var _trestle: MeshInstance3D
var _body: MeshInstance3D
var _head: MeshInstance3D
var _rope: MeshInstance3D
var _glazing: ShaderMaterial
var _phase := 0.
var _speed := 0.

func _piece(key:String, parent:Node3D, finish:ShaderMaterial, layer:int) -> MeshInstance3D:
 var piece:=MeshInstance3D.new()
 piece.name=key.to_pascal_case()
 piece.mesh=load(ART+key+".res")
 piece.material_override=finish
 piece.layers=layer
 piece.visibility_range_end=250.
 piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(piece)
 return piece

func build(plan:Survey, ink:ShaderMaterial, draw_layer:=1) -> void:
 if _body:return
 name="PublicWorks"
 hide()
 var index:=plan.plots.find_custom(func(lot):return lot.kind=="workshop")
 if index<0 or not FAMILY.has(plan.craft):return
 var mill:=plan.plots[index]
 var p:Array=mill.center
 transform=Transform3D(Basis(Vector3.UP,mill.yaw),Vector3(p[0],p[1],p[2]))
 craft=plan.craft
 family=FAMILY[craft]
 _trestle=_piece("saddle_"+plan.biome,self,ink,draw_layer)
 _trestle.position.y=FOOT
 _body=_piece(family,self,ink,draw_layer)
 _body.position.y=FLOOR_Y
 _head=_piece(craft,_body,ink,draw_layer)
 _head.position=SOCKET[family]
 if family=="derrick":
  _rope=_piece("hawser",_body,ink,draw_layer)
  _rope.position=_head.position
 if family in ["conservatory","condenser"]:
  # A single outward-facing film over the plants or the cooling tanks.
  # All other parts share the live district finish, including the lamps.
  _glazing=ShaderMaterial.new()
  _glazing.shader=preload("glazing.gdshader")
  _glazing.set_shader_parameter("haze",Color(Biome.PALETTES[plan.biome].haze))
  _glazing.set_shader_parameter("wood",ink.get_shader_parameter("wood"))
  var panes:=_piece("panes_"+family,_body,_glazing,draw_layer)
  panes.visibility_range_end=74.
  var first_day=ink.get_shader_parameter("daylight")
  if first_day!=null:illuminate(first_day)
 # A site keeps its own starting pose without consuming the landscape RNG.
 var seed_value:=(plan.key+"/works").hash()
 _phase=TAU*(seed_value%127)/127.
 _speed=RATE[family]*(.87+(seed_value%17)*.016)
 set_progress(0.)

func illuminate(day:float) -> void:
 if _glazing:_glazing.set_shader_parameter("daylight",clampf(day,0.,1.))

func set_progress(value:float) -> void:
 if not _body:return
 var next:=clampf(value,0.,1.)
 if progress==next and next>0.:return
 progress=next
 visible=progress>0.
 # Erect the four outboard supports before lifting the machinery. The
 # moving part opens about its own bearing once the lift is locked.
 _trestle.scale.y=maxf(.001,smoothstep(0.,.29,progress))
 _body.visible=progress>.29
 _body.scale.y=maxf(.001,smoothstep(.29,.71,progress))
 _head.visible=progress>.71
 if _rope:_rope.visible=_head.visible
 _pose()

func tick(elapsed:float, wind:=1.) -> void:
 if progress<=.71 or elapsed<=0.:return
 var drive:=clampf(wind,.1,2.) if family=="mill" else 1.
 _phase=fposmod(_phase+_speed*elapsed*drive*smoothstep(.71,1.,progress),TAU)
 _pose()

func _pose() -> void:
 var size:=maxf(.001,smoothstep(.71,1.,progress))
 if _rope:
  # A moving block carries the load. Pay out exactly the distance from
  # the fixed sheave to its eye, including while winding up on assembly.
  var drop:=(1.02+.582*sin(_phase))*size
  _rope.scale.y=drop
  _head.position.y=_rope.position.y-drop
  _head.scale=Vector3.ONE*size
  return
 if family=="observatory":
  # Raise the polar shaft from the socket on the dome.
  _head.position.y=SOCKET[family].y-.705*(1.-size)
 var axis:=Vector3.BACK if family in ["mill","condenser"] else Vector3.UP
 _head.basis=Basis(axis,_phase).scaled(Vector3.ONE*size)
