# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Use an isolated staged project and EGREGORE_TEST_DIR=XDG_DATA_HOME.
const L=preload("res://scripts/game_language.gd")
const Client=preload("res://scripts/workshop_client.gd")
const Store=preload("res://scripts/layout_store.gd")
const PILOT="11111111-1111-4111-8111-111111111111"
const OTHER="22222222-2222-4222-8222-222222222222"
var failed:=false

func _initialize() -> void:
 var folder:=OS.get_environment("EGREGORE_TEST_DIR")
 if folder.is_empty() or folder!=OS.get_environment("XDG_DATA_HOME"):
  push_error("Use a disposable test directory");quit(1);return
 run.call_deferred()

func check(ok:bool,note:String) -> void:
 if not ok:
  push_error(note)
  failed=true

func handshake(profile:String,account:Dictionary,extra:Dictionary):
 var client:=Client.new()
 client.active=true
 client.boarding_required=true
 client.serial=1
 client.pending["1"]={"method":"hello"}
 var caps:={"avatar.local":1}
 caps.merge(extra)
 client._packet({"id":"1","result":{"context":{"profile":profile,"account":account},"capabilities":caps}})
 return client

func run() -> void:
 var local:={"state":"offline"}
 for args in [[PILOT,local,{}],["",local,{"ship.local":1}],[PILOT,{"state":"signed_out"},{"ship.local":1}],
    [PILOT,local,{"ship.local":1,"ship.workshop":1}],[PILOT,{"state":"offline","player_id":OTHER},{"ship.local":1}]]:
  var denied=handshake(args[0],args[1],args[2])
  check(not denied.active and not denied.boarding_authorized,"reject incomplete or mixed grant")
  denied.free()
 var client=handshake(PILOT,local,{"ship.local":1})
 check(client.boarding_authorized and client.profile_id==PILOT,"same offline pilot")
 check(not client.supported and not client.world_capable and not client.voyage_capable and not client.fish_supported and client.dispatch_player.is_empty(),"no shared operations")
 var store=Store.new()
 store.directory="user://offline-pilot-"+str(Time.get_ticks_usec())
 var rows=store.load_home(client.profile_id)
 rows[0].x=-3.0
 check(store.save(rows),"save on board")
 client.free()
 var online=handshake(PILOT,{"state":"signed_in","player_id":PILOT},{"ship.workshop":1,"ship.dispatch":1})
 check(online.boarding_authorized and online.supported and online.dispatch_capable,"online admission preserved")
 check(store.load_home(online.profile_id)[0].x==-3.0,"same profile after reconnect")
 check(store.load_home(OTHER)[0].x!=-3.0,"separate accounts")
 online.free()

 var title=load("res://title/main.tscn").instantiate()
 title.status_file="user://offline-test.json"
 var file:=FileAccess.open(title.status_file,FileAccess.WRITE)
 file.store_string(JSON.stringify({"state":"offline","ready":true,"canPlay":true,"name":"Mika","detail":"","settingsKey":PILOT.sha256_text()}))
 file.close()
 root.add_child(title);current_scene=title
 await process_frame
 var picker=title.settings.title_picker
 for index in L.LANGS.size():
  picker.toggle();picker._select(index)
  await process_frame
  check(title.mode=="offline" and title.heading.text.contains("MIKA"),"local welcome")
  check(title.menu.get_child(0).text==L.t("Board offline","title") and title.menu.get_child(0).has_focus(),"translated primary action")
  check(title.menu.get_child(1).text==L.t("Retry connection","title"),"reconnect at title")
  check(title.detail.get_rect().end.y<=title.menu.position.y and title.menu.get_rect().end.y<title.footer.position.y,"offline actions fit "+L.current())
 title.menu.get_child(0).pressed.emit()
 check(not title.leaving,"local button alone cannot board")
 title.menu.get_child(1).pressed.emit()
 title.queue_free()
 await process_frame
 if not failed:print("PASS: offline admission, isolated ownership, save/reconnect and six title languages")
 quit(1 if failed else 0)
