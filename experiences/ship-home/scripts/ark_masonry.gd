# SPDX-License-Identifier: GPL-3.0-or-later
extends "relic_mesh.gd"
## Flight silhouette and walkable masonry share a single sampled plan.
const Ark=preload("res://scripts/ruin_ark.gd")
const O:=Ark.BASIN
var ark:Ark
var moss:Color

func canopy(p:Vector3,dir:Vector3,scale:float) -> void:
 for i in 7:
  var shoot:=dir.rotated(U,TAU*i/7.)
  var tip:=p+(shoot*(.64+.23*cos(i*2.4))+U*(.63+.31*sin(i*1.83)))*scale
  var elbow:=p.lerp(tip,.48)+U*scale*.29
  tube([p,elbow,tip],[scale*.085,scale*.049,.012],moss,glow,5,.31)
  var side:=shoot.cross(U)
  for signum in [-1.,1.]:
   var root:=p.lerp(elbow,.83)
   var end:Vector3=tip+side*signum*scale*.21
   var leaf:Vector3=root.lerp(end,.49)+side*signum*scale*.16
   var ridge:Vector3=root.lerp(end,.45)+U*scale*.08
   quad(root,leaf,end,ridge,moss.lerp(glow,.16),false,.12)
   quad(root,ridge,end,root.lerp(end,.46)-side*signum*scale*.088,moss,false,.1)

func buttress(p:Vector3,v:Vector3,height:float,i:int) -> void:
 var t:=v.cross(U)
 var foot:=p-U*(49.+15.*cos(i*2.63))
 var head:=p+U*height
 var fin:=head-v*15.+t*(10.+7.*sin(i*.74))+U*16.
 var heel:=p+v*5.
 tube([foot,p-U*21.,heel,head,fin],[.25,5.,7.3,4.4,.06],INK,stone,7)
 tube([foot,p-U*21.-v*5.,heel-v*7.,head-v*4.,fin],[.13,.82,1.4,.97,.09],BRONZE,gold,6)
 vein(heel-v*8.2,head-v*4.93,.28,glow)
 if i%3:
  var peer:=head-t*8.-U*7.
  tube([heel,peer,peer+U*13.+v*2.],[3.1,2.33,.11],INK,stone,6)
  arc(peer,t,U,4.6,-.12,PI+.12,.58,gold)
 if i%2:
  for j in 3:
   var root:=heel+t*(j-1)*3.
   var tip:=root-U*(29.+j*8.)+v*(7.+j)
   tube([root,root-U*12.+v*8.,tip],[.44,.39,.035],moss,glow,5,.36)
 hull((foot+head)*.5,Vector3(19.,height+86.,19.))

func hanging_garden(base:Vector3,dir:Vector3,radius:float) -> void:
 # Lopsided crowns and trailing roots follow the broken masonry.
 var tip:=base+dir*radius*.41+U*radius*.62
 tube([base-U*6.,base,tip],[radius*.34,radius*.19,radius*.095],INK,moss,8)
 for i in 9:
  var v:=fan(i*TAU/9.)
  var end:=tip+v*radius*(.65+.27*sin(i*1.77))+U*radius*.27*sin(i*.83)
  tube([tip-U*3.,tip.lerp(end,.5)+U*3.,end],[2.42,1.51,.42],tile,moss,5)
  var scale:=radius*(.26+.14*sin(i*2.16))
  var tint:=moss.lerp(glow,.16+.16*sin(i*3.64))
  tube([end-U*scale*.47,end,end+U*scale*.64],[scale*.26,scale*1.26,scale*.38],moss,tint,8,.18)
  for j in 3:
   var start:=end+v.rotated(U,j*1.97)*scale*.58
   var below:=start-U*radius*(.65+.29*sin(i*.91+j*2.6))
   tube([start,start.lerp(below,.48)+dir*1.73,below],[.48,.29,.075],moss,glow,5,.38)
   if j==1:tube([below+U*.91,below,below-U*1.85],[.06,.52,.02],gold,accent,5,1.15)
 hull(tip,Vector3(2.34*radius,radius*1.41,2.34*radius))

func basilica(tall:float) -> void:
 # Flying ribs with missing keystones and a pierced clerestory.
 var cap:=O+U*(tall+96.)
 for i in 12:
  var phi:float=i*TAU/12.
  var v:=fan(phi);var t:=v.cross(U)
  var base:=O+v*109.+U*(tall+2.)
  var knee:=O+v*81.+U*(tall+49.)
  var high:=cap+v*29.
  var last:Vector3=high if i%4 else knee.lerp(high,.38)
  tube([base-U*42.,base,knee,last],[.8,3.85,2.83,1.16],SLATE,stone,7)
  tube([base-v*4.,knee-v*4.,last-U*2.],[.54,.36,.24],glow,gold,6,.78)
  var apex:=knee+U*(23.+16.*cos(3.*phi))
  tube([knee-U*23.,knee,apex],[.34,4.96,.04],stone,glow,7,.44)
  if i%3==0:
   var rose:=base+U*14.+v*2.
   for r in [8.,14.,16.]:
    arc(rose,t,U,r,0.,TAU,.98,BRONZE)
    arc(rose,t,U,r-.92,0.,TAU,.24,glow,.94)
   for j in 8:
    var arm:=t.rotated(v,TAU*j/8.)
    arc(rose+arm*10.6,t,U,3.3,0.,TAU,.51,stone)
    rod(rose,rose+arm*7.7,.75,.68,gold,false,.66)
  hull(base+U*8.,Vector3(35.,95.,35.))
  hull(knee+U*9.,Vector3(42.,66.,42.))
 for i in 4:
  arc(cap+U*5.*i,X,Z,30.-i*3.,.42*i,5.69+.42*i,1.49,stone if i%2 else gold,.46)
 tube([cap-U*42.,cap+U*4.,cap+U*57.],[.74,10.,.02],stone,glow,8,.63)
 hull(cap,Vector3(103.,128.,103.))

func skyline(budget:ShipInterior) -> void:
 var tall:float=ark.tier.back().y
 var count_piers:=18 if ark.reef else 14
 if ark.reef:basilica(tall)
 for i in count_piers:
  if budget and budget.build_slice_due():await budget.yield_build(ark.frame.get_tree())
  var a:=TAU*i/count_piers
  var v:=fan(a)
  var entrance:bool=v.z<-.89 and absf(v.x)<.29
  var r:=108.+13.*ark.sample("spire/"+str(i))
  var p:=O+v*r
  var height:=tall*(.72+.38*sin(a*3.))+23.+ark.sample("spire-height/"+str(i))*31.
  if not entrance:
   if not ark.reef:height*=.57
   buttress(p,v,height,i)
   if not ark.reef and i%3!=1:hanging_garden(p+U*height,v,16.+7.*sin(i*1.43))
  # A broken perimeter, leaving the axial approach above the dock clear.
  var next:=O+fan(a+TAU/count_piers)*r
  var midpoint:=p.lerp(next,.5)
  var side:=p.direction_to(next)
  var half:=p.distance_to(next)*.5
  for k in 2:
   if absf(midpoint.x)<29. and midpoint.z<80.:continue
   if ark.sample("arch/%d/%d"%[i,k])<.23:continue
   var apex:=midpoint+U*(k*tall*.58+2.)
   var span:=PI if ark.sample("break/%d/%d"%[i,k])>.28 else 1.98
   arc(apex,side,U,half,0.,span,2.47,stone)
   arc(apex,side,U,half-2.,0.,span,.44,BRONZE)
   rod(apex+side*half-U*5.,apex-side*half-U*5.,3.2,1.4,tile)
   for j in 6:
    var ledge:=apex+side*(float(j)-2.5)*half*.33
    rod(ledge-U*5.,ledge-U*(6.+6.*ark.sample("drip/%d/%d"%[i,j])),.24,.24,moss)
  if ark.reef and i%2==0 and not entrance:
   var stem:=p+U*height*.59
   tube([stem,stem+v*8.+U*23.,stem+v*22.+U*49.],[4.2,3.5,.08],tile,glow,6,.32)

 # A hollow ribbed heart, visible from all balconies.
 var top:=O+U*(tall+48.)
 for j in 13:
  var v:=fan(TAU*j/13.)
  var a:=O+v*17.-U*54.
  var b:=O+v.rotated(U,.35)*31.+U*4.
  var c:=top+v.rotated(U,1.68)*32.-U*28.
  var tip:=top+v.rotated(U,2.13)*(16. if ark.reef else 28.)+U*(12.+sin(j*2.)*7.)
  tube([a,b,c,tip],[.23,3.4,2.67,.13],tile,stone,7)
  vein(b+v*3.,c+v.rotated(U,1.38)*2.62,.25,glow)
  if ark.reef:
   rod(c,c+v.rotated(U,1.48)*7.+U*19.,1.69,2.2,gold)
  else:
   if j%2:
    var root:=tip+v*(17.+9.*cos(j*.87))+U*(11.+8.*sin(j*.79))
    tube([c,tip,root],[3.6,3.24,1.71],INK,moss,6)
    hanging_garden(root,v,23.+7.*sin(j*.78))
 for i in 7:
  var at:=O+U*(-27.+(tall+46.)*i/6.)
  var r:=13.+8.*sin(i*.54)
  arc(at,X,Z,r,0.,TAU,.99,BRONZE)
  arc(at+U*1.48,X,Z,r-.6,0.,TAU,.21,glow,.92)
 tube([O-U*73.,O+U*10.,top-U*39.,top+U*18.],[.19,10.,6.,.24],tile,glow,9,.41)
 hull(O+U*tall*.5,Vector3(74.,tall+162.,74.))

func walk_strip(edge:Dictionary) -> void:
 var path:PackedVector3Array=edge.points
 var pier:bool=edge.kind=="pier"
 var lateral:=X if pier else (path[0]-O-U*path[0].y).normalized()
 var width:=3.05 if pier else 3.94
 for i in range(1,path.size()):
  var a:=path[i-1];var b:=path[i]
  var radial:=X if pier else (b-O-U*b.y).normalized()
  quad(a-lateral*width,a+lateral*width,b+radial*width,b-radial*width,tile if i%7 else SLATE,true)
  for s in [1.,-1.]:
   var x:Vector3=a+lateral*width*s;var y:Vector3=b+radial*width*s
   quad(x,y,y-U*1.3,x-U*1.3,INK)
   rod(x+U*.035,y+U*.035,.28,.092,BRONZE)
   if i>4 and i<path.size()-4:
    rod(x+U*.84,y+U*.84,.12,.11,stone)
    if i%2==0:rod(x-U*.2,x+U*.82,.16,.14,gold)
    if s<0:vein(x+U*.9,y+U*.9,.055,glow)
  if i%5==0:
   rod(b-radial*width,b+radial*width,.075,.054,gold)
   tube([b-U*.47,b-U*3.8,b-U*9.6],[3.93,2.4,.1],tile,BRONZE,6)
   if not pier and i>7 and i<path.size()-7:
    canopy(b+radial*3.62,radial,1.58)
  if not pier and i%12==6:
   var side:=radial.cross(U)
   var crown:=b+U*4.72
   for s in [-1.,1.]:
    var foot:Vector3=b+radial*s*4.2
    tooth(foot-U*1.1,foot+U*5.7,.52,side*.47,stone)
   arc(crown,radial,U,4.28,-.16,PI+.16,.68,stone)
   arc(crown,radial,U,3.81,0.,PI,.095,glow,1.12)
   if i%24==6:
    for j in 5:
     var angle:=.69+j*.41
     var peg:=crown+(radial*cos(angle)+U*sin(angle))*3.77
     rod(peg,peg-U*(1.1+sin(j*1.74)*.73),.087,.087,gold)
  if i%4==0:
   var middle:=path[i-4].lerp(b,.5)
   hull(middle+U*(2.8 if not pier else -.6),Vector3(17.,17. if not pier else 2.,17.))
  lateral=radial

func chapel(id:int) -> void:
 var p:Vector3=ark.nodes[id].p
 var dir:=ark.outward(id);var side:=dir.cross(U)
 var pump:bool=ark.nodes[id].glyph==0
 for j in 9:
  var v:=dir.rotated(U,-1.13+j*.283)
  var base:=p+v*7.3
  var capital:=base+U*(6.34+cos((j-4)*.35)*2.2)
  tube([base-U*2.,base,capital,capital-v*1.9+U*3.1],[.5,.79,.43,.09],tile,stone,6)
  if j%2==0:
   arc(p+U*2.1+dir*(j*.42),side,U,6.48+j*.14,.29,2.84,.21,BRONZE)
   vein(base+U*.7,capital,.14,glow)
  if not pump:canopy(base,v,2.+sin(j*.93))
 for j in [-1.,1.]:
  var end:Vector3=p+side*j*4.86
  arc(end+U*1.8,dir,U,6.2,0.,PI,.55,stone)
  rod(end+dir*6.2,end+dir*6.2+U*2.,.57,.6,gold)
 var focus:=p+dir*3.15
 tube([focus-U*.24,focus+U*.73,focus+U*1.06],[1.1,.53,.91],tile,gold,8)
 if pump:
  Socket.glyph(self,focus+U*1.86,side,0,accent)
 else:
  arc(focus+U*1.12,X,Z,.88,0.,TAU,.146,glow,.69)
  Target.attach(ark.frame,ark.key+"-flora",focus+U*1.46)
 hull(p+U*5.,Vector3(17.,16.,17.))

func make(model:Ark,parent:Node3D,layer:int,budget:ShipInterior=null) -> Array:
 ark=model;m=model;plan=model
 model.frame=Node3D.new();parent.add_child(model.frame);model.frame.position=-U*3.9
 tile=Color("254059" if ark.reef else "245356")
 stone=Color("a59abe" if ark.reef else "bb986a")
 moss=Color("6c5ca6" if ark.reef else "489557")
 glow=Color("81eafa" if ark.reef else "a3ffd1")
 accent=Color("ff98bf" if ark.reef else "ffdc72");gold=Color("e5ba73")
 mat.shader=preload("res://shaders/city_shard.gdshader")
 mat.set_shader_parameter("eddies",preload("res://scripts/field_noise.gd").texture())
 mat.set_shader_parameter("resonance",glow)
 mat.set_shader_parameter("light_filter",Vector3(.68,.7,.78))
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 await skyline(budget)
 for edge in ark.spans:
  if budget and budget.build_slice_due():await budget.yield_build(parent.get_tree())
  if edge.kind!="lift":walk_strip(edge)
 for id in range(1,ark.nodes.size()):
  if budget and budget.build_slice_due():await budget.yield_build(parent.get_tree())
  var n:=ark.nodes[id]
  dais(n.p,8. if n.glyph>=0 else 5.74)
  if n.glyph>=0:chapel(id)
  if ark.lifts.has(id):
   Socket.glyph(self,n.p+ark.outward(id)*3.7+U*1.83,ark.outward(id).cross(U),1,glow)
   for j in 3:arc(n.p+U*.076,X,Z,1.47+j*.26,0.,TAU,.074,accent,1.)
   if ark.lifts[id]>id:
    var q:Vector3=ark.nodes[ark.lifts[id]].p
    for s in [-1.,1.]:
     var shift:Vector3=ark.outward(id)*3.58*s
     rod(n.p+shift,q+shift,.54,.58,stone)
     vein(n.p+shift*.89,q+shift*.89,.1,glow)
  if n.kind in ["gate","crown"]:
   for j in 3:arc(n.p+U*2.1+Z*.37*j,X,U,3.04+j*.24,0.,PI*1.79,.32,stone)
 tube([ark.scan_at-U*1.3,ark.scan_at,ark.scan_at+U],[.23,.58,.02],gold,glow,6,.88)
 Target.attach(ark.frame,ark.key,ark.scan_at)
 if budget and budget.build_slice_due():await budget.yield_build(parent.get_tree())
 var main:=finish_mesh(layer,mat)
 pen=SurfaceTool.new();pen.begin(Mesh.PRIMITIVE_TRIANGLES);count=0
 for id in [ark.stops.crown,ark.stops.gate]:
  for i in 5:arc(ark.nodes[id].p+U*2.1+Z*.21*i,X,U,2.48-.17*i,.7*i,.7*i+5.6,.088,glow,1.7)
 ark.beacon=batch(ark.frame)
 ark.plate=AnimatableBody3D.new()
 ark.plate.sync_to_physics=false;ark.plate.collision_layer=0;ark.plate.collision_mask=0
 ark.frame.add_child(ark.plate);ark.plate.hide()
 tube([-U*.85,-U*.22,Vector3.ZERO],[1.36,2.5,2.36],INK,gold,12)
 block(-U*.18,Vector3(3.43,.36,3.43),tile)
 for i in 3:arc(-U*i*.27,X,Z,2.31-.1*i,0.,TAU,.08,glow,1.)
 batch(ark.plate)
 ark.biology=load("res://scripts/ark_habitat.gd").new()
 ark.biology.build(ark,mat,glow,accent,moss)
 ark.sync({})
 return [main]
