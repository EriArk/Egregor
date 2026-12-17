# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Recreate signs along the two active trails. They are short-lived local
## observations, never extra network entities or inventory items.
const Spoor=preload("res://addons/avatar/fauna/spoor.gd")
const Marker=preload("scan_target.gd")
const Animal=preload("res://addons/avatar/fauna/animal.gd")
const SIGNS=["herd-trail","hunter-trail"]
const LIFE:=44.
const MAX_SIGNS:=14
var hunter:Animal
var owner:=-1
var raised:=0.
var lines:=[[],[]]
var last:=[Vector3.INF,Vector3.INF]
var serial:=[0,0]
var clock:=0.
var refresh:=0.
var nearest:Spoor

func sense(land,visitor:Vector3)->void:
 var m=land.model
 var hunt=m.hunt
 if hunt.den<0 or not hunt.danger(m,hunt.target):return
 if visitor.distance_squared_to(hunt.path[-1])<5.*5.:hunt.guard=true

func moving(land,dt:float,visitor:Vector3)->void:
 var m=land.model
 var hunt=m.hunt
 var t:float=hunt.time(m)
 var d:float=hunt.distance_at(t)
 var p:Vector3=hunt.along(d)
 if hunter and (owner!=hunt.den or visitor.distance_squared_to(p)>45.*45.):
  hunter.free();hunter=null;raised=0.
 owner=hunt.den
 if owner<0:return
 var state:String=hunt.state(t)
 var key:String=land.FAUNA[land.biome][2]
 if t<24. or t>40.:
  if key.ends_with("-owl") and t>5. and t<63.:last[1]=p
  else:track(land,1,p,key)
 else:last[1]=p
 if not hunter:
  if visitor.distance_squared_to(p)>38.*38.:return
  hunter=land.animal(key,m.key+"/nest/"+str(owner),0,m.cells[owner].flux,1.25)
  hunter.hide()
 var direction:Vector3=hunt.along(d+.2)-hunt.along(d-.2)
 if t>=40.:direction=-direction
 var yaw:=atan2(direction.x,direction.z)
 hunter.position.y-=raised;raised=0.
 land.align_animal(hunter,p,dt,5.3,yaw,state)
 if not hunter.visible:return
 # Swoops, low slithers and a short brush-tail leap have different silhouettes.
 var spring:=sin(PI*clampf((t-33.9)/1.8,0.,1.))
 if hunter.genes.rig=="owl":
  raised=1.26*smoothstep(4.,7.,t)*(1.-smoothstep(33.9,35.7,t))+.74*smoothstep(40.,43.,t)*(1.-smoothstep(60.,64.,t))
 elif hunter.genes.rig=="fox":raised=spring*.42
 hunter.position.y+=raised
 hunter.get_meta("aim").position=hunter.focus_point()

func track(land,kind:int,p:Vector3,key:String)->void:
 var before:Vector3=last[kind]
 var gap:=p.distance_to(before)
 if not before.is_finite() or gap>6.:last[kind]=p;return
 if gap<(.83 if key.ends_with("-owl") else 1.68):return
 var dir:=before.direction_to(p)
 last[kind]=p
 var style:="hare" if key=="pearpuff" else "hoof"
 if kind:style="fox" if key=="duskbrush" else "owl" if key.ends_with("-owl") else "snake"
 var marks:Array=lines[kind]
 if marks.size()<MAX_SIGNS:
  var stamp:=Spoor.new()
  land.add_child(stamp);stamp.hide()
  if marks:
   var surface:=MultiMeshInstance3D.new()
   surface.multimesh=marks[0].get_child(0).multimesh
   surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
   stamp.add_child(surface)
  else:stamp.build_prints(style)
  stamp.mark=Marker.attach(stamp,SIGNS[kind],Vector3.UP*.045)
  stamp.species=key
  marks.append(stamp)
 var sign:Spoor=marks[serial[kind]%MAX_SIGNS]
 serial[kind]+=1
 var q:=Vector2(before.x,before.z)
 var y:float=land.plan.floor_height(q)
 var x:float=land.plan.floor_height(q+Vector2(.18,0.))
 var z:float=land.plan.floor_height(q+Vector2(0.,.18))
 if not is_finite(x+y+z):sign.hide();sign.stamp=-LIFE;return
 var normal:=Vector3(y-x,.18,y-z).normalized()
 sign.transform=Transform3D(Basis.looking_at(-dir.slide(normal).normalized(),normal),Vector3(q.x,y+.016,q.y))
 sign.stamp=clock
 refresh=0.

func step(land,dt:float,visitor:Vector3)->void:
 clock+=dt
 var m=land.model
 if m.source>=0:track(land,0,m.along(m.travelled),land.FAUNA[land.biome][0])
 moving(land,dt,visitor)
 refresh-=dt
 if refresh>0.:return
 refresh=.24;nearest=null
 var radius:=17.*17.
 for marks in lines:
  for sign:Spoor in marks:
   var d:=visitor.distance_squared_to(sign.position)
   sign.visible=clock-sign.stamp<LIFE and d<23.*23.
   if not sign.visible:continue
   sign.mark.observation=("Fresh" if clock-sign.stamp<14. else "Fading")+" · "+sign.species.capitalize()
   if d<radius:nearest=sign;radius=d
