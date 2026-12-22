# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Sight rays and candidates are in the same sector frame, including when
## the cabin stays still and the world rotates around the pilot.
const CONE:=cos(deg_to_rad(6.))
var eye:Vector3
var axis:Vector3
var reach:float
var best:=-1
var alignment:=CONE
var distance:=INF
var hit:=INF

func _init(origin:Vector3,direction:Vector3,limit:float):
 eye=origin;axis=direction.normalized();reach=limit

static func cockpit(f,origin:Vector3):
 var camera:Camera3D=f.get_parent().walker.pilot_camera
 var aim:Vector3=-camera.global_basis.z
 # The default pilot camera looks slightly down at the console. With
 # weapons out, align to the glass sight until the pilot turns to look.
 if f.avionics.deployed and aim.dot(Vector3.FORWARD)>.998:aim=Vector3.FORWARD
 return new(origin+f.attitude*camera.global_position,f.attitude*aim,camera.far)

func consider(id:int,point:Vector3,radius:=0.,tracking_range:=0.) -> void:
 var offset:=point-eye
 var depth:=axis.dot(offset)
 if depth<=0. or depth>reach+radius:return
 var gap:=offset.length()
 if gap<=radius:return
 var side:=offset.cross(axis).length_squared()
 if side<=radius*radius:
  intersect(id,depth-sqrt(radius*radius-side))
 elif gap<=tracking_range and depth/gap>=CONE:
  # A ship inside the weapon sight remains targetable against a large
  # island backdrop. A hull closer than that ship still blocks the ray.
  intersect(id,depth)
 elif hit==INF and depth<=reach:
  var score:=depth/gap
  if score>alignment or (score==alignment and gap<distance):
   best=id;alignment=score;distance=gap

func intersect(id:int,depth:float) -> void:
 if depth>0. and depth<=reach and depth<hit:
  best=id;hit=depth

func contact(f,tracking_range:=0.)->int:
 var a=f.avionics
 var end:=eye+axis*reach
 for id in a.contacts():
  var item:Dictionary=a.CATALOG[id]
  if not item.has("site"):
   var radius:=4. if item.kind in ["hostile","ship","responder","stranger","fauna"] else 1.
   consider(id,a.position_of(id),radius,tracking_range if item.kind=="hostile" else 0.)
   continue
  # The landing marker is above the pad. At close range the station
  # itself can fill the view while that marker is below or behind us.
  var site:int=item.site
  consider(id,f.landing_point(site))
  if f.obstacle_bounds[site].intersects_segment(eye,end)!=null:
   for box:AABB in f.obstacles_by_berth[site]:
    # Flight.solid adds 3.1 m of hull clearance. Keep 1 m at the
    # edge for the pad lip and the different pilot eye heights.
    var surface=box.grow(-2.1).intersects_segment(eye,end)
    if surface!=null:intersect(id,eye.distance_to(surface))
  if item.kind=="island":
   var index:int=f.island_ids.find(id)
   if index<0:continue
   var zone:Vector4=f.air_zones[index]
   var depth:float=f.island_depths[index]
   var centre:=Vector3(zone.x,zone.y-depth*.44,zone.z)
   var radii:=Vector3(zone.w*.9,depth*.58,zone.w*.8)
   var shore:=Geometry3D.segment_intersects_sphere((eye-centre)/radii,(end-centre)/radii,Vector3.ZERO,1.)
   if not shore.is_empty():intersect(id,eye.distance_to(centre+shore[0]*radii))
 return best
