# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
const Link=preload("res://addons/avatar/comms/fluxer_link.gd")

class Fixture extends Link:
 var requests:=[]
 var frames:=[]
 var history_reply:Array=[]
 var status:=200
 func _request(method:int,path:String,body:Dictionary={},public:=false)->Array:
  requests.append([method,path,body,public])
  if path.ends_with("/channels"):return [200,{"id":"817","type":1,"recipients":[{"id":"17"}]}]
  if method==HTTPClient.METHOD_GET:return [200,history_reply.duplicate(true)]
  return [status,{"id":"724","channel_id":"817","content":body.get("content",""),"author":{"id":"2"}}]
 func _write(op:int,data):frames.append([op,data])

func run() -> void:
 var fake=Fixture.new()
 root.add_child(fake)
 fake.state="linked";fake.account="2"
 fake.expected_owner="2".sha256_text()
 check(fake.accepts("2") and not fake.accepts("10"),"Wrong pilot")
 var people=[{"type":1,"id":"17","user":{"username":"Blue"}},{"type":2,"id":"5","user":{"username":"Hidden"}}]
 var groups=[{"type":3,"id":"319","name":"Crew"},{"type":0,"id":"318"}]
 fake.roster(people,groups)
 check(fake.address_book.keys()==["17"] and fake.groups.keys()==["319"],"Only friends and group DMs")
 fake.select("17")
 fake.send_text("  Привет  ")
 check(fake.requests.size()==2 and fake.requests[1][2].allowed_mentions.parse==[] and fake.history.size()==1,"Open DM, confirmed once, no mentions")
 fake._dispatch("MESSAGE_CREATE",fake.history[0].merged({"author":{"id":"2"},"channel_id":"817","content":"Привет"}))
 check(fake.history.size()==1,"Gateway/REST delivery dedup")
 fake._dispatch("MESSAGE_CREATE",{"id":"725","channel_id":"817","content":"TrainerOS lobby\n{}","author":{"id":"17"}})
 check(fake.history.size()==1 and Link.control_frame("TrainerOS game party\n..."),"Lobby control traffic hidden")
 fake._dispatch("MESSAGE_DELETE",{"id":"724","channel_id":"817"})
 check(fake.history.is_empty(),"Deletion clears chat")
 fake.status=403;fake.send_text("blocked")
 check(not fake.posting and fake.history.is_empty() and fake.detail!="","No false success")
 fake.status=204;fake.online=true;fake.voice="17"
 fake._audio({"event":"ready"})
 check(fake.requests[-1][1]=="/channels/817/call/ring" and fake.frames[-1][0]==4 and fake.frames[-1][1].self_mute,"Start muted")
 fake._audio({"event":"connected"});fake._audio({"event":"muted","value":false})
 check(not fake.muted and not fake.frames[-1][1].self_mute,"Mic matches audio worker")
 fake.hang_up()
 check(fake.frames[-1][1].channel_id==null and fake.muted,"Hang up leaves Fluxer")
 fake._dispatch("CALL_CREATE",{"channel_id":"319","ringing":["2"]})
 var before=fake.requests.size()
 fake.voice="319";fake._audio({"event":"ready"})
 check(fake.requests.size()==before and fake.frames[-1][1].channel_id=="319","Joining existing group does not ring")
 fake.reset();check(not fake.history and not fake.groups and not fake.voice and not fake._token,"No account residue")
 fake.queue_free()
 h=load("res://main.tscn").instantiate()
 root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://test-comm-"+str(Time.get_ticks_usec())
 h._load_profile("trial");h._pause(false);await frames(5)
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if descriptor:h.walker.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor)))
 var p=h.comms
 var l=p.link
 tap(JOY_BUTTON_START)
 tap(JOY_BUTTON_LEFT_SHOULDER);tap(JOY_BUTTON_LEFT_SHOULDER)
 check(p.visible and not h.menu.visible and paused and p.enter.has_focus(),"Controller entry and initial focus")
 if descriptor:check(is_instance_valid(p.cuff),"Wrist prop follows rig")
 l.account="2";l.state="linked";l.online=true;l.roster(people,groups)
 p._focus_contact();tap(JOY_BUTTON_B)
 check(l.target=="17" and p.replies.has_focus(),"Pick a friend")
 tap(JOY_BUTTON_B)
 check(p.field.text=="On my way!" and p.ok_send.has_focus(),"Quick response only drafts")
 p.field.clear();p.field.grab_focus()
 tap(JOY_BUTTON_B);tap(JOY_BUTTON_B);tap(JOY_BUTTON_RIGHT_SHOULDER);tap(JOY_BUTTON_B)
 check(p.keys.visible and p.field.text=="qй","Pad keyboard EN / RU")
 tap(JOY_BUTTON_X);tap(JOY_BUTTON_A)
 check(p.field.text=="q" and not p.keys.visible and p.visible,"Erase and back preserve text")
 var id=h.flight.Regions.BERTH_CONTACT[12]
 var ping=p.PING+h.flight.Regions.CONTACTS[id].name
 check(p.destination(ping)==id and p.destination(ping+"?")==-1 and p.destination("https://example.invalid")==-1,"Only known atlas stops")
 p._navigate(id)
 check(h.flight.avionics.arrival_target==id or h.flight.avionics.target==id,"Message to real avionics")
 p._beacon()
 check(p.destination(p.field.text)==h.passage_site(),"Share stop drafts an atlas location")
 tap(JOY_BUTTON_A)
 check(not p.visible and h.menu.visible and paused,"Return to Start")
 tap(JOY_BUTTON_START);check(not paused,"Play resumes")
 p.clear_session();h.queue_free();await process_frame
 print("FIELD COMMS: ","PASS" if errors.is_empty() else str(errors))
 quit(0 if errors.is_empty() else 1)
