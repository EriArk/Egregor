# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only the lost case needs the captain's help. A scientist or passenger
## writes when a boat actually arrives. No errands just to collect mail.
const Desk=preload("album.gd")
const Text=Desk.Text
const Pen=Desk.Pen
const Line=Desk.Line
const Ors=Desk.Ors
const Story=Desk.Story
const KEY:=Desk.KEY

static func entry(h,past:bool)->Dictionary:
 var w=h.flight.avionics.world
 var note:Dictionary=w.record.clock_post
 if note.is_empty():return {}
 var author:=Story.reply(note,w.now)
 if past==author.is_empty():return {}
 if not past and (note.choice!="private" or not note.sent.is_empty()):return {}
 var source:=Ors.t("name")
 var title:=Pen.t("rider_subject")
 var tip:=""
 var body:=""
 var lead:=""
 var footer:=""
 var goal:=-1
 var art:="timetable"
 if past:
  source=Pen.t(author+"_from")
  title=Pen.t(author+"_subject")
  art="souvenir"
  body=Pen.t(author)
  match author:
   "rider":
    tip=Text.t("arrival")%Ors.R.CONTACTS[Story.ATOLL].name
    footer=Line.NAMES[Line.IRIS]+"  ·  "+Ors.R.CONTACTS[Story.ATOLL].name
   "tisa":
    var tour:=Line.service(int(note.tour)*Line.LEG,Story.Sight.LINE)
    tip=Line.NAMES[Story.Sight.LINE]+"  ·  "+Ors.R.CONTACTS[tour.origin].name+" → "+Ors.R.CONTACTS[tour.dest].name
    footer=Text.t("subject")
   "nox":
    tip=Text.t("proof")
    footer=Ors.R.CONTACTS[Story.LAB].name
    lead=Desk.Hand.t("measure")%Desk.Hand.duration(note.second)
 else:
  var searching:bool=note.found.is_empty()
  var line:=Ors.duty(w) if searching else Line.IRIS
  var route:Array=Line.ROUTES[line]
  var port:int=h.passage_site()
  goal=port if searching and port in route else Story.QUAY
  tip=Text.t("ask")%Line.NAMES[line] if searching else Text.t("need")
  body=Pen.t("note") if searching else Text.t("carry")
  if searching:lead=Ors.t("onboard") if Line.travelling(w.passage) and Line.route(w.passage)==line else Ors.t("active")%[Line.NAMES[line],Ors.R.CONTACTS[route[0]].name,Ors.R.CONTACTS[route[1]].name]
  footer=Ors.t("pier")%Line.PIERS[line]
 return {"key":KEY,"title":title,"art":"receiver","ink":art,"outcome":note.choice,
  "bazaar_stamp":true,"history":past,"goal":goal,"pay":0,"tip":tip,"steps":[[tip,past]],
  "drop":"","locked":"","contact":source,"note":body,"lead":lead,"footer":footer,
  "pilot":h.profile,"session":h.store.pilot.get_instance_id(),
  "stamp":{"choice":note.choice,"at":note.at,"case":note.get("found",{}).get("at",-1),"author":author,"line":Ors.duty(w)},
  "pin":h.store.tracked_job}
