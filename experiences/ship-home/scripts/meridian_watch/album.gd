# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A letter and a timetable from the *existing* archive, in the same
## album as the other port stories. No visit to Sella or second meal.
const Story=preload("correspondence.gd")
const Hand=preload("inscription.gd")
const Text=preload("lettering.gd")
const Pen=preload("afterword.gd")
const Archive=preload("../orchard_passage.gd")
const Ors=preload("../linden_people/words.gd")
const Dinner=preload("../supper/receipt.gd")
const Save=preload("../yard_work/desk.gd")
const Line=Story.Line
const KEY:="return-flight/watch-post"

static func ready(h)->bool:
 var book=h.flight.avionics.world.record
 return book.get("escapement") is Dictionary and Story.question(book) and Dinner.owner(h) \
  and h.store.pilot.world==h.flight.avionics.world

# An index entry and its reading page have the same identity, never the
# story state or reply index of a different sender in personal_post.
static func card(part:String,title:String,detail:String,prose:String)->Dictionary:
 return {"id":KEY+"/"+part,"key":KEY,"letter":part,"name":title,"measure":detail,
  "body":prose,"cta":"","symbol":"chat","choice":-1,"step":-1,"correspondence":true,"window":true}

static func _status(w)->String:
 var note:Dictionary=w.record.clock_post
 if note.is_empty():return Pen.t("ask")
 if note.choice=="private" and not note.found.is_empty():
  return Text.t("carry" if note.sent.is_empty() else "iris_wait")
 return Text.t(note.choice+"_wait")

static func _cover(w)->Dictionary:
 var book=w.record
 var result:=Story.reply(book.clock_post,w.now)
 if result!="":
  return card("answer-received",Pen.t(result+"_subject"),Pen.t(result+"_from"),Pen.t(result))
 var row:=card("question",Text.t("subject"),Ors.t("name"),_status(w))
 if book.clock_post.is_empty():row.cta=Hand.L.t("Choose your reply","insets-paper")
 return row

static func inbox(pc)->void:
 if not ready(pc.ship):return
 var w=pc.ship.flight.avionics.world
 var row:=_cover(w)
 row.merge({"rank":2,"tag":Hand.t("badge"),"sender":row.measure,
  "port":Hand.t("title"),"withdrawn":false})
 row.cta=Hand.L.t("Read letter","services-paper")
 pc.items.append(row)

static func _photo(book)->Dictionary:
 var source:="photo" if book.dinner.get("photo")==Dinner.SOUVENIR else "borrow"
 return card("picture",Text.t("match"),Hand.t("title"),Text.t(source))

static func _comparison(book)->Dictionary:
 var evidence:=Text.t("cross")%[book.watch_reel.lead_ms,Hand.duration(book.escapement)]
 return card("hands",Hand.t("name"),Ors.t("name"),evidence)

static func _archive()->Dictionary:
 var clue:Array=Archive.CLUES.archive
 return card("archive",Text.t("archive"),Hand.L.t(clue[1],"orchard"),Hand.L.t(clue[2],"orchard"))

static func _option(i:int)->Dictionary:
 var mode:String=Story.MODES[i]
 var row:=card("answer",Pen.t(mode),Text.t("options"),Pen.t(mode+"_check"))
 row.id+="/"+mode
 row.choice=i
 row.tag=""
 row.cta=Pen.t(mode)
 return row

static func read(pc)->bool:
 if not ready(pc.ship):return false
 var w=pc.ship.flight.avionics.world
 var book=w.record
 var note:Dictionary=book.clock_post
 pc.latest_label.text=Hand.t("title")
 pc.items.append(_cover(w))
 if note.is_empty():
  # Keep all replies together on the next shelf. The first page remains
  # a readable set of attachments and offers a shortcut to the reply.
  pc.items.append(_photo(book))
  pc.items.append(_archive())
  pc.items.append(_comparison(book))
  for i in Story.MODES.size():pc.items.append(_option(i))
  return true
 if note.choice=="private":
  pc.items.append(card("bench",Pen.t("rider_subject"),Pen.t("rider_from"),Pen.t("note")))
 pc.items.append(card("sent",Pen.t(note.choice),Ors.t("name"),Pen.t(note.choice+"_check")))
 pc.items.append(_photo(book))
 pc.items.append(_archive())
 pc.items.append(_comparison(book))
 return true

static func open(pc,row:Dictionary)->void:
 if not ready(pc.ship) or row.key!=KEY:return
 if pc.page==pc.REPLY and pc.letter_key==KEY and row.letter=="question":
  var first:int=pc.items.find_custom(func(item):return item.get("window",false) and item.letter=="answer")
  if first>=0:pc.select(first)
  return
 if pc.page!=pc.LETTERS:return
 pc.reply_back=pc.page
 pc.letter_key=KEY
 pc.memory[pc.REPLY]=0
 pc.select_page(pc.REPLY)

static func terms(pc,row:Dictionary)->Dictionary:
 var h=pc.ship
 if pc.page!=pc.REPLY or pc.letter_key!=KEY or not ready(h) or not h.store.writable:return {}
 var book=h.flight.avionics.world.record
 if not book.clock_post.is_empty() or row.letter!="answer":return {}
 var index:int=row.choice
 if index<0 or index>=Story.MODES.size() or row!=_option(index):return {}
 return {"actor":h.store.pilot.get_instance_id(),"when":book.escapement.checked,
  "reel":book.watch_reel.at,"choice":Story.MODES[index]}

# Called exclusively from the same review sheet used by port letters.
static func confirm(pc,offer:Dictionary)->void:
 if offer.is_empty() or pc.index<0 or pc.index>=pc.items.size() or terms(pc,pc.items[pc.index])!=offer:return
 var w=pc.ship.flight.avionics.world
 var note:=Story.write(w,offer.choice)
 if note.is_empty():return
 w.record.clock_post=note
 if not Save.save_campaign(pc.ship):
  w.record.clock_post={}
  pc.ship.notify(Text.t("error"))
  return
 pc.memory[pc.REPLY]=0
 pc.refresh()
 pc.select(0)
 pc.ship.notify(Text.t("pending" if note.choice=="public" and not pc.captain_freight.reed.open else "saved"))
