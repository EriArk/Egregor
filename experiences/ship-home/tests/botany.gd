# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Garden=preload("res://scripts/botanical_garden.gd")
var failures:Array[String]=[]
var out:=OS.get_environment("SHIP_BOTANY_SHOTS")
var home
var garden
func check(ok:bool,why:String) -> void:
 if not ok:failures.append(why);push_error(why)
func frames(n:int) -> void:
 for i in n:await physics_frame
func press(button:int) -> void:
 for down in [true,false]:
  var e:=InputEventJoypadButton.new();e.button_index=button;e.pressed=down;root.push_input(e,true)
func select_flower(index:int) -> void:
 for i in Garden.BLOOMS:
  if garden.selected==index:break
  press(JOY_BUTTON_DPAD_RIGHT)
func shot(label:String) -> void:
 if out=="":return
 await process_frame;await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(out+"/"+label+".png")==OK,"capture "+label)
func _initialize() -> void:run.call_deferred()
func run() -> void:
 home=load("res://main.tscn").instantiate();root.add_child(home);garden=home.garden
 var client=home.avatar_client
 client.unavailable.disconnect(home._identity_lost);client.disconnect_host()
 home.store.directory="user://botany-test-"+str(Time.get_ticks_usec());home._load_profile("gardener")
 if out!="":await frames(52)
 home._pause(false)
 var w=home.walker
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if descriptor!="":w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor)))
 await garden.prepare_patch(true)
 var ready_count:int=garden.stems.get_child_count()
 check(garden.blossoms.is_empty() and garden.plant==-1 and not garden.visible,"Boarding does not visit the patch")
 check(garden.closeup.get_child_count()==0,"Boarding skips close-up geometry and its lamp")
 for site in [1,3,5]:
  var i:int=Garden.SITES[site]
  home.flight.reset(site);home._outside(true)
  check(garden.stems.get_child_count()==ready_count,"Reused prepared patch")
  check(garden.flower_beds[i].visible and garden.blossoms.size()==Garden.BLOOMS,"Species and bloom count")
  for species in Garden.PLANTS.size():
   for form in 2:
    var pool:Array=garden.flower_heads[species][form]
    for j in Garden.BLOOMS:
     check(pool[j].visible==(i==species and (j in garden.ripe)==bool(form)),"Only today's heads visible")
  var dest:Vector3=garden.global_position
  var route:Vector3=Vector3(dest.x,0,dest.z).normalized()
  w.yaw=atan2(-route.x,-route.z);w.position=Vector3.UP*(home.flight.GROUND_Y+0.04)+route*8.1
  await frames(2) # Resume requires neutral input before the first step.
  Input.action_press("walk_forward")
  for step in 230:
   if w.position.distance_to(dest)<1.48:break
   await physics_frame
  Input.action_release("walk_forward");await frames(10)
  check(home._station()=="garden" and w.is_on_floor(),"Walk from pad to "+Garden.SHORES[i]+" patch at "+str(dest))
  if home._station()!="garden":break
  press(JOY_BUTTON_X)
  check(garden.active and garden.view.current,"Inspect the real flower heads")
  check(garden.closeup.is_visible_in_tree() and not garden.shoots.visible,"Swap in detail only during inspection")
  var heads:Array=garden.closeup.heads
  for j in Garden.BLOOMS:
   check(heads[j].position==garden.blossoms[j].position and (heads[j].mesh==heads[garden.ripe[0]].mesh)==(j in garden.ripe),"Show today's open flowers at the actual picking points")
  var closed:=0
  while closed in garden.ripe:closed+=1
  select_flower(closed);press(JOY_BUTTON_B)
  check(garden.picked.is_empty(),"Leave closed buds alone")
  var pointer:=InputEventMouseButton.new()
  pointer.position=garden.view.unproject_position(garden.blossoms[garden.ripe[0]].global_position)
  pointer.button_index=MOUSE_BUTTON_LEFT;pointer.pressed=true;root.push_input(pointer,true)
  pointer.pressed=false;root.push_input(pointer,true)
  check(garden.picked==[garden.ripe[0]],"Click an open flower directly")
  check(not garden.ring.visible and not heads[garden.selected].visible,"Clear the clicked flower and its cursor")
  press(JOY_BUTTON_A)
  check(not garden.active and not home.store.botany.has(Garden.PLANTS[i]),"Leaving a partial harvest does not spend the bloom")
  check(not garden.closeup.visible and garden.shoots.visible,"Dismiss detail and lamp on cancel")
  press(JOY_BUTTON_X);select_flower(garden.ripe[0])
  if i==0:await shot("flowers")
  press(JOY_BUTTON_B);press(JOY_BUTTON_B)
  check(garden.picked.size()==1 and not garden.ring.visible,"One head cannot fill both slots")
  select_flower(garden.ripe[1])
  check(garden.ring.visible and heads[garden.selected].visible,"Restore cursor after moving to another flower")
  press(JOY_BUTTON_B)
  check(not garden.closeup.visible and garden.shoots.visible,"Dismiss detail and lamp on completion")
  check(not garden.active and w.visible and home.store.botany[Garden.PLANTS[i]].days.size()==1,"Save completed sample and restore camera")
  if w.motion:
   await frames(22)
   check(home.prompts.station!="garden","Hide exhausted gathering prompt")
   check(w.motion.current=="PickUp_Table" and is_instance_valid(w.sample_model) and w.sample_model.visible,"Show flower in hand")
   await shot("flower-hand-"+str(site))
   await frames(36)
   check(w.sample_model==null,"Clear temporary flower after pickup")
  press(JOY_BUTTON_X);check(not garden.active,"Cleared bed cannot be harvested twice")
 home._load_profile("other");check(home.store.botany.is_empty(),"Profile separation")
 home._load_profile("gardener");check(home.store.botany.size()==3,"All samples survive reload")
 check(home.approach_station("refinery"),"Walk to the refinery")
 await frames(12)
 press(JOY_BUTTON_X)
 for i in 24:
  if home.fabricator.visible:break
  await physics_frame
 var fab=home.fabricator
 press(JOY_BUTTON_RIGHT_SHOULDER)
 check(fab.processor and fab.page==1 and fab.print_button.disabled,"Offline fabricator displays samples and keeps them")
 if home.store.botany.size()==3:
  var today:=Garden.today()
  var player:="9bdb9bc5-5ad0-435b-97ee-c178f849adfc"
  var job:="872b73c6-5a2e-4fc1-8c67-fdee9b48c159"
  var data={"revision":"0","player_id":player,"extraction_hours":1,"prints":{},"colors":{},"stock":[]}
  var receive=func(result):client._packet({"id":str(client.serial),"result":result})
  client.supported=true;client.profile_id="gardener";client.inventory_profile="gardener";client.inventory=data
  home.sync_samples()
  check(client.pending[str(client.serial)].sample==["gardener","sunbell",today,player],"Submit original harvest identity")
  var request:int=client.serial
  client._packet({"id":str(request),"error":{"code":"backend_unavailable"}})
  receive.call(data);receive.call({"items":[],"next":null})
  check(home.store.botany.sunbell.days.size()==1,"Retain sample on error")
  home.sample_retry.stop();home.sync_samples();receive.call({"player_id":player,"item_id":job})
  data.stock=[{"kind":"botanical","sku":"sunbell","units":1}]
  receive.call(data);receive.call({"items":[],"next":null})
  check(home.store.botany.sunbell.days.is_empty() and fab.print_button.text=="Start extraction","Sample moved to inventory")
  press(JOY_BUTTON_B);press(JOY_BUTTON_B);check(client.last_action=="extract","Owned sample enables extraction")
  receive.call({"player_id":player,"job_id":job});data.stock=[]
  data.prints={"pigment.saffron":{"id":job,"quantity":1,"remaining_seconds":3600}}
  receive.call(data);receive.call({"items":[],"next":null})
  check(home.store.botany.sunbell.days.is_empty() and fab.part_label.text.contains("01:00:00"),"Confirmed timed extraction")
  await shot("fabricator")
  client.inventory.prints["pigment.saffron"].remaining_seconds=0;fab.refresh()
  check(fab.print_button.text=="Collect cartridge" and not fab.print_button.disabled,"Collect when ready")
  press(JOY_BUTTON_B);check(client.last_action=="collect_pigment","Use the existing inventory collection command")
  var garment={"id":"1ce54ade-9327-4204-bbbf-d4fd840be59b","sku":"traveller.top","colors":{}}
  data.colors={"sea-glass":{"name":"Sea glass","hex":"#479b91","finish":"satin"},"saffron":{"name":"Saffron","hex":"#dfae43","finish":"matte"}}
  data.dye_block=[];data.palette=[];data.prints={}
  data.stock=[{"kind":"pigment","sku":"saffron","units":1}]
  receive.call({"player_id":player,"item_id":job});receive.call(data);receive.call({"items":[garment],"next":null})
  check(fab.shortcut_button.visible and fab.shortcut_button.text=="Try Saffron","Collected cartridge offers its colour")
  press(JOY_BUTTON_Y)
  var dye=home.dye
  check(home.fitting.active and dye.visible and not fab.visible and not root.disable_3d,"Open the physical colour studio in one press")
  receive.call(data);receive.call({"items":[garment],"next":null})
  check(dye.colors[dye.color_index]=="saffron" and dye.garment().id==garment.id,"Preview the collected colour and exact garment after refresh")
  check(client.last_action=="collect_pigment" and client.units("pigment","saffron")==1,"Preview keeps the cartridge in inventory")
  press(JOY_BUTTON_DPAD_DOWN);press(JOY_BUTTON_DPAD_RIGHT)
  check(dye.colors[dye.color_index]=="saffron","Trying a different channel keeps the selected pigment")
  press(JOY_BUTTON_DPAD_DOWN);press(JOY_BUTTON_B);press(JOY_BUTTON_B)
  check(client.last_action=="load_dye","Insert the previewed pigment on confirmation")
  data.dye_block=["saffron"];data.palette=["saffron"];data.stock=[]
  receive.call({"player_id":player,"item_id":job});receive.call(data);receive.call({"items":[garment],"next":null})
  press(JOY_BUTTON_B)
  var order:Dictionary=client.pending_order(player)
  check(client.last_action=="apply_dye" and order.args.item==garment.id and order.args.color=="saffron","Paint targets the previewed instance and colour")
  garment.colors[order.args.channel]="saffron";data.dye_block=[]
  receive.call({"player_id":player,"item_id":garment.id});receive.call(data);receive.call({"items":[garment],"next":null})
  check(dye.buttons[3].disabled and "saffron" in client.inventory.palette,"Applied channel disables a second spend and remembers the colour")
  press(JOY_BUTTON_A);check(home.fitting.active and not dye.visible,"Back returns to wardrobe")
 print("SHIP BOTANY: ","PASSED" if failures.is_empty() else failures);quit(0 if failures.is_empty() else 1)
