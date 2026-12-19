# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
func _init():
 var s=load("res://scripts/layout_store.gd").new()
 var layout=s.load_home("daily55-migration")
 s.berth=1
 s.field_scans={"sunbell":0,"magnetite":0}
 s.scan_ports={"sunbell":"orchard"}
 s.last_scan="sunbell"
 s.fish.append(load("res://scripts/shore_catch.gd").specimen(1,7.0))
 if not s.save(layout) or not s.discoveries().has("port/orchard"):
  push_error("Not a genuine 54 save "+s.error);quit(1);return
 print("DAILY54 FIXTURE ",s.fish[0].species," ",layout.size()," ",s.path())
 quit()
