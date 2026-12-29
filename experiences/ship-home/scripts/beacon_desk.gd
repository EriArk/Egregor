# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Lore:=preload("beacon_lore.gd")
const Paper:=preload("res://scripts/world_paper.gd")
const Card:=preload("atlas_card.gd")
var prior:=0
var active:=false
var guide:=false
var index:=0
var notice:=""

func open(c) -> void:
 c.release_pointer()
 prior=c.helm.cursor
 active=true
 guide=false
 c.reset_pointer()
 c.helm.cursor=0
 notice=""
 var nearest:=INF
 for i in Lore.FILES.size():
  var s:Dictionary=Lore.FILES[i]
  if s.sector!=c.helm.a.sector:continue
  var d:float=c.helm.f.location.distance_to(Lore.position_of(s))
  if d<nearest:nearest=d;index=i
 c.queue_redraw()

func close(c) -> void:
 c.release_pointer()
 active=false
 c.helm.cursor=clampi(prior,0,maxi(0,c.controls().size()-1))
 c.queue_redraw()

func actions(c) -> Array:
 var s:Dictionary=Lore.FILES[index]
 var fly:bool=c.helm.f.mode==c.helm.f.Mode.FLYING
 var course:="Fly to beacon" if fly else "Set waypoint"
 var tab:="Recording" if guide else "Field notes"
 return ["Open fragment","Show region",course,tab] if Lore.stage(c.helm.a,s)>0 else ["Scan beacon",course]

func turn(c,step:int) -> void:
 guide=false
 index=posmod(index+step,Lore.FILES.size())
 notice="";c.helm.cursor=0
 c.queue_redraw()

func navigate(c,dir:String,accept:bool) -> void:
 if dir in ["Contacts","Ship"]:turn(c,-1 if dir=="Contacts" else 1)
 elif dir in ["Chart","Power"]:c.helm.cursor=posmod(c.helm.cursor+(-1 if dir=="Chart" else 1),actions(c).size())
 elif accept:act(c,c.helm.cursor)

func hit(c,p:Vector2)->String:
 if c.BACK.has_point(p):return "back"
 if c.PREV.has_point(p):return "prev"
 if c.NEXT.has_point(p):return "next"
 var options:=actions(c)
 for i in options.size():
  if c.row(i).has_point(p):return options[i]
 return ""

func tap(c,p:Vector2) -> void:
 if c.BACK.has_point(p):close(c);return
 if c.PREV.has_point(p):turn(c,-1);return
 if c.NEXT.has_point(p):turn(c,1);return
 for i in actions(c).size():
  if c.row(i).has_point(p):c.helm.cursor=i;act(c,i);return

func act(c,i:int) -> void:
 var f=c.helm.f
 var s:Dictionary=Lore.FILES[index]
 var buttons:=actions(c)
 if i<0 or i>=buttons.size():return
 match buttons[i]:
  "Recording","Field notes":guide=not guide
  "Scan beacon":
   notice=Lore.record(f,s)
   if notice=="":c.helm.cursor=0
  "Open fragment","Show region":
   close(c)
   c.inspect(s.id)
   if i==0:c.start_sounding()
  _:
   # Approach on the near side of the aerial, never through the receiver.
   var fly:bool=f.mode==f.Mode.FLYING
   var from:Vector3=f.location-Lore.position_of(s) if s.sector==f.avionics.sector else -s.p
   from.y=0.
   var stop:Vector3=s.p+(Vector3.BACK if from.is_zero_approx() else from.normalized())*95.
   if f.autopilot.set_mark(f,s.sector,stop,false,fly):
    close(c)
    if fly:c.helm.open("")
   else:notice=f.avionics.reply
 c.queue_redraw()

func draw(c,pad:bool) -> void:
 var s:Dictionary=Lore.FILES[index]
 var a=c.helm.a
 var f=c.helm.f
 var n:=Lore.stage(a,s)
 Paper.card(c,c.HEADER)
 c.draw_circle(Vector2(47,36),21,Paper.SUN,true,-1,true)
 Card.Symbols.draw(c,"radio",Vector2(47,36),26,c.INK)
 Card.label(c,Vector2(80,45),Card.paper("Information beacons"),c.SEA,27,885)
 c.button(c.BACK,"Back")
 Paper.card(c,Rect2(16,80,790,496))
 c.side_sheet(Lore.tint(n))
 var heading:=Card.paper(s.title) if n>0 else Card.paper("Carrier %02d · Local relay")%(index+1)
 Card.label(c,Vector2(47,132),heading,c.INK,31,722)
 c.contact_label(123,Card.paper("Beacon %02d / %02d")%[index+1,Lore.FILES.size()],c.INK,23)
 c.contact_label(150,Lore.R.NAMES[s.sector],c.SEA,20)
 c.button(c.PREV,"Prev");c.button(c.NEXT,"Next")
 var distance:float=f.location.distance_to(Lore.position_of(s))
 c.contact_label(259,Card.paper("%d m away")%roundi(distance) if s.sector==a.sector else Card.paper("Across the corridor"),c.INK,20)
 var tag:=Rect2(840,280,281,46)
 Paper.pill(c,tag,Paper.SOFT if n else Paper.BLUE)
 Card.caption(c,tag.grow(-5),Card.paper("Recorded" if n else "Scan range · 220 m"),Paper.HEAD,19)
 var buttons:=actions(c)
 for i in buttons.size():c.button(c.row(i),buttons[i],c.helm.cursor==i)
 var caption:String
 var body:String
 var detail:String
 var topic:String
 if n==0 or guide:
  caption=Card.t("Field notes")+"   /   "+Lore.R.NAMES[s.sector]
  body=Card.paper(s.note)
  topic=Card.t("Recording") if guide else Card.t("Scan beacon")
  if guide:
   detail=Card.paper("This relay also carries a recorded message. Select Recording to read it again.")
  else:
   detail=Card.paper("A second voice cuts in between words. Fly within 220 m with sensors powered and scan here to recover its map.")
   var reason:=Lore.blocked(f,s,true)
   if notice.is_empty():Card.label(c,Vector2(53,548),Card.paper(reason if reason!="" else "Receiver ready"),c.SEA,19,714)
 else:
  var atlas=c.scene.catalog
  var signature:=Card.L.t(atlas.SIGNATURES[atlas.signatures[s.id]],"atlas-sounding")
  caption=atlas.title(s.id)+"  /  "+signature+"  /  "+Card.L.t("Distortion   %d%%","atlas-sounding")%roundi(atlas.distortion[s.id]*100.)+"  /  "+Card.t("Outside jump network")
  body=Card.paper(s.log)
  topic=Card.paper("Bearing %d of 2")%n if n<3 else Card.paper(s.site)+("    /    "+Card.paper(s.choices[n-4]) if n>=4 else "")
  detail=Card.paper(s.clues[n-1] if n<3 else (s.find if n==3 else s.ends[n-4]))
 Card.label(c,Vector2(49,170),caption,c.SEA,18,723)
 Paper.lines(c,Rect2(49,190,723,152),body,23,Paper.DARK)
 Paper.card(c,Rect2(34,351,753,157),Paper.FERN,20,false)
 Card.label(c,Vector2(56,385),topic,c.SEA,21,710)
 Paper.lines(c,Rect2(56,394,709,104),detail,21,Paper.DARK)
 if notice!="":Card.label(c,Vector2(53,548),Card.paper(notice),Paper.ROSE,19,714)
 var back:String=c.helm.prompts.menu_key(false) if pad else "Esc"
 c.legend([["← →",Card.t("Beacons")],["↑ ↓",Card.L.t("Action","atlas-sounding")],
  [c.confirm_key(),Card.L.t("Confirm","atlas-sounding")],[back,Card.t("Back")]])
