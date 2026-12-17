# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Intersect a deterministic grazing grid with the same triangles, lots,
## entrances and tree anchors that the island generator actually built.
const Territory=preload("res://addons/avatar/fauna/territory.gd")
const Atlas=preload("atlas_catalog.gd")
const Coast=preload("island_coast.gd")
const Plan=preload("island_plan.gd")
const Crown=preload("crown_plan.gd")
const Fen=preload("fen_layout.gd")
const Gene=preload("res://addons/avatar/fauna/genome.gd")
var coast:=Coast.new(true)
var square:Coast
var local_square:=false
var map:=Territory.new()
var terrain:Array
var layout:Dictionary
var cut:Rect2
var biome:String
var field:float
var pitch:float
var bins:={}
var slots:={}
var candidates:Array[Vector2i]=[]
var index:=0
var edges:=0
var homes:=0
var ready:=false
var focus:Vector2
var direction:Vector2
var trunks:=PackedVector3Array()
const PREVIOUS=[Vector2i.LEFT,Vector2i.UP,Vector2i(-1,-1),Vector2i(1,-1)]

func setup(f,id:int)->void:
 var climate=f.climates[id]
 terrain=f.Regions.ISLANDS[id]
 biome=climate.id;map.key=climate.key
 layout=climate.habitat_layout
 cut=climate.habitat_cut
 local_square=f.coast.market_district and id==f.Regions.BAZAAR_CONTACT
 var region:int=f.Regions.CONTACTS[id].sector
 var position:Vector3=f.BERTHS[f.Regions.CONTACTS[id].site]+f.ISLAND_CENTER
 field=Atlas.surface_strength(f.Regions.atlas_position(region,position))
 if id==f.Regions.BAZAAR_CONTACT:
  # Both editions use the same graph outside the union of the two ports.
  # Regenerate transforms only, without loading the other edition's town.
  square=Coast.new(true)
  square.market_district=true
  layout=f.settlement_catalog.get(map.key,{}).duplicate()
  layout.waterfront=f.port_plots(false,true)
  for surface in [coast,square]:
   var lots:Dictionary={"waterfront":f.port_plots(true,false)} if surface==square else layout
   for tree in f.grove_layout(surface,Vector3.ZERO,terrain[0],terrain[1],true,terrain[2],lots,cut):
    if not trunks.has(tree.origin):trunks.append(tree.origin)
 else:trunks=climate.trunks.duplicate()
 for t in trunks:
  var bucket:=Vector2i((Vector2(t.x,t.z)/9.).floor())
  if not bins.has(bucket):bins[bucket]=[]
  bins[bucket].append(t)
 pitch=clampf(terrain[0]/5.1,14.,36.)
 var size:=ceili(terrain[0]/pitch)
 direction=Vector2.from_angle(Gene.unit(map.key,"field direction")*TAU)
 focus=direction.orthogonal()*pitch*(Gene.unit(map.key,"field origin")-.5)*3.
 for z in range(-size,size+1):
  for x in range(-size,size+1):
   var tile:=Vector2i(x,z)
   if Vector2(tile).length()<=minf(size,5.65):candidates.append(tile)

func trees(flat:Vector2,radius:float)->PackedVector3Array:
 var found:=PackedVector3Array()
 var corner:=Vector2i(((flat-Vector2.ONE*radius)/9.).floor())
 var opposite:=Vector2i(((flat+Vector2.ONE*radius)/9.).floor())
 for x in range(corner.x,opposite.x+1):
  for z in range(corner.y,opposite.y+1):
   for t in bins.get(Vector2i(x,z),[]):
    if Vector2(t.x,t.z).distance_squared_to(flat)<radius*radius:found.append(t)
 return found

func elevation(p:Vector2)->float:
 return coast.shore_height(p,terrain[0],terrain[1],terrain[2])

func floor_height(p:Vector2)->float:
 if local_square:return square.shore_height(p,terrain[0],terrain[1],terrain[2])
 return elevation(p)

func safe(p:Vector2,margin:float)->bool:
 if cut.has_area() and cut.grow(margin+4.).has_point(p):return false
 if Plan.occupied(layout,p,margin):return false
 var rel:=p-Coast.PAD_FROM_CENTER
 if rel.length()<16.+margin or (absf(rel.x)<12.+margin and rel.y>0.):return false
 if terrain[2]=="crown" and (Crown.reserved(p) or Fen.lane(p)):return false
 if map.key=="orchard":
  var track:=coast.track_point(rel)
  if rel.distance_to(Vector2(track.x,track.z))<3.+margin:return false
 if square:
  for plot:Rect2 in Coast.MARKET_PLOTS:
   if plot.grow(6.+margin).has_point(p):return false
  if absf(elevation(p)-square.shore_height(p,terrain[0],terrain[1],terrain[2]))>.12:return false
 return trees(p,margin+(.96 if biome=="fen" else .36)).is_empty()

func exposure(p:Vector2,id:String)->float:
 var dist:=absf((p-focus).dot(direction)+pitch*.6*sin(.045*p.dot(direction.orthogonal())))
 var vein:=1.-smoothstep(0.,pitch*1.55,dist)
 return clampf(field+.48*vein+.14*Gene.unit(id,"knot")+(.16 if biome in ["prism","fen"] else 0.),0.,1.)

func place(tile:Vector2i)->void:
 var id:=map.key+str(tile)
 for attempt in 4:
  var p:=(Vector2(tile)+Vector2.from_angle(Gene.unit(id,str(attempt))*TAU)*(.083+.093*attempt))*pitch
  var y:=elevation(p)
  if not is_finite(y) or y<-.18 or not safe(p,2.4):continue
  var grade:=0.
  for axis in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
   grade=maxf(grade,absf(y-elevation(p+axis*2.2)))
   if grade>.81:break
  if grade>.81:continue
  var forest:=clampf(trees(p,18.).size()*.17,0.,1.)
  slots[tile]=map.add(Vector3(p.x,y,p.y),forest,exposure(p,id))
  map.cells[slots[tile]].grade=grade
  return

func link(tile:Vector2i)->void:
 var a:int=slots[tile]
 var start:=map.points[a]
 for offset in PREVIOUS:
  if not slots.has(tile+offset):continue
  var b:int=slots[tile+offset]
  var end:=map.points[b]
  var n:=ceili(start.distance_to(end)/1.2)
  var path:=PackedVector3Array([start])
  for k in range(1,n):
   var q:=start.lerp(end,float(k)/n)
   var flat:=Vector2(q.x,q.z)
   q.y=elevation(flat)
   if not q.is_finite() or q.y<-.18 or absf(q.y-path[-1].y)>.57 or not safe(flat,.98):break
   path.append(q)
  if path.size()!=n or absf(end.y-path[-1].y)>.57:continue
  path.append(end)
  map.join(a,b,path)

# Keep solid-looking structures off the paths, including the turn where
# a herd stops. If no shoulder fits, the cell is grazing ground only.
func shelter(i:int)->Vector3:
 if map.links[i].is_empty():return Vector3.INF
 var at:=map.points[i]
 var origin:=Vector2(at.x,at.z)
 var best:=-INF
 var result:=Vector3.INF
 for k in 12:
  var offset:=Vector2.from_angle(TAU*(k+.5)/12.)*4.85
  var p:=origin+offset
  var gap:=5.
  for j in map.links[i]:
   var q:=map.points[j]
   gap=minf(gap,p.distance_to(Geometry2D.get_closest_point_to_segment(p,origin,Vector2(q.x,q.z))))
  if gap<1.87 or gap<=best or not safe(p,2.35):continue
  var y:=elevation(p)
  if not is_finite(y) or y<-.12:continue
  var slope:=0.
  for axis in [Vector2.UP,Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT]:
   slope=maxf(slope,absf(elevation(p+axis*1.62)-y))
  if slope>.57:continue
  if gap-slope>best:
   best=gap-slope;result=Vector3(p.x,y,p.y)
   if best>3.85:break
 return result

# Survey the short leg between a doorway and the existing walking track.
# Do not move any old shelter or change its save signature.
func approach(i:int)->bool:
 var start:=map.points[i]
 var end:=map.shelters[i]
 if not end.is_finite():return false
 var last:=start.y
 for k in range(1,6):
  var at:=start.lerp(end,k*.2)
  var p:=Vector2(at.x,at.z)
  var y:=elevation(p)
  if not is_finite(y) or y<-.18 or absf(y-last)>.53 or not safe(p,.74):return false
  last=y
 return true

func work(budget_us:=875)->void:
 var stop:=Time.get_ticks_usec()+budget_us
 while not ready:
  if index<candidates.size() and map.cells.size()<Territory.LIMIT:
   place(candidates[index]);index+=1
  elif edges<slots.size():
   link(slots.keys()[edges]);edges+=1
  elif homes<map.points.size():
   map.shelters[homes]=shelter(homes)
   if approach(homes):map.families.sites[homes]=true
   homes+=1
  else:
   map.begin(biome in ["fen","autumn","orchard","reed"])
   map.families.settle(map)
   ready=true
  if Time.get_ticks_usec()>=stop:break
