# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Fluxer peers and in-flight visit IDs are distinct. Do not match by nickname.
const D=preload("res://addons/avatar/deck_ui.gd")
const HULL=preload("res://assets/ship/computer-ship.webp")
const BISON=preload("res://assets/ship/bison.webp")

static func members(panel,roster:Array,crew:bool):
 var line:=HBoxContainer.new()
 panel.rows.add_child(line);line.add_theme_constant_override("separation",6)
 for i in 4:
  var label:=Label.new()
  label.clip_text=true;label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
  label.custom_minimum_size=Vector2(0,41);label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
  label.add_theme_font_size_override("font_size",16)
  line.add_child(label)
  if i>=roster.size():
   label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
   label.text="Open";label.add_theme_color_override("font_color",D.MUTED)
   label.add_theme_stylebox_override("normal",D.frame(Color("0b1e28"),D.LINE,3,1,10))
   continue
  var person:Dictionary=roster[i]
  var tint:Color=D.GOLD if person.captain else D.AQUA if person.me else D.LILAC
  var frame:=D.frame(Color(tint,.09),Color(tint,.6),6,1,10)
  frame.content_margin_left=30;label.add_theme_stylebox_override("normal",frame)
  label.text="You" if person.me else person.name
  var role:String=("Captain" if crew else "Leader") if person.captain else ("Shipmate" if crew else "Pilot")
  label.tooltip_text=person.name+"   ·   "+role;label.mouse_filter=Control.MOUSE_FILTER_PASS
  label.accessibility_name=label.tooltip_text
  D.mark(label,"user",tint,19,5)
  if person.get("peer"):panel.markers[person.peer]=label
 panel.mark_speakers()

static func bridge(panel):
 var board:=Control.new()
 board.custom_minimum_size=Vector2(0,115);board.mouse_filter=Control.MOUSE_FILTER_IGNORE
 panel.rows.add_child(board)
 var crew=panel.ship.crew
 var names:=PackedStringArray()
 var duties:Array=crew.duties(crew.roles)
 for i in 4:
  var name:String=crew.net.members.get(duties[i],"")
  if not name:name="Waiting" if crew.group else ("You" if not i else "Pilot")
  elif crew.net.visit==duties[i]:name="You"
  if not crew.roles[i] and duties[i]:name+="  ·  Cover"
  names.append(name)
 var hull:Texture2D=null
 if not crew.group or crew.captain:
  hull=BISON if panel.ship.store.model=="bison" else HULL
 board.draw.connect(draw_stations.bind(board,names,hull))

static func draw_stations(b:Control,names:PackedStringArray,hull:Texture2D):
 var c:=b.size*.5
 b.draw_style_box(D.frame(Color("0a1c28"),D.LINE,0,0,13),Rect2(Vector2.ZERO,b.size))
 for i in range(22,54,14):b.draw_arc(c,i,0,TAU,48,Color(D.AQUA,.19),1,true)
 for i in 4:
  var ink:Color=[D.GOLD,D.AQUA,D.LILAC,Color("8fc5ff")][i]
  var x:=10. if not (i%2) else b.size.x-188
  var y:=7. if i<2 else 61.
  var r:=Rect2(x,y,178,46)
  b.draw_line(r.get_center(),c,Color(ink,.54),1.4,true)
  b.draw_style_box(D.frame(Color("142f3c"),Color(ink,.48),0,0,10),r)
  D.Icons.draw(b,["ship","chart","tune","launch"][i],Vector2(x+21,y+23),24,ink)
  b.draw_string(ThemeDB.fallback_font,Vector2(x+42,y+18),["Helm","Navigation","Engineering","Fighter"][i],HORIZONTAL_ALIGNMENT_LEFT,131,15,ink)
  b.draw_string(ThemeDB.fallback_font,Vector2(x+42,y+38),names[i],HORIZONTAL_ALIGNMENT_LEFT,131,16,D.INK)
 if hull:
  var size:=hull.get_size()
  size*=minf(139./size.x,97./size.y)
  b.draw_texture_rect(hull,Rect2(c-size*.5,size),false)
 else:D.Icons.draw(b,"ship",c,62,D.AQUA)

static func instance(panel,active,joined:bool):
 var world:=Control.new();world.custom_minimum_size.y=70
 panel.rows.add_child(world)
 var title:String=panel.ship.flight.Regions.NAMES[panel.ship.region_session.sector]
 var names:Array=active.members.values() if joined else []
 var detail:String="Local flight" if panel._policy()=="Solo" else "Waiting for a shared world"
 if joined:detail="%d / 4 pilots"%names.size()
 world.draw.connect(func():
  var icon:=Vector2(39,35)
  world.draw_style_box(D.frame(Color("102a38"),D.LINE,0,0,12),Rect2(Vector2.ZERO,world.size))
  world.draw_circle(icon,25,Color(D.AQUA,.12))
  D.Icons.draw(world,"globe",icon,34,D.AQUA)
  world.draw_string(ThemeDB.fallback_font,Vector2(80,30),title,HORIZONTAL_ALIGNMENT_LEFT,270,20,D.INK)
  world.draw_string(ThemeDB.fallback_font,Vector2(80,53),detail,HORIZONTAL_ALIGNMENT_LEFT,267,16,D.MUTED)
  for i in 4:
   var centre:=Vector2(world.size.x-178+i*46,35)
   var ink:Color=D.TONES[i] if i<names.size() else D.LINE
   world.draw_circle(centre,18,Color(ink,.14))
   world.draw_arc(centre,18,0,TAU,32,ink,1.2,true)
   if i<names.size():world.draw_string(ThemeDB.fallback_font,centre+Vector2(-14,6),str(names[i]).left(1).to_upper(),HORIZONTAL_ALIGNMENT_CENTER,28,17,ink)
   else:D.Icons.draw(world,"user",centre,18,ink))
