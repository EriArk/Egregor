# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One shoreline drives the rock shelf, beach, lagoon, pouring lips and spray.
const Cove=preload("res://scripts/pier03/cove.gd")
const Site=preload("res://scripts/nearshore/site.gd")
const Headland=preload("res://scripts/nearshore/headland.gd")
const SEGMENTS := 112
const MEADOW := 30
const SEA_RADIUS := 2.85
const SEA_Y := -0.95
# Keep the natural bluffs between districts. Use the same footprints for
# vegetation exclusion, triangulated ground and flight collision queries.
const MARKET_PLOTS:=[Rect2(-18,-25,36,55),Rect2(12,-39,54,47),Rect2(-52,-37,40,44),Rect2(12,13,21,18),Rect2(-11,25,22,36),Rect2(-29,38,29,11)]
var market_district:=false
const PAD_FROM_CENTER := Vector2(-30,48)
# Offsets from the original Echo Orchard berth, in the island's local metres.
const MEADOW_PAD:=Vector3(-12,0.8,-23)
const SURVEY_FLAT:=Vector3(-17,2.3,-56)
const CLOUD_HEIGHT := 0.64
const FALLS := [Vector2(3,5),Vector2(21,4),Vector2(39,8),Vector2(62,5),Vector2(84,7),Vector2(101,4)]
var water:ShaderMaterial
var falls:ShaderMaterial
var spray:ShaderMaterial
var land:ShaderMaterial
var plant_meshes: Dictionary[String, Mesh] = {}
var clock := 0.0

func _init(heights_only:=false) -> void:
 # Each background survey owns its corner cache and needs no render resources.
 if heights_only:return
 water=ShaderMaterial.new();falls=ShaderMaterial.new()
 spray=ShaderMaterial.new();land=ShaderMaterial.new()
 water.shader = preload("res://shaders/island_water.gdshader")
 water.set_shader_parameter("coast",preload("res://assets/islands/archipelago.jpg"))
 water.set_shader_parameter("eddies",preload("res://scripts/field_noise.gd").texture())
 falls.shader = preload("res://shaders/island_falls.gdshader")
 spray.shader = preload("res://shaders/island_spray.gdshader")
 land.shader=preload("res://shaders/island_terrain.gdshader")
 land.set_shader_parameter("sea_level",SEA_Y)
 # A single deterministic stone tile for all beaches. Bake the two closest
 # cell distances once, instead of searching neighbours for every pixel.
 var rock:=FastNoiseLite.new()
 rock.seed=12813;rock.noise_type=FastNoiseLite.TYPE_CELLULAR
 rock.fractal_type=FastNoiseLite.FRACTAL_NONE
 rock.cellular_return_type=FastNoiseLite.RETURN_DISTANCE2_SUB
 rock.frequency=.0625
 var tile:=rock.get_seamless_image(256,256,false,false,.15)
 tile.generate_mipmaps()
 land.set_shader_parameter("pebbles",ImageTexture.create_from_image(tile))
 land.set_shader_parameter("eddies",preload("res://scripts/field_noise.gd").texture())

func animate(delta: float) -> void:
 clock += delta
 water.set_shader_parameter("flow_time",clock)
 falls.set_shader_parameter("flow_time",clock)
 spray.set_shader_parameter("flow_time",clock)

# Separate coastlines for the land and for the suspended body of water.
func headland(a: float, seed_angle: float) -> float:
 var t := a+seed_angle
 return 0.97+0.22*sin(3*t+0.5)+0.15*cos(5*t-0.7)+0.07*sin(8*t)+0.025*cos(15*t)

func rim(a: float, seed_angle: float) -> float:
 return SEA_RADIUS*(1.0+0.06*cos(3*a-seed_angle)+0.032*sin(7*a+seed_angle))

func polar(a: float, distance: float) -> Vector2:
 return Vector2(cos(a)*distance,sin(a)*distance*0.90)

func mound(p: Vector2, center: Vector2, widths: Vector2) -> float:
 return exp(-((p-center)/widths).length_squared())

func ridge_relief(p:Vector2,radius:float,fraction:float,form:String) -> float:
 # A broken backbone, a saddle through it, and a second headland across the bay.
 var ridge := mound(p,Vector2(-0.18,-0.23+0.12*sin(p.x*4.0)),Vector2(0.54,0.25))
 var crag := mound(p,Vector2(0.20,-0.22),Vector2(0.19,0.24))
 var bluff := mound(p,Vector2(0.51,0.27),Vector2(0.25,0.27))
 var folds := 0.78+0.22*cos(p.x*15+p.y*6)+0.10*sin(p.y*21)
 var h := radius*(0.31*ridge*folds+0.21*crag+0.21*bluff+0.035*(1+sin(9*p.x+2*sin(p.y*5))))
 # The smaller islands have their own skyline: a broad mesa, a hollow summit,
 # and two long parallel spurs. The orchard keeps the broken ridge.
 if form=="spurs":
  h=radius*(0.23*mound(p,Vector2(-0.23,0),Vector2(0.15,0.52))+0.19*mound(p,Vector2(0.19,-0.09),Vector2(0.19,0.55)))*folds
 elif form=="summit":
  var summit:=(p/Vector2(0.68,0.56)).length()
  h=radius*0.29*exp(-pow((summit-0.66)*3.4,2))*folds
 elif form=="mesa":
  # Scalloped rock shoulders below a broad, still usable plateau.
  var mass:=ridge+.37*crag
  var edge:=mass+.035*sin(p.x*31.+sin(p.y*12.))+.024*cos(p.y*42.+p.x*17.)
  var benches:=.30*smoothstep(.12,.24,edge)+.46*smoothstep(.26,.46,edge)+.24*smoothstep(.51,.61,edge)
  h=radius*.27*lerpf(smoothstep(.12,.60,mass),benches,.66)*(.94+.06*folds)
 h *= 1.0-smoothstep(0.74,1.0,fraction)
 var river_x:=0.32+0.16*sin(4.0*p.y)+0.085*p.y
 var valley:float=1.0-smoothstep(0.035,0.135,absf(p.x-river_x))
 valley*=smoothstep(-0.33,-0.12,p.y)
 var lake:=mound(p,Vector2(0.19,-0.153),Vector2(0.205,0.152))
 return lerpf(h,SEA_Y-1.8,maxf(valley,smoothstep(0.24,0.69,lake)))

# The worn track climbs gently between the coast, meadow and inland research plot.
func track_point(p:Vector2) -> Vector3:
 var t:=clampf(-p.y/56,0,1)
 var x:=lerpf(0,-17,t)-4*sin(PI*t)
 return Vector3(x,2.3*t,-56*t)

# Reedwater’s west bank carries the root trail. Its low sill and the ship
# apron stay dry. Two tidal cuts open into the sea under the fishing village.
func delta_harbour(at:Vector2,base:float) -> float:
 var weight:=smoothstep(60.,76.,at.y)
 var right:=smoothstep(-29.,-18.,at.x)*(1.-smoothstep(-10.,3.,at.x))
 var left:=smoothstep(-54.,-43.,at.x)*(1.-smoothstep(-39.,-32.,at.x))
 var channel:=weight*maxf(right,left*smoothstep(75.,90.,at.y))
 # Tidal channel under the continuous central boardwalk.
 channel=maxf(channel,smoothstep(73.,84.,at.y)*(1.-smoothstep(7.,15.,absf(at.x+30.))))
 var ledge:float=11.*mound(at,Vector2(-61.,66.),Vector2(13.,17.))
 ledge+=6.1*mound(at,Vector2(-57.,70.),Vector2(7.,10.))
 ledge+=5.2*mound(at,Vector2(-56.,75.),Vector2(5.,6.))
 ledge+=9.4*mound(at,Vector2(6.,82.),Vector2(14.,12.))
 var shore:=smoothstep(60.,72.,at.y)*smoothstep(5.,17.,absf(at.x+30.))
 var knoll:=ledge*(.81+.14*cos(at.x*.36+at.y*.15)+.09*sin(at.y*.56))
 # Keep the first root ramp free of the west bluff, including adjacent
 # coarse triangles. The entry is at x=-39 and runs NW above the inlet.
 knoll*=smoothstep(3.,10.,-39.-.4*(at.y-59.)-at.x) if at.x<-30. else 1.
 return lerpf(base+shore*knoll,SEA_Y-2.8,channel)

func relief(pos: Vector2, radius: float, seed_angle: float, fraction: float, form: String) -> float:
 # Flight probes on the long outer slopes must meet the same triangles as
 # feet and roots. At the waterline shore_height stops accepting footfalls.
 if Site.covers(radius,seed_angle,form) and fraction<.97:
  var ground:=shore_height(pos,radius,seed_angle,form)
  if is_finite(ground):return ground
 return _relief_sample(pos,radius,seed_angle,fraction,form)

func _relief_sample(pos: Vector2, radius: float, seed_angle: float, fraction: float, form: String) -> float:
 var p := (pos/radius).rotated(seed_angle)
 var h:float
 var edge_fade:=1.0-smoothstep(0.70,1.0,fraction)
 if form=="crown":
  # Keep the landing and the approach corridor level. Scalloped shelves fan
  # out from the harbour. Broad ramps between them are walkable in both directions.
  var a:=pos.angle()
  var run:=pos.length()+minf(1.,pos.length()/93.)*(13.*sin(4.*a)+8.*sin(3.*a))
  # Cliff faces alternate with four radial ramps on every level.
  var ramp:=smoothstep(.30,.93,absf(cos(a*2.)))
  var width:=lerpf(4.,26.,ramp)
  var rise:=18.*smoothstep(90.-width,90.+width,run)+23.*smoothstep(168.-width,168.+width,run)
  rise+=21.*smoothstep(249.-width,249.+width,run)+17.*smoothstep(330.-width,330.+width,run)
  h=rise*(1.-smoothstep(.83,1.,fraction))
  # Broad ravine on the approach to the sheltered apron.
  if pos.y>0.:h*=lerpf(1.,smoothstep(22.,145.,absf(pos.x+30.)),smoothstep(28.,97.,pos.y))
  return h
 elif form=="delta":
  # Two tidal channels fork around long alluvial bars and open into the sea.
  var fork:=0.10+0.27*smoothstep(-0.45,0.72,p.y)
  var channels:=absf(absf(p.x-0.11*sin(4.0*p.y))-fork)
  var bar:=smoothstep(0.035,0.135,channels)
  h=lerpf(SEA_Y-2.8,edge_fade*(2.0+6.0*mound(p,Vector2(-0.48,-0.2),Vector2(0.26,0.58))),bar)
 elif form=="rift":
  var bank:=absf(p.x-0.13*sin(p.y*3.0))
  var cliffs:=smoothstep(0.10,0.23,bank)*(1.0-smoothstep(0.33,0.70,bank))
  h=lerpf(SEA_Y-3.0,radius*cliffs*(0.28+0.055*cos(6*p.y))*edge_fade,smoothstep(0.065,0.16,bank))
 elif form=="caldera":
  var rim_distance:=(p/Vector2(0.77,0.64)).length()
  var rim_height:=exp(-pow((rim_distance-0.72)*4.1,2))
  var terrace:=smoothstep(0.18,0.29,rim_height)+smoothstep(0.46,0.59,rim_height)+smoothstep(0.76,0.90,rim_height)
  h=lerpf(SEA_Y-3.3,radius*0.083*terrace*edge_fade,smoothstep(0.27,0.53,rim_distance))
 else:h=ridge_relief(p,radius,fraction,form)
 # Broad gullies and exposed ribs only on high ground, before the road,
 # landing approach and authored foundations take their final grades.
 if h>radius*.062:
  var lobe:=sin(p.x*14.+2.3*sin(p.y*8.))
  var spine:=absf(sin(p.x*21.+p.y*8.+lobe*1.4))
  var basin:=cos(p.y*23.-p.x*7.+lobe*.74)
  var uplift:=.014*basin+.022*(spine-.61)+.008*lobe
  h+=radius*smoothstep(.062,.22,h/radius)*uplift
 var corridor := Vector2(PAD_FROM_CENTER.x,maxf(pos.y,PAD_FROM_CENTER.y))
 h *= smoothstep(17.0,34.0,pos.distance_to(corridor))
 if market_district and form=="spurs" and is_equal_approx(seed_angle,6.8) and radius==86.:
  for rect:Rect2 in MARKET_PLOTS:
   h*=smoothstep(5.,11.,pos.distance_to(pos.clamp(rect.position,rect.end)))
 if Site.covers(radius,seed_angle,form):
  h=Site.terrace(pos,Headland.sculpt(pos,h,fraction,SEA_Y))
  h=Headland.soundings(pos,h,fraction,SEA_Y)
 if form=="mesa" and is_equal_approx(seed_angle,1.7) and radius==94.:
  h=preload("res://scripts/table_plan.gd").foundation(pos,h)
 if form=="rift" and is_equal_approx(seed_angle,13.6) and radius==148.:
  h=preload("res://scripts/meridian_plan.gd").foundation(pos,h)
 if form=="spurs" and is_equal_approx(seed_angle,10.2) and radius==132.:
  h=preload("res://scripts/atoll_plan.gd").foundation(pos,h)
 if form=="spurs" and is_equal_approx(seed_angle,8.5) and radius==92.:
  h=preload("res://scripts/ranch_plan.gd").foundation(pos,h)
 if form=="caldera" and is_equal_approx(seed_angle,15.3) and radius==143.:
  h=preload("res://scripts/kiln_plan.gd").foundation(pos,h)
 if form=="summit" and is_equal_approx(seed_angle,3.4) and radius==94.:
  # The orchard benches sit just above a volcanic spur. Keep the old
  # settlement, landing gear and the route down to the wharf at grade.
  var x:=absf(pos.x+28.)
  var cut:=(1.-smoothstep(19.,36.,x))*smoothstep(-16.,3.,pos.y)*(1.-smoothstep(38.,42.,pos.y))
  var grade:=clampf((38.-pos.y)/11.,0.,3.)
  h=lerpf(h,maxf(0.,1.48*grade-.79),cut)
 if form=="delta" and is_equal_approx(seed_angle,11.9) and radius==136. and pos.y>60.:
  h=delta_harbour(pos,h)
 if form=="ridge" and seed_angle==0.0 and radius==94.0:
  var from_pad:=pos-PAD_FROM_CENTER
  var track:=track_point(from_pad)
  h=lerpf(track.y,h,smoothstep(4,13,from_pad.distance_to(Vector2(track.x,track.z))))
  for clearing:Vector3 in [MEADOW_PAD,SURVEY_FLAT]:
   var d:=from_pad.distance_to(Vector2(clearing.x,clearing.z))
   h=lerpf(clearing.y,h,smoothstep(9.0,15.0,d))
 return h

func seabed(pos: Vector2, radius: float, seed_angle: float) -> float:
 # Offshore stacks break the surface at the mouth of the northern inlet.
 var p := (pos/radius).rotated(seed_angle)
 var stacks := 0.29*mound(p,Vector2(-0.54,-1.37),Vector2(0.13,0.12))
 stacks += 0.21*mound(p,Vector2(-0.78,-1.48),Vector2(0.10,0.14))
 stacks += 0.14*mound(p,Vector2(0.93,0.91),Vector2(0.13,0.085))
 return SEA_Y+radius*(stacks-0.055)

func surface_point(angle: float, distance: float, y: float) -> Vector3:
 var pos := polar(angle,distance)
 return Vector3(pos.x,y,pos.y)

func begin(material: Material) -> SurfaceTool:
 var surface := SurfaceTool.new()
 surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 surface.set_material(material)
 return surface

func finish(root: Node3D, surface: SurfaceTool, label: String) -> MeshInstance3D:
 surface.index()
 return _attach(root,surface.commit(),label)

func _attach(root:Node3D,mesh:Mesh,label:String) -> MeshInstance3D:
 var node := MeshInstance3D.new()
 node.name = label
 if label=="Terrain":node.add_to_group(preload("scenery_lod.gd").GROUP)
 node.mesh = mesh
 node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 root.add_child(node)
 return node

func vertex(surface: SurfaceTool, pos: Vector3, uv: Vector2, color: Color, normal: Vector3) -> void:
 surface.set_color(color)
 surface.set_normal(normal)
 surface.set_uv(uv)
 surface.add_vertex(pos)

# Interpolate the two triangles actually rendered in each annular terrain cell.
# Keep the cache local to the current island during a headless bake.
var height_key:=Vector3.INF
var height_form:=""
var corners:Dictionary[Vector2i,Vector3]={}

# Render mesh, collision and the surface query must use identical tessellation.
func land_rings(form:String,radius:=0.,angle:=0.) -> int:
 if Site.covers(radius,angle,form):return Headland.RINGS
 return 60 if form in ["crown","delta","summit","caldera"] else MEADOW

# The base grid has long, sheared cells at the outer capes. Erode only
# exposed uplands. Always use original neighbours so the same shore is
# obtained when the atlas, the player or a tree asks for a point first.
var _bed:Dictionary[Vector2i,Vector3]={}

func _stratum(j:int,i:int)->Vector3:
 var k:=Vector2i(posmod(j,SEGMENTS),i)
 if _bed.has(k):return _bed[k]
 var a:=TAU*k.x/SEGMENTS
 var f:=Headland.fraction(i)
 var p:=polar(a,Site.RADIUS*headland(a,Site.ANGLE)*f)
 var h:=_relief_sample(p,Site.RADIUS,Site.ANGLE,f,"ridge")
 var point:=Vector3(p.x,h,p.y)
 _bed[k]=point
 return point

func _shoulder(j:int,i:int)->Vector3:
 var at:=_stratum(j,i)
 var weight:=Headland.weathering(at,i)
 if weight<=.001:return at
 # A symmetric nine-tap filter along and across the ridge. Restrict
 # erosion near valley floors rather than pouring sediment into inlets.
 var cross:float=_stratum(j-1,i).y+_stratum(j+1,i).y
 var run:float=_stratum(j,i-1).y+_stratum(j,i+1).y
 var outer:float=_stratum(j-1,i-1).y+_stratum(j+1,i-1).y+_stratum(j-1,i+1).y+_stratum(j+1,i+1).y
 var bank:=.25*at.y+.125*(cross+run)+.0625*outer
 at.y=lerpf(at.y,bank,weight)
 return at

func _survey_key(radius:float,angle:float,form:String)->void:
 var identity:=Vector3(radius,angle,0)
 if identity!=height_key or form!=height_form:
  height_key=identity;height_form=form;corners.clear()

func land_corner(sector:int,row:int,radius:float,angle:float,form:String) -> Vector3:
 _survey_key(radius,angle,form)
 var key:=Vector2i(posmod(sector,SEGMENTS),row)
 if corners.has(key):return corners[key]
 if Site.covers(radius,angle,form):
  var crest:=_shoulder(key.x,row)
  corners[key]=crest
  return crest
 var a:=TAU*key.x/SEGMENTS
 var fraction:=float(row)/land_rings(form,radius,angle)
 var p:=polar(a,radius*headland(a,angle)*fraction)
 var corner:=Vector3(p.x,relief(p,radius,angle,fraction,form),p.y)
 corners[key]=corner
 return corner

func shore_height(p:Vector2,radius:float,angle:float,form:String) -> float:
 _survey_key(radius,angle,form)
 var a:=fposmod((p/Vector2(1,.90)).angle(),TAU)
 var sector:=floori(a*SEGMENTS/TAU)
 var rings:=land_rings(form,radius,angle)
 var left:=land_corner(sector,rings,radius,angle,form)
 var right:=land_corner(sector+1,rings,radius,angle,form)
 var l:=Vector2(left.x,left.z);var r:=Vector2(right.x,right.z)
 var det:=l.cross(r)
 var u:=p.cross(r)/det;var v:=l.cross(p)/det
 var fraction:=u+v
 var bay:=angle==0. and radius==94. and form=="ridge" and Cove.Plan.landscaped(p)
 if fraction>=1. and bay:
  var flat:=Cove.Plan.ground(p,SEA_Y-5.)
  return flat if flat>SEA_Y else -INF
 if fraction>=.97 and not bay:return -INF
 var row:=maxi(0,floori(fraction*rings))
 var second:=v*rings>(fraction*rings-row)*(row+1)
 if Site.covers(radius,angle,form):
  row=Headland.cell(fraction)
  # The diagonal runs from (inner,0) to (0,outer) in the spoke basis.
  var outer:=Headland.fraction(row+1)
  second=v>outer*inverse_lerp(Headland.fraction(row),outer,fraction)
 var p0:=land_corner(sector,row,radius,angle,form)
 var p1:=land_corner(sector,row+1,radius,angle,form)
 var p2:=land_corner(sector+1,row+1,radius,angle,form)
 if row>0 and second:
  p1=p2;p2=land_corner(sector+1,row,radius,angle,form)
 var x:=Vector2(p1.x-p0.x,p1.z-p0.z);var y:=Vector2(p2.x-p0.x,p2.z-p0.z)
 var delta:=p-Vector2(p0.x,p0.z)
 var bary:=Vector2(delta.cross(y),x.cross(delta))/x.cross(y)
 var height:=p0.y+bary.x*(p1.y-p0.y)+bary.y*(p2.y-p0.y)
 return Cove.Plan.ground(p,height) if bay else height

# Cut the same opening through the terrain and the suspended sea. Preserve
# the original facets outside the intersected triangles (including the depot).
func cut_lip(surface:SurfaceTool,tri:PackedVector3Array,cut:Rect2,tint:Color,sea:bool) -> void:
 var rest:=tri
 for edge in 4:
  var axis:=1 if edge<2 else 0
  var dim:=axis*2
  var lo:=edge%2==0
  var plane:=cut.position[axis] if lo else cut.end[axis]
  var inside:=PackedVector3Array()
  var outside:=PackedVector3Array()
  var a:=rest[-1]
  for b in rest:
   var keep:bool=(b[dim]<plane)==lo
   if keep!=((a[dim]<plane)==lo):
    var seam:Vector3=a.lerp(b,(plane-a[dim])/(b[dim]-a[dim]))
    seam[dim]=plane
    inside.append(seam);outside.append(seam)
   if keep:outside.append(b)
   else:inside.append(b)
   a=b
  for k in range(2,outside.size()):
   var face:=[outside[0],outside[k-1],outside[k]]
   if not sea:
    for idx in 3:
     var p:Vector3=face[idx]
     if cut.grow(.001).has_point(Vector2(p.x,p.z)):face[idx].y=0.
   var normal:Vector3=(face[2]-face[0]).cross(face[1]-face[0]).normalized()
   if normal.is_zero_approx():continue
   for p in face:vertex(surface,p,Vector2(-1,0) if sea else Vector2.ZERO,tint,normal)
  if inside.size()<3:return
  rest=inside

# Standalone packages bake the immutable triangles once. The chart, collision
# and grass all read these same vertices. Materials belong to this flight.
func shore_file(radius:float,depth:float,angle:float,form:String,cut:Rect2) -> String:
 var echo:=radius==94. and angle==0. and form=="ridge"
 var inputs:=[radius,depth,angle,form,cut,market_district,"orchard-terraces-v7" if echo else "relief-v2"]
 if Site.covers(radius,angle,form):inputs.append("nearshore-v6")
 return "res://data/coasts/"+var_to_bytes(inputs).hex_encode().sha256_text()+".res"

func _read_shore(root:Node3D,path:String) -> MeshInstance3D:
 if not FileAccess.file_exists(path):return null
 var bundle:=ResourceLoader.load(path,"Resource",ResourceLoader.CACHE_MODE_IGNORE_DEEP)
 if not bundle or not bundle.has_meta("ground") or not bundle.has_meta("water"):return null
 var terrain:=bundle.get_meta("ground") as ArrayMesh
 var lagoon:=bundle.get_meta("water") as ArrayMesh
 if not terrain or not lagoon or terrain.get_surface_count()!=1 or lagoon.get_surface_count()!=1:return null
 terrain.surface_set_material(0,land)
 lagoon.surface_set_material(0,water)
 var ground:=_attach(root,terrain,"Terrain")
 _attach(root,lagoon,"Water")
 return ground

# Match the wet shore triangles from the survey. Dry stretches are collapsed
# to one quad, so coarser terrain LODs still have water underneath. U=2
# indicates a depth-derived surf coordinate instead of a radial fraction.
func _tidal_fan(pool:SurfaceTool,rows:Array,rings:int,j:int,k:int) -> void:
 var prev:=0
 var wet:=false
 for step in range(1,rings+1):
  var a:Vector3=rows[step][j]
  var b:Vector3=rows[step][k]
  var marsh:=minf(a.y,b.y)<SEA_Y+.13
  if marsh and step-prev>1:
   _sheet(pool,rows,prev,step-1,j,k)
   prev=step-1
  if wet or marsh or step==rings:
   _sheet(pool,rows,prev,step,j,k)
   prev=step
  wet=marsh

func _sheet(pool:SurfaceTool,rows:Array,lo:int,hi:int,j:int,k:int) -> void:
 for v in ([0,1,2] if lo==0 else [0,1,2,0,2,3]):
  var bed:Vector3=rows[hi if v==1 or v==2 else lo][j if v<2 else k]
  var depth:=clampf((SEA_Y-bed.y)*.045,-.24,.37)
  vertex(pool,Vector3(bed.x,SEA_Y,bed.z),Vector2(2.,depth),Color.WHITE,Vector3.UP)

func _generate_shore(root:Node3D,radius:float,depth:float,seed_angle:float,form:String,cut:Rect2) -> MeshInstance3D:
 var echo:=radius==94. and seed_angle==0. and form=="ridge"
 var threshold:=Site.covers(radius,seed_angle,form)
 var terrain := begin(land)
 var lagoon := begin(water)
 # The same sampled vertices form the visible ridges, beach and walking surface.
 var rows: Array[PackedVector3Array] = []
 var tints: Array[PackedColorArray] = []
 var shores:Array[PackedFloat32Array]=[]
 const SHELF := 19
 var rings:=land_rings(form,radius,seed_angle)
 for row in range(rings+SHELF+6):
  var points := PackedVector3Array()
  var colors := PackedColorArray()
  var offsets:=PackedFloat32Array()
  for j in SEGMENTS:
   var a := TAU*j/SEGMENTS
   var shore := radius*headland(a,seed_angle)
   var edge := radius*rim(a,seed_angle)
   var distance: float
   var height: float
   var tint: Color
   if row<=rings:
    var fraction := Headland.fraction(row) if threshold else float(row)/rings
    distance=shore*fraction
    var here:=polar(a,distance)
    height=land_corner(j,row,radius,seed_angle,form).y if threshold else relief(here,radius,seed_angle,fraction,form)
    tint=Color("7ca06d").lerp(Color("b9c688"),0.5+0.5*sin(a*6+fraction*9)*fraction)
    if form=="crown":
     var upland:=smoothstep(9.,62.,height)
     tint=Color("72b893").lerp(Color("97bfb6"),upland)
     tint=tint.lerp(Color("d69aa0"),.37*smoothstep(.62,1.,sin(a*4.+fraction*9.)))
    elif form=="caldera":tint=Color("976d55").lerp(Color("d1a077"),0.5+0.5*sin(height*0.55))
    elif form=="rift":tint=Color("7e9992").lerp(Color("b4a7bb"),smoothstep(2,32,height))
    var strata := 0.5+0.5*sin(height*0.33+a*2.0)
    var rock := Color("97878a").lerp(Color("c1ab92"),strata*0.29)
    tint=tint.lerp(rock,smoothstep(0.12,0.29,height/radius))
    tint=tint.lerp(Color("afa583"),smoothstep(-0.3,1.8,-height))
    tint=tint.lerp(Color("dfcd9e"),smoothstep(0.87,1.0,fraction))
   elif row<=rings+SHELF:
    var fraction := pow(float(row-rings)/SHELF,1.3)
    distance=lerpf(shore,edge,fraction)
    var estuary:=relief(polar(a,shore),radius,seed_angle,1.0,form)
    height=lerpf(estuary,seabed(polar(a,distance),radius,seed_angle),smoothstep(0.0,0.095,fraction))
    if threshold:height=Headland.reef(polar(a,distance),height,SEA_Y)
    height=lerpf(height,SEA_Y-0.25,smoothstep(0.90,1.0,fraction))
    tint=Color("d9c598").lerp(Color("ab9989"),smoothstep(0.02,0.13,fraction))
    tint=tint.lerp(Color("92a477"),smoothstep(0.04,0.13,height/radius))
   else:
    var band := row-rings-SHELF-1
    var weathering := 1.0+0.055*sin(a*9+seed_angle)+0.037*cos(a*13+band)
    distance=edge*[0.986,0.91,0.74,0.43,0.0][band]
    height=SEA_Y-depth*[0.08,0.22,0.42,0.73,1.0][band]*weathering
    if band==4:height=SEA_Y-depth
    tint=Color(["baa188","847784","796b78","636778","465666"][band])
   if cut.has_area() and row<=rings:
    var ground_at:=polar(a,distance)
    # Keep a level collar for the largest polar cells near the ramp lip.
    var gap:=ground_at.distance_to(ground_at.clamp(cut.position,cut.end))
    height*=smoothstep(4.,12.,gap) if ground_at.x<cut.end.x else smoothstep(0.,4.,gap)
   offsets.append(distance-shore)
   points.append(surface_point(a,distance,height))
   colors.append(tint.srgb_to_linear())
  rows.append(points)
  tints.append(colors);shores.append(offsets)
 # Derive the normals on the same radial lattice as the collision mesh.
 # Blend across rolling ground, but preserve the sharp lip of a cliff.
 var normals:Array[PackedVector3Array]=[]
 for row in rings+1:
  var band:=PackedVector3Array()
  var palette:=tints[row]
  for j in SEGMENTS:
   var tangent:=rows[row][(j+1)%SEGMENTS]-rows[row][j-1]
   var outwards:=rows[mini(row+1,rings)][j]-rows[maxi(0,row-1)][j]
   band.append(tangent.cross(outwards).normalized() if row else Vector3.UP)
   if threshold:palette[j]=Headland.pigment(rows[row][j],band[j],palette[j])
  if threshold:tints[row]=palette
  normals.append(band)
 for j in SEGMENTS:
  var k := (j+1)%SEGMENTS
  for row in rows.size()-1:
   var corners := [rows[row][j],rows[row+1][j],rows[row+1][k],rows[row][k]]
   var colors := [tints[row][j],tints[row+1][j],tints[row+1][k],tints[row][k]]
   if echo and row<=rings+SHELF and j<SEGMENTS/2 and Cove.affected(corners):
    Cove.patch(terrain,corners,colors)
    continue
   var clips:=false
   if cut.has_area() and row<rings:
    var area:=Rect2(Vector2(corners[0].x,corners[0].z),Vector2.ZERO)
    for p in corners:area=area.expand(Vector2(p.x,p.z))
    clips=area.intersects(cut)
   for tri in [[0,1,2],[0,2,3]]:
    if (row==0 and tri[1]==2) or (row==rows.size()-2 and tri[1]==1):continue
    if clips:
     cut_lip(terrain,PackedVector3Array([corners[0],corners[tri[1]],corners[tri[2]]]),cut,colors[0],false)
     continue
    var normal: Vector3=(corners[tri[2]]-corners[tri[0]]).cross(corners[tri[1]]-corners[tri[0]]).normalized()
    for index in tri:
     var pigment:Color=colors[index]
     if form=="crown" and normal.y<.83:
      var basalt:=Color("45415d").lerp(Color("855d70"),.45+.29*sin(corners[index].y*.84))
      pigment=pigment.lerp(basalt.srgb_to_linear(),1.-smoothstep(.62,.83,normal.y))
     # Signed distance along the same generator spokes as the tide.
     var ring:=row+int(index==1 or index==2)
     var spoke:=j if index<2 else k
     var offset:=shores[ring][spoke]
     var shading:=normal
     if row<rings:
      var soft:=normals[ring][spoke]
      # The fractured cap is a separate rock surface. Below it a rolling
      # hillside should not alternate between sharp and smooth diagonals.
      shading=soft if threshold else normal.lerp(soft,.97*smoothstep(.48,.93,normal.dot(soft))).normalized()
     vertex(terrain,corners[index],Vector2(offset,1.),pigment,shading)
  # A continuous water level also fills the channels and tarns cut into the land.
  var water_tri:=PackedVector3Array([Vector3.UP*SEA_Y])
  for end in [j,k]:
   var angle:float=TAU*end/SEGMENTS
   water_tri.append(surface_point(angle,radius*headland(angle,seed_angle),SEA_Y))
  if cut.has_area():cut_lip(lagoon,water_tri,cut,Color.WHITE,true)
  elif threshold:_tidal_fan(lagoon,rows,rings,j,k)
  else:
   for p in water_tri:vertex(lagoon,p,Vector2(-1,0),Color.WHITE,Vector3.UP)
  # Four subdivision rings keep the surf band close to the shore at this scale.
  var bands := [0.0,0.035,0.12,0.84,1.0]
  for n in bands.size()-1:
   for index in [0,1,2,0,2,3]:
    var a := TAU*(j+int(index>=2))/SEGMENTS
    var band: float = bands[n+int(index==1 or index==2)]
    var distance := radius*lerpf(headland(a,seed_angle),rim(a,seed_angle),band)
    var surf:=Vector2(a/TAU,band)
    if threshold:
     var bank:Vector3=rows[rings][j if index<2 else k]
     var foot:=clampf((SEA_Y-bank.y)*.045,-.24,.37)
     surf=Vector2(2.,lerpf(foot,1.,band))
    vertex(lagoon,surface_point(a,distance,SEA_Y),surf,Color.WHITE,Vector3.UP)
 var ground := finish(root,terrain,"Terrain")
 var levels:Array[ArrayMesh]=[]
 for stride in [2,4]:
  levels.append(_relief_level(rows,normals,tints,shores,rings,cut,stride))
 ground.mesh.set_meta(&"relief_levels",levels)
 finish(root,lagoon,"Water")
 return ground

# Resample the actual coast lattice, including the cave opening. The near
# mesh remains the sole source for the atlas, collisions and field surveys.
func _relief_level(rows:Array,normals:Array,tints:Array,shores:Array,rings:int,cut:Rect2,stride:int) -> ArrayMesh:
 var level:=SurfaceTool.new()
 level.begin(Mesh.PRIMITIVE_TRIANGLES)
 var bands:=range(0,rings,stride)
 # Keep the narrow offshore stacks separate. Connecting their peaks
 # straight to the rim makes a false spit of land across the lagoon.
 bands.append_array(range(rings,rows.size()))
 for j in range(0,SEGMENTS,stride):
  var k:=(j+stride)%SEGMENTS
  for b in bands.size()-1:
   var row:int=bands[b]
   var outer:int=bands[b+1]
   var points:=[rows[row][j],rows[outer][j],rows[outer][k],rows[row][k]]
   var clips:=false
   if cut.has_area() and row<rings:
    var rect:=Rect2(Vector2(points[0].x,points[0].z),Vector2.ZERO)
    for pos:Vector3 in points:rect=rect.expand(Vector2(pos.x,pos.z))
    clips=rect.intersects(cut)
   for tri in [[0,1,2],[0,2,3]]:
    if (row==0 and tri[1]==2) or (outer==rows.size()-1 and tri[1]==1):continue
    if clips:
     cut_lip(level,PackedVector3Array([points[0],points[tri[1]],points[tri[2]]]),cut,tints[row][j],false)
     continue
    var face:Vector3=(points[tri[2]]-points[0]).cross(points[tri[1]]-points[0]).normalized()
    for corner:int in tri:
     var band:=outer if corner==1 or corner==2 else row
     var spoke:=j if corner<2 else k
     var normal:Vector3=normals[band][spoke] if row<rings else face
     vertex(level,points[corner],Vector2(shores[band][spoke],1.),tints[band][spoke],normal)
 level.index()
 return level.commit()

func build(parent: Node3D, center: Vector3, radius: float, depth: float, seed_angle: float, form: String,cut:=Rect2()) -> MeshInstance3D:
 var root := Node3D.new()
 root.name = "OpenIsland"
 parent.add_child(root, true)
 root.position = center
 var file:=shore_file(radius,depth,seed_angle,form,cut)
 var ground:=_read_shore(root,file)
 if not ground:
  ground=_generate_shore(root,radius,depth,seed_angle,form,cut)
 add_falls(root,radius,depth,seed_angle)
 return ground

# The Atlas and the named shores share the same spillways and water clock.
func add_falls(root:Node3D,radius:float,depth:float,seed_angle:float) -> void:
 var sheets := begin(falls)
 var cloud := MultiMesh.new()
 cloud.transform_format = MultiMesh.TRANSFORM_3D
 cloud.use_custom_data = true
 var puff := QuadMesh.new()
 puff.size = Vector2(2.1,1.4)
 puff.material = spray
 cloud.mesh = puff
 cloud.instance_count = FALLS.size()*8
 for i in FALLS.size():
  var arc: Vector2 = FALLS[i]
  var length_scale := 0.68+0.16*sin(i*3.4+seed_angle)
  for j in int(arc.y):
   for row in 5:
    for k in [0,1,2,0,2,3]:
     var u := (j+float(k==2 or k==3))/arc.y
     var v := (row+float(k==1 or k==2))/5.0
     var angle := TAU*(arc.x+u*arc.y)/SEGMENTS
     var radial := rim(angle,seed_angle)+0.035*sin(v*PI*0.68)
     var height := SEA_Y-depth*length_scale*v*v
     vertex(sheets,surface_point(angle,radius*radial,height),Vector2(u,v),Color(float(i)/FALLS.size(),0,0),Vector3.UP)
  for j in 8:
   var fraction := fmod(j*0.618+i*0.26,1.0)
   var angle := TAU*(arc.x+arc.y*(0.10+fraction*0.80))/SEGMENTS
   var base := surface_point(angle,radius*(rim(angle,seed_angle)+0.035),SEA_Y-depth*length_scale*(0.48+0.24*fraction))
   cloud.set_instance_transform(j*FALLS.size()+i,Transform3D(Basis(Vector3.UP,PI*0.5-angle),base))
   cloud.set_instance_custom_data(j*FALLS.size()+i,Color(fmod(j*0.382+i*0.342,1.0),clampf(radius/100.0,0.23,1.0),0))
 finish(root,sheets,"Waterfalls")
 var mist := MultiMeshInstance3D.new()
 mist.name = "RisingSpray"
 mist.add_to_group("sky_particles")
 mist.multimesh = cloud
 mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 mist.extra_cull_margin = 8.0
 root.add_child(mist)


# Bake root contact and projected crowns into one
# single-channel map in island space so the same shadows survive frame shifts.
const SHADE_SIZE:=384
var stamps:Dictionary={}

func _shade(image:Image,at:Vector2,diameter:float,dense:bool) -> void:
 var width:=maxi(4,roundi(diameter))
 var key:=width if dense else -width
 if not stamps.has(key):
  var brush:=Image.create(width,width,false,Image.FORMAT_RGBA8)
  for y in width:
   for x in width:
    var p:=(Vector2(x+.5,y+.5)/width-Vector2.ONE*.5)*2
    var a:=1.0-smoothstep(.12 if dense else .43,1.0,p.length())
    brush.set_pixel(x,y,Color(0,0,0,a*(.91 if dense else .7)))
  stamps[key]=brush
 image.blend_rect(stamps[key],Rect2i(0,0,width,width),Vector2i((at-Vector2.ONE*width*.5).round()))

func bake_canopy(ground:MeshInstance3D,trees:Array[Transform3D],radius:float,layout:Dictionary) -> void:
 if trees.is_empty() and layout.is_empty():return
 var img:=Image.create(SHADE_SIZE,SHADE_SIZE,false,Image.FORMAT_RGBA8)
 img.fill(Color.WHITE)
 var scale:=SHADE_SIZE/(radius*2.65)
 var center:=Vector2.ONE*SHADE_SIZE*.5
 var origin:Vector3=ground.get_parent().position
 for tree in trees:
  var base:=tree.origin-origin
  var at:=center+Vector2(base.x,base.z)*scale
  var height:=tree.basis.y.length()*scale
  _shade(img,at,.51*height,true)
  _shade(img,at+Vector2(.21,.18)*height,.83*height,false)
  _shade(img,at+Vector2(.45,.40)*height,1.2*height,false)
 for plot:Dictionary in layout.get("plots",[]):
  var at:=center+Vector2(plot.center[0],plot.center[2])*scale
  _shade(img,at,1.45*scale*maxf(plot.width,plot.depth),true)
 if layout.has("paving_shade"):
  preload("paving_shade.gd").draw(img,center,scale,layout.paving_shade)
 img.convert(Image.FORMAT_R8);img.generate_mipmaps()
 var material:=ground.mesh.surface_get_material(0) as ShaderMaterial
 if material==land:material=land.duplicate()
 material.set_shader_parameter("occlusion",ImageTexture.create_from_image(img))
 material.set_shader_parameter("shade_scale",scale/SHADE_SIZE)
 if ground.mesh.surface_get_material(0)!=material:ground.mesh.surface_set_material(0,material)

# Cluster small plants in the meadow and leave the landing pad and its lifts clear.
# Each species draws in one batch per island, including on the mobile renderer.
func plant_shore(ground: MeshInstance3D, radius: float, seed_angle: float, form: String, reserved:=Callable()) -> void:
 var plants:=shore_patches(radius,seed_angle,form,reserved)
 for model:String in plants:plant_batch(ground.get_parent(),model,plants[model])

func shore_patches(radius:float,seed_angle:float,form:String,reserved:=Callable()) -> Dictionary:
 var batches:={}
 var rng := RandomNumberGenerator.new()
 rng.seed = 15103+roundi(seed_angle*100)
 var species := ["grass_large","plant_bushLarge","flower_yellowA","flower_purpleA"]
 var patches: Array[Vector3] = []
 for i in 76:
  var a := TAU*i/76.0+rng.randf_range(-0.08,0.08)
  patches.append(surface_point(a,radius*headland(a,seed_angle)*rng.randf_range(0.18,0.94),0))
 for model in species:
  var plants: Array[Transform3D] = []
  var count := 5 if model=="grass_large" else 3
  for cluster in patches.size():
   for i in count:
    var pos := patches[cluster]+Vector3(rng.randf_range(-0.85,0.85),0,rng.randf_range(-0.85,0.85))
    var flat := Vector2(pos.x,pos.z)
    if reserved.is_valid() and reserved.call(flat):continue
    if flat.distance_to(PAD_FROM_CENTER)<10:continue
    pos.y=shore_height(flat,radius,seed_angle,form)
    if not is_finite(pos.y) or pos.y<0.02:continue
    var size_m := rng.randf_range(0.9,2.6)
    if model=="plant_bushLarge":
     if cluster%3!=0:continue
     size_m *= 1.55
    if model.begins_with("flower") and (cluster%2==0)!=(model=="flower_yellowA"):continue
    plants.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*size_m),pos-Vector3.UP*0.035))
  batches[model]=plants
 return batches

func plant_batch(parent: Node3D, model: String, transforms: Array[Transform3D], understory:ShaderMaterial=null) -> ShaderMaterial:
 if transforms.is_empty():return null
 if model=="tree_detailed" and not plant_meshes.has(model):
  for level in 3:
   plant_meshes[model+str(level)]=preload("res://scripts/orchard_tree.gd").new().grow(level)
  plant_meshes[model]=plant_meshes[model+"0"]
 elif not plant_meshes.has(model):
  plant_meshes[model]=preload("biome_groves.gd").new().shape(model)
 if model=="tree_detailed":
  var leaves:ShaderMaterial=plant_meshes[model].surface_get_material(0).duplicate()
  var levels:=[]
  for i in 3:
   var tree:=plant_meshes[model+str(i)].duplicate() as ArrayMesh
   tree.surface_set_material(0,leaves)
   levels.append(tree)
  preload("scenery_lod.gd").grove(parent,levels,transforms,[142.,420.,1720.])
  return leaves
 var instances := MultiMesh.new()
 instances.transform_format = MultiMesh.TRANSFORM_3D
 instances.mesh = plant_meshes[model]
 instances.instance_count = transforms.size()
 for i in transforms.size():instances.set_instance_transform(i,transforms[i])
 var grove := MultiMeshInstance3D.new()
 grove.multimesh = instances
 grove.material_override = understory
 # Flower clumps are smaller than a pixel beyond the grove.
 grove.visibility_range_end=210.0
 grove.visibility_range_end_margin=12.0
 grove.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(grove)
 return null

func cloud_boundary(parent: Node3D, center: Vector3, shell: float, seed_angle: float) -> MultiMeshInstance3D:
 var banks := MultiMesh.new()
 banks.transform_format=MultiMesh.TRANSFORM_3D
 banks.use_custom_data=true
 var quad := QuadMesh.new()
 quad.size=Vector2.ONE
 var material := ShaderMaterial.new()
 material.shader=preload("res://shaders/entry_cloud.gdshader")
 material.set_shader_parameter("eddies",preload("res://scripts/field_noise.gd").texture())
 quad.material=material
 banks.mesh=quad
 banks.instance_count=144
 var rng := RandomNumberGenerator.new()
 rng.seed=20261121+roundi(seed_angle*100)
 for i in banks.instance_count:
  var y := (2.0*i+1.0)/banks.instance_count-1.0
  var azimuth := i*2.399963+seed_angle
  var radial := sqrt(1.0-y*y)
  var dir := Vector3(cos(azimuth)*radial,y*CLOUD_HEIGHT,sin(azimuth)*radial)
  # Weather fronts form broken arcs rather than an outlined, uniform envelope.
  var front:=0.5+0.5*sin(azimuth*3.0+2.7*y+seed_angle)*cos(y*4.0-azimuth)
  var pos := dir*shell*(rng.randf_range(0.89,1.03)+0.10*(front-0.5))
  var scale_m := Vector3(rng.randf_range(0.35,0.64),rng.randf_range(0.17,0.33),0.30)*shell
  banks.set_instance_transform(i,Transform3D(Basis.from_scale(scale_m),pos))
  banks.set_instance_custom_data(i,Color(rng.randf(),front,0))
 var bank := MultiMeshInstance3D.new()
 bank.name="AtmosphereClouds"
 bank.multimesh=banks
 bank.extra_cull_margin=shell*0.34
 bank.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 bank.position=center
 parent.add_child(bank,true)
 return bank
