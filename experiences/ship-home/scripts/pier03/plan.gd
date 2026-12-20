# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Echo Orchard. Shore coordinates use the island centre. The promenade,
## the cove and the Reed boat share the craft frame of the Pier 03 study.
## Leave the registered landing pad, its lift and the survey track in place.
const LOCAL:=Transform3D(Basis(Vector3.UP,PI),Vector3(-33.8,-.51,64.))
const Map=preload("layout.gd")
const MAIN_STREET:=Rect2(-27.2,38.3,25.2,35.6)
static var lanes:=_street()

# Read the settlement's registered centreline once, also for headless shore
# baking. Sink both ends into the turf so the boards meet the ground without
# forming a step. The first boards lie across the edge of the landing ring.
static func _street()->PackedVector3Array:
 var pts:=PackedVector3Array()
 var town:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/island-settlements-v1.json"))
 for triple:Array in town.orchard.road:pts.append(Vector3(triple[0],triple[1],triple[2]))
 pts[0].y=-.192
 pts[-1].y=-.184
 return pts

static func verge(p:Vector2,base:float)->float:
 var best:=1.92*1.92
 var level:=base
 for i in range(1,lanes.size()):
  var a:=Vector2(lanes[i-1].x,lanes[i-1].z)
  var b:=Vector2(lanes[i].x,lanes[i].z)
  var segment:=b-a
  var mix:=clampf((p-a).dot(segment)/segment.length_squared(),0.,1.)
  var d:=p.distance_squared_to(a+segment*mix)
  if d>=best:continue
  best=d
  level=lerpf(lanes[i-1].y,lanes[i].y,mix)+.17
 return lerpf(level,base,smoothstep(.76,1.92,sqrt(best)))

const APRON:=Vector2(-30.,48.)
const CLEARING:=Rect2(-49.2,49.1,10.8,7.3)
const COVE:=Rect2(-51.,56.8,44.,31.)
const RAMP:=Vector3(-3.8,0,4.)
const FISH:=Vector3(-4.5,0,-19.78)
const TICKET:=Vector3(-1.36,0,-18.95)
const SELLA:=Vector3(-2.7,0,-16.85)
const RECORDER:=Vector3(-2.70,0,-8.36)
const TILL:=Vector3(-7.55,.723,-14.78)
const FLORIST:=Vector3(-8.1822,.29,-15.7989)
const WORKS:=Vector3(-24.,.08,66.)
# Keep the skyline and the exposed corner above the survey walk clear
# before generating either fruit trees or the smaller surrounding rocks.
const SPURS:=[Vector3(-31.8,-32.7,3.5),Vector3(-39.95,-21.35,2.72)]
const WORKSHOP:=Rect2(-26.5,60.9,17.6,6.5)
const WATERFRONT:=[Rect2(-32.3,58.,4.6,27.),Rect2(-33.,76.,13.4,9.),Rect2(-27.,73.4,7.,4.1),
 Rect2(-48.,51.,8.,10.),Rect2(-36.,57.,3.,3.4)]
const CAMP:=Vector3(-42.5,.0,53.)
const BERTH:=Vector3(6.12,0,-11.22)
const YAW:=.256
const GATE:=BERTH+Basis(Vector3.UP,YAW)*Vector3(-5.18,0,-5.65)

static func frame(flight)->Transform3D:
 return LOCAL.translated(flight.BERTHS[1]+flight.ISLAND_CENTER)

static func gate(flight)->Vector3:
 return frame(flight)*GATE

static func camp(flight)->Vector3:
 return flight.BERTHS[1]+flight.ISLAND_CENTER+CAMP

static func coast(x:float)->float:
 return (-7.28-.62*sin(x*.62-1.3)-.26*cos(x*1.58-.87)-
  .94*smoothstep(2.4,5.7,x)-.81*smoothstep(3.6,6.4,-x)-
  6.*smoothstep(8.,17.8,x)-8.5*smoothstep(10.5,20.,-x))

# Height field of the new landing. A sloped path over the turf meets the
# boards at grade. The two shoulders keep their own lips above the lagoon.
static func landscaped(point:Vector2)->bool:
 if MAIN_STREET.has_point(point) or COVE.has_point(point) or CLEARING.has_point(point) or point.distance_squared_to(APRON)<121.:return true
 for v:Vector4 in Map.PAVILIONS:
  if point.distance_squared_to(Vector2(v.x,v.z))<24.01:return true
 return false

static func ground(point:Vector2,base:float)->float:
 var grade:=bank_height(point,base) if COVE.has_point(point) else base
 if MAIN_STREET.has_point(point):grade=verge(point,grade)
 var pad:=point.distance_squared_to(APRON)
 if pad<121.:
  # Rise quickly only at the first plank. A short blend across the whole
  # northern arc would turn the natural slope into a ledge on the footpath.
  var first:=Geometry2D.get_closest_point_to_segment(point,Vector2(lanes[0].x,lanes[0].z),Vector2(lanes[1].x,lanes[1].z))
  var drop:=lerpf(9.34,11.,smoothstep(1.38,2.65,point.distance_to(first)))
  grade=lerpf(-.039,grade,smoothstep(9.03,drop,sqrt(pad)))
 if CLEARING.has_point(point):
  var delta:=(point-Vector2(-42.5,53.)).abs()-Vector2(2.07,1.81)
  var nearest:=minf(delta.max(Vector2.ZERO).length(),minf(point.distance_to(Vector2(-40.12,53.51)),point.distance_to(Vector2(-47.2,51.5)))-.68)
  return lerpf(0.,grade,smoothstep(.19,1.40,nearest))
 # The legs meet a compacted terrace. Grade back to the hillside between
 # the curved steps and the first plantings, including the east overlook.
 for v:Vector4 in Map.PAVILIONS:
  var r:=point.distance_squared_to(Vector2(v.x,v.z))
  if r<24.01:return lerpf(v.y-.017,grade,smoothstep(2.51,4.9,sqrt(r)))
 return grade

static func bank_height(point:Vector2,base:float)->float:
 var x:=-33.8-point.x
 var z:=64.-point.y
 var strength:=(1.-smoothstep(11.,17.2,x))*(1.-smoothstep(11.,17.,-x))
 strength*=smoothstep(-22.5,-16.,z)*(1.-smoothstep(3.77,7.,z))
 var edge:=z-coast(x)
 var shoulders:=maxf(smoothstep(-.35,2.4,x),smoothstep(5.6,8.5,-x))
 var swell:=.13+.12*sin(x*.67+z*.93)+.055*sin(x*2.1-z*1.27)
 var bank:=shoulders*swell+.036*sin(1.2*x-.91*z)
 bank+=smoothstep(6.1,10.5,-x)*smoothstep(-8.,-5.,z)*.53
 bank+=smoothstep(7.,13.5,x)*smoothstep(-6.,-.5,z)*.48
 var bed:=(1.-smoothstep(5.42,5.96,-x))*smoothstep(1.18,1.67,-x)*(1.-smoothstep(3.47,3.99,z))
 bank=lerpf(bank,-.20,bed)
 bank*=1.-(1.-smoothstep(1.74,2.41,absf(x+3.8)))*smoothstep(3.56,3.99,z)
 var y:=lerpf(-1.67,LOCAL.origin.y-.021+bank,smoothstep(-1.54,.61,edge))
 # Keep the canopy's root flare over the same little knoll as the film.
 var root:=1.-smoothstep(.72,1.57,Vector2(x+7.52,z+8.66).length())
 y=lerpf(y,maxf(y,-.466),root)
 # Preserve the bank's depth and the vessel's longitudinal clearance.
 var berth:=smoothstep(1.3,2.7,x)*smoothstep(4.1,6.65,-z)
 y=lerpf(y,minf(y,-2.5),berth)
 var height:=lerpf(base,y,strength)
 # The eastern cooperative spans a hard-packed garden terrace.
 var dx:=maxf(-26.15-point.x,point.x+8.9)
 var dz:=maxf(60.9-point.y,point.y-66.7)
 var apron:=(1.-smoothstep(0.,1.8,dx))*(1.-smoothstep(0.,2.7,dz))
 return lerpf(height,-.034,apron)
