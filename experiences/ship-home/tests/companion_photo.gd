# SPDX-License-Identifier: GPL-3.0-or-later
extends "companion.gd"
## A photo borrows one visible instance. Taking or cancelling the shot
## cannot overwrite the follow order, the previous place or its memory.
func run():
 var lang:=OS.get_environment("DECK_LANG")
 if lang in L.LANGS:L.choose(L.LANGS.find(lang))
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://photo-"+str(Time.get_ticks_usec())
 home._load_profile("photo");home._pause(false);home.training.dismiss_intro()
 w=home.walker;a=home.flight.avionics;pc=home.computer
 link=home.companion;ui=link.panel
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if descriptor!="":check(w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor))),"Installed SDK pilot")
 await frames(6)
 home.flight.reset(0);home.message_time=0.
 link.set_process(false);step(.82)
 var m=home.menu
 home._pause(true)
 m.select_entry(3)
 check(m.photo.companion.button==null and m.items.size()==5,"Original camera controls before the meeting")
 m.back();home._pause(false)
 visit();mapped("ui_accept");action("wait")
 set_foot(Vector3(.54,.044,2.14))
 await frames(5)
 step(.5)
 var position_before:Transform3D=link.fox.global_transform
 var lid:Vector2=link.fox.face.apertures[0].get_shader_parameter("shutters")
 var memory:Dictionary=home.store.companion.duplicate(true)
 home._pause(true)
 m.select_entry(3)
 var c=m.photo.companion
 check(c.subject==link.fox and c.mode==c.AS_IS and m.items.size()==6,"Only the existing fox appears")
 var lens:Camera3D=m.photo.camera
 lens.global_position=w.position+Vector3(.42,1.337,-2.087)
 lens.look_at(w.position+Vector3(-.085,.93,.0))
 m.photo.direction=Vector2(lens.rotation.y,lens.rotation.x)
 c.button.grab_focus()
 mapped("ui_accept")
 print("PHOTO ",c.mode," visible ",link.fox.visible," eye ",lens.global_position," subject ",link.fox.global_position)
 check(c.mode==c.PORTRAIT and link.fox.visible and lens.is_position_in_frustum(link.fox.global_position),"Call into frame")
 check(link.fox.global_position.distance_to(w.global_position)<1.53 and link.fox.global_transform!=position_before,"Stand clear of the pilot")
 check(link.fox.face.apertures[0].get_shader_parameter("shutters").x<.03,"A portrait wakes the eyes")
 await process_frame
 check(not link.fox.shade.visible,"No hovering contact shadows in a portrait")
 await take("fox-portrait")
 m.toggle_hud()
 await take("fox-photo")
 m.toggle_hud()
 c.button.grab_focus()
 mapped("ui_accept")
 check(not link.fox.visible and c.mode==c.HIDDEN and c.button.has_focus(),"Hide while composing")
 mapped("ui_accept")
 await process_frame
 check(link.fox.shade.visible,"Restore the shadow on the original stand")
 check(link.fox.visible and c.mode==c.AS_IS and link.fox.global_transform.is_equal_approx(position_before),"Restore pose on demand")
 mapped("ui_accept");mapped("ui_accept");mapped("ui_cancel")
 check(m.page=="root" and link.fox.visible and link.fox.global_transform.is_equal_approx(position_before),"Leave via Back")
 check(lid.is_equal_approx(link.fox.face.apertures[0].get_shader_parameter("shutters")),"The original expression returns")
 m.select_entry(3)
 c.button.grab_focus();mapped("ui_accept")
 press(JOY_BUTTON_START)
 check(not home.paused and root.get_camera_3d()==w.camera and not is_instance_valid(m.photo.camera),"Start restores captain camera")
 check(link.fox.visible and link.fox.global_transform.is_equal_approx(position_before) and home.store.companion==memory and link.memory.option_for("order")=="wait","Photo commands do not change the visit")
 print("COMPANION_PHOTO: ","PASS" if failures.is_empty() else failures)
 quit(0 if failures.is_empty() else 1)
