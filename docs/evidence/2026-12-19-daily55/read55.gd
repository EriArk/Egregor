# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
func _init():
 var s=load("res://scripts/layout_store.gd").new()
 var layout=s.load_home("daily55-migration")
 if not s.writable or s.fish.size()!=1 or s.field_scans.size()!=2 or s.last_scan!="sunbell" or s.berth!=1 or s.scan_ports.get("sunbell")!="orchard":
  push_error("Migration "+s.error);quit(1);return
 var boards=load("res://scripts/device_slots.gd")
 var loadout=boards.equipment(s.systems.get("device_slots",{}))
 if not s.personal_modules.is_empty() or loadout!=boards.FACTORY:
  push_error("Legacy loadout");quit(1);return
 var fresh=load("res://scripts/layout_store.gd").new()
 fresh.load_home("daily55-new")
 if fresh.personal_modules.get(boards.MATRIX)!=1 or fresh.systems.device_slots.cargo!="" or fresh.systems.device_slots.computer!=boards.FACTORY.computer:
  push_error("New loadout");quit(1);return
 var key="sample/"+s.fish[0].species
 if not s.discoveries().has(key) or not s.discoveries().has("port/orchard"):
  push_error("Migration did not discover samples");quit(1);return
 s.fish.clear();s.berth=0
 if not s.save(layout):push_error(s.error);quit(1);return
 var after=s.load_home("daily55-migration")
 if not s.writable or not s.fish.is_empty() or not s.discoveries().has(key) or not s.discoveries().has("port/orchard") or after.size()!=layout.size():
  push_error("Loss of a discovery");quit(1);return
 print("DAILY55 MIGRATION PASS ",key," ",after.size()," ",s.field_scans.keys())
 quit()
