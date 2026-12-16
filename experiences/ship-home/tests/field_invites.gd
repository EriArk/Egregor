# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"

func run():
 h=load("res://main.tscn").instantiate()
 root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://test-crew-"+str(Time.get_ticks_usec())
 h._load_profile("trial");h._pause(false);await frames(5)
 var p=h.comms
 var c=h.crew
 p.open(false)
 p.link.account="2";p.link.state="linked";p.link.online=true
 p.link.roster([{"type":1,"id":"17","user":{"username":"Blue"}}],[])
 var inv=p.invitations
 var team=[]
 for i in 4:team.append({"kind":"crew","captain":i==0,"me":i==1,"group_id":"room","name":"Pilot "+str(i)})
 var ticket={"kind":"party","peer":"17","sent":false,"ticket":"123"}
 inv.directory.apply({"roster":[team[0].merged({"kind":"party"},true)],"tickets":[ticket]})
 check(c.seats.is_empty() and inv.previous_count==1,"Party does not unfold crew seats")
 inv.toggle();check(inv.visible and inv.section==0,"Invitation inbox")
 tap(JOY_BUTTON_RIGHT_SHOULDER);check(inv.section==1,"Independent crew page")
 inv.directory.apply({"roster":team.slice(0,2),"tickets":[]})
 check(c.seats.size()==1,"One guest unfolds nav")
 inv.directory.apply({"roster":team,"tickets":[]})
 check(not p.radio_button.visible,"Legacy directory cannot guess IDs from names")
 for i in 4:team[i].peer=["17","2","41","55"][i]
 inv.directory.apply({"roster":team,"tickets":[]})
 p.link.roster([{"type":1,"id":"17","user":{"username":"Blue"}}],[{"type":3,"owner_id":"17","name":"Egregore · Crew","id":"700","recipients":[{"id":"17"},{"id":"41"},{"id":"55"}]}])
 p.radio_button.grab_focus();tap(JOY_BUTTON_B)
 check(inv.visible and inv.section==1 and inv.tune.has_focus() and inv.tune.text.begins_with("Join Crew"),"Pad opens the crew radio")
 p.link.voice="700";p.link.radio.active="crew"
 p.link._audio({"event":"connected"})
 p.link._audio({"event":"participants","people":["2","17"],"speakers":["17"],"count":2})
 check(inv.hang.visible and inv.markers["17"].get_meta("deck_mark")[0]=="speaking","Roster shows who is speaking")
 inv.hang.grab_focus();tap(JOY_BUTTON_B)
 check(not p.link.voice and c.seats.size()==2,"Hang up leaves crew intact")
 check(inv.markers["17"].get_meta("deck_mark")[0]=="user","Hang up clears the last speaker")
 p.link.voice="700";p.link.radio.active="crew"
 p.link._audio({"event":"connected"})
 p.link._audio({"event":"participants","people":["2","17"],"speakers":["17"],"count":2})
 check(c.seats.size()==2,"Fourth uses lower bay")
 p.close();await frames(58)
 check(p.signal_strip.visible and p.signal_strip.caption=="Pilot 0" and p.signal_strip.muted,"HUD follows roster while playing")
 p.link._audio({"event":"participants","people":["2","17"],"speakers":[],"count":2})
 check(not p.signal_strip.talking,"Silence clears speaker without rebuilding contacts")
 p.link.hang_up()
 check(not p.signal_strip.visible,"HUD closes with voice")
 var n=c.net
 n.visit="capt";n.host="capt";n.members={"capt":"Captain","a":"Blue","b":"Mika","d":"Rin"}
 var left=c.NONE.duplicate();left[0]=1
 var right=c.NONE.duplicate();right[0]=2
 var lower=c.NONE.duplicate();lower[0]=3
 check(c._valid(left) and not c._valid([1]) and not c._valid([1,1,4,1,NAN,0,0,0,0,0,0,0,0]),"Bounded controls")
 c.assign({"a":left,"b":left})
 check(c.roles==["capt","a","",""] and c.duties(c.roles)==["capt","a","a","capt"],"First claim wins, combined console")
 c.assign({"b":right,"d":lower,"a":left})
 check(c.duties(c.roles)==["capt","a","b","d"],"Dedicated roles")
 var a=h.flight.avionics
 var before=a.pips.duplicate()
 c.command("a",c.POWER,0);check(before==a.pips,"No cross-seat control")
 right[1]=1;right[2]=c.POWER
 c.assign({"a":left,"b":right,"d":lower});c.assign({"a":left,"b":right,"d":lower})
 check(a.pips[0]==before[0]+1 and a.pips.reduce(func(total,x):return total+x,0)==6,"No replay of power input")
 c.assign({"b":right,"d":lower})
 check(c.duties(c.roles)[1]=="b","Engineering inherits navigation")
 check(c.command("b",c.COURSE,1)=="Course set" and a.target==1,"Real avionics")
 var camera=root.get_camera_3d()
 var result=c.command("d",c.LAUNCH,0)
 check(c.wing.active and not h.fighter.active and root.get_camera_3d()==camera,"Independent fighter launch "+result)
 if c.wing.active:
  c.wing.step(.05);lower[9]=1
  c.assign({"d":lower});c.wing.step(.05)
  check(c.wing.speed.length()>0,"Wing responds to thrust")
  c.assign({});check(c.wing.returning,"Disconnect recalls fighter")
  c.wing.finish(false)
 c.assign({"b":left,"a":right})
 check(c.roles[1]=="b" and c.roles[2]=="a","Can swap seats")
 var wire=JSON.parse_string(JSON.stringify(c._snapshot()))
 n.visit="b";n.admitted=true;n.last_snapshot=Time.get_ticks_msec()
 check(c._restore(wire) and not c._restore({"roles":[]}),"Replica validation")
 h.walker.position=Vector3(-1.31,.14,-2.1)
 check(h._station()=="crew_nav","Approachable console "+h._station())
 h._interact()
 check(c.seat==1 and c.panel.visible and h.leisure!=null,"Sit")
 check(root.get_camera_3d()==c.panel.shoulder and not h.walker.visible,"First-person at the helm")
 tap(JOY_BUTTON_B);check(c.order[1]==c.COURSE,"Gamepad confirm")
 tap(JOY_BUTTON_A);check(c.seat==0 and not h.leisure and h.walker.visible and h.walker.camera.current,"Stand and recover the external camera")
 n.admitted=false
 c.set_roster([]);check(c.seats.is_empty(),"Disband")
 h.queue_free();await process_frame
 print("FIELD INVITES: ","PASS" if errors.is_empty() else str(errors))
 quit(0 if errors.is_empty() else 1)
