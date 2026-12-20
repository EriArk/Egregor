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
 var course:int=a.target
 var pin:String=ship.store.tracked_job
 click_item(pc.action);click_item(pc.action)
 check(w.record.post.loaf.step==1 and pc.action.text=="Open journal","Explicit acceptance")
 await snap("course")
 click_item(pc.action)
 var j=ship.menu.journal
 check(ship.paused and j.pages[j.index].key=="letter/loaf" and j.actions[1].text=="Route","Open exact assignment")
 check(a.target==course and pin=="" and ship.store.tracked_job=="letter/loaf","First letter gets a pin but no course")
 click_item(j.actions[0]);check(ship.store.tracked_job=="","The letter can be hidden")
 click_item(j.actions[0])
 check(ship.store.tracked_job=="letter/loaf","Track accepted letter")
 await frame("post-job")
 click_item(j.actions[1])
 check(a.target==course and j.mode=="route","Preview without plotting")
 click_item(j.actions[0])
 check(a.arrival_target==14 or a.target==14,"Correct next port")
 ship.menu.back()
 check(pc.page==pc.REPLY and not ship.paused,"Return to the same invitation")
 pc.leave_page()
 check(pc.page==pc.CONTACTS and pc.items.size()==1 and pc.index==0,"No distant invitation in local contacts")
 pc.close()
 f.reset(f.Regions.BERTH_CONTACT.find(14));ship.store.berth=f.berth
 ship._pause(true);ship.menu.open_journal()
 var letter=j.letter
 click_item(j.actions[1])
 check(letter.visible and ship.paused and letter.choice==0,"Reply stays over the journal")
 click_item(letter.options[1]);press(JOY_BUTTON_RIGHT_SHOULDER)
 check(letter.choice==1 and ship.menu.page=="journal" and j.tab==j.ACTIVE,"Popup keeps the journal in place")
 await frame("post-choices")
 click_item(ship.menu.strip.tabs[0])
 check(not letter.visible and ship.menu.page=="journal","A tap outside dismisses only the loose sheet")
 press(JOY_BUTTON_B)
 press(JOY_BUTTON_A)
 check(not letter.visible and j.selected==1 and w.record.post.loaf.step==1,"Back to Open letter without replying")
 check(ship.store.tracked_job=="letter/loaf" and not w.record.post.loaf.has("path"),"Cancelling the pending reply preserves the pin and leaves the choice open")
 ship._pause(false)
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
 pc.close()
 f.reset(f.Regions.BERTH_CONTACT.find(8));ship.store.berth=f.berth
 ship.walker.walking=true
 ship._pause(true);ship.menu.open_journal()
 check(j.pages[j.index].key=="letter/loaf" and j.actions[1].text=="Open letter","Arrived at the chosen port")
 click_item(j.actions[2]);click_item(j.actions[0])
 check(not w.record.post.loaf.has("withdrawn"),"Keep job cancels abandon")
 click_item(j.actions[2]);click_item(j.actions[1])
 check(w.record.post.loaf.withdrawn and ship.store.tracked_job=="" and j.pages.is_empty(),"Abandon removes just this job")
 click_item(j.later)
 check(j.pages.size()==1 and j.actions[0].text=="Resume","Declined letter available in For later")
 await frame("post-later")
 click_item(j.actions[0])
 check(j.tab==j.ACTIVE and j.pages[j.index].goal==8 and w.record.post.loaf.path==1,"Resume at exact step from journal")
 click_item(j.actions[2]);click_item(j.actions[1])
 ship._pause(false)
 pc.open(pc.LETTERS,0)
 pc.select(pc.items.find_custom(func(r):return r.get("key")=="loaf"));pc.activate()
 check(pc.action.text=="Resume" and w.record.post.loaf.path==1,"Choice kept on the letter")
 pc.activate();pc.close()
 ship._pause(true);ship.menu.open_journal();j.select_job("letter/loaf")
 check(not w.record.post.loaf.has("withdrawn") and j.pages[j.index].goal==8,"Resume at the chosen port")
 check(ship.store.tracked_job=="letter/loaf","Resume pins the letter once, without another Track action")
 await frame("post-arrival")
 course=a.target
 press(JOY_BUTTON_DPAD_DOWN);press(JOY_BUTTON_B)
 await frames(2)
 check(letter.visible and letter.send.text=="Keep the postcard" and not pc.visible,"Gamepad opens postcard in place")
 check(w.record.post.loaf.step==2 and a.target==course,"Opening is not an answer or course change")
 await frame("post-postcard")
 click_item(letter.send)
 check(w.record.post.loaf.step==3 and not letter.visible,"Keep postcard")
 check(ship.paused and j.pages[j.index].key=="letter/loaf" and j.pages[j.index].goal==0,"Back to updated assignment")
 ship._pause(false)
 f.reset(0);ship.store.berth=0
 ship._pause(true);ship.menu.open_journal()
 click_item(j.actions[1])
 check(letter.visible and letter.send.text=="File in album","Last letter available at home")
 ship.store.writable=false;click_item(letter.send);ship.store.writable=true
 check(w.record.post.loaf.step==3 and ship.store.tracked_job=="letter/loaf" and letter.visible,"Failed write restores letter and pin")
 click_item(letter.send)
 check(ship.paused and j.tab==j.HISTORY and j.pages[j.index].key=="letter/loaf","Back to matching history")
 check(w.record.post.loaf.step==4 and ship.store.tracked_job=="","File clears the finished pin")
 await frame("post-history")
 click_item(j.actions[0]);press(JOY_BUTTON_DPAD_RIGHT)
 check(letter.visible and letter.leaf==1 and letter.sheets.size()==4,"Read only the first ending")
 await frame("post-reading")
 press(JOY_BUTTON_A)
 click_item(j.actions[1]);await frame("post-repeat")
 var funds:int=w.captain_credits
 ship.store.writable=false;click_item(j.actions[1]);ship.store.writable=true
 check(w.replays.is_empty() and j.tab==j.HISTORY,"Failed replay booking rolls back")
 click_item(j.actions[1]);click_item(j.actions[1])
 check(j.tab==j.ACTIVE and j.pages[j.index].get("replay",false),"Start replay from the same story")
 check(w.record.post.loaf.path==1 and w.captain_credits==funds,"No upfront reward or ending change")
 ship._pause(false)
 # A passenger can answer without moving the private ship.
 ship.store.shore_berth=f.Regions.BERTH_CONTACT.find(14);ship.outside=true
 ship._pause(true);ship.menu.open_journal();j.select_job("letter/loaf")
 click_item(j.actions[1]);press(JOY_BUTTON_B)
 check(w.replays["letter/loaf"].path==0 and f.berth==0 and j.pages[j.index].goal==15,"A different answer on shore")
 check(j.Entries.route_problem(ship,j.pages[j.index])!="","No remote course for the ship left behind")
 ship._pause(false);ship.store.shore_berth=-1;ship.outside=false
 for port in [15,0]:
  f.reset(f.Regions.BERTH_CONTACT.find(port));ship.store.berth=f.berth
  ship._pause(true);ship.menu.open_journal();j.select_job("letter/loaf")
  click_item(j.actions[1])
  if port==0:
   ship.store.writable=false;click_item(letter.send);ship.store.writable=true
   check(w.captain_credits==funds and letter.visible and not w.record.post.loaf.has("both"),"Unpaid replay on failed save")
  click_item(letter.send)
  if port==15:ship._pause(false)
 check(w.replays.is_empty() and w.captain_credits==funds+12 and w.record.post.loaf.path==1,"Only one reward and original ending")
 check(not w.Replay.answer(w,"loaf",3,-1,0) and w.captain_credits==funds+12,"No second payment")
 click_item(j.actions[0])
 check(letter.sheets.size()==7 and letter.sheets[2][0]=="A spool of oven noise" and letter.sheets[5][0]=="A floury recipe","Both postcards remain readable")
 press(JOY_BUTTON_A);ship._pause(false)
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
 check(pc.page==pc.SIGNALS and pc.receiver.scanning() and w.orbital.job.get("id")==id,"Return to the receiver")
 check(a.target==target and ship.store.tracked_job==(bookmark if bookmark!="" else id),"Preserve the prior pin or follow the accepted radio call")
 check(not preload("res://scripts/journal_entries.gd").find(ship,id).is_empty(),"Accepted work appears in Journal")
 pc.close();pc.open(pc.SIGNALS,0)
 check(pc.items[pc.index].id=="lark","Lark still waiting")
 pc.activate()
 check(ship.menu.journal.pages[ship.menu.journal.index].key=="call/lark","Rescue opens its own journal page")
 ship.menu.back()
 check(pc.page==pc.SIGNALS and pc.visible and not ship.paused,"Return to receiver")
 pc.close()
 ship.free()
 if shots!="":
  # Let the renderer retire the transient views before shutting down the test.
  await RenderingServer.frame_post_draw
  await RenderingServer.frame_post_draw
 print("PORT STORIES: ","PASS" if failures.is_empty() else failures)
 quit(int(not failures.is_empty()))
