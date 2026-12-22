# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Inspect the actual berth's shared warehouse on an isolated captain profile.
func _initialize() -> void:
 run.call_deferred()

func run() -> void:
 var home=load("res://main.tscn").instantiate()
 root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home._load_profile("industry-check");home._pause(false)
 var pc=home.computer
 home.flight.reset(0);pc.open_warehouse(true)
 var until:=Time.get_ticks_msec()+15000
 var index:=-1
 while Time.get_ticks_msec()<until and index<0:
  pc.update_dispatch()
  index=pc.items.find_custom(func(row):return row.id=="station-production")
  await process_frame
 if index<0:
  push_error("Station production missing: "+pc.captain_freight.status);quit(1);return
 pc.select(index)
 var line:Dictionary=pc.captain_freight.industry
 if pc.page!=pc.SHARED_FREIGHT or line.title!="Shipyard production" or not pc.description.text.contains(line.product):
  push_error("Production panel disagrees with the shared manifest");quit(1);return
 var shots:=OS.get_environment("FREIGHT_SHOTS")
 if shots!="" and DisplayServer.get_name()!="headless":
  for i in 3:await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_webp(shots.path_join("production.webp"),true,0.9)
  var offer:int=pc.items.find_custom(func(row):return row.get("freight_op")=="reserve")
  if offer>=0:
   pc.select(offer)
   for i in 3:await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_webp(shots.path_join("supply-order.webp"),true,0.9)
   pc.select(index)
 print("PASS: ship launch, warehouse selection and live inputs/output: ",pc.description.text)
 home.queue_free();await process_frame;quit()
