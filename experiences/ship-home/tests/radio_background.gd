# SPDX-License-Identifier: GPL-3.0-or-later
extends "drift_orders.gd"
const Calls=Director.Calls
const Capture=preload("receiver_capture.gd")
const Sound=preload("res://scripts/radio_sound.gd")
var pc
var tuner

func broadcasts():
 var counts:=[0,0,0]
 var examples:={}
 for sector in R.NAMES.size():
  for tick in 100:
   var event:=Calls.broadcast(sector,tick,Director.FLEET)
   var row:=Calls.envelope(event)
   counts[row.density]+=1
   if not examples.has(row.density):examples[row.density]=row
   check(not row.has("title") and not row.has("fee") and not row.has("plan"),"No leaked mission data")
 check(counts.min()>0,"All sizes occur")
 print("Broadcasts by size: ",counts)
 for level in 3:
  var link:=Calls.Filters.new()
  link.begin(examples[level],0)
  link.mode=link.target_mode;link.adjust(-link.error())
  var seconds:=0
  while not link.complete() and seconds<901:
   link.receive(1.);seconds+=1
   check(link.efficiency()>0.,"Centred link remains in range")
   if level==0:check(link.phase==0. and link.error()==Vector2.ZERO,"No short drift")
  check(link.complete() and seconds>=link.duration and seconds<=900,"On-time reception")
  check(seconds==180 if level==0 else link.phase!=0.,"Only longer calls drift")
  print("Centred transfer ",level,": ",seconds," s")
 var clips:={}
 for family in Calls.CALLS:
  for level in 3:
   var bytes:=Sound.signature(family,level,12)
   var peak:=0
   for i in range(0,bytes.size(),2):peak=maxi(peak,absi(bytes.decode_s16(i)))
   check(peak>4000 and peak<32000 and not clips.has(hash(bytes)),"Distinct clean "+family)
   check(bytes.decode_s16(0)==0 and bytes.decode_s16(bytes.size()-2)==0,"Soft loop boundaries")
   clips[hash(bytes)]=true

func acquire(cycle:int,offset:float):
 var world=a.world
 world.advance(Calls.PERIOD*cycle-world.now,0)
 var event:=Calls.broadcast(0,cycle,world.FLEET)
 position_ship(event.plan.target,Vector3.UP*85.)
 pc.open_receiver()
 Capture.centre(tuner,tuner.signal_peak())
 var d=tuner.filters
 d.mode=d.target_mode;d.adjust(-d.error()+Vector2(-offset*d.width.x,0.))
 tuner.advance_decode(.25);tuner.update_display()
 check(tuner.linked() and a.world.calls.inbox(a.world).is_empty(),"First bytes reserve one link")
 return d

func run()->void:
 broadcasts()
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://radio-background";h._load_profile("pilot");h._pause(false);h.training.dismiss_intro()
 f=h.flight;a=f.avionics;pc=h.computer;tuner=pc.receiver.tuner
 await frames(4)
 var fast=acquire(0,0.)
 check(fast.duration==180.,"Fast transfer")
 check(a.world.devices.exchange(h,"radio-scanner","")!="" and tuner.linked() and a.world.devices.online("radio-scanner"),"Active transfers keep their receiver")
 tap(JOY_BUTTON_X)
 check(tuner.linked() and pc.action.text=="Confirm discard","Single accidental button cannot erase progress")
 h.store.writable=false;tap(JOY_BUTTON_X);h.store.writable=true
 check(tuner.linked(),"Failed discard keeps reception")
 tap(JOY_BUTTON_X);tap(JOY_BUTTON_X)
 check(not a.world.calls.download and tuner.decoding=="","Explicit cancel releases receiver")
 pc.close()
 var link=acquire(7,.13)
 var key_id:String=link.carrier
 var speed:float=link.elapsed
 tap(JOY_BUTTON_A)
 check(not pc.visible and not tuner.sound.voice.playing,"Leave desk in one action and mute")
 await frames(8)
 check(link.elapsed>speed and a.world.calls.download==link,"Hidden receiver ticks on its own")
 var lamp=h.studio.radio_light
 lamp.tick(.2,1.)
 check(lamp.state=="RX" and lamp.labels.size()==2,"Both faces show a healthy link")
 tuner._process(6.)
 lamp.tick(.2,2.)
 check(lamp.state.contains("DRIFT") and link.efficiency()>0.,"Amber before pause")
 tuner._process(13.)
 lamp.tick(.2,3.)
 var partial:float=link.elapsed
 tuner._process(5.)
 check(lamp.state.contains("PAUSE") and link.elapsed==partial and link.warned,"Natural fade preserves progress")
 a.world.advance(310,0)
 var saved:=roundtrip(a.world)
 var invalid:=saved.duplicate(true)
 invalid.radio_link.elapsed=99999
 check(not Director.valid_save(invalid),"Reject impossible buffer")
 invalid=saved.duplicate(true);invalid.radio_link.cycle=200
 check(not Director.valid_save(invalid),"Reject future source")
 check(pc.save_order(),"Checkpoint drifted link")
 h._load_profile("pilot");h._pause(false);h.training.dismiss_intro()
 link=a.world.calls.download
 check(link!=null and link.carrier==key_id and is_equal_approx(link.elapsed,partial),"Recover original packet after window and profile reload")
 if not link:quit(1);return
 var phase:float=link.phase
 a.enabled[2]=false;tuner._process(11.);a.enabled[2]=true
 a.transit=1.;tuner._process(11.);a.transit=0.
 a.sector=1;tuner._process(11.);a.sector=0
 h._pause(true);tuner._process(11.);h._pause(false)
 check(is_equal_approx(phase,link.phase),"No transfer during power loss, jump, absence or pause")
 pc.open_receiver()
 check(tuner.filters==link and tuner.picked.key==key_id,"Return after band rotation")
 tuner._process(29.)
 check(link.elapsed>partial,"A drifting signal can return on its own")
 link.adjust(link.target-link.setting);pc.close()
 pc.open(0)
 h.store.writable=false;tuner._process(920.);h.store.writable=true
 check(pc.visible and pc.page==0 and link.retry and a.world.calls.heard.is_empty(),"Background save failure never opens an offer")
 pc.close();pc.open_receiver();pc.activate()
 check(tuner.showing_complete and a.world.calls.download==null,"Explicit retry commits once")
 tuner._process(1.);pc.close()
 check(a.world.calls.inbox(a.world).size()==1 and a.world.calls.inbox(a.world)[0].plan.id==key_id,"Old signal never becomes the new incident")
 h._load_profile("other");h._pause(false);h.training.dismiss_intro()
 check(not a.world.calls.download and a.world.calls.heard.is_empty(),"Profile isolation")
 var ready=acquire(0,0.)
 pc.close();pc.open(0)
 tuner._process(179.6)
 check(a.world.calls.heard.is_empty(),"No offer just before completion")
 tuner._process(.2)
 check(pc.visible and pc.page==0 and a.world.calls.inbox(a.world).size()==1 and a.world.orbital.job.is_empty(),"Background delivery never opens or accepts a quest")
 lamp.tick(.2,0.)
 check(lamp.state=="SAVED" and ready.complete(),"Light shows saved message")
 pc.close();h._load_profile("other")
 check(a.world.calls.inbox(a.world).size()==1 and not a.world.calls.download,"Exactly one completed offer after reload")
 if errors.is_empty():print("PASS: audio, drift, desk indicators, background, checkpoints and profile isolation")
 h.queue_free();await frames(4);quit(0 if errors.is_empty() else 1)
