# SPDX-License-Identifier: GPL-3.0-or-later
extends "instrument_panel.gd"
## The computer owns the live action, payment and map. Previewing a ticket
## changes the selection only. Every visible ticket has exactly one hit area.
const Proceeds=preload("haul/proceeds.gd")
const Locus=preload("school_map/words.gd")
const Type=preload("pilot_card/spread.gd")
const Paper=preload("res://scripts/world_paper.gd")
const Services=preload("res://scripts/services_paper.gd")
const Photos=preload("resident_portraits.gd")
const L=preload("game_language.gd")
const COLUMNS:=3
const PER_PAGE:=6
const OFFICE:=[Paper.SUN,Paper.PEACH,Paper.LILAC,Paper.BLUE]
const INKS:=[Color("725128"),Color("8f4931"),Color("624790"),Color("2a5d7c")]
var pc
var filters:Array[Button]=[]
var cards:Array[Button]=[]
var prev:Button
var next:Button
var journal:Button
var has_shipment:=false
var first:=0
var mapped:=false
var message:=""
var themed:=false

func setup(computer):
 pc=computer
 var x:=Paper.HEADER.position.x
 for i in pc.desk.DESKS.size():
  var width:float=[127,181,162,161][i]
  filters.append(hit(Rect2(x,Paper.HEADER.position.y,width,48),pc.desk.DESKS[i],pc.desk.filter.bind(i)))
  x+=width+10
 for i in PER_PAGE:
  var b:=hit(Rect2(),"",choose.bind(i))
  b.gui_input.connect(wheel)
  cards.append(b)
 prev=hit(Rect2(515,134,46,46),"Previous offers",turn.bind(-1))
 next=hit(Rect2(640,134,46,46),"Next offers",turn.bind(1))
 journal=hit(Rect2(385,134,117,46),"Open freight in journal",open_journal)

func choose(slot:int):
 if first+slot<pc.items.size():pc.select(first+slot)

func turn(delta:int):
 var target:=first+PER_PAGE*delta
 if target>=0 and target<pc.items.size():pc.select(target)

func wheel(e:InputEvent):
 if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
  pc.step(1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
  get_viewport().set_input_as_handled()

func open_journal():
 if pc.page==pc.BOARD and journal.visible and has_shipment:
  pc.freight.open_journal(pc.items[pc.index].get("shipment",{}))

# Keep the original buttons and handlers. Restore the console's own theme
# before changing pages, including departures via the freight shortcut.
func chrome(on:bool):
 if on==themed:return
 themed=on
 pc.nameplate.visible=not on
 pc.notice.visible=not on
 if on:
  style_button(pc.close_button,Paper.BACK,"back")
  style_button(pc.services_button,Rect2(746,22,173,48),"station")
  style_button(pc.action,Paper.ACTION,"next",true)
 else:
  for b:Button in [pc.close_button,pc.services_button,pc.action]:
   b.remove_theme_font_override("font")
   b.add_theme_font_size_override("font_size",20 if b==pc.action else 22)
   b.clip_text=false
  S.button(pc.action,"next",S.AQUA)
  S.button(pc.close_button,"back");S.button(pc.services_button,"station")
  pc.close_button.position=Vector2(1100,23);pc.close_button.size=Vector2(137,46)
  pc.services_button.position=Vector2(857,23);pc.services_button.size=Vector2(224,46)

func style_button(b:Button,r:Rect2,symbol:String,primary:=false):
 b.clip_text=true;b.position=r.position;b.size=r.size
 b.add_theme_font_override("font",Paper.face())
 b.add_theme_font_size_override("font_size",21 if primary else 18)
 var ink:=Paper.CREAM if primary else Paper.DARK
 for state in ["normal","pressed","hover","hover_pressed","disabled","focus"]:
  var fill:=Paper.SEA if primary else Paper.CREAM
  if state!="normal":fill=Paper.HEAD if primary else Paper.SOFT
  if state=="disabled":fill=Color("e0dfcd")
  var shape:=Paper.frame(fill,Paper.HEAD if primary else Paper.CREAM,10,0,26,2)
  shape.content_margin_left=39
  b.add_theme_stylebox_override(state,shape)
  b.add_theme_color_override("font_"+state+"_color",Paper.MUTED if state=="disabled" else ink)
 b.add_theme_color_override("font_color",ink)
 S.mark(b,symbol,ink,21,13)

func fit_label(b:Button,px:int):
 var font:=Paper.face()
 while px>14 and font.get_string_size(b.text,0,-1,px).x>b.size.x-53:px-=1
 b.add_theme_font_override("font",font)
 b.add_theme_font_size_override("font_size",px)

func present():
 if not pc.ship.prompts.device_changed.is_connected(queue_redraw):pc.ship.prompts.device_changed.connect(queue_redraw)
 first=pc.index-pc.index%PER_PAGE
 for i in filters.size():
  filters[i].disabled=pc.desk.counts[i]==0
  filters[i].accessibility_name=t(pc.desk.DESKS[i])
 prev.accessibility_name=t("Previous offers")
 next.accessibility_name=t("Next offers")
 journal.accessibility_name=t("Open freight in journal")
 var count:int=mini(PER_PAGE,pc.items.size()-first)
 var columns:=clampi(count,1,COLUMNS)
 var pitch:=600./columns
 for i in cards.size():
  var b:=cards[i]
  b.visible=i<count
  if not b.visible:continue
  var row:Dictionary=pc.items[first+i]
  b.accessibility_name=spoken_label(row)
  b.position=Paper.GRID+Vector2((i%COLUMNS)*pitch,204*(i/COLUMNS))
  b.size=Vector2(pitch-13,192 if count>COLUMNS else 396)
 prev.visible=pc.items.size()>PER_PAGE;next.visible=prev.visible
 prev.disabled=first==0;next.disabled=first+count>=pc.items.size()
 var selected:Dictionary=pc.items[pc.index]
 pc.ship.training.trip.payday.action(selected)
 if not selected.has("shipment"):pc.action.text=t(pc.action.text)
 has_shipment=selected.get("shipment",{}).get("stage",0) in [1,2] and not pc.visiting()
 journal.visible=has_shipment and not pc.freight.journal_action(selected)
 # Keep the live previews (including the deck-by-deck rescue plan).
 mapped=pc.previews.visible and pc.previews.get_child_count()>0
 pc.detail.visible=mapped
 pc.title.hide();pc.figures.hide();pc.description.hide()
 if mapped:
  if pc.ship.desktop_input and L.current() in ["zh_Hans","ja"]:L.apply_font(pc.previews.get_child(0))
  var height:float=pc.previews.get_child(0).custom_minimum_size.y
  pc.detail.size=Vector2(616,height)
  pc.detail.scale=Vector2.ONE*(Paper.ACTION.size.x/616.)
  pc.detail.position=Vector2(Paper.ACTION.position.x,247.-height*pc.detail.scale.y*.5)
 pc.action.position=Paper.ACTION.position;pc.action.size=Paper.ACTION.size
 message=pc.notice.text
 queue_redraw()

func _process(_dt:float):
 if is_visible_in_tree() and pc.notice.text!=message:
  message=pc.notice.text;queue_redraw()

func t(source:String)->String:
 var pay=pc.ship.training.trip.payday
 var value:String=pay.freight_text(source) if pc.page==pc.BOARD else pay.t(source)
 if value!=source or not pc.ship.desktop_input:return value
 return L.t(source,"station")

func spoken_label(row:Dictionary)->String:
 if row.has("shipment"):
  var lot:Dictionary=row.shipment
  var amount:=("+" if lot.stage==3 else "")+Proceeds.cash(pc,lot,row.get("haul_estimate",{}))
  return "%d × %s  %s → %s  %s"%[lot.units,t(lot.cargo),pc.Quay.place(pc,lot.source),pc.Quay.place(pc,lot.dest),amount]
 if not pc.ship.desktop_input or L.current()=="en":return row.name+"  "+row.measure
 if row.has("plan") and not row.active:
  return "%s  %s  %s"%[t(row.name),Locus.contact(row.plan.target),_orbit_pay(row)]
 return pc.ship.training.trip.payday.heading(row.name)+"  "+t(row.measure)

func _draw():
 if not visible or pc.page!=pc.BOARD or pc.items.is_empty():return
 Paper.backdrop(self,not pc.ship.outside);Paper.panels(self)
 var desk=pc.desk
 for i in filters.size():
  var r:=filters[i].get_rect()
  var selected:bool=desk.selected==i
  var ink:=Paper.CREAM if selected else Paper.MUTED if filters[i].disabled else Paper.DARK
  Paper.pill(self,r,Paper.HEAD if selected else Paper.CREAM,Paper.CREAM,2)
  if i==0:S.Icons.draw(self,"list",r.position+Vector2(25,24),25,ink)
  else:
   draw_circle(r.position+Vector2(26,24),19,OFFICE[i],true,-1,true)
   Photos.draw(self,Rect2(r.position+Vector2(7,5),Vector2(38,38)),desk.CAST[i])
  Paper.print_at(self,r.position+Vector2(50 if i else 42,31),t(desk.DESKS[i]),r.size.x-(62 if i else 54),19,ink,HORIZONTAL_ALIGNMENT_CENTER)
 Paper.balance(self,pc.atlas_count.text)
 if not pc.services_button.visible:
  Paper.print_at(self,Vector2(741,52),pc.latest_label.text.get_slice("/",0).strip_edges(),176,19,Paper.CREAM,HORIZONTAL_ALIGNMENT_CENTER)
 Paper.badge(self,Vector2(122,157),"ticket")
 Paper.print_at(self,Vector2(156,167),t("Mission board"),224,30,Paper.HEAD,0,1000)
 if journal.visible:
  Paper.pill(self,journal.get_rect(),Paper.SOFT)
  Paper.print_at(self,journal.position+Vector2(0,30),t("Journal"),journal.size.x,19,Paper.HEAD,HORIZONTAL_ALIGNMENT_CENTER)
 if prev.visible:
  Paper.print_at(self,Vector2(563,163),"%d / %d"%[1+first/PER_PAGE,ceili(float(pc.items.size())/PER_PAGE)],75,18,Paper.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
  for b in [prev,next]:
   Paper.pill(self,b.get_rect(),Paper.PAPER)
   S.Icons.draw(self,"back" if b==prev else "next",b.get_rect().get_center(),23,Paper.RULE if b.disabled else Paper.HEAD)
 for i in cards.size():
  if cards[i].visible:ticket(cards[i].get_rect(),pc.items[first+i],first+i==pc.index)
 details(pc.items[pc.index])
 var hints:=[["tab_pair","Offices"]]
 if journal.visible:hints.append(["pick_item",t("Journal")])
 Services.footer(self,hints)

func _orbit_pay(row:Dictionary)->String:
 var amount:int=row.get("expected",row.plan.fee)
 return ("≈" if amount!=row.plan.fee else "")+t("%d cr")%amount

func _offer_reward(row:Dictionary)->String:
 if row.has("shipment"):return pc.brief.payment(row)
 var terms:Dictionary=row.get("plan",row.get("quay_terms",{}))
 var fee:int=terms.get("fee",terms.get("pay",0))
 var amount:int=row.get("expected",terms.get("expected",fee))
 var key:="Reward · %s" if amount==fee else "After loan payment ≈%s"
 return Proceeds.Sheet.label(key)%Proceeds.Sheet.cash(amount)

# A fresh offer names the other end of the journey. A signed one points
# at the next action (collection first, then delivery).
func ticket_heading(row:Dictionary)->String:
 if row.has("shipment") and row.shipment.stage in [1,2]:
  return pc.Quay.place(pc,pc.freight.destination(row.shipment))
 if row.has("shipment") and row.shipment.stage==0:
  var lot:Dictionary=row.shipment
  if lot.shared and not pc.Quay.collection(lot,pc.freight_port()):return pc.Quay.place(pc,lot.dest)
  var collect:bool=lot.dest==pc.freight_port()
  var peer:String=pc.Quay.place(pc,lot.source if collect else lot.dest)
  return pc.ship.training.trip.payday.freight_text("From %s" if collect else "To %s")%peer
 return pc.ship.training.trip.payday.heading(row.name.replace("  "," "))

func ticket(r:Rect2,row:Dictionary,selected:bool):
 var office:int=row.get("office",0)
 var status:String=pc.desk.DESKS[office]
 var pay:=""
 var line:String=t(row.measure)
 var title:=ticket_heading(row)
 if row.has("shipment"):
  var lot:Dictionary=row.shipment
  # A completed row has one deposit on the facing page.
  if lot.stage!=3:pay=Proceeds.cash(pc,lot,row.get("haul_estimate",{}))
  status=["Freight","Reserved","On board","Paid"][lot.stage]
  line=pc.ship.training.trip.payday.cargo_label(lot)
 elif row.has("plan"):
  pay=_orbit_pay(row)
  line=row.measure.trim_prefix("First job   ·   ").get_slice("·",0).strip_edges()
  if not row.active and not row.has("signal_offer"):line=Locus.contact(row.plan.target)
  if row.active:status="Active"
 elif row.get("quay_op")=="shift":
  var terms:Dictionary=row.quay_terms
  status=L.t("Dock","dock-repair")
  if terms.pay>0:
   pay=t("%d cr")%int(terms.get("expected",terms.pay))
   line=L.t("No flight needed","dock-repair")
 elif str(row.id).begins_with("sounding-"):
  pay=t("%d cr")%int(row.survey_offer.pay)
 if line.ends_with(" km") and line.trim_suffix(" km").is_valid_float():line=t("%.1f km")%line.to_float()
 if row.get("suggested",false):status=pc.freight.suggestion(row.get("shipment",{}))
 Paper.row(self,r,selected,false,false,21)
 var w:=r.size.x-16
 var cx:=r.get_center().x
 var tall:=r.size.y>200
 var radius:=51 if tall else 21
 var icon:=Vector2(cx,r.position.y+(99 if tall else 28))
 draw_circle(icon,radius,OFFICE[office],true,-1,true)
 S.Icons.draw(self,row.get("symbol","ticket"),icon,radius*1.22,INKS[office])
 if row.get("active",false) or row.get("shipment",{}).get("stage",0) in [1,2,3]:
  var mark:=Vector2(r.end.x-21,r.position.y+21)
  draw_circle(mark,12,Paper.HEAD,true,-1,true)
  draw_polyline(PackedVector2Array([mark+Vector2(-6,0),mark+Vector2(-2,4),mark+Vector2(6,-4)]),Paper.CREAM,2.5,true)
 # Keep quantity with its unit. The board uses the same measured wrapping
 # as the journal and yard, even on a two-row handheld page.
 # A small unclaimed freight ticket already has a cargo emblem. Give
 # the redundant category line to the name and quantity instead.
 var plain:bool=not tall and row.has("shipment") and row.shipment.stage==0 and not row.get("suggested",false)
 var rule:=r.end.y-(85 if tall else 38 if plain else 57)
 var x:=r.position.x+8
 var wrap:=not tall and Paper.face(950).get_string_size(title,0,-1,16).x>w
 var heading:=Rect2(x,r.position.y+(157 if tall else 50),w,58 if tall else (46 if wrap else 35))
 var label:=Rect2(x,heading.end.y,w,rule-heading.end.y-3)
 if row.has("shipment"):
  line=line.replace("× ","×\u00a0")
 Type._text(self,heading,title,24 if tall else 19,Paper.DARK,950,2 if tall or wrap else 1,HORIZONTAL_ALIGNMENT_CENTER)
 Type._text(self,label,line,20 if tall else 17,Paper.MUTED,800,3 if tall else 2,HORIZONTAL_ALIGNMENT_CENTER)
 draw_dashed_line(Vector2(r.position.x+9,rule),Vector2(r.end.x-9,rule),Paper.RULE,2,5)
 var base:=rule+(49 if tall else 35)
 var payout:=clampf(ceilf(Paper.face().get_string_size(pay,0,-1,17).x)+12,66,w if row.has("shipment") else 99.) if pay!="" else 0.
 var caption:=t(status)
 var slot_width:=w-payout-10
 var stacked:=pay!="" and (not tall or Paper.face(900).get_string_size(caption,0,-1,16).x>slot_width)
 if plain:
  base=rule+24
 elif stacked:
  base=rule+(70 if tall else 45)
  Type._text(self,Rect2(x,rule+1,w,base-rule-22),caption,18 if tall else 16,INKS[office],900,1,HORIZONTAL_ALIGNMENT_CENTER)
 else:
  Type._text(self,Rect2(x+3,rule+3,slot_width,r.end.y-rule-7),caption,18 if tall else 16,INKS[office],900,1)
 if pay!="":
  var badge:=Rect2(cx-payout*.5 if stacked else r.end.x-9-payout,base-21,payout,30)
  Paper.pill(self,badge,Color("ffe2a1"))
  Paper.print_at(self,Vector2(badge.position.x+3,base),pay,payout-6,17,Color("684122"),HORIZONTAL_ALIGNMENT_CENTER)

func details(row:Dictionary):
 var col:=Paper.ACTION
 var x:=col.position.x
 var w:=col.size.x
 Paper.badge(self,Vector2(x+23,157),row.get("symbol","ticket"))
 Paper.print_at(self,Vector2(x+58,166),t(pc.title.text),w-58,26,Paper.HEAD,0,1000)
 var y:=192.
 if mapped:
  Paper.card(self,Rect2(x,191,w,112),Paper.SOFT,14,false)
  y=317.
 var summary:=t(pc.figures.text)
 var body:=t(pc.description.text)
 if row.has("plan"):
  summary=t("EVA suit + repair tool" if row.plan.family=="power" else "EVA suit")
  if row.active and pc.ship.flight.avionics.world.orbital.ready():summary=t("Ready for handover")
 elif row.has("shipment"):
  var lot:Dictionary=row.shipment
  summary=pc.figures.text if lot.stage==3 else pc.ship.training.trip.payday.offer_status(row)
  if lot.stage==0:
   body=pc.brief.task(row)
   var blocked:String=pc.brief.conditions(row)
   if not blocked.is_empty() and blocked!=message:body+="\n\n"+blocked
  elif lot.stage==3:
   body=""
  else:
   body=pc.ship.training.trip.payday.board_note(row,pc.freight.next_step(lot))
   if pc.cargo_required(row) and not pc.needs_local_ship(row):
    body=pc.ship.training.trip.story.text("Fit the compression module in the hold.")
 var end:float=col.position.y-6 if pc.action.visible else col.end.y
 if message!="":
  end-=60
  draw_dashed_line(Vector2(x,end),Vector2(x+w,end),Paper.RULE,2,5)
  Paper.lines(self,Rect2(x,end+7,w,52),t(message),18,Paper.HEAD)
 var offered:bool=row.has("plan") and not row.active and not row.has("signal_offer")
 var paid_shift:bool=row.get("quay_op")=="shift" and row.quay_terms.pay>0
 if row.get("shipment",{}).get("stage")==0 or offered or paid_shift:
  summary=_offer_reward(row)
  draw_dashed_line(Vector2(x,y+2),Vector2(x+w,y+2),Paper.RULE,2,6)
  Paper.lines(self,Rect2(x,y+28,w,end-y-116),body,24,Paper.DARK)
  var reward:=Rect2(x,end-70,w,52)
  Paper.pill(self,reward,Paper.SOFT)
  Paper.print_at(self,Vector2(x+13,reward.position.y+35),summary,w-26,23,Paper.HEAD,HORIZONTAL_ALIGNMENT_CENTER)
  return
 Paper.print_at(self,Vector2(x,y+20),summary,w,20,Paper.SEA)
 Paper.lines(self,Rect2(x,y+30,w,end-y-33),body,21)
