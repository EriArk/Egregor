# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Bind space is shared by all four arms. +X faces the suction cups and
## +Z points towards the terminal contact. The whole skin is one surface.
const Cast=preload("res://scripts/companion_cast.gd")
const ARMS:=4
const LINKS:=18
const JOINTS:=LINKS+1
const PITCH:=.125
const TIP_RADIUS:=.073
# Alpha stores metalness. Soft graphite, warm silicone and turned brass
# share a draw without blending or another texture lookup.
const FOLD:=Color("110f1719")
const RUBBER:=Color("35343a32")
const CROWN:=Color("49454d47")
const GASKET:=Color("16172210")
const CUFF:=Color("da8740b6")
const GOLD:=Color("ffcd8ba3")
const BRONZE:=Color("894525a3")
const BEIGE:=Color("c68e6010")
const IVORY:=Color("ffecd114")
const WELL:=Color("753c2233")
const COAT:="""
shader_type spatial;
render_mode specular_schlick_ggx;
void vertex(){
 if (!OUTPUT_IS_SRGB) {
  COLOR.rgb *= COLOR.rgb;
 }
}
void fragment(){
 float edge=1.0-clamp(dot(NORMAL,VIEW),0.,1.);
 vec3 refl=reflect(-VIEW,NORMAL);
 float panel=max(1.-abs(refl.y-.21*refl.x-.49)*4.,0.);
 vec3 rim=mix(vec3(.16,.45,.57),vec3(1.,.57,.26),smoothstep(-.1,.2,refl.x));
 ALBEDO=COLOR.rgb;
 METALLIC=COLOR.a;
 ROUGHNESS=.477-.284*COLOR.a;
 // The same cool skylight and warm instrument strip as the ceramic.
 // Keep the dark elastomer distinct against the lower deck in shadow.
 EMISSION=rim*edge*edge*(.057+.078*COLOR.a)
     +vec3(.031,.034,.044)*panel*panel*(.35+edge)
     +COLOR.rgb*vec3(.063,.046,.032);
}
"""

static func radius(k:float)->float:
 var q:=clampf(k/LINKS,0.,1.)
 return maxf(TIP_RADIUS,.22-.069*q-.091*q*q*q)

# The dark inner well closes in a flat disc, with no pinhole at its centre.
static func _close(tube,sides:int):
 var start:int=tube.points.size()-sides
 for j in range(1,sides-1):
  tube.indices.append(start)
  tube.indices.append(start+j+1)
  tube.indices.append(start+j)

static func _ring(rows:Array,arm:int,k:float,r:float,colour:Color):
 var base:=floori(k)
 rows.append([0,0,k*PITCH,r,r,colour,arm*JOINTS+base,k-base])

# A flexible cup has a tapering skirt, a raised lip and a deep socket.
# Blend its two ends like the underlying sleeve, so the cups stay embedded
# in an outside bend and don't stack up on the inside of a tight joint.
static func _cup(tube,arm:int,k:float):
 var size:=radius(k)
 var r:=minf(TIP_RADIUS,size*.50)
 var rows:=[]
 for cut in [[-.33,1.12,GASKET],[.022,1.034,BRONZE],[.089,.887,BEIGE],
     [.275,.965,IVORY],[.476,.80,IVORY],[.472,.475,IVORY],[.362,.42,WELL],
     [.098,.26,GASKET]]:
  var x:float=size+cut[0]*r
  var width:float=r*cut[1]
  rows.append([x,0.,k*PITCH,width*.845,width,cut[2],0])
 var start:int=tube.points.size()
 tube.loft(rows,IVORY,14,Vector3.RIGHT,0)
 _close(tube,14)
 for j in range(start,tube.points.size()):
  var index:float=tube.points[j].z/PITCH
  var joint:=floori(index)
  tube.joints[j*4]=arm*JOINTS+joint
  tube.joints[j*4+1]=arm*JOINTS+joint+1
  tube.weights[j*4]=1.-(index-joint)
  tube.weights[j*4+1]=index-joint

# Countersunk pins in the two load-bearing rings catch the rim light.
static func _lock(tube,arm:int,k:int):
 for i in 8:
  var side:=Vector3.RIGHT.rotated(Vector3.BACK,i*TAU/8.)
  var rows:=[]
  for rim in [[1.006,.012,BRONZE],[1.058,.01,CUFF],[1.051,.006,WELL]]:
   var p:=side*radius(k)*float(rim[0])
   rows.append([p.x,p.y,k*PITCH,rim[1],rim[1],rim[2],arm*JOINTS+k])
  tube.loft(rows,BRONZE,6,side,arm*JOINTS+k)
  _close(tube,6)

static func _arm(tube,arm:int):
 var rows:=[]
 _ring(rows,arm,.0,.213,FOLD)
 _ring(rows,arm,.28,.219,RUBBER)
 for j in range(1,17):
  var k:=float(j)
  if j==6 or (j==2 and arm<2):
   for cut in [[-.413,.995,GASKET],[-.387,1.027,BRONZE],[-.332,1.042,GOLD],
       [-.288,1.042,CUFF],[.0,1.042,CUFF],[.105,1.042,CUFF],[.206,1.042,GOLD],
       [.242,1.022,BRONZE],[.266,.982,GASKET],[.508,1.,RUBBER]]:
    _ring(rows,arm,k+cut[0],radius(k+cut[0])*cut[1],cut[2])
  elif j<6 and j%2==1:
   _ring(rows,arm,k,radius(k),RUBBER)
  else:
   _ring(rows,arm,k-.121,radius(k-.121),RUBBER)
   _ring(rows,arm,k-.048,radius(k-.048),CROWN)
   _ring(rows,arm,k,radius(k)*.969,FOLD)
   _ring(rows,arm,k+.068,radius(k+.068)*.997,RUBBER)
   _ring(rows,arm,k+.384,radius(k+.384),RUBBER)
 # A sprung end ferrule and an axial gripping pad. The outer lip is
 # coplanar with the last joint. Do not extend the skin past the IK goal.
 for cut in [[16.78,.077,FOLD],[16.9,.081,BRONZE],[16.97,.083,GOLD],
    [17.20,.08,CUFF],[17.278,.078,BRONZE],[17.31,.071,FOLD],
    [17.53,.056,GASKET],[17.615,.051,BEIGE]]:
  _ring(rows,arm,cut[0],cut[1],cut[2])
 for cut in [[17.793,.069,IVORY],[17.924,TIP_RADIUS,IVORY],[18.,TIP_RADIUS,IVORY],
   [18.,.042,IVORY],[17.904,.035,WELL],[17.767,.03,FOLD],[17.75,.023,GASKET]]:
  rows.append([0,0,cut[0]*PITCH,cut[1],cut[1],cut[2],arm*JOINTS+LINKS])
 tube.loft(rows,RUBBER,16,Vector3.BACK,arm*JOINTS)
 _close(tube,16)
 _lock(tube,arm,6)
 if arm<2:_lock(tube,arm,2)
 for j in 9:_cup(tube,arm,7.24+j*1.074)

static func build(parent:Skeleton3D,seal:Material):
 var tube:=Cast.new()
 var binding:=Skin.new()
 for arm in ARMS:
  for j in JOINTS:
   var bone:=arm*JOINTS+j
   parent.add_bone("coil_%d_%d"%[arm,j])
   binding.add_bind(bone,Transform3D.IDENTITY)
  _arm(tube,arm)
 var finish:=ShaderMaterial.new()
 finish.shader=Shader.new()
 finish.shader.code=COAT
 finish.render_priority=seal.render_priority
 var cloth:=tube.draw_on(parent,"FourReach",finish)
 cloth.skin=binding
 cloth.skeleton=NodePath("..")
 cloth.custom_aabb=AABB(Vector3(-3.8,-1.2,-3.85),Vector3(7.6,6.6,7.7))
