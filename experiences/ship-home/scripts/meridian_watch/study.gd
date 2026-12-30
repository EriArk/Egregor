# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The institute's copy stays in the captain's book. The desk keeps no readings.
const Album=preload("album.gd")
const Hand=Album.Hand
const Dial=preload("plate.gd")
const P=preload("../world_paper.gd")

static func t(source:String)->String:
 return Hand.L.t(source,"meridian-study")

static func _available(h)->bool:
 var w=h.flight.avionics.world
 if not Album.ready(h) or h.passage_site()!=w.Trip.LAB:return false
 var post:Dictionary=w.record.clock_post
 return post.get("choice")=="science" and Album.Story.reply(post,w.now)=="nox"

static func offer(pc)->void:
 if _available(pc.ship):pc.add_entry(Album.Text.t("proof"),t("Institute report"),"","reed-study")

static func _columns(panel,y:float,source:String,run:String,passage:String,quiet:String,header:=false)->void:
 var ink:=P.MUTED if header else P.INK
 P.print_at(panel,Vector2(780,y),source,101,18 if header else 20,ink)
 P.print_at(panel,Vector2(884,y),run,74,18 if header else 20,ink,HORIZONTAL_ALIGNMENT_CENTER)
 P.print_at(panel,Vector2(961,y),passage,105,18 if header else 22,Dial.TURQUOISE,HORIZONTAL_ALIGNMENT_CENTER)
 P.print_at(panel,Vector2(1073,y),quiet,108,18 if header else 22,Dial.RED,HORIZONTAL_ALIGNMENT_CENTER)

static func _total(strip:Dictionary)->int:
 return Hand.Recorder.length_ms(strip)+1000*int(strip.quiet)

static func _strip(panel,y:float,source:String,strip:Dictionary,scale:float)->void:
 var unit:=t("%s s")
 _columns(panel,y,source,str(int(strip.number)+1),unit%Hand.duration(strip),unit%str(strip.quiet))
 # Both hands start together. Only the red hand continues through the control.
 var full:=_total(strip)*scale
 P.pill(panel,Rect2(780,y+9,full,7),P.RULE)
 P.pill(panel,Rect2(780,y+9,Hand.Recorder.length_ms(strip)*scale,7),Dial.TURQUOISE)
 P.pill(panel,Rect2(780,y+19,full,7),Dial.RED)

static func draw(panel)->void:
 if not _available(panel.pc.ship):return
 var book=panel.pc.ship.flight.avionics.world.record
 var first:Dictionary=book.escapement
 var second:Dictionary=book.clock_post.second
 var scale:=401./maxi(_total(first),_total(second))
 var delta:=absi(Hand.Recorder.length_ms(first)-Hand.Recorder.length_ms(second))
 panel.heading(Album.Text.t("proof"),"scan",P.LILAC,panel.PLUM)
 _columns(panel,207,t("Strip"),t("Run"),t("With ferry"),t("No ferry"),true)
 _strip(panel,237,t("Yours"),first,scale)
 _strip(panel,300,t("Institute"),second,scale)
 panel.divider(341)
 P.print_at(panel,Vector2(780,370),Album.Pen.t("nox_from"),116,22,P.HEAD)
 P.print_at(panel,Vector2(903,370),t("Difference · %d ms")%delta,278,18,P.MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
 P.lines(panel,Rect2(780,381,401,86),t("Rue was right. On both strips the ferry’s gone and the red hand’s still on duty."),20,P.INK)
 panel.note()
