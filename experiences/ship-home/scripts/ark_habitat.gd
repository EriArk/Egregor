# SPDX-License-Identifier: GPL-3.0-or-later
extends "relic_masonry.gd"
## Powered nursery, visits to flowering plants, and an optional quiet perch
## for the field scanner. No reference back to the owning formation.
const Ark=preload("res://scripts/ruin_ark.gd")
var habitats:Array[Dictionary]=[]
var mask:=0
var reef:=false
var material:ShaderMaterial
var body:ArrayMesh
var wing:ArrayMesh
var flower:ArrayMesh
var rotor:ArrayMesh
var filament:ArrayMesh

func mesh() -> ArrayMesh:
 pen.set_material(material)
 var out:=pen.commit()
 pen=SurfaceTool.new();pen.begin(Mesh.PRIMITIVE_TRIANGLES);count=0
 return out

func item(parent:Node3D,model:ArrayMesh,at:Vector3) -> MeshInstance3D:
 var child:=MeshInstance3D.new()
 child.mesh=model;child.position=at
 child.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(child)
 return child

func templates() -> void:
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 tube([Z*.74,Z*.26,Vector3.ZERO,-Z*.37,-Z*.6],[.031,.16,.24,.21,.04],tile,gold,8,.48)
 for s in [-1.,1.]:
  var eye:Vector3=X*.14*s-Z*.34
  tube([eye+U*.18,eye+U*.09,eye],[.02,.071,.018],INK,glow,6,.92)
  if reef:
   var tail:Vector3=Z*2.06+X*s*.48
   quad(Z*.25,Z*1.12+X*.31*s,tail,Z*.78+U*.14,gold,false,.42)
  else:
   rod(eye,eye+U*.42+X*.28*s-Z*.34,.032,.027,glow,false,1.1)
 body=mesh()
 var tip:=X*(1.64 if reef else 1.14)-Z*.59
 var aft:=X*.83+Z*(.41 if reef else .92)
 quad(Vector3.ZERO,tip*.53-Z*.26,tip,aft,tile,false,.42)
 quad(aft,tip,tip*.85+Z*.76,Z*.32,gold,false,.59)
 quad(Z*.34,aft,X*.76+Z*1.13,X*.26+Z*.65,glow,false,.47)
 rod(Vector3.ZERO,tip,.052,.047,glow,false,1.15)
 rod(Z*.15,aft,.034,.041,glow,false,.83)
 arc(X*.74-Z*.07,X,Z,.13,0.,TAU,.033,gold,1.04)
 wing=mesh()
 for j in 9:
  var v:=fan(TAU*j/9.);var t:=v.cross(U)
  var end:=v*.79+U*(.63+.27*cos(j*2.8))
  if reef:
   tube([Vector3.ZERO,v*.4+U*.56,end+U*.76],[.1,.18,.058],tile,gold,5,.73)
   tube([end+U*.71,end+U*.84],[.12,.03],glow,glow,5,1.31)
  else:
   quad(Vector3.ZERO,end*.68+t*.39,end,end*.69-t*.36,gold,false,.42)
   rod(U*.03,end+U*.04,.079,.046,glow,false,1.13)
 tube([Vector3.ZERO,U*.47,U*.76],[.13,.24,.01],tile,glow,7,1.4)
 flower=mesh()
 for i in 10:
  var v:=X.rotated(Z,i*PI*.2)
  var tip2:=v.rotated(Z,.36)*3.44
  quad(v*.91,v*2.9,tip2,v.rotated(Z,.68)*1.9,BRONZE)
  rod(v*1.04,tip2,.13,.084,gold,false,1.)
 arc(Vector3.ZERO,X,U,3.65,0.,TAU,.15,stone)
 arc(Vector3.ZERO,X,U,1.12,0.,TAU,.079,glow,1.24)
 rotor=mesh()
 arc(Vector3.ZERO,X,Z,2.62,0.,TAU,.068,gold,1.65)
 for i in 18:
  var p:=fan(i*TAU/18.)*2.61
  rod(p,p+U*(1.3+.97*sin(i*2.12)),.043,.043,glow,false,1.6)
 filament=mesh()

# Trace one of the two real galleries via the exit landing. Pairing an
# activated device with its feeding area must not depend on opening a map.
func conduit(ark:Ark,row:Dictionary) -> MeshInstance3D:
 for edge in ark.spans:
  if edge.kind!="gallery" or edge.b!=row.exit:continue
  var path:PackedVector3Array=edge.points
  if edge.a==row.nest:path.reverse()
  for i in range(1,path.size()):
   var a:=path[i-1];var b:=path[i]
   var u:=Vector3(a.x,0.,a.z-Ark.BASIN.z).normalized()
   var v:=Vector3(b.x,0.,b.z-Ark.BASIN.z).normalized()
   var side:float=-1. if ark.reef else 1.
   var start:=a+u*side*3.44+U*.094
   var end:=b+v*side*3.44+U*.094
   rod(start,end,.131,.087,gold,false,1.25)
   if i%4==2:
    var tip:=end-v*side*.44
    var tail:=tip+end.direction_to(start)*.59
    for signum in [-1.,1.]:rod(tip,tail+v*signum*.24,.081,.055,glow,false,1.36)
   if i%6==2:
    tube([end-U*1.24,end-U*2.68,end-U*4.1],[.083,.36,.03],glow,gold,5,1.28)
 return item(ark.frame,mesh(),Vector3.ZERO)

func build(ark:Ark,mat:ShaderMaterial,accent:Color,nectar:Color,plant:Color) -> void:
 material=mat;reef=ark.reef;glow=accent;gold=nectar;tile=plant;stone=Color("b89a74")
 templates()
 for deck in ark.decks:
  var row:=ark.tier[deck]
  var hub:Vector3=ark.nodes[row.pump].p
  var dir:=ark.outward(row.nest)
  var side:=dir.cross(U)
  var perch:Vector3=ark.nodes[row.nest].p+dir*3.15+U*1.12
  var drive:=item(ark.frame,rotor,hub+ark.outward(row.pump)*5.7+U*5.2)
  drive.basis=Basis(U.cross(ark.outward(row.pump)),U,ark.outward(row.pump))
  var blooms:=[]
  for j in range(-3,4):
   var at:Vector3=perch+side*j*1.44+dir*(1.64 if j!=0 else 0.)
   if j!=0:at.y-=1.04
   var bloom:=item(ark.frame,flower,at)
   blooms.append(bloom)
  var swarm:=[]
  for j in 4:
   var insect:=item(ark.frame,body,perch+U*3.)
   var left:=item(insect,wing,Vector3.ZERO)
   var right:=item(insect,wing,Vector3.ZERO)
   insect.scale=Vector3.ONE*(.65 if j==3 else .36+ark.sample("wing/%d/%d"%[deck,j])*.18)
   Target.attach(insect,ark.key+"-fauna",Vector3.ZERO)
   swarm.append({"node":insect,"left":left,"right":right})
  habitats.append({"rotor":drive,"base":drive.basis,"perch":perch,"out":dir,"side":side,"blooms":blooms,
   "swarm":swarm,"signal":item(ark.frame,filament,hub+U*.09),"conduit":conduit(ark,row),"call":0.,"visits":0,"nectar":PackedFloat32Array([1.,1.,1.,1.,1.,1.,1.])})
 sync(0)

func sync(bits:int) -> void:
 mask=bits
 for i in habitats.size():
  var row:=habitats[i]
  var on:bool=(bits & (1<<i))!=0
  row.signal.visible=on;row.conduit.visible=on
  if not on:
   row.call=0.;row.visits=0;row.rotor.basis=row.base
   row.nectar.fill(1.)
  for bloom in row.blooms:bloom.scale=Vector3.ONE*(1. if on else .24)

func call_to_perch(deck:int) -> void:
 if mask & (1<<deck):habitats[deck].call=15.

func advance(dt:float,time:float,visitor:Vector3) -> void:
 for i in habitats.size():
  var row:=habitats[i]
  var active:bool=(mask & (1<<i))!=0
  row.call=maxf(0.,row.call-dt)
  if active:row.rotor.basis=row.base*Basis(Z,time*.5)
  var distance:=visitor.distance_squared_to(row.perch)
  if distance>75.*75.:
   for actor in row.swarm:actor.node.visible=false
   continue
  var called:bool=active and row.call>0.
  var side:Vector3=row.side;var dir:Vector3=row.out
  var step:=floori(time/4.)
  var index:=posmod(step*3+i,7)
  for j in row.blooms.size():
   if active:row.nectar[j]=minf(1.,row.nectar[j]+dt*.12)
   var boost:float=.35*row.nectar[j]
   row.blooms[j].scale=Vector3.ONE*((.71+boost+.07*sin(time*1.6+j)) if active else .24)
  for j in row.swarm.size():
   var actor:Dictionary=row.swarm[j]
   var animal:Node3D=actor.node
   animal.visible=true
   var phi:float=time*(.66+.07*j)+j*2.24+i
   var target:Vector3=row.perch+dir*(1.49+cos(phi)*2.)+side*sin(phi)*5.+U*(3.8+sin(phi*1.7))
   if j==row.swarm.size()-1 and called:
    target=row.perch+U*((2.06 if reef else 1.53)+.07*sin(phi*4.))
   elif active:
    var bud:int=(index+j*2)%7
    var food:Vector3=row.blooms[bud].position+U*(1.89 if reef else 1.24)
    if row.nectar[bud]>.65:
     target=target.lerp(food,smoothstep(.2,2.57,fmod(time,4.)))
     if animal.position.distance_squared_to(food)<.18:
      row.nectar[bud]=0.;row.visits+=1
   else:target+=U*2.+dir*3.
   var flee:=target-visitor-U
   if flee.length()<2.65 and not called:target+=flee.normalized()*2.9+U
   animal.position=animal.position.lerp(target,1.-exp(-dt*(4.8 if called else 2.2)))
   animal.rotation.y=atan2(dir.x,dir.z)+(.1 if called else sin(phi))*.94
   var flap:=.14+sin(time*(5. if reef else 12.)+i+j)*(.44 if reef else .82)
   actor.left.basis=Basis(Z,flap)
   actor.right.basis=Basis(Z,-flap)*Basis.from_scale(Vector3(-1,1,1))
