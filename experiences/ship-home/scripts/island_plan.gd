# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## All coordinates are island-local metres, before the berth's world transform.
const VERSION:=1
const Coast:=preload("res://scripts/island_coast.gd")
const Generator:=preload("res://scripts/region_generator.gd")
const FORMS:=["ridge","summit","mesa","spurs","delta","rift","caldera"]
const WORKS:=["growhouse","workshop","field_lab"]
const PAD:=Coast.PAD_FROM_CENTER
const STEP:=4.0

static func candidate(key:String) -> Dictionary:
 var pick:=Generator.sample(key+"/landform")
 return {"key":key,"form":FORMS[floori(pick*FORMS.size())],"radius":snappedf(lerpf(110,195,Generator.sample(key+"/radius")),0.01),
  "angle":TAU*Generator.sample(key+"/coast"),"export":floori(Generator.sample(key+"/economy")*WORKS.size())}

static func elevation(coast,geo:Dictionary,p:Vector2) -> float:
 return coast.shore_height(p,geo.radius,geo.angle,geo.form)

static func vertex(p:Vector2,h:float) -> Array:
 return [snappedf(p.x,0.001),snappedf(h,0.001),snappedf(p.y,0.001)]

static func point(v:Array) -> Vector3:
 return Vector3(v[0],v[1],v[2])

static func path_point(v:Array) -> Vector2:
 return Vector2(v[0],v[2])

static func occupied(plan:Dictionary,p:Vector2,margin:float) -> bool:
 if plan.has("waterfront"):
  for area:Rect2 in plan.waterfront:
   if area.grow(margin).has_point(p):return true
 if plan.is_empty() or p.distance_squared_to(PAD)>pow(60.0+margin,2):return false
 for lot:Dictionary in plan.get("plots",[]):
  if path_point(lot.center).distance_to(p)<=float(lot.radius)+margin:return true
 var road:Array=plan.get("road",[])
 for i in range(1,road.size()):
  if Geometry2D.get_closest_point_to_segment(p,path_point(road[i-1]),path_point(road[i])).distance_to(p)<0.9+margin:return true
 return false

static func road(coast,geo:Dictionary,key:String,alternate:bool) -> Array:
 # Start on the east lip of the apron. The west side carries the authored survey trail and the south side the pier.
 var direction:=Vector2.RIGHT.rotated(lerpf(-0.15,0.85,Generator.sample(key+"/heading")) if alternate else lerpf(-0.95,-0.15,Generator.sample(key+"/heading")))
 var p:=PAD+direction*8.4
 var h:=elevation(coast,geo,p)
 if h<Coast.SEA_Y+0.4:return []
 var vertices:Array=[vertex(p,h)]
 for i in 11:
  var best:=INF
  var next:=p
  var next_h:=h
  for bend:float in [-0.7,-0.35,0.0,0.35,0.7]:
   var heading:=direction.rotated(bend)
   if heading.x<0.25:continue
   var end:=p+heading*STEP
   var height:=elevation(coast,geo,end)
   var middle:=elevation(coast,geo,p.lerp(end,0.5))
   if minf(height,middle)<Coast.SEA_Y+0.4 or maxf(absf(height-middle),absf(middle-h))>0.55:continue
   var score:=absf(height-h)+absf(bend)*0.13+Generator.sample(key+"/bend/%d/%s"%[i,bend])*0.38
   if score<best:best=score;next=end;next_h=height
  if next==p:break
  direction=p.direction_to(next);p=next;h=next_h
  vertices.append(vertex(p,h))
 return vertices

static func plots(coast,geo:Dictionary,key:String,vertices:Array) -> Array:
 var result:Array=[]
 for i in range(2,vertices.size()-1):
  var lane:=path_point(vertices[i])
  var tangent:=path_point(vertices[i-1]).direction_to(path_point(vertices[i+1]))
  for side:int in [-1,1]:
   var plot_key:="%s/parcel/%d/%d"%[key,i,side]
   var width:=lerpf(2.7,4.0,Generator.sample(plot_key+"/front"))
   var depth:=lerpf(2.2,3.3,Generator.sample(plot_key+"/depth"))
   var facing:=tangent.orthogonal()*side
   var pos:=lane-facing*(depth*0.5+1.4)
   var radius:=Vector2(width,depth).length()*0.5
   if pos.distance_to(PAD)<10+radius:continue
   var clear:=true
   for lot:Dictionary in result:
    if pos.distance_to(path_point(lot.center))<radius+float(lot.radius)+0.6:clear=false;break
   if not clear:continue
   for j in range(1,vertices.size()):
    var nearest:=Geometry2D.get_closest_point_to_segment(pos,path_point(vertices[j-1]),path_point(vertices[j]))
    # The facade faces the lane. Test the oriented footprint, including bends.
    var delta:=nearest-pos
    if absf(delta.dot(tangent))<width*0.5+0.82 and absf(delta.dot(facing))<depth*0.5+0.82:clear=false;break
   if not clear:continue
   var low:=elevation(coast,geo,pos)
   var high:=low
   for x:float in [-0.5,0.0,0.5]:
    for z:float in [-0.5,0.0,0.5]:
     var height:=elevation(coast,geo,pos+tangent*x*width+facing*z*depth)
     low=minf(low,height);high=maxf(high,height)
   if low<Coast.SEA_Y+0.4 or high-low>0.85 or absf(high-float(vertices[i][1]))>0.8:continue
   var kind:String="depot" if result.is_empty() else (WORKS[int(geo.export)] if result.size()%2==1 else "quarters")
   result.append({"id":plot_key,"kind":kind,"center":vertex(pos,high),"width":snappedf(width,0.01),"depth":snappedf(depth,0.01),
    "radius":snappedf(radius,0.01),"yaw":atan2(facing.x,facing.y),"road_node":i,"footing":snappedf(high-low,0.01)})
   if result.size()>=6:return result
 return result

static func compile(coast,geo:Dictionary) -> Dictionary:
 var best:={"revision":VERSION,"terrain":geo,"road":[],"plots":[]}
 for attempt in 24:
  if attempt>=8 and not best.plots.is_empty():break
  var key:="%s/v%d/%d"%[geo.key,VERSION,attempt]
  var vertices:=road(coast,geo,key,attempt>=8)
  var parcels:=plots(coast,geo,key,vertices)
  if parcels.size()>best.plots.size():
   best.road=vertices;best.plots=parcels
  if parcels.size()>=6:break
 return best

# Keep the depot and the first two safe work/residential lots. Preserve the
# approach and road indices used by the depot even on a steep one-lot shore.
static func outpost(coast,geo:Dictionary) -> Dictionary:
 var layout:=compile(coast,geo)
 layout.plots=layout.plots.slice(0,3)
 if not layout.plots.is_empty():
  layout.road=layout.road.slice(0,int(layout.plots.back().road_node)+2)
 return layout
