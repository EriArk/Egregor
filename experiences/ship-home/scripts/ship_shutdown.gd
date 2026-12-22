# SPDX-License-Identifier: GPL-3.0-or-later
extends CanvasLayer
const L=preload("res://scripts/game_language.gd")
## Retire the live world while the renderer and worker pool can still service its cleanup.
func begin(world:Node,exit_code:=0) -> void:
 var tree:=get_tree()
 layer=200;process_mode=Node.PROCESS_MODE_ALWAYS
 var curtain:=ColorRect.new();curtain.color=Color("#101626")
 add_child(curtain);curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var status:=Label.new()
 if OS.has_environment("EGREGORE_TITLE"):
  L.apply_font(status);status.text=L.t("Closing Egregore…","wardrobe")
 else:status.text="Returning to OctoFox OS…"
 curtain.add_child(status)
 status.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
 world.process_mode=Node.PROCESS_MODE_DISABLED
 tree.paused=false
 if world is Node3D:world.hide()
 var pilot:=world.get("walker") as ShipWalker
 if pilot:await pilot.retire_preview()
 world.queue_free()
 for i in 4:await tree.process_frame
 RenderingServer.force_sync()
 var fence:=WorkerThreadPool.add_task(func():pass)
 while not WorkerThreadPool.is_task_completed(fence):await tree.process_frame
 WorkerThreadPool.wait_for_task_completion(fence)
 # Give deferred GPU resource releases a turn before the engine stops its workers.
 await tree.create_timer(0.5,true,false,true).timeout
 RenderingServer.force_sync()
 tree.quit(exit_code)
