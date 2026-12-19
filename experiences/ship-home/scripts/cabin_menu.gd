# SPDX-License-Identifier: GPL-3.0-or-later
extends CenterContainer
## One press visits a station. The deck lift is a distinct, dock-only action.
signal chosen(id:String)
signal dismissed
const Style=preload("res://scripts/ship_prompts.gd")
const Icons=preload("res://scripts/bridge_symbols.gd")
const SYMBOLS=preload("res://assets/cabin/station-symbols.svg")
const DESTINATIONS=[
 ["pilot","Cockpit",0,"Fly the ship or plot a course in the atlas."],
 ["computer","Ship computer",2,"Systems, cargo, market, clan, business and reports."],
 ["wardrobe","Wardrobe",1,"Change outfits, individual pieces and colours."],
 ["workbench","Fabricator",3,"Print clothing and empty cartridges."],
 ["refinery","Refinery",4,"Turn ore and plants into cartridges."],
 ["galley","Kitchen",8,"Prepare a meal from your supplies."],
 ["tank","Aquarium",5,"Move fish between your collection and the tank."],
 ["trophies","Trophies",7,"Browse your game trophies."],
 ["decorate","Decorate",9,"Place or move furniture, pictures and posters."],
 ["cargo","Cargo",6,"Check freight and samples."],
 ["switchboard","Engineering","charge","Power and circuit breakers."],
 ["fuel-loop","Fuel system","fuel","Check fuel and request service at a station."]]
const MINT=Color("93e4ce")
const MUTED=Color("b1cbc9")
const POST_ICONS={"computer":"course","switchboard":"charge","cargo":"launch","pilot":"ship"}
const POSTS={
 "computer":["Navigation","Plot a route from the left console."],
 "switchboard":["Engineering","Manage power on the right."],
 "cargo":["Fighter","Fly from the lower hangar."],
 "pilot":["My ship","Return home and stay in the crew."]}
var tiles:Array[Button]=[]
var destinations:Dictionary={}
var exit_tile:=Button.new()
var receiver:=Button.new()
var splitter:=Button.new()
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

func button_skin(tile:Button,fill:Color) -> void:
 tile.add_theme_stylebox_override("normal",Style.skin(fill,10,10,6))
 tile.add_theme_stylebox_override("disabled",Style.skin(Color("193133"),10,10,6))
 var focus:=Style.skin(Color("345454"),10,10,6)
 focus.set_border_width_all(2);focus.border_color=Style.GOLD
 for state in ["focus","hover","pressed"]:tile.add_theme_stylebox_override(state,focus)
 tile.add_theme_color_override("font_color",Style.PAPER)
 tile.add_theme_color_override("font_disabled_color",Color("889f9d"))
 tile.add_theme_font_size_override("font_size",21)
 tile.mouse_default_cursor_shape=CURSOR_POINTING_HAND
 tile.gui_input.connect(point_at.bind(tile))

func _ready() -> void:
 hide();set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 var card:=PanelContainer.new()
 var background:=Style.skin(Color("132d33fa"),18,20,16)
 background.shadow_color=Color("00000055");background.shadow_size=12
 card.add_theme_stylebox_override("panel",background);add_child(card)
 var column:=VBoxContainer.new();card.add_child(column)
 column.add_theme_constant_override("separation",9)
 var head:=HBoxContainer.new();column.add_child(head)
 head.add_theme_constant_override("separation",12)
 var title:=VBoxContainer.new();head.add_child(title)
 title.size_flags_horizontal=SIZE_EXPAND_FILL
 label(title,27,Style.PAPER).text="Ship stations"
 location=label(title,18,MINT);location.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 head.add_child(splitter);button_skin(splitter,Color("224145"))
 splitter.text="    Splitter";splitter.custom_minimum_size=Vector2(141,54)
 splitter.draw.connect(func():Icons.draw(splitter,"fuel",Vector2(24,27),25,MINT))
 splitter.focus_entered.connect(focus_on.bind("splitter"))
 splitter.pressed.connect(visit.bind("splitter"))
 head.add_child(receiver);button_skin(receiver,Color("224145"))
 receiver.text="    Signals";receiver.custom_minimum_size=Vector2(149,54)
 receiver.draw.connect(func():Icons.draw(receiver,"radio",Vector2(25,27),25,MINT))
 receiver.focus_entered.connect(focus_on.bind("radio-scanner"))
 receiver.pressed.connect(visit.bind("radio-scanner"))
 head.add_child(exit_tile);button_skin(exit_tile,Color("245453"))
 exit_tile.text="    Disembark";exit_tile.custom_minimum_size=Vector2(198,54)
 exit_tile.draw.connect(func():Icons.draw(exit_tile,"exit",Vector2(28,exit_tile.size.y*0.5),26,MINT))
 exit_tile.focus_entered.connect(focus_on.bind("dock_lift"))
 exit_tile.pressed.connect(visit.bind("dock_lift"))
 var close:=Button.new();close.text="×";close.tooltip_text="Close";close.focus_mode=FOCUS_NONE
 button_skin(close,Color("203d42"));close.custom_minimum_size.x=50
 close.add_theme_font_size_override("font_size",29)
 close.pressed.connect(func():dismissed.emit());head.add_child(close)
 var grid:=GridContainer.new();grid.columns=3;column.add_child(grid)
 grid.add_theme_constant_override("h_separation",8);grid.add_theme_constant_override("v_separation",8)
 for entry in DESTINATIONS:
  var tile:=Button.new()
  var id:String=entry[0]
  button_skin(tile,Color("224145") if tiles.size()<9 else Color("223d4b"))
  tile.custom_minimum_size=Vector2(207,78)
  tile.draw.connect(func():
   var icon=POST_ICONS[id] if is_instance_valid(ship) and ship.crew.bridge.guest and id in POST_ICONS else entry[2]
   var centre:=Vector2(tile.size.x*0.5,23)
   if icon is String:Icons.draw(tile,icon,centre,28,Style.GOLD)
   else:tile.draw_texture_rect_region(SYMBOLS,Rect2(centre-Vector2(16,16),Vector2(32,32)),Rect2(icon*32,0,32,32)))
  var nameplate:=label(tile,21,Style.PAPER)
  nameplate.name="Nameplate"
  nameplate.text=entry[1];nameplate.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
  nameplate.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
  nameplate.offset_top=-38;nameplate.offset_bottom=-6
  if id in ["workbench","refinery"]:
   var pill:=label(tile,15,Style.INK)
   pill.add_theme_stylebox_override("normal",Style.skin(MINT,9,6,1))
   pill.position=Vector2(122,10);pill.hide();job_labels[id]=pill
  tile.focus_entered.connect(focus_on.bind(id))
  tile.pressed.connect(visit.bind(id))
  grid.add_child(tile);tiles.append(tile);destinations[id]=tile
 var foot:=HBoxContainer.new();column.add_child(foot)
 description=label(foot,18,MUTED);description.size_flags_horizontal=SIZE_EXPAND_FILL
 description.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 foot.add_theme_constant_override("separation",7)
 accept_key=keycap(foot);accept_text=label(foot,17,Style.PAPER)
 cancel_key=keycap(foot);label(foot,17,Style.PAPER).text="Back"
 for tile:Button in tiles.slice(0,3):tile.focus_neighbor_top=tile.get_path_to(exit_tile)
 for tile:Button in tiles.slice(9):tile.focus_neighbor_bottom=tile.get_path_to(exit_tile)
 splitter.focus_neighbor_bottom=splitter.get_path_to(destinations.pilot)
 receiver.focus_neighbor_bottom=receiver.get_path_to(destinations.computer)
 exit_tile.focus_neighbor_bottom=exit_tile.get_path_to(destinations.computer)
 exit_tile.focus_neighbor_top=exit_tile.get_path_to(destinations.switchboard)

func keycap(parent:Control) -> Label:
 return label(parent,16,Style.INK)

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
 exit_tile.visible=ship.exit_ready()
 exit_tile.text="    Spacewalk" if ship.eva.in_space() else "    Disembark"
 var plant=ship.studio.machines
 for id:String in job_labels:
  var count:int=plant.ready_jobs[int(id=="refinery")]
  var pill:Label=job_labels[id]
  pill.visible=count>0
  if count>0:pill.text="%d ready"%count if count<10 else "9+ ready"
 if ship.crew.bridge.guest:location.text="Crew   ·   "+(f.NAMES[f.berth] if ship.crew.bridge.docked else "In flight")
 elif f.mode==f.Mode.BERTH:location.text="Docked   ·   "+f.NAMES[f.berth]
 elif f.autopilot.active():location.text=f.autopilot.title(a)+"   ·   "+f.autopilot.phase
 elif f.mode==f.Mode.LANDING:location.text="Landing   ·   "+f.NAMES[f.destination]
 else:location.text="In flight   ·   "+a.SECTORS[a.sector]
 if selected=="dock_lift":
  if not exit_tile.visible:destinations.pilot.grab_focus();return
  description.text="Choose a pressure suit at the airlock." if ship.eva.in_space() else "Take the lower lift to "+f.NAMES[f.berth]+"."
  if ship.eva.in_space() and ship.eva.blocker()!="":description.text=ship.eva.blocker()
 elif selected=="splitter":
  description.text="Lower deck · Convert local supplies to fuel."
 elif selected=="radio-scanner":
  description.text="Tune the scanner beside the computer."
 elif selected in destinations:
  var i:=tiles.find(destinations[selected])
  var info:String=DESTINATIONS[i][3]
  if selected=="pilot" and f.autopilot.active():info="Return to the helm on autopilot."
  if selected=="workbench" or selected=="refinery":
   var job:=int(selected=="refinery")
   if plant.ready_jobs[job]>0:info="Collect the finished order." if plant.ready_jobs[job]==1 else "Collect finished orders."
   elif plant.running_jobs[job]>0:info="In progress   ·   Check the queue."
  if selected=="fuel-loop":
   var service:bool=not f.remote_helm and not f.autopilot.active() and a.blocker("service")==""
   info="Fuel %d%%   ·   "%roundi(a.fuel/a.TANK*100)+("Service available." if service else "Refill at a station.")
  description.text=("Lower deck   ·   " if i>=9 else "")+info
 if selected in ship.studio.readers and not a.world.devices.online(selected):
  description.text="Wardrobe available · Hold at the booth to fit the dye module." if selected=="wardrobe" else a.world.devices.hint(selected)
 if ship.crew.bridge.guest and selected in POSTS:
  var index=["pilot","computer","switchboard","cargo"].find(selected)
  var operator=ship.crew.roles[index]
  description.text="Occupied  ·  "+str(ship.crew.net.members.get(operator,"Crew")) if index>0 and operator else POSTS[selected][1]
 update_key(accept_key,"interact");update_key(cancel_key,"cancel_ship")
 accept_text.text="Exit  " if selected=="dock_lift" else "Open  "

func _process(delta:float) -> void:
 if not is_visible_in_tree():return
 refresh_time-=delta
 if refresh_time<=0.0:refresh_time=0.2;refresh()

func open(home) -> void:
 ship=home
 if owner_id!=ship.profile:owner_id=ship.profile;last="pilot"
 var visiting=ship.crew.bridge.guest
 receiver.visible=not visiting;splitter.visible=not visiting
 # Make room for the new shortcut without clipping the berth or leaving a gap.
 location.custom_minimum_size.x=0 if visiting else 264
 for tile in tiles:tile.size_flags_horizontal=SIZE_FILL if visiting else SIZE_EXPAND_FILL
 var grid=tiles[0].get_parent()
 grid.columns=2 if visiting and ship.crew.roster.size()==4 else 3
 var order=POST_ICONS.keys() if visiting else destinations.keys()
 for i in order.size():
  grid.move_child(destinations[order[i]],i)
 exit_tile.focus_neighbor_top=exit_tile.get_path_to(destinations.pilot if visiting else destinations.switchboard)
 for id in POST_ICONS:
  var tile=destinations[id]
  var lower=id in ["switchboard","cargo"]
  var first=(id in ["computer","switchboard"] or ship.crew.roster.size()!=4) if visiting else not lower
  tile.focus_neighbor_top=tile.get_path_to(exit_tile) if first else NodePath()
  tile.focus_neighbor_bottom=tile.get_path_to(exit_tile) if (not first if visiting else lower) else NodePath()
 if not visiting:
  for tile in tiles.slice(0,3):tile.focus_neighbor_top=tile.get_path_to(splitter if tile==destinations.pilot else receiver)
 for entry in DESTINATIONS:
  var id=entry[0]
  var tile=destinations[id]
  tile.visible=not visiting or (id in POSTS and (id!="cargo" or ship.crew.roster.size()==4) and (id!="switchboard" or ship.crew.seats.size()>1))
  tile.get_node("Nameplate").text=POSTS[id][0] if visiting and tile.visible else entry[1]
  tile.queue_redraw()
 if visiting and (not destinations[last].visible or last=="pilot"):last="computer"
 destinations.decorate.disabled=not ship.store.writable
 destinations.decorate.modulate=Color("889999") if destinations.decorate.disabled else Color.WHITE
 if destinations[last].disabled:last="pilot"
 show();destinations[last].grab_focus();focus_on(last)
