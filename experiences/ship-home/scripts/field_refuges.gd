# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Refuge=preload("res://addons/avatar/fauna/refuge.gd")
const Marker=preload("scan_target.gd")
var sites:={}
var visitors:={}
var refresh:=0.

func plant(land,i:int)->void:
 var place:=Refuge.new()
 place.position=land.model.points[i]
 var heights:=PackedFloat32Array()
 for n in 6:
  var p:=place.position+Vector3.RIGHT.rotated(Vector3.UP,n*PI/3.)*1.78
  heights.append(land.plan.floor_height(Vector2(p.x,p.z))-place.position.y)
 land.add_child(place)
 place.grow(land.model.key+str(i),i==land.rhythm.spring,land.tint,land.weather.dry,heights)
 var mark=Marker.attach(place,"herd-spring" if place.water else "rain-bower",Vector3.UP*(.16 if place.water else 1.92))
 mark.observation="Herd drinks in heat" if place.water else "Shelter at night or in rain"
 for k in place.flowers.size():
  var bloom=Marker.attach(place.flowers[k],land.rhythm.BLOOMS[place.flower_types[k]])
  place.flowers[k].set_meta("scan",bloom)
 sites[i]=place

func bloom(land,i:int)->void:
 var r=land.rhythm
 var place:Refuge=sites[i]
 place.unfold(r,land.get_parent().shafts.detail)
 var choice:=-1
 for k in place.flowers.size():
  var variety:=place.flower_types[k]
  var amount:float=r.blooms[variety]
  var mark=place.flowers[k].get_meta("scan")
  mark.observation="In bloom" if amount>.65 else ("Half open" if amount>.18 else ["Needs sunlight","Opens at dusk","Opens in rain"][variety])
  if amount>.55 and variety!=2:choice=k
 var body=visitors.get(i)
 if choice<0 or not land.model.pollinating():
  if body:body.free();visitors.erase(i)
  return
 if not body:
  body=land.animal(land.FAUNA[land.biome][1],land.model.key+"/nectar",i,land.model.cells[i].flux,1.2)
  visitors[i]=body;body.hide()
 body.set_meta("flower",choice)

func step(land,dt:float,eye:Vector3)->void:
 var r=land.rhythm
 refresh-=dt
 if refresh<=0.:
  refresh=.22
  for i:int in [r.spring,r.bower]:
   if i<0:continue
   if eye.distance_squared_to(land.model.points[i])>pow(69. if sites.has(i) else 58.,2.):
    if visitors.has(i):visitors[i].free();visitors.erase(i)
    if sites.has(i):sites[i].free();sites.erase(i)
    continue
   if not sites.has(i):plant(land,i)
   bloom(land,i)
 for i in visitors:
  var place:Refuge=sites[i]
  var body=visitors[i]
  var flower:Vector3=place.flowers[body.get_meta("flower")].position
  var t:float=land.clock*1.83+i
  var offset:=Vector3(sin(t),0.,cos(t))*(.29+.12*sin(t*1.43))
  land.align_animal(body,place.position+flower+offset,dt,1.27,t+PI,"Pollinating")
