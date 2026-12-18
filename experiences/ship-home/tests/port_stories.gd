# SPDX-License-Identifier: GPL-3.0-or-later
extends "terminal_cards.gd"
## One isolated captain. Drive the same buttons as the terminal and receiver.
var pc

func snap(label:String):
 if pc.instrument==pc.album:
  for button in pc.album.buttons:
   if button.visible:check(pc.album.P.SHELF.encloses(button.get_rect()),label+" shelf")
  if pc.action.visible:check(pc.action.get_rect()==pc.album.P.ACTION,label+" action")
 await frame("post-"+label)

func run()->void:
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 ship.store.directory="user://post-"+str(Time.get_ticks_usec())
 ship._load_profile("trial");await frames(7);ship._pause(false);ship.training.dismiss_intro()
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 pc=ship.computer
 var f=ship.flight
 var a=f.avionics
 var w=a.world
 f.reset(0);ship.store.berth=0
 pc.open_terminal();pc.open_service("people")
 check(pc.items[0].id=="staff" and pc.items[1].key=="loaf","Local story beside the representative")
 await snap("contacts")
 press(JOY_BUTTON_DPAD_DOWN);press(JOY_BUTTON_B)
 check(pc.page==pc.REPLY and pc.action.text=="Accept" and w.record.post.is_empty(),"Direct invitation, no automatic acceptance")
 await snap("invitation")
 press(JOY_BUTTON_A)
 check(pc.page==pc.CONTACTS and pc.index==1,"Back to local contact")
 click_item(pc.action);click_item(pc.action)
 check(w.record.post.loaf.step==1 and pc.action.text=="Set course","Explicit acceptance")
 await snap("course")
 click_item(pc.action)
 check(a.arrival_target==14 or a.target==14,"Correct next port")
 pc.leave_page()
 check(pc.page==pc.CONTACTS and pc.items.size()==1 and pc.index==0,"No distant invitation in local contacts")
 pc.close()
 f.reset(f.Regions.BERTH_CONTACT.find(14));ship.store.berth=f.berth
 pc.open(pc.LOGBOOK,0)
 var original:int=pc.items.find_custom(func(r):return r.get("letter")=="inbox")
 pc.select(original);pc.activate()
 check(pc.items[pc.index].key=="loaf","Continue here first")
 press(JOY_BUTTON_DPAD_RIGHT);check(pc.index==4,"Page forward")
 press(JOY_BUTTON_DPAD_LEFT);check(pc.index==0,"Page back")
 await snap("inbox")
 pc.activate();click_item(pc.album.buttons[1])
 check(pc.album.target==pc.Mail.Post.place(8) and w.record.post.loaf.step==1,"Preview destination without answering")
 await snap("reply")
 press(JOY_BUTTON_B);press(JOY_BUTTON_A)
 check(pc.page==pc.LETTERS and pc.items[pc.index].key=="loaf" and w.record.post.loaf.path==1,"Same story after sorting")
 pc.leave_page()
 check(pc.page==pc.LOGBOOK and pc.index==original,"Back to the same log entry")
 pc.close();f.reset(0);ship.store.berth=0
 pc.open(pc.SIGNALS,0);check(pc.items[0].id=="quiet" and not pc.action.visible,"Empty receiver")
 await snap("idle")
 var sender:int=w.R.ENVOY
 a.received_from=sender;a.received_waypoint=15
 pc.refresh()
 var before:int=a.target
 press(JOY_BUTTON_DPAD_UP)
 check(pc.action.text=="Track ship" and a.target==before,"Select the sender without plotting")
 await snap("plan")
 w.calls.restore({"0":{"cycle":int(w.now/w.calls.PERIOD),"status":"decoded"}});pc.ticket_second=-1;pc.update_dispatch()
 check(pc.items[pc.index].id=="transmission" and pc.action.text=="Track ship","New call preserves sender selection")
 w.calls.restore({});pc.ticket_second=-1;pc.update_dispatch()
 check(pc.action.text=="Track ship","Lost call preserves sender selection")
 click_item(pc.action);check(a.target==sender,"Track the sending ship")
 click_item(pc.receiver.targets[1])
 check(pc.action.text=="Track destination" and a.target==sender,"Mouse previews the destination")
 press(JOY_BUTTON_B)
 check(a.target==15 or a.arrival_target==15,"Track the received waypoint")
 a.received_from=-1;a.received_waypoint=-1
 w.calls.restore({"0":{"cycle":int(w.now/w.calls.PERIOD),"status":"decoded"}});pc.refresh()
 var id:String=pc.items[0].id_check
 check(pc.action.text=="Accept" and not pc.action.disabled,"Review a call")
 await snap("offer")
 a.enabled[2]=false;pc.activate()
 check(pc.action.disabled and w.orbital.job.is_empty(),"No booking after sensor shutdown")
 a.enabled[2]=true;pc.refresh();w.rescue_story="answered";pc.refresh()
 await snap("calls")
 var target:int=a.target
 var bookmark:String=ship.store.tracked_job
 pc.activate()
 check(pc.page==pc.LOGBOOK and pc.items[pc.index].id_check==id and pc.action.text=="Open journal","Open the exact accepted work")
 check(a.target==target and ship.store.tracked_job==bookmark,"No automatic tracking")
 pc.activate()
 check(ship.menu.journal.pages[ship.menu.journal.index].key==id,"Jump to the exact journal page")
 ship.menu.back();pc.close();pc.open(pc.SIGNALS,0)
 check(pc.items[pc.index].id=="lark","Lark still waiting")
 pc.activate()
 check(ship.menu.journal.pages[ship.menu.journal.index].key=="call/lark","Rescue opens its own journal page")
 ship.menu.back()
 check(pc.page==pc.SIGNALS and pc.visible and not ship.paused,"Return to receiver")
 pc.close()
 print("PORT STORIES: ","PASS" if failures.is_empty() else failures)
 quit(int(not failures.is_empty()))
