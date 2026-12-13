# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A single surface per patch. Build only on a new landing, never per packet.
const Fields=preload("res://addons/avatar/items/spell_elements.gd")
const E=Fields.Kind
const GLOW=preload("spell_garden.gdshader")
var visible:={}
var material:=ShaderMaterial.new()

func _init() -> void:
 material.shader=GLOW

func clear() -> void:
 for mesh in visible.values():mesh.queue_free()
 visible.clear()

func draw(scene,fields:Fields,clock:float) -> void:
 var live:={}
 var player:Vector3=scene.to_local(scene.pilot.global_position)
 for bed in fields.beds:
  var p:Vector3=bed.p
  if p.distance_squared_to(player)>40.*40.:continue
  var key:=Vector4i(roundi(p.x*100),roundi(p.y*100),roundi(p.z*100),bed.kind)
  var node:MeshInstance3D=visible.get(key)
  if not node:
   node=MeshInstance3D.new()
   node.mesh=_patch(scene,p,bed.kind)
   node.material_override=material
   node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
   scene.add_child(node);node.position=p
   if bed.left>=Fields.LIFE-6:
    scene.fx.burst(node.global_position,Fields.COLORS[bed.kind],7)
    if bed.kind>=Fields.BASE.size():
     scene.fx.ripple(node.global_position,Fields.reach(bed.kind),Fields.COLORS[bed.kind])
     if p.distance_squared_to(player)<18.*18.:
      scene.fx.cue("mark")
      scene.ship.kit.show_reaction(bed.kind)
  var growth:=clampf(minf((Fields.LIFE-bed.left+1)/9.,bed.left/16.),.01,1.)
  node.scale.y=growth*(1.+.025*sin(clock*4.+p.x))
  node.transparency=clampf(1.-bed.left/18.,0.,1.)
  live[key]=node
 for key in visible:
  if not live.has(key):visible[key].queue_free()
 visible=live

static func _tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,ink:Color,tip:Color,motion:float,phase:float) -> void:
 st.set_color(ink);st.set_uv(Vector2(0,phase));st.add_vertex(a);st.add_vertex(b)
 st.set_color(tip);st.set_uv(Vector2(motion,phase));st.add_vertex(c)

static func _flower(st:SurfaceTool,base:Vector3,dir:Vector3,tone:Color,h:float,i:int) -> void:
 var edge:=dir.cross(Vector3.UP)
 var green:=Color("116045")
 var leaf:=Color("71c857")
 var top:=base+Vector3.UP*h+dir*h*.23
 for j in 3:
  var axis:=dir.rotated(Vector3.UP,j*TAU/3)
  var side:=axis.cross(Vector3.UP)
  _tri(st,base-side*.045,base+side*.045,top,green,leaf,0.,i)
  var mid:=base.lerp(top,.28+j*.13)
  _tri(st,mid-side*.09,mid+side*.09,mid+axis*.31+Vector3.UP*.17,green,leaf,.25,i)
 for j in 6:
  var axis:=edge.rotated(Vector3.UP,j*TAU/6)
  var mid:=top+axis*.103
  var side:=axis.cross(Vector3.UP)*.073
  _tri(st,mid-side,mid+side,top,tone,Color("fffacb"),0.,i)
  _tri(st,mid-side,mid+side,top+axis*.20+Vector3.UP*.14,tone,tone.lightened(.46),.25,i)

static func _ribbon(st:SurfaceTool,origin:Vector3,dir:Vector3,tone:Color,i:int,arc:bool) -> void:
 var last:=origin
 for j in range(1,11):
  var t:=j*.1
  var next:=origin+dir.rotated(Vector3.UP,1.9*t)*t*.88+Vector3.UP*(.33*t+(.11*sin(j*16.+i) if arc else .12*sin(t*PI)))
  var width:=Vector3.UP*(.014 if arc else .032)*sin(t*2.7)
  _tri(st,last-width,last+width,next+width,tone,Color.WHITE,0.,i)
  _tri(st,next-width,next+width,last-width,tone,Color.WHITE,0.,i)
  last=next

static func _flame(st:SurfaceTool,root:Vector3,dir:Vector3,tint:Color,h:float,i:int) -> void:
 # Curved tongues with a hot core. Adjacent strips use matching UVs so
 # the vertex sway never opens a crack along a flame.
 var hot:=Color("fff39c")
 for j in 3:
  var axis:=dir.rotated(Vector3.UP,j*TAU/3.)
  var side:=axis.cross(Vector3.UP)
  for n in 6:
   for end in [0,1,2,2,1,3]:
    var t:float=(n+int(end>=2))/6.
    var width:=.125*(1.-t)*(.55+.7*sin(t*PI))
    var p:=root+Vector3.UP*t*h*(1.13-.19*j)+axis*(.04+.13*t)+side*sin(t*TAU)*.06
    st.set_color(hot.lerp(tint,minf(t*2.,1.)).lerp(Color("f23a15"),sqrt(t)))
    st.set_uv(Vector2(t,i+j))
    st.add_vertex(p+side*width*(-1. if end%2 else 1.))

func _patch(scene,p:Vector3,kind:int) -> ArrayMesh:
 var st:=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var pair:=Fields.parts(kind)
 var tone:Color=Fields.COLORS[kind]
 var reach:=Fields.reach(kind)
 for i in 25:
  var dir:=Vector3.FORWARD.rotated(Vector3.UP,i*2.39996)
  var side:=dir.cross(Vector3.UP)
  var at:=p+dir*(sqrt(i/25.)*reach*.84)
  var floor_pos:Vector3=scene.floor_at(at) if i else p-Vector3.UP*.09
  if not floor_pos.is_finite() or absf(floor_pos.y-p.y)>.78:continue
  var root:=floor_pos-p+Vector3.UP*.034
  var h:=.35+.28*(.5+.5*cos(i*7.))
  var part:int=pair.y if pair.y>=0 and i%2==0 else pair.x
  var tint:Color=Fields.COLORS[part].lerp(tone,.46)
  if kind==E.STEAM:
   for j in 3:
    var mid:=root+Vector3.UP*(j*.165+.11)
    _tri(st,mid-side*.085,mid+side*.085,mid+Vector3.UP*.32-dir*.21,tone.darkened(.44),tone,1.4,i+j)
  elif part==E.GROWTH:
   _flower(st,root,dir,tone if pair.y>=0 else Color("ffb133"),h,i)
  elif part==E.WIND or part==E.ARC:
   _ribbon(st,root,dir,tint,i,part==E.ARC)
  elif part==E.FIRE:
   _flame(st,root,dir,tint,h,i)
  else:
   var tip:=root+Vector3.UP*h*.78+dir*.13
   for k in 4:
    var a:=dir.rotated(Vector3.UP,k*TAU/4.)*.14
    _tri(st,root+a,root+a.rotated(Vector3.UP,TAU/4.),tip,Color("1555ce"),tint.lightened(.25),.06,i)
  var centre:=root+Vector3.UP*(h+.18)
  _tri(st,centre-side*.022,centre+side*.022,centre+Vector3.UP*.078,tone,Color.WHITE,1.2,i)
 return st.commit()
