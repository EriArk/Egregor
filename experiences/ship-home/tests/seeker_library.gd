# SPDX-License-Identifier: GPL-3.0-or-later
extends "workbench_panels.gd"
var lib
func shot(label:String):
 for i in 4:await process_frame
 await capture(label)

func open_book():
 ship.comms.open(false)
 for i in 5:await process_frame
 ship.comms._layout()
 click_item(lib.entry)
 check(lib.visible and lib.at_home(),"Use library without a chat connection")

func run():
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 var s=ship.store
 s.directory="user://seeker-"+str(Time.get_ticks_usec())
 ship._load_profile("reader");await frames(8);ship._pause(false);ship.training.dismiss_intro()
 lib=ship.comms.library
 await open_book()
 check(lib.book.shelves[0].is_empty() and lib.book.articles.size()>=80,"New pilot can read guides without knowing species")
 check(lib.book.find_entries("Pale Harbour").is_empty() and not lib.book.facts.has("people/lumi") and not lib.book.facts.has("port/orchard"),"Protect hidden regions")
 check(lib.book.find_entries("рыбалка").size()>0,"Search guide aliases")
 press(JOY_BUTTON_B)
 check(lib.volume==7 and lib.practice.visible,"Read illustrated help")
 press(JOY_BUTTON_RIGHT_SHOULDER);check(lib.chapter==1,"Change chapter")
 await shot("guide")
 click_item(lib.enlarge)
 check(lib.expanded,"Open illustration")
 lib.back()
 for chapter in lib.book.chapters:
  for page in lib.book.chapters[chapter]:
   check(page.lesson in ship.training.LESSONS and lib.plate(lib.photo_for(page))!=null,"Illustrated article "+page.title)
 lib.back();lib.back();ship.comms.close()
 ship._pause(true);ship.menu.open_wiki()
 var wiki=ship.menu.wiki
 wiki.jump("magic");wiki.illustrated()
 check(lib.visible and lib.rows[lib.cursor].id=="guide/magic","Encyclopedia opens the corresponding illustrated guide")
 ship.comms.close()
 check(wiki.visible and ship.menu.visible and ship.paused,"Return to the existing encyclopedia")
 ship._pause(false)
 ship.kit.record("pearpuff",0);ship.kit.record("dew-weaver",0)
 ship.kit.record("sunbell",0);ship.kit.record("magnetite",0);ship.kit.record("duskbrush",0)
 var fish:Dictionary=ship.Catch.specimen(1,7.)
 s.fish.append(fish)
 check(s.save(ship.rows),"Save a catch")
 s.fish.clear()
 check(s.save(ship.rows),"After a meal")
 ship._load_profile("reader");ship._pause(false)
 await open_book()
 check(lib.book.shelves[0].size()==4 and lib.book.facts.has("glassfin"),"Remember the fish after removal")
 await shot("library")
 click_item(lib.buttons[0])
 check(lib.stage.visible,"Spin a creature")
 await shot("fox")
 press(JOY_BUTTON_DPAD_RIGHT)
 check(lib.cursor==1,"Pad browses the shelf")
 await shot("fauna")
 for pair in [[1,"herbarium"],[2,"mineral"],[6,"scanner"]]:
  lib.back();click_item(lib.buttons[pair[0]])
  check(lib.stage.visible,pair[1]+" mesh")
  await shot(pair[1])
 lib.change(-1);await shot("wand")
 lib.back()
 lib.query.text="sunbell";lib.search("sunbell")
 check(lib.rows[0].id=="sunbell","Discovery before related topics")
 lib.back()
 var world=ship.flight.avionics.world
 world.lumi=true;lib.book.compile(ship)
 check(lib.book.facts.has("people/lumi"),"Contact reveals its own people")
 world.lumi=false
 lib.back();ship.comms.close()
 ship._load_profile("other");ship._pause(false)
 await open_book()
 check(lib.book.shelves[0].is_empty() and not lib.book.facts.has("people/lumi"),"Private log isolated")
 lib.pick(7);lib.chapter=0;lib.refresh()
 var lesson:String=lib.rows[0].lesson
 lib.train()
 check(not lib.visible and not ship.comms.visible and ship.training.lesson==lesson,"Practice from the reader")
 print("SEEKER LIBRARY: ", "PASS" if failures.is_empty() else failures)
 quit(int(not failures.is_empty()))
