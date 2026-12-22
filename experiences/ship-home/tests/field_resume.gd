# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"

class Radio extends "res://addons/avatar/comms/fluxer_link.gd":
 var sent:=[]
 var contacts=[{"type":1,"id":"17","user":{"username":"Sky"}}]
 var channels=[{"type":1,"id":"52","recipients":[{"id":"17"}]}]
 var status:=200
 func _request(method:int,path:String,_body:Dictionary={},_public:=false)->Array:
  assert(method==HTTPClient.METHOD_GET,"Recovery cannot ring, create or modify a channel")
  return [status,contacts if path.ends_with("relationships") else channels]
 func _write(op:int,data):sent.append([op,data])

func run():
 var l=Radio.new()
 root.add_child(l);l.media.set_script(preload("radio_stub.gd"))
 l.account="2";l.state="linked"
 var hello={"op":10,"d":{"heartbeat_interval":30000}}
 l._event(hello)
 check(l.sent[-1][0]==2,"First Identify")
 l._event({"op":0,"s":9,"t":"READY","d":{"session_id":"fixture"}})
 l._dispatch("CALL_CREATE",{"channel_id":"52"})
 l.voice="17";l._connection="here";l._audio({"event":"connected"})
 l.toggle_mic()
 check(not l.muted and l.can_speak(),"Open microphone")
 l._event({"op":7})
 check(l.voice=="17" and l.muted and not l.can_speak() and l.voice_status()=="Reconnecting","Gateway interruption keeps media but closes mic")
 l.toggle_mic();l._audio({"event":"muted","value":false})
 check(l.muted,"Late unmute refused")
 l._event(hello)
 check(l.sent[-1][0]==6 and l.sent[-1][1].seq==9 and l.sent[-1][1].session_id=="fixture","Resume same session and sequence")
 l._event({"op":0,"s":10,"t":"RESUMED","d":{}})
 check(l.can_speak() and l.muted and l.sent[-1][1].connection_id=="here" and l.sent[-1][1].channel_id=="52","Resume verifies and restores placement muted")
 l.toggle_mic();l._audio({"event":"reconnecting"})
 l._audio({"event":"reconnected"})
 check(l.muted and l.can_speak(),"No open mic after LiveKit recovery")
 l._lost();l._event(hello);l._event({"op":9,"d":false});l._event(hello)
 check(l.sent[-1][0]==2,"Expired session retries with Identify")
 l.status=503
 l._event({"op":0,"s":1,"t":"READY","d":{"session_id":"next"}})
 check(l.voice and not l.can_speak(),"Roster unavailable keeps mic closed")
 l.status=200;l._check_at=1;l._process(0)
 check(l.can_speak() and l.muted,"Restored after transient failure")
 l._lost();l.hang_up();l._event(hello)
 l._event({"op":0,"s":2,"t":"RESUMED","d":{}})
 check(not l.voice and l.sent[-1][1].connection_id=="here" and l.sent[-1][1].channel_id==null,"Offline hangup applies only to the old connection")
 l.voice="17";l._connection="other";l._audio({"event":"connected"})
 l._lost();l._event(hello)
 l._event({"op":0,"s":3,"t":"CALL_DELETE","d":{"channel_id":"52"}})
 l._event({"op":0,"s":4,"t":"RESUMED","d":{}})
 check(not l.voice,"Replay respects an ended call")
 l.voice="17";l._connection="last";l._audio({"event":"connected"})
 l._lost();l._event(hello);l.channels[0].id="99"
 l._event({"op":0,"s":5,"t":"RESUMED","d":{}})
 check(not l.voice,"Never substitute another channel for the same contact")
 l.channels=[{"type":3,"id":"92","owner_id":"2","name":"Egregore · Crew","recipients":[{"id":"17"}]}]
 l.radio.update([{"kind":"crew","captain":true,"me":true,"peer":"2","name":"Pilot","group_id":"ship"},
  {"kind":"crew","captain":false,"me":false,"peer":"17","name":"Sky","group_id":"ship"}],maxi(1,Time.get_ticks_msec()))
 l.radio.join("crew");l._connection="bridge";l._audio({"event":"connected"})
 l._lost();l._event(hello);l._event({"op":0,"s":6,"t":"RESUMED","d":{}})
 check(l.radio.active=="crew" and l.can_speak() and l.muted,"Exact crew reconnects muted")
 l._lost();l._event(hello);l.channels[0].recipients.append({"id":"42"})
 l._event({"op":0,"s":7,"t":"RESUMED","d":{}})
 check(not l.voice and not l.radio.active,"Changed crew cannot reattach")
 l.reset();l._event(hello)
 check(l.sent[-1][0]==2 and not l._pending_leave,"Logout forgets saved gateway and leave")
 l.queue_free();await process_frame
 print("FIELD RESUME: ","PASS" if errors.is_empty() else str(errors))
 quit(0 if errors.is_empty() else 1)
