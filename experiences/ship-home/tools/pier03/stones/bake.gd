# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Run in the staged game with --headless --script tools/pier03/stones/bake.gd.
## Plan against both versions of the nursery. Rendering and physics consume
## the same saved geometry without re-sampling the landscape at launch.
const Flight:=preload("res://scripts/egregore_flight.gd")
const Garden:=Flight.OrchardGarden
const Plan:=Garden.Pier
const Carving:=preload("carving.gd")
const OUT:="res://assets/pier03/stones/"
const BAY:=Vector2i(-1,99)
const SEA:=Flight.Shoreline.SEA_Y
var coast:=Flight.Shoreline.new(true)
var layout:Dictionary
var rng:=RandomNumberGenerator.new()
var noise:=FastNoiseLite.new()
var tiles:Dictionary[Vector2i,Carving]={}
var air:Array[AABB]=[]
var roots:Array[Vector3]=[]
var courses:Array[Vector3]=[]

func ground(p:Vector2)->float:
 return coast.shore_height(p,94.,0.,"ridge")

func survey()->void:
 layout=JSON.parse_string(FileAccess.get_file_as_string("res://data/island-settlements-v1.json")).orchard
 layout.waterfront=Plan.WATERFRONT.duplicate()
 var center:=Flight.ISLAND_CENTER-Vector3.UP*(Flight.GROUND_Y+3.9)
 for pass_id in 2:
  for tree:Transform3D in Flight.grove_layout(coast,center,94.,0.,true,"ridge",layout,Rect2()):
   var p:=tree.origin-center
   var root:=Vector3(p.x,p.z,1.9)
   if root not in roots:roots.append(root)
  for row:Dictionary in Garden.fruit_sites(coast,layout,Rect2()):
   var p:Vector3=row.at
   var root:=Vector3(p.x,p.z,1.67 if row.kind in Garden.BERRIES else 2.)
   if root not in roots:roots.append(root)
  if pass_id==0:layout.waterfront.append(Garden.WORKSHOP)

func clear_at(p:Vector2,r:float,cove:bool)->bool:
 if Flight.Plan.occupied(layout,p,r+.32) or Garden.Lanes.reserved(p,minf(r+.26,2.15)):return false
 if Garden.CAMP.grow(r+.76).has_point(p):return false
 if p.y>-.6-r and absf(p.x+30.)<13.3+r and not cove:return false
 if cove:
  # Leave the full Reed berth clear, including the bow and outboard fender.
  if p.y+r>72.8 and p.x<-31.:return false
  if p.y+r>69.4 and p.x-r<-37.15:return false
  if p.x>-33.65 and p.y+r>73.:return false
 elif Plan.COVE.grow(r+.72).has_point(p):return false
 var rel:=p-coast.PAD_FROM_CENTER
 var track:=coast.track_point(rel)
 if rel.distance_to(Vector2(track.x,track.z))<5.2+r:return false
 for flat:Vector3 in [coast.MEADOW_PAD,coast.SURVEY_FLAT]:
  if rel.distance_to(Vector2(flat.x,flat.z))<11.+r:return false
 if Garden._path(rel):return false
 for item in roots:
  if p.distance_squared_to(Vector2(item.x,item.y))<(item.z+r)*(item.z+r):return false
 return true

func register(box:AABB)->void:
 # Adjacent members of a tight cluster share a flight obstacle. Keep the
 # smaller walkable facets separate in the triangle collider.
 for i in air.size():
  if not air[i].intersects(box):continue
  var union:=air[i].merge(box)
  if union.get_volume()<(air[i].get_volume()+box.get_volume())*1.28:
   air[i]=union
   return
 air.append(box)

func block(p:Vector2,radii:Vector3,yaw:float,lift:float,moss:float,crag:=false,cove:=false)->bool:
 var span:=maxf(radii.x,radii.z)
 var y:=ground(p)
 if not is_finite(y) or y+lift+radii.y<SEA+.016:return false
 if not clear_at(p,span*1.19,cove):return false
 var depth:=0.
 if not cove:
  var slope:=falls(p)
  if slope.length()>.94:
   if span<.55:return false
   var lower:=y
   for i in 10:
    var h:=ground(p+Vector2.from_angle(i*TAU/10.)*span*.91)
    if is_finite(h):lower=minf(lower,h)
   depth=minf(5.5*span,y-lower)*smoothstep(.66,1.6,slope.length())
 var cell:=BAY if cove else Vector2i((p/42.).floor())
 if not tiles.has(cell):tiles[cell]=Carving.new()
 var detail:=4 if cove and span>.45 else 3 if span>2.51 or cove and span>.23 else 2 if span>.55 else 1 if span>.21 else 0
 var solid:=lift+radii.y>.17 or (span>.36 and crag)
 var box:=tiles[cell].stone(rng,noise,Vector3(p.x,y+lift,p.y),radii,yaw,detail,moss,crag,solid,depth)
 if not cove and (box.end.y-y>1.24 or crag and span>1.12):register(box)
 return true

func creek()->void:
 # Keep the signature group of sloping, velvet-topped stones beside the
 # boards, in the camera frame of Studio/shore.h. Ease the seaward
 # group back 69 cm to meet the lip of this island's surveyed bank.
 for group in [
  [Vector3(2.8,.138,-5.05),Vector3(.69,.543,.72)],
  [Vector3(2.04,.07,-5.02),Vector3(.32,.275,.30)],
  [Vector3(3.32,.08,-4.69),Vector3(.53,.41,.5)],
  [Vector3(2.06,.016,-3.41),Vector3(.47,.31,.48)],
  [Vector3(2.64,-.07,-3.73),Vector3(.52,.21,.36)],
  [Vector3(-1.32,-.057,-6.64),Vector3(.35,.31,.35)],
  [Vector3(-1.91,-.015,-6.28),Vector3(.227,.232,.36)]]:
  var here:Vector3=Plan.LOCAL*group[0]
  var p:=Vector2(here.x,here.z)
  if group[0].x>0 and group[0].z< -4.5:p.y-=.69
  block(p,group[1],rng.randf_range(-1.4,1.4),here.y-ground(p),.98,false,true)
 for i in 232:
  var x:=rng.randf_range(-8.,9.)
  var z:=Plan.coast(x)+rng.randf_range(-.69,1.07)
  if i<40:
   x=rng.randf_range(-6.96,-6.02)
   z=rng.randf_range(-8.5,-4.3)
  var p:=Vector2(-33.8-x,64.-z)
  var s:=rng.randf_range(.15,.38) if i<54 else rng.randf_range(.039,.147)
  block(p,Vector3(1.13,.71,.9)*s,rng.randf()*TAU,-s*.08,rng.randf_range(.48,.94),false,true)

func falls(p:Vector2)->Vector2:
 var h:=1.28
 var v:=Vector2(ground(p-Vector2.RIGHT*h)-ground(p+Vector2.RIGHT*h),ground(p-Vector2.DOWN*h)-ground(p+Vector2.DOWN*h))
 return v/(h*2.) if v.is_finite() else Vector2.ZERO

func spaced(p:Vector2,r:float)->bool:
 for group:Vector3 in courses:
  if p.distance_squared_to(Vector2(group.x,group.y))<pow(group.z+r,2):return false
 return true

func shelf(p:Vector2,size:float,wall:bool)->void:
 if not is_finite(ground(p)) or not spaced(p,size*.96):return
 var down:=falls(p)
 if down.length_squared()<.07:down=Vector2.from_angle(rng.randf()*TAU)
 var along:=down.normalized().orthogonal()
 var yaw:=-along.angle()
 var cut:=rng.randf_range(.56,.81)
 var height:=rng.randf_range(1.,1.6) if wall else rng.randf_range(.44,.82)
 var green:=rng.randf_range(.54,.9) if wall else rng.randf_range(.69,1.)
 var primary:=Vector3(size,size*height,size*cut)
 if not block(p,primary,yaw,-primary.y*.24,green,wall):return
 courses.append(Vector3(p.x,p.y,size))
 for i in (7 if wall else 4):
  var s:=size*rng.randf_range(.13,.33) if i>1 else size*rng.randf_range(.43,.73)
  var q:=p+along*(size*rng.randf_range(.81,1.34)*(-1. if i%2==0 else 1.))
  q+=down.normalized()*size*rng.randf_range(-.02,.46) if i<2 else down.normalized()*size*rng.randf_range(.22,.92)
  var stone:=Vector3(1.,height*rng.randf_range(.55,1.04),cut)*s
  block(q,stone,yaw+rng.randf_range(-.37,.37),-stone.y*.22,green,wall and s>.58)
 if wall:
  # A second course lower down the scar breaks the smooth slope.
  var toe:=p+down.normalized()*size*.57
  block(toe,Vector3(.89,.53,.61)*size,yaw+.08,-.05*size,green*.83,true)

func ridge()->void:
 for peak:Vector3 in Plan.SPURS:shelf(Vector2(peak.x,peak.y),peak.z,true)
 for row:Vector3 in [
  Vector3(-20,-25,3.65),Vector3(-24,-40,3.3),
  Vector3(-34,-29,3.35),Vector3(-31,-21,3.15),Vector3(-38,-17,2.68),
  Vector3(-14,-18,2.43),Vector3(-1,-21,3.28),Vector3(4,-29,2.84),
  Vector3(12,-30,3.64),Vector3(22,-28,3.45),Vector3(25,-33,1.99),
  Vector3(8,-24,2.86),Vector3(1,-13,2.31),Vector3(36,-17,2.1),
  Vector3(14,.2,3.27),Vector3(7,2,3.25),Vector3(19,1,2.37),
  Vector3(58,21,3.33),Vector3(55,28,2.42),Vector3(49,16,2.69)]:
  shelf(Vector2(row.x,row.y),row.z,true)
 for i in 790:
  var p:=Vector2(rng.randf_range(-81,86),rng.randf_range(-75,67))
  var height:=ground(p)
  if not is_finite(height) or height<.24:continue
  var slope:=falls(p).length()
  if slope>1.03 and height>3.:
   shelf(p,rng.randf_range(1.,2.57),true)
  elif i<245 and height<18. and slope>.17:
   shelf(p,rng.randf_range(.38,1.2),false)
 # Weathered outer headlands, with quiet gaps between groups.
 for i in 38:
  var a:=rng.randf()*TAU
  var p:=coast.polar(a,94.*coast.headland(a,0.)*rng.randf_range(.908,.964))
  shelf(p,rng.randf_range(.51,1.63),false)

func stream()->void:
 # Bedrock rises through the shallowest shelf of the lake and in broken
 # groups along either side of the current. No alteration of the water.
 for p:Vector2 in [Vector2(11.,-13.),Vector2(21.,-20.),Vector2(27.5,-11.),Vector2(34.4,4.),
  Vector2(39.4,18.4),Vector2(47.4,27.),Vector2(44.,38.),Vector2(48.,55.)]:
  for i in 7:
   var q:=p if i==0 else p+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(.82,2.43)
   var h:=ground(q)
   if not is_finite(h) or h>SEA+.33:continue
   var width:=rng.randf_range(1.19,1.61) if i==0 else rng.randf_range(.33,.94)
   var rise:=maxf(.31,SEA-h+width*rng.randf_range(.41,.93))
   block(q,Vector3(width,.64*rise,.81*width),rng.randf()*TAU,.36*rise,.74,true)

func _initialize()->void:
 rng.seed=23298
 noise.seed=6259
 noise.frequency=1.
 noise.fractal_octaves=3
 noise.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
 survey()
 creek()
 ridge()
 stream()
 var shore:=Node3D.new()
 shore.name="Outcrops"
 var count:=0
 var triangles:=0
 var shell:=PackedVector3Array()
 for cell in tiles:
  var part:=MeshInstance3D.new()
  var batch:=tiles[cell]
  part.mesh=batch.bake()
  part.name="Lagoon" if cell==BAY else "Crag_%d_%d"%[cell.x,cell.y]
  part.visibility_range_end=169. if cell==BAY else 930.
  part.visibility_range_end_margin=10.
  part.lod_bias=.64
  shore.add_child(part)
  part.owner=shore
  shell.append_array(batch.ground)
  count+=batch.count
  triangles+=batch.face.size()/3
  if cell==BAY:print("Lagoon: ",batch.count," pieces")
 var body:=StaticBody3D.new()
 var shape:=CollisionShape3D.new()
 var skin:=ConcavePolygonShape3D.new()
 skin.set_faces(shell)
 shape.shape=skin
 body.name="Ledges";shape.name="Bedrock"
 shore.add_child(body);body.add_child(shape)
 body.owner=shore;shape.owner=shore
 shore.set_meta("air",air)
 var packed:=PackedScene.new()
 var error:=packed.pack(shore)
 if error==OK:error=ResourceSaver.save(packed,OUT+"bluffs.scn",ResourceSaver.FLAG_COMPRESS)
 print("Formation: ",count," pieces in ",tiles.size()," batches, ",triangles," close triangles, ",shell.size()/3," physics triangles, ",air.size()," flight hulls")
 shore.free()
 quit(int(error!=OK))
