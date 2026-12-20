# SPDX-License-Identifier: GPL-3.0-or-later
extends "layout.gd"
const FIELD:Image=preload("res://assets/pier03/coast/tracks.res")

static func reserved(p:Vector2,extra:=0.)->bool:
 if p.y< -11. or p.y>79. or p.x< -62. or p.x>=24.:return false
 var pix:=Vector2i((p+Vector2(72.,12.))*(1024./96.))
 if FIELD.get_pixelv(pix).r*3.<.78+extra:return true
 for v:Vector4 in PAVILIONS:
  if p.distance_squared_to(Vector2(v.x,v.z))<(2.6+extra)*(2.6+extra):return true
 for v:Vector3 in BENCHES:
  if p.distance_squared_to(Vector2(v.x,v.y))<(.84+extra)*(.84+extra):return true
 for v:Vector3 in BEDS:
  if p.distance_squared_to(Vector2(v.x,v.y))<(1.13+extra)*(1.13+extra):return true
 for v:Vector3 in LIGHTS:
  if p.distance_squared_to(Vector2(v.x,v.y))<(.23+extra)*(.23+extra):return true
 return false
