# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Photos=preload("res://scripts/resident_portraits.gd")
const World=preload("res://scripts/region_director.gd")
const Desk=preload("res://scripts/artel_desk.gd")
var errors:=0

func check(yes:bool,label:String):
 if not yes:
  push_error(label)
  errors+=1

func _initialize():
 var w:=World.new()
 var group:={"id":"line-1","title":"Survey team","seats":2}
 var offered:=w.travellers(group)
 check(w.passengers()==0,"A preview must not create passengers")
 check(Photos.key(offered[0])!=Photos.key(offered[1]),"Passengers are keyed individually")
 w.embark_party(group.id,group.title,group.seats)
 check(Photos.key(w.travellers()[0])==Photos.key(offered[0]),"Same face in the lounge and aboard")
 var named:=Photos.key(w.Ticket.passenger())
 check(named[0]==Photos.Citizen.Identity.SELLA,"Featured through-ticket passenger keeps her look")
 check(w.company.register_at(w,18,1),"Workroom fixture")
 var before:=w.snapshot()
 for job:String in w.company.ROLES:
  var worker:=Photos.key(Desk.employee(w,job))
  check(worker[0]=="workroom/18/"+job and worker[1]==w.company.person(job).portrait,"Applicant matches the quay")
  check(worker[2]==(Color(w.districts[18].color) if job=="hand" else Color(Desk.Quay.INK)),"Workroom livery")
  check(worker[3]==("fitter" if job=="hand" else "attendant"),"Worker occupation")
 check(before==w.snapshot(),"Preparing portraits only reads the simulation")
 if DisplayServer.get_name()=="headless":
  var panel:=Control.new()
  root.add_child(panel)
  Photos.draw(panel,Rect2(0,0,52,52),offered[0])
  check(Photos._requests.is_empty() and Photos._prints.is_empty(),"Headless tests skip GPU work")
  panel.free()
 if not errors:print("PASS: passenger, named traveller and workroom portrait keys")
 quit(1 if errors else 0)
