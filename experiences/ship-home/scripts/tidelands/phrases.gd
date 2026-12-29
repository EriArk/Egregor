# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A local field plate. The three marks are also drawn without color, in
## reading order, with their localized names and an explicit position.
const Ledger=preload("ledger.gd")
const Paper=preload("res://scripts/world_paper.gd")
const Sheet=preload("../fares/choice_sheet.gd")
const SHELLS:={"orchard":"Orchard nautilus","autumn":"Amber fan","prism":"Reef crown","fen":"Marsh lantern",
 "reed":"Reed piper","steppe":"Dune sail","ember":"Ember ram"}

static func species(v)->String:return Ledger.t(SHELLS[v.entry.habitat.biome])

static func glyph(p,at:Vector2,n:int,ink:Color)->void:
 var poly:=PackedVector2Array()
 if n==0:
  for j in 2:
   poly.clear()
   for i in 25:
    var x:float=i/24.
    poly.append(at+Vector2(35.*(x-.5),j*9.-4.5+4.*sin(TAU*x)))
   p.draw_polyline(poly,ink,2.6,true)
 elif n==1:
  for j in 23:poly.append(at+Vector2.from_angle(lerpf(1.,TAU-1.,j/22.))*16.)
  for j in range(1,23):poly.append(at+Vector2(15.,0.)+Vector2.from_angle(lerpf(4.28,2.,j/22.))*14.9)
  poly.append(poly[0])
  p.draw_polyline(poly,ink,2.6,true)
 else:
  for i in 49:
   var t:=i/48.
   poly.append(at+Vector2.from_angle(4.35+t*TAU*1.73)*(1.6+16.*t))
  p.draw_polyline(poly,ink,2.6,true)

static func instruction(v,o)->String:
 if not o.warning.is_empty():return o.warning
 if not o.chosen.is_empty():return o.t("One choice for the whole island")
 match o.phase(v):
  Ledger.UNSEEN:return o.t("A call from the shallows")
  Ledger.GATHERED:return o.t("A shed shell became a supply")+"   ·   "+o._find(v)
  Ledger.NURSERY:return o.t("The young have a nursery")
 if o.song.solved():return o.t("Keep the cast shell or shelter the young")
 if o.song.wrong:return o.t("Try this mark again")+"   ·   "+o.t(o.song.MARKS[o.song.notes[o.song.count]])
 return o.t("Follow the three marks from left to right")

static func draw(v,p,o)->void:
 var song=o.song
 if song.notes.is_empty():return
 var stage:int=o.phase(v)
 var hidden:bool=stage==Ledger.UNSEEN
 # Leave the hatchlings above the paper. These are the notes in play
 # order, not buttons: the reply list owns the player's choice of mark.
 Paper.card(p,Rect2(24.,509.,700.,187.))
 Sheet.words(p,Rect2(48.,517.,424.,42.),species(v),25,Paper.DARK)
 var tag:=Rect2(482.,520.,222.,36.)
 Paper.pill(p,tag,Paper.SUN if v.confirm else Paper.BLUE)
 Sheet.words(p,tag.grow_individual(-12.,0.,-12.,0.),o.t("Tide pool"),18,Paper.DARK,900,HORIZONTAL_ALIGNMENT_CENTER)
 for j in 3:
  var mark:int=song.notes[j]
  var x:=44.+j*224.
  var done:bool=not hidden and (stage>Ledger.HEARD or j<song.count)
  var bright:bool=song.cursor==j and song.glow>.01
  var current:bool=not hidden and j==song.count and stage==Ledger.HEARD
  var tile:=Rect2(x,564.,212.,62.)
  var tone:=Paper.SELECTED if done else Paper.PAPER
  if current:tone=Paper.PEACH if song.wrong else Paper.SUN
  if bright:tone=tone.lerp(Paper.SUN,song.glow*.65)
  p.draw_style_box(Paper.frame(tone,Color.TRANSPARENT,0,0,17,0),tile)
  if hidden:
   p.draw_circle(tile.get_center(),5.,Paper.HEAD,true,-1.,true)
   p.draw_circle(tile.get_center(),12.,Paper.HEAD,false,1.5,true)
   continue
  var at:=Vector2(x+34.,595.)
  var ink:=Paper.HEAD if done else Paper.DARK
  if bright:p.draw_circle(at,21.+song.glow*7.,Color(ink,song.glow*.7),false,2.,true)
  glyph(p,at,mark,ink)
  Sheet.words(p,Rect2(x+66.,570.,113.,50.),o.t(song.MARKS[mark]),22,ink)
  if current:Paper.pill(p,Rect2(x+68.,616.,76.,4.),Paper.DARK)
  if done:
   var tick:=Vector2(x+191.,595.)
   p.draw_circle(tick,11.,Paper.HEAD,true,-1.,true)
   p.draw_polyline(PackedVector2Array([tick+Vector2(-5.,0.),tick+Vector2(-1.,4.),tick+Vector2(6.,-4.)]),Paper.CREAM,2.4,true)
 var warn:bool=v.confirm or o.warning!="" or song.wrong
 var note:=Rect2(44.,632.,660.,55.)
 if warn:Paper.pill(p,note,Paper.PEACH)
 Sheet.words(p,note.grow_individual(-16.,0.,-16.,0.),instruction(v,o),20,Paper.DARK if warn else Paper.HEAD,900,HORIZONTAL_ALIGNMENT_CENTER)
