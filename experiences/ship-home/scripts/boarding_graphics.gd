# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Godot owns the shader and driver caches. This records which coastline views
## we actually presented, without copying or parsing driver binaries.
const STAMP:="user://shore-preparation.cfg"
const REVISION:=1

static func signature(device:String,renderer:String,engine:String,options:Array) -> String:
 return JSON.stringify([REVISION,device,renderer,engine,options]).sha256_text()

static func key(display:Node,viewport:Viewport) -> String:
 var device:=RenderingServer.get_rendering_device()
 if not device:return ""
 var renderer:=RenderingServer.get_current_rendering_method()
 var options:=[viewport.msaa_3d,viewport.scaling_3d_scale,display.handheld,display.values["Adaptive resolution"]]
 for setting in ["Lighting","Shadows","Glow","Ambient occlusion","Reflections","Scenery distance"]:
  options.append(display.values[setting])
 return signature(device.get_device_pipeline_cache_uuid(),renderer,Engine.get_version_info().hash,options)

static func cached(token:String,stamp:=STAMP,directory:="user://vulkan") -> bool:
 if token.is_empty():return false
 var config:=ConfigFile.new()
 if config.load(stamp)!=OK or config.get_value("shore","key","")!=token:return false
 var cache:=DirAccess.open(directory)
 if not cache:return false
 for file in cache.get_files():
  if file.begins_with("pipelines."+RenderingServer.get_current_rendering_method()+".") and file.ends_with(".cache"):
   var fd:=FileAccess.open(directory.path_join(file),FileAccess.READ)
   if fd and fd.get_length()>0:return true
 return false

static func completed(token:String,stamp:=STAMP):
 if token.is_empty():return
 var config:=ConfigFile.new()
 config.set_value("shore","key",token)
 config.save(stamp)
