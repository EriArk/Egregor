# SPDX-License-Identifier: GPL-3.0-or-later
extends "workbench_panels.gd"
var lib
func shot(label:String):
 for i in 4:await process_frame
 await capture(label)

func key(code:Key):
 for down in [true,false]:
  var e:=InputEventKey.new()
  e.keycode=code;e.physical_keycode=code;e.pressed=down;root.push_input(e,true)

func open_book():
 ship._pause(true);ship.menu.open_wiki()
 lib=ship.menu.wiki.library
 await frames(2)
 click_item(ship.menu.wiki.get_node("Library"))
 check(lib.is_visible_in_tree() and lib.at_home() and not ship.comms.visible and ship.menu.section_name()=="Encyclopedia","Browse all eight volumes without the wrist terminal")

func run():
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 var s=ship.store
 s.directory="user://seeker-"+str(Time.get_ticks_usec())
 ship._load_profile("reader");await frames(8);ship._pause(false);ship.training.dismiss_intro()
 await open_book()
 check(lib.book.shelves[0].is_empty() and lib.book.articles.size()>=80,"New pilot can read guides without knowing species")
 check(lib.book.find_entries("Pale Harbour").is_empty() and not lib.book.facts.has("people/lumi") and not lib.book.facts.has("port/orchard"),"Protect hidden regions")
 check(lib.book.find_entries("рыбалка").size()>0,"Search guide aliases")
 await shot("first-library")
 press(JOY_BUTTON_B)
 check(lib.volume==7 and lib.practice.visible,"Read illustrated help")
 var next:int=posmod(lib.chapter+1,lib.book.chapters.size())
 for amount in [1.,0.]:
  var trigger:=InputEventJoypadMotion.new()
  trigger.axis=JOY_AXIS_TRIGGER_RIGHT;trigger.axis_value=amount
  root.push_input(trigger,true)
 check(lib.chapter==next,"Right trigger changes chapter inside the encyclopedia")
 await shot("guide")
 click_item(lib.enlarge)
 check(lib.expanded,"Open illustration")
 key(KEY_SPACE)
 check(not lib.expanded and lib.visible,"Space returns to the page without starting a lesson")
 for chapter in lib.book.chapters:
  for page in lib.book.chapters[chapter]:
   check(page.lesson in ship.training.LESSONS and lib.plate(lib.photo_for(page))!=null,"Illustrated article "+page.title)
 lib.back();lib.back()
 var wiki=ship.menu.wiki
 wiki.search.text="рыбалка";wiki.filter(wiki.search.text);wiki.follow()
 var article:String=wiki.current()[0]
 press(JOY_BUTTON_Y)
 check(lib.at_home() and lib.buttons.size()==8 and not ship.comms.visible,"Library shortcut opens the shelf first")
 click_item(lib.buttons[7])
 check(lib.visible and lib.rows[lib.cursor].id=="guide/"+article,"Guides retains the corresponding illustrated article")
 press(JOY_BUTTON_A);press(JOY_BUTTON_A)
 check(not lib.visible and wiki.current()[0]==article and wiki.history.size()==1 and ship.paused,"Back restores the previous article and history")
 wiki.back()
 check(wiki.search.text=="рыбалка" and wiki.current()[0]=="fish","Search survives a library visit")
 wiki.jump("magic");key(KEY_L)
 check(lib.visible and lib.at_home(),"Keyboard shortcut opens the shelves")
 press(JOY_BUTTON_X);press(JOY_BUTTON_B);press(JOY_BUTTON_A)
 check(lib.visible and lib.query.text=="q" and not lib.keyboard.visible,"Gamepad search stays in library")
 press(JOY_BUTTON_LEFT_SHOULDER)
 check(ship.comms.visible and ship.comms.title.is_visible_in_tree() and not lib.visible and lib.book.facts.is_empty(),"L1 switches to communication and clears reader state")
 await shot("field-link")
 press(JOY_BUTTON_RIGHT_SHOULDER)
 check(not ship.comms.visible and wiki.visible and not lib.visible,"R1 returns to the encyclopedia")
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
 check(lib.buttons.all(func(b):return b.visible and b.get_rect().end.x<1080 and b.get_rect().end.y<594),"All covers fit the notebook")
 await shot("library")
 click_item(lib.buttons[0])
 check(lib.stage.visible,"Spin a creature")
 var stick:=InputEventJoypadMotion.new()
 stick.axis=JOY_AXIS_RIGHT_X;stick.axis_value=0.7;root.push_input(stick,true)
 check(lib.stage.spin>0.6,"Right stick turns the display")
 stick.axis_value=0.;root.push_input(stick,true)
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
 await shot("library-search")
 lib.back()
 var world=ship.flight.avionics.world
 world.lumi=true;lib.book.compile(ship)
 check(lib.book.facts.has("people/lumi"),"Contact reveals its own people")
 world.lumi=false
 lib.back();ship._pause(false)
 check(not lib.visible and lib.stage.viewport3d==null and lib.photos.is_empty(),"Closing the notebook releases its exhibit")
 ship._load_profile("other");ship._pause(false)
 await open_book()
 check(lib.book.shelves[0].is_empty() and not lib.book.facts.has("people/lumi"),"Private log isolated")
 lib.pick(7);lib.chapter=0;lib.cursor=0;lib.refresh()
 var lesson:String=lib.rows[0].lesson
 lib.train()
 check(not lib.visible and not ship.comms.visible and ship.training.lesson==lesson,"Practice from the reader")
 print("SEEKER LIBRARY: ", "PASS" if failures.is_empty() else failures)
 quit(int(not failures.is_empty()))
