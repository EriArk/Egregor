# SPDX-License-Identifier: GPL-3.0-or-later
extends CanvasLayer
## Keep the ship and its SDK connection alive. Clan cameras, physics, builders,
## lighting and peer presence belong to a separate world in the same window.
const SOURCE:="res://market/boardwalk/clan_paper.gd"
var ship
var space
var viewport:=SubViewport.new()
var prior_mode:int
var prior_3d:bool
var prior_pointer:int
var muted_inputs:Array[Node]=[]

func board(home,scene):
 ship=home;space=scene
 layer=150;process_mode=Node.PROCESS_MODE_PAUSABLE
 prior_mode=ship.process_mode
 prior_3d=get_viewport().disable_3d
 prior_pointer=Input.mouse_mode
 ship.process_mode=Node.PROCESS_MODE_DISABLED
 ship.menu_nav._reset();ship.menu_nav._release_talk()
 for listener in [ship.menu,ship.comms]:
  if listener.is_processing_input():
   muted_inputs.append(listener);listener.set_process_input(false)
 ship.sound.suspend(true)
 get_viewport().gui_release_focus()
 get_viewport().disable_3d=true
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 var window:=SubViewportContainer.new()
 add_child(window);window.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 window.stretch=true
 viewport.own_world_3d=true
 viewport.size_2d_override_stretch=true
 window.add_child(viewport)
 window.resized.connect(size_ui.bind(window));size_ui(window)
 space.embedded=true
 space.prompts=ship.prompts
 space.client.endpoint_override=ship.avatar_client.endpoint_override
 space.return_requested.connect(finish.bind(true),CONNECT_DEFERRED|CONNECT_ONE_SHOT)
 viewport.add_child(space)
 space.set_transit_controls(false)

func size_ui(window:Control):
 var size:=window.size
 if size.x>0 and size.y>0:
  viewport.size_2d_override=Vector2i((size*maxf(1280./size.x,720./size.y)).round())

func finish(refresh:bool):
 if not is_instance_valid(ship) or ship.clan_visit!=self:return
 ship.clan_visit=null
 hide();process_mode=Node.PROCESS_MODE_DISABLED
 ship.process_mode=prior_mode
 for listener in muted_inputs:listener.set_process_input(true)
 get_viewport().disable_3d=prior_3d
 Input.mouse_mode=prior_pointer
 if not ship.suspended_for_focus:ship.sound.suspend(false)
 ship.walker.require_neutral=true
 ship.menu_nav._reset()
 if refresh:
  var client=ship.avatar_client
  client.cooperative_after=0
  if client.active:
   client.refresh_looks();client.refresh_workshop()
  if ship.computer.visible:
   ship.computer.refresh()
   ship.computer.notice.text=preload("game_language.gd").t("Return course complete","stalls-paper")
 queue_free()
