# SPDX-License-Identifier: GPL-3.0-or-later
extends MeshInstance3D
## A family of paths in the same frame as the atlas, expressed in kilometres
## relative to the current sector. The centre of every path is fixed in space.
const R:=preload("res://scripts/egregore_regions.gd")
const KM:=1000.
const ACROSS:=5
const SAMPLES:=129
const FIBRES:=5
const CURRENT_RATE:=.24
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

# The luminous part of each ribbon doubles as a broad moving light. Retain
# only navigable segments, with the exact widths and arc coordinates sent
# to the shader. A fighter camera must not move the carrier through a band.
class Band:
 var points:=PackedVector3Array()
 var profile:=PackedVector2Array()
 var phase:float
 var dye:Color
 var offset:Vector3
 var tangent:Vector3
 var along:float
 var weight:=0.

 func locate(at:Vector3) -> void:
  var best:=INF
  for i in range(1,points.size()):
   var a:=points[i-1]
   var segment:=points[i]-a
   var t:=clampf((at-a).dot(segment)/segment.length_squared(),0.,1.)
   var delta:=a+segment*t-at
   var distance:=delta.length_squared()
   if distance>=best:continue
   best=distance
   var uv:=profile[i-1].lerp(profile[i],t)
   along=uv.x
   offset=delta/uv.y
   tangent=segment.normalized()
  weight=dye.a*(1.-smoothstep(.12,1.64,offset.length())) if best<INF else 0.

var bands:Dictionary[int,Array]={}
var last_region:=-1
var last_sample:=Vector3.INF
var tint:=Color.WHITE
var direction:=Vector3.UP
var energy:=0.

func sample(region:int,position_m:Vector3,time:float) -> void:
 energy=0.
 if not bands.has(region):return
 if region!=last_region or last_sample.distance_squared_to(position_m)>16.*16.:
  last_region=region
  last_sample=position_m
  var at:Vector3=(position_m-R.ORIGINS[region] if region>=0 else position_m)/KM
  for band:Band in bands[region]:band.locate(at)
 var rgb:=Vector3.ZERO
 var ray:=Vector3.ZERO
 for band:Band in bands[region]:
  if band.weight<=0.:continue
  # Follow the same travelling crest as field_streams.gdshader, averaging
  # fine turbulence across the canopy so the controls never flicker.
  var run:=band.along-time*CURRENT_RATE*(.48+.12*sin(band.phase*2.))
  var angle:=2.6*run+band.phase+.8
  var glow:=band.weight*(.63+.37*sin(angle))
  var c:=band.dye
  rgb+=Vector3(c.r,c.g,c.b)*glow
  ray+=(band.offset+Vector3.UP*.52+band.tangent.cross(Vector3.UP)*(.68*cos(angle)))*glow
  energy+=glow
 if energy<=0.:return
 energy=minf(energy,1.)
 rgb/=maxf(rgb.x,maxf(rgb.y,rgb.z))
 tint=Color(rgb.x,rgb.y,rgb.z).linear_to_srgb()
 # Soften the bearing as the centreline passes directly over the ship.
 direction=ray/sqrt(ray.length_squared()+.16*energy*energy)

func _init() -> void:
 name="FieldStreams"
 add_to_group("field_streams")
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 ink.shader=preload("res://shaders/field_streams.gdshader")
 ink.set_shader_parameter("eddies",preload("res://scripts/field_noise.gd").texture())
 ink.set_shader_parameter("current_rate",CURRENT_RATE)
 ink.render_priority=-9
 material_override=ink

# The worker only owns scratch geometry. Mesh upload, scene changes and the
# cache are confined to the scene thread. A direct berth restore can bypass it.
var weaving:=Thread.new()
var weaving_region:=-1

func _finish_weave() -> void:
 var data=weaving.wait_to_finish()
 if data is Array and data.size()==2:_store(weaving_region,data)
 weaving_region=-1

func _store(region:int,data:Array) -> void:
 var surface:SurfaceTool=data[0]
 sectors[region]=surface.commit()
 bands[region]=data[1]

func prepare(region:int) -> bool:
 if sectors.has(region):return true
 if weaving.is_started():
  if weaving.is_alive():return false
  _finish_weave()
  if sectors.has(region):return true
 weaving_region=region
 if weaving.start(_weave.bind(region,R.CENTRES[region],R.TINTS[region]))==OK:return false
 weaving_region=-1
 _store(region,_weave(region,R.CENTRES[region],R.TINTS[region]))
 return true

func release_region(region:int) -> bool:
 if weaving_region==region:
  if weaving.is_alive():return false
  weaving.wait_to_finish();weaving_region=-1
 if sectors.has(region) and sectors[region]==mesh:return false
 sectors.erase(region);bands.erase(region)
 if last_region==region:last_region=-1
 return true

func _exit_tree() -> void:
 if weaving.is_started():
  weaving.wait_to_finish()
  weaving_region=-1

# At most one off-grid mesh is resident. It never enters the port cache.
func visit(id:int,centre:Vector3,colour:Color,prepared:Array=[])->void:
 _store(-2,prepared if prepared.size()==2 else _weave(id,centre,colour))
 mesh=sectors[-2];last_region=-1

func configure(region:int) -> void:
 if weaving_region==region:_finish_weave()
 if not sectors.has(region):_store(region,_weave(region,R.CENTRES[region],R.TINTS[region]))
 mesh=sectors[region]
 if sectors.has(-2):release_region(-2)

static func _weave(region:int,atlas:Vector3,tint:Color) -> Array:
 var centre:=atlas/(KM*R.MAP_SCALE)
 var axis:=centre.normalized()
 var side:=Vector3.UP.cross(axis).normalized()
 var frame:=Basis(side,axis.cross(side),axis)
 var depth:=centre.length()
 var st:=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 st.set_custom_format(0,SurfaceTool.CUSTOM_RGBA_FLOAT)
 var paths:Array[Band]=[]
 for i in PATHS.size():
  var path:Array=PATHS[i]
  var phase:=region*2.399963+i*1.75488
  var start:Vector2=path[0]*depth
  var local:Vector2=path[1].rotated(.35*sin(phase))
  var slope:Vector2=path[2].rotated(.46*sin(phase))
  var exit_dir:Vector2=path[3]
  var colour:Color=path[5].lerp(tint,.17).srgb_to_linear()
  colour.a=path[6]
  var centreline:=PackedVector3Array()
  # Concentrate samples in navigable space. Match the derivatives at the
  # sector plane and let each current turn away along a different arc.
  var anchor:=Vector3(local.x,local.y,0)
  var handle:=Vector3(slope.x,slope.y,1.)*61.
  var arch:=Vector3(start.x,start.y,-depth*.88)
  var tail:=Vector3(.8*slope.x+.56*exit_dir.x,.8*slope.y+.56*exit_dir.y,1.)*138.
  for k in range(-SAMPLES/2,SAMPLES/2+1):
   var u:=absf(2.*k/(SAMPLES-1))
   u*=.52+.48*u
   if k<0:u*=.37+.63*u
   var p:=anchor.bezier_interpolate(anchor-handle,arch,Vector3(0,0,-depth),u) if k<0 else anchor.bezier_interpolate(anchor+handle,tail,Vector3(exit_dir.x,exit_dir.y,.26)*255.,u)
   centreline.append(frame*p)
  var band:=Band.new()
  band.phase=phase
  band.dye=colour
  paths.append(band)
  _ribbon(st,centreline,ACROSS*i*centreline.size(),path[4],band)
 # The thin strands share the draw call but occupy separate paths in 3D.
 var first:=PATHS.size()*ACROSS*SAMPLES
 for band:Band in paths:
  for j in FIBRES:
   first+=_fibre(st,band,frame,j,first)
 return [st,paths]

static func _ribbon(st:SurfaceTool,line:PackedVector3Array,first:int,width:float,band:Band) -> void:
 var phase:=band.phase
 var dye:=band.dye
 var along:=0.
 for i in line.size():
  var p:=line[i]
  var after:=line[mini(i+1,line.size()-1)]-p
  var before:=p-line[maxi(i-1,0)]
  var tangent:=(after+before).normalized()
  var bend:=(after.normalized()-before.normalized())*2./(after.length()+before.length())
  var spread:=width*(.9+.17*sin(i*.13+phase))+.092*p.length()
  if i>0:along+=p.distance_to(line[i-1])/spread
  if p.length()<R.FLIGHT_RADIUS/KM+2.*spread+5.:
   band.points.append(p)
   band.profile.append(Vector2(along,spread))
  var colour:=dye.lerp(Color("ffe6b6"),1.-smoothstep(.0,22.,i))
  colour.a=dye.a*smoothstep(.0,6.,i)*(1.-smoothstep(110.,128.,i))
  for j in ACROSS:
   st.set_color(colour)
   st.set_normal(tangent)
   st.set_custom(0,Color(bend.x,bend.y,bend.z,0.))
   st.set_uv(Vector2(along,2.*j/(ACROSS-1)-1.))
   st.set_uv2(Vector2(spread,phase))
   st.add_vertex(p)
   if i>0 and j>0:
    var index:=first+ACROSS*i+j
    st.add_index(index-ACROSS-1);st.add_index(index-1);st.add_index(index)
    st.add_index(index-ACROSS-1);st.add_index(index);st.add_index(index-ACROSS)

# Braid the offsets around the fixed sector axis. The centre lines never
# face the camera. Only the very narrow luminous cross sections do.
static func _fibre(st:SurfaceTool,band:Band,frame:Basis,j:int,first:int) -> int:
 var path:=band.points
 var phase:=band.phase+2.4*j
 var line:=PackedVector3Array()
 const STEPS:=4
 for i in range(1,path.size()-2):
  for step in STEPS:
   var f:=float(step)/STEPS
   var p:=path[i].cubic_interpolate(path[i+1],path[i-1],path[i+2],f)
   var profile:=band.profile[i].lerp(band.profile[i+1],f)
   var angle:=phase+.94*sin(.46*profile.x+phase)+.39*profile.x
   var offset:=profile.y*(.15+.146*j+.092*sin(1.37*profile.x+phase))
   line.append(p+(frame.x*cos(angle)+frame.y*sin(angle))*offset)
 var along:=0.
 var width:=.19+.074*sin(phase*3.)
 for i in line.size():
  var p:=line[i]
  var before:=p-line[maxi(0,i-1)]
  var after:=line[mini(i+1,line.size()-1)]-p
  along+=before.length()
  var tangent:=(after+before).normalized()
  var bend:=(after.normalized()-before.normalized())*2./(after.length()+before.length())
  for edge in 2:
   st.set_color(band.dye)
   st.set_normal(tangent)
   st.set_custom(0,Color(bend.x,bend.y,bend.z,j+1.))
   st.set_uv(Vector2(along,2.*edge-1.))
   st.set_uv2(Vector2(width,phase))
   st.add_vertex(p)
  if i==0:continue
  var index:=first+2*i
  st.add_index(index-2);st.add_index(index-1);st.add_index(index+1)
  st.add_index(index-2);st.add_index(index+1);st.add_index(index)
 return line.size()*2
