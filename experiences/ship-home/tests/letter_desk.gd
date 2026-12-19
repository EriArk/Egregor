# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const PC=preload("res://scripts/ship_computer.gd")
const World=preload("res://scripts/region_director.gd")
class Storage:
 var model:="saucer"
 var observations:={}
 var field_scans:={}
 var hare_note:=""
 var recall:={}
 var writable:=false
 var survey_started:=false
 var tracked_job:=""
 var region_state:={}
 var hare_started:=false
 func save(_rows)->bool:return writable

class Visitor extends Node3D:
 var walking:=true
 var velocity:=Vector3.ZERO
 func acknowledge(_where)->void:pass

class Pilot extends Node:
 var computer
 var survey=preload("res://scripts/orchard_survey.gd").new()
 var profile:="local"
 var outside:=false
 var crew:={"bridge":{"guest":false}}
 var store:=Storage.new()
 var rows:=[]
 var prompts:=preload("res://scripts/ship_prompts.gd").new()
 var art:=preload("res://scripts/interior.gd").new()
 var walker:=Visitor.new()
 var flight:={"avionics":{"world":World.new(),"installed":[],"CATALOG":World.R.CONTACTS},
  "berth":0,"mode":1,"Mode":{"BERTH":1},"Regions":World.R}
 func passage_site()->int:return flight.Regions.BERTH_CONTACT[flight.berth]
 func visit_berth()->int:return flight.berth
 func arrive(contact:int)->void:flight.berth=flight.Regions.CONTACTS[contact].site

var errors:=0
func check(ok:bool,reason:String) -> void:
 if not ok:errors+=1;push_error(reason)

func _initialize()->void:
 call_deferred("tour")

func tour()->void:
 var h:=Pilot.new()
 h.add_child(h.survey);h.survey.home=h
 for node in [h.survey.lens,h.survey.body,h.survey.heading,h.survey.camera]:h.add_child(node)
 root.add_child(h);h.add_child(h.prompts)
 var pc=PC.new()
 pc.ship=h;h.computer=pc
 pc.workshop={"busy":false,"profile_id":"","inventory":{},"notice":""}
 h.add_child(pc)
 var w=h.flight.avionics.world
 pc.open(pc.LOGBOOK,0)
 var idx:int=pc.items.find_custom(func(r):return r.get("letter")=="inbox")
 check(idx>=0,"Logbook entry")
 if idx<0:quit(1);return
 pc.select(idx);pc.activate()
 check(pc.page==pc.LETTERS and pc.page!=pc.MAINTENANCE,"Mail and service have separate pages")
 check(pc.items.size()==11 and pc.items[0].key=="loaf","Local lead first")
 pc.activate()
 check(pc.page==pc.REPLY,"Open correspondence")
 pc.activate()
 check(w.record.post.is_empty() and pc.notice.text.contains("Could not save"),"Save rollback")
 h.store.writable=true
 pc.activate()
 check(pc.items[0].letter=="journal" and pc.action.text=="Open journal","Accepted mission uses the journal")
 h.arrive(14);pc.refresh()
 check(pc.items[1].letter=="answer","Choice offered")
 pc.select(1);pc.activate()
 check(w.record.post.loaf.path==1,"Choice persisted")
 h.arrive(8);pc.refresh();pc.activate()
 check(w.record.post.loaf.step==3,"Keepsake")
 h.arrive(0);pc.refresh();pc.activate()
 check(pc.items[0].name=="A spool of oven noise","Epilogue")
 pc.leave_page()
 check(pc.page==pc.LETTERS and pc.items.back().key=="loaf","Album")
 pc.leave_page()
 check(pc.page==pc.LOGBOOK and pc.index==idx and pc.items[pc.index].get("letter")=="inbox","Return to the same log entry")
 var visitors=preload("res://scripts/orchard_encounter.gd").new()
 var pier:=Node3D.new();h.add_child(pier);h.add_child(h.walker)
 h.outside=true;h.arrive(18)
 h.flight.workrooms={h.visit_berth():{"parent":pier}}
 h.walker.position=visitors.STOOP
 visitors.sync(h)
 check(visitors.nearby(h)=="orchard/letters" and visitors.visitor_key=="shoal","Meet Eda on the quay")
 visitors.interact(h,"letters")
 check(pc.page==pc.REPLY and pc.letter_key=="shoal","Open directly beside the workroom")
 pc.leave_page();pc.leave_page()
 check(not pc.visible,"Return to the quay")
 pc.open(pc.LETTERS,0)
 var spot=visitors.objects.letters
 visitors.sync(h)
 check(spot==visitors.objects.letters,"Only one visitor")
 for i in 3:
  var port:int=[18,15,1][i]
  check(w.record.Post.act(w.record,"shoal",i,0 if i==1 else -1,port,w.now),"Visit "+str(port))
 visitors.sync(h)
 check(spot!=visitors.objects.letters,"Return pennant")
 h.crew.bridge.guest=true;pc.refresh()
 visitors.sync(h)
 check(not visitors.objects.has("letters"),"Private shore state")
 check(pc.items.size()==1 and not pc.action.visible,"Guest privacy")
 h.queue_free()
 await process_frame
 if not errors:print("PASS: ship computer, branching, failed write, navigation, keepsake and guest privacy")
 quit(1 if errors else 0)
