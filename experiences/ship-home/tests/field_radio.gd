# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
const Link=preload("res://addons/avatar/comms/fluxer_link.gd")

class MockLink extends Link:
 var channels:=[]
 var requests:=[]
 var frames:=[]
 var fail_name:=false
 var interrupt:=false
 func _request(method:int,path:String,body:Dictionary={},_public:=false)->Array:
  requests.append([method,path,body.duplicate(true)])
  if interrupt:radio.update([],Time.get_ticks_msec())
  if method==HTTPClient.METHOD_GET:return [200,channels.duplicate(true)]
  if method==HTTPClient.METHOD_POST and path==radio.PATH:
   var group={"id":str(700+channels.size()),"type":3,"owner_id":account,"recipients":[]}
   for id in body.recipients:group.recipients.append({"id":id})
   channels.append(group)
   return [200,group.duplicate(true)]
  if method==HTTPClient.METHOD_PATCH:
   if fail_name:return [429,{}]
   for c in channels:
    if path=="/channels/"+c.id:
     c.name=body.name
     return [200,c.duplicate(true)]
  return [400,{}]
 func _write(op:int,data):frames.append([op,data.duplicate(true)])

# Exercise real nonblocking pipes without opening a microphone or using a server.
func _worker_leave():
 if OS.get_name()!="Linux" or not FileAccess.file_exists("/usr/bin/python3"):return
 var media=preload("res://addons/avatar/comms/fluxer_voice.gd").new()
 root.add_child(media)
 var stale=[]
 media.event.connect(func(value):stale.append(value))
 var receipt=ProjectSettings.globalize_path("user://voice-leave-"+str(Time.get_ticks_usec()))
 var helper="""import json,sys
from pathlib import Path
if json.loads(sys.stdin.readline())=={'op':'leave'}:
    Path(sys.argv[1]).touch()
    print('{"event":"ended"}', flush=True)
"""
 media.proc=OS.execute_with_pipe("/usr/bin/python3",["-I","-c",helper,receipt],false)
 media.stop()
 check(not media.proc,"Switch releases the current pipe immediately")
 var until=Time.get_ticks_msec()+2000
 while media._leaving and Time.get_ticks_msec()<until:await process_frame
 check(FileAccess.file_exists(receipt) and not media._leaving,"Old worker received leave and exited")
 check(stale.is_empty(),"Old worker cannot end the new call")
 if FileAccess.file_exists(receipt):DirAccess.remove_absolute(receipt)
 media.proc=OS.execute_with_pipe("/usr/bin/python3",["-I","-c","import time; time.sleep(5)"],false)
 var pid=media.proc.pid
 media.stop();media._leave_until=0;media._reap()
 check(not media._leaving and not DirAccess.dir_exists_absolute("/proc/"+str(pid)),"Unresponsive worker terminated at deadline")
 media.queue_free()

func run():
 var link=MockLink.new()
 root.add_child(link)
 # Run the real join and leave protocol with a local transport stub.
 link.media.set_script(preload("radio_stub.gd"))
 link.media.event.disconnect(link._audio)
 link.media._launch=func(_s):return FAILED
 link.account="2";link.online=true;link.state="linked"
 var radio=link.radio
 var members=[]
 for kind in ["party","crew"]:
  members.append({"kind":kind,"captain":true,"me":true,"name":"Atlas","peer":"2","group_id":"same"})
  members.append({"kind":kind,"captain":false,"me":false,"name":"Mira","peer":"17","group_id":"same"})
 var now=Time.get_ticks_msec()
 radio.update(members,now)
 link.channels=[{"type":3,"id":"501","name":"Egregore · Party","owner_id":"2","recipients":[{"id":"17"},{"id":"88"}]},
  {"type":3,"id":"502","name":"Egregore · Party","owner_id":"17","recipients":[{"id":"17"}]},
  {"type":3,"id":"503","name":"Friends","owner_id":"2","recipients":[{"id":"17"}]}]
 radio.join("party")
 check(not link.voice and link.requests.size()==1,"No silent creation, wrong owner, outsider or ordinary chat")
 link.fail_name=true;radio.join("party",true)
 check(link.channels.size()==4 and not link.voice,"Naming failure is closed")
 link.fail_name=false;radio.join("party",true)
 check(link.channels.size()==4 and link.voice=="703" and radio.active=="party","Retry uses the freshly created room")
 link._audio({"event":"ready"})
 check(link.frames[-1][1].channel_id=="703" and link.frames[-1][1].self_mute,"Party starts muted")
 link._audio({"event":"connected"})
 link._audio({"event":"participants","people":["17","2"],"speakers":["2","17"],"count":2})
 check(link.speaker_names()==PackedStringArray(["Mira"]),"Local mute suppresses self")
 link._audio({"event":"muted","value":false})
 radio.join("crew",true);link._audio({"event":"ready"})
 check(link.frames[-2][1].channel_id==null and link.frames[-1][1].channel_id=="704" and link.muted and link.speakers.is_empty(),"Same pilots, different channel. Leave before joining muted.")
 check(link.requests.all(func(row):return not row[1].ends_with("/ring")),"Radio never rings contacts")
 link._audio({"event":"participants","people":["2","89"],"speakers":["89"],"count":2})
 check(not link.voice and not link.speakers and not radio.active,"Unexpected listener")
 radio.join("party");link._audio({"event":"ready"})
 radio.update(members.slice(0,2),now)
 check(link.voice=="703","Dropping crew keeps party voice")
 radio.update([],now)
 check(not link.voice and not radio.active and link.muted,"Disband disconnects")
 radio.update(members,now);radio.join("crew")
 link._audio({"event":"ready"});link._process(0)
 radio.update(members,now-radio.MAX_AGE-1);link._process(.001)
 check(not link.voice,"No indefinite voice after stale roster")
 radio.update(members,now);link.interrupt=true;radio.join("party")
 check(not link.voice and not radio.pending,"Stale reply after roster loss")
 link.interrupt=false
 var guest=members.duplicate(true)
 for row in guest:row.me=not row.me
 link.account="17";radio.update(guest,now)
 var before=link.requests.size()
 radio.join("crew",true)
 check(link.requests.size()==before,"Guests cannot create")
 link.channels=[{"id":"704","owner_id":"2","type":3,"name":"Egregore · Crew","recipients":[{"id":"2"}]}]
 radio.join("crew")
 check(link.voice=="704","Guest joins captain's room")
 link._dispatch("CHANNEL_RECIPIENT_ADD",{"channel_id":"704"})
 check(not link.voice,"Changed Fluxer participants")
 link.reset();check(not radio.teams and not radio.rooms and not link.present,"No retained roster")
 link.queue_free();await process_frame
 await _worker_leave()
 print("FIELD RADIO: ","PASS" if errors.is_empty() else str(errors))
 quit(0 if errors.is_empty() else 1)
