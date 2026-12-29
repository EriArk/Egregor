# SPDX-License-Identifier: GPL-3.0-or-later
extends "relic_masonry.gd"
## The silhouette hangs from the axis, with no supporting ground. One static
## batch, coarse flight envelopes and an independent set of powered submeshes.
const Machine=preload("res://scripts/relic_machine.gd")
const Socket=preload("res://scripts/relic_socket.gd")
const C:=Machine.CORE
var m:Machine
var mat:=ShaderMaterial.new()
var accent:Color

func _take_mesh() -> ArrayMesh:
 pen.set_material(mat)
 var shape:=pen.commit()
 pen=SurfaceTool.new();pen.begin(Mesh.PRIMITIVE_TRIANGLES);count=0
 return shape

func batch(parent:Node3D,shared:Mesh=null) -> MeshInstance3D:
 var item:=MeshInstance3D.new()
 item.mesh=shared if shared else _take_mesh()
 item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(item)
 return item

func hull(p:Vector3,size:Vector3) -> void:m.hulls.append(AABB(p-size*.5,size))

func vein(a:Vector3,b:Vector3,r:float,c:Color) -> void:
 rod(a,b,r,r,c,false,1.45)

# Chiselled, bent teeth. Cross sections shear towards a different vanishing point
# on either side of the clock. Long tips break the radial symmetry.
func tooth(root:Vector3,tip:Vector3,r:float,bend:Vector3,c:Color) -> void:
 var path:=[root,root.lerp(tip,.14),root.lerp(tip,.17),root.lerp(tip,.23),root.lerp(tip,.78)+bend*.55,tip+bend]
 tube(path,[r*.82,r,r*.72,r*.88,r*.48,.05],c,stone,6)
 tube([path[1],path[2]],[r*1.04,r*.91],BRONZE,gold,8,.22)
 vein(path[4],path[5],r*.055,glow)

func axis_vault() -> void:
 var hand:float=-1. if m.archive else 1.
 hull(C,Vector3(54,286,54))
 var shift:=U*hand
 for signum in [-1.,1.]:
  var d:Vector3=shift*signum
  var root:=C+d*11.
  var reach:float=124. if signum>0 else 95.
  tooth(root,C+d*reach,13.,X*9.*hand,tile)
  for j in 11:
   var v:=fan(TAU*j/11.+signum*.3)
   var p:=C+v*15.+d*(14.+j%4*2.6)
   tooth(p,p+d*(24.+55.*m.sample("spire/"+str(j)+str(signum))),3.8,v*5.+v.cross(d)*7.,SLATE if j%3 else tile)
   vein(p-v*1.4,p-d*11.-v*4.,.28,glow)
  for j in 4:
   var p:=root+d*(1.+j*j*3.)
   arc(p,X,Z,14.+j*2.,-.8,5.43,.84,BRONZE)
   arc(p+d,X,Z,14.+j*2.,-.8,5.43,.21,accent,.9)
 tube([C-U*20.,C,C+U*20.],[1.6,6.,1.6],glow,accent,12,2.5)
 for i in 28:
  var v:=fan(TAU*i/28.)
  var p:=C+v*(8.+i%4)
  vein(p-U*15.,p+U*(8.+i%5*3.),.14,glow)

func outer_shell() -> void:
 var n:=17 if m.archive else 13
 for i in n:
  var t:=TAU*i/n+.24
  var v:=fan(t)
  if v.z<-.72:continue
  var s:=v.cross(U)
  var height:=m.sample("flute/"+str(i))
  var p:=C+v*(79.+height*10.)+U*(13.+sin(3.*t)*18.)
  if m.archive:
   # Suspended banks of tablets drop from a fractured, offset ceiling.
   p.y+=52.
   var base:=p-U*(76.+height*60.)
   hull((p+base)*.5,Vector3(34.,p.y-base.y+56.,34.))
   for j in range(-2,3):
    var a:=p+s*j*4.1+U*cos(t+j)*11.
    var b:=a.lerp(base+s*j*6.-v*14.,.49+.47*m.sample("slab/%d/%d"%[i,j]))
    rod(a,b,3.4,7.1,stone if j==0 else tile)
    tooth(a,b,3.3,s*j,SLATE)
    vein(b,b-U*(7.+absf(j)*5.),.24,glow)
    for k in 4:
     var pt:=a.lerp(b,.1+k*.18)
     rod(pt-v*4.,pt+v*4.,4.2,1.,BRONZE)
   tooth(p,p+U*33.,12.,-v*23.,tile)
  else:
   var a:=p-U*(27.+height*39.)
   hull(p,Vector3(34.,153.,34.))
   tooth(a,p+U*46.,10.,s*15.-v*8.,tile)
   tooth(a+s*8.,p-U*92.,4.6,-s*13.,SLATE)
   arc(p,s,U,12.,-2.,2.8,1.65,BRONZE)
   arc(p,s,U,10.,-1.,3.8,.4,glow,1.)
   vein(a,p-U*93.,.24,accent)
  for j in 7:
   var pos:=p+s*(j-3)*4.+U*sin(j*17.+t)*38.-v*6.
   block(pos,Vector3(2.,2.+j,2.),tile,false,0.,Basis(s,.2*j))
 if m.archive:
  for i in 7:
   var a:=i*.81+.22
   var anchor:=C+U*(87.+sin(a)*7.)
   arc(anchor,X,Z,90.,a,a+.69,6.9,tile)
   arc(anchor-U*5.,X,Z,84.,a,a+.67,.65,accent,1.)
   hull(anchor+fan(a+.35)*86.,Vector3(73,28,73))

# Test distance to the entire swept circle, not a single pose. Sample the
# vertical shafts too. Disks and platform rails have their own safety margin.
static func clears_route(shape:Machine,radius:float,basis:Basis) -> bool:
 var normal:=basis.z
 for edge in shape.spans:
  var start:Vector3=edge.points[0]-C
  var end:Vector3=edge.points[-1]-C
  var steps:=ceili(start.distance_to(end)/3.)
  for k in steps+1:
   var p:=start.lerp(end,float(k)/steps)
   var h:=p.dot(normal)
   var radial:float=(p-normal*h).length()-radius
   if h*h+radial*radial<20.*20.:return false
 return true

static func orbit_plane(shape:Machine,radius:float,preferred:Basis) -> Basis:
 for i in 24:
  var plane:=Basis(X,.13*((i+1)>>1)*(-1. if i%2 else 1.))*preferred
  if clears_route(shape,radius,plane):return plane
 # Vertical plane behind the approach and forwards of the rear gallery.
 return Basis.IDENTITY

func galleries() -> void:
 # Bridge bearings, broken canopies and energy downlinks tie each elevated
 # floor into the central machine. Leave every relay and lift shaft open.
 for level in range(1,m.decks):
  var row:=m.floors[level]
  var a:Vector3=m.nodes[row[1]].p
  var b:Vector3=m.nodes[row[2]].p
  var d:=a.direction_to(b)
  var s:=d.cross(U)
  var p:=a.lerp(b,.5)
  var inside:=s*signf((C-p).dot(s))
  var bearing:=p-U*2.5
  var core:=C+U*(p.y-C.y-11.)
  var foot:=bearing.lerp(core,.62)-U*4.
  tube([bearing,foot,core],[3.3,2.1,4.6],INK,tile,8)
  tube([bearing-U*2.9,foot-U*2.7,core-U*4.],[.91,.55,.8],BRONZE,gold,6,.2)
  vein(bearing-U*3.7,foot-U*3.5,.33,glow)
  hull(bearing.lerp(core,.5)-U*3.,(core-bearing).abs()+Vector3(10.,14.,10.))
  var count_ribs:=6 if m.archive else 4
  var reach:=a.distance_to(b)*.63
  hull(p+U*6.,(d*reach).abs()+Vector3(17.,19.,17.))
  for j in count_ribs:
   var t:=float(j)/(count_ribs-1)
   var base:=p+d*reach*(t-.5)
   var height:=8.+sin(t*PI)*4.+level*.42
   var hinge:=base+U*height+inside*(1.-t*2.)*2.
   for side in [-1.,1.]:
    var rim:Vector3=base+inside*side*3.68
    var spring:=rim+U*4.8
    var cap:Vector3=hinge+inside*side*1.7
    if not m.archive and side>0 and j%3==0:
     tooth(rim-U*2.,spring,.61,d*.7,stone);continue
    tube([rim-U*3.,rim,spring,cap,hinge],[.24,.84,.6,.78,.48],tile,stone,6)
    vein(spring-inside*.54*side,cap-U*.92,.096,glow)
    if m.archive:
     var offset:Vector3=inside*side*1.03
     rod(rim+offset-U*2.,spring+offset+U*2.,1.94,1.45,tile)
     for k in 4:
      var mark:Vector3=rim+U*(1.+k*.89)+offset*.23
      rod(mark-d*.73,mark+d*.73,.17,.18,BRONZE)
    else:
     rod(rim,spring,.36,.74,BRONZE)
   if m.archive:
    rod(hinge-inside*2.,hinge+inside*2.,reach/count_ribs*1.24,1.7,SLATE)
   vein(hinge-U*1.22,hinge-U*(1.7+2.*t),.15,accent)
  rod(p+U*5.-inside*3.65-d*reach*.5,p+U*5.-inside*3.65+d*reach*.5,.64,.65,BRONZE)

func corona() -> void:
 var halo:=ShaderMaterial.new()
 halo.shader=preload("res://shaders/relic_halo.gdshader")
 halo.set_shader_parameter("ion",glow)
 m.corona=halo
 var flare:=MeshInstance3D.new()
 var card:=QuadMesh.new()
 card.size=Vector2(117.,117.)
 card.material=halo
 flare.mesh=card;flare.position=C
 flare.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 flare.extra_cull_margin=60.
 m.frame.add_child(flare)

func orbit(radius:float,tilt:Basis,index:int) -> void:
 # Collision covers the swept annulus, independent of rotor phase.
 tilt=orbit_plane(m,radius,tilt)
 var base:=m.frame
 var segments:=28 if index==0 else 19
 for j in segments:
  var a:=TAU*j/segments;var end:=a+TAU/segments
  var u:=Vector3(cos(a),sin(a),0)
  var v:=Vector3(cos(end),sin(end),0)
  var bounds:=AABB(C+tilt*u*radius,Vector3.ZERO).expand(C+tilt*v*radius).grow(10.)
  m.hulls.append(bounds)
  if j%7==3:continue
  arc(Vector3.ZERO,X,U,radius,a,end-.011,2.35,tile)
  arc(Z*1.9,X,U,radius+.94,a,end-.013,.62,gold,.18)
  arc(-Z*1.9,X,U,radius+.94,a,end-.013,.61,gold,.18)
  arc(Vector3.ZERO,X,U,radius-2.63,a,end-.012,.39,glow,1.5)
  var p:=u*radius
  var tangent:=Z.cross(u)
  rod(p-u*4.,p+u*(7. if j%4==0 else 3.),2.1,5.,stone)
  vein(p-u*4.,p-u*7.,.71,accent)
  if j%4==0:
   arc(p,tangent,Z,6.,-.4,5.8,1.05,BRONZE)
   vein(p-Z*9.,p+Z*9.,.6,glow)
 var rotor:=batch(base)
 rotor.transform=Transform3D(tilt,C)
 rotor.set_meta("radius",radius)
 m.rotors.append(rotor)

func causeway(a:Vector3,b:Vector3) -> void:
 var d:=a.direction_to(b);var side:=d.cross(U)
 var length:=a.distance_to(b)
 var center:=a.lerp(b,.5)
 hull(center-U*2.,(b-a).abs()+Vector3(7.,5.,7.))
 rod(a-U*.42,b-U*.42,6.,.84,tile,true)
 rod(a-U*1.1,b-U*1.1,3.4,1.7,INK)
 for i in [-1.,1.]:
  var shift:Vector3=side*2.76*i
  rod(a+shift-U*.17,b+shift-U*.17,.37,.48,BRONZE)
  vein(a+shift*.86+U*.035,b+shift*.86+U*.035,.065,glow)
  var steps:=ceili(length/4.)
  for j in steps:
   var p:=a.lerp(b,(j+.5)/steps)+shift
   rod(p,p-U*3.,.32,.39,stone)
   if j>0 and j<steps-1:
    rod(p,p+U*1.04,.19,.23,BRONZE)
    rod(p-d*length*.5/steps+U*.96,p+d*length*.5/steps+U*.96,.17,.16,gold)
  rod(center+shift,center-U*4.,.48,.54,SLATE)
 for j in ceili(length/2.):
  var p:=a+d*(j*2.+.4)
  rod(p-side*2.2+U*.009,p+side*2.2+U*.009,.079,.022,stone)

func dais(p:Vector3,r:float) -> void:
 tube([p-U*2.6,p-U*.63,p-U*.15],[r*.47,r,r*.95],INK,stone,12)
 block(p-U*.32,Vector3(r*1.6,.64,r*1.6),tile,true)
 arc(p+U*.04,X,Z,r*.73,0.,TAU,.074,BRONZE)
 arc(p+U*.04,X,Z,r*.66,0.,TAU,.05,glow,.69)

# A small enamel identification plate on each approach face. Keep the
# powered cartridge and the large floating glyph unique to the arch itself.
func _plaque(post:Vector3,side:Vector3,id:int) -> void:
 var normal:=side.cross(U)
 var base:=post+U*1.84
 var frame:=Basis(side,U,normal)
 block(base,Vector3(.73,1.03,1.52),BRONZE,false,.15,frame)
 block(base,Vector3(.64,.92,1.57),INK,false,0.,frame)
 for face in [-1.,1.]:
  var c:Vector3=base+normal*(.798*face)
  var last:=c+U*(.216 if id else .3)
  var steps:=12 if id else 4
  for j in steps:
   var t:=TAU*(j+1)/steps
   var q:=c+side*.216*sin(t)+U*(.216 if id else .3)*cos(t)
   rod(last,q,.045,.045,accent,false,.67)
   last=q
  for height in [-.382,.382]:
   var stripe:Vector3=c+U*height
   rod(stripe-side*.143,stripe+side*.143,.023,.028,gold,false,.2)

# Two folded bronze fins with a thin inlaid edge, readable from either
# direction on the bridge. All stations share this one unpowered mesh.
func _focus_pair() -> ArrayMesh:
 for hand in [-1.,1.]:
  var out:Vector3=X*hand
  for wing in [-1.,1.]:
   var tip:Vector3=out*1.37+U*.44*wing
   var heel:Vector3=out*1.47+U*.31*wing
   var seam:=tip.lerp(heel,.5)
   for face in [-1.,1.]:
    var ridge:Vector3=out*1.12+Z*.07*face
    quad(ridge,out*.95,tip,seam,accent,false,.78)
    quad(ridge,seam,heel,out*1.25,BRONZE,false,.12)
 return _take_mesh()

func hardware() -> void:
 var door:=preload("res://scripts/fold_space.gd").APERTURE+Vector3(1.42,2.06,0)
 for j in 4:
  arc(door+X*j*.17,Z,U,2.18-.18*j,.7*j,5.32+.7*j,.11,glow if j%2 else gold,1.35)
 for j in 3:
  var at:=door-X*(1.03+j*.54)-U*1.98
  for side in [-1.,1.]:vein(at-Z*.43*side,at+X*.35,.08,accent)
 for span in m.spans:
  var a:Vector3=span.points[0];var b:Vector3=span.points[-1]
  if span.kind=="bridge":
   if span.a==0:a.z=7.5
   causeway(a,b)
  else:
   hull(a.lerp(b,.5),Vector3(9.,b.y-a.y+7.,9.))
   for j in 3:
    var v:=fan(TAU*j/3.)
    vein(a+v*3.35,b+v*3.35,.09,glow)
    rod(a+v*3.35+U*3.,b+v*3.35-U*3.,.43,.7,BRONZE)
   for t in [.13,.87]:arc(a.lerp(b,t),X,Z,3.45,0.,TAU,.16,gold)
 for i in range(1,m.nodes.size()):
  var n:=m.nodes[i];var p:Vector3=n.p
  dais(p,4.3)
  var d:Vector3=m.nodes[i-1].p.direction_to(p)
  if n.glyph>=0:
   var s:=d.cross(U)
   for signum in [-1.,1.]:
    var pillar:Vector3=p+s*3.14*signum
    tooth(pillar,pillar+U*7.,.82,-s*signum,tile)
    _plaque(pillar-s*signum*.07,s,n.glyph)
   arc(p+U*3.4,s,U,3.1,0.,PI,.43,stone)
   arc(p+U*3.4,s,U,2.64,0.,PI,.081,glow,1.)
   Socket.glyph(self,Socket.center(m,i),s,n.glyph,glow)
  elif m.lifts.has(i):
   for j in 8:
    var v:=fan(TAU*j/8.)
    vein(p+v*1.25+U*.07,p+v*1.84+U*.07,.1,accent)
  else:
   for j in 3:
    arc(p+U*3.+d*j*.33,d.cross(U),U,3.3+j*.14,-1.2,4.33,.21,BRONZE if j==1 else stone)
 Target.attach(m.frame,m.key,m.scan_at)
 tube([m.scan_at-U*1.55,m.scan_at,m.scan_at+U*1.4],[.08,.71,.04],accent,glow,6,1.35)

func wiring() -> void:
 var pair:=_focus_pair()
 for i in m.circuit:
  var n:=m.nodes[i];var p:Vector3=n.p
  var d:Vector3=m.nodes[i-1].p.direction_to(p)
  var s:=d.cross(U)
  arc(p+U*.09,X,Z,2.05,0.,TAU,.1,accent,1.4)
  arc(p+U*3.42,s,U,2.29,-1.29,4.47,.1,accent,1.6)
  var end:Vector3=m.nodes[i+1].p
  for signum in [-1.,1.]:
   var offset:Vector3=s*signum*1.94+U*.06
   vein(p+offset,end+offset,.092,accent)
  m.lights.append(batch(m.frame))
  var focus:=batch(m.frame,pair)
  focus.transform=Transform3D(Basis(s,U,-d),Socket.center(m,i))
  focus.visible=m.focus_lights.size()==m.power
  m.focus_lights.append(focus)
 for id in [m.stops.gate,m.stops.crown]:
  var p:Vector3=m.nodes[id].p
  var d:Vector3=m.nodes[id-1].p.direction_to(p)
  for j in 7:arc(p+U*3.+d*(j*.17),d.cross(U),U,3.05-.15*j,j*.63,j*.63+4.6,.056,glow,1.7)
 m.fold_light=batch(m.frame)
 m.plate=AnimatableBody3D.new()
 m.plate.sync_to_physics=false;m.plate.collision_layer=0;m.plate.collision_mask=0
 m.frame.add_child(m.plate);m.plate.hide()
 tube([-U*.78,-U*.21,Vector3.ZERO],[1.4,2.39,2.28],INK,BRONZE,16)
 block(-U*.18,Vector3(3.4,.34,3.4),tile)
 for j in 5:arc(-U*j*.34,X,Z,2.19-.17*j,0.,TAU,.064,glow,1.6)
 batch(m.plate)

func construct(machine:Machine,parent:Node3D,layer:int) -> Array:
 m=machine;plan=m
 m.frame=Node3D.new();parent.add_child(m.frame);m.frame.position=-U*3.9
 stone=Color("d4b6ae" if m.archive else "dfca9a")
 tile=Color("5e4374" if m.archive else "236175")
 glow=Color("ff87ca" if m.archive else "62fff5")
 gold=Color("c69260");accent=Color("86eaff" if m.archive else "ffcd70")
 mat.shader=preload("res://shaders/city_shard.gdshader")
 mat.set_shader_parameter("eddies",preload("res://scripts/field_noise.gd").texture())
 mat.set_shader_parameter("resonance",glow)
 mat.set_shader_parameter("light_filter",Vector3(.62,.68,.78))
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 if m.archive:
  orbit(109.,Basis(X,1.21)*Basis(U,.38),0)
  orbit(87.,Basis(U,-.54),1)
 else:
  orbit(119.,Basis(U,.38)*Basis(Z,.41),0)
  orbit(103.,Basis(X,.88)*Basis(U,-.94),1)
  orbit(88.,Basis(U,1.14)*Basis(X,-.47),2)
 wiring()
 axis_vault();outer_shell();galleries();hardware();corona()
 m.sync({})
 return [finish_mesh(layer,mat)]
