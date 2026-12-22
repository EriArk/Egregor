# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## A standalone invocation must be silent. A local fixture named egregore
## can also launch its own godot executable with -- missing or -- installed.
## No SDK session, real player data, audio device or online service is used.
const Voice=preload("res://scripts/companion_voice.gd")
var errors:Array[String]=[]
var updates:=0

func check(ok:bool,why:String)->void:
 if not ok:errors.append(why);push_error(why)

func _initialize()->void:run.call_deferred()

func run()->void:
 if OS.has_environment("TRAINEROS_SDK_ENDPOINT") or DisplayServer.get_name()!="headless":
  push_error("Run without a host account, using --headless");quit(1);return
 var args:=OS.get_cmdline_user_args()
 var mode:String=args[0] if args else "foreign"
 var mapping:=Voice.new()
 var rows:=[{"code":"zh","id":"a","name":"A"},{"code":"pt","id":"b","name":"B"}]
 mapping._catalog(JSON.stringify({"abi":1,"voices":rows}).to_utf8_buffer())
 check(mapping.languages()==["zh_Hans","pt_BR"] and mapping.choices("pt_BR")[0].id=="b","Localized voice codes")
 mapping.close()
 var voice:=Voice.new()
 voice.voices_changed.connect(func():updates+=1)
 check(voice.languages().is_empty() and voice._worker.is_empty(),"Silent by default")
 check(not voice.say("en","flite:slt","Hello") and not voice.preview("en","","Hello"),"No implicit startup")
 voice.probe()
 if mode in ["foreign","legacy"]:
  check(voice._worker.is_empty() and voice._worker_path()=="","Unknown or old parent refused before launch")
 else:
  check(not voice._worker.is_empty(),"Matching standalone host")
  var child:int=voice._worker.get("pid",-1)
  if mode=="timeout":voice._deadline=1
  var before:=Time.get_ticks_msec()
  while updates==0 and Time.get_ticks_msec()-before<9000:await process_frame
  check(updates==1,"One probe result")
  if mode=="installed":
   check(not voice.languages().is_empty(),"At least one tested system voice")
   if voice.languages():await exercise(voice)
  else:
   check(voice._worker.is_empty() and not DirAccess.dir_exists_absolute("/proc/%d"%child),"Unavailable worker closed")
 voice.close()
 check(voice.languages().is_empty() and not voice.say("en","flite:slt","Hello"),"Back to text after close")
 print("COMPANION VOICE ",mode," ", "PASS" if errors.is_empty() else str(errors))
 quit(int(not errors.is_empty()))

func exercise(v)->void:
 var code:String=v.languages()[0]
 var choice:Dictionary=v.choices(code)[0]
 var id:String=choice.id
 var pid:int=v._worker.pid
 v.probe()
 check(v._worker.pid==pid and updates==1,"One persistent worker")
 check(not v.say(code,"unknown","Hello") and not v.say("xx",id,"Hello"),"No silent voice substitution")
 check(not v.say(code,id," ") and not v.say(code,id,"x".repeat(351)),"Reject empty or oversized text")
 check(v.preview(code,id,"Ready."),"Explicit preview")
 var start:=Time.get_ticks_msec()
 while not v._playing and Time.get_ticks_msec()-start<6500:await process_frame
 check(not v._playing.is_empty(),"Playable audio returned")
 if v._playing:
  var wave:AudioStreamWAV=v._player.stream
  print("Preview ",code," ",id," ",wave.mix_rate," Hz, ",wave.data.size()," bytes, ",Time.get_ticks_msec()-start," ms")
  check(not wave.stereo and wave.get_length()>.02 and wave.format==AudioStreamWAV.FORMAT_16_BITS,"PCM format")
 check(v.say(code,id,"Stop.",v.Priority.ALERT) and v._playing.is_empty(),"Alarm interrupts speech")
 check(not v.say(code,id,"Stop.",v.Priority.ALERT),"Suppress duplicate")
 check(not v.say(code,id,"Optional chatter."),"No pending chatter after alarm")
 await process_frame
 check(not v.say(code,id,"Chatter."),"Low priority cannot interrupt")
 v.hush()
 check(not v._playing and not v._jobs,"Cancel everything")
 for i in v.LIMIT:check(v.say(code,id,"Report %d"%i),"Room in queue")
 check(not v.say(code,id,"Overflow"),"Bounded backlog")
 check(v._jobs[0].text=="Report 0" and v._jobs.back().text=="Report 5","Equal priorities stay ordered")
 check(v.say(code,id,"Attention.",v.Priority.CREW) and v._jobs.size()==1,"Discard stale reports")
 start=Time.get_ticks_msec()
 while not v._playing and Time.get_ticks_msec()-start<6500:await process_frame
 check(v._playing.get("text")=="Attention.","Canceled audio cannot return")
 v.close()
 # Let the dummy audio driver release the last mixed buffer after stop.
 await create_timer(.15).timeout
 check(not DirAccess.dir_exists_absolute("/proc/%d"%pid) and not v._worker,"Worker terminated")
 var next:=Voice.new()
 next.probe()
 var other:int=next._worker.get("pid",-1)
 var ref:WeakRef=weakref(next)
 next=null
 await process_frame
 check(other>0 and not ref.get_ref() and not DirAccess.dir_exists_absolute("/proc/%d"%other),"Profile destruction releases child")
