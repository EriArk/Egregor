# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The announcement owns the choice of sailing. Reed only supplies a seat.
const Course=preload("../pier03/ferry/course.gd")
const Line=preload("../public_line.gd")
const Company=preload("../supper/company.gd")
const L=preload("../game_language.gd")
const TISA:=Company.TISA
const WINDOW:="See that smudge? I’ve wiped it off three times. Every time I look for the clock, my nose goes right back on the glass."

static func _outbound(run:Dictionary)->bool:
 return run.get("origin")==Course.COVE and run.get("dest")==Course.LAB and run.get("number",-1)>=0

# Called at doors closed, after TransitExchange seated the workers. Seat 01
# and the two field places are outside run.riders, even on a last-second board.
static func eligible(w,run:Dictionary)->bool:
 if not _outbound(run) or w.now!=run.leave:return false
 # A failed landing can still be holding the physical boat at the last pier.
 if Line.travelling(w.passage) and Line.route(w.passage)==Course.LINE and w.passage.leg!=run.number:return false
 var taken:int=w.transit.riders(Course.LINE,run,w.corridor).size()
 if w.Ticket.held(w.record.memories,Course.LINE,run):taken+=1
 return taken<run.riders

# The saved sailing survives a reload. A transfer or a later reservation
# must never reassign the visit to a different service.
static func aboard(w,run:Dictionary)->bool:
 if not _outbound(run) or w.now<run.leave or w.now>=run.arrive:return false
 var post=w.record.get("clock_post")
 return post is Dictionary and post.get("choice")=="public" and post.get("tour",-1)==run.number

static func passenger()->Dictionary:
 var person:Dictionary=Company.PEOPLE[TISA].duplicate()
 person.id=TISA
 person.label=Company.title(TISA)
 return person

static func speech()->String:
 return L.t(WINDOW,"meridian-excursion")
