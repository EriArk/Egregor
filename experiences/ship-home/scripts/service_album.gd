# SPDX-License-Identifier: GPL-3.0-or-later
extends "station_counter.gd"
## Track totals outlive the short list of recent receipts. Both indexes
## resolve to the very same record, including after a change of hull.
const Book=preload("captain_record.gd")
var filters:Array[Button]=[]
var tracks:Array[String]=[]

func setup(computer):
 super.setup(computer)
 for i in Book.TRACKS.size():filters.append(hit(Rect2(),"",focus_track.bind(i)))

func focus_track(i:int):
 if i<0 or i>=tracks.size():return
 var n:int=pc.items.find_custom(func(r):return r.get("orchard")=="stats-"+tracks[i])
 if n>=0:pc.select(n)

func move_selection(dir:Vector2i):
 # Horizontal always walks the entire receipt strip. Vertical skips between
 # matching columns of the two-column summary, or returns from a receipt.
 if dir.x:pc.step(dir.x);return
 var key:String=pc.items[pc.index].orchard
 if key.begins_with("proof-"):
  var receipt:Dictionary=pc.ship.flight.avionics.world.record.recent[key.trim_prefix("proof-").to_int()]
  if dir.y<0:focus_track(tracks.find(receipt.track))
  else:pc.step(1)
  return
 var n:=tracks.find(key.trim_prefix("stats-"))+dir.y*2
 if n>=tracks.size() and tracks.size()<pc.items.size():pc.select(tracks.size())
 else:focus_track(n)

func present():
 arrange(497,94)
 prepare_archive()
 tracks.clear()
 for t in Book.TRACKS:
  if t in pc.ship.flight.avionics.world.record.totals:tracks.append(t)
 for i in filters.size():
  var b:=filters[i]
  b.visible=i<tracks.size()
  if not b.visible:continue
  b.accessibility_name=Services.t(Book.TRACKS[tracks[i]][0])
  b.position=Vector2(61+252*(i%2),149+63*(i/2));b.size=Vector2(242,55)

func total_box(r:Rect2,icon:String,label:String,value:String,tone:Color):
 P.card(self,r,tone.lerp(P.CREAM,.88),17,false)
 P.Icons.draw(self,icon,r.position+Vector2(34,40),31,tone)
 P.print_at(self,r.position+Vector2(61,28),label,r.size.x-72,17,P.DARK)
 P.print_at(self,r.position+Vector2(61,59),value,r.size.x-72,24,tone)

func _draw():
 if not visible or pc.page!=pc.RECORD or pc.items.is_empty():return
 archive(Services.t("Service record"),"list",Services.t("Local campaign · All ships"))
 var book=pc.ship.flight.avionics.world.record
 var row:Dictionary=pc.items[pc.index]
 var proof:bool=row.orchard.begins_with("proof-")
 var entry:Dictionary=book.recent[row.orchard.trim_prefix("proof-").to_int()] if proof else {}
 var track:String=entry.track if proof else row.orchard.trim_prefix("stats-")
 var total:=0
 for t in tracks:total+=book.totals[t].count
 P.card(self,Rect2(42,96,532,383))
 P.print_at(self,Vector2(71,133),Services.t("Completed"),345,22,P.HEAD)
 P.print_at(self,Vector2(420,133),str(total),124,24,HONEY,HORIZONTAL_ALIGNMENT_RIGHT)
 for i in tracks.size():
  var t:=tracks[i]
  var rect:=filters[i].get_rect()
  var p:=rect.position
  var ink:=HONEY if t==track else P.HEAD
  P.row(self,rect,t==track and not proof,false,false,14)
  P.Icons.draw(self,Book.TRACKS[t][1],p+Vector2(23,25),23,ink)
  P.print_at(self,p+Vector2(44,29),Services.t(Book.TRACKS[t][0]),134,18,P.DARK)
  P.print_at(self,p+Vector2(179,29),str(book.totals[t].count),49,18,ink,HORIZONTAL_ALIGNMENT_RIGHT)
  var bar:=Rect2(p+Vector2(43,40),Vector2(185,5))
  P.pill(self,bar,P.RULE)
  if total>0 and book.totals[t].count>0:
   bar.size.x=maxf(5.,bar.size.x*book.totals[t].count/total)
   P.pill(self,bar,ink)
 P.card(self,Rect2(592,96,644,383))
 P.print_at(self,Vector2(627,139),Services.t("Receipt" if proof else "Career"),225,21,HONEY)
 P.print_at(self,Vector2(866,139),row.measure if proof else Services.t("%d completed")%book.totals[track].count,334,19,OCEAN,HORIZONTAL_ALIGNMENT_RIGHT)
 P.print_at(self,Vector2(628,192),Services.t(row.name),571,29,P.DARK,0,1000)
 if proof:
  journey(Rect2(626,222,577,86),book.R.CONTACTS[entry.origin].name,book.R.CONTACTS[entry.site].name,P.HEAD)
  P.print_at(self,Vector2(630,344),entry.case,553,18,P.MUTED)
 else:
  for item:Dictionary in book.recent:
   if item.track==track:entry=item
  if not entry.is_empty():
   P.print_at(self,Vector2(632,237),Services.t("Latest · %s")%(preload("signal_tales/words.gd").t(entry.outcome) if entry.case=="lark" or str(entry.case).begins_with("signal/v1/") else entry.outcome),557,20,P.MUTED)
   journey(Rect2(626,262,577,79),book.R.CONTACTS[entry.origin].name,book.R.CONTACTS[entry.site].name,P.HEAD)
 var data:Dictionary=entry if proof else book.totals[track]
 var unit:=str(Book.TRACKS[track][2])
 total_box(Rect2(621,374,275,81),row.symbol,Services.t(unit.left(1).to_upper()+unit.substr(1)),str(data.units),P.HEAD)
 total_box(Rect2(913,374,295,81),"market",Services.t("Credits earned"),Services.t("%d cr")%data.paid,HONEY)
 for i in buttons.size():
  if not buttons[i].visible:continue
  var item:Dictionary=pc.items[first+i]
  var tint:=OCEAN if item.orchard.begins_with("proof-") else P.HEAD
  archive_row(i,item.symbol,Services.t(item.name.get_slice("   ·   ",0)),item.measure,tint)
