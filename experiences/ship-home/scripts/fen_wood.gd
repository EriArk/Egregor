# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Connected crowns for flooded woods. Use the same indexed surface for
## wood, sprays, spore shelves and pods. No new material or random stream.
const U:=Vector3.UP
const ROOT:=Color("302132")
const BED:=Color("193737")
const WET:=Color("315c54")
const SKINS:={
 "willow":["744456","13374a","449e81","9edbad"],
 "bank":["785346","163e41","65994e","ccd675"],
 "dead":["876853","213944","59716a","b6c390"],
 "reed":["986849","204346","86b64c","e2e694"]}
var g
var trunk:Color
var shade:Color
var leaf:Color
var light:Color
var open:bool
var bare:bool
var reed:bool

func _init(writer,kind:String)->void:
 g=writer
 open=kind=="bank" or kind=="reed"
 bare=kind=="dead"
 reed=kind=="reed"
 var dyes:Array=SKINS[kind]
 trunk=Color(dyes[0]);shade=Color(dyes[1]);leaf=Color(dyes[2]);light=Color(dyes[3])

static func ray(t:float)->Vector3:
 return Vector3(cos(t),0.,sin(t))

func _wood(path:Array,radii:Array,a:Color,b:Color,n:int)->void:
 g.sweep(path,radii,a,b,n,0.,0.,false,true)

# Start each rib on the stem instead of a guessed radius. Fewer, broader
# folded fans on the inside. Long pendant leaves only on sunward tips.
func _crown(p:Vector3,axis:Vector3,seed:float,r:float,tier:float,outer:bool)->void:
 var tint:=leaf.lerp(light,.14+.37*tier+.11*sin(seed))
 var turns:=10 if outer else 7
 var angle:=atan2(axis.z,axis.x)
 for k in turns:
  var rise:=(k+.24)/turns
  var facing:=ray(angle+seed*.36+k*2.4)
  var reach:=(facing*(2.83-.94*rise)+axis*.71+U*(3.06*rise-1.+.38*cos(seed+k)))*r
  var across:=(facing.cross(U)*(1.27+.28*sin(k*3.1+seed))+U*.37*sin(k+seed))*r
  var tip:=tint.lerp(light,.42*rise).darkened(.17*(1.-rise))
  g.spray(p,reach,across,U*((.84-.31*rise)*r),facing*.7+U*(.43+rise),shade,tip,.67,false,3.)
 if not outer or bare:return
 var side:=axis.cross(U)
 # One fork carries a sheaf. Its fibre and first drooping spray share a
 # shoulder. Adjacent clumps end at different heights, with open windows.
 for k in (2 if open else 3):
  var theta:=seed+k*2.51
  var dir:=(axis+side*((k-1.)*.96+.32*sin(theta))).normalized()
  var hook:=p+(dir*(1.42+.38*sin(theta))+U*(.51+.46*cos(theta*1.7)))*r
  var length:=(2.79+1.14*sin(theta*.73))*(.62 if open else 1.)*r
  length=minf(length,(hook.y-3.65)*.77)
  var tail:=dir*.48-U*length
  _wood([p,hook,hook+tail*.42+dir*.24],[.09,.051,.008],trunk,shade,3)
  var span:=dir.cross(U)
  for j in (2 if k==1 else 1):
   var drop:=tail*(1.-.32*j)+span*(.46*j+.14*sin(theta))
   var width:=span*((.66+.21*cos(theta)-.13*j)*r)+dir*(.26*sin(theta+j*1.42))
   g.spray(hook,drop,width,dir*.33,dir+U*.22,leaf.darkened(.54),tint,.98,false,3.)

# Small shelf mushrooms on the folds. The lowest lips grow out of the wood.
func _shelf(axis:Vector3,root:Vector3,i:int)->void:
 var side:=axis.cross(U)
 var amber:=bare or open
 for j in 3:
  var turn:=axis+side*(.18*sin(i*2.+j*2.31))
  var size:=.36-.068*j+.048*sin(i+j*3.6)
  var lip:=root+turn*(size*.89+.46)+side*(j-.9)*.24+U*(.21*j+.07*sin(i+j))
  var cap:=lip+turn*(size*.41)+U*(size*.29)
  g.sweep([lip-turn*.27-U*.095,lip,cap,cap-turn*(size*.49)+U*(size*.33)],
   [size*.21,size,size*.86,size*.11],Color("744f6b"),Color("e3a564") if amber else Color("77d8bc"),6,.51)

func grow()->void:
 var lean:=ray(.4 if open else 2.35)
 var side:=lean.cross(U)
 var joints:=[-U*1.8,U*.21,U*1.59+lean*.045,U*3.78+lean*.37-side*.21,
  U*5.61+lean*.21+side*.32,U*7.64+lean*.73+side*.31,U*9.82+lean*1.17-side*.29,
  U*(11.42 if open else 12.37)+lean*1.62+side*.44]
 _wood(joints,[1.03,1.07,.66,.68,.56,.47,.32,.073],ROOT,trunk,10)
 for i in 6:
  var d:=ray(i*2.4+.57)
  var tangent:=d.cross(U)
  var heel:=d*(1.39+.38*cos(i*2.26))
  var root:=heel*1.54+tangent*.36
  _wood([joints[2],d*.56+U*.78,heel+U*.41,root+U*.07,root+d*.69-U*.78],
   [.29,.47,.32,.17,.024],trunk,ROOT,5)
  if not reed and (i==0 or i==3 or (bare and i==5)):
   _shelf(d,Vector3(joints[1]).lerp(joints[2],.39+.26*cos(i)),i)
 var arms:=5 if bare else 6
 for i in arms:
  var tier:=float(i)/float(arms-1)
  var seat:=3.21+2.92*tier
  var start:=Vector3(joints[int(seat)]).lerp(joints[int(seat)+1],fposmod(seat,1.))
  var d:=ray(2.34*i+(.57 if open else .13))
  var tangent:=d.cross(U)
  var reach:=(5.1+.67*sin(i*2.63)+(.46 if open else 0.))*(1.-.32*tier*tier)
  var h:=2.36+1.07*cos(i*1.38)+(.84 if open else .21)
  var crook:=start+d*(reach*.35)+U*(.49+.51*sin(i+1.3))+tangent*.31
  var fork:=start+d*(reach*.72)+U*(h*.66)-tangent*.29
  var tip:=start+d*reach+U*h+tangent*.39
  _wood([start,crook,fork,tip,tip+d*.88+U*.89],[.43-.21*tier,.315-.11*tier,.2,.115,.014],ROOT,trunk,6)
  var handed:=1. if i%2==0 else -1.
  var spur:=fork+tangent*handed*1.62+U*(1.41+.51*cos(i))
  _wood([crook,fork+tangent*handed*.69,spur,spur-d*.3+U*.82],[.24,.14,.066,.008],trunk,WET,4)
  var twig:=crook+U*(1.36+tier)-tangent*handed
  _wood([crook,twig,twig+d*.69+U*.81],[.17,.085,.006],trunk,WET,4)
  if bare and i%2==0:continue
  _crown(tip,d,i*1.73,1.04+.13*sin(i*3.74),tier,true)
  if not bare:_crown(spur,tangent*handed,i*2.81,.77+.12*sin(i),tier,false)
  if not bare and not reed and i%3==0:
   var knot:=fork-U*(1.73+.63*cos(i))+d*.104
   g.sweep([fork,knot,knot-U*.27,knot-U*.52],[.047,.024,.113,.008],ROOT,Color("e5a7ff"),5,1.16,.39)
 _crown(joints.back(),lean,3.8,1.07,1.,false)

# The same 3–6 m arms and rising leader as the nearby canopy. Depth and
# asymmetry at a distance with a few folded lobes instead of a solid cone.
func skyline(horizon:bool)->void:
 _wood([-U,U*6.+ray(1.)*.36,U*11.],[.91,.57,.14],ROOT,trunk,3 if horizon else 4)
 var arms:=3 if horizon else 5
 for i in arms:
  var level:=float(i)/(arms-1.)
  var d:=ray(i*2.34+(.57 if open else .13))
  var across:=d.cross(U)
  var p:=U*(5.83+4.8*level)+d*(.57 if horizon else 1.29)
  var tip:=leaf.lerp(light,.19+.41*level)
  var width:=(3.74 if horizon else 3.13)*(1.-.17*level)
  var reach:=d*(6.46-level*1.63)+U*(2.1+level*.83)
  var spread:=across*width+U*(.69*sin(i*2.7))
  g.spray(p,reach,spread,U*1.31,d*.39+U,shade,tip,.24,false,5.)
  if not horizon or i==2:
   g.spray(p,reach*.74+U*2.7,spread+U*.61,d*.77,d+U*.35,shade,tip,.24,false,5.)
  if not horizon:
   g.spray(p+reach*.61+U*.96,d*1.24-U*(2.7+cos(i)),across*1.56,d*.71,d,shade,leaf,.24,false,5.)

func bed()->void:
 # Fern fans follow water; on higher banks folded blades shelter seed heads.
 for i in 3:
  var d:=ray(i*2.4)
  var p:=d*(.58+.32*cos(3.1*i))-U*.071
  var size:=(.77+.23*cos(i*4.3))*(.83 if open else 1.)
  for j in 7:
   var dir:=ray(j*2.4+i)
   var axis:=(dir*(.84-.062*j)+U*(.21+.113*j))*size
   var width:=dir.cross(U)*(.24 if open else .36)*size+U*(.11*sin(1.4*j))
   g.spray(p,axis,width,U*.19,dir+U*.66,BED,leaf.lerp(light,j*.077),.31,false,3.)
  if i==1:continue
  var high:=p+d*.19+U*(.67-.21*i)
  g.sweep([p-U*.21,p+U*.39,high],[.038,.027,.016],ROOT,WET,3)
  g.sweep([high-U*.066,high,high+U*.17],[.031,.108,.012],WET,Color("d7af6a") if open else Color("91dab7"),4,.54)
