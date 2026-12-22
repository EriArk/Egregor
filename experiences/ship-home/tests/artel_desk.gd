# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var shots:=OS.get_environment("ARTEL_SHOTS")
var issues:=0
var h
var pc
var w

func check(ok:bool,why:String) -> void:
 if not ok:issues+=1;push_error(why)

func snap(label:String) -> void:
 if shots=="":return
 for i in 4:await process_frame
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(shots+"/"+label+".png")==OK,"Screenshot "+label)

const Fleet=preload("res://scripts/fleet.gd")
func pick(key:String,execute:=false) -> bool:
 var i:int=pc.items.find_custom(func(r):return r.id==key)
 if i<0:
  check(false,"Missing "+key+" / "+str(pc.items.map(func(r):return r.id)));return false
 pc.select(i)
 check(pc.action.visible and not pc.action.disabled,"Blocked "+key+" "+pc.notice.text)
 if execute:pc.activate()
 return true

func _initialize() -> void:run.call_deferred()
func run() -> void:
 h=load("res://main.tscn").instantiate()
 if shots!="":h.staged_start=true;h.hide()
 root.add_child(h)
 while not h.cabin_ready:await process_frame
 h.show()
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://artel-"+str(Time.get_ticks_usec())
 h._load_profile("local");h._pause(false)
 await process_frame
 h.training.dismiss_intro()
 var f=h.flight
 f.reset(9);h.store.berth=9
 pc=h.computer;w=f.avionics.world
 var c=w.company
 h.store.parked.bison=Fleet.build_order(h.store,0)
 w.pay_local(0,60)
 pc.open(pc.BUSINESS,0)
 pick("company",true)
 check(pc.page==pc.COMPANY,"Ship computer entry")
 pick("open/0",true)
 if c.book.is_empty():h._finish_exit(1);return
 pick("self/10")
 await snap("order")
 pick("pilot")
 await snap("office")
 pick("pilot",true)
 pick("hand",true)
 pick("Deposit",true)
 pick("Deposit",true)
 pick("cap",true)
 pick("staff/10",true)
 var start:int=w.now
 if shots=="":
  for i in 78:await physics_frame
 else:w.advance(1,0)
 check(w.now>start,"Open desk advances the shift")
 w.advance(36-(w.now-start),0);pc.update_dispatch()
 if not pick("dispatch"):h._finish_exit(1);return
 await snap("flight")
 # Fail the write after funding and ensure both ledgers recover.
 var before:Dictionary=w.snapshot()
 var previous:Array=h.rows
 h.rows=[{}]
 pc.activate()
 h.rows=previous
 check(w.snapshot()==before and c.assigned()=="","Failed write cannot spend or release the hull")
 pick("dispatch",true)
 if c.assigned()=="":h._finish_exit(1);return
 check("company" in Fleet.switch_block(pc,"bison"),"Shipyard interlock")
 check(not h.store.valid_assignment({}),"Active assignment needs its registered hull")
 check(not h.store.valid_assignment({"bison":Fleet.build_order(h.store,2)}),"No change to hired hull’s return berth")
 var pos:Vector3=f.location
 f.location=c.track(w,0).from
 f.traffic.update_models()
 check(f.traffic.models.has(f.traffic.COMPANY_ID),"Bison visible next to captain")
 f.location=pos
 pc.leave_page()
 check(pc.page==pc.BUSINESS,"Back to Business")
 pc.close()
 f.traffic.update_models()
 var helm=h.instruments
 helm.open("Contacts")
 var i:int=helm.rows().find_custom(func(r):return r[2]==f.traffic.COMPANY_ID)
 check(i>=0,"Pilot stays on scope beyond visual range")
 if i>=0:
  helm.cursor=i;helm.activate()
  helm.cursor=helm.rows().find_custom(func(r):return r[2]=="company_run")
  if helm.cursor>=0:helm.activate()
  check(pc.visible and pc.page==pc.COMPANY,"Transponder links directly to run")
  pc.close()
 h._load_profile("other")
 check(f.avionics.world.company.book.is_empty(),"Another owner cannot see the company")
 h._load_profile("local")
 w=f.avionics.world;c=w.company
 check(c.assigned()=="bison" and h.store.writable,"Company restored with actual parked hull")
 if c.assigned()=="":h._finish_exit(1);return
 pc.open(pc.COMPANY,0)
 w.advance(7,0);pc.update_dispatch()
 pick("flight",true)
 w.advance(10,0)
 check(c.assigned()=="" and c.book.order.stage=="ready","Recalled to yard")
 pc.refresh()
 pick("carry",true)
 f.reset(0);h.store.berth=0
 check("cold locker" in Fleet.change(pc,"bison") and h.store.model==Fleet.HOME,"Personal locker stays with the hull")
 f.reset(13);h.store.berth=13
 pc.refresh()
 pick("deliver",true)
 check(c.book.sold==2 and c.book.order.is_empty(),"Personal delivery after recall")
 pc.select(pc.items.size()-1)
 await snap("journal")
 h._load_profile("cleanup")
 if not issues:print("PASS: desk, personal delivery, pilot model, recall, failed save and profile isolation")
 h._finish_exit(1 if issues else 0)
