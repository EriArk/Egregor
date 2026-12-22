# SPDX-License-Identifier: GPL-3.0-or-later
extends "terminal_cards.gd"
## Real terminal + SDK phone, synthetic Fluxer events and dispatcher snapshots.
const USERS=["Mira","Blue","Sol","Nia","Piper","Atlas"]
func run():
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 var client=ship.avatar_client
 client.unavailable.disconnect(ship._identity_lost);client.disconnect_host()
 ship.store.directory="user://handset-"+str(Time.get_ticks_usec())
 ship._load_profile("pilot");await frames(6);ship._pause(false);ship.training.dismiss_intro()
 var fixture:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if fixture:check(ship.walker.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(fixture))),"SDK pilot")
 var p=ship.comms
 var l=p.link
 var f=ship.flight
 var a=f.avionics
 f.reset(0);p.open(false)
 for i in 14:await process_frame
 check(p.visible and p.enter.has_focus(),"Start offline")
 if fixture:check(p.cuff.bone_name=="forearm.L","Band anchors on forearm")
 await frame("field-link")
 var nav=p.routes
 click_item(nav.entry)
 await frame("local")
 check(nav.visible and nav.list.get_child_count()>0 and not p.enter.visible,"Local map before chat sign-in")
 press(JOY_BUTTON_A)
 check(not nav.visible and p.enter.visible,"Return to sign-in")
 var peers=[]
 for i in USERS.size():peers.append({"id":str(17+i),"type":1,"user":{"username":USERS[i],"id":str(17+i),"discriminator":"001"+str(i)}})
 l.account="2";l.handle="Pilot";l.state="linked";l.online=true
 l.people.own_tag="Pilot#0001"
 l.roster(peers,[{"type":3,"id":"311","name":"Night shift","recipients":[]}])
 p._pick("17")
 var region_id:=12
 var id:int=f.Regions.BERTH_CONTACT[region_id]
 l.history=[{"id":"11","mine":false,"name":"Mira","text":"I found a landing spot. Meet me here?"},{"id":"12","mine":false,"name":"Mira","text":p.PING+f.Regions.CONTACTS[id].name},{"id":"13","mine":true,"name":"Pilot","text":"On my way!"}]
 l.unread["18"]=true;l.calls["19"]=true
 p.field.text="See you there";p._update()
 await frame("messages")
 click_item(p.face.hardware.get_child(1));await process_frame
 check(p.contact_scroll.scroll_vertical>0,"Left rocker scrolls through contacts")
 click_item(p.face.hardware.get_child(0))
 var target:int=a.target
 var route:int=a.route
 var pin=p.feed.find_children("*","Button",true,false)
 check(pin.size()==1,"One destination tile")
 if pin:click_item(pin[0])
 await frame("rendezvous")
 check(nav.visible and nav.category==2 and nav.selected==id and a.target==target and a.route==route,"Review does not change the course")
 press(JOY_BUTTON_B);press(JOY_BUTTON_B)
 check(a.arrival_target==id or a.target==id,"Selected stop reaches helm")
 press(JOY_BUTTON_A)
 check(p.field.text=="See you there" and p.devices.visible,"Draft survives round trip")
 nav.open(id)
 l.history.remove_at(1);p._update()
 check(nav.selected==-1 and nav.plot.disabled and nav.list.get_child_count()==0,"Removing a message invalidates the shared stop")
 nav.back()
 nav.open();nav.filter(1,12)
 await frame("crossing")
 check(nav.selected==12 and a.arrival_target!=12,"Inspect a two-jump route without setting it")
 ship.crew.bridge.guest=true;nav.tentative()
 check(nav.plot.disabled and not p._navigate(12) and a.arrival_target!=12,"Crew guests cannot overwrite the captain's course")
 ship.crew.bridge.guest=false;nav.tentative()
 click_item(p.face.hardware.get_child(3))
 nav.back()
 p.people.toggle();p.people.finish_keys(false)
 await frame("finder")
 p.people.back()
 var inv=p.invitations
 var roster=[]
 for i in 4:
  roster.append({"peer":["2","17","18","19"][i],"kind":"crew","captain":not i,"me":not i,"group_id":"flight","name":["Pilot","Mira","Blue","Sol"][i]})
 var team=roster.slice(0,2).duplicate(true)
 for row in team:row.kind="party"
 inv.directory.apply({"roster":roster+team,"tickets":[{"kind":"party","peer":"20","sent":false,"ticket":"101"}]})
 inv.toggle();inv.page(0);await frame("party")
 var ticket:Dictionary=inv.directory.tickets[0]
 var second:=ticket.merged({"peer":"21","ticket":"102"},true)
 var join=inv.rows.find_children("*","Button",true,false).filter(func(b):return b.get_meta("field_action","")=="accept101")
 check(join.size()==1,"Invitation can be selected independently")
 if join:
  join[0].grab_focus()
  inv.directory.apply({"roster":roster+team,"tickets":[second,ticket]})
  var focus=root.gui_get_focus_owner()
  check(focus and focus.get_meta("field_action","")=="accept101","Reordering retains focus by ticket")
  inv.directory.apply({"roster":roster+team,"tickets":[second]})
  check(inv.tabs[0].has_focus(),"An expired invitation cannot select another pilot")
 var c=ship.crew
 c.net.visit="one";c.net.status="Crew link"
 c.net.members={"one":"Pilot","two":"Mira","three":"Blue","four":"Sol"}
 c.roles=["one","two","three","four"]
 inv.page(1);await frame("crew")
 c.roles[1]="";inv.redraw();await frame("cover")
 inv.page(2);await frame("world")
 inv.toggle()
 l.media.set_script(preload("radio_stub.gd"))
 p.audio_panel.toggle();p.audio_panel.devices.stop()
 await frame("audio")
 p.audio_panel.toggle()
 p.close();p.clear_session();ship.queue_free();await process_frame
 print("FIELD HANDSET: ","PASS" if failures.is_empty() else failures)
 quit(int(not failures.is_empty()))
