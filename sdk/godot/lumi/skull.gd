# SPDX-License-Identifier: GPL-3.0-or-later
extends "form.gd"
## A single smooth volume, from chin to the recurved end of the crest.
## Keep unclipped face coordinates on a second parametrisation so eyelids
## and expressions never stretch into the sweep at the back of the skull.
const N:=52
# Forehead YZ, nape YZ, half span across the crest (normalised).
const PROFILE:=[
 [.34,.926,.34,-.957,.912],[.481,.837,.46,-.975,.846],
 [.618,.725,.545,-1.012,.785],[.75,.596,.601,-1.061,.733],
 [.876,.439,.638,-1.127,.694],[.998,.238,.685,-1.193,.664],
 [1.096,.008,.746,-1.254,.616],[1.166,-.235,.81,-1.313,.557],
 [1.218,-.478,.865,-1.376,.495],[1.241,-.713,.903,-1.448,.431],
 [1.236,-.927,.927,-1.528,.36],[1.196,-1.136,.939,-1.61,.292],
 [1.131,-1.334,.927,-1.682,.216],[1.036,-1.524,.89,-1.735,.144],
 [.924,-1.686,.834,-1.764,.072],[.836,-1.765,.811,-1.78,.022],
 [.808,-1.784,.807,-1.785,.001]]
var features:=PackedVector2Array()

func point(at:Vector3,coords:Vector3,tip:float)->void:
 pos.append(at)
 features.append(Vector2(coords.x,coords.y))
 effects.append(Vector2(coords.z,tip))
 normals.append(Vector3.ZERO)

func fill(kind:int,style:int)->ArrayMesh:
 var r:Vector3=[Vector3(.152,.132,.145),Vector3(.133,.131,.129),Vector3(.139,.13,.134)][kind]
 var full:=kind==2
 var bands:=40 if full else 24
 var stop:=PI*.5 if full else asin(.34)
 for j in bands+1:
  var a:=lerpf(-PI*.5,stop,float(j)/bands)
  var y:=sin(a)
  var w:=maxf(.001,cos(a))
  for i in N:
   var az:=TAU*i/N
   var uv:=Vector3(sin(az)*w,y,cos(az)*w)
   var p:=uv
   p.x*=1.-.047*y-.073*y*y
   var jaw:=smoothstep(.19,.856,-y)
   p.x*=1.+.109*jaw
   p.z-=.138*y*y-.071*jaw
   var q:=Vector2(p.x*6.,(p.y+.266)*8.)
   p.z+=.078*exp(-q.length_squared())*smoothstep(.42,.86,p.z)
   point(p*r,uv,0.)
  if j:join(N)
 if not full:
  for j in range(1,PROFILE.size()):
   var k:Array=PROFILE[j]
   var t:=float(j)/(PROFILE.size()-1)
   var bend:=smoothstep(.0,1.,t)
   var depth:float=[1.,.81,1.078][style]
   var high:float=[1.,1.19,.888][style]
   var lean:float=[.719,.36,.97][style]*(-1. if kind==0 else 1.)
   for i in N:
    var az:=TAU*i/N
    var along:=.5+.5*cos(az)
    var x:float=sin(az)*k[4]
    var y:=lerpf(k[2],k[0],along)
    var z:=lerpf(k[3],k[1],along)
    var p:=Vector3(x+lean*bend,y*lerpf(1.,high,bend),z*lerpf(1.,depth,bend))
    if kind==1:
     p.x+=.165*bend
     p.y+=.162*bend-.127*smoothstep(.62,.977,t)
     p.z+=.163*bend
    if style==2:p.y+=.172*sin(PI*t)*sin(az)*sin(az)
    var coord:=Vector3(x,y,cos(az)*k[4])
    point(p*r,coord,t)
   join(N)
 for i in normals.size():
  normals[i]=normals[i].normalized()
 var arrays:=[]
 arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=pos
 arrays[Mesh.ARRAY_NORMAL]=normals
 arrays[Mesh.ARRAY_TEX_UV]=features
 arrays[Mesh.ARRAY_TEX_UV2]=effects
 arrays[Mesh.ARRAY_INDEX]=indices
 var mesh:=ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 return mesh
