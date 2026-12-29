# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A floating landing lives in the same coordinate space, light and weather
## as the pilot's actual village. The field owns all collision objects.
const Log=preload("ledger.gd")
const Course=preload("crossing.gd")
const Hawsers=preload("../hawsers/landing.gd")
const Wharf=preload("../boarding_quay/wharf.gd")
const Crane=preload("../cargowinch/derrick.gd")
const Mate=preload("../quay_crew/partner.gd")
const Boat=preload("../quay_vessels/boat.gd")
var course:=Course.new()
var spec:Dictionary
var sound:Hawsers
var wharf
var winch
var partner
var carrier
var tender
var engaged:=false
var _cold:=true
var _lod:=0.
var _wake
var _weather
var _speed:=0.
var _origin:=Vector3.INF

func mount(v)->void:
 var book=v.ship.store.frontier
 var shore=v.shore
 var state:int=book.moorings.phase(v.id)
 var centre:Vector3=shore.child.position+shore.terrain.position
 course.plot(v.entry,shore.town.plan.coast,centre,shore.town.desk)
 transform=course.dock
 _weather=shore.climate.weather
 spec={"key":v.entry.key,"id":v.id,"biome":v.entry.habitat.biome,"role":Log.Guest.role(book,v.id),
  "name":Log.Guest.person(v.id),"open":state==Log.OPEN,"layer":shore.FLOOR,"entry":v.entry}
 wharf=Wharf.new();add_child(wharf);wharf.build(spec)
 winch=Crane.new();add_child(winch);winch.build(spec)
 partner=Mate.new();add_child(partner);partner.build(spec)
 carrier=Boat.new();add_child(carrier);carrier.position=Course.WORKBOAT;carrier.build(spec,false)
 tender=Boat.new();add_child(tender);tender.transform=course.pose(1.);tender.build(spec,true)
 _wake=shore.wake
 if _wake:
  _wake.set_platform(transform)
  _wake.set_boat(false,transform*carrier.transform)
  _wake.set_boat(true,transform*tender.transform)
 # One small collider for the worker. The traveller can walk past the
 # engine on either side of the main aisle, never through the resident.
 var solid:=StaticBody3D.new()
 solid.collision_layer=shore.FLOOR;solid.collision_mask=0
 add_child(solid);solid.position=Course.PARTNER
 var capsule:=CapsuleShape3D.new()
 capsule.radius=.70;capsule.height=1.50
 var holder:=CollisionShape3D.new()
 holder.shape=capsule;solid.add_child(holder);holder.position.y=.75
 sound=Hawsers.new()
 add_child(sound);sound.build(v.ship,spec)
 shore.layer(self)
 winch.pose(1. if state>=Log.LANDED else 0.)
 partner.visible=false
 reset_physics_interpolation()

func cast_off(back:bool)->void:
 if not engaged:sound.hush()
 tender.transform=course.pose(0.,back)
 tender.reset_physics_interpolation()
 _speed=0.;_origin=tender.position
 engaged=true;_cold=false
 partner.hide()
 sound.depart()

func arrive(back:bool,skipped:bool)->void:
 if skipped:sound.hush()
 else:sound.dock()
 engaged=not back
 _speed=0.;_origin=Vector3.INF
 tender.transform=course.pose(1.)
 tender.reset_physics_interpolation()
 partner.visible=not back
 if back:sound.hush()

func open_market()->void:
 if spec.open:return
 spec.open=true
 wharf.set_open(true)
 winch.set_open(true)
 sound.set_open(true)

func at(foot:Vector3)->Vector3:return course.dock.affine_inverse()*foot
func point(p:Vector3)->Vector3:return course.dock*p
func direction(local_yaw:=0.)->float:return course.dock.basis.get_euler().y+local_yaw
func outside(foot:Vector3)->bool:
 var who:=at(foot)
 return not who.is_finite() or absf(who.x)>6.31 or who.z>6.51 or who.z< -6.01 or who.y< -.55 or who.y>4.5

func show_crossing(u:float,back:bool,dt:float)->Transform3D:
 tender.transform=course.pose(u,back)
 if dt>0. and _origin.is_finite():_speed=clampf(_origin.distance_to(tender.position)/dt,0.,90.)
 _origin=tender.position
 return global_transform*course.view(u,back)

func tick(dt:float,eye_global:Vector3,progress:float,phase:int,chat:bool)->void:
 var eye:=to_local(eye_global)
 if not engaged:
  if eye.length_squared()>220.*220.:
   if not _cold:sound.hush()
   _cold=true
   return
  _lod+=dt
  if _lod<.1:return
  dt=_lod;_lod=0.
 _cold=false
 wharf.tick(dt,eye)
 var swell:float=carrier.tick(dt,eye,0.)
 var lift:float=tender.tick(dt,eye,_speed)
 if _wake:
  _wake.set_boat(false,transform*carrier.transform.translated(Vector3.UP*swell))
  _wake.set_boat(true,transform*tender.transform.translated(Vector3.UP*lift))
 winch.pose(progress,swell)
 if partner.visible:
  partner.load_point=winch.load_base+Vector3.UP*.65
  partner.tick(dt,eye,phase)
 sound.tick(dt,progress,carrier.position+Vector3.UP*swell,tender.position+Vector3.UP*lift,_speed,_weather.wind.length(),_weather.rain,chat)

func quiet()->void:
 if sound:sound.hush()

func drop()->void:
 if is_instance_valid(_wake):_wake.clear_platform()
 _wake=null
 if sound:sound.drop()
 hide();queue_free()

