# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only the native standalone host verifies the public index. A handheld
## started from the shell never polls or takes over the shell's OTA path.
const RESTART:=73
var path:=OS.get_environment("EGREGORE_DAILY")
var build:=0
var title:=""
var wait:=0.

func poll(delta:float) -> bool:
 if path.is_empty():return false
 wait-=delta
 if wait>0:return false
 wait=4.
 if not FileAccess.file_exists(path):return false
 var data=JSON.parse_string(FileAccess.get_file_as_string(path))
 if not data is Dictionary or int(data.get("build",0))<=build:return false
 build=int(data.build)
 title=str(data.get("title","")).left(34)
 return true
