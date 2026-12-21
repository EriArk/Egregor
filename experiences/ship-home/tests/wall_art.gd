# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var failures:Array=[]
var home
func check(ok:bool,message:String) -> void:
 if not ok:failures.append(message);push_error(message)
func frames(count:int) -> void:
 for i in count:await physics_frame
func press(button:int,viewport:Viewport) -> void:
 for down in [true,false]:
  var event:=InputEventJoypadButton.new();event.button_index=button;event.pressed=down
  viewport.push_input(event,true)
func _initialize() -> void:run.call_deferred()
func capture(label:String) -> void:
 var dir:=OS.get_environment("SHIP_DECOR_SHOTS")
 if not dir.is_empty() and DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png(dir.path_join(label+".png"))==OK,"Capture "+label)
func run() -> void:
 home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://decor-test-"+str(Time.get_ticks_usec());home._load_profile("curator");home._pause(false);home.training.dismiss_intro()
 var base_count:int=home.rows.size()
 var album:String=ProjectSettings.globalize_path(home.store.directory.path_join("Pictures"))
 DirAccess.make_dir_recursive_absolute(album)
 var source:=album.path_join("Test landscape.jpg")
 var sample:=OS.get_environment("SHIP_DECOR_IMAGE")
 var img:=Image.create_empty(1200,800,false,Image.FORMAT_RGB8)
 img.fill(Color.CORAL);img.fill_rect(Rect2i(0,0,500,300),Color.DARK_BLUE)
 if not sample.is_empty():check(img.load(sample)==OK,"Load QA photograph")
 check(img.save_jpg(source)==OK,"Write picker fixture")
 var w=home.walker
 w.position=Vector3(1.86,0.06,3.74);w.yaw=-2.55;w.pitch=0.10
 await frames(6)
 press(JOY_BUTTON_BACK,root);home.quick.destinations.decorate.grab_focus();press(JOY_BUTTON_B,root);await frames(3)
 check(home.editing,"Open the normal decoration mode")
 for i in home.Art.ITEMS.find("picture-frame"):press(JOY_BUTTON_RIGHT_SHOULDER,root)
 await frames(2)
 check(home.placement_valid and absf(home.mount_normal.y)<0.5 and home.placement.y>0.4,"Crosshair finds the curved starboard wall: "+str(home.placement))
 home.picture_picker.current_dir=album
 press(JOY_BUTTON_B,root);await frames(4)
 check(home.picture_picker.visible,"Placement opens the filesystem picker")
 var list=home.picture_picker.gui_get_focus_owner()
 check(list is ItemList and list.item_count==1 and list.get_item_text(0)==source.get_file(),"Controller starts on the file list")
 await capture("picker")
 press(JOY_BUTTON_B,root);await frames(4)
 while home.picture_thread.is_started():await process_frame
 check(not home.picture_picker.visible and home.art_key!="" and home.rows.size()==base_count,"Choose a file and preview without placing")
 if home.art_key.is_empty():print("DECOR FAILED ",failures);quit(1);return
 var key:String=home.art_key
 check(not FileAccess.file_exists(home.store.picture_path(key)),"Preview has not written an asset")
 check(not w.visual.visible,"Decorator has a clear view of the picture")
 await capture("preview")
 press(JOY_BUTTON_B,root);await frames(2)
 var row:Dictionary=home.rows.back()
 check(row.get("picture")==key and row.item=="picture-frame" and row.y>0.4,"Confirm adds the framed artwork")
 var framed:Node3D=home.furnishings.get_child(-1)
 var normal:=ShipLayoutStore.surface_normal(row)
 check(framed.basis.y.normalized().dot(normal)>0.999,"Frame faces out from the wall")
 var displayed:=framed.transform
 check(home.studio.booth.to_local(framed.global_position).z>-.36,"Photo is in front of the new lining")
 home.show_hull(home.Store.Fleet.INDUSTRIAL)
 check(framed.position.is_equal_approx(Vector3(row.x,row.y,row.z)) and framed.scale.is_equal_approx(Vector3.ONE),"Original wall mount in hauler")
 home.show_hull(home.store.model)
 check(framed.transform.is_equal_approx(displayed),"Reattach artwork on return to Wayfarer")
 DirAccess.remove_absolute(source)
 home._load_profile("curator");home._pause(false);home.training.dismiss_intro();await frames(3)
 check(home.rows.back().picture==key and is_equal_approx(home.rows.back().y,row.y) and ShipLayoutStore.surface_normal(home.rows.back()).is_equal_approx(normal),"Layout reopens with the same image and wall orientation")
 check(home.pictures.texture(home.store,key)!=null and FileAccess.file_exists(home.store.picture_path(key)),"Artwork survives removal of the source")
 w.position=Vector3(1.86,0.06,3.74);w.yaw=-2.55+0.38;w.pitch=0.10;await frames(5)
 await capture("wall")
 home._edit(true);await frames(4);var idx:int=home.rows.size()-1
 var bearing:Vector3=(home.furnishings.get_child(idx).global_position-w.pivot.global_position).normalized()
 w.yaw=atan2(-bearing.x,-bearing.z);w.pitch=asin(bearing.y);await frames(5)
 check(home.aimed_row==idx,"Ray hits displayed artwork, independent of the nearest object")
 press(JOY_BUTTON_X,root)
 check(home.moving_index==idx and home.art_key==key,"Crosshair picks the mounted frame")
 press(JOY_BUTTON_DPAD_RIGHT,root);press(JOY_BUTTON_B,root)
 check(home.rows.size()==base_count+1 and absf(home.rows[idx].angle-row.angle)>0.1,"Rotate the mounted picture around its face")
 home._undo();check(is_equal_approx(home.rows[idx].angle,row.angle),"Undo restores original rotation")
 home._edit(false)
 # The same saved mount must support multiple frames. Exercise the live
 # ghost, a rotation, a cancelled move, a second commit and undo.
 var first:Node3D=home.furnishings.get_child(idx)
 var gallery=home.art.wayfarer.gallery
 var original:Transform3D=first.transform
 var second=home.art.furniture("picture-frame",false,home.pictures.texture(home.store,key))
 home.cabin.add_child(second)
 var wall:Transform3D=first.get_meta(gallery.ANCHOR)
 second.transform=wall
 gallery.preview(second,false,-1)
 var pair:Transform3D=first.transform
 var extra:Transform3D=second.transform
 check(first.position.distance_to(second.position)>.28 and first.scale.x<original.basis.x.length(),"Preview leaves room for both frames")
 gallery.preview(null,false,-1)
 check(first.transform.is_equal_approx(original),"Cancel puts the previous mount back")
 second.transform=wall
 gallery.preview(second,false,idx)
 check(not first.visible and second.transform.is_equal_approx(original),"Only the ghost is shown when replacing a frame")
 gallery.preview(null,false,-1)
 check(first.visible,"Cancelled move restores the mounted print")
 second.queue_free()
 var twin:Array=home.rows.duplicate(true)
 twin.append(twin[-1].duplicate(true))
 check(home._commit(twin),"Store a second frame on the same section")
 check(home.furnishings.get_child(idx).transform.is_equal_approx(pair) and home.furnishings.get_child(idx+1).transform.is_equal_approx(extra),"Displayed pair matches preview")
 home._undo()
 check(home.rows.size()==base_count+1 and home.furnishings.get_child(idx).transform.is_equal_approx(original),"Removing one restores original size")
 home._load_profile("visitor");check(home.pictures.texture(home.store,key)==null and home.rows.size()==base_count,"Independent profile")
 home.walker.position.y=home.Art.LOWER_Y;home._edit(true);check(home.editing,"Decorate the lower deck")
 home.item_index=home.Art.ITEMS.find("poster");home._ghost();home._choose_picture();await frames(2)
 home.picture_picker.current_dir=album
 press(JOY_BUTTON_LEFT_SHOULDER,root);await frames(2)
 check(home.picture_picker.current_dir==album.get_base_dir(),"Controller moves to the parent folder")
 press(JOY_BUTTON_RIGHT_SHOULDER,root);await frames(2)
 check(home.picture_picker.current_dir in home.picture_picker.locations,"Controller reaches a storage shortcut")
 press(JOY_BUTTON_A,root);await frames(2)
 check(not home.picture_picker.visible and home.art_key=="" and home.rows.size()==base_count,"Cancel the file picker without placing")
 # A poster uses the same picture, with no frame and the original proportions.
 var poster_image:=album.path_join("portrait.png")
 var portrait:=Image.create_empty(300,600,false,Image.FORMAT_RGB8);portrait.fill(Color.TEAL);portrait.save_png(poster_image)
 var jpeg:=portrait.save_jpg_to_buffer()
 var tagged:=jpeg.slice(0,2)
 tagged.append_array("ffe1002245786966000049492a0008000000010012010300010000000600000000000000".hex_decode());tagged.append_array(jpeg.slice(2))
 var phone_path:=album.path_join("phone.jpg")
 var phone:=FileAccess.open(phone_path,FileAccess.WRITE);phone.store_buffer(tagged);phone.close()
 var rotated:Dictionary=home.pictures.import_file(phone_path)
 check(rotated.has("image") and rotated.image.get_size()==Vector2i(600,300),"Apply camera EXIF orientation")
 var webp:=album.path_join("test.webp");portrait.save_webp(webp)
 check(home.pictures.import_file(webp).has("image"),"Import WebP")
 home._choose_picture();home.picture_picker.file_selected.emit(poster_image);home.picture_picker.hide()
 while home.picture_thread.is_started():await process_frame
 var quad:QuadMesh=home.ghost.get_child(0).mesh
 check(is_equal_approx(quad.size.x/quad.size.y,0.5),"Portrait poster keeps aspect ratio")
 home.placement=Vector3(0.1,home.Art.LOWER_Y+1,2);home.mount_normal=Vector3.FORWARD;home.placement_valid=true;home._place()
 check(home.rows.back().item=="poster","Place unframed poster below deck")
 var loose:String=home.store.picture_path(home.art_key)
 home._undo();check(home.rows.size()==base_count and not FileAccess.file_exists(loose),"Undo frees the unused poster file")
 print("DECOR: ","PASSED" if failures.is_empty() else failures);quit(0 if failures.is_empty() else 1)
