# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Godot 4.7.2 Compatibility can still build a radiance texture for a
## newly dirtied Sky which has already lost its last owner. A fast skip,
## profile switch or Back can discard several previews before one draw.
## Hold just the Sky until the renderer has consumed the pending changes.
static var _pending:Array[Sky]=[]

static func keep(sky:Sky)->void:
 if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="gl_compatibility":return
 if _pending.is_empty():RenderingServer.frame_post_draw.connect(_drawn,CONNECT_ONE_SHOT)
 _pending.append(sky)

static func _drawn()->void:
 _pending.clear()
