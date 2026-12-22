# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
## Run in the prepared ship project with an offline test profile. The two
## freight contracts, queue times, hulls and clock are the campaign's own.
const L=preload("res://scripts/game_language.gd")
var f
var a
var pad
var receiver

func queue_check()->void:
 var state=a.Director.new()
 a.world.restore(state.snapshot())
 a.update_traffic(2.)
 var desk=pad.cargo
 var freight:Vector3=f.landing_point(0)+a.Director.MOORING
 var queue:Array=a.world.ports["0"].queue
 check(queue==[3,23] and desk.waiting==1 and desk.port==0,"Lantern dispatch has a service order and one actual waiting vessel")
 var first:Vector3=a.position_of(3)
 var second:Vector3=a.position_of(23)
 var sky=h.region_session.sky
 var touches:Array[int]=[]
 var top_speed:=0.
 var clearance:=INF
 var drift:=0.
 for tick in 360:
  a.update_traffic(.05)
  var current:Vector3=a.position_of(3)
  var following:Vector3=a.position_of(23)
  top_speed=maxf(top_speed,maxf(first.distance_to(current),second.distance_to(following))/.05)
  clearance=minf(clearance,current.distance_to(following))
  first=current;second=following
  if tick%10==0:
   for row in sky.sample()[3]:
    var reconstructed:Vector3=a.world.leg_position(row[0],row[1],row[2],row[3],row[4]*.001,row[5])
    drift=maxf(drift,reconstructed.distance_to(a.position_of(row[0])))
  for id in [3,23]:
   if a.position_of(id).distance_to(freight)>.025 or id in touches:continue
   touches.append(id)
   check(queue.front()==id and desk.vessel==a.CATALOG[id].name,"The actual head of the queue owns the visible cradle")
   check(desk.group.visible and desk.arrestors.position.y>-.9 and desk.phase=="Cargo transfer","Freight support closes on contact")
   check(not pad.busy(f,f.landing_point(0)),"Cargo handling leaves 01 open")
   for locale in L.LANGS:
    L._code=locale;L._catalogs.clear()
    var legend:String=desk.summary(pad,0)
    check(legend.contains(desk.vessel) and legend.contains("02") and desk.summary(pad,1)=="","Localised assigned cradle · "+locale)
 check(touches==[3,23] and clearance>14.,"Separate holding points and consecutive handoff")
 check(top_speed<15. and drift<.15,"Continuous cruise and shared-space reconstruction")
 a.update_traffic(8.)
 check(not desk.group.visible and desk.port==-1,"Cradle releases when the job has gone")
 print("Freight sequence ",touches," · minimum separation %.2f m · maximum step speed %.2f m/s · leg discrepancy %.4f m"%[clearance,top_speed,drift])

func free_flight()->void:
 f.reset(0);f.mode=f.Mode.FLYING;f.assisted=true
 a.select(0);a.fuel=0.
 f.location=f.landing_point(0)+Vector3(-44.,24.,0.)
 f.sync_view()

func bank_check()->void:
 var paths:={}
 for language in ["ru","en"]:
  for event in receiver.TEXT:
   for site in [0,2]:
    var path:String=receiver.clip_path(f,site,event,language)
    check(path!="" and not paths.has(path),"Unique recording · %s · %s · %d"%[language,event,site])
    if path=="":continue
    paths[path]=true
    var clip=load(path)
    check(clip is AudioStreamOggVorbis and not clip.loop and clip.get_length()>.8 and clip.get_length()<3.4,"Short offline voice · "+path)
    for other in ([4,7] if site==0 else [6,8]):
     check(path==receiver.clip_path(f,other,event,language),"Station voice is consistent across calls")
 check(paths.size()==28,"Two voices in both languages, seven calls each")
 check(receiver.clip_path(f,1,"moor","ru")=="" and receiver.clip_path(f,-1,"busy","en")=="","Only stations have a dispatcher")

func interruption_check()->void:
 var bus:=AudioServer.get_bus_index(&"Effects")
 var muted:=AudioServer.is_bus_mute(bus)
 AudioServer.set_bus_mute(bus,false)
 for language in L.LANGS:
  L._code=language;L._catalogs.clear()
  free_flight();a.enabled[3]=true;a.hail()
  var path:String=receiver.clip_path(f,0,"clear",language)
  if language not in ["ru","en"]:
   check(path=="" and not receiver.pending and receiver.caption!="","Text without an unrelated voice · "+language)
   continue
  check(receiver.pending!=null and receiver.pending.resource_path==path,"Local clearance queued · "+language)
  await frames(3)
  check(receiver.player.playing and receiver.player.stream.resource_path==path and h.sound.duck>0.,"Music gives way to live clearance · "+language)
  a.select(1);pad.monitor(f)
  await frames(2)
  check(receiver.line=="" and not receiver.visible and not receiver.player.playing and not receiver.pending,"Changing target drops active clearance")
 L._code="ru";L._catalogs.clear()
 free_flight();a.hail()
 a.permit=-1;pad.monitor(f)
 await frames(2)
 check(not receiver.player.playing and not receiver.pending and receiver.line=="","A revoked permit cannot reach the audio thread")
 a.hail()
 check(receiver.pending!=null,"A fresh permit can be heard immediately")
 h._pause(true);h._pause(false)
 await frames(3)
 check(not receiver.pending and not receiver.player.playing and receiver.caption!="","A paused call retains the caption without late speech")
 free_flight();a.hail()
 await frames(3)
 L._code="en";L._catalogs.clear()
 await frames(2)
 check(not receiver.player.playing and receiver.caption==receiver.TEXT.clear,"Live language change retracts the old voice and updates the caption")
 free_flight();a.hail()
 await frames(3)
 AudioServer.set_bus_mute(bus,true)
 await frames(2)
 AudioServer.set_bus_mute(bus,false)
 await frames(2)
 check(not receiver.player.playing and receiver.line=="clear","A muted call cannot resume mid-sentence")
 free_flight();a.hail()
 a.incoming=2.
 await frames(2)
 check(not receiver.pending and not receiver.player.playing and receiver.line=="clear","An incoming attack takes priority over speech")
 a.incoming=0.
 free_flight();a.hail()
 await frames(2)
 var berth:Vector3=f.landing_point(0)
 f.traffic.tracks["test"]={"from":berth,"end":berth,"duration":0.}
 a.hail()
 check(a.permit==-1 and receiver.line=="busy" and receiver.pending!=null and receiver.pending.resource_path.ends_with("/busy.ogg"),"An occupied pad preempts the previous clearance")
 f.traffic.tracks.erase("test")
 pad.monitor(f)
 check(receiver.line=="free" and receiver.pending!=null and receiver.pending.resource_path.ends_with("/free.ogg"),"Reopening the pad invites a new request")
 a.hail()
 await frames(9)
 check(a.permit==0 and receiver.line=="clear" and not receiver.pending and receiver.player.playing and receiver.player.stream.resource_path.ends_with("/clear.ogg"),"Only the newest clearance survives the crossfade")
 f.remote_helm=true
 receiver._process(.02)
 receiver.call_port(f,0,"launch")
 check(not receiver.player.playing and not receiver.pending and receiver.line=="","A guest cannot replay local dispatch")
 f.remote_helm=false
 AudioServer.set_bus_mute(bus,muted)

func radio_check()->void:
 var effects:=AudioServer.get_bus_index(&"Effects")
 check(effects>=0 and receiver.player.bus==&"Effects","Port receiver follows the existing effects bus")
 var muted:=effects>=0 and AudioServer.is_bus_mute(effects)
 if effects>=0:AudioServer.set_bus_mute(effects,true)
 for event in receiver.TEXT:
  for locale in L.LANGS:
   L._code=locale;L._catalogs.clear()
   receiver.reset();receiver.call_port(f,0,event)
   check(receiver.caption!="" and (locale=="en" or receiver.caption!=receiver.TEXT[event]),"Caption · "+locale+" · "+event)
   check(not receiver.pending,"No deferred playback on a muted bus")
 for locale in L.LANGS:
  L._code=locale;L._catalogs.clear()
  free_flight()
  a.enabled[3]=false;a.hail()
  check(a.permit==-1 and receiver.line=="" and a.reply==pad.t("Power comms"),"A failed call cannot promise a berth")
  a.enabled[3]=true;a.hail()
  await frames(14)
  check(receiver.line=="clear" and receiver.visible and a.permit==0,"Readable clearance while muted · "+locale)
  var life:float=receiver.remaining
  a.hail()
  check(receiver.remaining==life and not receiver.pending,"A repeated call does not restart the recording")
  await shot("clear-"+locale)
  h._pilot_interact()
  await frames(18)
  check(h.instruments.page=="Landing" and f.mode==f.Mode.FLYING,"Choice precedes capture")
  await shot("choice-"+locale)
  h.instruments.back()
  a.select(1);pad.monitor(f)
  check(a.permit==-1 and pad.issued==-1,"Departure for another berth drops the old reservation")
  await frames(26)
  check(not receiver.visible and receiver.line=="","The old caption retires with the permit")
 if effects>=0:AudioServer.set_bus_mute(effects,muted)

func tick()->void:
 f.tick(1./60.,Vector2.ZERO,0.,0.,Vector2.ZERO,false)

func traffic_check()->void:
 free_flight();a.hail()
 check(f.request_landing("auto"),"Explicit approach with zero fuel")
 for i in 15:tick()
 var blocker:=Vector3(-22.,24.,0.)
 f.traffic.tracks["test"]={"from":blocker,"end":blocker,"duration":0.}
 for i in 74:tick()
 check(pad.traffic.waiting and receiver.line=="obstacle" and f.mode==f.Mode.LANDING,"Crossing traffic triggers a hold")
 check(f.velocity.is_zero_approx() and f.location.distance_to(blocker)>14.,"Stop with actual hull separation")
 f.interact()
 check(f.mode==f.Mode.FLYING and receiver.line=="cancel" and not pad.traffic.waiting,"Captain can abort a traffic hold")
 check(f.request_landing("auto"),"Re-enter after cancellation")
 for i in 90:tick()
 check(pad.traffic.waiting,"The same hazard still blocks the same geometry")
 f.traffic.tracks.erase("test")
 for i in 500:
  if f.mode!=f.Mode.LANDING:break
  tick()
 check(f.mode==f.Mode.BERTH and receiver.line=="moor","Clearance resumes to physical contact")
 f.interact()
 check(f.mode==f.Mode.DEPARTING and receiver.line=="launch","Only a successful departure gets a voice call")
 f.reset(0)
 check(receiver.line=="" and not receiver.player.playing and not pad.traffic.waiting,"A profile reset removes the old receiver and traffic state")
 f.reset(1);f.interact()
 check(receiver.line=="","No dispatcher invented for an island")

func run()->void:
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost)
 h.avatar_client.disconnect_host()
 h.store.directory="user://port-dispatch-"+str(Time.get_ticks_usec())
 h._load_profile("pilot");h._pause(false);h.training.dismiss_intro()
 w=h.walker;w.sit()
 f=h.flight;a=f.avionics;pad=f.landing;receiver=pad.radio
 await frames(4)
 var language:=L.current()
 queue_check()
 bank_check()
 await radio_check()
 # Exercise the receiver with a running mixer without starting the score
 # or ambient loading workers on headless test runs.
 var mix=h.sound
 var enabled:bool=mix.enabled
 var silent:bool=mix.silent
 var processing:bool=mix.is_processing()
 mix.enabled=true;mix.silent=false;mix.set_process(false)
 await interruption_check()
 mix.enabled=enabled;mix.silent=silent;mix.set_process(processing)
 L._code=language;L._catalogs.clear()
 traffic_check()
 h.queue_free();await process_frame
 print("PORT DISPATCH: ","PASS" if errors.is_empty() else str(errors))
 quit(int(not errors.is_empty()))
