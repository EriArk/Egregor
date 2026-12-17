# SPDX-License-Identifier: GPL-3.0-or-later
extends "field_hunts.gd"
var reached:=0
var rainy:=0
var seen:={}

func run()->void:
 await prepare_islands()
 for site in [1,5,9,3,11,15,12,10,13,14]:
  f.reset(site);h.store.berth=site;h._outside(true)
  w.global_position=f.to_global(f.BERTHS[site]+Vector3.UP*(f.GROUND_Y+.09))
  w.velocity=Vector3.ZERO;await frames(4)
  var wild:Wild=h.wildlife
  wild.tick(h,.016,null)
  wild.ranges.plan.work(2000000)
  wild.tick(h,.016,null)
  inspect_day(wild.ranges)
  h._outside(false)
 check(seen.size()==7 and rainy>=3 and reached==20,"Biome, rain and route coverage")
 print("FIELD CYCLES ",seen.size()," biomes / ",rainy," rainy islands / ",reached," arrivals / max ",payload," bytes · ","PASS" if errors.is_empty() else str(errors).left(450))
 h.queue_free();await process_frame
 quit(0 if errors.is_empty() else 1)

func inspect_day(land:Ranges)->void:
 var m:=land.model
 var c:=land.climate
 var r:=land.rhythm
 var start:=m.snapshot()
 seen[c.id]=true
 var sites:=m.component(m.natal)
 check(r.spring in sites and r.bower in sites and r.spring!=r.bower,"Two connected landmarks "+m.key)
 var wet:=-1
 var hot:=-1
 var night:=-1
 var dawn:=-1
 for sec in range(0,ceili(c.period*3.),3):
  c.observe(r,sec,land.weather)
  if r.rain>.62 and wet<0:wet=sec
  if r.activity()=="Drinking" and r.blooms.x>.9 and hot<0:hot=sec
  if r.hour>21. and r.rain<.05 and night<0:night=sec
  if r.hour>8. and r.hour<9. and r.rain<.05 and dawn<0:dawn=sec
 check(hot>=0 and night>=0 and dawn>=0,"Local day "+m.key)
 if land.weather.dry:check(wet<0,"Dry island "+m.key)
 if wet>=0:rainy+=1
 for event in ["Drinking","Sleeping","Sheltering"]:
  if event=="Sheltering" and wet<0:continue
  var clock:int={"Drinking":hot,"Sleeping":night,"Sheltering":wet}[event]
  f.avionics.orbit_time=clock
  var site:=r.spring if event=="Drinking" else r.bower
  var eye:=land.to_global(m.points[site]+Vector3.UP*9.)
  check(m.accept(start),"Initial range")
  land.tick(.25,eye,null,null)
  var lit:=c.lighting(clock)
  check(is_equal_approx(lit.day,r.day) and is_equal_approx(r.rain,c.weather.rain) and r.wind==c.weather.wind,"Same sky and animal clock")
  check(r.activity()==event,"Schedule "+m.key)
  check(land.refuges.sites.has(site),"Visible refuge")
  var garden=land.refuges.sites[site]
  check(garden.flowers.size()==6 and garden.active==r.blooms,"Live petals")
  if land.weather.dry:check(2 not in garden.flower_types,"No rain-only flora on dry islands")
  if event=="Sheltering":
   check(r.rest("bee")=="Sheltering" and r.workers()<.2 and r.blooms.z>.8,"Wet ecology")
   check(h.kit.conditions(r).contains("Rain"),"Rain on scanner")
   var cloud:=land.weather.cloud
   var seconds:=land.forecast()
   check(cloud==land.weather.cloud and land.weather.rain==r.rain,"Forecast leaves live front alone")
   if seconds:
    check(land.weather.shower_at(land.weather.cloud_at(clock+seconds))<=.08,"Rain ends on time")
    check(h.kit.conditions(r,seconds).contains("Dry in"),"Drying time visible")
   continue
  check((r.rest("moth")=="")==(event=="Sleeping") and (r.rest("bee")=="")==(event=="Drinking"),"Alternating pollinators")
  m.advance(4.)
  check((m.hunt.den>=0)==(r.rest(r.hunter)==""),"Hunter shift "+m.key+" "+event)
  for i in 480:
   if r.pause(m)==event:break
   m.advance(.5)
  if r.pause(m)==event:reached+=1
  else:check(false,"%s %s %d -> %d risk %.2f"%[m.key,event,m.source,site,m.risk(site)])
  for i in 32:land.tick(.05,eye,null,null)
  if land.herd and land.herd[0].behavior=="Guarding":
   var hunt:=m.hunt
   check(hunt.den>=0 and hunt.along(hunt.distance_at(hunt.time(m))).distance_to(m.points[site])<7.,"Sentry saw the hunter")
   check(land.herd[-1].behavior=="Sheltering","Shield the calf")
   # Let the hunting party return home before testing uninterrupted sleep.
   for j in 480:
    if hunt.den<0 and r.pause(m)==event:break
    m.advance(.5)
   for j in 34:land.tick(.05,eye,null,null)
  check(land.herd.size()>=2 and land.herd[0].behavior==event,"Herd pose "+m.key+" "+event)
  if event=="Sleeping" and land.herd and land.herd[0].form:
   check(land.herd[0].form.sleeping>.9,"Sleep blend "+m.key)
  var saved:=m.snapshot()
  check(saved.length()<=336 and m.accept(saved) and m.snapshot()==saved,"Save an active cycle")
  payload=maxi(payload,saved.length())
  if m.key=="orchard":
   var flower=garden.flowers[0 if event=="Drinking" else 1]
   var mark=flower.get_meta("scan")
   h.kit.select_slot(1)
   point_at(mark.global_position,Vector3(.2,.53,.66))
   check(h.kit.scan_target()==mark.key,"Aim at a living flower")
   h.kit.held=true;h.kit.tick(1.7)
   check(h.kit.known(mark.key) and h.kit.readout.text.contains("In bloom"),"Catalogue and live observation")
  land.tick(.05,land.to_global(m.points[site]),null,null)
  check(m.flight>0.,"Alarm overrides rest")
  f.avionics.orbit_time=dawn
  land.tick(.25,eye,null,null)
  check(r.activity()=="" and r.pause(m)=="","Morning resumes grazing")
 land.tick(.5,land.to_global(m.points[r.spring]+Vector3.UP*300.),null,null)
 check(land.refuges.sites.is_empty() and land.refuges.visitors.is_empty(),"Distant gardens released")
