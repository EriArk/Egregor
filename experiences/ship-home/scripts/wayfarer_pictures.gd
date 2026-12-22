# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Daily 60 allowed pictures on the bare wall behind the fitting booth.
## The physical artwork and its picking surface share the new mounting point.
## The saved wall coordinates stay usable on the other hull and for undo.
const BACK = preload("res://assets/wayfarer_living/_locker_back.res")
const ANCHOR := &"picture_anchor"
const SIZE := &"picture_size"

var locker:MeshInstance3D
var coat:Mesh
var recess:Transform3D
var pinned:Array[Node3D]=[]
var preview_slot:=-1
var preview_count:=0

func bind(booth:Node3D) -> void:
 locker=booth.get_node("Wardrobe")
 coat=locker.mesh
 recess=booth.transform

func _inside(pose:Transform3D) -> bool:
 var p:=recess.affine_inverse()*pose.origin
 return p.y>.6 and p.y<2.38 and absf(p.x)<.88 and p.z<-.28 and p.z> -2.18 and pose.basis.y.dot(recess.basis.z.normalized())>.65

func _coat() -> void:
 var next:Mesh=BACK if (not pinned.is_empty() or preview_slot>=0) else coat
 if locker.mesh!=next:
  var paint:=locker.get_surface_override_material(0)
  locker.mesh=next
  locker.set_surface_override_material(0,paint)

func _fit(node:Node3D, wall:Transform3D, index:int, count:int) -> void:
 # Keep several photographs separately selectable, including portraits
 # and images rotated in the editor. Scale the entire frame uniformly.
 var columns:=ceili(sqrt(float(count)))
 var lines:=ceili(float(count)/columns)
 var cell:=Vector2(.74/columns,.98/lines)
 var uv:=Vector2(index%columns+.5,floorf(float(index)/columns)+.5)*cell
 var point:=Vector3(-.51+uv.x,1.82-uv.y,-.342)
 var size:Vector2=node.get_meta(SIZE)
 var frame:=wall.basis
 var normal:=recess.basis.z.normalized()
 if frame.y.dot(normal)<.99:
  frame=Basis(Quaternion(frame.y,normal))*frame
 var span:=Vector2(absf(frame.z.y)*size.x+absf(frame.x.y)*size.y,absf(frame.x.y)*size.x+absf(frame.z.y)*size.y)
 var ratio:=(cell-Vector2.ONE*.021)*recess.basis.x.length()/span
 var scale_factor:=minf(1.,minf(ratio.x,ratio.y))
 node.transform=Transform3D(frame.scaled_local(Vector3.ONE*scale_factor),recess*point)

func refresh(furnishings:Node3D, heavy:bool) -> void:
 if not furnishings:return
 pinned.clear()
 for item:Node3D in furnishings.get_children():
  if not item.has_meta(SIZE):continue
  if not item.has_meta(ANCHOR):item.set_meta(ANCHOR,item.transform)
  var wall:Transform3D=item.get_meta(ANCHOR)
  item.show()
  if not heavy and _inside(wall):pinned.append(item)
  else:item.transform=wall
 preview_slot=-1
 preview_count=0
 for i in pinned.size():_fit(pinned[i],pinned[i].get_meta(ANCHOR),i,pinned.size())
 _coat()

func preview(item:Node3D, heavy:bool, moving:int) -> void:
 if heavy or not item or not item.visible or not item.has_meta(SIZE) or not _inside(item.transform):
  if preview_slot>=0:
   for i in pinned.size():
    pinned[i].show()
    _fit(pinned[i],pinned[i].get_meta(ANCHOR),i,pinned.size())
   preview_slot=-1
   _coat()
  return
 # Preview the same grid as the saved layout. Otherwise the second picture
 # sits behind the first at full size and rotating a print causes z-fighting.
 var slot:=pinned.size()
 var count:=slot+1
 if moving>=0:
  for i in pinned.size():
   var row:int=pinned[i].get_meta("row")
   if row>=moving:
    slot=i
    if row==moving:count-=1
    break
 if slot!=preview_slot or count!=preview_count:
  preview_slot=slot
  preview_count=count
  for i in pinned.size():
   var entry:=pinned[i]
   entry.visible=entry.get_meta("row")!=moving
   var shift:=1 if i>=slot and count>pinned.size() else 0
   if entry.visible:_fit(entry,entry.get_meta(ANCHOR),i+shift,count)
  _coat()
 _fit(item,item.transform,slot,count)
