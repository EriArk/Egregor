# SPDX-License-Identifier: GPL-3.0-or-later
extends "terminal_cards.gd"
var pc

func shot(name:String):
 check(pc.instrument and pc.instrument.visible and not pc.scroll.visible and not pc.details_frame.visible,name+" uses its own instrument")
 await frame(name)

func run():
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 ship.store.directory="user://pilots-"+str(Time.get_ticks_usec())
 ship._load_profile("trial");await frames(7);ship._pause(false)
 ship.training.dismiss_intro()
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 pc=ship.computer
 var f=ship.flight
 var w=f.avionics.world
 f.reset(0);ship.store.berth=0
 pc.open_terminal();pc.open_service("people")
 check(pc.items[0].id=="staff" and pc.action.visible,"Resident on duty")
 await shot("contact")
 pc.close();pc.open(pc.SIGNALS,0)
 await shot("listening")
 w.calls.restore({"0":{"cycle":int(w.now/w.calls.PERIOD),"status":"decoded"}})
 pc.refresh()
 check(pc.items[0].has("signal_offer") and w.orbital.job.is_empty(),"Received a real packet without accepting")
 await shot("receiver")
 pc.close()
 pc.open(pc.LOGBOOK,0)
 var mail:int=pc.items.find_custom(func(r):return r.get("letter")=="inbox")
 pc.select(mail);pc.activate()
 await shot("mail")
 click_item(pc.album.arrows[1])
 check(pc.index==4 and w.record.post.is_empty(),"Next page without replying")
 click_item(pc.album.arrows[0]);pc.activate()
 check(pc.album.sender=="Iven" and pc.action.visible,"Correct author")
 pc.activate();check(pc.album.part==1,"Take up the story")
 pc.leave_page();pc.leave_page()
 check(pc.page==pc.LOGBOOK and pc.index==mail,"Return to log entry")
 pc.close()
 var fork:int=f.Regions.BERTH_CONTACT.find(14)
 f.reset(fork);ship.store.berth=fork
 pc.open(pc.LETTERS,0)
 pc.select(pc.items.find_custom(func(item):return item.key=="loaf"))
 pc.activate()
 check(pc.album.target==pc.Mail.Post.place(15),"Preview first destination")
 click_item(pc.album.buttons[1])
 check(pc.album.target==pc.Mail.Post.place(8) and w.record.post.loaf.step==1,"Preview second destination without committing")
 await shot("reply")
 pc.close()
 f.reset(0);ship.store.berth=0
 for i in 5:
  w.record.record("test"+str(i),0,["freight","passengers","field","works","freight"][i],"pilot","Lantern Station / 00"+str(i+1),0,1,1,8+i,w.now,["Supplies delivered","Passengers ashore","Sample case filed","Survey east","Cargo received"][i])
 pc.open(pc.RECORD,0);await shot("record")
 click_item(pc.service_album.arrows[1]);await shot("receipt")
 click_item(pc.service_album.filters[0])
 check(pc.index==0,"Back to totals")
 pc.close()
 var office=pc.captain_freight.office
 office.state={"phase":"works","active":{},"done":{"steel":"crew","inward":"npc","outward":"crew"},"choice":"","left":18561,"winner":"","options":{"local":0,"mail":0,"research":0},"reason":""}
 office.received=Time.get_ticks_msec()
 pc.open(pc.WORKS,0);click_item(pc.interchange.nodes[4])
 check(pc.items[pc.index].item=="catch" and office.action=="","Inspect job without reserving")
 await shot("works")
 office.state.phase="ballot"
 for task in pc.TransitDesk.JOBS:office.state.done[task]="you"
 office.state.options={"local":4,"mail":1,"research":5}
 pc.index=0;pc.refresh();click_item(pc.interchange.nodes[1])
 check(pc.items[pc.index].item=="research" and office.action=="" and pc.action.visible,"No vote before confirmation")
 await shot("ballot")
 w.corridor="local";office.state.phase="open";office.state.winner="local"
 pc.index=0;pc.refresh();click_item(pc.interchange.nodes[1])
 check(pc.items[pc.index].traffic==1,"Linden island service")
 pc.select(0);click_item(pc.interchange.nodes[1])
 await shot("network")
 w.corridor="";office.state={};pc.close()
 ship._outside(true)
 var room=f.station_rooms[0]
 ship.walker.global_position=room.to_global(Vector3(room.concourse.LIFT.x,.06,room.concourse.LIFT.y))
 await frames(3);pc.portable=true;pc.open(pc.PORT_MAP,0)
 check(pc.wayfinder.keys.size()>1,"Walking plan stops")
 await process_frame
 click_item(pc.wayfinder.pins[1])
 await shot("lantern")
 check(pc.index==pc.wayfinder.keys[1] and room.concourse.destination=="","Map pin only previews")
 pc.close()
 f.reset(1);ship.store.berth=1
 pc.open(pc.THROUGH,0);pc.activate()
 await shot("orchard")
 pc.close()
 f.reset(10);ship.store.berth=10;pc.open_terminal();pc.desk_key="delegation/0";pc.open(pc.LOCAL,0)
 await shot("delegates")
 pc.close()
 f.reset(f.research_berth);ship.store.berth=f.research_berth
 pc.open_terminal();pc.desk_key="sky_index";pc.open(pc.LOCAL,0)
 await shot("observatory")
 await process_frame
 var previous_target:int=f.avionics.target
 check(pc.wayfinder.keys.size()==pc.items.size(),"Each regional port has a pin")
 for i in pc.wayfinder.keys.size():
  var pin:Button=pc.wayfinder.pins[i]
  check(Rect2(99,198,587,396).encloses(pin.get_rect()),"Port label stays inside map")
  for j in i:check(not pin.get_rect().intersects(pc.wayfinder.pins[j].get_rect()),"Independent port hit areas")
  click_item(pin)
  check(pc.index==pc.wayfinder.keys[i] and f.avionics.target==previous_target,"Preview port without changing course")
  for j in i:check(pc.wayfinder.points[i].distance_to(pc.wayfinder.points[j])>100,"Separate overlapping ports")
 pc.close()
 f.reset(6);ship.store.berth=6
 ship.ferry_menu("field-status",true)
 check(pc.field_trip.visible and pc.field_trip.need==w.Trip.requested(w),"Field kit tracks request")
 await shot("expedition")
 pc.close()
 f.reset(1);ship.store.berth=1
 ship.ferry_menu("field-status",true)
 check(pc.items[0].id=="field-idle" and not pc.action.visible,"Empty camp directs visitors back to the lab")
 pc.close()
 check(w.Trip.start(w,"pilot") and w.Trip.land(w,w.Trip.ISLAND,"private"),"Land field team")
 ship.ferry_menu("field-status",true)
 await shot("survey")
 await process_frame
 pc.close()
 await process_frame
 ship.queue_free();await process_frame;await process_frame
 print("PORT INSTRUMENTS: ","PASSED" if failures.is_empty() else failures)
 quit(int(not failures.is_empty()))
