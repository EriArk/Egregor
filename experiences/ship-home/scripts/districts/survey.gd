# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Raw Atlas land -> FieldLanding metres. Only surveyed when the captain is
## ashore. No state or stream shared with the landscape or the expedition.
const Coast = preload("res://scripts/island_coast.gd")
const Seed = preload("res://scripts/region_generator.gd")
const League = preload("res://scripts/island_confederation.gd")
const LIP := Vector3(5.5,0.,-6.7)
const LANDING := Rect2(5.,-8.,14.,2.6)
const PARCEL := Rect2(18.75,-13.5,24.25,22.5)
const EDGE := 18.96
const LOWER := 24.25
const UPPER := 27.10
const ROW := 29.15
const PATH := 2.4
const STYLES := {"fen":"estuary", "reed":"estuary", "prism":"basin", "ember":"basin",
 "steppe":"terrace", "orchard":"terrace", "autumn":"terrace"}
# The second good at the frontier trade post determines a new colony's craft.
# Long-established ports keep their own Atlas district, including its title.
const COLONIES := {"fen":"loom", "reed":"coolant", "prism":"glass", "ember":"mine",
 "steppe":"mine", "orchard":"loom", "autumn":"exchange"}

var key: String
var biome: String
var style: String
var craft: String
var title: String
var layout: String
var floor_y: float
var arrival_y: float
var axis: float
var shelter: Transform3D
var marker: Vector3
var plots: Array[Dictionary] = []
var road: Array = []
var spans: Array[Dictionary] = []
var fences: Array[PackedVector3Array] = []
var route := PackedVector3Array()
var coast: Coast
var land: Dictionary
var terrain := PackedVector3Array()
var _from := PackedVector3Array()
var _to := PackedVector3Array()

static func reserved(p:Vector2,margin:=0.) -> bool:
 var q:=p-Coast.PAD_FROM_CENTER
 return LANDING.grow(margin).has_point(q) or PARCEL.grow(margin).has_point(q)

func ground(x:float,z:float) -> float:
 var p:=Vector2(x,z)+Coast.PAD_FROM_CENTER
 var height:=coast.shore_height(p,land.radius,land.angle,land.form)
 # AtlasCoast.shore_height is the collision surface. Only the host offsets
 # the visible ground. Sink exposed tips of piles beneath the tide.
 return maxf(height,Coast.SEA_Y-2.5)

# The top of a clipped terrain triangle occurs at a parcel corner, a vertex
# or a crossing of one of its edges. Keep the relevant edges once per visit.
# Coarse sampling alone can miss a spur poking through the middle of a porch.
func _lattice() -> void:
 ground(LIP.x,LIP.z) # selects the correct island's cache
 var rings:=coast.land_rings(land.form)
 var delta:=Vector3(Coast.PAD_FROM_CENTER.x,0.,Coast.PAD_FROM_CENTER.y)
 var start:=floori(Vector2(13.,34.5/.9).angle()*Coast.SEGMENTS/TAU)
 var end:=ceili(Vector2(-26.,34.5/.9).angle()*Coast.SEGMENTS/TAU)
 for i in range(start,end):
  var a:=coast.land_corner(i,0,land.radius,land.angle,land.form)-delta
  var b:=a
  for row in range(1,rings+1):
   var c:=coast.land_corner(i,row,land.radius,land.angle,land.form)-delta
   var d:=coast.land_corner(i+1,row,land.radius,land.angle,land.form)-delta
   if maxf(c.z,d.z)>PARCEL.position.y:
    if minf(a.z,b.z)>PARCEL.end.y:break
    terrain.append(a);terrain.append(c);terrain.append(d)
    terrain.append(a);terrain.append(d);terrain.append(b)
    _edge(a,c);_edge(c,d);_edge(a,d)
    if i==end-1:_edge(b,d)
   a=c;b=d

func _edge(a:Vector3,b:Vector3) -> void:
 _from.append(a);_to.append(b)

func _peak(x1:float,z1:float) -> float:
 var x0:=EDGE
 var z0:=-12.16
 var result:=maxf(maxf(ground(x0,z0),ground(x0,z1)),maxf(ground(x1,z0),ground(x1,z1)))
 for i in _from.size():
  var a:=_from[i]
  var b:=_to[i]
  if maxf(a.y,b.y)<=result or minf(a.x,b.x)>x1 or maxf(a.x,b.x)<x0 or minf(a.z,b.z)>z1 or maxf(a.z,b.z)<z0:continue
  var lo:=0.
  var hi:=1.
  if a.x!=b.x:
   var l:=(x0-a.x)/(b.x-a.x)
   var r:=(x1-a.x)/(b.x-a.x)
   lo=maxf(lo,minf(l,r));hi=minf(hi,maxf(l,r))
  if a.z!=b.z:
   var l:=(z0-a.z)/(b.z-a.z)
   var r:=(z1-a.z)/(b.z-a.z)
   lo=maxf(lo,minf(l,r));hi=minf(hi,maxf(l,r))
  if lo<=hi:result=maxf(result,lerpf(a.y,b.y,hi if a.y<b.y else lo))
 return result

func _pick(suffix:String) -> float:
 return Seed.sample(key+"/terraces/v1/"+suffix)

func _span(a:Vector3,b:Vector3,width:float) -> void:
 spans.append({"a":a,"b":b,"width":width})

func _rail(a:Vector3,b:Vector3) -> void:
 fences.append(PackedVector3Array([a,b]))

# Public decking meets the porch at the threshold. Clip away every joining
# span before placing a rail. Gently raised decks keep their open sides.
static func bounds(span:Dictionary) -> Rect2:
 var c:Vector3=(span.a+span.b)*.5
 var d:Vector3=(span.b-span.a).abs()
 var size:=Vector2(d.x,span.width) if d.x>d.z else Vector2(span.width,d.z)
 return Rect2(Vector2(c.x,c.z)-size*.5,size)

static func walls(lot:Dictionary) -> Rect2:
 var size:=Vector2(lot.width,lot.depth)
 if is_equal_approx(absf(lot.yaw),PI*.5):size=Vector2(size.y,size.x)
 return Rect2(Vector2(lot.center[0],lot.center[2])-size*.5,size)

func _guard(a:Vector3,b:Vector3,inner:Vector3) -> void:
 if a.distance_squared_to(b)<.37:return
 for t:float in [.04,.5,.96]:
  var p:=a.lerp(b,t)
  if p.y-ground(p.x,p.z)>.38:
   var offset:=inner*.044
   _rail(a+offset,b+offset)
   return

func _clip(a:Vector3,b:Vector3,inner:Vector3,street:int,boxes:Array[Rect2]) -> void:
 var line:=Vector2(b.x-a.x,b.z-a.z)
 var origin:=Vector2(a.x,a.z)
 var intercepts:=[Vector2(0.,1.)]
 var along_x:=absf(line.x)>absf(line.y)
 for i in boxes.size():
  if i==street:continue
  var box:=boxes[i].grow(.004)
  var m:=box.position-origin
  var n:=box.end-origin
  if (m.y*n.y if along_x else m.x*n.x)>0.:continue
  var l:=(m.x/line.x if along_x else m.y/line.y)
  var r:=(n.x/line.x if along_x else n.y/line.y)
  var lo:=minf(l,r)
  var hi:=maxf(l,r)
  if lo>=1. or hi<=0.:continue
  for j in range(intercepts.size()-1,-1,-1):
   var interval:Vector2=intercepts[j]
   if interval.x>=hi or interval.y<=lo:continue
   intercepts.remove_at(j)
   if interval.x<lo:intercepts.append(Vector2(interval.x,lo))
   if interval.y>hi:intercepts.append(Vector2(hi,interval.y))
 for part:Vector2 in intercepts:_guard(a.lerp(b,part.x),a.lerp(b,part.y),inner)

func _balustrades() -> void:
 var boxes:Array[Rect2]=[]
 for span in spans:boxes.append(bounds(span))
 for i in range(1,spans.size()):
  var span:=spans[i]
  if span.width!=PATH:continue
  var a:Vector3=span.a
  var b:Vector3=span.b
  var side:=Vector3.UP.cross(b-a).normalized()
  var edge:=side*(PATH*.5)
  _clip(a+edge,b+edge,-side,i,boxes)
  _clip(a-edge,b-edge,side,i,boxes)
  if layout=="elbow" and b.x>ROW:
   _clip(b+edge,b-edge,Vector3.LEFT,i,boxes)

func _link() -> void:
 var end:=Vector3(EDGE,arrival_y,LIP.z)
 _span(LIP,end,1.68)
 route.append(LIP)
 route.append(end)
 for side:float in [-1.,1.]:
  var offset:=Vector3.BACK*side*.793
  var start:=LIP.lerp(end,.139)+offset
  if side<0.:marker=start
  _rail(start,end+offset)

func lane(x:float,z:float) -> Vector3:
 return Vector3(x,arrival_y if layout!="gallery" and x<=LOWER else floor_y,z)

func _house(kind:String,x:float,z:float,yaw:float,lip:=PATH*.5) -> void:
 var slot:=str(plots.size())
 var w:=lerpf(2.78,3.75,_pick(slot+"/width"))
 var depth:=lerpf(2.28,2.99,_pick(slot+"/depth"))
 var front:=lerpf(1.58,1.77,_pick(slot+"/setback"))
 if layout=="gallery":depth=minf(depth,2.44)
 # The ends of the long pier take the narrow counter. Leave 40 cm
 # from the centre of its door to either last rail post.
 if kind=="depot":w=maxf(w,3.42) if layout=="gallery" else 3.42
 if kind=="workshop":w=3.44;depth=2.4
 var facing:=Basis(Vector3.UP,yaw)
 var pavement:=lane(x,z)
 var base:=pavement-Vector3.UP*.2
 var p:=base-facing.z*(front+.5*depth)
 var footing:=clampf(p.y-ground(p.x,p.z),0.,.62)
 plots.append({"id":key+"/block/"+slot, "road_node":road.size(), "width":w, "depth":depth,
  "center":[p.x,p.y,p.z], "kind":kind, "yaw":yaw, "footing":footing})
 road.append([base.x,base.y,base.z])
 # A flush landing along the whole facade, including the counter.
 _span(pavement-facing.z*lip,pavement-facing.z*(front+.024),w+.07)

# Let the bend shelter a reader from the wind. The seat always looks on
# to the street. Its 2.54 m bay occupies a gap in the row of houses.
func _lay_by() -> void:
 var x:float={"gallery":20.91,"mews":32.98,"elbow":22.16}[layout]
 var facing:=Basis(Vector3.UP,PI if layout=="elbow" else 0.)
 var threshold:=lane(x,LIP.z)-facing.z*(PATH*.5)
 _span(threshold,threshold-facing.z*2.07,2.54)
 shelter=Transform3D(facing,threshold-facing.z*1.46)

func _market(bend:bool,total:int) -> void:
 layout="elbow" if bend else "mews"
 arrival_y=maxf(.24,_peak(UPPER,-1.25)+.22)
 floor_y=maxf(floor_y,arrival_y)
 _link()
 var end:=ROW+1.2 if bend else 34.4
 _span(lane(EDGE,LIP.z),lane(LOWER,LIP.z),PATH)
 _span(lane(LOWER,LIP.z),lane(UPPER,LIP.z),PATH)
 _span(lane(UPPER,LIP.z),lane(end,LIP.z),PATH)
 for x:float in [22.15,LOWER,UPPER,ROW]:route.append(lane(x,LIP.z))
 var right:=PI if not bend and _pick("side")<.5 else 0.
 _house("workshop",22.15,LIP.z,right)
 _house("quarters",ROW,LIP.z,0. if bend else PI-right)
 if bend:
  _span(lane(ROW,-5.5),lane(ROW,4.32),PATH)
  route.append(lane(ROW,-1.12))
  route.append(lane(ROW,3.15))
  _house("depot",ROW,3.15,PI,1.17)
  if total>3:_house("growhouse",ROW,-1.12,-PI*.5)
  if total>4:_house("quarters",ROW,-1.12,PI*.5)
 else:
  route.append(lane(33.28,LIP.z))
  _house("depot",33.28,LIP.z,-PI*.5,1.12)
  if total>3:_house("growhouse",22.15,LIP.z,PI-right)
  if total>4:_house("quarters",ROW,LIP.z,right)

# Turn along the foot of the slope on tall islands. Move the whole street
# inland by as much as the grade allows, leaving a sheltered yard below it.
func _gallery(total:int) -> void:
 layout="gallery"
 axis=26.35
 while axis>23.66 and _peak(axis+4.57,7.84)>1.59:axis-=.9
 floor_y=maxf(.24,_peak(axis+4.57,7.84)+.24)
 arrival_y=floor_y
 _link()
 _span(lane(EDGE,LIP.z),lane(axis-1.2,LIP.z),PATH)
 _span(lane(axis,-10.82),lane(axis,7.31),PATH)
 route.append(lane(axis,LIP.z))
 route.append(lane(axis,-.93))
 route.append(lane(axis,4.96))
 var first:="workshop" if _pick("corner")<.5 else "depot"
 _house(first,axis,-7.67,-PI*.5)
 _house("depot" if first=="workshop" else "workshop",axis,-.93,-PI*.5)
 _house("quarters",axis,4.96,-PI*.5)
 if total>3:_house("growhouse",axis,-.93,PI*.5)
 if total>4:_house("quarters",axis,4.96,PI*.5)
 _rail(lane(axis-1.2,-10.76),lane(axis+1.2,-10.76))
 _rail(lane(axis-1.2,7.25),lane(axis+1.2,7.25))

# The need for hands at the nursery depends on the same real growhouse
# that the player can see from the street. No coast mesh is needed here.
static func plot_count(entry:Dictionary)->int:
 var season:=Seed.sample(str(entry.key)+"/terraces/v1/season")
 return 3+int(entry.has("district"))+int(season<(.78 if entry.habitat.biome in ["reed","orchard"] else .37))

func _init(surface:Coast,entry:Dictionary) -> void:
 coast=surface
 land=entry.land
 key=entry.key
 biome=entry.habitat.biome
 style=STYLES[biome]
 craft=entry.get("district",COLONIES[biome])
 title=League.DISTRICTS[craft].title if entry.has("district") else ""
 _lattice()
 var count:=plot_count(entry)
 var elbow:=_pick("lane")>.48
 var market:=_peak(38.56,-1.25)
 var yard:=_peak(34.46,8.65)
 if minf(market,yard)<1.32:
  if market>=1.32:elbow=true
  elif yard>=1.32:elbow=false
  floor_y=(yard if elbow else market)+.24
  _market(elbow,count)
 else:
  _gallery(count)
 _lay_by()
 _balustrades()
 _from.clear();_to.clear()
