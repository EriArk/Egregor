# SPDX-License-Identifier: GPL-3.0-or-later
extends MeshInstance3D
## A family of paths in the same frame as the atlas, expressed in kilometres
## relative to the current sector. The centre of every path is fixed in space.
const R:=preload("res://scripts/egregore_regions.gd")
const KM:=1000.
const ACROSS:=5
# Offset at departure (fraction of the distance to the Source), local crossing
# and tangent, direction on the far side, half width in km, light, density.
const PATHS:=[
 [Vector2(-.10,.58),Vector2(-7.,5.),Vector2(.59,-.16),Vector2(.38,.9),4.2,Color("4acedf"),.78],
 [Vector2(.09,.53),Vector2(13.,3.5),Vector2(-.18,-.32),Vector2(-1.,.06),5.4,Color("ffac72"),.66],
 [Vector2(-.32,-.48),Vector2(-19.,-7.),Vector2(.13,.14),Vector2(-.83,-.6),6.2,Color("a780ff"),.62],
 [Vector2(.13,-.6),Vector2(6.,-9.),Vector2(-.37,.14),Vector2(.78,-.73),4.6,Color("5e94ff"),.70],
 [Vector2(-.61,.03),Vector2(-35.,4.),Vector2(.11,.36),Vector2(-.65,1.1),12.,Color("fc86ce"),.38],
 [Vector2(.52,.13),Vector2(29.,-5.),Vector2(-.56,.02),Vector2(1.,.30),10.,Color("6bd9f8"),.50]]
var ink:=ShaderMaterial.new()
var sectors:Dictionary[int,ArrayMesh]={}

func _init() -> void:
 name="FieldStreams"
 add_to_group("field_streams")
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 ink.shader=preload("res://shaders/field_streams.gdshader")
 ink.set_shader_parameter("eddies",preload("res://scripts/field_noise.gd").texture())
 ink.render_priority=-9
 material_override=ink


func configure(region:int) -> void:
 if not sectors.has(region):sectors[region]=_build(region)
 mesh=sectors[region]

func _build(region:int) -> ArrayMesh:
 var centre:Vector3=R.CENTRES[region]/(KM*R.MAP_SCALE)
 var axis:=centre.normalized()
 var side:=Vector3.UP.cross(axis).normalized()
 var frame:=Basis(side,axis.cross(side),axis)
 var depth:=centre.length()
 var st:=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 st.set_custom_format(0,SurfaceTool.CUSTOM_RGB_FLOAT)
 for i in PATHS.size():
  var path:Array=PATHS[i]
  var phase:=region*2.399963+i*1.75488
  var start:Vector2=path[0]*depth
  var local:Vector2=path[1].rotated(.35*sin(phase))
  var slope:Vector2=path[2].rotated(.46*sin(phase))
  var exit_dir:Vector2=path[3]
  var colour:Color=path[5].lerp(R.TINTS[region],.17).srgb_to_linear()
  colour.a=path[6]
  var centreline:=PackedVector3Array()
  # Concentrate samples in navigable space. Match the derivatives at the
  # sector plane and let each current turn away along a different arc.
  var anchor:=Vector3(local.x,local.y,0)
  var handle:=Vector3(slope.x,slope.y,1.)*61.
  var arch:=Vector3(start.x,start.y,-depth*.88)
  var tail:=Vector3(.8*slope.x+.56*exit_dir.x,.8*slope.y+.56*exit_dir.y,1.)*138.
  for k in range(-64,65):
   var u:=absf(k/64.)
   u*=.52+.48*u
   var p:=anchor.bezier_interpolate(anchor-handle,arch,Vector3(0,0,-depth),u) if k<0 else anchor.bezier_interpolate(anchor+handle,tail,Vector3(exit_dir.x,exit_dir.y,.26)*255.,u)
   centreline.append(frame*p)
  _ribbon(st,centreline,ACROSS*i*centreline.size(),path[4],phase,colour)
 return st.commit()

func _ribbon(st:SurfaceTool,line:PackedVector3Array,first:int,width:float,phase:float,dye:Color) -> void:
 var along:=0.
 for i in line.size():
  var p:=line[i]
  var after:=line[mini(i+1,line.size()-1)]-p
  var before:=p-line[maxi(i-1,0)]
  var tangent:=(after+before).normalized()
  var bend:=(after.normalized()-before.normalized())*2./(after.length()+before.length())
  var spread:=width*(.9+.17*sin(i*.13+phase))+.092*p.length()
  if i>0:along+=p.distance_to(line[i-1])/spread
  var colour:=dye.lerp(Color("ffe6b6"),1.-smoothstep(.0,22.,i))
  colour.a=dye.a*smoothstep(.0,6.,i)*(1.-smoothstep(110.,128.,i))
  for j in ACROSS:
   st.set_color(colour)
   st.set_normal(tangent)
   st.set_custom(0,Color(bend.x,bend.y,bend.z))
   st.set_uv(Vector2(along,2.*j/(ACROSS-1)-1.))
   st.set_uv2(Vector2(spread,phase))
   st.add_vertex(p)
   if i>0 and j>0:
    var index:=first+ACROSS*i+j
    st.add_index(index-ACROSS-1);st.add_index(index-1);st.add_index(index)
    st.add_index(index-ACROSS-1);st.add_index(index);st.add_index(index-ACROSS)
