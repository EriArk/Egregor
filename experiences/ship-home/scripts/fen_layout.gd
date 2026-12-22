# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Shared by the room host and renderer. No dependency on a loaded scene.
const Habitat=preload("res://scripts/island_biome.gd")
const STEP:=12.
const PAD:=Vector2(-30.,48.)
static var cells:Dictionary[Vector2i,Transform3D]={}

static func lane(p:Vector2) -> bool:
 return (p.distance_to(PAD)<20. or Rect2(-29,12,34,40).has_point(p)
  or (p.y>28. and absf(p.x-PAD.x)<15.) or (p.x>0. and absf(p.y)<5.)
  or (p.y<=28. and absf(p.x+30.-sin(p.y*.051)*6.)<3.3))

static func generate(coast,terrain:Array) -> void:
 if not cells.is_empty():return
 var rand:=RandomNumberGenerator.new()
 rand.seed=Habitat.describe("crown-isle","crown").seed
 var n:=ceili(terrain[0]*1.4/STEP)
 for i in range(-n,n):
  for j in range(-n,n):
   var flat:=(Vector2(i,j)+Vector2(rand.randf_range(.14,.86),rand.randf_range(.14,.86)))*STEP
   var yaw:=rand.randf()*TAU
   var scale:=rand.randf_range(.72,1.48)
   if preload("res://scripts/crown_plan.gd").reserved(flat) or lane(flat) or sin(flat.x*.068)+cos(flat.y*.06)>1.86:continue
   var y:float=coast.shore_height(flat,terrain[0],terrain[1],terrain[2])
   if not is_finite(y):continue
   cells[Vector2i(i,j)]=Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*scale),Vector3(flat.x,y,flat.y))

static func obstruction(flat:Vector2,clearance:float) -> Vector3:
 var cell:=Vector2i((flat/STEP).floor())
 for i in range(cell.x-1,cell.x+2):
  for j in range(cell.y-1,cell.y+2):
   var at:=Vector2i(i,j)
   if cells.has(at):
    var tree:=cells[at]
    var p:=tree.origin
    if flat.distance_squared_to(Vector2(p.x,p.z))<pow(clearance+.71*tree.basis.y.length(),2.):return p
 return Vector3.INF
