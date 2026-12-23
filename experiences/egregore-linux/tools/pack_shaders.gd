# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Work on the staging copy only. Shader code still runs on the player's GPU.
## Save compressed runtime resources and verify a lossless round trip.

func _initialize() -> void:
 var names:=OS.get_cmdline_user_args()
 if names.is_empty():
  quit(1)
  return
 for path in names:
  var shader:=ResourceLoader.load(path,"Shader",ResourceLoader.CACHE_MODE_IGNORE) as Shader
  var dest:=path.get_basename()+".shader.res"
  if not shader or ResourceSaver.save(shader,dest,ResourceSaver.FLAG_COMPRESS)!=OK:
   push_error("Cannot save shader "+path)
   quit(1)
   return
  var restored:=ResourceLoader.load(dest,"Shader",ResourceLoader.CACHE_MODE_IGNORE) as Shader
  if not restored or restored.code!=shader.code:
   push_error("Cannot restore shader "+path)
   quit(1)
   return
 print("Verified compressed shaders: ",names.size())
 quit(0)
