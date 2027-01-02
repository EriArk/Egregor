# SPDX-License-Identifier: GPL-3.0-or-later
extends CenterContainer
## One press visits a station. The deck lift is a distinct, dock-only action.
signal chosen(id:String)
signal dismissed
const Paper=preload("res://scripts/world_paper.gd")
const UI=preload("activity_paper.gd")
const SYMBOLS=preload("res://assets/cabin/station-symbols.svg")
const DESTINATIONS=[
 ["pilot","Cockpit",0,"Fly the ship or plot a course in the atlas."],
 ["computer","Ship computer",2,"Systems, cargo, market, clan, business and reports."],
 ["wardrobe","Wardrobe",1,"Change outfits, individual pieces and colours."],
 ["workbench","Fabricator",3,"Print clothing and empty cartridges."],
 ["refinery","Refinery",4,"Make metal cartridges from ore and dye cartridges from plants."],
 ["galley","Kitchen",8,"Pick a recipe and cook with what’s in the pantry."],
 ["tank","Aquarium",5,"Pick a fish for the tank or move one back to your collection."],
 ["trophies","Trophies",7,"Browse your game trophies."],
 ["decorate","Decorate",9,"Place or move furniture, pictures and posters."],
 ["cargo","Cargo",6,"Check freight and samples."],
 ["switchboard","Engineering","charge","Distribute power and check the circuit breakers."],
 ["fuel-loop","Fuel system","fuel","Check fuel and request service at a station."]]
const DOMAINS={"Decorate":"controls","Ship computer":"devices","Fabricator":"devices","Refinery":"devices","Fuel system":"devices",
 "Wardrobe":"wardrobe","Cargo":"mission","My ship":"atlas","Spacewalk":"atlas","Disembark":"dock",
 "Docked":"dock","In flight":"notebook","Close":"devices","Back":"devices","Open":"station"}
const POST_ICONS={"computer":"course","switchboard":"charge","cargo":"launch","pilot":"ship"}
const POSTS={
 "computer":["Navigation","Plot a route from the left console."],
 "switchboard":["Engineering","Manage power on the right."],
 "cargo":["Fighter","Pilot the fighter from the lower hangar."],
 "pilot":["My ship","Return to your ship without leaving the crew."]}
var tiles:Array[Button]=[]
var destinations:Dictionary={}
var exit_tile:=Button.new()
var receiver:=Button.new()
var splitter:=Button.new()
var close_button:=Button.new()
var heading:Label
var back_text:Label
var location:Label
var description:Label
var accept_key:Label
var cancel_key:Label
var accept_text:Label
var job_labels:Dictionary={}
var last:="pilot"
var selected:=""
var owner_id:=""
var ship
var refresh_time:=0.0

func label(parent:Control,px:int,ink:Color) -> Label:
 var line:=Label.new();parent.add_child(line)
 line.add_theme_font_size_override("font_size",px)
 line.add_theme_color_override("font_color",ink)
 line.mouse_filter=MOUSE_FILTER_IGNORE
 return line

func _text(source:String)->String:
 return UI.t(source,DOMAINS.get(source,"activities-paper"))

func button_skin(tile:Button,symbol:="") -> void:
 Paper.button(tile,symbol)
 tile.gui_input.connect(point_at.bind(tile))
 tile.focus_entered.connect(UI.highlight.bind(tile,true))
 tile.focus_exited.connect(UI.highlight.bind(tile,false))

func shortcut(head:Control,tile:Button,id:String,symbol:String,width:int):
 head.add_child(tile);button_skin(tile,symbol)
 tile.custom_minimum_size=Vector2(width,54)
 tile.focus_entered.connect(focus_on.bind(id))
 if id=="close":tile.pressed.connect(func():dismissed.emit())
 else:tile.pressed.connect(visit.bind(id))

func _ready() -> void:
 hide();set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 Paper.stationery(self)
 var card:=PanelContainer.new()
 Paper.panel(card,22,18);add_child(card)
 var column:=VBoxContainer.new();card.add_child(column)
 column.add_theme_constant_override("separation",12)
 var head:=HBoxContainer.new();column.add_child(head)
 head.add_theme_constant_override("separation",10)
 var title:=VBoxContainer.new();head.add_child(title)
 title.size_flags_horizontal=SIZE_EXPAND_FILL
 heading=label(title,27,Paper.HEAD)
 location=label(title,18,Paper.MUTED);location.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 shortcut(head,splitter,"splitter","fuel",158)
 shortcut(head,receiver,"radio-scanner","radio",152)
 shortcut(head,exit_tile,"dock_lift","exit",212)
 shortcut(head,close_button,"close","",54)
 close_button.text="×";close_button.add_theme_font_size_override("font_size",30)
 var grid:=GridContainer.new();grid.columns=3;column.add_child(grid)
 grid.add_theme_constant_override("h_separation",9);grid.add_theme_constant_override("v_separation",9)
 for entry in DESTINATIONS:
  var tile:=Button.new()
  var id:String=entry[0]
  button_skin(tile)
  tile.custom_minimum_size=Vector2(278,90)
  tile.size_flags_horizontal=SIZE_EXPAND_FILL
  tile.draw.connect(func():
   var icon=POST_ICONS[id] if is_instance_valid(ship) and ship.crew.bridge.guest and id in POST_ICONS else entry[2]
   var centre:=Vector2(tile.size.x*.5,28)
   var hue:Color=Paper.LIGHTS[tiles.find(tile)/3]
   tile.draw_circle(centre,21,hue,true,-1,true)
   if icon is String:Paper.Icons.draw(tile,icon,centre,28,Paper.HEAD)
   else:tile.draw_texture_rect_region(SYMBOLS,Rect2(centre-Vector2(16,16),Vector2(32,32)),Rect2(icon*32,0,32,32),Paper.HEAD))
  var nameplate:=label(tile,21,Paper.DARK)
  nameplate.name="Nameplate"
  nameplate.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
  nameplate.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
  nameplate.offset_top=-39;nameplate.offset_bottom=-6
  if id in ["workbench","refinery"]:
   var pill:=label(tile,15,Paper.DARK)
   pill.add_theme_stylebox_override("normal",Paper.frame(Paper.SUN,Paper.SUN,8,2,12))
   pill.position=Vector2(168,13);pill.hide();job_labels[id]=pill
  tile.focus_entered.connect(focus_on.bind(id))
  tile.pressed.connect(visit.bind(id))
  grid.add_child(tile);tiles.append(tile);destinations[id]=tile
 # Home confirms focused tiles. The close button is also a controller target.
 tiles.append(close_button)
 var foot:=HBoxContainer.new();column.add_child(foot)
 description=label(foot,18,Paper.HEAD);description.size_flags_horizontal=SIZE_EXPAND_FILL
 description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 description.custom_minimum_size.y=52;description.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 foot.add_theme_constant_override("separation",7)
 accept_key=label(foot,16,Paper.DARK);accept_text=label(foot,17,Paper.DARK)
 cancel_key=label(foot,16,Paper.DARK);back_text=label(foot,17,Paper.DARK)

func connect_rows():
 # Rebuild after a guest/seat change or when the lift appears or disappears.
 var grid:GridContainer=destinations.pilot.get_parent()
 var header:Array[Button]=[]
 for b:Button in [splitter,receiver,exit_tile,close_button]:
  if b.visible:header.append(b)
 var cells:Array[Button]=[]
 for b:Button in grid.get_children():
  if b.visible:cells.append(b)
 var last_row:=((cells.size()-1)/grid.columns)*grid.columns
 for i in cells.size():
  var b:=cells[i]
  var target:=header[mini(i%grid.columns,header.size()-1)]
  b.focus_neighbor_top=b.get_path_to(target) if i<grid.columns else NodePath()
  b.focus_neighbor_bottom=b.get_path_to(target) if i>=last_row else NodePath()
 for i in header.size():
  var b:=header[i]
  b.focus_neighbor_left=b.get_path_to(header[posmod(i-1,header.size())])
  b.focus_neighbor_right=b.get_path_to(header[(i+1)%header.size()])
  b.focus_neighbor_bottom=b.get_path_to(cells[mini(i,mini(grid.columns,cells.size())-1)])
  var bottom:=cells[mini(last_row+i,cells.size()-1)]
  b.focus_neighbor_top=b.get_path_to(bottom if not bottom.disabled else cells[last_row])

func update_key(key:Label,action:String) -> void:
 var glyph:String=ship.prompts.glyph(action)
 if key.get_meta("symbol","")==glyph:return
 key.set_meta("symbol",glyph)
 ship.prompts.badge(key,action)

func point_at(event:InputEvent,tile:Button) -> void:
 if event is InputEventMouseMotion and not tile.disabled and tile.focus_mode!=FOCUS_NONE and event.relative.length_squared()>0:
  tile.grab_focus()

func visit(id:String) -> void:
 if not visible:return
 if id=="dock_lift" and not ship.exit_ready():refresh();return
 if id=="splitter":last="fuel-loop"
 elif id=="radio-scanner":last="computer"
 elif id!="dock_lift":last=id
 chosen.emit(id)

func focus_on(id:String) -> void:
 selected=id
 refresh()

func refresh() -> void:
 if not is_instance_valid(ship) or not visible:return
 var f=ship.flight
 var a=f.avionics
 var can_exit:bool=ship.exit_ready()
 if exit_tile.visible!=can_exit:
  exit_tile.visible=can_exit;connect_rows()
 var exit_caption:=_text("Spacewalk" if ship.eva.in_space() else "Disembark")
 if exit_tile.text!=exit_caption:
  exit_tile.text=exit_caption;UI.fit(exit_tile,156)
 var plant=ship.studio.machines
 for id:String in job_labels:
  var count:int=plant.ready_jobs[int(id=="refinery")]
  var pill:Label=job_labels[id]
  pill.visible=count>0
  if count>0:pill.text=_text("%s ready")%(str(count) if count<10 else "9+")
 if ship.crew.bridge.guest:location.text=_text("Crew")+"   ·   "+(f.NAMES[f.berth] if ship.crew.bridge.docked else _text("In flight"))
 elif f.mode==f.Mode.BERTH:location.text=_text("Docked")+"   ·   "+f.NAMES[f.berth]
 elif f.autopilot.active():location.text=f.autopilot.display_title(a)+"   ·   "+f.autopilot.display_phase()
 elif f.mode==f.Mode.LANDING:location.text=_text("Landing")+"   ·   "+f.NAMES[f.destination]
 else:location.text=_text("In flight")+"   ·   "+a.SECTORS[a.sector]
 if selected=="close":description.text=_text("Close")
 elif selected=="dock_lift":
  if not exit_tile.visible:destinations.pilot.grab_focus();return
  description.text=_text("Choose a pressure suit at the airlock.") if ship.eva.in_space() else _text("Take the lower lift to %s.")%f.NAMES[f.berth]
  if ship.eva.in_space() and ship.eva.blocker()!="":description.text=ship.eva.blocker()
 elif selected=="splitter":
  description.text=_text("Lower deck · Turn supplies aboard your ship into fuel.")
 elif selected=="radio-scanner":
  description.text=_text("Tune in to signals at the receiver beside the computer.")
 elif selected in destinations:
  var i:=tiles.find(destinations[selected])
  var info:=_text(DESTINATIONS[i][3])
  if selected=="pilot" and f.autopilot.active():info=_text("Autopilot is flying. Return to the helm.")
  if selected=="workbench" or selected=="refinery":
   var job:=int(selected=="refinery")
   if plant.ready_jobs[job]>0:info=_text("Collect the finished order." if plant.ready_jobs[job]==1 else "Collect finished orders.")
   elif plant.running_jobs[job]>0:info=_text("In progress   ·   Check the queue.")
  if selected=="fuel-loop":
   var service:bool=not f.remote_helm and not f.autopilot.active() and a.blocker("service")==""
   info=_text("Fuel %d%%")%roundi(a.fuel/a.TANK*100)+"   ·   "+_text("Service available." if service else "Refill at a station.")
  description.text=(_text("Lower deck")+"   ·   " if i>=9 else "")+info
 if selected in ship.studio.readers and not a.world.devices.online(selected):
  description.text=_text("You can change clothes now. Hold Interact at the booth to fit the dye module.") if selected=="wardrobe" else a.world.devices.hint(selected)
 if ship.crew.bridge.guest and selected in POSTS:
  var index=["pilot","computer","switchboard","cargo"].find(selected)
  var operator=ship.crew.roles[index]
  description.text=_text("Occupied")+"  ·  "+str(ship.crew.net.members.get(operator,_text("Crew"))) if index>0 and operator else _text(POSTS[selected][1])
 update_key(accept_key,"interact");update_key(cancel_key,"cancel_ship")
 accept_text.text=_text("Exit" if selected=="dock_lift" else "Close" if selected=="close" else "Open")+"  "

func _process(delta:float) -> void:
 if not is_visible_in_tree():return
 refresh_time-=delta
 if refresh_time<=0.0:refresh_time=0.2;refresh()

func open(home) -> void:
 ship=home
 if owner_id!=ship.profile:owner_id=ship.profile;last="pilot"
 var visiting:bool=ship.crew.bridge.guest
 Paper.stationery(self)
 heading.text=_text("Ship stations")
 back_text.text=_text("Back")
 close_button.tooltip_text=_text("Close");close_button.accessibility_name=close_button.tooltip_text
 splitter.text=_text("Splitter");UI.fit(splitter,104)
 receiver.text=_text("Signals");UI.fit(receiver,98)
 exit_tile.text=""
 receiver.visible=not visiting;splitter.visible=not visiting
 location.custom_minimum_size.x=0 if visiting else 226
 var grid:GridContainer=tiles[0].get_parent()
 grid.columns=2 if visiting and ship.crew.roster.size()==4 else 3
 var order:=POST_ICONS.keys() if visiting else destinations.keys()
 for i in order.size():grid.move_child(destinations[order[i]],i)
 for entry in DESTINATIONS:
  var id:String=entry[0]
  var tile:Button=destinations[id]
  tile.visible=not visiting or (id in POSTS and (id!="cargo" or ship.crew.roster.size()==4) and (id!="switchboard" or ship.crew.seats.size()>1))
  var nameplate:Label=tile.get_node("Nameplate")
  nameplate.text=_text(POSTS[id][0] if visiting and tile.visible else entry[1])
  tile.accessibility_name=nameplate.text
  var px:=21
  while px>15 and Paper.face().get_string_size(nameplate.text,0,-1,px).x>258:px-=1
  nameplate.add_theme_font_size_override("font_size",px)
  tile.queue_redraw()
 if visiting and (not destinations[last].visible or last=="pilot"):last="computer"
 destinations.decorate.disabled=not ship.store.writable
 destinations.decorate.focus_mode=FOCUS_NONE if destinations.decorate.disabled else FOCUS_ALL
 destinations.decorate.get_node("Nameplate").add_theme_color_override("font_color",Paper.MUTED if destinations.decorate.disabled else Paper.DARK)
 if destinations[last].disabled:last="pilot"
 exit_tile.visible=ship.exit_ready();connect_rows()
 show();destinations[last].grab_focus();focus_on(last)
