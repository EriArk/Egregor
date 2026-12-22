# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Capture the neutral first frame before the SDK knows the destination.
## Run with the packaged project and an isolated data home at 1280 × 720.
func _initialize() -> void:
 capture.call_deferred()

func capture() -> void:
 var path:=OS.get_environment("EGREGORE_BOOT_PNG")
 if not path.is_absolute_path() or root.size!=Vector2i(1280,720):
  push_error("Choose an absolute EGREGORE_BOOT_PNG destination and 1280 × 720")
  quit(1);return
 var screen=load("res://title/main.tscn").instantiate()
 root.add_child(screen)
 screen.set_process(false)
 screen.menu.hide();screen.news.hide();screen.detail.hide()
 screen.heading.text="PREPARING FLIGHT DECK"
 screen.footer.text="Made with Godot"
 for i in 4:await RenderingServer.frame_post_draw
 var frame:=root.get_texture().get_image()
 frame.convert(Image.FORMAT_RGB8)
 quit(frame.save_png(path))
