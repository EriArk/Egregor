# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Lore:=preload("beacon_lore.gd")
const BACK:=Rect2(1004,14,114,41)
var active:=false
var guide:=false
var index:=0
var notice:=""

func open(c) -> void:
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
 active=false
 c.helm.cursor=0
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

func tap(c,p:Vector2) -> void:
 if BACK.has_point(p):close(c);return
 if c.PREV.has_point(p):turn(c,-1);return
 if c.NEXT.has_point(p):turn(c,1);return
 for i in actions(c).size():
  if c.row(i).has_point(p):act(c,i);return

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

func body(c,y:int,value:String) -> void:
 c.draw_multiline_string(ThemeDB.fallback_font,Vector2(54,y),value,HORIZONTAL_ALIGNMENT_LEFT,730,22,-1,c.INK)

func draw(c,pad:bool) -> void:
 var s:Dictionary=Lore.FILES[index]
 var a=c.helm.a
 var f=c.helm.f
 var n:=Lore.stage(a,s)
 var tint:=Lore.tint(n)
 c.draw_rect(Rect2(Vector2.ZERO,c.BASE),Color("071522"))
 c.label(Vector2(45,45),"Egregore   /   Information beacons",c.SEA,26)
 c.button(BACK,"Back")
 c.draw_rect(Rect2(31,90,780,480),c.PANEL)
 c.draw_rect(Rect2(846,90,283,494),c.PANEL)
 c.draw_rect(Rect2(31,90,780,3),tint)
 c.label(Vector2(54,142),s.title if n>0 else "Carrier %02d   /   Local relay"%(index+1),tint,31)
 c.contact_label(139,"Beacon  %02d / %02d"%[index+1,Lore.FILES.size()],c.INK,23)
 c.contact_label(172,Lore.R.NAMES[s.sector],c.SEA,20)
 c.button(c.PREV,"Prev");c.button(c.NEXT,"Next")
 var d:float=f.location.distance_to(Lore.position_of(s))
 c.contact_label(292,"%d m away"%roundi(d) if s.sector==a.sector else "Across the corridor",c.INK,20)
 c.contact_label(327,"Recorded" if n else "Scan range   220 m",tint,19)
 var buttons:=actions(c)
 for i in buttons.size():c.button(c.row(i),buttons[i],c.helm.cursor==i)
 if n==0 or guide:
  c.label(Vector2(54,184),"FIELD NOTES    /    "+Lore.R.NAMES[s.sector].to_upper(),c.DIM,18)
  body(c,228,s.note)
  if guide:
   body(c,405,"This relay also carries a recorded message. Select Recording to read it again.")
   draw_hints(c,pad)
   return
  body(c,397,"A second voice cuts in between words. Fly within 220 m with sensors powered and scan here to recover its map.")
  c.label(Vector2(54,513),Lore.blocked(f,s,true) if Lore.blocked(f,s,true)!="" else "Receiver ready",c.SEA,21)
 else:
  var atlas=c.scene.catalog
  c.label(Vector2(54,184),"%s    /    %s    /    Distortion %d%%    /    Beyond jump network"%[atlas.title(s.id),atlas.SIGNATURES[atlas.signatures[s.id]],roundi(atlas.distortion[s.id]*100.)],c.DIM,18)
  body(c,238,s.log)
  c.label(Vector2(54,408),"BEARING %d OF 2"%n if n<3 else s.site.to_upper()+("    /    "+s.choices[n-4].to_upper() if n>=4 else ""),tint,18)
  body(c,447,s.clues[n-1] if n<3 else (s.find if n==3 else s.ends[n-4]))
 if notice!="":c.label(Vector2(54,557),notice,c.GOLD,18)
 draw_hints(c,pad)

func draw_hints(c,pad:bool) -> void:
 var confirm:String=c.helm.prompts.button_name(JOY_BUTTON_B) if pad else "Enter"
 c.label(Vector2(45,624),"← →   Beacon       ↑ ↓   Action       "+confirm+"   Confirm",c.DIM,20)
