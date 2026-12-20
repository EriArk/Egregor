# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The growers share their surplus at the trees and the local counter.
## Both draw the same basket from Echo Orchard's existing campaign stock.
const Garden:=preload("garden/garden.gd")
const SITE:=1
const CELL:=6.
const ACTIONS:={"apple":"Pick apples","pear":"Pick pears","plum":"Pick plums",
 "currant":"Pick currants","blueberry":"Pick blueberries"}
var sites:Dictionary={}
var cells:Dictionary[Vector2i,Array]={}
var generation:=-1

func index_grove(flight,climate) -> void:
 sites.clear()
 cells.clear()
 var rows:={}
 for point:Dictionary in Garden.fruit_sites(flight.coast,climate.habitat_layout,climate.habitat_cut):
  var at:Vector3=point.at
  if point.kind in Garden.BERRIES:
   sites["fruit/"+point.id]={"kind":point.kind,"at":at,"height":.55*point.size,"reach":1.46}
  else:
   rows[Vector2(at.x,at.z).snapped(Vector2.ONE*.01)]=point.id
 # The tree generator can skip a row on a slope or beside the landing.
 # Match only the trunks actually planted, including the wild headlands.
 var mother:Vector3=Garden.Pier.LOCAL*Garden.MAIN_FOOT
 var trunks:PackedVector3Array=climate.trunks
 for i in trunks.size():
  var root:=trunks[i]
  var leading:=root.distance_squared_to(mother)<.01
  var p:=Vector2(root.x,root.z)
  var kind:="apple" if leading else Garden.tree_kind(p)
  var id:String="mother" if leading else rows.get(p.snapped(Vector2.ONE*.01),"tree-"+str(i))
  sites["fruit/"+id]={"kind":kind,"at":root,"height":1.14,"reach":2.25 if leading else 1.82}
 # Cover every cell that can reach a plant. A prompt checks just that
 # handful of roots, regardless of how far the orchard extends inland.
 for id:String in sites:
  var point:Dictionary=sites[id]
  var at:Vector3=point.at
  var reach:float=point.reach
  for x in range(floori((at.x-reach)/CELL),floori((at.x+reach)/CELL)+1):
   for z in range(floori((at.z-reach)/CELL),floori((at.z+reach)/CELL)+1):
    var cell:=Vector2i(x,z)
    if not cells.has(cell):cells[cell]=[]
    cells[cell].append(id)
 generation=flight.orchard_park.generation

func nearby(h) -> String:
 if not h.outside or h.passage_site()!=SITE or h.crew.bridge.guest or h.flight.remote_helm:return ""
 if not h._free_look() or not h.walker.can_explore() or h.riding or h.editing:return ""
 if h.quick.visible or h.companion.panel.visible or h.foot.wheel or h.kit.held or h.kit.charging:return ""
 var f=h.flight
 var climate=f.climates.get(SITE)
 if not climate or not climate.habitat_ready:return ""
 if f.orchard_park.generation!=generation:index_grove(f,climate)
 var foot:Vector3=f.to_local(h.walker.global_position)-f.BERTHS[SITE]-f.ISLAND_CENTER
 var cell:=Vector2i(floori(foot.x/CELL),floori(foot.z/CELL))
 if not cells.has(cell):return ""
 var nearest:=""
 var best:=INF
 for id:String in cells[cell]:
  var point:Dictionary=sites[id]
  var delta:Vector3=foot-point.at
  var d:=delta.length_squared()
  if absf(delta.y)<.85 and d<best and d<point.reach*point.reach:
   best=d
   nearest=id
 return nearest

func focus(h,id:String) -> Vector3:
 var point:Dictionary=sites[id]
 var f=h.flight
 var root:Vector3=f.BERTHS[SITE]+f.ISLAND_CENTER+point.at
 var side:Vector3=f.to_local(h.walker.global_position)-root
 side.y=0.
 return f.to_global(root+Vector3.UP*point.height+side.limit_length(.83 if id=="fruit/mother" else .39))

func issue(h) -> String:
 var w=h.flight.avionics.world
 var reason:String=w.life.basket_reason(w,SITE)
 if reason.begins_with("Next basket in "):
  return h.orchard.T.t(h,"Next basket in %d s")%int(reason.get_slice(" ",3))
 return h.orchard.T.t(h,reason)

func caption(h,id:String) -> String:
 var reason:=issue(h)
 return reason if reason!="" else h.orchard.T.t(h,ACTIONS[sites[id].kind])

func collect(h,id:String) -> void:
 # As with a station, recheck at hand contact after any movement or pause.
 if not sites.has(id) or h._station()!=id:return
 var store=h.store
 if not store.writable or store.owner!=("guest" if h.profile=="" else h.profile):
  h.notify(h.orchard.T.t(h,"Could not save basket"))
  return
 var w=h.flight.avionics.world
 var before:Dictionary=w.life.snapshot()
 var saved:Dictionary=store.region_state
 var stock:Array=w.ports[str(SITE)].stock
 var previous:int=stock[0]
 if not w.life.basket(w,SITE):
  h.notify(issue(h))
  return
 if not store.save(h.rows):
  w.life.restore(before)
  stock[0]=previous
  store.region_state=saved
  h.notify(h.orchard.T.t(h,"Could not save basket"))
  return
 h.notify(h.orchard.T.t(h,"Fruit & herbs · Galley %d / %d")%[w.life.pantry.greens,w.life.CAP])
