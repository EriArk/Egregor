# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local geometry for a baked port. Each colour/mesh pair costs one draw per visible island.
const Plan:=preload("res://scripts/island_plan.gd")
const FILE:="res://data/island-settlements-v1.json"
var batches:Dictionary={}
var body:=StaticBody3D.new()
var depot:=Vector3.INF

static func catalog() -> Dictionary:
 var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(FILE))
 if data is Dictionary:return data
 push_error("Cannot load island settlements from "+FILE)
 return {}

func part(frame:Transform3D,offset:Vector3,size_m:Vector3,tint:String,roof:=false) -> void:
 var key:=tint+("/roof" if roof else "/box")
 if not batches.has(key):batches[key]=[]
 batches[key].append(frame*Transform3D(Basis.IDENTITY.scaled(size_m),offset))

func collision(frame:Transform3D,size_m:Vector3) -> void:
 var collider:=CollisionShape3D.new()
 var shape:=BoxShape3D.new()
 shape.size=size_m
 collider.shape=shape
 collider.transform=frame
 body.add_child(collider)

func footbridge(lane:Vector3,door:Vector3) -> void:
 var direction:=door-lane
 var frame:=Transform3D(Basis.looking_at(direction,Vector3.UP,true),(lane+door)*.5)
 var size_m:=Vector3(.85,.10,direction.length())
 part(frame,Vector3.ZERO,size_m,"af9471")
 collision(frame,size_m)

func cottage(lot:Dictionary,lane:Vector3) -> void:
 var frame:=Transform3D(Basis(Vector3.UP,lot.yaw),Plan.point(lot.center))
 var w:=float(lot.width);var d:=float(lot.depth)
 var footing:=float(lot.footing)+0.35
 var height:=1.68 if lot.kind=="quarters" else 1.88
 var wall:String={"growhouse":"85bcb4","workshop":"a96847","field_lab":"d2cec0","quarters":"d4b98e","depot":"708e87"}[lot.kind]
 var roof:String={"growhouse":"a5d7c7","workshop":"555c66","field_lab":"627d93","quarters":"a15e48","depot":"486c72"}[lot.kind]
 part(frame,Vector3(0,-footing*0.5,0),Vector3(w+.12,footing,d+.12),"72675e")
 part(frame,Vector3.UP*height*.5,Vector3(w,height,d),wall)
 part(frame,Vector3.UP*(height+.29),Vector3(w+.34,.64,d+.35),roof,true)
 collision(frame.translated_local(Vector3.UP*(height-footing)*.5),Vector3(w,height+footing,d))
 collision(frame.translated_local(Vector3.UP*(height+.15)),Vector3(w,.30,d))
 var front:=d*.5
 var entry:=frame*Vector3(-w*.22,.11,front+.04)
 footbridge(lane+Vector3.UP*.15,entry)
 var door:=Vector3(-w*.22,.65,front+.025)
 part(frame,door,Vector3(.69,1.30,.07),"374f51")
 part(frame,door+Vector3(.19,.02,.05),Vector3(.05,.11,.05),"fac887")
 for side:float in [-1,1]:
  part(frame,Vector3(side*(w*.5-.07),height*.5,front+.04),Vector3(.10,height,.10),"695e51")
  part(frame,Vector3(side*(w*.5+.015),height*.61,0),Vector3(.06,.58,d*.52),"395c64")
  part(frame,Vector3(side*(w*.5+.05),height*.61,0),Vector3(.06,.64,.07),"d6b67e")
 match lot.kind:
  "depot":
   depot=frame*Vector3(w*.21,.76,front+.30)
   part(frame,Vector3(w*.21,.75,front+.10),Vector3(.64,.82,.24),"364950")
   part(frame,Vector3(w*.21,.81,front+.23),Vector3(.46,.31,.035),"99e4dc")
   part(frame,Vector3(0,1.55,front+.39),Vector3(w*.85,.10,.88),"ddaa65")
   for i in 2:
    var crate:=Vector3(w*.41,.23,front+.32+i*.44)
    part(frame,crate,Vector3(.46,.46,.41),"986f4c")
    part(frame,crate+Vector3.UP*.22,Vector3(.48,.04,.43),"c79e70")
  "growhouse":
   for side:float in [-1,1]:
    part(frame,Vector3(side*(w*.5+.04),1.12,0),Vector3(.09,.97,d*.91),"6faca8")
    for pane in 4:
     part(frame,Vector3(side*(w*.5+.10),1.12,(pane-1.5)*d*.23),Vector3(.07,1.04,.055),"e0d7b5")
    part(frame,Vector3(side*(w*.5+.08),.63,0),Vector3(.15,.12,d*.97),"6b7959")
   for rib in 5:
    part(frame,Vector3(0,height+.31,(rib-2)*d*.22),Vector3(w+.37,.65,.065),"628b76",true)
  "workshop":
   part(frame,Vector3(w*.26,height+.47,-d*.24),Vector3(.32,1.17,.39),"505761")
   part(frame,Vector3(w*.26,height+1.07,-d*.24),Vector3(.50,.10,.54),"bf9565")
  "field_lab":
   part(frame,Vector3(-w*.27,height+.73,-d*.18),Vector3(.07,1.25,.07),"566977")
   for j in 3:
    part(frame,Vector3(-w*.27,height+1+j*.12,-d*.18),Vector3(.83-j*.17,.05,.05),"d1b780")
  "quarters":
   for side:float in [-1,1]:
    part(frame,Vector3(side*(w*.5+.16),1.35,0),Vector3(.36,.07,d*.66),"b27a59")
    part(frame,Vector3(side*(w*.5+.09),.69,0),Vector3(.20,.12,d*.62),"90734e")
   part(frame,Vector3(w*.21,1.03,front+.04),Vector3(.80,.55,.09),"446c70")
   part(frame,Vector3(w*.21,.74,front+.09),Vector3(.98,.07,.23),"b2815d")

func boardwalk(vertices:Array) -> void:
 for i in range(1,vertices.size()):
  var start:=Plan.point(vertices[i-1]);var end:=Plan.point(vertices[i])
  var frame:=Transform3D(Basis.looking_at(end-start,Vector3.UP,true),(start+end)*.5+Vector3.UP*.11)
  var length:=start.distance_to(end)
  var size_m:=Vector3(1.60,.18,length+.04)
  part(frame,Vector3.ZERO,size_m,"af9471")
  collision(frame,size_m)
  for j in 8:
   part(frame,Vector3(0,.092,length*((j+.5)/8-.5)),Vector3(1.59,.012,.026),"7c6b59")
  if i%2==1:
   part(frame,Vector3(.85,.26,0),Vector3(.10,.69,.10),"536867")
   part(frame,Vector3(.85,.61,0),Vector3(.14,.08,.14),"ffda94")

# Identify a district from the approach, without changing any walkable footprint.
func frontage(parent:Node3D,lot:Dictionary,district:Dictionary) -> void:
 var frame:=Transform3D(Basis(Vector3.UP,lot.yaw),Plan.point(lot.center))
 var rim:=Vector3(0,1.65,lot.depth*.5+.82)
 part(frame,rim,Vector3(lot.width*.87,.30,.10),"364950")
 part(frame,rim+Vector3.UP*.17,Vector3(lot.width*.87,.05,.12),district.color)
 var sign:=Label3D.new()
 sign.text=district.title.to_upper()
 sign.transform=frame.translated_local(rim+Vector3.BACK*.055)
 sign.pixel_size=.003;sign.font_size=54;sign.modulate=Color("fff0ce")
 sign.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 sign.double_sided=false;sign.outline_size=0;sign.visibility_range_end=42
 parent.add_child(sign)
 if not district.main:return
 for side:float in [-1,1]:
  var banner:=Vector3(side*lot.width*.42,1.04,lot.depth*.5+.16)
  part(frame,banner,Vector3(.27,.84,.065),district.color)
  for stripe in 2:
   part(frame,banner+Vector3(0,-.30+.1*stripe,.04),Vector3(.27,.04,.03),"ffda94")

func build(parent:Node3D,layout:Dictionary,art:ShipInterior,walk_layer:int,district:Dictionary={}) -> Vector3:
 body.collision_layer=walk_layer
 body.collision_mask=0
 parent.add_child(body)
 boardwalk(layout.road)
 for lot:Dictionary in layout.plots:
  cottage(lot,Plan.point(layout.road[int(lot.road_node)]))
  if lot.kind=="depot" and not district.is_empty():frontage(parent,lot,district)
 for key:String in batches:
  var instances:=MultiMesh.new()
  var mesh:PrimitiveMesh=PrismMesh.new() if key.ends_with("/roof") else BoxMesh.new()
  mesh.set("size",Vector3.ONE)
  instances.mesh=mesh
  instances.transform_format=MultiMesh.TRANSFORM_3D
  instances.instance_count=batches[key].size()
  for i in instances.instance_count:instances.set_instance_transform(i,batches[key][i])
  var visible_mesh:=MultiMeshInstance3D.new()
  visible_mesh.multimesh=instances
  var tint:=key.get_slice("/",0)
  visible_mesh.material_override=art.material(Color(tint),tint in ["ffda94","99e4dc"])
  parent.add_child(visible_mesh)
 return depot
