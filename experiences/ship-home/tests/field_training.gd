# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var faults:Array[String]=[]
func check(ok:bool,why:String) -> void:
 if not ok:faults.append(why);push_error(why)

func _initialize() -> void:run.call_deferred()
func run() -> void:
 var home=load("res://main.tscn").instantiate();root.add_child(home)
 var client=home.avatar_client
 client.appearance_changed.disconnect(home._appearance)
 client.unavailable.disconnect(home._identity_lost);client.disconnect_host()
 home.store.directory="user://learning-"+str(Time.get_ticks_usec())
 home._load_profile("carrier");home._pause(false)
 var t=home.training
 var menu=home.menu
 t._process(.1)
 home._pause(true);menu.open_training()
 check(menu.training_tab==0 and t.section(0).size()==7,"Preserve the flight lessons")
 for i in 4:
  for down in [true,false]:
   var e:=InputEventJoypadButton.new();e.button_index=JOY_BUTTON_DPAD_RIGHT;e.pressed=down;root.push_input(e,true)
  if i<3:check(menu.training_tab==0 and menu.highlighted==i+1,"Move through adjacent cards before changing tab")
 check(menu.training_tab==1 and t.section(1).size()==7 and menu.items[0].text.contains("First contract"),"Switch to work lessons via D-pad")
 menu.begin_lesson("contract")
 var f=home.flight;var w=f.avionics.world;var pc=home.computer
 var key:String=w.jobs.keys()[0];var job:Dictionary=w.jobs[key]
 var target:int=job.dest;var origin:int=job.source
 f.reset(w.R.CONTACTS[target].site)
 pc.open_terminal();t._process(.1)
 check(t.cue[1]=="Cargo offline","Explain the device before recommending a booking")
 pc.close()
 preload("cargo_fixture.gd").fit(home)
 pc.open_terminal();t._process(.1)
 check(t.cue[1].contains("Mission board"),"Coach points to the port board")
 pc.open_deck_station("freight-"+key);t._process(.1)
 check(t.cue[1]==pc.action.text and t.cue[6],"Teach the selected consignment in the footer")
 home.store.writable=false;home.store.error="Test save failure";pc.activate()
 check(t.lesson=="contract" and not t.done.has("contract"),"No credit on rollback")
 home.store.writable=true;pc.activate()
 check(t.done.has("contract") and w.cargo_contract()==key,"Reserve via the board")
 t.begin("cargo");t._process(.1)
 var feed=pc.captain_freight
 feed.confirmed.emit("other",t.practice.lot,3)
 feed.confirmed.emit(home.profile,"unrelated",3)
 check(t.lesson=="cargo" and t.cue[2].contains(w.R.CONTACTS[origin].name),"Ignore unrelated receipts and route to supplier")
 pc.close();f.reset(w.R.CONTACTS[origin].site)
 pc.open_terminal();pc.open_service("stock");t._process(.1)
 pc.select(pc.items.find_custom(func(row):return row.id=="shipment-"+key))
 t._process(.1);pc.activate()
 check(w.manifest()==key and t.lesson=="cargo","Loading does not pay")
 pc.close();f.reset(w.R.CONTACTS[target].site);pc.open_deck_station("freight-"+key);t._process(.1)
 check(t.step==3,"Correct unloading port")
 home.store.writable=false;pc.activate();check(t.lesson=="cargo","Failed unload is not delivery")
 home.store.writable=true;pc.activate()
 check(t.done.has("cargo") and w.manifest()=="","Successful handover completes lesson")
 pc.close()
 t.begin("contract");feed.profile=home.profile
 var request={"lot":"sample","action":"reserve"}
 feed.track_order(request);feed.receipt({"stage":1,"lot":"other"})
 feed.track_order(request);feed.receipt({"error":"rejected","stage":1})
 feed.track_order(request);feed.receipt({"stage":2})
 check(t.lesson=="contract","Reject mismatched or refused dispatch replies")
 feed.track_order(request);feed.receipt({"stage":1})
 check(t.lesson=="","Credit dispatch confirmation for this request")
 for id in ["fishing","mining","refine","print","collect"]:
  t.begin(id);t._process(.1)
  check(t.visible and t.title==t.LESSONS[id][0],"Show guidance for "+id)
 t.begin("print");client.profile_id=home.profile;client.inventory={"player_id":"test"}
 for response in [{"error":{"code":"insufficient_cartridges"}},{"result":{}},{"result":{"player_id":"other","job_id":"bad"}}]:
  client._request("workshop.print",{})
  response.id=str(client.serial);client._packet(response)
  check(t.lesson=="print","Missing, foreign or failed receipt")
 client._request("workshop.print",{})
 var old:=str(client.serial)
 t.stop();t.begin("print");client._packet({"id":old,"result":{"job_id":"old"}})
 check(t.lesson=="print","Late receipt predating lesson")
 t.stop();home._load_profile("other");t._process(.1)
 check(t.done.is_empty(),"Completions belong to this pilot")
 home._load_profile("carrier");t._process(.1)
 check(t.done.has("contract") and t.done.has("cargo"),"Reload both receipts")
 home.queue_free();await process_frame
 print("FIELD TRAINING: ","PASS" if faults.is_empty() else str(faults))
 quit(0 if faults.is_empty() else 1)
