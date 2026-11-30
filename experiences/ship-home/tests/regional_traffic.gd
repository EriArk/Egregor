# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## The native test clock pauses on approach and again when this hull docks.
func _initialize() -> void:
 run.call_deferred()

func until(check:Callable) -> bool:
 var end:=Time.get_ticks_msec()+60000
 while Time.get_ticks_msec()<end:
  if check.call():return true
  await process_frame
 return false

func fail(message:String) -> void:
 push_error(message)
 quit(1)

func capture(label:String) -> void:
 var dir:=OS.get_environment("FREIGHT_SHOTS")
 if dir=="" or DisplayServer.get_name()=="headless":return
 for i in 3:await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_webp(dir.path_join(label+".webp"),true,0.92)

func run() -> void:
 var home=load("res://main.tscn").instantiate()
 root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost)
 home.avatar_client.disconnect_host()
 home._load_profile("traffic-observer")
 home._pause(false)
 var f=home.flight
 var fleet=f.traffic
 var id:="npc/"+OS.get_environment("TRAFFIC_SHIP")
 var dest:int=fleet.port_id(OS.get_environment("TRAFFIC_TO"))
 if dest<0:fail("Missing destination");return
 f.reset(f.Regions.BERTH_CONTACT.find(dest))
 if not await until(func():return fleet.models.has(id) and fleet.tracks[id].status.begins_with("Inbound")):
  fail("Inbound vessel missing at destination");return
 var hull:Node3D=fleet.models[id]
 var identity:=hull.get_instance_id()
 var inbound:=hull.position
 var helm=home.instruments
 helm.open("Contacts")
 var entries:Array=helm.rows()
 var index:=entries.find_custom(func(row):return row[2]==id)
 if index<0 or entries.filter(func(row):return row[0]==fleet.tracks[id].name).size()!=1:
  fail("Missing or duplicate vessel on contact panel");return
 helm.cursor=index
 helm.activate()
 if helm.page!="Transponder" or helm.traffic_id!=id:fail("Contact selection failed");return
 helm.cursor=helm.rows().find_custom(func(row):return row[2]=="traffic_hail")
 if helm.cursor<0:fail("Standalone radio unavailable");return
 helm.activate()
 if not await until(func():return helm.page=="Radio" and helm.radio.report.get("ship")==id.trim_prefix("npc/")):
  fail("Standalone radio did not answer: "+helm.radio.notice);return
 if not helm.radio.report.cargo is Dictionary or helm.radio.report.to!=OS.get_environment("TRAFFIC_TO"):
  fail("Radio and local simulation disagree");return
 helm.back();helm.activate()
 helm.scan()
 if helm.page!="Scope" or not helm.scope_label.text.begins_with(fleet.tracks[id].name):
  fail("Scope and transponder disagree");return
 var marker:=FileAccess.open(OS.get_environment("TRAFFIC_READY"),FileAccess.WRITE)
 marker.store_line("ready");marker.close()
 if not await until(func():return fleet.models.has(id) and fleet.models[id].get_instance_id()==identity and fleet.tracks[id].status.begins_with("Moored")):
  fail("Same vessel did not arrive");return
 if not await until(func():return fleet.models.has(id) and fleet.models[id].position.distance_to(f.Regions.contact_position(dest,0)+fleet.Director.MOORING)<0.2):
  fail("Service vessel did not settle over the station cradle");return
 if hull.position.is_equal_approx(inbound):fail("Hull did not move");return
 helm.open("Transponder")
 helm.cursor=1
 helm.activate()
 if f.avionics.target!=dest:fail("Wrong port plotted");return
 print("PASS: ",fleet.tracks[id].name," arrived at ",f.Regions.CONTACTS[dest].name,"; hull, scope, contact and plotted port agree")
 if OS.get_environment("FREIGHT_SHOTS")!="" and DisplayServer.get_name()!="headless":
  home.game_hud.hide()
  var camera:=Camera3D.new()
  home.add_child(camera)
  camera.global_position=hull.global_position+Vector3(10,5,13)
  camera.look_at(hull.global_position)
  camera.fov=48
  camera.make_current()
  await capture("06-moored-vessel")
 f.reset(f.Regions.BERTH_CONTACT.find(f.Regions.GATE_CONTACT[1]))
 fleet.update_models()
 if fleet.models.has(id):fail("Vessel leaked into a different sector");return
 home.queue_free()
 await process_frame
 quit()
