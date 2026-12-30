# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Private, per-captain follow-through. Only an explicitly published
## timetable may leave this book. No fare, signature, second passenger,
## institution or route unlock is minted by the letter.
const Proof=preload("recorder.gd")
const Witness=preload("../linden_people/witness.gd")
const Sight=Proof.Sight
const Line=Proof.Line
const MODES:=["public","science","private"]
const QUAY:=19
const ATOLL:=14
const LAB:=15

static func question(book)->bool:
 return Proof.complete(book.escapement) and not book.watch_reel.is_empty()

static func write(w,choice:String)->Dictionary:
 if not question(w.record) or not w.record.clock_post.is_empty() or choice not in MODES:return {}
 var note:={"choice":choice,"at":w.now}
 match choice:
  "public":note.tour=-1
  "science":
   # The receiving lab makes its own observation. A missed run cannot
   # silently promote the captain's original observation to two results.
   note.second=Proof.arm(w.now,Proof.PASS)
   if note.second.is_empty():return {}
  "private":
   note.found={}
   note.sent={}
 return note

static func _leg(w)->Dictionary:
 return {"at":w.now,"ticket":w.passage.duplicate(true),"shown":false}

static func collect(w)->Dictionary:
 var note:Dictionary=w.record.clock_post
 if note.get("choice")!="private" or not note.found.is_empty():return {}
 var claim:=_leg(w)
 if not Witness.valid(claim,w.now,{}):return {}
 var line:=Line.route(claim.ticket)
 if line!=(Line.LINK if w.corridor in Line.PLANS else Line.IRIS):return {}
 if line==Line.LINK and claim.ticket.plan!=w.corridor:return {}
 var updated:=note.duplicate(true)
 updated.found=claim
 board(updated,w)
 return updated

# When Ors works on Linden (or on the return from the atoll), the
# captain takes the sealed case across to Iris. Only a paid outbound
# segment to Glass Atoll puts it into the custody of the ferry crew.
static func board(note:Dictionary,w)->bool:
 if note.get("choice")!="private" or note.found.is_empty() or not note.sent.is_empty():return false
 var receipt:=_leg(w)
 if not _correct_boat(receipt,w.now,int(note.found.at)):return false
 note.sent=receipt
 return true

static func _correct_boat(stamp:Variant,now:int,earliest:int)->bool:
 if not Witness.valid(stamp,now,{}) or stamp.is_empty() or stamp.at<earliest:return false
 if Line.route(stamp.ticket)!=Line.IRIS:return false
 var run:=Line.voyage(stamp.ticket)
 return run.origin==QUAY and run.dest==ATOLL and stamp.at<run.arrive

static func away(w)->bool:
 var post:Dictionary=w.record.clock_post
 return post.get("choice")=="public" and post.tour>=0 and w.now<(post.tour+2)*Line.LEG

static func tick(w)->void:
 var note:Dictionary=w.record.clock_post
 match note.choice:
  "public":
   if note.tour>=0 or w.now%Line.LEG!=Line.DWELL:return
   if w.cafe_host and w.cafe_host.get_ref():return
   var run:=Line.service(w.now,Sight.LINE)
   if run.origin==Sight.Course.COVE and preload("excursion.gd").eligible(w,run):
    note.tour=run.number
  "science":
   var next:Dictionary=note.second
   if Proof.complete(next):return
   Proof.tick(next,w.now,w.passage)
   if next.lost:
    var retry:=Proof.arm(w.now,Proof.PASS)
    if not retry.is_empty():note.second=retry
  "private":pass

static func reply(note:Dictionary,now:int)->String:
 match note.get("choice"):
  "public":
   if note.tour>=0 and now>=(note.tour+1)*Line.LEG:return "tisa"
  "science":
   if Proof.complete(note.second):return "nox"
  "private":
   if not note.sent.is_empty() and now>=Line.arrival(note.sent.ticket):return "rider"
 return ""

static func valid(note:Variant,now:int,measured:Dictionary,tape:Dictionary)->bool:
 if not note is Dictionary:return false
 if note.is_empty():return true
 if not Line.whole(note.get("at")) or not Proof.complete(measured) or tape.is_empty():return false
 if note.at<maxi(int(measured.checked),int(tape.at)) or note.at>now:return false
 match note.get("choice"):
  "public":
   if note.size()!=3 or not Line.whole(note.get("tour")):return false
   if note.tour==-1:return true
   if note.tour<0 or note.tour>now:return false
   var run:=Line.service(int(note.tour)*Line.LEG,Sight.LINE)
   return run.origin==Sight.Course.COVE and run.leave>note.at and run.leave<=now
  "science":
   if note.size()!=3 or not Proof.valid(note.get("second"),now):return false
   var second:Dictionary=note.second
   return not second.is_empty() and second.armed>=note.at and second.prediction==Proof.PASS
  "private":
   if note.size()!=4 or not Witness.valid(note.get("found"),now,{}) or not note.get("sent") is Dictionary:return false
   if note.found.is_empty():return note.sent.is_empty()
   if note.found.at<note.at:return false
   return note.sent.is_empty() or _correct_boat(note.sent,now,int(note.found.at))
 return false

static func restore(data:Dictionary)->Dictionary:
 if data.is_empty():return {}
 var note:=data.duplicate(true)
 note.at=int(data.at)
 match note.choice:
  "public":note.tour=int(data.tour)
  "science":note.second=Proof.restore(data.second)
  "private":
   note.found=Witness.restore(data.found)
   note.sent=Witness.restore(data.sent)
 return note
