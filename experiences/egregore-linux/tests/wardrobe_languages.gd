# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Stage the standalone project. No account, saved language or inventory writes.
const L=preload("res://scripts/game_language.gd")
const Parts=preload("res://scripts/look_parts.gd")
var failed:=false

class Wardrobe:
 var wearing:=false
 var looks_loading:=false
 var garments:=[]
 var sent:=[]
 func get_parts(_look,_field,_ticket):pass
 func wear_look(row,field,id):sent=[row,field,id]

class Booth:
 var active:=true
 var returning:=false
 var editing_parts:=false
 var loading_piece:=false
 var camera:={"h_offset":0.}
 var equipped_set:=""
 var preview_installed:=false
 func saved_rows():return []
 func show_set(_id):pass

func _initialize():run.call_deferred()

func check(ok:bool,why:String) -> void:
 if not ok:
  failed=true;push_error(L.current()+" "+why)

func run() -> void:
 var original:=L.current()
 var panel:=Parts.new()
 panel.fitting=Booth.new()
 root.add_child(panel)
 for locale in L.LANGS:
  L._code=locale;L._catalogs.clear()
  panel.client=Wardrobe.new()
  var recipe:={"appearance":{"top":"sundress","bottom":"denim-breeches"}}
  var look:={"id":"current","name":"Everyday","worn":true,"recipe":recipe}
  var unchanged:=look.duplicate(true)
  panel.open(look)
  panel.receive(panel.ticket,[
   {"id":"sundress","name":"Pleated sundress","recipe":recipe},
   {"id":"racing-suit","name":"Racing suit","recipe":{"appearance":{"top":"racing-suit"}}}],"")
  await process_frame
  await process_frame
  check(panel.title.text==L.t("Everyday","wardrobe") and panel.apply.text==L.t("Equipped","wardrobe"),"confirmed look")
  check(panel.categories[panel.SETS].text==L.t("Sets","pilot") and panel.categories[5].text==L.t("Gloves","wardrobe"),"categories")
  check(panel.tile_buttons[2].text==("Pleated sundress" if locale=="en" else L.t("Sundress","pilot")),"same piece as the title")
  check(panel.action_hints().back()[1]==L.t("Done","wardrobe"),"button hint")
  check(panel._piece_name({"name":"Sundress","saved":look},"sundress")=="Sundress","preserve player names")
  check(panel._look_name({"id":"other","name":"Everyday"})=="Everyday","preserve saved names")
  if locale!="en":
   check(panel._notice("look_changed")==L.t("Look changed","wardrobe"),"retry message")
   check(panel._piece_name({"name":"Trail cloak"},"traveller.top")==L.t("Traveller.top","pilot"),"workshop piece")
  check(panel.size.x<=671 and panel.size.y<=561,"handheld layout")
  panel.step(1,1)
  check(panel.status.text==L.t("Previewing…","wardrobe") and panel.client.sent.is_empty(),"free preview")
  panel.save()
  check(look==unchanged and panel.client.sent==[unchanged,"top","racing-suit"],"raw SDK selection")
 panel.free()
 L._code=original;L._catalogs.clear()
 if not failed:print("WARDROBE LANGUAGES PASS")
 quit(int(failed))
