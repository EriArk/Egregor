# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Flight, the apron and this gallery all use the same physical hub.
## Only the near instruments, officer and craft exist during a watch.
const Port=preload("../anchorages/port.gd")
const Keeper=preload("../lantern/performer.gd")
const Pilotage=preload("pilotage.gd")
const Branch=preload("terminal_desk.gd")
const KITS:=["loft/gallery","skiff/ferry","clamps/cradle","switchboard/lamps","siren/watch"]
const SEAT:=Vector3(-3.25,0.,3.20)
const SPAWN:=Vector3(0.,.055,5.91)
const PANEL:=Vector3(0.,.885,.84)
const SPOTS:={"sky_signal":Vector3(0.,0.,.89),"sky_officer":SEAT,
 "sky_map":Vector3(3.8,0.,3.20),"sky_door":Vector3(0.,0.,6.72)}
var loft
var skiff
var cradle
var board
var song
var hand:=1
var dock:=Node3D.new()
var agent:=Keeper.new()
var _yard
var _camera:={}
var _age:=0.
var _next_pose:=0.
var _visors:=[]
var _focus:=""
var _crew:=""
var _route:=-2
var _turn:=0.

static func component(kind:String):
 var path:="res://scripts/"+kind+".gd"
 if not ResourceLoader.exists(path):return null
 var maker=load(path)
 if not maker or not maker.can_instantiate():return null
 return maker.new()

func prepare()->bool:
 add_child(dock)
 add_child(agent)
 var parts:=[]
 for key:String in KITS:
  var node=component(key)
  if not node:return false
  if key in ["skiff/ferry","clamps/cradle"]:dock.add_child(node)
  else:add_child(node)
  parts.append(node)
 loft=parts[0];skiff=parts[1];cradle=parts[2];board=parts[3];song=parts[4]
 board.position=PANEL
 return true

static func specification(v,family:String,side:int,stage:int)->Dictionary:
 var entry:Dictionary=v.entry
 var plan:=Port.Crown.layout(entry,family)
 var island:Dictionary=v.ship.flight.expedition.plan.echoes[1]
 return {"key":entry.key,"entry":entry,"family":family,"work":plan.works,"gallery":plan.gallery,
  "biome":island.habitat.biome,"hand":side,"seed":int((entry.key+"/watch").hash()&0x7fffffff),
  "stage":stage,"layer":v.Shore.FLOOR,"light":v.Shore.SKY_LAYER}

func mount(v,yard,flight:Pilotage)->void:
 _yard=yard
 var hub=v.shore.child
 var family:=Port.distant_style(v.entry)
 var yard_plan:Dictionary=yard.get_script().layout(v.entry,family)
 hand=int(yard_plan.hand)
 name="HarbourGallery"
 transform=hub.transform*yard_plan.watch
 dock.transform=transform.affine_inverse()*hub.transform*yard_plan.dock
 var s=v.shore
 var w=v.ship.walker
 _camera={"arm":w.arm.position,"far":w.camera.far,"near":s.lens.near,"aspect":s.lens.keep_aspect}
 s.lens.keep_aspect=Camera3D.KEEP_HEIGHT;s.lens.near=.04;w.arm.position.x=.28
 w.camera.far=660.
 yard.gallery(true)
 var spec:=specification(v,family,hand,flight.snapshot().stage)
 for part in [loft,skiff,cradle,board]:part.build(spec)
 song.build(spec.merged({"ship":v.ship}))
 _crew=v.entry.key+"/signalkeeper"
 agent.name="SignalKeeper"
 agent.position=SEAT
 agent.rotation.y=PI*.5
 var dye:Color=Port.PIGMENT[family][1]
 var model:String=["Casual_Male","OldClassy_Male","Casual_Female"][spec.seed%3]
 agent.dress(_crew,model,"attendant",dye)
 var stop:=StaticBody3D.new()
 stop.collision_layer=spec.layer;stop.collision_mask=0
 var volume:=CylinderShape3D.new()
 volume.height=1.34;volume.radius=.318
 var col:=CollisionShape3D.new()
 col.shape=volume
 add_child(stop);stop.add_child(col)
 stop.position=SEAT+Vector3.UP*.67
 v.Shore.layer(self)
 v.Exchange.place(v,transform*SPAWN,atan2(basis.z.x,basis.z.z))
 tick(v,flight,0.)
 song.touch("open")

func speaker()->String:return _crew

func point(key:String)->Vector3:
 return transform*Vector3(SPOTS.get(key,SPAWN))

func local(v)->Vector3:
 return transform.affine_inverse()*v.local()

func nearby(v)->String:
 var at:=local(v)
 for key:String in SPOTS:
  var radius:=1.1 if key=="sky_door" else 1.52 if key=="sky_map" else 1.45
  if at.distance_squared_to(SPOTS[key])<radius*radius:return key
 return ""

func contains(v)->bool:
 var at:=local(v)
 return at.is_finite() and absf(at.x)<=5.25 and at.z>=-.24 and at.z<=7.3 and at.y> -1. and at.y<5.25

func lamp(v,index:int)->Vector2:
 var lens:Camera3D=v.shore.lens
 if not lens.current or _focus!="signal" or index<0 or index>2:return Vector2(-2000.,-2000.)
 var contact:Vector3=board.to_global(board.contact(index))
 if lens.is_position_behind(contact):return Vector2(-2000.,-2000.)
 return (lens.unproject_position(contact)-v.panel.offset())/v.panel.factor()

# Offset the axis analytically. The right-hand commands must leave the
# whole ferry and its extending clamps visible on a 16:9 handheld screen.
static func compose(eye:Vector3,aim:Vector3,fov:float,size:Vector2,slot:Vector2)->Transform3D:
 var k:=minf(size.x/1280.,size.y/720.)
 var ray:=Vector3((slot.x-640.)*2.*k/size.y,(360.-slot.y)*2.*k/size.y,0.)*tan(deg_to_rad(fov*.5))
 ray.z=-1.;ray=ray.normalized()
 var look:=eye.direction_to(aim)
 var flat:=Vector3(look.x,0.,look.z)
 var turn:=asin(clampf(ray.x/flat.length(),-.99,.99))
 var lead:=Basis(Vector3.UP,turn)*Basis.looking_at(flat)
 var slope:=lead.inverse()*look
 var tilt:=atan2(slope.y,-slope.z)-atan2(ray.y,-ray.z)
 return Transform3D(lead*Basis(Vector3.RIGHT,tilt),eye)

func _camera_pose(v)->void:
 var lens:Camera3D=v.shore.lens
 var size:Vector2=v.panel.size.max(Vector2(1.,1.))
 var ratio:=minf(size.x/size.y*9./16.,1.)
 var angle:=50.
 var frame:=Transform3D.IDENTITY
 if _focus=="follow":
  var centre:=to_local(skiff.global_position)
  var eye:Vector3=loft.lens("view").origin
  var dist:=eye.distance_to(centre)
  angle=rad_to_deg(2.*atan(9.12/maxf(dist,12.)/ratio))
  frame=compose(eye,centre+Vector3.UP*.23,angle,size,Vector2(381.,285.))
 elif _focus=="officer":
  var eye:=Vector3(-1.85,1.23,3.42)
  angle=rad_to_deg(2.*atan(tan(deg_to_rad(23.))/ratio))
  frame=compose(eye,SEAT+Vector3.UP*.97,angle,size,Vector2(389.,297.))
 else:
  frame=loft.lens(_focus)
  angle=rad_to_deg(2.*atan(tan(deg_to_rad(25.))/ratio))
 lens.global_transform=global_transform*frame
 lens.fov=clampf(angle,12.,110.)

func focus(v,key:String)->void:
 if key=="" or key==_focus and v.portrait_far>0.:return
 var lens:Camera3D=v.shore.lens
 if v.portrait_far<=0.:
  v.shot=lens.transform;v.angle=lens.fov;v.portrait_far=lens.far
  var pilot=v.ship.walker.get("visual")
  if is_instance_valid(pilot) and pilot.visible:
   _visors.append(pilot)
   pilot.hide()
 _focus=key
 _camera_pose(v)
 lens.reset_physics_interpolation();lens.make_current()

func release(v)->void:
 _focus=""
 for pilot in _visors:
  if is_instance_valid(pilot):pilot.show()
 _visors.clear()
 v.Shops.release_portrait(v)

func preview(v,flight:Pilotage)->void:
 if _route!=flight.destination:
  _route=flight.destination
  skiff.origin(loft.climate(_route))
 var stop:=_route
 if not v.menu.is_empty() and v.cursor>=0 and v.cursor<v.menu.size():
  var row:Array=v.menu[v.cursor]
  if row[0]=="sky_call":stop=row[3]
  elif Branch.visible(v):stop=Branch.destination(v)
 loft.select_island(stop)

func tick(v,flight:Pilotage,dt:float)->void:
 _age+=dt
 preview(v,flight)
 skiff.transform=flight.frame()
 var state:=flight.snapshot()
 state.ferry=skiff.global_position;state.dock=dock.global_position
 if _focus=="follow":_camera_pose(v)
 var active:bool=v.portrait_far>0.
 var eye:Vector3=v.shore.lens.global_position if active else v.ship.walker.camera.global_position
 for part in [loft,board,skiff,cradle,song]:part.tick(dt,eye,state)
 if _age>=_next_pose:
  var target:=to_local(eye if _focus=="officer" or nearby(v)=="sky_officer" else skiff.global_position)
  var direction:=agent.transform.affine_inverse()*target
  var yaw:=clampf(atan2(direction.x,direction.z),-.48,.48)
  _turn=lerp_angle(_turn,yaw,.26)
  var speaking:bool=v.contact=="sky_officer" and v.conversation.active() and not v.conversation.full()
  agent.glance(_age,-.065,_turn,.034,.43 if speaking else 0.)
  _next_pose=_age+.05

func drop(v,soft:bool):
 release(v)
 if is_instance_valid(_yard):_yard.gallery(false)
 for part in [loft,board,skiff,cradle]:part.drop()
 var after=null
 if soft:
  song.touch("close");song.leave(.38)
  after=song
  song.reparent(v.shore,true)
 else:song.drop()
 var w=v.ship.walker
 w.arm.position=_camera.arm;w.camera.far=_camera.far
 v.shore.lens.near=_camera.near;v.shore.lens.keep_aspect=_camera.aspect
 hide();queue_free()
 return after

