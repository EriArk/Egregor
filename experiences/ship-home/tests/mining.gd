# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Mine=preload("res://scripts/ore_outcrop.gd")
var failures:Array[String]=[]
var out:=OS.get_environment("SHIP_MINING_SHOTS")
var home
var mine

func check(ok:bool,why:String) -> void:
 if not ok:failures.append(why);push_error(why)

func frames(n:int) -> void:
 for i in n:await physics_frame

func press(button:int) -> void:
 for down in [true,false]:
  var e:=InputEventJoypadButton.new();e.button_index=button;e.pressed=down;root.push_input(e,true)

func shot(label:String) -> void:
 if out=="":return
 await process_frame;await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(out+"/"+label+".png")==OK,"Capture "+label)

func hit(mouse:=false) -> void:
 for step in 650:
  if mine.cursor.position.distance_to(mine.target.position)<0.085:
   if mouse:
    var e:=InputEventMouseButton.new()
    e.button_index=MOUSE_BUTTON_LEFT;e.pressed=true;root.push_input(e,true)
    e.pressed=false;root.push_input(e,true)
   else:press(JOY_BUTTON_B)
   return
  await physics_frame
 check(false,"Cutter reaches fracture "+str(mine.cut))

func _initialize() -> void:run.call_deferred()

func run() -> void:
 home=load("res://main.tscn").instantiate();root.add_child(home);mine=home.mine
 var client=home.avatar_client
 client.unavailable.disconnect(home._identity_lost);client.disconnect_host()
 home.store.directory="user://mining-test-"+str(Time.get_ticks_usec());home._load_profile("miner")
 home._pause(false)
 var w=home.walker
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if descriptor!="":w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor)))
 if out!="":await frames(50)
 for site in [3,5]:
  var index:int=Mine.SITES[site]
  home.flight.reset(site);home._outside(true)
  home.training._process(.1);home.training.begin("mining");home.training._process(.1)
  var dest:Vector3=mine.global_position
  var route:=Vector3(dest.x,0,dest.z).normalized()
  w.yaw=atan2(-route.x,-route.z);w.position=Vector3.UP*(home.flight.GROUND_Y+0.04)+route*8.1
  await frames(2) # Resume requires neutral input before the first step.
  Input.action_press("walk_forward")
  for step in 230:
   if w.position.distance_to(dest)<1.55:break
   await physics_frame
  Input.action_release("walk_forward");await frames(10)
  check(home._station()=="mine" and w.is_on_floor(),"Reach outcrop on foot: "+Mine.SHORES[index])
  if home._station()!="mine":break
  press(JOY_BUTTON_X);press(JOY_BUTTON_B)
  check(mine.active and mine.cut==0 and mine.help.text.contains("Missed"),"Miss leaves ore intact")
  await hit(true);check(mine.cut==1,"Click the moving cursor at the seam");press(JOY_BUTTON_A)
  check(not mine.active and w.camera.current and home.store.ore.is_empty()==(index==0),"Leaving a fracture restores exploration")
  press(JOY_BUTTON_X)
  await shot("seam" if index==0 else "magnetite")
  home.training._process(.1)
  check(home.training.lesson=="mining" and home.training.step==2,"Miss or cancellation is not a sample")
  for i in 3:await hit()
  check(home.training.lesson=="" and "mining" in home.training.done,"Credit a stored sample")
  check(not mine.active and home.store.ore.has(Mine.ORES[index]),"Three pulses yield "+Mine.ORES[index])
  if w.motion:
   await frames(22)
   check(home.prompts.station!="mine","Hide exhausted gathering prompt")
   check(w.motion.current=="PickUp_Table" and is_instance_valid(w.sample_model) and w.sample_model.visible,"Show ore in hand")
   await shot("ore-hand-"+str(site))
   await frames(36)
   check(w.sample_model==null,"Clear temporary ore after pickup")
  press(JOY_BUTTON_X);check(not mine.active,"Vein cannot pay twice")
 home._load_profile("other");check(home.store.ore.is_empty(),"Profile isolation")
 home._load_profile("miner");check(home.store.ore.size()==2,"Both ores survive reload")
 check(home.approach_station("refinery"),"Walk to the refinery")
 await frames(12)
 press(JOY_BUTTON_X)
 for i in 24:
  if home.fabricator.visible:break
  await physics_frame
 var fab=home.fabricator
 check(fab.refining() and fab.note.text.contains("Awaiting inventory sync") and fab.print_button.disabled,"Offline cargo in Cartridges")
 if home.store.ore.size()==2:
  var player:="d69c6f99-d23a-4f1f-a357-74169d4d043a"
  var job:="45a683ff-2bd0-4b36-b02e-7a9f63c26162"
  var data={"revision":"0","player_id":player,"refining_hours":2,"prints":{},"colors":{},"stock":[]}
  var receive=func(result):client._packet({"id":str(client.serial),"result":result})
  press(JOY_BUTTON_A);check(not fab.visible,"Collect away from the refinery")
  client.supported=true;client.profile_id="miner";client.inventory_profile="miner";client.inventory=data
  client.workshop_changed.emit();await frames(2)
  check(client.last_action=="store_sample","Ore sync starts without a button press")
  receive.call({"player_id":"wrong","item_id":job});check(not home.store.ore.bauxite.days.is_empty(),"Keep ore until confirmed")
  receive.call(data);receive.call({"items":[],"next":null})
  home.sample_retry.stop();home.sync_samples();receive.call({"player_id":player,"item_id":job})
  data.stock=[{"kind":"ore","sku":"bauxite","units":1}]
  receive.call(data);receive.call({"items":[],"next":null})
  home.sync_samples()
  check(client.pending[str(client.serial)].sample[1]=="magnetite","Sync the other gathered ore before using the refinery")
  receive.call({"player_id":player,"item_id":"0f2c8e1f-4445-4bff-a865-d46fd481ee51"})
  data.stock.append({"kind":"ore","sku":"magnetite","units":1})
  receive.call(data);receive.call({"items":[],"next":null})
  press(JOY_BUTTON_X)
  for i in 24:
   if fab.visible:break
   await physics_frame
  check(fab.visible and fab.refining(),"Return to the refinery");receive.call(data);receive.call({"items":[],"next":null})
  check(home.store.ore.bauxite.days.is_empty() and fab.print_button.text=="Start refining","Confirmed movement to inventory")
  home.training._process(.1);home.training.begin("refine");home.training._process(.1)
  press(JOY_BUTTON_B);press(JOY_BUTTON_B);check(client.last_action=="refine","Start refining")
  receive.call({"job_id":job});data.stock=[]
  check("refine" in home.training.done,"Refinery accepts a real sample")
  data.prints={"material.Aluminium":{"id":job,"remaining_seconds":7200,"quantity":1}}
  receive.call(data);receive.call({"items":[],"next":null})
  check(fab.part_label.text.contains("02:00:00"),"Two-hour job")
  await shot("refinery")
  client.stock["ore/bauxite"]=1;fab.refresh()
  check(fab.print_button.disabled,"Parallel refining needs an empty cartridge")
  client.stock["material/Empty"]=1;fab.refresh()
  check(not fab.print_button.disabled and fab.print_button.text=="Start extra batch","Additional batch offers shell recipe")
  data.prints["material.Aluminium"].remaining_seconds=0;fab.refresh()
  press(JOY_BUTTON_B);check(client.last_action=="collect_material","Collect cartridge")
  data.prints={}
  data.recipes={"traveller":{"top":{"Cotton":2},"boots":{"Aluminium":2},"hat":{"Aluminium":1}},"merchant":{"top":{"Steel":1}},"mage":{"top":{"Aluminium":1}}}
  data.sets={"traveller":{"costs":{"Cotton":2,"Aluminium":3},"hours":6}}
  data.print_hours={"traveller":{"boots":3,"hat":2}}
  data.stock=[{"kind":"material","sku":"Aluminium","units":1},{"kind":"blueprint","sku":"traveller","units":1},{"kind":"blueprint","sku":"merchant","units":1}]
  client.timed_prints=true
  receive.call({"player_id":player,"item_id":job});receive.call(data);receive.call({"items":[],"next":null})
  check(fab.shortcut_button.visible and fab.shortcut_button.text=="Aluminium recipes","Collected aluminium links to recipes")
  press(JOY_BUTTON_Y);receive.call(data);receive.call({"items":[],"next":null})
  check(not fab.processor and fab.available_plans==[0] and fab.available_parts==[2,3,4],"Only owned plans and server recipes using this metal")
  check(fab.part==3 and not fab.print_button.disabled,"Start on an affordable recipe")
  press(JOY_BUTTON_DPAD_LEFT)
  check(fab.part==2 and fab.print_button.disabled and fab.note.text.contains("1 Aluminium"),"Missing units are explained")
  check(fab.sources[0].is_visible_in_tree() and fab.sources[0].text=="Bauxite · Lantern Reach","Missing metal shows its local ore region")
  await shot("blueprint-ore-region")
  check(Mine.source_hint("Aluminium",1)=="Bauxite · Prism Shoal" and Mine.source_hint("Aluminium",2)=="Bauxite · Cinder Drift","Bauxite occurs in each atlas region")
  check(Mine.source_hint("Steel",0)=="Magnetite · Cinder Drift" and Mine.source_hint("Cotton",0)=="","Only mapped ores have a region")
  press(JOY_BUTTON_DPAD_RIGHT)
  check(not fab.sources[0].is_visible_in_tree(),"An affordable part clears the previous hint")
  check(fab.part==3 and not fab.print_button.disabled,"D-pad selects the affordable matching part")
  await shot("aluminium-recipes")
  press(JOY_BUTTON_B)
  check(fab.print_button.text=="Confirm" and client.last_action=="collect_material","Browsing and quoting do not start a print")
  press(JOY_BUTTON_A);press(JOY_BUTTON_DPAD_RIGHT);press(JOY_BUTTON_DPAD_RIGHT)
  check(fab.part==2,"Part navigation wraps over matching recipes only")
  data.stock=data.stock.filter(func(row):return row.sku!="traveller")
  client.refresh_workshop();receive.call(data);receive.call({"items":[],"next":null})
  check(fab.empty_catalogue and not fab.print_button.visible and fab.part_label.text.contains("No owned blueprint"),"Losing a blueprint clears the filtered selection")
  press(JOY_BUTTON_Y);check(fab.material_filter=="" and fab.available_plans==[2],"All blueprints restores the ordinary catalogue")
  press(JOY_BUTTON_A);check(fab.refining() and fab.ore_index==0,"Back returns to the source ore")
 print("SHIP MINING: ","PASSED" if failures.is_empty() else failures);quit(0 if failures.is_empty() else 1)
