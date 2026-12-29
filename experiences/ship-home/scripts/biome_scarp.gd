# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A rib cropping through a steep hillside. Up the bank is local +Z.
## The apron of each bed widens as it descends. Where the wind and
## runoff split the outer ledge, a lower tongue carries on downhill.
##
## Profiles are (height, breadth, horizontal slip, uphill retreat).
## Use the same long joints at both ranges. No separate mesh per tier.
const BACK := [
 Vector2(-.641,-.004),Vector2(-.525,-.21),Vector2(-.301,-.259),
 Vector2(-.235,-.172),Vector2(.041,-.246),Vector2(.293,-.149),
 Vector2(.324,.076),Vector2(.25,.244),Vector2(-.149,.347),Vector2(-.571,.274)]
const WALL := [
 Vector4(-.612,1.,0.,0.), Vector4(-.292,.982,-.006,.01),
 Vector4(-.123,.893,-.031,.046), Vector4(-.082,.935,-.048,.021),
 Vector4(.081,.91,-.056,.039), Vector4(.146,.899,-.059,.048),
 Vector4(.213,.729,-.047,.066), Vector4(.27,.777,-.077,.047),
 Vector4(.382,.622,-.093,.091)]
const WING := [
 Vector2(.077,-.214),Vector2(.196,-.292),Vector2(.542,-.241),
 Vector2(.697,-.113),Vector2(.649,.131),Vector2(.369,.282),
 Vector2(.147,.213),Vector2(.042,.012)]
const LEDGE := [
 Vector4(-.528,1.,0.,0.),Vector4(-.18,.919,.015,.012),
 Vector4(-.105,.972,-.024,-.016),Vector4(.019,.839,-.024,.022),
 Vector4(.063,.801,-.027,.02),Vector4(.117,.685,-.031,.015),
 Vector4(.223,.538,-.053,.032)]
const ROOT := [
 Vector2(-.472,-.279),Vector2(-.394,-.424),Vector2(-.072,-.524),
 Vector2(.159,-.449),Vector2(.211,-.211),Vector2(.041,-.133),Vector2(-.309,-.094)]
const FOOT := [
 Vector4(-.546,1.,0.,0.),Vector4(-.226,.954,-.007,.019),
 Vector4(-.167,.872,-.014,.041),Vector4(-.119,.902,-.033,.025),
 Vector4(-.033,.848,-.073,.043),Vector4(.071,.613,-.097,.071)]

# The damp fracture retreats into the bank all the way to the top.
# On the dry form it ends under a lip and forks along a weaker bed.
static func _slab(rock, polygon:Array, center:Vector2, beds:Array, pitch:Vector2, kept:Array, steps:Array, arm:int)->void:
 var prior:=PackedVector3Array()
 var cut:bool=rock.worn
 for i in beds.size():
  if rock.simple and not steps.has(i):continue
  var t:=float(i)/(beds.size()-1)
  var crown:=i==beds.size()-1
  var profile:Vector4=beds[i]
  var row:=PackedVector3Array()
  var base:=Vector2(profile.z,profile.w)
  var slip:=Vector2(.096,.043) if arm==0 else Vector2(.042,-.015)
  if cut:base+=t*slip
  var tilt:=pitch+(Vector2(.184,-.137) if cut else Vector2.ZERO)
  var high:=profile.x
  if cut:high+=t*(-.12 if arm==0 else (.115 if arm==1 else -.039))
  for j in polygon.size():
   if rock.simple and not kept.has(j):continue
   var p:Vector2=polygon[j]
   var outcrop:=smoothstep(.025,.21,center.y-p.y)
   var split:=smoothstep(-.29,-.04,p.x-center.x)
   var offset:=p-center
   var run:=profile.y
   if i:
    run+=.051*(split-.42)*outcrop*sin(5.46*t+arm)
    # The low toe runs along, then bites into, the main bed.
    if arm==2:run-=.153*t*(1.-split)
    elif cut:run-=.139*t*outcrop
   var xz:=center+offset*run+base
   var y:=high+tilt.dot(xz-center)
   if not i:
    # Cut each solid on a plane plunging into the bank. Never close
    # its underside on a visible flat plate halfway down the cliff.
    y=profile.x+1.21*xz.y
   else:
    # Only the seaward face follows the fall of the toe. Lifting
    # the back with it would turn the worn second ledge inside out.
    if i==1:y=maxf(y+.394*minf(xz.y-center.y,0.),float(beds[0].x)+1.21*xz.y+.046)
    if not crown:
     var wave:=sin(1.28*j+1.71*arm)
     y+=.033*wave*(1.-absf(t*2.-1.))+.041*outcrop*(split-.44)
    elif outcrop>.05:
     y-=.057*outcrop*(.86+.39*cos(4.1*j))
   row.append(Vector3(xz.x,y,xz.y))
  if i:
   var inset:=clampf((beds[i-1].y-profile.y)*1.35,-.26,.22)
   rock._seam(prior,row,.78-inset)
  else:
   var heel:=Vector3(center.x,profile.x+1.21*center.y,center.y)
   rock._cap(row,heel,false)
   rock.toes.append_array(row)
   rock.toes.append(heel)
  if crown:
   var cap:=center+base
   var tip:=Vector3(cap.x,high+tilt.dot(base)+.022,cap.y)
   for j in row.size():
    rock._facet(row[j],row[(j+1)%row.size()],tip,Color(.93,.15,0.),Vector3(.0,1.,.5))
  prior=row


static func build(rock)->void:
 _slab(rock,BACK,Vector2(-.152,.034),WALL,Vector2(-.193,.182),[0,2,4,5,7,8],[0,2,4,8],0)
 _slab(rock,WING,Vector2(.337,.024),LEDGE,Vector2(-.116,.357),[1,3,4,5,7],[0,2,6],1)
 _slab(rock,ROOT,Vector2(-.134,-.294),FOOT,Vector2(.182,.383),[0,2,3,4,6],[0,1,3,5],2)
