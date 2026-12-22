# SPDX-License-Identifier: GPL-3.0-or-later
extends "office_strip.gd"
## Totals come from the permanent record. The receipt strip is intentionally
## shorter and can contain multiple entries from the same field.
const Book=preload("captain_record.gd")
var filters:Array[Button]=[]
var tracks:Array[String]=[]

func setup(computer):
 super.setup(computer)
 for i in Book.TRACKS.size():filters.append(hit(Rect2(),"",focus_track.bind(i)))

func focus_track(i:int):
 if i>=tracks.size():return
 var n:int=pc.items.find_custom(func(r):return r.get("orchard")=="stats-"+tracks[i])
 if n>=0:pc.select(n)

func present():
 display(497,94)
 tracks.clear()
 for t in Book.TRACKS:
  if t in pc.ship.flight.avionics.world.record.totals:tracks.append(t)
 for i in filters.size():
  var b:=filters[i]
  b.visible=i<tracks.size()
  if not b.visible:continue
  b.accessibility_name=Book.TRACKS[tracks[i]][0]
  b.position=Vector2(66+248*(i%2),149+63*(i/2));b.size=Vector2(238,55)

func card(row:Dictionary)->Array:
 var proof:bool=row.orchard.begins_with("proof-")
 return [row.symbol,ICE if proof else S.AQUA,row.name.get_slice("   ·   ",0),row.measure]

func _draw():
 if not visible or pc.page!=pc.RECORD or pc.items.is_empty():return
 ribbon()
 var book=pc.ship.flight.avionics.world.record
 var row:Dictionary=pc.items[pc.index]
 var proof:bool=row.orchard.begins_with("proof-")
 var entry:Dictionary=book.recent[row.orchard.trim_prefix("proof-").to_int()] if proof else {}
 var track:String=entry.track if proof else row.orchard.trim_prefix("stats-")
 var total:=0
 for t in tracks:total+=book.totals[t].count
 box(Rect2(42,96,532,383),FACE,S.LINE,16)
 text(Vector2(71,133),"COMPLETED   /   ALL SHIPS",322,17,S.MUTED)
 strong(Vector2(449,133),str(total),100,23,S.GOLD)
 for i in tracks.size():
  var t:=tracks[i]
  var rect:=filters[i].get_rect()
  var p:=rect.position
  var ink:Color=S.GOLD if t==track else S.AQUA
  box(rect,WELL,ink if t==track else S.LINE,10)
  S.Icons.draw(self,Book.TRACKS[t][1],p+Vector2(23,24),23,ink)
  text(p+Vector2(44,29),Book.TRACKS[t][0],132,17,S.INK)
  text(p+Vector2(179,29),str(book.totals[t].count),47,18,ink,HORIZONTAL_ALIGNMENT_RIGHT)
  gauge(Rect2(p+Vector2(43,40),Vector2(181,5)),book.totals[t].count,total,ink)
 box(Rect2(592,96,644,383),WELL,S.LINE,18)
 text(Vector2(627,139),"RECEIPT" if proof else "CAREER   /   "+Book.TRACKS[track][0].to_upper(),345,17,S.GOLD)
 text(Vector2(960,139),row.measure,240,17,ICE,HORIZONTAL_ALIGNMENT_RIGHT)
 strong(Vector2(628,198),row.name,571,29,S.INK)
 if proof:
  route(Rect2(626,236,577,86),book.R.CONTACTS[entry.origin].name,book.R.CONTACTS[entry.site].name,S.AQUA)
  text(Vector2(630,352),entry.case,553,17,S.MUTED)
 else:
  for item:Dictionary in book.recent:
   if item.track==track:entry=item
  if not entry.is_empty():
   text(Vector2(632,237),"Latest   ·   "+str(entry.outcome),557,20,S.MUTED)
   route(Rect2(626,262,577,79),book.R.CONTACTS[entry.origin].name,book.R.CONTACTS[entry.site].name,S.AQUA)
 var data:Dictionary=entry if proof else book.totals[track]
 label_box(Rect2(621,374,275,81),row.symbol,str(Book.TRACKS[track][2]).capitalize(),str(data.units),S.AQUA)
 label_box(Rect2(913,374,295,81),"market","Credits earned",str(data.paid)+" cr",S.GOLD)
