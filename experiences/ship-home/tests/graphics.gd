# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Isolated Ship Home session. The desktop title suite covers the same controls.
const Video=preload("res://scripts/game_display.gd")
var out:=OS.get_environment("SHIP_CAPTURE_DIR")
var failures:=0

func check(ok:bool,reason:String) -> void:
 if not ok:failures+=1;push_error(reason)

func tap(button:int) -> void:
 for pressed in [true,false]:
  var event:=InputEventJoypadButton.new()
  event.button_index=button;event.pressed=pressed
  root.push_input(event,true)

func capture(id:String) -> void:
 if out=="" or DisplayServer.get_name()=="headless":return
 for i in 4:await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(out+"/"+id+".png")

func _initialize() -> void:run.call_deferred()

func run() -> void:
 var video=root.get_node("GameDisplay")
 if FileAccess.file_exists(video.FILE) or video.standalone or OS.get_environment("SHIP_TEST_DESCRIPTOR")=="":
  push_error("Use an empty Ship Home test profile and test descriptor");quit(1);return
 check(Video.hardware("Retroid Pocket Flip2",true)=="Low" and Video.hardware("AYN Odin 2",true)=="Medium","Reference devices")
 check(Video.hardware("AYN Odin 3",true)=="High" and Video.hardware("",false)=="","Future and unidentified hardware")
 var ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.appearance_changed.disconnect(ship._appearance)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 var appearance=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("SHIP_TEST_DESCRIPTOR")))
 appearance["profile"]="video-sample";ship._appearance(appearance);ship._pause(false)
 for i in 16:await process_frame
 print("INFO ",video.recommended," ",video.preset()," ",video.profiles.keys())
 check(video.preset()==video.recommended and video.profiles.size()==(3 if video.handheld else 4),"Device recommendation")
 check((ship.art.sun.light_cull_mask & ship.Exterior.CABIN_LAYER)==0,"No through-hull sunlight")
 check(ship.art.cabin_contacts.texture.get_width()>0 and ship.art.service_contacts.texture.get_width()>0,"Contact maps")
 check(not ship.service_meshes.visible and not ship.studio.service_lights.is_empty(),"Upper deck occlusion")
 for lamp in ship.studio.service_lights:check(not lamp.visible,"No lower light spill")
 ship._service_visible(true)
 for lamp in ship.studio.service_lights:check(lamp.visible,"Service light restored with deck")
 var air=ship.art.shafts
 check(air.lower.is_visible_in_tree(),"Visible workshop beams")
 var lamp=ship.art.work_lamps[0]
 var power:float=lamp.light_energy
 lamp.light_energy=0.;air.sync_lamps()
 check(is_zero_approx(air.plate.get_shader_parameter("fixture_gain").x) and is_zero_approx(air.beams[2][0].get_shader_parameter("gain")),"Emitter off removes beam and reflection")
 check(is_zero_approx(air.diffusers[0].emission_energy_multiplier) and air.diffusers[1].emission_energy_multiplier>1.,"Only the unpowered diffuser goes dark")
 lamp.light_energy=power;air.sync_lamps()
 check(air.plate.get_shader_parameter("fixture_gain").x>.98,"Emitter recovered")
 for fixture in air.lower.get_children()+air.upper.get_children():
  check(fixture.layers==ship.Exterior.CABIN_LAYER,"Air inside the hull only")
 ship._service_visible(false)
 check(not air.lower.is_visible_in_tree(),"Sealed service deck blocks beams")
 var stones:=ship.flight.coast.land.get_shader_parameter("pebbles") as Texture2D
 check(stones!=null and stones.get_width()==256,"Shore surface tile")
 for climate in ship.flight.climates.values():
  check(climate.ground.get_shader_parameter("pebbles")==stones,"One stone tile shared between biomes")
 var saved_quality=video.values.duplicate()
 var panes:MeshInstance3D=ship.cabin.get_node("PortholeGlass")
 check(panes.layers==ship.Exterior.CABIN_LAYER and panes.mesh.get_surface_count()==1,"Cabin glazing batch")
 check(ship.art.tank_glass.get_shader_parameter("tank")==true,"Aquarium uses inset glazing")
 var fittings=ship.art.finishes
 for pane in [ship.art.ports,ship.art.tank_glass]:
  check(pane.get_shader_parameter("grain")==fittings.MASKS,"Glazing shares the packed tile")
 for amount in [1.,0.]:
  ship.art.shade_helm(amount)
  check(is_equal_approx(fittings.stocks[fittings.Surface.HIDE].get_shader_parameter("pilot_dim"),amount),"Chair follows helm dimmer")
 var aquarium=ship.art.tank_light
 aquarium.hide();air.sync_lamps()
 check(is_zero_approx(ship.art.deck_finish.get_shader_parameter("tank_gain")) and is_zero_approx(ship.art.tank_glass.get_shader_parameter("lamp_gain")),"Aquarium spill follows fixture")
 aquarium.show();air.sync_lamps()
 check(ship.art.tank_glass.get_shader_parameter("lamp_gain")>.99,"Aquarium recovers")
 for quality in ["Basic","Standard","Full"]:
  video.values.Lighting=quality
  video.values.Particles="Normal"
  video.apply()
  check(ship.flight.shafts.detail==video.OPTIONS.Lighting.find(quality),"Sun shafts "+quality)
  check(air.upper.visible==(quality!="Basic"),"Local lights "+quality)
  check(air.dust[0].visible==(quality=="Full"),"Airborne particles "+quality)
  for finish in [ship.art.deck_finish,ship.art.service_finish,ship.flight.coast.water,ship.art.ports,ship.art.tank_glass]+fittings.stocks:
   check(finish.get_shader_parameter("light_detail")==video.OPTIONS.Lighting.find(quality),"Surface quality "+quality)
  for climate in ship.flight.climates.values():
   check(climate.ground.get_shader_parameter("light_detail")==video.OPTIONS.Lighting.find(quality),"Shore detail "+quality)
   check(is_equal_approx(climate.ground.get_shader_parameter("sea_level"),ship.flight.coast.SEA_Y),"Wet band follows sea level")
 video.values.Particles="Reduced";video.apply()
 check(not air.dust[1].visible,"Reduced particles")
 ship.art.shade_helm(1.)
 video.values=saved_quality;video.apply()
 check(not air.upper.visible,"Pilot dim persists across quality changes")
 ship.art.shade_helm(0.)
 check(air.upper.visible,"Window light returns on standing")
 var lens=Camera3D.new()
 ship.add_child(lens)
 lens.global_position=Vector3(0,-1.57,0)
 var target=Vector3(ship.Art.LIFT.x,0.,ship.Art.LIFT.y)
 lens.look_at(target)
 check(ship._shaft_in_view(lens),"Keep upper cabin when the opening is visible")
 lens.look_at(lens.global_position*2.-target)
 check(not ship._shaft_in_view(lens),"Cull the hidden upper cabin")
 lens.position=target+Vector3(0,-1.05,.45)
 lens.rotation.x=-.28;lens.rotation.y=0.
 check(not ship._shaft_in_view(lens),"Do not draw the salon through a solid ceiling")
 lens.look_at(target)
 check(ship._shaft_in_view(lens),"Look up into the real shaft")
 ship._salon_visible(false)
 check(not ship.art.helm_light.visible and not ship.art.ring_lamp.visible and not ship.salon_meshes.visible,"Upper lights retire with salon")
 ship._pause(true)
 check(ship.art.helm_light.visible and ship.art.ring_lamp.visible and ship.salon_meshes.visible and ship.service_meshes.visible,"Open both decks for photos before pausing")
 ship._pause(false)
 lens.queue_free()
 # Half a fast sample on shore cannot trigger a resolution bump in the cockpit.
 var was_outside:bool=video.exterior
 var old_percent:int=video.percent
 video.streak=5;video.sampled_at=1;video.frames=50
 video.view_changed(not was_outside)
 check(video.streak==0 and video.sampled_at==0 and video.frames==0 and video.percent==old_percent,"No stale scaling at the hatch")
 video.view_changed(was_outside)
 if video.handheld:
  var recommended=video.values.duplicate()
  video.values["Render scale"]=0;video.values["Adaptive resolution"]="30 fps";video.apply()
  check(video.percent==75,"Auto warm start")
  for i in 6:video._sample(52)
  check(video.percent==100,"Auto spends bridge headroom")
  for i in 9:video._sample(20)
  check(video.percent==60,"Auto protects frame rate")
  video.values=recommended;video.apply()
 check(not ship.desktop_input,"Integrated game retains native bindings")
 tap(JOY_BUTTON_START);tap(JOY_BUTTON_DPAD_DOWN);tap(JOY_BUTTON_B)
 var menu=ship.menu
 for i in menu.items.size()-2:tap(JOY_BUTTON_DPAD_DOWN)
 check(menu.items[menu.highlighted].text=="Graphics","Graphics reachable")
 tap(JOY_BUTTON_B);await process_frame
 var panel=menu.desktop_settings
 if not is_instance_valid(panel):push_error("Missing graphics menu");quit(1);return
 check(paused and panel.visible and not panel.tabs[4].visible,"Simple view")
 await capture("quick")
 for i in panel.fields[0].size()-1:tap(JOY_BUTTON_DPAD_DOWN)
 tap(JOY_BUTTON_B)
 check(video.values.Advanced and panel.tabs[5].visible,"Expand advanced via controller")
 await capture("advanced")
 tap(JOY_BUTTON_RIGHT_SHOULDER)
 check(panel.tab==4 and panel.lines[0].has_focus(),"Image page")
 await capture("image")
 tap(JOY_BUTTON_DPAD_RIGHT if video.values["Render scale"]==0 else JOY_BUTTON_DPAD_LEFT)
 check(video.preset()=="Custom" and is_equal_approx(root.scaling_3d_scale,video.percent*.01),"Live 3D scale")
 var edited=video.percent
 tap(JOY_BUTTON_RIGHT_SHOULDER)
 check(panel.tab==5 and ("Ambient occlusion" in panel.fields[5])==video.forward_plus,"Renderer capabilities")
 await capture("world")
 tap(JOY_BUTTON_RIGHT_SHOULDER)
 panel.lines[panel.fields[0].size()-1].pressed.emit()
 var saved:=ConfigFile.new()
 check(saved.load(video.FILE)==OK and not saved.get_value("video","Advanced") and saved.get_value("video","Render scale")==edited,"Fold without resetting custom quality")
 check(not panel.tabs[5].visible and video.preset()=="Custom","Hide manual pages")
 panel.reset.pressed.emit()
 check(video.preset()==video.recommended and not video.values.Advanced,"Recommended")
 tap(JOY_BUTTON_A)
 check(menu.page=="settings" and menu.items[menu.highlighted].text=="Graphics","Back to same row")
 tap(JOY_BUTTON_A);tap(JOY_BUTTON_A)
 check(not paused,"Resume")
 if failures==0:print("GRAPHICS: PASS")
 var closing=preload("res://scripts/ship_shutdown.gd").new()
 root.add_child(closing);closing.begin(ship,int(failures>0))
