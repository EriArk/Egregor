# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The connecting deck has no moving physics, per-plank nodes or timers.
## Planks and handrails follow the true incline. Piers are always upright.
const Survey = preload("survey.gd")
const Footing = preload("footing.gd")
const Stone = preload("footing_stone.gd")
const Atelier = preload("res://scripts/village/atelier.gd")
const ASSETS := "res://assets/districts/"
const REACH := 250.
var s: Survey
var body: StaticBody3D
var bed: Footing
var piles:Dictionary[Vector3,Vector3] = {}
var posts:Dictionary[Vector3i,bool] = {}
var boards: Array[Transform3D] = []
var timbers: Array[Transform3D] = []
var brass: Array[Transform3D] = []
var caps: Array[Transform3D] = []
var bunting: Array[Transform3D] = []

func _box(size:Vector3,at:Vector3,basis:=Basis.IDENTITY) -> void:
 var shape:=BoxShape3D.new()
 shape.size=size
 var id:=body.create_shape_owner(body)
 body.shape_owner_add_shape(id,shape)
 body.shape_owner_set_transform(id,Transform3D(basis,at))

func _beam(a:Vector3,b:Vector3,thick:float,polished:=false) -> void:
 var up:=Quaternion(Vector3.UP,a.direction_to(b))
 var size:=Vector3(thick,a.distance_to(b),thick)
 var frame:=Transform3D(Basis(up).scaled_local(size),(a+b)*.5)
 if polished:brass.append(frame)
 else:timbers.append(frame)

# An explorer can also walk below a tall gallery. Match the inclined
# cross pieces instead of putting an invisible wall between the piles.
func _brace(a:Vector3,b:Vector3) -> void:
 _beam(a,b,.098)
 if maxf(a.y,b.y)<-.82:return
 _box(Vector3(.098,a.distance_to(b),.098),(a+b)*.5,Basis(Quaternion(Vector3.UP,a.direction_to(b))))

func _floor(a:Vector3,b:Vector3,width:float) -> void:
 var frame:=Basis.looking_at(b-a,Vector3.UP,true)
 var length:=a.distance_to(b)
 _box(Vector3(width,.16,length),(a+b)*.5-frame.y*.08,frame)
 var count:=maxi(1,roundi(length/2.4))
 var axes:=frame.scaled_local(Vector3(width/1.68,1.,length/(count*2.4)))
 for i in count:
  boards.append(Transform3D(axes,a.lerp(b,(i+.5)/count)))

func _fence(a:Vector3,b:Vector3) -> void:
 var length:=a.distance_to(b)
 var frame:=Basis.looking_at(b-a,Vector3.UP,true)
 _box(Vector3(.089,.626,length),(a+b)*.5+Vector3.UP*.301,frame)
 for h:float in [.26,.58]:_beam(a+Vector3.UP*h,b+Vector3.UP*h,.061,true)
 var count:=ceili(length/2.32)
 for i in range(count+1):
  var p:=a.lerp(b,float(i)/count)
  var key:=Vector3i((p*8.).round())
  if posts.has(key):continue
  posts[key]=true
  if i%3==1 or count==1 and i==0:
   caps.append(Transform3D(Basis.IDENTITY,p-Vector3.UP*.063))
  else:_beam(p-Vector3.UP*.096,p+Vector3.UP*.66,.094)

# The reading bay and the return at an elbow can share a bearing with
# the street. Join both stringers to that post instead of overlapping shoes.
func _pile(p:Vector3) -> Vector3:
 for head in piles:
  if head.distance_squared_to(p)<.21*.21:return head
 var seat:=bed.seat(p)
 var foot:=Vector3(p.x,seat.y,p.z)
 piles[p]=foot
 if p.y>foot.y:
  _beam(foot-Vector3.UP*.026,p,.161)
  if p.y-seat.x>.33+Footing.Coast.GAP+Footing.BURY:
   _box(Vector3(.16,p.y-seat.x,.16),Vector3(p.x,(p.y+seat.x)*.5,p.z))
 return p

# When the uphill end is already seated on stone, brace the tall end
# back into the stringer without blocking the opening at ground level.
func _knee(a:Vector3,b:Vector3) -> void:
 if a.y-piles[a].y<.63:return
 var joint:=a.lerp(b,.25)
 var heel:=a
 heel.y=maxf(piles[a].y+.087,minf(a.y,joint.y)-.48)
 if joint.y-heel.y<.28 or bed.limits(heel,joint,.075).y>-.095:return
 _brace(heel,joint)

# Both ends land on exposed wood above their own sockets. If a ridge
# crosses the bay, lift the lower joints together to clear its actual crest.
func _ties(a:Vector3,b:Vector3) -> void:
 var l:=piles[a]+Vector3.UP*.087
 var r:=piles[b]+Vector3.UP*.087
 var depth:=minf(a.y-l.y,b.y-r.y)
 var rise:=maxf(0.,bed.limits(l,r,.118).y+.084) if depth>=.29 else 0.
 depth-=rise
 if depth<.29:
  _knee(a,b)
  _knee(b,a)
  return
 l.y+=rise
 r.y+=rise
 var count:=ceili(depth/3.35)
 var cross_tie:=depth>.91
 var right_deeper:=a.y-l.y<=b.y-r.y
 var offset:=Vector3.UP.cross(b-a).normalized()*.05 if cross_tie else Vector3.ZERO
 for j in count:
  var left:=a.lerp(l,float(j)/count)
  var right:=b.lerp(r,float(j)/count)
  var low_left:=a.lerp(l,float(j+1)/count)
  var low_right:=b.lerp(r,float(j+1)/count)
  # Opposite faces of the post keep the two laps from flickering at the X.
  if cross_tie or right_deeper:
   _brace(left+offset,low_right+offset)
  if cross_tie or not right_deeper:
   _brace(right-offset,low_left-offset)
  if j:_beam(left,right,.123)

func _truss(a:Vector3,b:Vector3) -> void:
 var count:=ceili(a.distance_to(b)/3.8)
 var prev:=_pile(a)
 for i in range(1,count+1):
  var p:=_pile(a.lerp(b,float(i)/count))
  if p!=prev:
   _beam(prev,p,.183)
   _ties(prev,p)
  prev=p

func _porch(lot:Dictionary) -> void:
 var c:Array=lot.center
 var pos:=Vector3(c[0],c[1],c[2])
 var frame:=Transform3D(Basis(Vector3.UP,lot.yaw),pos)
 var w:float=lot.width*.5-.13
 var d:float=lot.depth*.5-.15
 # Atelier seats its masonry or boarded base .35 m below lot.footing.
 # Expose the bearing under that base, never across its dressed face.
 var sill:float=-lot.footing-.35+.032
 for side:float in [-1.,1.]:
  _truss(frame*Vector3(-w,sill,d*side),frame*Vector3(w,sill,d*side))
 if lot.kind in ["depot","workshop"]:
  # Match the counter's overhang without putting a lip at the door.
  var deep:=.34 if lot.kind=="depot" else .564
  _box(Vector3(lot.width*.431,.68,deep),frame*Vector3(lot.width*.211,.344,lot.depth*.5+deep*.5),frame.basis)

func _gate(pos:Vector3,yaw:float,scale_x:=1.) -> void:
 var axes:=Basis(Vector3.UP,yaw).scaled_local(Vector3(scale_x,1.,1.))
 bunting.append(Transform3D(axes,pos))
 for sign_x in [-1.,1.]:
  _box(Vector3(.113,3.06,.113),pos+axes*Vector3(1.118*sign_x,1.5,0.))

func _seat(f:Transform3D) -> void:
 _box(Vector3(2.42,.64,.74),f*Vector3(0.,.32,-.069))
 _beam(f*Vector3(-1.14,-.17,-.51),f*Vector3(1.14,-.17,-.51),.145)
 for sign_x:float in [-1.,1.]:
  _box(Vector3(.173,.52,1.65),f*Vector3(sign_x*1.158,.253,.396))
  _truss(f*Vector3(sign_x*1.14,-.17,-.51),f*Vector3(sign_x*1.14,-.17,1.36))

func _supports() -> void:
 var pier:=Vector3.DOWN*.169
 # Seat the ramp where its underside first emerges from the apron.
 # The public lip, deck plane and inclined collision all stay put.
 var start:=s.LIP.lerp(s.route[1],clampf(.225/s.arrival_y,.06,.78))
 var rail:=Vector3.BACK*.758
 for side:float in [-1.,1.]:
  var offset:=pier+rail*side
  _truss(start+offset,s.route[1]+offset)
 _beam(start+pier-rail,start+pier+rail,.145)
 _beam(s.route[1]+pier-rail,s.route[1]+pier+rail,.145)
 for i in range(1,s.spans.size()):
  var span:=s.spans[i]
  var a:Vector3=span.a+pier
  var b:Vector3=span.b+pier
  var side:=Vector3.UP.cross(b-a).normalized()
  if span.width==s.PATH:
   var edge:=side*1.12
   _truss(a+edge,b+edge)
   _truss(a-edge,b-edge)
   _beam(b-edge,b+edge,.145)
   if absf(side.x)>.9:_beam(a-edge,a+edge,.145)
  elif i<s.spans.size()-1:
   # Short landings between a door sill and the street. The last span
   # is the reading bay and already has its own load-bearing frame.
   var edge:Vector3=side*(span.width*.5-.109)
   for sign_x:float in [-1.,1.]:
    _beam(a+edge*sign_x,b+edge*sign_x,.137)
 var marker:=s.marker
 _beam(marker+Vector3.UP*.65,marker+Vector3.UP*1.44,.096)
 _box(Vector3(.106,1.51,.106),marker+Vector3.UP*.75)
 _seat(s.shelter)
 _gate(Vector3(19.33,s.arrival_y,s.LIP.z),PI*.5)
 match s.layout:
  "gallery":_gate(s.lane(s.axis,2.05),0.)
  "elbow":_gate(s.lane(s.ROW,1.65),0.)
  "mews":_gate(s.lane(31.48,s.LIP.z),PI*.5)

func build(plan:Survey,kit:Atelier) -> void:
 s=plan
 body=kit.body
 bed=Footing.new(plan,kit.get(&"contact_map"))
 for span in s.spans:_floor(span.a,span.b,span.width)
 for points in s.fences:_fence(points[0],points[1])
 for lot in s.plots:_porch(lot)
 _supports()
 kit.repeat_model("TimberDeck",load(ASSETS+"span.res"),boards,REACH)
 kit.repeat_model("BracedPiers",load(ASSETS+"timber_post.res"),timbers,REACH)
 if not bed.shoes.is_empty():
  var shoes:=kit.repeat_model("PierShoes",Stone.new().model(plan),bed.shoes,REACH)
  shoes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 kit.repeat_model("Handrails",load(ASSETS+"handrail.res"),brass,150.)
 kit.repeat_model("PostLamps",load(Atelier.ART+"bollard.res"),caps,95.)
 kit.repeat_model("FestivalLamps",load(ASSETS+"festoon.res"),bunting,132.)
 for gate in bunting:
  Atelier.porch(kit.street,gate.origin+Vector3.UP*2.06,3.87)
