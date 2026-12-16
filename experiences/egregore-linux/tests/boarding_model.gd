# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Exercise the title → transit → verified avatar handoff with a local model.
const Loader=preload("res://title/model_loader.gd")
func _initialize():
 run.call_deferred()

func run():
 var model:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("SHIP_TEST_DESCRIPTOR")))
 var id:="pilot-a"
 model.erase("profile")
 var host:=root.get_node("GameDisplay")
 var data:={"settingsKey":id.sha256_text(),"boardingModel":model}
 var ok:=true
 for issue in ["profile","sha256","ok"]:
  Loader.board(host,data)
  var job=host.get_node("BoardingModel")
  while job.worker.is_started():await process_frame;OS.delay_msec(1)
  var spec:=model.duplicate(true);spec.profile=id
  if issue!="ok":spec[issue]="mismatch"
  var built=job.claim(spec)
  if issue=="ok":ok=ok and built!=null and built.profile_id==id
  else:ok=ok and built==null
  if built:built.free()
  await process_frame;await process_frame
 print("BOARDING MODEL: ","PASS" if ok else "FAIL")
 quit(int(not ok))
