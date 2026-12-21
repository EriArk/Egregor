# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The baked deck contains only permanent fixtures. This single shadow
## layer follows moved furnishings and also lands on a movable rug.
const SIZE:=512
const DENSITY:=SIZE/16.
const MIDDLE:=Vector2.ONE*(SIZE*.5)
var texture:=ImageTexture.new()

func _foot(image:Image,pose:Transform3D,x:float,z:float,radius:float,weight:=1.) -> void:
 var centre:=pose*Vector3(x,0,z)
 var uv:=MIDDLE+Vector2(centre.x,centre.z)*DENSITY
 var r:=radius*DENSITY
 var shade:=Color(weight,0.,0.)
 for y in range(maxi(0,ceili(uv.y-r)),mini(SIZE,floori(uv.y+r)+1)):
  var half:=sqrt(maxf(0.,r*r-(y-uv.y)*(y-uv.y)))
  var a:=maxi(0,ceili(uv.x-half))
  var b:=mini(SIZE,floori(uv.x+half)+1)
  if b>a:image.fill_rect(Rect2i(a,y,b-a,1),shade)

func paint(rows:Array) -> void:
 var stamp:=Image.create(SIZE,SIZE,false,Image.FORMAT_R8)
 var resting:Array=[]
 for row:Dictionary in rows:
  if absf(row.get("y",0.))>.082 or row.get("normal",[0,1,0])[1]<.95:continue
  var pose:=Transform3D(Basis(Vector3.UP,row.angle),Vector3(row.x,0.,row.z))
  if row.item=="armchair":_foot(stamp,pose,0.,.016,.449,.56)
  resting.append([row.item,pose])
 for item in resting:
  var pose:Transform3D=item[1]
  match item[0]:
   "armchair":
    for s in [-1,1]:
     for a in [-1,1]:_foot(stamp,pose,s*.371,.012+a*.339,.076)
   "low-table":_foot(stamp,pose,0,0,.309)
   "lamp":_foot(stamp,pose,0,0,.224)
   "plant":_foot(stamp,pose,0,0,.292)
   "stool":
    for i in 3:_foot(stamp,pose,sin(TAU*i/3)*.16,cos(TAU*i/3)*.16,.065)
   "books":_foot(stamp,pose,0.,0.,.213)
 stamp.generate_mipmaps()
 if texture.get_width():texture.update(stamp)
 else:texture.set_image(stamp)
