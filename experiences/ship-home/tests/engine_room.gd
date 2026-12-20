# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var failures:Array[String]=[]
var home
var out:=OS.get_environment("ENGINE_SHOTS")
func check(value:bool,why:String) -> void:
 if not value:failures.append(why);push_error(why)
func press(button:int) -> void:
 for down in [true,false]:
  var e:=InputEventJoypadButton.new();e.button_index=button;e.pressed=down;root.push_input(e,true)
func tick() -> void:
 # physics_frame fires before the ship applies that frame's inputs.
 await physics_frame;await physics_frame
func shot(name_value:String,interior:bool,eye:Vector3,focus:Vector3) -> void:
 if out.is_empty():return
 var camera:=Camera3D.new();home.add_child(camera);home.Exterior.configure_camera(camera,interior)
 camera.position=eye;camera.fov=64 if name_value=="workshop" else 56;camera.look_at(focus);camera.make_current()
 home.walker.hide()
 for layer in home.find_children("*","CanvasLayer",true,false):layer.hide()
 for i in 2:await process_frame
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(out+"/"+name_value+".png")==OK,"Capture "+name_value)
 camera.free();home.walker.show();home.walker.camera.make_current()
 for layer in home.find_children("*","CanvasLayer",true,false):layer.show()

func check_fittings(plant) -> void:
 var lower=home.service_meshes
 var upper=home.salon_meshes
 var drive:MeshInstance3D=lower.get_node("PortHousing")
 var seat:MeshInstance3D=upper.get_node("PilotSeat/SeatHardware")
 check(drive.mesh==lower.get_node("StarboardHousing").mesh and plant.rotors[0].mesh==plant.rotors[1].mesh,"Matching drives share stationary and moving meshes")
 check(drive.global_transform.is_equal_approx(plant.panels["port-drive"].global_transform),"Housing follows its tilted bay")
 check(seat.global_transform.is_equal_approx(home.art.helm_root.global_transform),"Lever boots follow the seat rail")
 var radius:=0.
 for point:Vector3 in plant.rotor_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
  radius=maxf(radius,Vector2(point.x,point.y).length())
 check(radius>.44 and radius<.45,"Blade tips clear the intake ring")
 var total:=0
 for item in [drive,lower.get_node("StarboardHousing"),lower.get_node("BusFittings"),lower.get_node("FuelFittings"),seat]:
  check(item.mesh.get_surface_count()==1 and item.layers==home.Exterior.CABIN_LAYER,"Single cabin surface per housing")
  var data=item.mesh.surface_get_arrays(0)
  var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
  var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
  check(not indices.is_empty() and not vertices.is_empty(),"Indexed fitting")
  total+=indices.size()/3
  for i in range(0,indices.size(),3):
   var origin:=vertices[indices[i]]
   var face:=(vertices[indices[i+1]]-origin).cross(vertices[indices[i+2]]-origin)
   if not face.is_finite() or face.length_squared()<1e-18 or face.dot(data[Mesh.ARRAY_NORMAL][indices[i]])>=0:
    check(false,"Invalid surface "+item.name+" at "+str(i));break
 print("Fixed fitting triangles: ",total)
 var paint:Color=drive.material_override.albedo_color
 home.art.shade_helm(1.)
 check(seat.material_override.albedo_color.r<paint.r and drive.material_override.albedo_color==paint,"Pilot dimmer leaves engineering bright")
 home.art.shade_helm(0.)
 check(plant.switches[1].get_node("Key").mesh==plant.switches[5].get_node("Key").mesh,"Identical mechanical keys share geometry")
 var visible_lower:bool=lower.visible
 home._service_visible(false)
 check(not drive.is_visible_in_tree(),"Hardware hides with the sealed deck")
 home._service_visible(visible_lower)

func _initialize() -> void:run.call_deferred()
func run() -> void:
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://engine-room-"+str(Time.get_ticks_usec());home._load_profile("engineer");home._pause(false)
 var deck=home.studio.service;var w=home.walker;var f=home.flight;var a=f.avionics
 var plant=home.studio.machines;var pc=home.computer;var console=pc.engineering
 await tick()
 check_fittings(plant)
 # Verify that a real breaker drives both the luminous fins and their spill,
 # while the neighbouring circuit and shared cabin colours stay independent.
 var shield=plant.circuits["shield-core"];var shift=plant.circuits["shift-core"]
 check(shield!=shift and shield!=home.art.material(plant.TEAL,true),"Isolated circuit materials")
 for lamp in plant.spill.values():
  check(home.studio.service_lights.has(lamp) and not lamp.shadow_enabled,"Lower-deck light ownership")
 var initial:=bool(a.enabled[1]);var initial_charge:=float(a.charge)
 a.enabled[1]=false;plant.animate(.15,a,home.exterior)
 var key:MeshInstance3D=plant.switches[1].get_node("Key")
 var pivot:=key.global_position
 var down:=key.global_basis
 check(shield.emission_energy_multiplier==0 and plant.spill["shield-core"].light_energy==0,"Shield off")
 var idle:float=shift.emission_energy_multiplier
 a.enabled[1]=true;a.charge=2.;plant.animate(.15,a,home.exterior)
 check(key.global_position.is_equal_approx(pivot) and not key.global_basis.is_equal_approx(down),"Key rotates on its own fixed axle")
 check(idle>0 and shift.emission_energy_multiplier>idle and shield.emission_energy_multiplier>0 and plant.spill["shield-core"].light_energy>0,"Shift charge and shield return")
 a.charge=initial_charge;a.enabled[1]=initial;plant.animate(.15,a,home.exterior)
 await shot("cradles",true,Vector3(-1.68,-1.10,1.71),Vector3(-1.48,-1.64,-2.50))
 await shot("generators",true,Vector3(-1.7,-1.16,1.34),Vector3(-4.97,-1.64,3.45))
 await shot("engines",true,Vector3(-0.63,-1.23,1.83),Vector3(0,-1.57,5.67))
 await shot("port",true,Vector3(2,-1.20,2.72),Vector3(-1.6,-1.56,5.91))
 await shot("workshop",true,Vector3(-2.20,1.56,3.98),Vector3(-3.04,1.02,1.23))
 await shot("manifold",true,Vector3(1.85,-1.12,2.36),Vector3(4.6,-1.53,4.32))
 await shot("bench",true,Vector3(-1.75,1.58,1.91),Vector3(-4.91,1.10,1.23))
 await shot("cabin",true,Vector3(0.86,1.45,4.56),Vector3(-0.47,1.41,-1.12))
 await shot("galley",true,Vector3(-1.03,1.58,-2.47),Vector3(-0.23,1.17,1.85))
 var stock:Dictionary=home.avatar_client.inventory
 home.avatar_client.inventory={"queue":{"ready":{"pigment.rose":{}},"running":{"material.Empty":{}}}}
 plant.workshop_status(home.fabricator)
 check(plant.printing and plant.fabrication[1].text=="1 READY","Casing prints while pigment is ready in refinery")
 home.avatar_client.inventory=stock;plant.workshop_status(home.fabricator)
 check(not plant.printing and plant.fabrication[0].text=="FABRICATOR","No phantom workshop jobs")
 for station in ["port-drive","starboard-drive","switchboard","fuel-loop"]:
  var bay:Node3D=plant.panels[station]
  var pos:Vector3=deck.targets[station]+bay.global_basis.z*0.54
  pos.y=home.Art.LOWER_Y+0.065
  check(w.safe_deck(pos),"No collision at "+station)
  w.position=pos;w.velocity=Vector3.ZERO
  for i in 10:await physics_frame
  check(home._station()==station and w.is_on_floor(),"Walk to "+station)
  press(JOY_BUTTON_X)
  check(pc.visible and console.visible and console.station==station and root.disable_3d==(station=="switchboard"),"Open "+station)
  if station=="fuel-loop":
   var last:int=f.berth
   a.fuel=55;f.mode=f.Mode.FLYING
   press(JOY_BUTTON_RIGHT_SHOULDER)
   check(a.fuel==55 and not console.can_service(),"In-flight refuel blocked and shortcut hidden")
   f.mode=f.Mode.BERTH
   for i in f.BERTHS.size():
    if a.CATALOG[f.Regions.BERTH_CONTACT[i]].kind=="station":f.berth=i;break
   check(console.fuel_blocker()=="Need 1 credit" and not console.can_service(),"No fuel shortcut without credit")
   press(JOY_BUTTON_RIGHT_SHOULDER)
   check(a.fuel==55 and console.note=="","Blocked input does not submit a payment")
   a.world.pay_local(0,3)
   check(console.can_service() and console.fuel_preview(pc.wallet.quote("fuel"))=="55.0 → 67.0 / 100","Preview the affordable fill")
   if out!="":
    await tick();await RenderingServer.frame_post_draw
    check(root.get_texture().get_image().save_png(out+"/fuel-quote.png")==OK,"Fuel quote")
   press(JOY_BUTTON_RIGHT_SHOULDER)
   check(a.fuel==55 and pc.wallet.total()==3 and not console.local.offer.is_empty(),"Review the exact fuel quote before payment")
   press(JOY_BUTTON_A)
   check(pc.visible and a.fuel==55 and console.local.offer.is_empty(),"Cancel without spending")
   press(JOY_BUTTON_RIGHT_SHOULDER);press(JOY_BUTTON_B)
   check(a.fuel==67 and pc.wallet.total()==0 and not console.can_service(),"Actual fuel matches preview")
   a.world.pay_local(0,pc.wallet.service_price("fuel"))
   a.missiles=1
   press(JOY_BUTTON_RIGHT_SHOULDER);press(JOY_BUTTON_B)
   check(a.fuel==a.TANK and home.store.systems.fuel==a.TANK and a.missiles==1,"Buy fuel without buying missiles")
   check(console.fuel_blocker()=="Tank full" and not console.can_service(),"No empty purchase after refuelling")
   f.berth=last
  if station=="switchboard":
   press(JOY_BUTTON_DPAD_DOWN);press(JOY_BUTTON_DPAD_RIGHT)
   check(a.pips[1]==3 and a.pips.reduce(func(x,y):return x+y)==6,"Allocation is shared with the helm")
   if out!="":
    await tick();await RenderingServer.frame_post_draw
    check(root.get_texture().get_image().save_png(out+"/systems-panel.png")==OK,"Engineering console")
   press(JOY_BUTTON_DPAD_DOWN);press(JOY_BUTTON_DPAD_DOWN)
   var load_before:int=a.reactor_draw()
   press(JOY_BUTTON_B)
   check(console.armed and a.enabled[0],"No accidental isolation")
   press(JOY_BUTTON_A)
   check(not console.armed and pc.visible and a.enabled[0],"Cancel isolation")
   press(JOY_BUTTON_B);press(JOY_BUTTON_B)
   check(not a.enabled[0] and a.reactor_draw()==load_before-4 and not home.store.systems.modules[0],"Docked change persists")
   plant.animate(.15,a,home.exterior)
   check(plant.drive_lamp.emission==plant.RED,"Isolated drive rings turn red")
   press(JOY_BUTTON_B)
   plant.animate(.15,a,home.exterior)
   check(plant.drive_lamp.emission==plant.TEAL,"Drive rings follow reconnection")
   check(a.enabled[0] and a.reactor_draw()==load_before,"Circuit reconnected")
   f.remote_helm=true
   press(JOY_BUTTON_B);press(JOY_BUTTON_B)
   check(not console.armed and a.enabled[0],"Other helm owns controls")
   f.remote_helm=false;f.mode=f.Mode.FLYING
   press(JOY_BUTTON_B);press(JOY_BUTTON_B)
   check(not console.armed and a.enabled[0],"No isolation in flight")
   f.mode=f.Mode.BERTH
  press(JOY_BUTTON_A)
  check(not pc.visible and w.walking and not root.disable_3d,"Release "+station)
 for station in ["cargo","workbench","refinery","computer","wardrobe","tank","galley","pilot"]:
  check(home.approach_station(station) and home._station()==station,"Clear approach to "+station)
 check(home.approach_station("computer"),"Return to workstation")
 press(JOY_BUTTON_X)
 pc.select(pc.items.find_custom(func(row):return row.id=="engineering"))
 press(JOY_BUTTON_B)
 check(console.visible and console.station=="computer","Same screen from upper terminal")
 press(JOY_BUTTON_A)
 check(pc.visible and pc.sheet.visible and pc.items[pc.index].id=="engineering","Back restores computer focus")
 press(JOY_BUTTON_A)
 a.fuel=39;home.exterior.set_propulsion(0.0,0.82);plant.animate(2.5,a,home.exterior)
 check(plant.rpm>180 and is_equal_approx(plant.meter.scale.y,0.39),"Drive thrust and tank reflect current flight")
 check(not plant.fields[0].visible and plant.fields.size()==4,"Field indicators follow landing support")
 a.enabled[0]=false;home.exterior.set_propulsion(1.0,0);plant.animate(3,a,home.exterior)
 check(plant.rpm==0.0 and plant.fields[0].visible,"Rotors coast to rest on isolation")
 a.enabled[0]=true;home.exterior.set_propulsion(0.,.9);plant.animate(.21,a,home.exterior)
 check(plant.drive_speed[0]>0 and plant.drive_speed[1]==0,"Port drive starts first")
 var closed:float=plant.shutters[0].rotation.x
 plant.animate(.8,a,home.exterior)
 check(plant.drive_speed[0]>plant.drive_speed[1] and plant.drive_speed[1]>0 and plant.shutters[0].rotation.x<closed,"Starboard catches up and louvers open")
 print("ENGINE ROOM: ","PASSED" if failures.is_empty() else failures);quit(0 if failures.is_empty() else 1)
