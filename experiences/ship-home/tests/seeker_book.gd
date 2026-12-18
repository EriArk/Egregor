# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var errors:Array[String]=[]

func check(ok:bool,message:String):
 if not ok:errors.append(message);push_error(message)

func hit(code:int,keyboard:=false):
 for down in [true,false]:
  var event
  if keyboard:
   event=InputEventKey.new();event.keycode=code;event.physical_keycode=code
  else:
   event=InputEventJoypadButton.new();event.button_index=code
  event.pressed=down;root.push_input(event,true)

func click(button:Button):
 for down in [true,false]:
  var event:=InputEventMouseButton.new()
  event.position=button.get_global_rect().get_center()
  event.button_index=MOUSE_BUTTON_LEFT;event.pressed=down
  root.push_input(event,true)

func shot(id:String):
 var dst:=OS.get_environment("EGREGORE_NOTEBOOK_SHOTS")
 if dst.is_empty():return
 for frame in 3:await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(dst+"/"+id+".png")

func _initialize():
 run.call_deferred()

func run():
 var h=load("res://main.tscn").instantiate();root.add_child(h)
 var client=h.avatar_client
 client.appearance_changed.disconnect(h._appearance)
 client.unavailable.disconnect(h._identity_lost);client.disconnect_host()
 h.store.directory="user://notebook-"+str(Time.get_ticks_usec())
 h._load_profile("book-test");h._pause(false)
 var demo:=OS.get_environment("EGREGORE_NOTEBOOK_AVATAR")
 if demo!="":
  var descriptor:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(demo))
  descriptor.profile=h.profile;check(h.walker.install_avatar(descriptor),"Load test traveller")
 var m=h.menu
 var ok:=JOY_BUTTON_A if root.get_node("GameDisplay").south_accept(0) else JOY_BUTTON_B
 var back:=JOY_BUTTON_B if ok==JOY_BUTTON_A else JOY_BUTTON_A
 hit(JOY_BUTTON_START)
 check(paused and m.book.is_visible_in_tree() and m.items[0].has_focus(),"Open the book with Continue selected")
 await shot("start")
 hit(JOY_BUTTON_DPAD_LEFT)
 check(m.items[m.highlighted].text=="Inventory","Open pockets with one direction from Continue")
 hit(ok)
 var bag=m.pockets
 check(paused and m.page=="inventory" and bag.rows.size()==5,"Field kit available offline")
 check(not m.book.visible and not m.card.visible,"Inventory owns the pause layer")
 var stock=[{"kind":"garment","sku":"botanist.top","units":1},{"kind":"ore","sku":"magnetite","units":9},{"kind":"fish","sku":"glassfin","units":12},{"kind":"upgrade","sku":"cargo-kit","units":1},{"kind":"botanical","sku":"tideflower","units":6},{"kind":"garment","sku":"captain.hat","units":1},{"kind":"material","sku":"Steel","units":4},{"kind":"blueprint","sku":"traveller","units":1}]
 client.inventory={"stock":stock,"player_id":"test"};client.profile_id=h.profile;client.inventory_profile=h.profile
 h.store.fish=[{"id":"kept","place":"bag","species":"glassfin"},{"id":"tank","place":"tank","species":"ribbon"}]
 h.store.drift.stock["ice"]=5
 client.workshop_changed.emit()
 await process_frame
 check(bag.rows.size()==12,"Profile items update without ship cargo, tank or duplicate fish")
 hit(JOY_BUTTON_RIGHT_SHOULDER)
 check(bag.group=="Gear","Right shoulder filters")
 hit(JOY_BUTTON_RIGHT_SHOULDER)
 check(bag.group=="Fishing" and bag.shown.size()==1 and bag.shown[0].units==1,"Only carried fish")
 hit(JOY_BUTTON_LEFT_SHOULDER);hit(JOY_BUTTON_LEFT_SHOULDER)
 for j in 4:hit(JOY_BUTTON_DPAD_RIGHT)
 check(bag.index==4 and bag.shown[bag.index].slot==h.kit.WAND,"Find wand")
 await shot("inventory")
 hit(back)
 check(m.page=="root" and m.items[m.highlighted].text=="Inventory","Back restores the correct tab")
 hit(ok)
 for j in 4:hit(JOY_BUTTON_DPAD_RIGHT)
 hit(ok)
 check(not h.paused and h.kit.slot==h.kit.WAND,"Equip wand on deck and close the book")
 h.kit.stow();hit(KEY_I,true)
 check(h.paused and m.page=="inventory","Direct keyboard access")
 client.inventory_profile="other";bag.refresh()
 check(bag.rows.size()==6,"Stale player inventory is never visible")
 hit(back)
 check(not h.paused,"Direct keyboard access returns straight to play")
 hit(JOY_BUTTON_START)
 client.inventory_profile=h.profile
 h.galley.life.meals["greens"]=2
 for i in 10:stock.append({"kind":"ingredient","sku":"sample"+str(i),"units":i+1})
 await process_frame
 click(m.book.tabs[0])
 check(m.page=="inventory" and bag.next.visible,"Open a full inventory with the mouse")
 click(bag.next)
 check(bag.index==18 and not bag.cells[5].visible,"Second page hides unused slots")
 click(bag.tabs[-1])
 check(bag.shown.size()==1 and bag.shown[0].units==2 and bag.shown[0].plate==h.galley.BOOK.data.recipes.size()+1,"Local rations have the right recipe")
 check(bag.tabs[-1].position.x+bag.tabs[-1].size.x<741,"All category chips fit on the paper")
 click(bag.tabs[1]);click(bag.cells[4])
 check(bag.index==4 and bag.action.visible,"Pick a field tool by its image")
 click(bag.action)
 check(not paused and h.kit.slot==h.kit.WAND,"Equip with mouse")
 h.galley.life.meals.clear()
 hit(JOY_BUTTON_START)
 m.return_index=m.items.size()-1;h.store.writable=false
 h._quit()
 check(m.items[0].has_focus() and h.discard_exit.is_visible_in_tree(),"Failed save is visible, exit without saving never auto-focused")
 await shot("failure")
 hit(JOY_BUTTON_DPAD_UP);hit(JOY_BUTTON_DPAD_UP)
 check(h.discard_exit.has_focus() and m.items[m.highlighted]==h.discard_exit,"An explicit exit choice matches its highlight")
 hit(JOY_BUTTON_DPAD_DOWN)
 check(m.items[0].has_focus(),"Move back to safety after a failed save")
 hit(JOY_BUTTON_START)
 h.store.fish.clear()
 h.free()
 print("SEEKER NOTEBOOK: ", "PASS" if errors.is_empty() else errors)
 quit(0 if errors.is_empty() else 1)
