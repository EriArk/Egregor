# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
var t
var menu
var pc

func tick():
 t._process(.1)

func run():
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.appearance_changed.disconnect(h._appearance)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://library-"+str(Time.get_ticks_usec());h._load_profile("reader");h._pause(false)
 t=h.training;menu=h.menu;pc=h.computer
 await frames(10);h._pause(true)
 menu.open_wiki();var wiki=menu.wiki
 var count:=0
 for chapter in wiki.BOOK:
  for row in wiki.BOOK[chapter]:
   count+=1
   check(row.size()==8 and row[3] in t.LESSONS and row[4] in wiki.topics,"Valid exercise and related page "+row[0])
   wiki.jump(row[0])
   check(wiki.current()==row,"Locate "+row[0])
   var font:=ThemeDB.fallback_font
   for note in wiki.notes:
    var high:=font.get_multiline_string_size(note.text,HORIZONTAL_ALIGNMENT_LEFT,555,note.get_theme_font_size("font_size")).y
    check(high<=76,"Text fits "+row[0]+" "+str(high))
   wiki.follow();check(wiki.current()[0]==row[4],"Follow")
   wiki.back();check(wiki.current()==row,"Return to prior article")
 check(count==wiki.topics.size() and t.done.is_empty(),"Unique articles and no credit for reading")
 for id in t.GOALS:
  t.tasks.achieved(id)
 wiki.search.text="reedhare";wiki.filter("reedhare")
 check(wiki.current()[0]=="tracks","Title outranks matches in prose")
 for query in ["Квест","рыбалка","исследования"]:
  wiki.filter(query)
  check(wiki.current()[0]=={"Квест":"jobs","рыбалка":"fish","исследования":"chart"}[query],"Russian search "+query)
 wiki.search.text="";wiki.search.grab_focus()
 for character in "island mapping":
  for down in [true,false]:
   var key_event:=InputEventKey.new()
   key_event.keycode=character.to_upper().unicode_at(0);key_event.unicode=character.unicode_at(0);key_event.pressed=down
   Input.parse_input_event(key_event);Input.flush_buffered_events()
 check(wiki.search.text=="island mapping" and wiki.search.has_focus() and menu.page=="wiki","Search accepts spaces and the P pause key")
 wiki.finish_search()
 wiki.filter("unfindable");check(wiki.matches.is_empty() and not wiki.start.visible,"Empty search")
 wiki.search.text="";wiki.filter("");tap(JOY_BUTTON_X)
 check(wiki.keyboard.visible,"Gamepad can search")
 tap(JOY_BUTTON_B);check(wiki.search.text=="q","Pad enters text")
 tap(JOY_BUTTON_A);check(not wiki.keyboard.visible and menu.page=="wiki","Close only keyboard")
 wiki.jump("air");tap(JOY_BUTTON_B)
 check(menu.page=="course" and menu.course.drill=="dash","Simulator from article")
 tap(JOY_BUTTON_START);await frames(3)
 check(menu.page=="training" and h.paused and not menu.course,"Exit simulator to training")
 menu.open_wiki();wiki.search.text="исследования";wiki.filter(wiki.search.text);wiki.practice()
 check(t.lesson=="charting" and not h.paused and not wiki.visible,"Live lesson from encyclopedia")
 var f=h.flight;var a=f.avionics;var world=a.world;var s=world.survey
 tick()
 check(s.active<0 and t.step==0,"Guidance cannot sign a contract")
 f.reset(6);check(s.take(18,15),"Accept chart")
 tick();check(t.step==1,"Survey active")
 s.mask=7;tick();check(t.cue[1].contains("3 / 20"),"Real coverage")
 s.mask=(1<<20)-1;tick()
 check(t.step==3 and not t.done.has("charting"),"Still needs filing")
 pc.survey_order(18);tick()
 check(t.done.has("charting") and s.reports.has("18"),"Actually filed")
 t.begin("desk");pc.open(pc.BOARD,0);tick()
 check(t.step==1,"Read local board")
 pc.open(pc.LOGBOOK,0);tick();check(t.done.has("desk"),"Open the log");pc.close()
 var book=world.orbital
 var order:Dictionary=book.offers(world,15).back()
 check(book.accept(world,15,order.id),"Accept assignment before lesson")
 t.begin("orbital");tick()
 check(t.step==1,"Resume accepted work")
 check(book.release(world,order.id),"Release without payment")
 tick();check(t.step==0 and "orbital" not in t.done,"No credit for cancelled job")
 check(book.accept(world,15,order.id),"Rebook")
 for i in order.steps.size():check(book.prove(world,order.id,order.target,i),"Assigned objective")
 tick();check("orbital" not in t.done,"No handover yet")
 check(book.land(world,15)!="","Receipt issued");tick()
 check("orbital" in t.done,"Finish on payment")
 t.begin("team");tick()
 check(world.Trip.start(world,"pilot"),"Board the expedition");tick()
 check(t.step==1 and world.Trip.land(world,1,"private"),"Arrive on the island")
 tick();check(t.step==2,"Find samples")
 world.expedition.samples=world.expedition.need;tick()
 check(t.step==3 and world.Trip.pack(world),"Seal the field case")
 tick();check(t.step==4 and world.Trip.load_return(world),"Reload")
 check(world.Trip.land(world,15,"private"),"Return the team")
 tick();check(t.step==5 and world.Trip.file(world),"File with the lab")
 tick();check("team" in t.done,"Filed case")
 t.begin("team");tick();check(t.lesson=="team" and t.step==0,"Old case cannot finish a new lesson")
 t.begin("journal");tick()
 check(t.lesson=="journal","No quest instruction credit before opening the journal")
 h._pause(true);h.menu.open_journal();t.tasks.update()
 check("journal" in t.done,"Practice opens the real journal")
 h._pause(false)
 t.begin("biology");tick();h.store.survey_started=true;tick()
 h.store.observations["glassfin"]={"species":"glassfin"};tick()
 check(t.done.has("biology"),"Biology reads the saved register")
 t.begin("tracks");tick();h.store.hare_note="seen";tick()
 check(t.lesson=="tracks","Sighting still needs filing")
 h.store.hare_note="filed";tick();check("tracks" in t.done,"Wildlife report")
 t.begin("meal");tick();h.galley.open();tick()
 h.galley.step=h.galley.Step.STIR;tick();check(t.step==1,"Cooking in progress")
 h.galley.step=h.galley.Step.RESULT;tick();check("meal" in t.done,"Plating complete")
 h.galley.close()
 t.begin("hold");pc.open(1);tick();check("hold" in t.done,"Practice observes Cargo")
 pc.close();h._pause(true);menu.open_training();menu.open_wiki()
 wiki.jump("voice");wiki.practice()
 check(t.lesson=="voice" and not paused,"Pin the voice routing goal")
 h._pause(true);menu.open_training()
 check(menu.items.any(func(b):return b.text.contains("Resume")),"Resume a pinned goal")
 menu.stop_training();h._pause(false)
 t._switch_pilot()
 check("team" in t.done and "voice" not in t.done,"Persist only achieved tasks")
 print("ACADEMY LIBRARY: ","PASS" if errors.is_empty() else str(errors),"   topics ",count," lessons ",t.LESSONS.size())
 h.queue_free();await process_frame;quit(int(not errors.is_empty()))
