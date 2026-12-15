# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Low, non-blocking ground cover. Each seed belongs to the island, so visits,
## day/night changes and density settings cannot rearrange the coast.
const Plan=preload("res://scripts/island_plan.gd")
const U:=Vector3.UP
const PAD:=Vector2(-30,48)
const CELLS:=48.
static var prototypes:Dictionary={}
var groups:Dictionary={}
var rng:=RandomNumberGenerator.new()
var coast
var terrain:Array
var layout:Dictionary
var cut:Rect2
var climate
var stone:Color
var blade:Color
var bloom:Color

# Mottled strata, a dark undercut and a lichen cap. Offset the rings rather
# than scaling spheres, so ledges have a broken profile even at grazing angles.
static func pebble(surface:SurfaceTool,variant:int) -> void:
 const N=9
 var vertices:=PackedVector3Array()
 for j in 5:
  for i in N:
   var a:=TAU*i/N
   var radius:float=[.61,.98,.90,.67,.0][j]*(1.+.12*cos(i*7.9+variant)+.098*sin(j*.72+i*4.2))
   var y:float=[-.52,.13,.58,.85,1.][j]+radius*(.09*sin(i*4.2)+.084*cos(a))
   vertices.append(Vector3(cos(a)*radius+.19*y,y,sin(a)*radius+.112*y))
 for j in 4:
  for i in N:
   var l:=j*N+i;var r:=j*N+(i+1)%N
   for k in ([l,r,l+N] if j==3 else [l,r,r+N,l,r+N,l+N]):
    var row:=int(k/N)
    var c:Color=[Color(.21,.24,.27),Color(.5,.49,.51),Color(.73,.71,.65),Color(.88,.87,.75),Color(.92,.97,.79)][row]
    surface.set_color(c*(.95+.08*sin(float(i*31+variant))))
    surface.add_vertex(vertices[k])

static func blade_mesh(surface:SurfaceTool,kind:String) -> void:
 var florets:=kind=="flower"
 var shrub:=kind=="shrub"
 for i in (12 if shrub else 19):
  var a:=i*2.4
  var d:=Vector3(cos(a),0,sin(a))
  var p:=d*(.13+.24*cos(a*2.3))
  var side:=U.cross(d)*(.115 if shrub else .036)
  var h:=.43+.18*sin(i*1.15)
  var joint:=p+d*(.29 if shrub else .09)+U*h*.64
  var tip:=joint+d*(.31 if shrub else .23)+U*h*(.07 if shrub else .72)
  var pts:=[p-U*.11,joint-side,joint+side,tip]
  for k in [0,1,2,2,1,3]:
   var v:Vector3=pts[k]
   surface.set_color(Color(.31,.36,.29) if k==0 else (Color(1,.98,.71) if k==3 else Color(.68,.83,.66)))
   surface.add_vertex(v)
  if florets and i%4==0:
   var stem:=p+U*(.64+.18*sin(i*4.1))
   for k in [p-side*.3-U*.08,p+side*.3-U*.08,stem]:
    surface.set_color(Color(.18,.43,.15));surface.add_vertex(k)
   for j in 5:
    var r:=Vector3(cos(j*1.257),0,sin(j*1.257))
    for k in [stem,stem+r*.105+U*.075,stem+r.rotated(U,1.18)*.1+U*.066]:
     surface.set_color(Color(1,.83,.42) if k==stem else Color.WHITE);surface.add_vertex(k)

# Seed heads and broad leaves share a folded blade with contrasting ridges.
# Colour is a per-instance multiplier, so whole fields use a single material.
static func stalks(surface:SurfaceTool,kind:String) -> void:
 var spikes:=kind=="spike"
 for i in (7 if spikes else 12):
  var a:=2.4*i
  var dir:=Vector3(cos(a),0,sin(a))
  var tangent:=dir.cross(U)
  var base:=dir*(.02+.014*i)-U*.058
  var h:=(.47+.15*cos(i*2.61)) if spikes else .15+.33*(i%4)/3.
  var mid:=base+dir*(.066 if spikes else .16)+U*h
  var tip:=mid+dir*(.075 if spikes else .215)+U*(.09 if spikes else -.065)
  var half_width:=tangent*(.019 if spikes else .092)
  var panel:=[base,mid-half_width,mid+U*.078,mid+half_width,tip]
  for k in [0,1,2,0,2,3,1,4,2,2,4,3]:
   surface.set_color(Color(.24,.32,.21) if k==0 else (Color(.87,.92,.68) if k==2 else Color(.49,.65,.42)))
   surface.add_vertex(panel[k])
  if not spikes:continue
  var ear:=tip+U*.19+dir*.046
  for j in 3:
   var across:=tangent.rotated(U,j*TAU/3.)*.047
   for k in [tip,tip+U*.09+across,ear,tip,ear,tip+U*.09-across]:
    surface.set_color(Color.WHITE if k==ear else Color(.99,.82,.61));surface.add_vertex(k)

# Folded sprays break up the silhouette. The darker underside stays legible
# on Compatibility renderers with no real-time contact shadows.
static func foliage(surface:SurfaceTool) -> void:
 for i in 70:
  var u:=-.88+1.85*i/70.
  var d:=Vector3.RIGHT.rotated(U,2.39996*i)
  var axis:=d*sqrt(1.-u*u)+U*u
  var span:=U.cross(d)
  var reach:=.95+.12*sin(i*8.75)
  var mid:=axis*.92*reach
  var root:=mid*.58+U*.14
  var tip:=mid+axis*.31-U*.102
  var leaves:=[root,mid+span*.195,tip,mid-span*.195,mid+axis*.116+U*.105]
  var c:=Color(.22,.32,.27).lerp(Color(1.,1.,.79),clampf(.41+.4*u+.19*cos(i*5.4),.04,1.))
  for j in [0,1,4,1,2,4,2,3,4,3,0,4]:
   surface.set_color(c*(.74 if j==0 else (1.16 if j==4 else 1.)))
   surface.add_vertex(leaves[j])

static func prototype(kind:String) -> Mesh:
 if prototypes.has(kind):return prototypes[kind]
 var pen:=SurfaceTool.new();pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 pen.set_smooth_group(-1)
 if kind.begins_with("stone"):pebble(pen,kind.right(1).to_int())
 elif kind in ["spike","rosette"]:stalks(pen,kind)
 elif kind=="leaves":foliage(pen)
 else:blade_mesh(pen,kind)
 pen.generate_normals();pen.index()
 var mat:=StandardMaterial3D.new()
 mat.vertex_color_use_as_albedo=true;mat.roughness=.91
 mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 mat.diffuse_mode=BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
 pen.set_material(mat)
 var model:=pen.commit()
 prototypes[kind]=model
 return model

func add(kind:String,at:Vector3,s:Vector3,color:Color,angle:float,normal:=U) -> void:
 var rock:=kind.begins_with("stone")
 # Keep distant stones together. Short cover has smaller culling cells.
 var key:=Vector2i.ZERO if rock else Vector2i(floori(at.x/CELLS),floori(at.z/CELLS))
 if not groups.has(key):groups[key]={}
 var cell:Dictionary=groups[key]
 if not cell.has(kind):cell[kind]=[]
 cell[kind].append([Transform3D((Basis(Quaternion(U,normal))*Basis(U,angle)).scaled_local(s),at),color])

func height(p:Vector2) -> float:
 if p.distance_squared_to(PAD)<81. or Plan.occupied(layout,p,.46):return -INF
 if cut.has_area() and cut.grow(9.).has_point(p):return -INF
 if p.y>54. and absf(p.x+30.)<1.9:return -INF
 return coast.shore_height(p,terrain[0],terrain[1],terrain[2])

func patch(p:Vector2,shore:bool) -> void:
 var y:=height(p)
 if not is_finite(y) or y<coast.SEA_Y-.28:return
 var uphill:float=coast.shore_height(p+Vector2(1.3,.8),terrain[0],terrain[1],terrain[2])
 var bank:=absf(uphill-y)>.59
 var wet:bool=y<.08 and climate.id in ["reed","orchard","autumn","fen"]
 var stone_patch:=bank or shore or rng.randf() < (.6 if climate.id in ["ember","steppe"] else .17)
 var heading:=rng.randf()*TAU
 var axis:=Vector2.RIGHT.rotated(heading)
 var hue:=blade.lerp(Color("dacc73"),rng.randf_range(.0,.27))
 var count:=rng.randi_range(5,10)
 for j in count:
  var t:=float(j)/count
  var q:=p+axis*t*4.9+axis.orthogonal()*rng.randf_range(-1.21,1.21)
  var ground:=height(q)
  if not is_finite(ground) or ground<coast.SEA_Y-.34:continue
  var at:=Vector3(q.x,ground-.031,q.y)
  var size_m:=rng.randf_range(.52,1.16)*(1.21-.49*t)
  var az:=heading+rng.randf_range(-.44,.44)
  if stone_patch and (j<3 or rng.randf()<.48):
   # Follow both gradients. Horizontal pebbles used to project from cliffs
   # in long rows, even where the actual bank was nearly vertical.
   var x:float=coast.shore_height(q+Vector2(.4,0),terrain[0],terrain[1],terrain[2])
   var z:float=coast.shore_height(q+Vector2(0,.4),terrain[0],terrain[1],terrain[2])
   if not is_finite(x) or not is_finite(z):continue
   var n:=Vector3(ground-x,.4,ground-z).normalized()
   if n.y<.48 or (n.y<.68 and j>1):continue
   var scale_m:=size_m*(1.01 if bank else .56)
   var rock:=stone.lerp(Color(climate.recipe.rock),.54 if bank else .21)
   at-=n*scale_m*(.38 if bank else .12)
   add("stone"+str(j%2),at,Vector3(1.32,.69 if bank else .44,.88)*scale_m,rock,az,n)
  elif ground>coast.SEA_Y+.08 and not bank:
   var kind:="grass"
   if j==1 and climate.id in ["orchard","autumn","steppe","reed"]:kind="spike"
   elif j%5==0:kind="rosette" if j and (wet or climate.id in ["autumn","orchard","prism"]) else "shrub"
   elif j%3==0 and not climate.id in ["ember","steppe"]:kind="flower"
   if j==0 and climate.id in ["autumn","orchard","reed"] and count>=8:
    add("leaves",at+U*.18,Vector3(.71,.49,.65)*size_m,hue,az)
   var color:=bloom if kind=="flower" else hue
   if kind=="spike":color=hue.lerp(Color("ffe096"),.67)
   add(kind,at,Vector3(1.43,1.05 if wet else .65,1.43)*size_m,color,az)

func populate(parent:Node3D,surface,geo:Array,habitat,parcels:Dictionary,opening:Rect2,trees:Array=[]) -> void:
 coast=surface;terrain=geo;layout=parcels;climate=habitat;cut=opening
 rng.seed=climate.tile_seed+52149
 stone=Color(climate.recipe.rock).lightened(.18)
 blade=Color(climate.recipe.leaf).lerp(Color(climate.recipe.ground),.48)
 bloom=Color({"autumn":"ffe3a2","reed":"e1a2cb","prism":"91edff","orchard":"ffd86b"}.get(climate.id,"d2bdff"))
 var count:=clampi(roundi(terrain[0]*2.7),230,510)
 for i in count:
  var a:=rng.randf()*TAU
  var edge:=i%4==0
  var fraction:=rng.randf_range(.826,.956) if edge else sqrt(rng.randf_range(.012,.87))
  patch(coast.polar(a,terrain[0]*coast.headland(a,terrain[1])*fraction),edge)
 # Additional close detail alongside the actual road, not across entrances.
 for node:Array in layout.get("road",[]):
  for i in 3:patch(Plan.path_point(node)+Vector2.RIGHT.rotated(rng.randf()*TAU)*rng.randf_range(2.4,6.2),false)
 if climate.key=="reedwater-delta":
  for i in 118:patch(Vector2(rng.randf_range(-59.,5.),rng.randf_range(54.,103.)),i%5==0)
  # Reeds fringe the low shallows. Larger outcrops only on the two headlands.
  for bank_x:float in [-53.,1.]:
   for i in 54:
    var p:=Vector2(bank_x+rng.randf_range(-7.,7.),rng.randf_range(65.,93.))
    var y:=height(p)
    if not is_finite(y) or y<coast.SEA_Y-.45:continue
    var angle:=rng.randf_range(-.72,.72)
    var at:=Vector3(p.x,y-.22,p.y)
    if y<.24:
     add("grass",at,Vector3(1.48,2.2,1.52),blade,angle)
    else:
     var size:=rng.randf_range(.73,1.72)
     add("stone"+str(i%2),at,Vector3(1.08,.82,1.37)*size,stone.lightened(.09),angle)
     if i%2: add("shrub",at+U*(size*.69),Vector3(1.,1.52,1.),blade,angle)
 # Uneven shade-loving skirts break up the horizon at the feet of trees.
 # Use the same budgeted batches as the wild shrubs, never the crop layer.
 if climate.id in ["orchard","autumn","reed"]:
  for tree:Transform3D in trees:
   var local:Vector3=tree.origin-parent.position
   var start:=Vector2(local.x,local.z)
   var az:=rng.randf()*TAU
   for j in rng.randi_range(2,6):
    var q:=start+Vector2.RIGHT.rotated(az+j*.88)*rng.randf_range(.53,1.47)
    var y:=height(q)
    if not is_finite(y) or y<-.1 or absf(y-local.y)>.86:continue
    var size:=rng.randf_range(.44,.97)
    var shade:=blade.lerp(Color("386358"),rng.randf_range(.16,.48))
    add("leaves",Vector3(q.x,y+.17,q.y),Vector3(.89,.66,.83)*size,shade,az+j)
 flush(parent)

func flush(parent:Node3D,field:=false) -> void:
 var root:=Node3D.new();root.name="Crops" if field else "Banks";parent.add_child(root)
 for cell:Dictionary in groups.values():
  for kind:String in cell:
   var rows:Array=cell[kind]
   # Quality settings keep a prefix. Mix in later roadside and bank patches
   # even on Sparse, without consuming the gameplay RNG.
   for j in range(rows.size()-1,0,-1):
    var target:=rng.randi_range(0,j)
    var swap=rows[j];rows[j]=rows[target];rows[target]=swap
   var batch:=MultiMesh.new();batch.transform_format=MultiMesh.TRANSFORM_3D
   batch.use_colors=true;batch.mesh=prototype(kind);batch.instance_count=rows.size()
   for i in rows.size():
    batch.set_instance_transform(i,rows[i][0]);batch.set_instance_color(i,rows[i][1])
   var view:=MultiMeshInstance3D.new();view.multimesh=batch
   view.visibility_range_end=245. if kind.begins_with("stone") else 111.
   view.visibility_range_end_margin=8.
   view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
   # Keep sown rows intact at reduced density. Wild ground cover can thin.
   if not field:view.add_to_group("ground_cover")
   root.add_child(view)
 groups.clear()
