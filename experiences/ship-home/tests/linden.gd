# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Line=preload("res://scripts/public_line.gd")
const Desk=preload("res://scripts/transit_desk.gd")
var errors:=0
var h
var pc
var w
var f
var feed
var client
var shots:=OS.get_environment("ORCHARD_SHOTS")

func check(ok:bool,why:String) -> void:
 if not ok:errors+=1;push_error(why)

func press(key:int) -> void:
 for down in [true,false]:
  var ev:=InputEventJoypadButton.new();ev.button_index=key;ev.pressed=down;root.push_input(ev,true)

func pick(key:String) -> bool:
 var choice:int=pc.items.find_custom(func(r):return r.id==key)
 check(pc.visible and choice>=0,"Find "+key)
 if choice<0:return false
 for n in pc.items.size():
  if pc.index==choice:break
  press(JOY_BUTTON_DPAD_DOWN if choice>pc.index else JOY_BUTTON_DPAD_UP)
 check(pc.index==choice,"Focus "+key)
 return pc.index==choice

func snap(label:String) -> void:
 if shots=="":return
 for i in 5:await process_frame
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(shots+"/"+label+".png")==OK,"Screenshot "+label)

func reply(data:Dictionary) -> void:
 check(feed.ticket!="" and client.pending.get(feed.ticket,{}).get("method")=="workshop.corridor","Council RPC")
 client._packet({"id":feed.ticket,"result":data.duplicate(true)})

func setup_board() -> void:
 client.set_process(false);client.active=true;client.profile_id=h.profile
 client.boarding_authorized=true;client.dispatch_enabled=true;client.dispatch_player="pilot";client.pending.clear()
 feed=pc.captain_freight
 feed.account_id="pilot";feed.profile=h.profile;feed.site=1;feed.last_course=1
 feed.berth={"port":1,"revision":1,"departed":null};feed.ready_manifest=true
 feed.read_required=false;feed.next_poll=Time.get_ticks_msec()+180000
 feed.office.enabled=true
 feed.observe()
 var data:={"project":"orchard-v1","player_id":"pilot","phase":"works","active":{},"done":{"steel":"crew","inward":"npc","outward":"crew"},"choice":"","left":18561,"winner":"","options":{"local":0,"mail":0,"research":0},"reason":""}
 reply(data)
 press(JOY_BUTTON_X)
 if pick("transit-open"):press(JOY_BUTTON_B)
 check(pc.page==pc.WORKS,"Public works at ticket kiosk")
 feed.office.due=Time.get_ticks_msec()+180000
 await snap("works")
 if pick("transit-catch"):press(JOY_BUTTON_B)
 check(feed.office.action=="take","Reserve shore survey")
 data.active.catch={"left":7200,"wait":0,"mine":true}
 reply(data)
 if pick("transit-catch"):press(JOY_BUTTON_B)
 data.active={}
 for key in Desk.JOBS:
  if not data.done.has(key):data.done[key]="npc"
 data.done.catch="you";data.phase="ballot";data.left=52133
 data.options.local=1;data.options.research=2
 check(feed.office.action=="deliver","Confirm survey")
 reply(data)
 if pick("transit-research"):
  await snap("ballot")
  press(JOY_BUTTON_B)
 check(feed.office.action=="vote","Cast vote")
 data.options.research=3;data.choice="research"
 reply(data)
 check(pc.items[pc.index].item=="research" and not pc.action.visible,"One vote")
 feed.office.due=0;feed.observe()
 data.phase="open";data.winner="research";data.reason="plurality";data.left=0
 reply(data)
 check(w.record.count("works")==1,"Only personal work, once across council updates")
 check(w.corridor=="research" and h.lines.size()==4,"Build piers only on published result")
 if pick("transit-overview"):await snap("result")
 pc.leave_page()
 check(pc.page==pc.PASSAGE,"Back to timetable")
 client.dispatch_enabled=false;feed.reset_account();client.active=false
 check(feed.office.state.is_empty() and w.corridor=="research","No account data cached with schedule")

func walk_to(destination:Vector3) -> void:
 h.walker.yaw=0
 for i in 4:await physics_frame
 for i in 480:
  var gap:Vector3=destination-h.walker.global_position
  if Vector2(gap.x,gap.z).length()<0.45:break
  for axis in [["walk_right",gap.x],["walk_left",-gap.x],["walk_back",gap.z],["walk_forward",-gap.z]]:
   if axis[1]>0.16:Input.action_press(axis[0],minf(1,axis[1]))
   else:Input.action_release(axis[0])
  await physics_frame
 for key in ["walk_right","walk_left","walk_back","walk_forward"]:Input.action_release(key)
 for i in 6:await physics_frame
 check(h.walker.global_position.distance_to(destination)<0.8,"Walkable passage to "+str(destination)+" from "+str(h.walker.global_position))

func _initialize() -> void:run.call_deferred()
func run() -> void:
 h=load("res://main.tscn").instantiate()
 if shots!="":h.staged_start=true;h.hide()
 root.add_child(h)
 while not h.cabin_ready:await process_frame
 h.show();client=h.avatar_client;client.unavailable.disconnect(h._identity_lost);client.disconnect_host()
 h.store.directory="user://linden-"+str(Time.get_ticks_usec());h._load_profile("rider");h._pause(false)
 await process_frame
 f=h.flight;w=f.avionics.world;pc=h.computer
 f.reset(1);h.store.berth=1;h.store.systems=f.avionics.snapshot()
 w.pay_local(1,24)
 h.step_onto_pier(1)
 check(h.lines.size()==3 and pc.wallet.ticket_price(1,14)==0,"Two networks before decision")
 await setup_board()
 if pick("to-14"):
  check(pc.wallet.ticket_price(1,14)==24,"Return price")
  await snap("ticket")
  press(JOY_BUTTON_B)
 check(w.passage.get("plan")=="research" and w.captain_credits==0,"Three operators, one return ticket")
 var path:=[1,15,19,14,19,15,1]
 for i in 6:
  if w.passage.is_empty():break
  var line:=Line.route(w.passage)
  if i>0:
   if shots=="" and w.passage.phase=="transfer":
    await walk_to(h.lines[line].gate_world(h.passage_site()))
   else:h.step_onto_pier(line)
   check(h.nearby_pier()==line,"Correct transfer point "+str(i))
   press(JOY_BUTTON_X)
  if pc.action.text.begins_with("Wait"):press(JOY_BUTTON_B)
  press(JOY_BUTTON_B)
  check(Line.travelling(w.passage) and not pc.visible,"Board leg "+str(i)+" "+pc.action.text)
  if not Line.travelling(w.passage):break
  var run:=Line.voyage(w.passage)
  if line==Line.LINK:
   w.advance(run.leave+100-w.now,0);h.ferry.tick(true)
   check(h.ferry.guests.size()==2,"Research party")
   if i==1:
    check(h.store.save(h.rows),"Save aboard")
    h._load_profile("rider");h._pause(false);w=f.avionics.world
    check(w.record.count("works")==1,"Confirmed work survives reload")
    check(w.corridor=="research" and h.ferry.line_id==3 and h.ferry.is_visible_in_tree(),"Restore in transit")
    check(f.sector_nodes[1].visible and f.avionics.sector==0,"Remote shore, parked helm")
  w.advance(run.arrive-w.now,0);h.ferry.tick(true)
  press(JOY_BUTTON_BACK);pc.update_dispatch();press(JOY_BUTTON_B)
  check(h.passage_site()==path[i+1] and h.nearby_pier()==line,"Arrive leg "+str(i))
  if w.passage.get("phase")=="transfer":
   check(is_instance_valid(h.transfer_guide),"Guide to next platform")
   check(h._station()=="ferry_pier","Incoming kiosk remains usable")
   if shots=="":
    press(JOY_BUTTON_X)
    check(pc.visible and pc.action.disabled and pc.action.text.contains(Line.PIERS[h.ferry.line_id]),"Direction after transfer")
    pc.close()
   if i==1:await snap("change")
  check(w.valid_save(w.snapshot()) and f.berth==1,"Ship stayed behind")
 check(w.passage.is_empty() and h.passage_site()==1 and w.captain_credits==0,"Home again")
 h._load_profile("other");check(h.lines.size()==3 and f.avionics.world.corridor=="","No profile leak")
 if errors==0:print("PASS: council, reservation, delivery, ballot, physical return via Linden, cabin reload, six landings, profile isolation")
 h._finish_exit(1 if errors else 0)
