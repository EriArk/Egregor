# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Graphics=preload("res://scripts/boarding_graphics.gd")

func request_window(client,method:String,ms:int) -> bool:
 var start:=Time.get_ticks_msec()
 client._request(method)
 var until:int=client.pending[str(client.serial)].deadline
 return until>=start+ms and until<=Time.get_ticks_msec()+ms

func _initialize():
 var directory:="user://test-draw-"+str(Time.get_ticks_usec())
 if DirAccess.make_dir_absolute(directory)!=OK:quit(1);return
 var stamp:=directory.path_join("test.cfg")
 var path:=directory.path_join("pipelines."+RenderingServer.get_current_rendering_method()+".sample.cache")
 var key:=Graphics.signature("hardware","mobile","runtime",[2,1.0,"Low"])
 var ok:=not Graphics.cached(key,stamp,directory)
 Graphics.completed(key,stamp)
 ok=ok and not Graphics.cached(key,stamp,directory)
 var file:=FileAccess.open(path,FileAccess.WRITE)
 file.close()
 ok=ok and not Graphics.cached(key,stamp,directory)
 file=FileAccess.open(path,FileAccess.WRITE)
 file.store_string("fixture")
 file.close()
 ok=ok and Graphics.cached(key,stamp,directory)
 for other in [Graphics.signature("changed","mobile","runtime",[2,1.0,"Low"]),
   Graphics.signature("hardware","forward_plus","runtime",[2,1.0,"Low"]),
   Graphics.signature("hardware","mobile","next",[2,1.0,"Low"]),
   Graphics.signature("hardware","mobile","runtime",[4,1.0,"Low"])]:
  ok=ok and not Graphics.cached(other,stamp,directory)
 DirAccess.remove_absolute(path)
 ok=ok and not Graphics.cached(key,stamp,directory)
 DirAccess.remove_absolute(stamp)
 DirAccess.remove_absolute(directory)
 var client=preload("res://scripts/workshop_client.gd").new()
 ok=ok and request_window(client,"hello",5000)
 client.boarding_required=true
 for ms in [30000,90000]:
  client.boarding_timeout_ms=ms
  ok=ok and request_window(client,"hello",ms) and request_window(client,"avatar.subscribe",ms)
  ok=ok and request_window(client,"workshop.stock",25000)
 client.free()
 print("BOARDING GRAPHICS: ","PASS" if ok else "FAIL")
 quit(int(not ok))
