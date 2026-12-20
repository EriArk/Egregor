# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Signed distance to the orchard lanes. Bake once to remove per-fragment
## segment loops and make the planter's CPU query match the ground material.
const Plan=preload("res://scripts/pier03/layout.gd")
const SIDE:=1024
const START:=Vector2(-72,-12)
const SCALE:=SIDE/96.
func _initialize()->void:
 var field:=Image.create(SIDE,SIDE,false,Image.FORMAT_L8)
 field.fill(Color.WHITE)
 for route:Array in Plan.WALKS:
  for j in range(1,route.size()):
   var a:Vector2=(route[j-1]-START)*SCALE
   var b:Vector2=(route[j]-START)*SCALE
   var edge:=3.*SCALE
   var lo:Vector2i=Vector2i(a.min(b)-Vector2.ONE*edge).max(Vector2i.ZERO)
   var hi:Vector2i=Vector2i(a.max(b)+Vector2.ONE*edge).min(Vector2i.ONE*SIDE)
   for y in range(lo.y,hi.y):
    for x in range(lo.x,hi.x):
     var p:=Vector2(x+.5,y+.5)
     var d:=p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))/edge
     if d<field.get_pixel(x,y).r:field.set_pixel(x,y,Color(d,d,d))
 field.generate_mipmaps()
 quit(ResourceSaver.save(field,"res://assets/pier03/coast/tracks.res",ResourceSaver.FLAG_COMPRESS))
