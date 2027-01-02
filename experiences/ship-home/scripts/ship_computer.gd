# SPDX-License-Identifier: GPL-3.0-or-later
extends ColorRect
const Deeds = preload("pilot_deeds/deeds.gd")
const SurveyDesk = preload("survey_pay/desk.gd")
const Forwarding = preload("registry/freight_permit.gd")
const FieldDuty=preload("expedition_duty/desk.gd")
const FieldCounter=preload("field_fee/counter.gd")
const PortWatch=preload("port_watch/desk.gd")
const SupplyDesk=preload("trade_office/desk.gd")
var supply_desk:=SupplyDesk.new()
const DeckText=preload("deck_labels.gd")
signal dismissed
const Catalogue=preload("res://scripts/field_catalogue.gd")
var shared_dispatch:=preload("res://scripts/shared_dispatch.gd").new()
var captain_freight:=preload("res://scripts/account_freight.gd").new()
const SHARED_FREIGHT:=8
const BOARD:=9
const SERVICES:=10
const LOGBOOK:=11
const SIGNALS:=12
const LOUNGE:=13
const LOCAL:=14
const RESEARCH:=15
const CONTACTS:=16
const TAILOR:=17
const FLEET:=18
const THROUGH:=19
const RECORD:=20
const WORKS:=21
const COMPANY:=22
const MAINTENANCE:=23
const LETTERS:=24
const REPLY:=25
const TROPHIES:=26
const YARD_SALES:=27
const Mail=preload("letter_desk.gd")
var letter_key:=""
var mail_back:=LOGBOOK
var reply_back:=LETTERS
const Business=preload("artel_desk.gd")
const TransitDesk=preload("transit_desk.gd")
var works_back:=-1
const PassageDesk=preload("orchard_desk.gd")
const Ships=preload("fleet_desk.gd")
const TITLES_BY_PAGE={TROPHIES:"Trophy cabinet",MAINTENANCE:"Ship service",LETTERS:"Port stories",REPLY:"Correspondence",COMPANY:"My business",WORKS:"Linden interchange",THROUGH:"A through ticket",RECORD:"Service record",FLEET:"Shipyard",TAILOR:"Clothing shop",BOARD:"Mission board",LOGBOOK:"Captain’s log",SIGNALS:"Signals",LOUNGE:"Passenger lounge",LOCAL:"Local information",RESEARCH:"Research",CONTACTS:"Contacts"}
var portal:=preload("dock_panel.gd").new()
var desk:=preload("mission_desk.gd").new()
var freight:=preload("freight_guide.gd").new()
var brief:=preload("haul/brief.gd").new()
const Quay=preload("quay_jobs/availability.gd")
var terminal:=-1
var desk_key:=""
var manifest_only:=false
var return_page:=-1
var services_button:Button
# Only for drill-down links between desks. The original workstation, mailbox
# and journal keep their own return contracts.
var service_parents:Array[Dictionary]=[]
const DriftBoard=preload("drift_board.gd")
const OreWords=preload("drift_pay/ore_words.gd")
var portable:=false
const WAREHOUSE:=5
const PORT_MAP:=6
const PASSAGE:=7
const FerryJourney=preload("ferry_journey.gd")
var ticket_second:=-1
var order_watch:=-1
var port_chart:=preload("res://scripts/port_chart.gd").new()
var warehouse_walk_in:=false
var warehouse_second:=-1
# IDs are also used by station services and the quick links on the lower deck.
# Keep those stable, independent of the tab order and the nested fitting screen.
const CLAN:=28
const BUSINESS:=29
const REPORTS:=30
const ReedWindow=preload("meridian_watch/timetable.gd")
const DECK:=31
const ATLAS_OFFICE:=32
var atlas_office:=preload("atlas_office/desk.gd").new()
const BridgeWords=preload("bridge_words.gd")
const TABS=["Systems","Cargo","Market","Clan","Business","Reports"]
const TAB_PAGES:=[0,1,3,CLAN,BUSINESS,REPORTS]
const TAB_ICONS:=["ship","cargo","market","friends","work","list"]
const OFFERS=["case-plan","traveller-plan","merchant-plan","captain-plan","botanist-plan","polar-plan"]
const TITLES=["Empty cartridge blueprint","Traveller set blueprint","Merchant set blueprint","Captain set blueprint","Botanist set blueprint","Polar set blueprint"]
const YardParts=preload("res://scripts/yard_catalog.gd")
const KITS=YardParts.KITS
const BreadDesk=preload("residents/counter.gd")
const FoundryDesk=preload("foundry_desk.gd")
const RefitDesk=preload("yard_work/desk.gd")
const SalvageArt=preload("res://scripts/salvage_plate.gd")
const Style=preload("res://scripts/terminal_style.gd")
const Plate=preload("res://scripts/fabricator_plate.gd")
const SHIP_PLATE=preload("res://assets/ship/computer-ship.webp")
const PLAN_STYLE={"polar-plan":"polar","botanist-plan":"botanist","captain-plan":"captain","case-plan":"empty","traveller-plan":"traveller","merchant-plan":"merchant"}
const INK=Style.INK
const PANEL=Style.SURFACE
const LINE=Style.LINE
const GOLD=Style.GOLD
const TEXT=Style.INK
const MINT=Style.MUTED
var ship:Node
var wallet:=preload("res://scripts/credit_wallet.gd").new(self)
var workshop:
 set(client):
  if workshop is Object and is_instance_valid(workshop) and workshop.has_signal("dispatch_reply") and workshop.is_connected("dispatch_reply",_read_shift):
   workshop.disconnect("dispatch_reply",_read_shift)
  workshop=client
  _shift_snapshot={}
  # home.gd binds this view before the freight reader consumes the ticket.
  if client is Object and client.has_signal("dispatch_reply"):
   client.connect("dispatch_reply",_read_shift)
var page:=0
const FILTERS=["All blueprints","Clothing","Consumables"]
var category:=0
var index:=0
var confirmation:Dictionary={}
const Services=preload("res://scripts/services_paper.gd")
var papers:=Services.new()
var sheet:=Control.new()
var details_frame:=Panel.new()
var yard:=Ships.new()
const YardSale=preload("yard_finance/checkout.gd")
var public_yard:=preload("yard_finance/workshop.gd").new()
var service_panel:=preload("service_panel.gd").new()
var lounge:=preload("boarding_panel.gd").new()
var waybill:=preload("passage_panel.gd").new()
var ledger:=preload("captain_log.gd").new()
var science:=preload("research_panel.gd").new()
var business:=preload("company_panel.gd").new()
const TradePanel=preload("trade_panel.gd")
const PortNews=preload("broadcast/harbour.gd")
var exchange:=TradePanel.new()
var bridge=preload("bridge_home.gd").new()
var boutique=preload("boutique.gd").new()
var gallery=preload("trophy_gallery.gd").new()
var receiver=preload("receiver_panel.gd").new()
var album=preload("letter_album.gd").new()
var interchange=preload("interchange_panel.gd").new()
var wayfinder=preload("wayfinder.gd").new()
var field_trip=preload("field_itinerary.gd").new()
var passage_story=preload("orchard_pass.gd").new()
var service_album=preload("service_album.gd").new()
var instruments_by_page:={}
var stations:Array=[]
var instrument
var fittings:=preload("outfit_diagram.gd").new()
var collection:=preload("field_collection.gd").new()
var splitter=preload("fuel_splitter.gd").new()
var dock_rig:=preload("port_pay/workbench.gd").new()
var access=preload("deck_access.gd").new()
var engineering=preload("res://scripts/engineering_console.gd").new()
var nameplate:=Label.new()
var close_button:Button
var atlas_header:=PanelContainer.new()
var atlas_count:=Label.new()
var latest_label:=Label.new()
var tabs:Array[Button]=[]
var scroll:=ScrollContainer.new()
var entries:=GridContainer.new()
var memory:Dictionary={}
var memory_owner:=""
var cargo_pallet:={}
var cargo_filter:="All"
var cargo_filters:Array[String]=[]
var return_to_computer:=false
var ship_art:=TextureRect.new()
var trigger_down:=[false,false]

var previews:=HBoxContainer.new()
var detail:=VBoxContainer.new()
var account:=Label.new()
var title:=Label.new()
var description:=Label.new()
var figures:=Label.new()
var notice:=Label.new()
var collection_button:Button
var parts_button:Button
var parts_offer:Dictionary={}
var action:Button
var items:Array[Dictionary]=[]

func style(fill:Color,border:Color) -> StyleBoxFlat:
 return Style.box(fill,border,border==GOLD)

func place(node:Control,at:Rect2) -> void:
 sheet.add_child(node);node.position=at.position;node.size=at.size

func typeface(node:Label,points:int,color_value:Color) -> void:
 node.add_theme_font_size_override("font_size",points);node.add_theme_color_override("font_color",color_value)

func button(text_value:String,callback:Callable) -> Button:
 var b:=Button.new();b.text=text_value;b.focus_mode=Control.FOCUS_NONE;b.add_theme_font_size_override("font_size",22)
 Style.button(b)
 b.pressed.connect(callback);return b

func _ready() -> void:
 add_child(shared_dispatch)
 add_child(captain_freight);captain_freight.changed.connect(refresh_freight)
 color=Style.PAPER;set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 add_child(sheet);sheet.size=Vector2(1280,720);sheet.mouse_filter=Control.MOUSE_FILTER_IGNORE
 nameplate.text="Ship computer";typeface(nameplate,38,TEXT);place(nameplate,Rect2(42,18,636,60))
 typeface(account,22,INK);account.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;place(account,Rect2(710,26,370,42))
 close_button=button("Close",leave_page);place(close_button,Rect2(1100,23,137,46));Style.button(close_button,"back")
 services_button=button("Local services",browse_services);Style.button(services_button,"station")
 place(services_button,Rect2(857,23,224,46))
 for i in TABS.size():
  var pitch:=1194.0/TABS.size()
  var tab:=button(TABS[i],choose_tab.bind(i));tabs.append(tab);place(tab,Rect2(47+i*pitch,94,pitch-10,50))
  var icon:String=TAB_ICONS[i]
  tab.set_meta("tab_symbol",icon);Style.button(tab,icon,Style.TONES[i%Style.TONES.size()],9)
 atlas_header.add_theme_stylebox_override("panel",style(Style.SELECTED,LINE))
 place(atlas_header,Rect2(43,96,1193,50))
 var summary:=HBoxContainer.new();atlas_header.add_child(summary)
 typeface(latest_label,23,TEXT)
 latest_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;summary.add_child(latest_label)
 typeface(atlas_count,22,MINT);summary.add_child(atlas_count)
 place(scroll,Rect2(42,173,483,438));scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 scroll.add_child(entries);entries.size_flags_horizontal=Control.SIZE_EXPAND_FILL;entries.add_theme_constant_override("v_separation",8);entries.add_theme_constant_override("h_separation",8)
 details_frame.add_theme_stylebox_override("panel",style(PANEL,LINE));place(details_frame,Rect2(550,173,686,438))
 detail.mouse_filter=Control.MOUSE_FILTER_IGNORE
 place(detail,Rect2(580,203,625,365));detail.add_theme_constant_override("separation",8)
 for label in [title,figures,description]:
  label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;detail.add_child(label)
 port_chart.custom_minimum_size=Vector2(605,235);port_chart.mouse_filter=Control.MOUSE_FILTER_IGNORE;detail.add_child(port_chart);port_chart.hide()
 detail.add_child(previews)
 ship_art.texture=SHIP_PLATE;ship_art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;ship_art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
 ship_art.custom_minimum_size=Vector2(0,139);detail.add_child(ship_art)
 typeface(title,32,TEXT);typeface(figures,24,Style.AQUA);typeface(description,21,MINT)
 instruments_by_page={0:bridge,CLAN:bridge,BUSINESS:bridge,REPORTS:bridge,DECK:bridge,RESEARCH:science,COMPANY:business,WAREHOUSE:exchange,FLEET:yard,MAINTENANCE:service_panel,LOUNGE:lounge,LOGBOOK:ledger,PASSAGE:waybill}
 instruments_by_page.merge({TROPHIES:gallery,SIGNALS:receiver,CONTACTS:album,LETTERS:album,REPLY:album,THROUGH:passage_story,RECORD:service_album,WORKS:interchange,PORT_MAP:wayfinder})
 instruments_by_page[ATLAS_OFFICE]=atlas_office
 for panel in instruments_by_page.values()+[field_trip,public_yard]:
  if panel in stations:continue
  stations.append(panel)
  place(panel,Rect2(Vector2.ZERO,sheet.size));sheet.move_child(panel,0);panel.setup(self)
 place(fittings,Rect2(0,0,1280,720));fittings.setup(self)
 place(collection,Rect2(0,0,1280,720));collection.setup(self)
 typeface(notice,20,MINT);notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;place(notice,Rect2(44,615,800,61))
 collection_button=button("Call a local hauler",call_hauler);place(collection_button,Rect2(550,608,310,49));collection_button.hide();Style.button(collection_button,"cargo",Style.GOLD)
 parts_button=button("",request_parts);place(parts_button,Rect2(550,608,310,49));parts_button.hide();Style.button(parts_button,"work",Style.GOLD)
 parts_button.add_theme_font_size_override("font_size",20)
 action=button("",request_action);place(action,Rect2(879,608,357,49));Style.button(action,"next",Style.AQUA)
 action.add_theme_font_size_override("font_size",20)
 place(desk,Rect2(Vector2.ZERO,sheet.size));sheet.move_child(desk,0);desk.setup(self);freight.setup(self)
 place(papers,Rect2(Vector2.ZERO,sheet.size));papers.setup(self)
 brief.setup(self)
 add_child(boutique);boutique.size=sheet.size;boutique.setup(self)
 add_child(portal);portal.chosen.connect(open_service)
 add_child(engineering);engineering.size=sheet.size;engineering.hide()
 engineering.back.connect(leave_engineering)
 add_child(splitter);splitter.size=sheet.size;splitter.hide()
 splitter.back.connect(leave_splitter)
 add_child(dock_rig);dock_rig.size=sheet.size;dock_rig.setup(self)
 resized.connect(fit);fit();hide()

func fit() -> void:
 var scale_factor:=minf(size.x/1280,size.y/720)
 sheet.scale=Vector2.ONE*scale_factor;sheet.position=(size-sheet.size*scale_factor)/2
 boutique.position=sheet.position;boutique.scale=sheet.scale
 portal.position=sheet.position;portal.scale=sheet.scale
 engineering.position=sheet.position;engineering.scale=sheet.scale
 splitter.position=sheet.position;splitter.scale=sheet.scale
 dock_rig.position=sheet.position;dock_rig.scale=sheet.scale

# A booking records the current helm state. Only an explicit route or a
# later leg of a flight can supply a new destination. Tracking belongs to Journal.
var saving_target:=-1
func save_order(target:=-1,deed=null)->bool:
 saving_target=target
 var ok:bool=deed.save() if deed else ship.store.save(ship.rows)
 saving_target=-1
 return ok

func service_hull() -> String:
 var cause:=wallet.blocked("service",freight_port())
 if cause!="":return cause
 if wallet.pending():return wallet.PENDING
 if not ship.walker.seated or access.local_only():return wallet.text("Review the new quote.")
 # The helm shortcut opens the same estimate as the dock counter. Never
 # debit on the input that was used to leave the instrument panel.
 ship._show_dock("repair")
 if not ship.dock.visible:return wallet.text("Review the new quote.")
 ship._dock_action("repair")
 if visible and page==MAINTENANCE and items.size()>0:
  select(0)
  request_action()
  return ""
 return wallet.text("Review the new quote.")

func local_port() -> int:
 if not ship.outside:return freight_port()
 var site:int=ship.passage_site()
 return site if site in ship.flight.Regions.PORT_CONTACT else -1

func visiting() -> bool:
 return ship.outside and ship.visit_berth()!=ship.flight.berth

func needs_local_ship(row:Dictionary)->bool:
 return page==BOARD and visiting() and not row.has("field_op") and not row.has("biology") and not Quay.visiting_job(self,row)

func remember_service(child:int):
 if not visible or index<0 or index>=items.size() or page==child:return
 var row:=items[index]
 service_parents.append({"page":page,"child":child,"index":index,"id":row.id,"peer":row.get("peer"),
  "terminal":terminal,"desk":desk_key,"group":desk.selected,"back":return_page,"works":works_back,
  "portable":portable,"field":field_only,"walk":warehouse_walk_in,"manifest":manifest_only})

func restore_service()->bool:
 if service_parents.is_empty() or service_parents.back().child!=page:return false
 var parent:Dictionary=service_parents.pop_back()
 terminal=parent.terminal;desk_key=parent.desk;desk.selected=parent.group
 return_page=parent.back;works_back=parent.works;portable=parent.portable
 field_only=parent.field;warehouse_walk_in=parent.walk;manifest_only=parent.manifest
 memory[parent.page]=parent.index
 select_page(parent.page)
 if not visible or page!=parent.page:return true
 var found:=items.find_custom(func(r):return r.id==parent.id and r.get("peer")==parent.peer)
 if found>=0 and found!=index:select(found)
 return true

func browse_services():
 if not visible or not services_button.visible or access.local_only() or local_port()<0:return
 if page!=PORT_MAP:remember_service(SERVICES)
 open_terminal()

func open_terminal() -> void:
 if access.local_only():return
 if local_port()<0:return
 terminal=local_port();desk_key="";return_page=-1
 open(SERVICES,0)

func bazaar_installed() -> bool:
 return is_instance_valid(ship.flight.market)

var shop_kind:="tailor"

func open_counter(kind:String):
 shop_kind=kind
 workshop.ask_tailor()
 open(TAILOR,0)
 workshop.refresh_workshop()

func tailor_stock() -> void:
 var store:Dictionary=workshop.tailor_page
 var ready:bool=workshop.tailor_request.is_empty()
 atlas_count.text=account.text
 # A real catalogue cannot be used without its matching account inventory.
 # Keep the existing refresh action reachable even if only one read failed.
 if not store.is_empty() and not store.get("checkout_pending",false) and (not workshop.inventory.has("sparks") or workshop.inventory.get("player_id")!=store.get("player_id")):
  var loading:bool=workshop.busy or not ready
  add_entry("Checking balance…" if loading else "Refresh balance","","" if loading else "Refresh your inventory and the shop catalogue.","catalogue")
  return
 if store.get("checkout_pending",false):
  add_entry("Check last order","Receipt pending","Check the last receipt before you order again.","receipt")
  items.back().symbol="bag"
 for offer in store.get("items",[]):
  var kind:String=offer.get("kind","")
  if int(offer.get("price",0))<=0 or str(offer.get("id","")).is_empty():continue
  if shop_kind=="tailor" and kind!="garment":continue
  if shop_kind=="tea" and kind!="food":continue
  if shop_kind=="curios" and kind not in ["upgrade","material","scene"]:continue
  var owned:bool=offer.get("owned",false)
  add_entry(offer.title,"Owned" if owned else "%d Sparks"%int(offer.price),"",offer.id)
  items.back()["offer"]=offer
 if items.is_empty():
  add_entry("Refresh catalogue" if ready else "Clothing shop","",workshop.tailor_status if not workshop.tailor_status.is_empty() else "No stock available right now.","catalogue")

func open_service(key:String) -> void:
 if terminal<0 or terminal!=local_port() or key not in portal.keys:close();return
 if portal.visitor!=visiting():refresh();return
 desk_key=key
 match key:
  "back":leave_page()
  "tailor":
   open_counter("tailor")
  "jobs":desk.selected=0;open(BOARD,0)
  "stock":open_warehouse(false)
  "riders":open_departures()
  "transit":ship.ferry_menu()
  "recall":ship.ferry_menu("recall")
  "fleet":open(FLEET,1 if ship.store.model==Ships.Fleet.HOME else 0)
  "gear":open(2,0)
  "repair":open(MAINTENANCE,0)
  "science":open(RESEARCH,0)
  "people":open(CONTACTS,0)
  "foundry":open_deck_station("foundry")
  "yard","production":
   if use_shared_freight():open_shared_freight(false,true)
   else:open_deck_station("yard-production" if key=="yard" else "port-service")
  "news":open(LOCAL,0)

func open(start_page:=-1,start_index:=-1) -> void:
 if access.local_only() and (visible or start_page not in [1,SIGNALS]):return
 field_trip.meals.reset()
 papers.reset()
 wallet.cancel_shift()
 brief.reset()
 freight.clear_result()
 if memory_owner!=ship.profile:
  service_parents.clear();desk.office_focus.clear();works_back=-1;yard.focus_slot=-1
  letter_key="";mail_back=LOGBOOK;reply_back=LETTERS
  receipts_expanded=false;memory.clear();category=0;cargo_filter="All";page=0;memory_owner=ship.profile
 page=start_page if start_page>=0 else page
 index=start_index if start_index>=0 else int(memory.get(page,0))
 scroll.scroll_vertical=0;trigger_down=[false,false];confirmation.clear()
 workshop.notice="";show();refresh()
 if not portable and page<4:workshop.refresh_workshop()

func choose_tab(slot:int) -> void:
 if access.local_only() or terminal>=0 or portable or slot<0 or slot>=TAB_PAGES.size():return
 if not ship.flight.avionics.world.devices.online("computer"):return
 return_page=-1
 select_page(TAB_PAGES[slot])

func cycle_tab(direction:int) -> void:
 var slot:=TAB_PAGES.find(page)
 if slot>=0:choose_tab(posmod(slot+direction,TAB_PAGES.size()))

func open_workstation() -> void:
 if access.bind(ship,"computer"):open(0,0)

func open_hold() -> void:
 if not access.bind(ship,"cargo"):return
 cargo_filter="All"
 open(1,0)

func open_receiver(physical:=false) -> void:
 if physical and not access.bind(ship,"radio-scanner"):return
 if not ship.flight.avionics.world.devices.online("radio-scanner"):return
 # Tune at the physical receiver. Captured messages are still reachable
 # with the shoulders but never pre-empt the search for a new signal.
 open(SIGNALS,0)
 if items.size()>1:select(items.size()-1)

func open_sorter() -> void:
 open_engineering("sorter")

func open_splitter(cargo:=false) -> void:
 if ship.outside or ship.crew.bridge.guest:return
 if not cargo:
  if not access.bind(ship,"splitter"):return
  page=0;show()
 sheet.hide();color=engineering.BG;splitter.start(ship,cargo)

func leave_splitter() -> void:
 splitter.hide();sheet.show();color=Style.PAPER
 if splitter.from_hold:refresh()
 else:close()

func open_engineering(id:String) -> void:
 if id=="computer":
  if access.local_only() or not ship.flight.avionics.world.devices.online("computer") or ship.crew.bridge.guest:return
 else:
  if not access.bind(ship,id):return
  # Do not initialise Systems (or request any account data) at a local unit.
  page=0;index=0;items.clear();confirmation.clear()
  instrument=null;terminal=-1;return_page=-1
  show();ship.sound.cue("relay",-12.)
 sheet.hide();engineering.start(ship,id)
 color=Color("06172150") if engineering.compact() else engineering.BG

func leave_engineering() -> void:
 var physical:bool=engineering.station!="computer"
 engineering.hide();color=Style.PAPER;sheet.show()
 if physical:close()
 else:refresh()

func open_deck_station(id:String) -> void:
 if id in ["fighter-bay","buggy-bay","guest-seats","sorter"]:open_engineering(id);return
 if id=="reserve-bay":ship.notify("Spare cradle · Vacant");return
 if access.local_only():return
 if id=="freight-pallet" and use_shared_freight():open_shared_freight(false,false,true);return
 var target_page:=DECK
 if id in ["dispatch","shared-dispatch","fuel-supply","local-credits",ReedWindow.ID,"office","logbook"]:target_page=REPORTS
 elif id in ["yard-production","port-service","warehouse","foundry"] and freight_port()>=0:target_page=LOCAL
 elif id.begins_with("freight-") and id!="freight-pallet":
  if freight_port()>=0:
   if page in [WORKS,LOCAL]:remember_service(BOARD)
   target_page=BOARD;desk.selected=0
  else:
   open(1)
   var held:=freight.manifest()
   if not held.is_empty():freight.open_journal(held)
   return
 elif id.begins_with("passenger-run-"):
  open(DECK)
  ship.menu.desk_journal("party/"+id.trim_prefix("passenger-run-"))
  return
 elif id.begins_with("receipt-") or id=="delivery-log":target_page=LOGBOOK
 open(target_page)
 var section:="hangar" if id in ship.studio.mission_deck.BAY_LABELS else id
 var selected:=items.find_custom(func(row):return row.id==section)
 if selected>=0:index=selected;draw_selection()

func deck_manifest(world) -> void:
 var parties:=PackedStringArray()
 if world.lark_phase()=="aboard":parties.append(preload("signal_tales/words.gd").t("Lark crew   ·   %d seats")%world.Deck.LARK_CREW)
 for party:Dictionary in world.guest_parties.values():parties.append(BridgeWords.t("%s   ·   %d seats")%[party.title,party.seats])
 var seats:int=world.passengers()
 add_entry("Passenger cabin",BridgeWords.t("%d / %d seats occupied")%[seats,world.seat_limit],
  (BridgeWords.t("Upper deck · Four seats at the starboard table.") if world.seat_limit==4 else BridgeWords.t("Upper deck · Port and starboard. Four seats around each table.")) if parties.is_empty() else "\n".join(parties),"guest-seats")
 var key:String=world.cargo_contract()
 if not world.devices.online():
  add_entry("Cargo hold","OFFLINE","Install the compression module at Cargo Hold on the lower deck.","freight-pallet")
 elif use_shared_freight():
  var lot=captain_freight.active
  var held:bool=captain_freight.profile==ship.profile and not lot.is_empty()
  var label:String=("Secured aboard" if lot.stage==2 else "Reserved") if held else ("Vacant" if captain_freight.ready_manifest else "Check manifest")
  add_entry("Contract cargo",label,("%s × %d"%[str(lot.good).capitalize(),lot.units]) if held else "Regional freight manifest.","freight-pallet")
 elif key=="":
  add_entry("Contract cargo","Vacant","Reserve a consignment at either port or visit the freight dispatch rack.","freight-pallet")
 else:
  var job:Dictionary=world.jobs[key]
  var aboard:bool=job.phase=="aboard"
  var operation:="deliver" if freight_port()==job.dest else "delivery-route"
  if not aboard:operation="load" if freight_port()==job.source else "pickup-route"
  add_entry("Contract cargo","Secured aboard" if aboard else "Reserved for pickup",
   BridgeWords.t("%s  × %d\nFrom %s\nTo %s\nCarrier pay on delivery: %d cr")%[world.product_name(job.source,job.good),job.units,world.R.CONTACTS[job.source].name,world.R.CONTACTS[job.dest].name,world.captain_fee(job)],"freight-pallet")
  items.back().merge({"key":key,"lot":world.Board.freight_id(job),"operation":operation})
 var plant=ship.flight.avionics.plant
 var status:=BridgeWords.t("Hull %d%%   ·   Cell %d%%")%[roundi(plant.fighter),roundi(plant.cell)]
 var excursion:bool=ship.rover.surveying()
 var detail:="Drive on any island with a clear lane. Park to explore on foot, or recover to board."
 if excursion:detail="Deliver the instruments to the orange flag, then bring the field team back."
 if not ship.rover.island():detail="Land on an island before rolling out."
 # The manifest links to the actual cabins. Only a local panel at the
 # corresponding cradle can start a vehicle, even if a bay was in reach.
 expedition_row("Surface buggy","Survey" if excursion else "Free drive",detail,"hangar","buggy-bay","Visit buggy bay",not ship.outside)
 var reason:String=ship.fighter.blocker()
 expedition_row("Kite  /  Mini-fighter",status,reason if reason!="" else "Scout within 12 km, scan wildlife and send contacts to the helm. Automatic recovery on low charge.","scout","fighter-bay","Visit fighter cradle",not ship.outside)

func close() -> void:
 brief.reset()
 dock_rig.clear()
 field_trip.meals.reset()
 supply_desk.reset()
 service_parents.clear();desk.office_focus.clear();works_back=-1;yard.focus_slot=-1
 papers.reset()
 waybill.review=""
 waybill.restore_buttons()
 splitter.hide()
 wallet.cancel_shift()
 freight.clear_result()
 if visible:
  if page==TROPHIES:ship.trophies.leave_gallery()
  engineering.hide();color=Style.PAPER;sheet.show()
  if not access.local_only() or page in [1,SIGNALS]:memory[page]=index
  access.clear();engineering.local.reset();confirmation.clear();return_to_computer=false
  if page>=BOARD or terminal>=0 or page in [2,WAREHOUSE,SHARED_FREIGHT]:page=0;index=int(memory.get(0,0))
  terminal=-1;return_page=-1;portal.hide();desk.hide();manifest_only=false
  if portable:portable=false;page=0
  hide();dismissed.emit()

func leave_page() -> void:
 if dock_rig.visible:dock_rig.back();return
 if papers.visible:papers.cancel();return
 if page==ATLAS_OFFICE:atlas_office.back();return
 if desk.themed and not confirmation.is_empty():confirmation.clear();draw_selection();return
 if page==LOCAL and supply_desk.back(self):return
 if page==PASSAGE and field_only and field_trip.meals.back(self):return
 wallet.cancel_shift()
 if page==SIGNALS and receiver.scanning() and receiver.tuner.back():return
 if page==SIGNALS and receiver.reviewing():select(items.size()-1);return
 if page==COMPANY and business.back_to_fleet():return
 if page==WORKS and interchange.back_from_release():return
 if page==YARD_SALES:
  if not confirmation.is_empty():confirmation.clear();draw_selection()
  else:select_page(exchange.sales_back)
  return
 if page in [3,TAILOR] and boutique.back():return
 if page==REPLY:
  select_page(reply_back)
  # A reply can move a story from "here" to another page or into the album.
  var match_key:=items.find_custom(func(item):return item.get("key")==letter_key)
  if match_key>=0:select(match_key)
  elif reply_back==CONTACTS:select(0)
  return
 if page==LETTERS:
  if mail_back<0:close()
  else:select_page(mail_back)
  return
 if restore_service():return
 if page==WORKS and works_back>=0:
  select_page(works_back);works_back=-1;return
 if page==SERVICES:close()
 elif return_page>=0:
  var previous:=return_page;return_page=-1;select_page(previous)
 elif terminal>=0:select_page(SERVICES)
 elif page==SIGNALS:close()
 elif page==LOGBOOK:select_page(REPORTS)
 elif page==WAREHOUSE:
  if warehouse_walk_in:close()
  else:open_deck_station("warehouse")
 elif page==SHARED_FREIGHT:
  if warehouse_walk_in or manifest_only:close()
  else:open_deck_station("warehouse" if freight_port()>=0 else "native-freight")
 else:close()

func select_page(value:int) -> void:
 if access.local_only():return
 brief.reset()
 field_trip.meals.reset()
 supply_desk.reset()
 papers.reset()
 wallet.cancel_shift()
 freight.clear_result()
 memory[page]=index;page=value;index=int(memory.get(page,0))
 confirmation.clear();scroll.scroll_vertical=0;workshop.notice="";refresh()

func cycle_category(direction:int) -> void:
 if page in [TAILOR,3]:
  var idx:int=boutique.groups.find(boutique.group)
  for step in range(1,boutique.groups.size()+1):
   var next:int=posmod(idx+step*direction,boutique.groups.size())
   if page==3 or not boutique.filters[next].disabled:boutique.filter_by(boutique.groups[next]);break
  return
 if page==1 and cargo_filters.size()>1:cargo_filter=cargo_filters[posmod(cargo_filters.find(cargo_filter)+direction,cargo_filters.size())]
 else:return
 index=0;confirmation.clear();refresh()

func reopen_workstation() -> void:
 return_to_computer=false;show()
 if access.device!="" and not access.valid(ship):close();return
 refresh()

func select(index_value:int) -> void:
 if index_value<0 or index_value>=items.size():return
 index=index_value;confirmation.clear();draw_selection()

func add_entry(name_value:String,measure:String,body:String,identity:="") -> void:
 items.append({"name":name_value,"measure":measure,"body":body,"id":identity})

func has_free_kit(key:String) -> bool:
 return workshop.units("upgrade",key)>0 and Ships.Fleet.account_kit(ship.store.parked,key)==""

func module_row(key:String) -> Dictionary:
 var part:Dictionary=YardParts.FITTINGS[key]
 var loaded:bool=key in ship.flight.avionics.installed
 var status:String="Installed" if loaded else ("Kit in inventory" if has_free_kit(key) else "%d cr"%part.cr)
 return {"id":key,"name":part.name,"body":part.effect,"measure":status,"symbol":part.icon}

func online() -> bool:
 return workshop.profile_id==ship.profile and workshop.supplies_supported and not ship.profile.is_empty() and workshop.inventory.has("supplies")

func refresh() -> void:
 if not visible or not is_node_ready() or splitter.visible or engineering.visible or dock_rig.visible:return
 if page in [BOARD,WAREHOUSE]:Quay.Reading.present(self)
 waybill.before_refresh()
 waybill.restore_buttons()
 if terminal>=0 and (terminal!=local_port() or (not ship.outside and ship.flight.remote_helm)):
  close();return
 receiver.ticket.reset()
 items.clear()
 exchange.reset_aux()
 var shopping:=page in [TAILOR,3]
 boutique.visible=shopping
 color=Color("102821cc") if shopping else Style.PAPER
 sheet.visible=page!=SERVICES and not shopping;portal.hide()
 if page==SERVICES:
  desk.chrome(false)
  portal.present(self,true,desk_key);return
 instrument=boutique if shopping else instruments_by_page.get(page)
 if terminal>=0 and page in [FLEET,MAINTENANCE,2]:instrument=public_yard
 if page==PASSAGE and field_only:instrument=field_trip
 if page in [SHARED_FREIGHT,YARD_SALES]:instrument=exchange
 if page==LOCAL:
  var directory:bool=(desk_key=="sky_index" and terminal==local_port() and ship.visit_berth()==ship.flight.research_berth) or (desk_key.begins_with("delegation/") and terminal==local_port() and ship.visit_berth()==ship.flight.council_berth)
  instrument=wayfinder if directory else exchange
 desk.chrome(page in [BOARD,LOUNGE,PASSAGE,RESEARCH,COMPANY,RECORD,THROUGH,LOGBOOK,TROPHIES,ATLAS_OFFICE] or instrument in [exchange,album,public_yard,wayfinder,interchange])
 for panel in stations:panel.visible=panel==instrument
 desk.visible=page==BOARD
 detail.scale=Vector2.ONE;detail.position=Vector2(580,203);detail.size=Vector2(625,365);title.show()
 collection.visible=page==1
 fittings.visible=page==2 and instrument!=public_yard
 parts_button.position=Vector2(550,608);parts_button.size=Vector2(310,49)
 scroll.visible=not collection.visible and not fittings.visible and not desk.visible and not instrument;details_frame.visible=scroll.visible;detail.visible=scroll.visible
 entries.columns=collection.COLUMNS if page==1 else (desk.COLUMNS if desk.visible else (2 if page==TAILOR else 1))
 action.position=Vector2(879,608);action.size=Vector2(357,49)
 scroll.position.y=173;scroll.size.y=438
 var a=ship.flight.avionics
 var inventory:Dictionary=workshop.inventory
 account.text=("%d Sparks"%inventory.sparks) if online() and inventory.has("sparks") else "Balance unavailable"
 if page not in [3,TAILOR]:account.text=wallet.caption()
 var warehouse:=page==WAREHOUSE
 var passage:=page==PASSAGE
 var map:=page==PORT_MAP
 var office_page:=page>=SHARED_FREIGHT and not page in TAB_PAGES and page!=DECK
 nameplate.text=TITLES_BY_PAGE[page] if page in TITLES_BY_PAGE else "Shared freight" if office_page else "Public passage" if passage else "Port directory" if map else "Freight dispatch" if warehouse else "Ship computer"
 if page==LOCAL and a.world.districts.has(local_port()):nameplate.text="Trade directory"
 if page==SIGNALS:nameplate.text=receiver.Siskin.t("Signals")
 var stamp:String={TROPHIES:"cup",MAINTENANCE:"tune",LETTERS:"chat",REPLY:"chat",COMPANY:"market",WORKS:"course",THROUGH:"chat",RECORD:"list",FLEET:"ship",WAREHOUSE:"cargo",PORT_MAP:"chart",PASSAGE:"user",SHARED_FREIGHT:"radio",BOARD:"list",LOGBOOK:"list",SIGNALS:"radio",LOUNGE:"user",LOCAL:"station",CONTACTS:"chat",RESEARCH:"scan"}.get(page,"terminal")
 Style.heading(nameplate,stamp,Style.AQUA,37)
 close_button.text="Back" if office_page or (warehouse and not warehouse_walk_in) else "Close"
 if page==SIGNALS:close_button.text=Services.t(close_button.text)
 account.visible=not warehouse and not map and not passage and not office_page;atlas_header.visible=warehouse or map or passage or office_page
 for tab in tabs:tab.visible=page in TAB_PAGES and terminal<0 and not portable and not access.local_only() and ship.flight.avionics.world.devices.online("computer")
 if access.device=="cargo":
  nameplate.text=preload("device_readout.gd").trd("Cargo hold")
  Style.heading(nameplate,"cargo",Style.AQUA,37)
  account.hide();atlas_header.show()
  close_button.text=preload("device_readout.gd").trd("Close")
  latest_label.text=preload("device_readout.gd").trd("Spatial compression online")
  atlas_count.text=ship.store.Fleet.MODELS[ship.store.model].title
 if page in [DECK,2] and terminal<0:
  nameplate.text="Deck equipment" if page==DECK else "Outfitting"
  close_button.text="Back" if return_page>=0 else "Close"
 if page in TAB_PAGES or page==DECK:
  if access.device!="cargo":
   nameplate.text=BridgeWords.t(nameplate.text)
   close_button.text=BridgeWords.t(close_button.text)
  for control in [nameplate,close_button,action,notice]:
   control.add_theme_font_override("font",BridgeWords.font())
 nameplate.visible=not desk.themed and instrument!=bridge
 if not desk.themed:close_button.position.y=30 if instrument==bridge else 23
 if instrument==bridge:account.hide()
 services_button.visible=terminal<0 and ship.outside and local_port()>=0 and page in [PORT_MAP,CONTACTS,LOCAL,LOUNGE,RESEARCH,WAREHOUSE,SHARED_FREIGHT,BOARD,PASSAGE]
 if terminal>=0 and page==2:
  nameplate.text="Outfitting";atlas_header.show();close_button.text="Back"
 if page in TITLES_BY_PAGE or (terminal>=0 and page==2):
  var port:=local_port()
  latest_label.text=a.CATALOG[port].name if port>=0 else a.SECTORS[a.sector]
  atlas_count.text=wallet.caption()
 match page:
  TROPHIES:gallery.populate()
  ATLAS_OFFICE:atlas_office.populate()
  MAINTENANCE:wallet.list_services()
  LETTERS:Mail.inbox(self)
  REPLY:Mail.read_letter(self)
  COMPANY:Business.populate(self)
  WORKS:TransitDesk.populate(self)
  THROUGH:PassageDesk.story(self,a.world)
  RECORD:PassageDesk.history(self,a.world)
  FLEET:Ships.list(self)
  TAILOR:tailor_stock()
  0:
   add_entry("Flight status",ship.flight.NAMES[ship.flight.berth] if ship.flight.mode==ship.flight.Mode.BERTH else a.SECTORS[a.sector],
    "Hull, shields and fuel", "flight-status")
   add_entry("Power distribution","","","engineering")
   add_entry("Outfitting","","","fit-kits")
   add_entry("Deck equipment","","","deck-equipment")
   for i in a.MODULES.size():
    add_entry(a.MODULES[i],"%d MW"%a.MODULE_MW[i] if a.enabled[i] else "Offline","","circuit-"+str(i))
    items.back().circuit=i
  DECK:
   deck_manifest(a.world)
  CLAN:
   add_entry("Clan Bazaar","Private space","Visit your clan’s space, create a clan or join with a code. Return here when you leave.","clan-course")
  BUSINESS:
   Business.entry(self)
   if items.is_empty():add_entry(Services.t("My business"),Business.t("Owner only"),Business.t("Go back to your own ship to run your workshop."),"company")
  REPORTS:
   add_entry("Captain’s log","Flight records","Review completed runs, payments, ship service and letters.","logbook")
   atlas_office.offer()
   var world=a.world
   var bulletin:String=ship.flight.traffic.bulletin()
   if bulletin!="":bulletin+="\n"
   var local_news:String=world.bulletin(a.sector)
   if local_news=="No recent arrivals.":local_news=TradePanel.caption(local_news)
   add_entry(TradePanel.caption("Regional dispatch"),TradePanel.Ports.name_of(a.SECTORS[a.sector]),bulletin+local_news,"dispatch")
   if shared_dispatch.port>0:
    add_entry(TradePanel.freight_text("Shared regional traffic"),TradePanel.Ports.name_of(a.SECTORS[a.sector]),shared_dispatch.bulletin(a.sector),"shared-dispatch")
   items.append(local_credit_report(world,freight_port()))
   items.append(fuel_report(world,freight_port()))
   ReedWindow.list(self,world,a.sector)
   if world.survey.active<0:
    for target:int in world.survey.BRIEFS:
     var office:int=world.survey.BRIEFS[target][0]
     if a.CATALOG[office].sector!=a.sector or office==freight_port() or not world.survey.funded(target):continue
     add_entry("Survey office",a.CATALOG[office].name,"Track the local research station.","office")
     items.back().merge({"symbol":"pin","contact":office,"cta":"Track survey office"})
     break
   if ship.flight.autopilot.active():
    var pilot=ship.flight.autopilot
    var hold_at:="The helm will hold above the arrival pad."
    if pilot.guiding:hold_at="Holding at the selected point on arrival."
    elif a.CATALOG[pilot.destination].has("drift"):hold_at="On arrival, stand and choose Spacewalk."
    add_entry("Autopilot",pilot.title(a),pilot.phase+" · "+hold_at,"passage-status")
  PASSAGE:
   if field_only:
    nameplate.text="Field expeditions";latest_label.text="Echo Orchard   ·   Field camp" if ship.visit_berth()==1 else "Lantern Biostation   ·   Field collection"
    atlas_count.text=wallet.caption();ticket_second=a.world.now
    add_expedition(a.world)
    field_trip.meals.append(self,a.world)
    if items.is_empty():
     expedition_row("No active expedition","Echo Orchard","Take Reed from Pier 03 to Lantern Biostation. Visit the field office there to join a team or fly a charter.","field-idle")
   else:
    add_public_passage(a.world);add_expedition(a.world);add_ship_recall()
    if ship.passage_site() in a.world.Line.PORTS:
     TransitDesk.offer(self)
     if items and items.back().id=="transit-open":
      for key in ["name","measure","body","cta"]:items.back()[key]=FerryJourney.t(items.back()[key])
    if ship.passage_site()==a.world.Ticket.ORCHARD and not ship.crew.bridge.guest:PassageDesk.offer(self,a.world)
  LOGBOOK:
   desk.logbook()
   Mail.entry(self)
  SIGNALS:desk.signals()
  BOARD,LOUNGE,LOCAL,RESEARCH,CONTACTS:
   var site:=local_port()
   if site<0:close();return
   var world=a.world
   match page:
    BOARD:desk.populate(site)
    LOUNGE:
     add_passenger_runs(world,world.Service.offer(world,site))
     if site in world.Line.PORTS and ship.outside:add_entry("Public departures",world.Line.network(site),"Travel by scheduled shuttle with your own ship parked here.","willow")
     PortWatch.rows(self)
    CONTACTS:
     desk.contact(self,site)
     Mail.inbox(self,true)
    RESEARCH:
     desk.research(site)
    LOCAL:
     if desk_key=="sky_index" and terminal==site and ship.visit_berth()==ship.flight.research_berth:
      ship.flight.research.directory(self,world,site)
     elif desk_key.begins_with("delegation/") and terminal==site and ship.visit_berth()==ship.flight.council_berth:
      ship.flight.council.directory(self,world,desk_key.get_slice("/",1).to_int())
     else:
      if not supply_desk.populate(self,world,site):
       local_information(a,world,site)
       Business.entry(self)
       Mail.entry(self,true)
       SupplyDesk.entry(self,world,site)
   if items.is_empty():add_entry("No open requests","Check back next watch","The local offices have no funded assignments right now.","empty")
  YARD_SALES:
   exchange.populate_sales()
  SHARED_FREIGHT:
   populate_shared_freight()
  PORT_MAP:
   if ship.echoes.on_crown():crown_entries()
   elif ship.island_trail():trail_entries(ship.island_trail())
   elif ship.lantern_port():port_entries(a)
   else:close();return
   add_ship_recall()
  WAREHOUSE:
   var site:=freight_port()
   if site<0:open_deck_station("freight-pallet");return
   items=warehouse_rows(a.world,site);warehouse_second=a.world.now
   latest_label.text=a.CATALOG[site].name;atlas_count.text=wallet.caption()
  1:
   cargo_filters.assign(["All"])
   var pallet:=freight.manifest()
   cargo_pallet=pallet
   if not a.world.devices.online():
    cargo_filter="All"
    add_cargo("Cargo offline","Compression module required","Go to Cargo Hold on the lower deck. Install the module from your inventory.","Equipment","offline-hold")
   else:
    if pallet.get("stage")==2:
     add_cargo(pallet.cargo,"Sealed   × %d"%pallet.units,
      "%s → %s   ·   %d credits on delivery"%[a.CATALOG[pallet.source].name,a.CATALOG[pallet.dest].name,pallet.fee],
      "Contracts","sealed-freight")
     items.back().pallet=pallet
    var book=a.world.orbital
    if book.collected()>0 and book.job.family=="mining":
     var ore:Dictionary=book.job
     add_cargo(OreWords.mineral(ore),OreWords.t("Sealed · %d/%d")%[book.collected(),ore.units],
      OreWords.cargo(ore),"Contracts","orbit-case")
    elif book.collected()>0 and book.job.family in ["assay","recorder"]:
     var job:Dictionary=book.job
     var consignment:String=job.steps[0].label if job.family=="assay" else "Flight log"
     if job.has("message"):consignment=preload("signal_tales/words.gd").title(job.title)
     add_cargo(consignment,"Sealed   ·   %d / %d"%[book.collected(),job.steps.size()],
      "Assignment cargo from %s. Delivered automatically at %s."%[a.CATALOG[job.target].name,a.CATALOG[job.port].name],"Contracts","orbit-case")
    ship.store.locker.reconcile(ship)
    for row in ship.store.locker.stacks(ship):
     var sku:String=row.sku
     if row.kind=="salvage":
      var data:Array=ship.store.drift.GOODS[sku]
      add_cargo(data[0],"In hold   × %d"%row.units,DeckText.t(data[3]),"Space salvage","drift-"+sku)
      items.back().salvage=sku
      continue
     if row.kind=="sample":
      add_cargo(DeckText.L.t(sku.capitalize(),"goods"),"On ship   × %d"%row.units,Catalogue.use_note(sku),"Samples",sku)
      items.back().pending_sample=true
      continue
     if row.kind in ["bloom","meal"]:
      if row.kind=="bloom":
       var bloom=ship.region_session.garden
       var carry_note:=DeckText.L.t("Take some with you.","field-tools")+" "+DeckText.L.t(ship.finds.RESERVE_NOTES[int(sku)],"field-tools")
       add_cargo(DeckText.L.t(bloom.NAMES[int(sku)],"goods"),"Stored   × %d"%row.units,carry_note,"Field harvest","crown-"+sku)
      else:add_cargo(DeckText.L.t(row.label,"goods"),"Stored   × %d"%row.units,DeckText.t("Pack a portion for a bite on the trail."),"Meals","dish-"+sku)
      items.back().locker=[row.kind,sku]
      continue
     if row.kind=="hunt":
      add_cargo(DeckText.L.t("Reedhare hide & steak","field-tools"),"On ship   × %d"%row.units,DeckText.L.t("Saved aboard until inventory sync.","field-tools"),"Field harvest",sku)
      continue
     var sku_name:String=str(row.sku).capitalize()
     if row.kind=="garment":sku_name=DeckText.L.t(garment_name(row.sku),"field-tools")
     if row.kind in ["botanical","ore"]:sku_name=DeckText.L.t(sku_name,"goods")
     if row.kind=="ingredient":sku_name=DeckText.L.t(sku_name,"activities-paper")
     var group:String={"garment":"Clothing","material":"Cartridges","pigment":"Colours","blueprint":"Blueprints","ore":"Samples","botanical":"Samples","upgrade":"Equipment","fish":"Fish"}.get(row.kind,"Other")
     if row.kind=="pigment":sku_name=ship.fabricator.cartridge_title(str(inventory.get("colors",{}).get(row.sku,{}).get("name",sku_name)),true)
     if row.kind=="material":
      if row.sku==ship.hare.HIDE:group="Field harvest"
      sku_name=ship.fabricator.cartridge_title(row.sku)
     if row.kind=="ingredient":group="Ingredients"
     if row.kind=="blueprint":sku_name=ship.fabricator.plan_title(row.sku)
     var note:=Catalogue.cargo_note(group,row.sku)
     if row.kind=="ingredient" and ship.menu.pockets.INGREDIENT_NOTES.has(sku):note=DeckText.L.t(ship.menu.pockets.INGREDIENT_NOTES[sku],"field-meals")
     if row.kind=="material" and sku==ship.hare.HIDE:note=DeckText.L.t("The fabricator pairs hide with steel for guild shoes.","field-tools")
     add_cargo(sku_name,"Stored   × %d"%row.units,note if note!="" else "Available on board.",group,row.sku)
     if row.kind!="upgrade":items.back().locker=[row.kind,row.sku]
    if cargo_filter not in cargo_filters:cargo_filter="All"
    if cargo_filter!="All":items.assign(items.filter(func(row):return row.group==cargo_filter))
    if items.is_empty():add_entry("Cargo hold","Empty","Start → Inventory → Select an item → Move to cargo","empty-hold")
  2:
   for key in KITS:items.append(module_row(key))
  3:
   for i in OFFERS.size():
    var offer:Dictionary=inventory.get("supplies",{}).get(OFFERS[i],{})
    var plan:String=PLAN_STYLE[OFFERS[i]]
    var owned:int=workshop.units("blueprint",plan)
    var summary:="Owned blueprint" if owned and online() else ("%d Sparks"%offer.price if online() and offer.has("price") else "Price unavailable")
    add_entry(offer.get("title",TITLES[i]),summary,"Refinery batch shell" if i==0 else "Reusable set · four individual pieces",OFFERS[i])
    items.back().offer={"kind":"blueprint","sku":plan,"title":items.back().name,"price":int(offer.get("price",0)),"owned":owned>0,"id":OFFERS[i]}
 freight.show_result()
 for child in entries.get_children():entries.remove_child(child);child.queue_free()
 index=clampi(index,0,maxi(0,items.size()-1))
 if desk.themed and page!=PORT_MAP:
  if terminal>=0 or return_page>=0 or (not service_parents.is_empty() and service_parents.back().child==page):close_button.text="Back"
  account.hide()
  close_button.text=Services.t(close_button.text)
  services_button.text=Services.t("Local services")
  desk.fit_label(close_button,18)
  desk.fit_label(services_button,18)
 elif services_button.text!="Local services":services_button.text="Local services"
 if desk.visible or instrument:atlas_header.hide()
 if collection.visible or fittings.visible or desk.visible or instrument:
  draw_selection();return
 for i in items.size():
  var row:=items[i]
  var b:=button(row.name,select.bind(i));b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  b.custom_minimum_size=Vector2(213 if entries.columns==2 else 0,70 if entries.columns==2 else 52)
  if entries.columns==2 and not str(row.id).is_empty():item_card(b,row)
  elif entries.columns==1:
   b.alignment=HORIZONTAL_ALIGNMENT_LEFT
   if row.has("symbol"):Style.button(b,row.symbol)
  entries.add_child(b)
 draw_selection()

var receipts_expanded:=false
var _shown_account_receipts:Array=[]
const FREIGHT_ACTIONS:={"reserve":"Reserve consignment","load":"Load freight","deliver":"Unload freight",
 "collection":"Request collection","carrier-route":"Track carrier","release":"Release reservation","pickup-route":"Track pickup","delivery-route":"Track destination"}

var credit_second:=-1
var credit_reading:Dictionary={}
func local_credit_report(world,_site:int) -> Dictionary:
 credit_second=world.now
 credit_reading=wallet.readout()
 var lines:=PackedStringArray([credit_reading.detail])
 if credit_reading.state=="confirmed" and ship.flight.market and credit_reading.eligible!=null:
  lines.append(wallet.account_text("Bazaar Island · %d cr for exchange")%credit_reading.eligible)
 var measure:String=credit_reading.caption
 if credit_reading.state=="offline":measure=wallet.account_text("%d cr")%credit_reading.aboard
 return {"name":wallet.account_text("Captain’s wallet"),"measure":measure,"body":"\n".join(lines),"id":"local-credits"}

# The bridge draws account even when the Label itself is hidden. The counter
# draws atlas_count and can show the wallet tile beside another selected card.
func _update_credit_readout(world) -> void:
 var reading:=wallet.readout()
 var header:Label=account if instrument==bridge else atlas_count
 if header.text!=reading.caption:
  header.text=reading.caption
  instrument.queue_redraw()
 if page not in [REPORTS,LOCAL] or (credit_second==world.now and credit_reading==reading):return
 var slot:=items.find_custom(func(row):return row.id=="local-credits")
 if slot<0:
  credit_second=world.now;credit_reading=reading
  return
 items[slot]=local_credit_report(world,local_port() if page==LOCAL else freight_port())
 if slot==index:
  figures.text=items[slot].measure;description.text=items[slot].body
 instrument.queue_redraw()

var fuel_second:=-1
func fuel_report(world,site:int) -> Dictionary:
 fuel_second=world.now
 return preload("trade_office/stock.gd").report(world,ship.flight.avionics.sector,site)

var service_second:=-1
# The directory translates only its shift preview. Other consumers keep
# the existing report text and all underlying production data.
func service_report(world,site:int,caption:Callable=Callable()) -> Dictionary:
 service_second=world.now
 var preview:=caption.is_valid()
 if not caption.is_valid():caption=func(value:String)->String:return value
 var port:Dictionary=world.ports[str(site)]
 var recipe:Dictionary=world.port_service(site)
 var production:=preload("trade_office/output_card.gd").read(world,site,recipe)
 var shift:Dictionary=production.local_shift
 var state:String=caption.call("Waiting for supplies")
 if shift.remaining>0:
  # Translate before formatting. The left-hand list only matches whole captions.
  var activity:String=caption.call(recipe.activity) if preview else TradePanel.Words.t(recipe.activity,"station")
  if shift.assembly:activity=TradePanel.Words.t("Assembly","working-shift")
  elif recipe.activity=="Testing stay cables":activity=TradePanel.Words.t(recipe.activity,"working-shift")
  var timer:String=caption.call("%s · %d s left") if preview else TradePanel.Words.t("%s · %d s left","station")
  state=timer%[activity,shift.remaining]
 elif shift.melt>=0:
  var foundry:String=caption.call("Foundry · %s") if preview else TradePanel.Words.t("Foundry · %s","station")
  state=foundry%preload("trade_office/output_card.gd").mould(shift.melt)
 elif shift.slots==0:state=caption.call("Output storage full")
 elif shift.ready:state=caption.call("Ready for the next shift")
 var lines:=PackedStringArray()
 var team:Dictionary=world.duty.get(str(site),{})
 if not team.is_empty():
  lines.append(caption.call("%d crew on shift · %d min left · new batches take %d s")%[team.seats,ceili((team.until-world.now)/60.0),production.cycle])
 elif shift.boost=="linden":
  var worker:Dictionary=world.transit.present(site)
  lines.append(caption.call("Linden shift · %s · %d s per batch")%[world.R.CONTACTS[worker.home].name,production.cycle])
 elif not shift.staff.is_empty():lines.append(shift.staff)
 elif _awaiting_pickup(world,site):
  shift.staff=world.Service.Lines.t("Relief crew awaiting boarding")
  lines.append(shift.staff)
 elif world.Service.shift_en_route(world,site):
  shift.staff=TradePanel.Words.t("Relief crew aboard · awaiting arrival","station")
  lines.append(caption.call("Relief crew aboard · awaiting arrival"))
 elif world.fare_offers.values().any(func(hold):return hold.dest==site):
  shift.staff=TradePanel.Words.t("Relief flight posted","station")
  lines.append(caption.call("Relief flight posted"))
 else:lines.append(workload_note(world,site,caption))
 var incoming:Dictionary=world.jobs.get(str(site),{})
 for part:Dictionary in production.inputs:
  var line:="%s: %d on hand · %d per batch"%[str(part.good).capitalize(),part.stock,part.required]
  if part.reserved:line+=" · %d free"%part.free
  if part.requested:line+=" · %d requested"%part.requested
  if part.pickup:line+=" · %d awaiting pickup"%part.pickup
  if part.transit:line+=" · %d in transit"%part.transit
  if part.delayed:line+=" · %d delayed"%part.delayed
  lines.append(line)
 lines.append("%s: %d stored · %d reserved"%[recipe.product,production.stock,production.reserved])
 lines.append("%d per batch · %d batches completed"%[recipe["yield"],port.batches])
 var row:={"name":recipe.title,"measure":state,"body":"\n".join(lines),"id":"yard-production" if world.is_yard(site) else "port-service"}
 var note:String=lines[0]+"   ·   %d reserved   ·   %d batches completed"%[production.reserved,port.batches]
 if recipe.inputs.has(incoming.get("good",-1)):
  var status:String={"open":"requested","claimed":"awaiting pickup","aboard":"in transit"}.get(incoming.phase,"")
  if incoming.phase=="aboard" and world.ships.get(str(incoming.owner),{}).get("phase")=="distress":status="delayed"
  note+="   ·   %d %s %s"%[incoming.units,world.GOODS[incoming.good],status]
 production.note=note
 row.production=production
 if recipe.inputs.has(incoming.get("good",-1)) and (incoming.owner==world.CAPTAIN or (incoming.phase=="open" and world.cargo_contract()=="")):
  row.work_order=world.Board.freight_id(incoming)
 return row

func workload_note(world,site:int,caption:Callable=Callable()) -> String:
 if not caption.is_valid():caption=func(value:String)->String:return value
 var recipe:Dictionary=world.port_service(site)
 var port:Dictionary=world.ports[str(site)]
 var slots:int=world.Yard.output_slots(port,world.MAX_STOCK,recipe)
 # Match the next ordinary draws. A running batch already owns its materials.
 var free:Array=port.stock.duplicate()
 for good:int in recipe.inputs:free[good]-=world.reserved_exports(site,good)
 var batches:int=world.Yard.queued_batches(port.merged({"stock":free},true),world.MAX_STOCK,recipe)
 if batches>=world.Yard.RELIEF_BATCHES:return caption.call("Relief crew needed · %d batches ready")%batches
 if slots<world.Yard.RELIEF_BATCHES:return caption.call("Relief on hold · output needs collecting")
 var missing:=PackedStringArray()
 for good:int in recipe.inputs:
  var shortfall:int=world.Yard.RELIEF_BATCHES*recipe.inputs[good]-free[good]
  if shortfall>0:missing.append(caption.call("%d %s")%[shortfall,caption.call(world.GOODS[good])])
 return caption.call("Relief needs %s")%", ".join(missing)

func use_shared_freight() -> bool:
 return (shared_dispatch.port>0 or captain_freight.account_enabled()) and ship.flight.avionics.world.cargo_contract()==""

var focus_production:=false
func open_shared_freight(walk_in:=false,production:=false,manifest:=false) -> void:
 manifest_only=manifest
 focus_production=production
 warehouse_walk_in=walk_in
 captain_freight.next_poll=0
 captain_freight.poll(ship.profile,shared_dispatch.port,freight_port())
 open(SHARED_FREIGHT,0)
 select_requested_production()

func open_warehouse(walk_in:bool) -> void:
 if use_shared_freight():open_shared_freight(walk_in);return
 if freight_port()<0:return
 warehouse_walk_in=walk_in
 open(WAREHOUSE,0)

func local_information(a,world,site:int) -> void:
 var counter:bool=site==BreadDesk.SITE and BreadDesk.entry(self,world)
 if counter:freight_directory(a,site)
 var sector:int=a.CATALOG[site].sector
 if world.districts.has(site):district_directory(world,site)
 var news_text:String=world.bulletin(sector)
 # Live ship reports keep their wording. Translate the empty state at the counter.
 if news_text=="No recent arrivals.":news_text=TradePanel.caption(news_text)
 add_entry(TradePanel.caption("Regional dispatch"),PortNews.place(a.SECTORS[sector]),news_text,"dispatch")
 items.append(local_credit_report(world,site))
 if not visiting():items.append(fuel_report(world,site))
 ReedWindow.list(self,world,sector)
 if not world.port_service(site).is_empty():
  if use_shared_freight() and not visiting():add_entry(world.port_service(site).title,"Station warehouse","Check production inputs and finished stock.","industry-board")
  else:items.append(service_report(world,site))
 if world.is_yard(site) and not visiting() and not ship.crew.bridge.guest:
  RefitDesk.entry(self,world,site)
  add_entry("Salvage foundry","Hull scrap","", "foundry")
  items.back().symbol="ore"
 if visiting():items.append(warehouse_rows(world,site)[0])
 elif not counter:freight_directory(a,site)

func freight_directory(a,site:int) -> void:
 add_entry("Freight dispatch",a.CATALOG[site].name,"Warehouse stock, buyers, carriers and signed deliveries.","warehouse")


func district_directory(world,site:int) -> void:
 var profile:Dictionary=world.districts[site]
 var life=world.life
 var town=life.town(site)
 var shared:=use_shared_freight()
 var stores:Dictionary=world.ports[str(site)]
 var idle:bool=world.Life.awaiting_collection(profile,stores.stock,world.MAX_STOCK)
 var summary:=PortNews.t("%d residents · %s")%[profile.people,PortNews.place(world.R.NAMES[world.R.CONTACTS[site].sector])]
 summary+="\n"+PortNews.t("Ships out · %s")%PortNews.product(profile.product)
 summary+="\n"+PortNews.t("Brings in · %s")%PortNews.L.t(profile.imports,"station")
 if not shared:
  var free:int=stores.stock[profile.need]-world.reserved_exports(site,profile.need)
  summary+="\n"+PortNews.t("For export · %d / Free for work · %d")%[world.exportable(site,profile.output),free]
  if idle:summary+="\n"+PortNews.t("Waiting for pickup. Upkeep every 3 min.")
  elif free<world.League.shift_cost(profile):summary+="\n"+PortNews.t("Supplies are low. We’re turning out less.")
  else:summary+="\n"+PortNews.t("Normal output · %d every %d s")%[profile.units,profile.period]
 if site==world.R.BAZAAR_CONTACT:summary+="\n"+PortNews.t("A  Captain    B  Freight    C  Shuttle")
 add_entry(profile.title,PortNews.t("%s · Confederation")%PortNews.L.t(profile.tier,"station"),summary,"district" if visiting() else "warehouse")
 items.back().district_home=true
 var ecology:=PortNews.t("Habitat · %d%%")%town.habitat
 if site==1 or profile.id=="lodge":ecology+="   ·   "+PortNews.t("Herd · %d / 12")%town.herd
 var effect:="Short shifts" if town.comfort<35 or town.habitat<45 else "Regular shifts"
 if idle:effect="Waiting for pickup"
 var detail:String=PortNews.t("Local campaign · %s")%PortNews.t(effect)+"\n"+ecology+"\n"+(PortNews.t("Bring us supplies · %s")%PortNews.L.t(profile.imports,"station") if town.comfort<55 else PortNews.t("We have the essentials."))
 if site in world.Line.PORTS and (world.corridor!="" or site in world.Line.ROUTES[world.Line.ALDER]):
  var counts:Dictionary=world.transit.totals.get(str(site),{})
  detail+="\n"+PortNews.t("Ferries · %d crates in / %d paid shifts")%[counts.get("crates",0),counts.get("shifts",0)]
 if world.cooperative:detail+="\n"+PortNews.t("Clan deliveries · %d units")%life.shipments
 add_entry("Community",PortNews.t("Wellbeing · %d%%")%town.comfort,detail,"community")
 if life.PRODUCE.has(profile.id):
  var food=life.PRODUCE[profile.id]
  var fresh:=PortNews.L.t({"milk":"Fresh milk","greens":"Fresh greens","fillet":"Fresh fillet"}[food],"goods")
  add_entry(PortNews.t("For the galley"),PortNews.t("%s · %d / 8 aboard")%[fresh,life.pantry.get(food,0)],PortNews.t("Take one spare portion aboard. We set aside the locals’ share and fill freight orders first."),"basket")
 for link:Dictionary in world.trade_links(site):
  link.measure=PortNews.product(link.measure)
  var line:String=link.body
  if world.districts.has(link.peer):line=PortNews.L.t(world.districts[link.peer].tier,"station")+"\n"+line
  if not shared and not visiting():
   var job:Dictionary=world.jobs.get(str(link.peer),{})
   if job.get("phase")=="open" and job.source==site and world.cargo_contract()=="":
    var offer:Dictionary=world.captain_quote(job,site)
    if offer.funded:
     line+="\n"+PortNews.t("Freight board · %d units / %d cr")%[job.units,preload("haul/proceeds.gd").quote(self,freight.local(job))]
  link.body=line+"\n"+world.R.range_text(world.distance_between(site,link.peer))+"  ·  "+TradePanel.caption("%s cruise")%world.R.cruise_time(world.distance_between(site,link.peer))
  if visiting():link.id="district"
  items.append(link)

func warehouse_rows(world,site:int) -> Array[Dictionary]:
 var good:int=world.PORTS[site][0]
 var port:Dictionary=world.ports[str(site)]
 var reserved:int=world.reserved_exports(site,good)
 var stock:int=port.stock[good]
 var recipe:Dictionary=world.port_service(site)
 var product:String=recipe.get("product",world.product_name(site,good))
 var outgoing:=0;var incoming:=0
 for job:Dictionary in world.jobs.values():
  if job.source==site:outgoing+=1
  if job.dest==site:incoming+=1
 var summary:="%s   ·   %d available   ·   %d allocated"%[product,stock-reserved,reserved]
 if not recipe.is_empty() and not world.Yard.has_space(port.stock,world.MAX_STOCK,recipe):
  summary+="\nProduction paused until a shipment frees storage."
 summary+="\n%d outbound orders"%outgoing if outgoing else "\nNo outbound orders. Buyers post when they need supplies."
 var rows:Array[Dictionary]=[{"id":"stock","name":"Warehouse stock","measure":"%d incoming   ·   %d outgoing"%[incoming,outgoing],"body":summary}]
 var mine:String=world.cargo_contract()
 for key:String in world.jobs:
  var job:Dictionary=world.jobs[key]
  if site not in [job.source,job.dest]:continue
  var outbound:bool=site==job.source
  var peer:String=world.R.CONTACTS[job.dest if outbound else job.source].name
  var carrier:String="Awaiting a carrier" if job.owner==-1 else ("Your ship" if job.owner==world.CAPTAIN else world.R.CONTACTS[job.owner].name)
  var status:String={"open":"Available","claimed":"Awaiting pickup","aboard":"In transit"}[job.phase]
  var can_offer:bool=job.phase=="open" and mine=="" and world.captain_quote(job,site).funded
  var amount:int=world.captain_quote(job,site).fee if can_offer else world.captain_fee(job)
  var terms:="%s  × %d\nCarrier: %s\nGoods: %d cr   ·   Transport: %d cr"%[world.product_name(job.source,job.good),job.units,carrier,job.goods_value,amount]
  var row:={"id":"shipment-"+key,"key":key,"lot":world.Board.freight_id(job),"name":("To " if outbound else "From ")+peer,"measure":status,"body":terms}
  row.freight_preview={"source":job.source,"dest":job.dest,"kind":job.good,"units":job.units,
   "fee":amount,"cargo":world.product_name(job.source,job.good),"carrier":carrier,"goods":job.goods_value}
  if job.owner==world.CAPTAIN or can_offer:row.shipment=freight.local(job)
  if job.owner==world.CAPTAIN:
   if job.phase=="aboard":row.operation="delivery-route" if outbound else "deliver"
   else:row.operation="load" if outbound else "pickup-route"
  elif job.owner>=0:
   row.operation="carrier-route";row.carrier=job.owner
  elif can_offer:row.operation="load" if outbound else "reserve"
  elif mine=="":row.body+="\n"+Quay.t(self,"Buyer short of funds")
  else:row.body+="\nYou already have a freight order."
  if outbound and job.phase=="open":
   if row.has("operation"):row.call_hauler=true
   else:row.operation="collection"
  rows.append(row)
 for i in range(world.freight_receipts.size()-1,-1,-1):
  var receipt:Dictionary=world.freight_receipts[i]
  if site not in [receipt.source,receipt.dest]:continue
  var sent:bool=site==receipt.source
  var peer:String=world.R.CONTACTS[receipt.dest if sent else receipt.source].name
  var carrier:String="Your ship" if receipt.carrier==world.CAPTAIN else world.R.CONTACTS[receipt.carrier].name
  rows.append({"id":"signed-%d-%d-%d"%[receipt.at,receipt.source,receipt.dest],"name":("Sent to " if sent else "Received from ")+peer,
   "measure":"Delivery signed","body":"%s  × %d\nDelivered by %s"%[world.product_name(receipt.source,receipt.good),receipt.units,carrier]})
  rows.back().freight_preview={"carrier":carrier,"source":receipt.source,"dest":receipt.dest,"kind":receipt.good,"units":receipt.units,"cargo":world.product_name(receipt.source,receipt.good)}
 return rows

func add_freight_orders(world) -> void:
 if use_shared_freight():return
 var port:=local_port() if page==BOARD else freight_port()
 var mine:String=world.cargo_contract()
 # List ready-to-load offers ahead of requests to collect freight elsewhere.
 for origin_page in [true,false]:
  for key:String in world.jobs:
   var job:Dictionary=world.jobs[key]
   if (job.source==port)!=origin_page:continue
   if key!=mine and (mine!="" or job.phase!="open" or port not in [job.source,job.dest]):continue
   var action_id:String
   var status:String
   match job.phase:
    "open":
     status="Freight";action_id="load" if origin_page else "reserve"
    "claimed":
     status="Reserved";action_id="load" if origin_page else "pickup-route"
    "aboard":
     status="Cargo aboard";action_id="deliver" if port==job.dest else "delivery-route"
   var route:String=world.R.CONTACTS[job.source].name+" → "+world.R.CONTACTS[job.dest].name
   var id:String=world.Board.freight_id(job)
   var cargo:String=world.product_name(job.source,job.good)
   if job.phase=="open" and not world.captain_quote(job,port).funded:continue
   var shipment:=freight.local(job)
   var task:String=brief.task({"shipment":shipment}) if shipment.stage==0 else freight.next_step(shipment)
   add_entry(status+" · "+cargo,route,task+"\n"+freight.captain_cash(shipment),"freight-"+key)
   items.back().merge({"key":key,"lot":id,"operation":action_id,"shipment":shipment,"symbol":"cargo"})
   if job.phase=="open":
    items.back().name=("To  "+world.R.CONTACTS[job.dest].name) if origin_page else ("From  "+world.R.CONTACTS[job.source].name)

func add_delivery_log(world) -> void:
 # The district returns its last signed deliveries, newest first.
 # Never insert them in the local ledger or count them towards a loan.
 _shown_account_receipts=captain_freight.logbook.pages(captain_freight)
 var records:Array=_shown_account_receipts.duplicate()
 records.reverse()
 records=world.deliveries+records
 if records.is_empty():return
 add_entry(Services.t("Delivery log"),Services.t("Receipts · %d")%records.size(),Services.t("Completed freight and passenger transfers."),"delivery-log")
 # Only the archive's rendered amounts use the deposit. Signed rows stay intact.
 var display:Array=records.map(func(r):return freight.Sheet.display_row(r))
 items.back().records=display
 if not receipts_expanded:return
 for i in range(records.size()-1,-1,-1):
  var r:Dictionary=records[i]
  var route:String=Quay.place(self,int(r.source))+" → "+Quay.place(self,int(r.dest))
  var passenger:bool=r.family=="passengers"
  var result:String=r.outcome
  if r.has("paid"):result=freight.Sheet.result(r.paid,r.get("statement",{}))
  var body:=freight.Sheet.entry(r)
  if body=="":body="%d %s · %s"%[r.units,"passengers" if passenger else desk.t("unit" if r.units==1 else "units"),result]
  var title:String="Passengers" if passenger else desk.t("Freight")
  if r.get("shared",false):
   title=freight.Sheet.L.t("Online","online")
   var goods:String=ship.training.trip.payday.cargo_label(r)
   body=goods if r.get("statement",{}).is_empty() else goods+"\n"+body
  add_entry(title,route,body,"receipt-"+r.id)
  items.back().receipt=display[i]
  if r.family=="freight" and r.has("paid") and r.get("statement",{}).has_all(["meter","rate","net","cost"]) and r.statement.rate>0:
   items.back().haul_record=r

var field_only:=false
var departure_minute:=-1
var departure_second:=-1

# The simulation can advance more than once between two frames on a handheld.
# Revoke a stale physical panel before the next step, even without user input.
func _physics_process(_delta:float) -> void:
 if visible and access.device!="" and not access.valid(ship):close()

func update_dispatch() -> void:
 if splitter.visible:return
 if terminal>=0 and (terminal!=local_port() or (not ship.outside and ship.flight.remote_helm)):close();return
 if dock_rig.visible:dock_rig.watch();return
 if page==SERVICES:
  if portal.visitor!=visiting():refresh()
  return
 if engineering.visible or items.is_empty():return
 var world=ship.flight.avionics.world
 if instrument and (instrument==bridge or page in [LOCAL,MAINTENANCE]):_update_credit_readout(world)
 if instrument==bridge:bridge.tick(world.now)
 if page==COMPANY and world.now!=ticket_second:
  ticket_second=world.now
  if papers.visible:papers.check_terms();return
  if index>=0 and index<items.size() and Business.reading(items[index]):return
  var b:Dictionary=world.company.book
  var active:bool=not world.workshop.book.get("flight",{}).is_empty()
  if active or items[0].id==Business.Outside.FLIGHT or items[0].id.begins_with(Business.Outside.Shop.BACK+"/"):
   business.refresh_selection()
   return
  if b.is_empty() and not items[0].has("outside_work"):return
  if items[0].id in ["packing","flight","stop"] or world.now%10==0:
   business.refresh_selection()
  return
 if page==WORKS and world.now!=ticket_second:
  ticket_second=world.now
  if items[index].has("traffic"):
   TransitDesk.live(self,items[index].traffic);interchange.queue_redraw()
  return
 if page==THROUGH and world.now!=ticket_second:
  ticket_second=world.now
  PassageDesk.live(self,world)
  return
 if page==SIGNALS:
  if world.now==ticket_second:return
  ticket_second=world.now
  if receiver.needs_refresh(world):
   var seen:=items[index]
   var destination_selected:bool=receiver.track_point
   refresh()
   var slot:=items.find_custom(func(item):return item.id==seen.id and item.get("id_check")==seen.get("id_check"))
   if slot>=0:
    select(slot)
    if receiver.can_choose() and items[slot].source==seen.get("source") and items[slot].waypoint==seen.get("waypoint"):
     receiver.choose_target(destination_selected)
  return
 if page==LOGBOOK and items[index].has("trip") and departure_minute!=floori(world.now/60.):
  var selection:String=items[index].id
  refresh()
  var found:=items.find_custom(func(r):return r.id==selection)
  if found>=0:select(found)
  return
 if page==BOARD:
  if shared_dispatch.port>0:captain_freight.poll(ship.profile,shared_dispatch.port,freight_port())
  # Keep the open orbital card and its terms until the reader leaves it.
  if items[index].id=="orbit-job" and not items[index].active:return
  if order_watch!=int(world.now/world.Orders.SHIFT):
   var shown:Dictionary=items[index]
   confirmation.clear();refresh()
   if page==BOARD and not items.is_empty():
    var slot:=items.find_custom(func(card):return card.id==shown.id and card.get("lot")==shown.get("lot") and card.get("shipment",{}).get("id")==shown.get("shipment",{}).get("id"))
    if slot>=0:select(slot)
  return
 if page==SHARED_FREIGHT:
  captain_freight.poll(ship.profile,shared_dispatch.port,freight_port());return
 if items[index].id=="recall" and not ship.store.recall.is_empty():
  figures.text="%d s to landing"%maxi(0,int(ship.store.recall.due)-world.now)
 if page==PASSAGE:
  if ticket_second!=world.now:
   var chosen:String=items[index].id;var message:=notice.text
   refresh()
   var found:=items.find_custom(func(r):return r.id==chosen)
   if found>=0:select(found)
   notice.text=message
  return
 if page==WAREHOUSE:
  if warehouse_second==world.now:return
  warehouse_second=world.now
  var site:=freight_port()
  if site<0:open_deck_station("freight-pallet");return
  if warehouse_rows(world,site)!=items:
   var selected:String=items[index].id
   refresh()
   var next:=items.find_custom(func(row):return row.id==selected)
   select(maxi(0,next))
  return
 if items[index].id==ReedWindow.ID:
  if items[index].second!=world.now:
   if not ReedWindow.visible_to(self,world):refresh();return
   items[index]=ReedWindow.entry(world.now)
   description.text=items[index].body
   if instrument:instrument.queue_redraw()
  return
 if page not in [0,REPORTS,DECK,LOCAL,LOUNGE] or visiting():return
 if items[index].id=="shared-dispatch":
  shared_dispatch.poll()
  description.text=shared_dispatch.bulletin(ship.flight.avionics.sector)
  action.visible=shared_dispatch.page_count>1;action.disabled=false;action.text=BridgeWords.t("Next page")
  return
 if page==LOCAL and instrument==exchange and items[index].has("peer"):
  exchange.update_link(items[index]);return
 if items[index].id==RefitDesk.ID and service_second!=world.now:
  if papers.visible:papers.check_terms()
  else:draw_selection()
  return
 if items[index].id=="foundry" and service_second!=world.now:
  draw_selection();return
 if items[index].id=="fuel-supply" and fuel_second!=world.now:
  items[index]=fuel_report(world,freight_port())
  figures.text=items[index].measure;description.text=items[index].body
  if instrument:instrument.queue_redraw()
 if items[index].id in ["yard-production","port-service"] and service_second!=world.now:
  var site:=freight_port()
  if site<0 or world.port_service(site).is_empty():refresh();return
  items[index]=service_report(world,site)
  figures.text=items[index].measure;description.text=items[index].body
  service_action_button(items[index])
  if instrument==exchange:exchange.present()
 if not items[index].id.begins_with("passenger-"):return
 var minute:=floori(ship.flight.avionics.world.now/60.0)
 if minute!=departure_minute:
  var pending:String=items[index].id
  refresh()
  var keep:=items.find_custom(func(r):return r.id==pending)
  if keep>=0:select(keep)
  return
 if items[index].id=="passenger-wait" and departure_second!=world.now:
  departure_second=world.now
  var port:=freight_port()
  if not world.Service.offer(world,port).is_empty():
   refresh()
  else:
   var wait:=departure_wait(world,port)
   items[index].measure=wait.measure;items[index].body=wait.body
   figures.text=wait.measure;description.text=wait.body
   if page==LOUNGE:
    world.Service.Lines.wait_button(self,items[index])
    lounge.queue_redraw()

func service_action_button(row:Dictionary) -> void:
 action.visible=row.has("work_order") and not visiting();action.disabled=not action.visible
 if action.visible:action.text="View supply order"

func add_passenger_runs(world,run:Dictionary) -> void:
 var port:=freight_port()
 departure_minute=floori(world.now/60.0)
 if not run.is_empty():
  var free:int=world.seat_limit-world.passengers()
  var detail:="%d cabin seats available. Allow %d min from boarding to docking."%[free,ceili(run.duration/60.0)]
  var public_run:Dictionary=world.Service.regular_crossing(world,run)
  if not public_run.is_empty():detail+="\nWillow has %d free crew seats. The group needs %d together."%[world.Line.CAPACITY-1-public_run.riders,run.seats]
  detail+="\nPaid by %s on arrival."%world.R.CONTACTS[int(run.dest)].name
  if run.get("shift",false):
   var recipe:Dictionary=world.port_service(run.dest)
   var batches:int=world.Yard.queued_batches(world.ports[str(int(run.dest))],world.MAX_STOCK,recipe)
   detail+="\n10 min relief shift · %s · %d batches ready now."%[recipe.title,batches]
  add_entry("Passengers to "+world.R.CONTACTS[run.dest].name,"%s · %d seats · %d cr"%[run.title,run.seats,run.fare],detail,"passenger-board")
  items.back().advert=run.id;items.back().seats=run.seats;items.back().trip=run
 elif page==LOUNGE and world.Service.station(port) and not world.Service.signed_at(world,port):
  var wait:=departure_wait(world,port)
  add_entry("Passenger departures",wait.measure,wait.body,"passenger-wait")
 if page==LOUNGE:world.Service.Lines.rows(self,world,port,run)
 for id:String in world.guest_parties:
  var party:Dictionary=world.guest_parties[id]
  if not party.has("ticket"):continue
  var ticket:Dictionary=party.ticket
  var minutes:=ceili(absf(ticket.due-world.now)/60.0)
  var timing:="%d min remaining"%minutes if world.now<=ticket.due else "%d min overdue"%minutes
  add_entry("Passengers aboard · "+world.R.CONTACTS[int(ticket.dest)].name,"%s · %d seats"%[party.title,party.seats],
   "%s. Dock at the destination to disembark."%timing+("\nReserved for arrival: %d credits."%ticket.fare if ticket.has("fare") else ""),"passenger-run-"+id)
  items.back().dest=int(ticket.dest)
  items.back().trip=ticket.merged({"id":id,"title":party.title,"seats":party.seats})

static func _awaiting_pickup(world,site:int) -> bool:
 for hold:Dictionary in world.fare_offers.values():
  if hold.has("slot") and hold.get("shift",false) and hold.dest==site:return true
 return false

func departure_wait(world,port:int) -> Dictionary:
 return world.Service.Lines.departures(world,port)

func passenger_action(row:Dictionary) -> void:
 var a=ship.flight.avionics
 if row.id=="passenger-wait":a.world.Service.Lines.wait_action(self,row);return
 if row.has("dest"):
  if freight_port()==row.dest:
   var receipt:String=ship.receive_arrivals()
   refresh();notice.text=receipt
  else:
   ship.menu.desk_journal("party/"+str(row.trip.id))
  return
 a.world.Service.Lines.act(self,row)

func add_ship_recall() -> void:
 if not ship.can_recall():return
 var pending:bool=not ship.store.recall.is_empty()
 var eta:int=maxi(0,int(ship.store.recall.due)-ship.flight.avionics.world.now) if pending else ship.recall_duration()
 var text:="From %s to the landing pad at %s. Cargo and passengers stay aboard."%[ship.flight.NAMES[ship.flight.berth],ship.flight.NAMES[ship.visit_berth()]]
 var world=ship.flight.avionics.world
 var refund:int=ship.ferry.Line.escrow(world.expedition.get("prior",world.passage))
 if world.Trip.on_reed(world.expedition):
  text+="\n"+(FieldDuty.recall_note(world,ship.flight) if world.expedition.has("duty") else "The expedition will return aboard your ship.")
 if refund:text+="\nUnused ticket fare refunded on arrival: %d cr."%refund
 add_entry("Your ship · approaching" if pending else "Call my ship","%d s to landing"%eta,text,"recall")
 if page==PORT_MAP:items.push_front(items.pop_back())

func expedition_row(title_text:String,measure:String,detail:String,id:String,op:="",cta:="",available:=true,leg:=-1) -> void:
 add_entry(title_text,measure,detail,id)
 items.back().merge({"field_op":op,"cta":cta,"available":available,"leg":leg})

func add_expedition(w) -> void:
 var e:Dictionary=w.expedition
 var site:int=ship.passage_site()
 var at_lab:bool=site==w.Trip.LAB and (ship.outside or (page in [BOARD,RESEARCH] and terminal==site and ship.walker.seated))
 if e.is_empty() or e.phase=="done":
  if not at_lab:return
  if not e.is_empty():
   FieldCounter.filed(self,w)
   if e.slot==floori(float(w.now)/w.Trip.SHIFT):return
  FieldCounter.offered(self,w)
  FieldDuty.offers(self,w)
  return
 if FieldDuty.status(self,w):return
 var measure:String=FieldDuty.Copy.samples(e.need)
 var detail:="";var op:="";var cta:="";var enabled:=true;var leg:=-1
 match e.phase:
  "ready","packed":
   if e.carrier=="reed":
    var port:int=w.Trip.LAB if e.phase=="ready" else w.Trip.ISLAND
    var wait:int=w.Trip.wait_for_team(port,w.now)
    op="wait" if wait else "board";leg=w.Line.service(w.now+wait,1).number
    enabled=ship.nearby_pier()==1 and site==port
    cta=FieldDuty.Copy.t(("Wait for Reed" if wait else "Board with team") if enabled else "Meet at Pier 03")
    detail=FieldDuty.Copy.t("Pier 03 · Take Reed to Echo Orchard." if e.phase=="ready" else "Pier 03 · Return on Reed.")+"\n"+FieldDuty.Copy.t("The lab paid for all three seats.")+" "+FieldCounter.boarding(w,port)
   else:
    detail=FieldCounter.t("Bring your ship to Echo Orchard. Meet the team at the camp desk.")
    op="load";cta=FieldDuty.Copy.t("Embark team and case");enabled=ship.field_camp.at_desk(ship) and ship.flight.berth==1 and w.seat_limit-w.passengers()>=w.Trip.PEOPLE
  "out","back":
   detail=FieldDuty.Copy.t("Meet the team at the camp by Pier 03." if e.phase=="out" else "Disembark at Lantern Biostation.")
   if e.carrier=="private" and site==(w.Trip.ISLAND if e.phase=="out" else w.Trip.LAB) and ship.flight.berth==ship.visit_berth():
    op="unload";cta=FieldDuty.Copy.t("Disembark field team")
  "field":
   var missing:=int(e.need)&~int(e.samples)
   if missing:
    detail=FieldDuty.Copy.t("Look for the two sample stands around camp. The lab needs a scan from each.")
    if ship.field_camp.visible:
     var local:Vector3=ship.field_camp.to_local(ship.walker.global_position)
     for step:Array in ship.field_camp.survey_plan(local,int(e.need),int(e.samples)):
      if step[0]=="scan":
       detail+="\n"+FieldDuty.Copy.Lang.t("Next · %s","passage")%FieldDuty.Copy.site(step[1])
       break
   else:
    detail=FieldDuty.Copy.t("Both readings are in. Seal the case at the camp desk.")
    op="pack";cta=FieldDuty.Copy.t("Seal the case");enabled=ship.field_camp.at_desk(ship)
  "lab":
   detail=FieldDuty.Copy.t("File the sealed case at Lantern to collect your fee. Use the field office or your ship’s terminal.")
   op="file";cta=FieldDuty.Copy.t("File · +%d cr")%w.Trip.reward(e);enabled=at_lab
 if e.has("rover"):
  if e.phase=="out" and ship.flight.berth==ship.flight.lab.SITE:
   detail=FieldCounter.t("The clearing is near the meadow. Land on the coast for a longer drive.")
   measure=FieldCounter.t(str(e.rover.pad).capitalize());op="pad";cta=FieldCounter.t("Choose meadow" if e.rover.pad=="coast" else "Choose coast")
  elif e.phase=="field":
   match e.rover.cargo:
    "hangar":detail=FieldDuty.Copy.t("The instruments are waiting in the buggy bay on the lower deck. Drive out from there.")
    "instruments":detail=FieldDuty.Copy.t("Drive the buggy to the clearing. Unload the instruments by the orange flag.")
    "camped":detail=FieldDuty.Copy.t("The instruments are at camp. Bring the buggy back to the clearing so you can load the case.")
    "sampling":
     if op=="pack" and ship.rover.distance(ship.rover.clearing())>7:enabled=false;cta=FieldDuty.Copy.t("Bring the buggy to the clearing")
  elif e.phase=="packed":detail=FieldCounter.t("Drive the case back to the loading bay and take the team aboard.");op="";cta=""
 expedition_row(FieldDuty.Copy.t("Echo Orchard · Field survey"),measure,detail,"field-status",op,cta,enabled,leg)
 items.back().field_title=FieldDuty.Copy.t("Sample case")
 items.back().field_pay=FieldDuty.Copy.t("+%d cr")%w.Trip.reward(e)
 FieldDuty.decorate(self,e)

func add_public_passage(world) -> void:
 ticket_second=world.now
 var line=world.Line
 var ticket:Dictionary=world.passage
 var site:int=ship.passage_site()
 var sailing:bool=line.travelling(ticket)
 latest_label.text=line.network(ticket.get("home",site))+"   ·   Departures";atlas_count.text=wallet.caption()
 if sailing:
  var run:Dictionary=line.voyage(ticket)
  var arrived:bool=world.now>=run.arrive
  var time:=FerryJourney.t("Alongside · gangway open")
  if not arrived:
   time=FerryJourney.t("Departs in %s")%FerryJourney.clock(run.leave-world.now) if world.now<run.leave else FerryJourney.t("Arrives in %s")%FerryJourney.clock(run.arrive-world.now)
  var stops:Array=line.itinerary(ticket);var step:int=line.progress(ticket)
  var detail:=FerryJourney.t("Aboard %s")%line.NAMES[line.route(ticket)]+"  ·  "+FerryJourney.t("Seat 01")+"\n"
  if step+1<stops.size()-1 and step+1!=(stops.size()>>1):
   var connection:int=line.route_at(stops,step+1)
   detail+=FerryJourney.t("Change to %s at Pier %s")%[line.NAMES[connection],line.PIERS[connection]]+"   →   "+world.R.CONTACTS[stops[step+2]].name+"\n"
  detail+=FerryJourney.t("Ship and cargo stay at %s")%ship.flight.NAMES[ship.flight.berth]
  add_entry(FerryJourney.t("Your passage · %s")%world.R.CONTACTS[run.dest].name,time,detail,"ticket")
  items.back().next=world.R.CONTACTS[run.dest].name
  items.back().merge({"vessel":line.NAMES[line.route(ticket)],"pier":line.PIERS[line.route(ticket)],"op":"alight","cta":FerryJourney.t("Disembark"),"leg":run.number,"site":site,"available":arrived})
  return
 if world.Trip.on_reed(world.expedition):return
 if site not in line.PORTS:return
 if ticket.is_empty() and ship.visit_berth()!=ship.flight.berth:return
 if ticket.is_empty():
  for dest:int in line.PORTS:
   if dest!=site:add_departure(world,site,dest,false)
  return
 var travel:Array=line.itinerary(ticket);var step:int=line.progress(ticket)
 add_departure(world,travel[step],travel[step+1],true)
 if ticket.phase=="booked":
  add_entry(FerryJourney.t("Cancel ticket"),FerryJourney.t("%d cr refund")%line.escrow(ticket),FerryJourney.t("Full refund before boarding."),"refund")
  items.back().merge({"op":"cancel","cta":FerryJourney.t("Refund ticket"),"leg":-1,"site":site})
 if ticket.phase=="visiting" and world.R.CONTACTS[site].kind=="station":
  var shift:=service_report(world,site);shift.id="shift";items.append(shift)
  items.append(warehouse_rows(world,site)[0])

func add_departure(world,origin:int,dest:int,booked:bool) -> void:
 var line=world.Line
 var plan:String=world.passage.get("plan",world.corridor)
 var quote:=FerryJourney.quote(origin,dest,world.now,plan)
 if quote.is_empty():return
 var stops:Array=quote.stops
 var route:int=line.route_at(stops,0)
 var vessel:String=line.NAMES[route];var pier:String=line.PIERS[route]
 var wait:int=line.wait_at(origin,world.now,route,plan);var run:Dictionary=line.service(world.now+wait,route,plan)
 var names:=PackedStringArray()
 for stop:int in stops:names.append(world.R.CONTACTS[stop].name)
 var price:int=quote.fare
 var detail:=(FerryJourney.t("One way %s   ·   Waiting %s")%[FerryJourney.clock(quote.duration),FerryJourney.clock(quote.waiting)])+"\n"
 detail+=(FerryJourney.t("Pier %s   ·   %s")%[pier,vessel])+"   →   "+names[1]+"\n"
 var op:="buy";var cta:=FerryJourney.t("Buy return ticket");var enabled:bool=wallet.total()>=price and not wallet.pending()
 if booked:
  op="wait" if wait else "board";cta=FerryJourney.t("Wait for %s" if wait else "Board %s")%vessel
  enabled=ship.passage_site()==origin and ship.nearby_pier()==route
  if not enabled:cta=FerryJourney.t("Go to Pier %s · %s")%[pier,world.R.CONTACTS[origin].name]
  if not ship.store.recall.is_empty():enabled=false;cta=FerryJourney.t("Ship en route")
  detail+=FerryJourney.t("Seat 01 is reserved for you on each shuttle")
 else:
  detail+=FerryJourney.t("Return ticket · %d cr   /   Transfers %d")%[price,stops.size()-2]
  if not enabled:detail+="\n"+(FerryJourney.t(wallet.PENDING) if wallet.pending() else FerryJourney.t("Need %d more credits.")%(price-wallet.total()))
 add_entry(str(world.R.CONTACTS[dest].name)+"  ·  "+(FerryJourney.t("via %s")%names[1] if stops.size()>2 else vessel),FerryJourney.t("Boarding now") if wait==0 else FerryJourney.t("Boards in %s")%FerryJourney.clock(wait),detail,"ticket" if booked else "to-%d"%dest)
 items.back().merge({"op":op,"cta":cta,"available":enabled,"leg":run.number,"site":ship.passage_site(),"dest":dest})
 items.back().merge({"vessel":vessel,"pier":pier})
 if not booked:
  items.back().merge({"stages":stops,"fare":price,"quote":quote})
  if line.network(origin)!=line.network(dest):items.back().service=world.corridor

func open_departures() -> void:
 open(LOUNGE,0)
 for i in items.size():
  if items[i].id.begins_with("passenger-run-") and items[i].dest==freight_port():select(i);return
 for i in items.size():
  if items[i].id.begins_with("passenger-"):select(i);return

func add_survey_offers() -> void:
 SurveyDesk.list_jobs(self)

func open_survey_desk() -> void:
 open(RESEARCH,0)
 for i in items.size():
  if items[i].id.begins_with("sounding-"):select(i);return

func item_card(b:Button,row:Dictionary) -> void:
 var visual:=item_art(row)
 b.text="";b.custom_minimum_size.y=138
 var content:=VBoxContainer.new();b.add_child(content);content.mouse_filter=Control.MOUSE_FILTER_IGNORE
 content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 content.offset_left=8;content.offset_right=-8;content.offset_top=5;content.offset_bottom=-5;content.alignment=BoxContainer.ALIGNMENT_CENTER
 content.add_theme_constant_override("separation",0)
 if visual:
  visual.custom_minimum_size=Vector2(95,56);visual.mouse_filter=Control.MOUSE_FILTER_IGNORE;content.add_child(visual)
 var name_label:=Label.new();name_label.text=str(row.name).trim_suffix(" blueprint");typeface(name_label,21,TEXT)
 name_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;name_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;content.add_child(name_label)
 var measure:=Label.new();measure.text=row.measure;measure.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;typeface(measure,18,MINT);content.add_child(measure)

func item_art(row:Dictionary) -> Control:
 if row.has("salvage"):return SalvageArt.new(row.salvage)
 var sku:String=str(row.id).trim_prefix("scan-")
 var plate:=Plate.new()
 if row.has("offer"):
  # The purchase id and the physical garment SKU are different.
  var parts:=str(row.offer.get("sku","")).split(".")
  if parts.size()==2:
   var style_index:int=ship.fabricator.Garment.STYLES.find(parts[0])
   var slot:=["set","top","bottom","boots","hat"].find(parts[1])
   if style_index>=0 and slot>=0:
    plate.present(style_index,slot,false);return plate
  plate.free();return null
 if sku in Plate.SAMPLE_KEYS:
  plate.specimen(sku);return plate
 var plan:String=PLAN_STYLE.get(sku,sku)
 if plan=="empty" or sku=="Empty":plate.pigment(Color("#b6b9aa"))
 elif plan in ship.fabricator.Garment.STYLES:plate.present(ship.fabricator.Garment.STYLES.find(plan),0,false)
 elif sku==ship.hare.HIDE:plate.hide_skin()
 elif sku in ship.fabricator.MATERIALS:plate.present(ship.fabricator.MATERIALS.find(sku),0,true)
 elif row.get("group")=="Clothing" and sku.contains("."):
  var fields:=sku.split(".");var slot:=["top","bottom","boots","hat"].find(fields[1])
  if fields[0] in ship.fabricator.Garment.STYLES and slot>=0:plate.present(ship.fabricator.Garment.STYLES.find(fields[0]),slot+1,false)
  else:plate.free();return null
 elif row.get("group")=="Colours":
  var fallback:=Color.TRANSPARENT
  var palette=ship.fabricator.Garden
  if sku in palette.COLORS:fallback=palette.SWATCHES[palette.COLORS.find(sku)]
  var ink:=Color.from_string(workshop.inventory.get("colors",{}).get(sku,{}).get("hex",""),fallback)
  if ink.a<=0:plate.free();return null
  plate.pigment(ink)
 else:plate.free();return null
 return plate

func add_cargo(label:String,quantity:String,body:String,group:String,sku:String) -> void:
 if group not in cargo_filters:cargo_filters.append(group)
 add_entry(label,quantity,body,sku);items.back()["group"]=group

func garment_name(sku:String) -> String:
 var bits:=sku.split(".")
 if bits.size()==2 and bits[0] in ship.fabricator.Garment.STYLES:
  var slot:int=["top","bottom","boots","hat"].find(bits[1])
  if slot>=0:return ship.fabricator.Garment.NAMES[bits[0]][slot]
 return sku.capitalize()

func cargo_required(row:Dictionary) -> bool:
 return Forwarding.needs_hold(row) and not ship.flight.avionics.world.devices.online()

func draw_selection() -> void:
 if items.is_empty():brief.reset();return
 fill_selection()
 if cargo_required(items[index]) and not needs_local_ship(items[index]):
  action.show();action.disabled=true;action.text="Cargo offline"
  notice.text="" if page==BOARD else "Install the compression module at Cargo Hold downstairs."
 if instrument:instrument.present()
 elif desk.visible:desk.present()
 elif fittings.visible:fittings.present()
 elif collection.visible:
  if access.device=="cargo":
   action.text=DeckText.t(action.text)
   notice.text=DeckText.t(notice.text)
   for control in [nameplate,close_button,latest_label,action,notice,parts_button]:
    control.add_theme_font_override("font",DeckText.L.font_for(DeckText.L.current()))
  collection.present()
 if instrument==bridge and action.visible:
  action.text=BridgeWords.t(action.text)
 brief.sync(items[index])
 if desk.themed and page!=PORT_MAP:
  if action.visible:
   action.text=Services.label(action.text)
   desk.fit_label(action,22)
  if parts_button.visible:
   parts_button.text=Services.label(parts_button.text)
   desk.fit_label(parts_button,20)
  if collection_button.visible:
   collection_button.text=Services.t(collection_button.text)
   desk.fit_label(collection_button,20)
  if papers.visible:papers.check_terms.call_deferred()

func fill_selection() -> void:
 for i in tabs.size():
  bridge.style_tab(tabs[i],i,TAB_PAGES[i]==page)
 for i in entries.get_child_count():
  var b:Button=entries.get_child(i)
  var box:=style(Style.SELECTED if i==index else PANEL,GOLD if i==index else LINE)
  if items[i].has("symbol"):box.content_margin_left=43
  b.add_theme_stylebox_override("normal",box)
 reveal_selection.call_deferred()
 var row:Dictionary=items[index];title.text=row.name;figures.text=row.measure;description.text=row.body
 for child in previews.get_children():previews.remove_child(child);child.queue_free()
 port_chart.visible=page==PORT_MAP
 var overview:bool=row.id=="flight-status" and page==0
 parts_button.hide();parts_offer={};parts_button.disabled=false
 figures.show()
 ship_art.texture=Ships.PLATES[ship.store.model] if ship.store.model!=Ships.Fleet.HOME else SHIP_PLATE
 ship_art.hide();description.visible=not overview
 previews.visible=page==TAILOR and row.has("offer")
 if previews.visible:
  var visual:=item_art(row)
  if visual:visual.custom_minimum_size=Vector2(286,179);previews.add_child(visual)
 collection_button.visible=row.get("call_hauler",false)
 notice.size.x=488 if collection_button.visible else 800
 action.hide();notice.text=""
 if page==ATLAS_OFFICE:return
 if page==LOGBOOK and row.has("haul_record"):return
 if row.has("office_action"):supply_desk.button(self,row);return
 if page==LOUNGE and row.has("watch"):PortWatch.button(self,row);return
 if page==YARD_SALES:exchange.quote(row);return
 if page in [MAINTENANCE,FLEET,TROPHIES]:
  return
 if page==COMPANY:
  Business.select(self,row);return
 if row.id==RefitDesk.ID:RefitDesk.button(self,row);return
 if row.id=="foundry":
  FoundryDesk.display(self);return
 if row.id=="company":
  action.show()
  action.disabled=ship.crew.bridge.guest;action.text=Business.t("Open business desk");return
 if needs_local_ship(row):
  if row.id=="orbit-job":DriftBoard.select(self,row)
  action.visible=true;action.text="Call your ship to accept";action.disabled=true;return
 if row.has("quay_op"):
  Quay.button(self,row);return
 if row.has("shipment") and not row.has("works"):
  if row.id=="native-freight":
   action.show();action.text="Open freight board";action.disabled=false
  elif page==SHARED_FREIGHT:
   action.visible=row.has("freight_op")
   action.disabled=captain_freight.writing or not captain_freight.ready_manifest or ship.instruments.radio.pending!=""
   action.text=row.get("cta","")
   notice.text=captain_freight.status
  elif row.has("operation"):
   action.text=FREIGHT_ACTIONS[row.operation];action.disabled=false;action.show()
  var status:=notice.text
  freight.present(row)
  if row.id!="native-freight" and Forwarding.from_buyer(row.shipment,freight_port()):
   Forwarding.inspect_order(self,row)
  if row.shipment.stage==0 and not row.get("mark_only",false) and not row.get("haul_estimate",{}).is_empty():
   var q:Dictionary=row.haul_estimate
   if not q.funded or q.dry or q.beyond or q.upfront>wallet.total():action.disabled=true
   if row.shipment.shared and captain_freight.account_enabled() and freight.distant(row.shipment) \
     and (q.need>ship.flight.avionics.fuel or q.net<=0):action.disabled=true
  if instrument==exchange and row.shipment.stage!=3:
   # Flight guidance belongs to the journal. Keep the dispatcher response
   # and leave room for the pallet and handover instructions.
   notice.text=status
   if row.shipment.stage==2 and row.shipment.dest==freight_port():action.text="Unload freight"
  return
 if row.id=="clan-course":
  action.show()
  var reason:String=ship.clan_interlock()
  action.disabled=reason!=""
  action.text="Engage autopilot";notice.text=reason
  return
 if page==TAILOR:
  return
 if row.has("letter"):
  Mail.present(self,row);return
 if row.has("works"):
  TransitDesk.select(self,row);return
 if row.has("orchard"):
  PassageDesk.select(self,row,ship.flight.avionics.world)
  return
 if row.id in ["orbit-job","orbit-paid"]:DriftBoard.select(self,row);return
 if row.id in ["logbook","lounge","staff","transmission","office","atlas-office"]:
  action.show();action.disabled=false
  action.text={"logbook":"Open log","lounge":"View departures"}.get(row.id,row.get("cta",""))
  return
 if page==0 and row.id!="flight-status":
  action.show();action.disabled=false
  action.text={"engineering":"Adjust power","fit-kits":"Configure modules","deck-equipment":"Inspect bays"}.get(row.id,"Inspect "+row.name)
  return
 if page==SHARED_FREIGHT:
  if row.has("production"):
   notice.text=captain_freight.status
   action.visible=_production_order(row)>=0;action.disabled=not action.visible
   if action.visible:action.text="View supply order"
   return
  notice.text=captain_freight.status
  action.visible=row.has("freight_op");action.disabled=captain_freight.writing or not captain_freight.ready_manifest or ship.instruments.radio.pending!=""
  action.text=row.get("cta","");return
 if row.id in ["industry-board","native-freight"] or (row.id=="freight-pallet" and use_shared_freight()):
  action.show();action.disabled=false;action.text="Open freight board";return
 if row.has("field_op"):
  action.visible=row.field_op!="";action.disabled=not row.available;action.text=row.cta
  if row.has("meal"):
   action.visible=row.available
  elif row.field_op=="field-duty":
   action.text=row.field_button
   if action.disabled:notice.text=row.cta
  elif row.has("samples_needed"):
   action.text="Accept"
   if action.disabled:notice.text=row.cta
  elif row.id=="field-status" and not row.field_op and ship.flight.avionics.world.expedition.get("phase","done")!="done":
   action.visible=true;action.disabled=false;action.text="Open journal"
  return
 if page==PORT_MAP and row.has("loader_order"):
  port_chart.hide();action.show()
  action.disabled=false;action.text=Quay.Repair.t("Wire the crane");return
 if row.id=="recall":
  port_chart.hide();action.show()
  action.disabled=not ship.store.recall.is_empty()
  action.text="Ship en route" if action.disabled else "Call to this pad"
  return
 if page==PASSAGE:
  if row.has("op"):
   if row.has("stages"):TransitDesk.ticket(self,row.stages,0)
   elif row.id=="ticket":
    var passbook:Dictionary=ship.flight.avionics.world.passage
    if not passbook.is_empty():
     var timetable=ship.ferry.Line
     var route:Array=timetable.itinerary(passbook)
     var pos:int=timetable.progress(passbook)
     var half:int=route.size()>>1
     TransitDesk.ticket(self,route.slice(0,half+1) if pos<half else route.slice(half),pos%half)
   action.text=row.cta;action.disabled=not row.get("available",true);action.show()
  return
 if page==PORT_MAP:
  if ship.island_trail():
   var trail=ship.island_trail()
   var stop:=int(row.get("stop",-1))
   var here:Vector3=trail.frame.to_local(ship.walker.global_position)
   port_chart.focus_trail(trail,here,stop)
   action.text="Clear walking route" if trail.destination==stop else "Guide me there"
   action.disabled=false;action.show();return
  if ship.echoes.on_crown():
   var pick:=int(row.get("bloom",0))
   port_chart.focus_crown(ship,pick)
   action.text="Clear marker" if ship.echoes.tracked==pick else "Track on visor"
   action.disabled=false;action.show();return
  var room=ship.flight.station_rooms[0]
  var at:Vector3=room.to_local(ship.walker.global_position)
  port_chart.focus_stop(room.concourse,Vector2(at.x,at.z),row.id,ship.visit_berth()==ship.flight.berth)
  var path:PackedVector2Array=room.concourse.route(Vector2(at.x,at.z),row.id)
  var length:=0.0
  for i in range(1,path.size()):length+=path[i-1].distance_to(path[i])
  figures.text="%d m on foot"%ceili(length)
  action.text="Clear walking route" if room.concourse.destination==row.id else "Guide me there"
  action.disabled=false;action.show();return
 if overview:
  var reason:=wallet.blocked("service",freight_port())
  action.show();action.text="Ship service";action.disabled=not reason.is_empty()
  notice.text=reason if action.disabled else "Choose fuel, repairs or missiles at this station."
 if row.has("biology"):
  action.text=desk.t("Open journal" if row.active else "Accept")
  action.disabled=false;action.show();return
 if row.id.begins_with("sounding-"):
  SurveyDesk.select(self,row)
 if page==SIGNALS and row.id in ["lark","black-cat"]:
  action.text=preload("game_language.gd").t("Open journal","payday");action.disabled=false;action.show();return
 if row.id=="black-cat" and ship.flight.avionics.world.cat_phase() in ["found","aboard","called"]:
  action.text=preload("game_language.gd").t("Track contact","atlas");action.disabled=false;action.show()
 if row.id=="lark" and ship.flight.avionics.world.lark_phase() in ["answered","aboard"]:
  var aboard:bool=ship.flight.avionics.world.lark_phase()=="aboard"
  action.text=preload("signal_tales/words.gd").t(("Disembark crew" if freight_port()==ship.flight.avionics.Rescue.INFIRMARY else "Track clinic") if aboard else "Track capsule")
  action.disabled=false;action.show()
 if row.id.begins_with("passenger-"):
  action.disabled=false;action.show()
  if row.has("line_action"):ship.flight.avionics.world.Service.Lines.button(self,row)
  elif row.has("advert"):
   var world=ship.flight.avionics.world
   action.disabled=world.seat_limit-world.passengers()<row.seats
   action.text="Accept"
   if action.disabled:notice.text="Free %d passenger seats first."%row.seats
  elif row.has("dest"):action.text="Disembark passengers" if freight_port()==row.dest else "Open journal"
  else:ship.flight.avionics.world.Service.Lines.wait_button(self,row)
 if row.id in ["yard-production","port-service"]:service_action_button(row)
 if row.id=="willow":
  action.text="View tickets";action.disabled=false;action.show()
 if row.id=="trade-link":
  action.text="Plot course";action.disabled=visiting();action.show()
 if row.id==BreadDesk.ID:BreadDesk.button(self,row);return
 if row.id=="basket":
  var w=ship.flight.avionics.world
  var reason:String=w.life.basket_reason(w,local_port())
  action.text=PortNews.t("Collect basket");action.disabled=reason!="";action.show();notice.text=PortNews.t(reason)
  var wait:int=120-(w.now-w.life.town(local_port()).basket)
  if reason=="Next basket in %d s"%wait:notice.text=PortNews.t("Next basket in %d s")%wait
 if row.id=="warehouse":
  action.text="Open freight dispatch";action.disabled=false;action.show()
 if row.id=="fuel-supply":
  action.text="Track depot" if freight_port()==ship.flight.avionics.world.R.GATE_CONTACT[ship.flight.avionics.sector] else "Track platform";action.disabled=false;action.show()
 if row.id=="dispatch":
  action.text=TradePanel.caption("Refresh dispatch") if page==LOCAL else "Refresh dispatch"
  action.disabled=false;action.show()
 if row.has("operation"):
  action.text=FREIGHT_ACTIONS[row.operation];action.disabled=false;action.show()
 if row.id=="delivery-log":
  action.text="Close log" if receipts_expanded else "Show receipts";action.disabled=false;action.show()
 if page==3 and not online():notice.text="Connect to Ship Supplies to place orders or fit kits."
 if page==1:
  if row.has("pallet"):
   action.show();action.disabled=false;action.text="Open journal";return
  if row.id in ["empty-hold","offline-hold"]:return
  if row.id=="orbit-case" and ship.flight.avionics.world.orbital.job.get("family")=="mining":return
  if row.has("salvage"):
   var hold=ship.store.drift
   if row.salvage==hold.SCRAP:
    if access.device!="cargo":FoundryDesk.cargo(self)
    else:notice.text="Recycle hull scrap at a shipyard."
    return
   var blocked:String=hold.blocker(ship,row.salvage)
   var view:bool=row.salvage in YardParts.VEINS or row.salvage in YardParts.SALVAGE
   if view:blocked=""
   action.show();action.disabled=blocked!=""
   action.text=blocked if blocked!="" else hold.GOODS[row.salvage][2]
   notice.text=DeckText.t("Your account can receive one sample of each mineral a day.") if row.salvage in ["bauxite","magnetite"] else "Uses one unit from the hold."
   if row.salvage=="ice":notice.text=DeckText.t("See how much fuel the ice will yield before you split it.")
   if view:
    notice.text="Dock at a shipyard to sell or fit parts."
    if access.device=="cargo":action.hide()
   if row.salvage=="spares" and blocked=="":
    action.text="Visit fighter cradle";notice.text="Repair Kite at its cradle on the lower deck."
    if access.local_only():action.hide()
   if access.device!="cargo" and YardParts.eligible(self):
    var lot:=YardParts.lot(self,row.salvage)
    var bid:int=lot.cr
    if bid>0:
     var caption:="Sell one · %d cr"%bid if lot.units==1 else "Sell ×%d · %d cr"%[lot.units,bid]
     offer_parts(lot,caption)
    if view:notice.text="No yard orders for this cargo." if bid==0 else "Sell to the yard or keep for upgrades."
  elif row.has("pending_sample"):notice.text=DeckText.L.t("Saved aboard until inventory sync.","field-tools")
  elif workshop.inventory.is_empty():notice.text="Profile inventory is offline."
  var device:=""
  if row.id in ship.fabricator.Mine.ORES or row.id in ship.fabricator.Garden.PLANTS:
   device="refinery"
   action.show();action.text="Open in Refinery";action.disabled=false
  elif row.id==ship.hare.HIDE or (row.get("group")=="Cartridges" and ship.fabricator.holds_material(row.id)):
   device="workbench"
   action.show();action.text=row.id+" recipes";action.disabled=workshop.busy
  elif row.get("group")=="Colours" and ship.has_pigment(row.id):
   device="wardrobe"
   action.show();action.text="Try on clothing";action.disabled=workshop.busy
  elif row.get("group")=="Blueprints" and (row.id=="empty" or row.id in ship.fabricator.Garment.STYLES):
   device="workbench"
   action.show();action.text="Open in Fabricator";action.disabled=not online() or workshop.busy
  if access.device=="cargo" and device!="":
   action.hide()
   notice.text="Use the refinery upstairs." if device=="refinery" else ("Use the wardrobe upstairs." if device=="wardrobe" else "Use the fabricator upstairs.")
  var devices=ship.flight.avionics.world.devices
  if device!="" and not devices.online(device):
   action.disabled=true;action.text=devices.NAMES[device]+" offline";notice.text=devices.hint(device)
  if row.has("locker") and not ship.outside and not ship.crew.bridge.guest:
   if action.visible and not action.disabled:
    offer_parts({"locker":row.locker},"Take one to inventory")
   else:
    action.show();action.disabled=false;action.text="Take one to inventory"
 if page==2 and row.id not in ship.flight.avionics.installed:
  action.show()
  if has_free_kit(row.id):
   action.disabled=workshop.busy or not online() or wallet.pending()
   if not confirmation.has("yard") and (action.disabled or confirmation.get("revision")!=workshop.inventory.get("revision")):confirmation.clear()
   action.text="Fit module" if confirmation.is_empty() else "Confirm installation"
   if not confirmation.is_empty():notice.text="Install "+row.name+" using one kit."
  else:
   var cost:int=YardParts.FITTINGS[row.id].cr
   var reason:=wallet.blocked(row.id,freight_port())
   if wallet.pending():reason=wallet.PENDING
   elif reason=="" and cost>wallet.total():reason="Need %d more credits."%(cost-wallet.total())
   action.disabled=workshop.busy or reason!=""
   if not confirmation.has("yard") and (action.disabled or confirmation.get("fit")!=row.id):confirmation.clear()
   action.text=("Confirm · %d cr" if confirmation.has("fit") else "Fit · %d cr")%cost
   notice.text=reason if reason!="" else "Permanent upgrade for this ship."
   if YardParts.eligible(self):
    if YardParts.enough(ship.store.drift.stock,row.id):
     offer_parts({"module":row.id,"site":freight_port()},"Use parts")
     notice.text="Use parts or pay credits." if reason=="" else "Fit with parts · No credits needed."
    elif reason=="":notice.text="Collect the missing parts or pay credits."
   elif reason=="":notice.text="Pay here or bring the parts to a shipyard."
 if page==2 and not parts_button.visible and not access.local_only():
  var move:=Ships.Fleet.refit_offer(self,row.id)
  if not move.is_empty():
   var other:String=Ships.Fleet.MODELS[move.parked].title
   if move.donor==ship.store.model:
    action.show();action.disabled=false;action.text=DeckText.t("Transfer module")
    notice.text=DeckText.t("Move to %s")%other
    if confirmation.has("yard"):offer_parts(move,action.text)
   else:
    offer_parts(move,DeckText.t("Move from %s")%other)
 if parts_button.visible and confirmation.get("yard")==parts_offer:
  action.disabled=parts_button.disabled;action.text="Confirm sale" if parts_offer.has("sale") else "Confirm fitting"
  parts_button.hide();notice.size.x=800
  notice.text=("Sell %d × %s for %d cr?"%[parts_offer.units,row.name,parts_offer.cr]) if parts_offer.has("sale") else "Use the parts shown to fit "+row.name+"?   ·   0 cr"
  if parts_offer.has("move"):
   action.show();action.text=DeckText.t("Confirm transfer")
   notice.text=DeckText.t("Move this module from %s to %s?")%[Ships.Fleet.MODELS[parts_offer.donor].title,Ships.Fleet.MODELS[parts_offer.target].title]
 elif confirmation.has("yard"):
  confirmation.clear();notice.text="Yard offer changed · Review again"
 elif confirmation.is_empty() and not workshop.notice.is_empty():notice.text=workshop.notice
 if workshop.busy:notice.text="Updating inventory…"

func reveal_selection() -> void:
 if visible and index<entries.get_child_count():scroll.ensure_control_visible(entries.get_child(index))

func survey_order(id:int) -> void:
 SurveyDesk.activate(self,id)

func payment_notice(result:String) -> void:
 # The player can leave the panel before the dispatcher replies.
 if result.begins_with("Ticket issued · Pier "):result=FerryJourney.notice(result)
 var shown:=preload("ship_service/module_labels.gd").receipt(result)
 ship.notify(shown)
 for panel in [portal,ship.dock,engineering]:
  if panel.visible and (panel!=engineering or engineering.station=="fuel-loop"):
   panel.note=engineering.local.payment_note(result) if panel==engineering else shown;panel.queue_redraw()
 if visible and not engineering.visible and page in [0,2,PASSAGE,FLEET,MAINTENANCE]:
  refresh();notice.text=result
 if ship.walker.seated:ship.flight.avionics.say(shown)

func refresh_freight() -> void:
 if is_instance_valid(ship) and ship.dock.visible:ship.dock.refresh_assignment()
 if visible and page==SERVICES:portal.queue_redraw()
 credit_second=-1
 if is_instance_valid(ship) and captain_freight.profile==ship.profile:
  var world=ship.flight.avionics.world
  var loaded:bool=world.manifest()!="" or captain_freight.active.get("stage",0)==2 or captain_freight.service_cargo()
  var rescue:bool=captain_freight.service.get("kind")=="evacuate" and captain_freight.service.get("phase")=="deliver"
  if loaded!=ship.studio.service.consignment.visible or rescue!=ship.studio.mission_deck.rescue_seat.visible:ship._sync_service_deck()
 if visible and page==BOARD and use_shared_freight() and not engineering.visible:
  desk.refresh_carrier()
 elif visible and page==LOGBOOK and not engineering.visible and _shown_account_receipts!=captain_freight.logbook.pages(captain_freight):
  # A delayed history can change with no change in spendable money.
  # Keep the receipt under the cursor, never the old numeric position.
  var selected_id:String=items[index].id if index>=0 and index<items.size() else ""
  refresh()
  var found:int=items.find_custom(func(row):return row.id==selected_id)
  if found<0:found=items.find_custom(func(row):return row.id=="delivery-log")
  if found>=0:select(found)
 elif visible and not engineering.visible and page in [0,DECK,2,PASSAGE,FLEET,MAINTENANCE,LOCAL,LOGBOOK,LOUNGE]:
  var expected:String=wallet.caption()
  if (account.text if page in [0,2] else atlas_count.text)!=expected:refresh()
 # A dispatcher update can add/remove the Contracts filter even while another
 # category is selected. Preserve the item, not its old index in the hold.
 if visible and page==1 and not items.is_empty() and cargo_pallet!=freight.manifest():
  var previous:Dictionary=items[index]
  refresh()
  var slot:=items.find_custom(func(row):return row.id==previous.id and row.get("group")==previous.get("group"))
  if slot>=0 and slot!=index:select(slot)
 if not visible or page!=SHARED_FREIGHT:return
 var old_slot:int=index
 var previous:Dictionary=items[old_slot] if old_slot>=0 and old_slot<items.size() else {}
 var selected:String=previous.get("id","")
 if not freight.paid.is_empty() and not items.is_empty() and items[0].id!="freight-result":selected="freight-result"
 refresh()
 var match_index:=items.find_custom(func(item):return item.id==selected)
 if previous.get("freight_op")=="reserve" and captain_freight.ready_manifest and not captain_freight.writing \
  and captain_freight.active.is_empty() and freight.paid.is_empty():
  Quay.restore_offer(self,previous,old_slot)
 elif match_index>=0:select(match_index)
 select_requested_production()

func select_requested_production() -> void:
 if not focus_production or not captain_freight.ready_manifest:return
 focus_production=false
 var found:=items.find_custom(func(item):return item.id=="station-production")
 if found>=0:select(found)

# The freight reader keeps only industry. Pair its exact dictionary with the
# two public yard totals from that reply, never a previous visit or local save.
const ShiftYard=preload("keel_book/rules.gd")
var _shift_snapshot:Dictionary={}

func _read_shift(id:String,method:String,data:Dictionary,issue:String) -> void:
 if method!="manifest" or id!=captain_freight.ticket:return
 _shift_snapshot={}
 if issue!="" or not data.get("industry") is Dictionary:return
 var berth=data.get("berth")
 var ledger=data.get("nearshore")
 if not berth is Dictionary or berth.get("port")!=ShiftYard.HOME or berth.get("departed")!=null:return
 if not ledger is Dictionary or ledger.get("origin")!=ShiftYard.HOME or ledger.get("epoch")!=ShiftYard.Channel.EPOCH:return
 if not ledger.get("fund") is Dictionary or not ledger.get("workshop_inputs") is Dictionary:return
 _shift_snapshot={"line":data.industry,"cash":ledger.fund.get("cash"),"held":ledger.workshop_inputs}

static func _shift_card(line:Dictionary,snapshot:Dictionary) -> Dictionary:
 if not is_same(line,snapshot.get("line")):snapshot={}
 if snapshot.is_empty() and not line.has("shift"):return line
 var card:=line.duplicate(true)
 # The first Nearshore manifests carried cash and bins but no shift quote.
 var quote:Dictionary=line.shift if line.get("shift") is Dictionary else {}
 var rate=quote.get("cost") if line.has("shift") else 4
 var cost:=int(rate) if ShiftYard.whole(rate,1) else 0
 var cash=snapshot.get("cash")
 var held:Dictionary=snapshot.get("held",{})
 var known:=ShiftYard.whole(cash,0,ShiftYard.MAX_TOTAL) and cost>0
 for part:Dictionary in card.inputs:
  if not ShiftYard.whole(held.get(part.good,0),0,int(part.required)):known=false
 var missing:=PackedStringArray()
 card.short_inputs=[]
 for part:Dictionary in card.inputs:
  var good:String=part.good
  # The counter uses the local cargo names and icons. Orders use wire IDs.
  part.good={"food":"provisions","medical":"samples"}.get(good,good)
  if not known:continue
  var label:=TradePanel.cargo_label(str(part.good).capitalize())
  var saved:=int(held.get(good,0))
  # Show only what this batch still needs from the open shelf. Its stock
  # stays sellable stock, even when the sealed delivery covers the batch.
  part.required=int(part.required)-saved
  if part.stock<part.required:
   card.short_inputs.append({"good":good})
   missing.append("%s × %d"%[label,ceili(part.required-part.stock)])
 card.note="" if known else TradePanel.Words.t("Stock unavailable","city-freight")
 var space:=maxi(0,ceili(float(line.stock)+int(line.quantity)-int(line.capacity)))
 if ShiftYard.whole(quote.get("space_needed")):space=maxi(space,int(quote.space_needed))
 if line.state=="closed":
  card.measure=TradePanel.Words.t("The counter is closed. Try again later.","kit-folio")
 elif line.state=="full" or space>0:
  card.state="full"
  card.measure=TradePanel.Words.t("Clear space for a full batch","broadcast")
  if space>0:card.measure+=" · "+TradePanel.Words.t("Shortfall · %d","frontier-shift")%space
 elif not known:
  card.state="unknown"
  card.measure=TradePanel.Words.t("No current report from the workshop","broadcast")
 elif not missing.is_empty():
  card.state="awaiting"
  card.measure=TradePanel.Words.t("Waiting for supplies","station")+" · "+", ".join(missing)
 elif cash<cost:
  card.state="unfunded"
  card.measure=TradePanel.Words.t("The next shift is on hold.","station")
 else:
  card.state="ready"
  card.measure=TradePanel.Words.t("Ready for the next shift","station")
 return card

func _production_order(row:Dictionary) -> int:
 var line:Dictionary=row.production
 if not line.has("short_inputs"):return exchange.supply_index(row)
 if line.state!="awaiting":return -1
 return exchange.supply_index({"production":{"inputs":line.short_inputs}})

# Keep the live Quay row, including its pilot scope and the agreed terms.
func _shared_freight_shift(state:Dictionary={}) -> void:
 if manifest_only or local_port()<0 or ship.crew.bridge.guest:return
 for row:Dictionary in Quay.rows(self,state):
  if row.get("quay_op")=="shift" and row.quay_terms.get("pay",0)>0:
   items.append(row)
   return

func populate_shared_freight() -> void:
 var feed=captain_freight
 var at:=freight_port()
 latest_label.text=Quay.place(self,at) if at>=0 else "In flight"
 atlas_count.text=(wallet.caption() if feed.account_enabled() else "%d carrier credits"%feed.balance) if feed.ready_manifest else "Connecting"
 if not feed.ready_manifest or (at>=0 and feed.account_enabled() and not feed.freight_current(at)):
  var why:=Quay.t(self,"Waiting for dispatch to confirm local orders.")
  if not feed.ready_manifest and feed.status!="":why=feed.status
  add_entry(Quay.t(self,"Checking dispatch"),"",why,"freight-status")
  _shared_freight_shift()
  return
 var rows:Array=[feed.active] if not feed.active.is_empty() else ([] if manifest_only else feed.offers)
 if feed.service.get("status")=="active" and feed.service.get("lot")!=null:rows=[feed.service]
 for lot in rows:
  if not lot is Dictionary:continue
  if lot.get("lot")!=null and lot.get("kind")=="transship":
   var dest:=shared_dispatch.site_for(lot.dest)
   if dest<0:continue
   var destination:=Quay.place(self,dest)
   var phase:String=lot.get("phase","offered")
   var detail:String="%s needs %d %s. Collect from %s in flight."%[destination,int(lot.units),str(lot.good),lot.name]
   if phase=="meet":detail+=" Take the helm and track the vessel in Contacts."
   if phase=="deliver":detail="Cargo aboard. Unload at "+destination+"."
   add_entry("%s × %d"%[str(lot.good).capitalize(),lot.units],{"offered":"Vessel pickup","meet":"Rendezvous booked","deliver":"Aboard"}.get(phase,phase),
    "%s\n%s"%[detail,freight.Sheet.cash(lot.fee)],str(lot.lot))
   var row:Dictionary=items.back()
   row.merge({"station_pickup":lot,"target":dest})
   if phase=="offered" and feed.service.get("status")!="active":row.merge({"freight_op":"accept","cta":"Accept"})
   elif phase=="meet":row.merge({"freight_op":"cancel","cta":"Release reservation"})
   elif phase=="deliver":row.merge({"freight_op":"deliver" if at==dest else "track","cta":"Unload consignment" if at==dest else "Track receiving port"})
   continue
  var shipment:=freight.network(lot)
  if shipment.is_empty():continue
  var src:int=shipment.source
  var dest:int=shipment.dest
  var stage:int=shipment.stage
  var target:=dest if stage==2 else src
  var op:String=["reserve","load","deliver"][stage]
  var cta:String=["Accept","Load freight","Deliver consignment"][stage]
  if stage>0 and at!=target:op="track";cta="Track receiving port" if stage==2 else "Track supplier"
  var route:String="%s → %s"%[Quay.place(self,src),Quay.place(self,dest)]
  var destination_report:Dictionary=ship.flight.traffic.port_status(dest)
  if lot.good in destination_report.get("short",[]):route+="\n"+TradePanel.freight_text("Shortage · %s")%preload("broadcast/harbour.gd").cargo(str(lot.good).capitalize())
  add_entry("%s × %d"%[str(lot.good).capitalize(),lot.units],["Available","Reserved at supplier","Aboard"][stage],
   "%s\n%s"%[route,freight.Sheet.cash(lot.fee)],lot.id)
  items.back().merge({"freight_op":op,"cta":cta,"target":target,"lot":lot.id,"fee":lot.fee,"attempt":int(lot.get("attempt",0))})
  items.back().shipment=shipment
  if stage==0:items.back().quay_scope=Quay._scope(self)
  items.back().symbol="cargo"
  if stage==1 and at>=0:
   add_entry("Release reservation",route,"Return the uncollected cargo to the supplier.",lot.id+"-release")
   items.back().merge({"freight_op":"release","cta":"Release reservation","lot":lot.id,"fee":lot.fee,"attempt":int(lot.get("attempt",0))})
 if manifest_only:
  if items.is_empty():add_entry("No active consignment","Carrier manifest","Use local services at a port to reserve freight.","freight-status")
  return
 if not feed.industry.is_empty():
  var line:Dictionary=_shift_card(feed.industry,_shift_snapshot) if at==ShiftYard.HOME else feed.industry
  var details:=PackedStringArray()
  for input:Dictionary in line.inputs:
   var label:=str(input.good).capitalize()
   var amount:="%d on hand / %d per batch"
   if line.has("short_inputs"):
    label=TradePanel.cargo_label(label)
    amount=TradePanel.caption("%d stock / %d needed")
   details.append(label+" · "+amount%[floori(input.stock),int(input.required)])
  if line.has("note"):details.append(line.note)
  details.append("%s · %d stored / %d capacity"%[line.product,floori(line.stock),int(line.capacity)])
  details.append("%d per batch · %d s per shift"%[int(line.quantity),int(line.cycle)])
  var measure:String=line.get("measure",{"ready":"Ready for next shift","awaiting":"Waiting for supplies","full":"Output storage full","closed":"Facility closed"}.get(line.state,""))
  add_entry(line.title,measure,"\n".join(details),"station-production")
  items.back().production=line
 var browsing:bool=at>=0 and feed.active.is_empty() and feed.service.get("status")!="active"
 var state:Dictionary=Quay.describe(self) if browsing and feed.account_enabled() else {}
 if not state.is_empty() and state.code!="ready":
  add_entry(state.title,"",state.reason,"freight-status")
  items.append_array(Quay.rows(self,state))
 else:
  _shared_freight_shift(state)
 if browsing:
  for lot:Dictionary in feed.nearby:
   var src:=shared_dispatch.site_for(lot.source)
   var dest:=shared_dispatch.site_for(lot.dest)
   if src<0 or dest<0:continue
   var supplier:=Quay.place(self,src)
   var seconds:=int(lot.pickup_seconds)
   var eta:="%d:%02d"%[floori(seconds/60.0),seconds%60]
   add_entry("%s at %s"%[str(lot.good).capitalize(),supplier],"Regional pickup",
    "%s × %d\nCollect at %s · %s cruise\nDeliver to %s\nCarrier fee · %d cr"%[
     str(lot.good).capitalize(),lot.units,supplier,eta,Quay.place(self,dest),lot.fee],"pickup/"+str(lot.id))
   items.back().merge({"freight_op":"track","target":src,"cta":"Track supplier",
     "pickup_terms":{"cargo":str(lot.good).capitalize(),"units":lot.units,"eta":eta,"dest":dest,"fee":lot.fee}})
 if items.is_empty():add_entry("No open consignments","Space available","Dock at a supplier or receiving port to see funded freight orders." if at<0 else "Dispatch has no funded lots with available stock at this port.","freight-status")

func freight_port() -> int:
 var f=ship.flight
 if f.mode!=f.Mode.BERTH:return -1
 var id:int=f.Regions.BERTH_CONTACT[f.berth]
 return id if id in f.Regions.PORT_CONTACT else -1

func call_hauler() -> void:
 if page!=WAREHOUSE or not collection_button.visible:return
 var row:=items[index].duplicate()
 row.operation="collection";freight_action(row)

func freight_action(row:Dictionary) -> void:
 var a=ship.flight.avionics
 if row.operation in ["reserve","load"] and not a.world.devices.online():
  notice.text=a.world.devices.HINT;return
 var world=a.world
 var site:=freight_port()
 var job:Dictionary=world.jobs.get(row.key,{})
 if job.is_empty() or world.Board.freight_id(job)!=row.lot:
  Quay._refresh(self,row,Quay.t(self,"Listing changed"));return
 var estimate:Dictionary={}
 if row.operation in ["load","reserve"] and job.phase=="open":
  var seen:Dictionary=row.get("shipment",{})
  if seen.is_empty() or seen!=freight.local(job):
   Quay._refresh(self,row,Quay.t(self,"Listing changed"));return
  estimate=freight.estimate(seen)
  if estimate.is_empty() or not estimate.funded or row.get("haul_estimate",estimate)!=estimate:
   Quay._refresh(self,row,Quay.t(self,"Listing changed"));return
 if job.phase=="open" and row.operation in ["load","reserve"] and not Forwarding.available(world,job.source,site):
  refresh();notice.text=Forwarding.why(world);return
 if row.operation=="carrier-route":
  if job.owner==row.carrier and a.navigate_to(row.carrier):notice.text=a.reply
  else:refresh();notice.text="Carrier no longer available."
  return
 if row.operation in ["pickup-route","delivery-route"]:
  if job.owner==world.CAPTAIN:
   a.navigate_to(job.source if row.operation=="pickup-route" else job.dest);notice.text=a.reply
  else:refresh();notice.text="Reservation no longer held."
  return
 var before:Dictionary=world.snapshot()
 var deed = Deeds.watch(ship,"lot",row.key)
 var consignment:=freight.local(job)
 var changed:=false
 var result:String
 match row.operation:
  "collection":
   changed=world.request_collection(row.key,site,row.lot);result="Assigned to "+str(world.R.CONTACTS[job.owner].name) if changed else "No available hauler can take this shipment."
  "reserve":
   changed=world.reserve_freight(row.key,site,row.lot);result="Reserved."
  "release":
   changed=world.release_freight(row.key,row.lot);result="Reservation released."
  "load":
   changed=world.load_freight(row.key,site);result="Freight secured aboard."
  "deliver":
   # Fuel is paid only at the pump. Protect the cost of the return before taking any voluntary loan payment.
   var keep:=YardSale.reserve(self,job) if job.has("hire") else -1
   changed=world.unload_freight(row.key,site,ship.store.model,keep,0)
   if changed:
    world.Haul.Outlets.landed(self,site)
    var delivered:Dictionary=world.deliveries.back()
    result=freight.Sheet.deposit(delivered.paid,delivered.get("statement",{}))
 if changed and not estimate.is_empty() and job.has("hire"):freight.Estimate.bind(job.hire,estimate)
 if not changed and row.operation!="collection":result="Dispatch changed. Check this consignment again."
 if changed and not save_order(-1,deed):
  world.restore(before);changed=false;result=ship.store.error
 if changed and row.operation=="deliver":freight.complete(consignment)
 if changed and row.operation in ["reserve","load","deliver","release"]:
  captain_freight.confirmed.emit(ship.profile,row.lot,{"reserve":1,"load":2,"deliver":3,"release":0}[row.operation])
 if changed and row.operation in ["load","reserve"]:
  result=""
 refresh()
 if changed and row.operation=="deliver" and not freight.paid.is_empty():return
 var updated:=items.find_custom(func(item):return item.id==row.id)
 if updated>=0:select(updated)
 elif page==WAREHOUSE:select(0)
 notice.text=result

func offer_parts(offer:Dictionary,caption:String) -> void:
 parts_offer=offer
 parts_button.text=caption;parts_button.show()
 parts_button.disabled=wallet.pending() or workshop.busy
 notice.size.x=488

func retrieve(key:Array):
 if access.device!="" and not access.valid(ship):close();return
 if page!=1 or items.is_empty() or items[index].get("locker")!=key:return
 var result:String=ship.store.locker.move(ship,key[0],key[1],-1)
 refresh()
 notice.text=result if result!="" else "Moved to inventory"

func review_parts() -> void:
 if access.device!="" and not access.valid(ship):close();return
 if not parts_button.visible or parts_button.disabled or parts_offer.is_empty():return
 if parts_offer.has("locker"):retrieve(parts_offer.locker);return
 if access.local_only():return
 confirmation={"yard":parts_offer.duplicate()}
 draw_selection()

func complete_parts() -> void:
 if access.device!="" and not access.valid(ship):close();return
 if access.local_only():confirmation.clear();refresh();return
 var offer:Dictionary=confirmation.yard
 confirmation.clear()
 var result:="Yard offer changed · Review again"
 if offer==parts_offer and freight_port()==offer.site:
  if offer.has("move"):result=Ships.Fleet.refit(self,offer)
  elif offer.has("sale"):result=YardParts.sell(self,offer.sale,offer.site,offer.cr,offer.units)
  else:result=YardParts.fit(self,offer.module)
 refresh();notice.text=result

# Pointer, touch and menu actions meet here. Existing quote owners still
# construct their own review and revalidate it inside activate().
func request_action() -> void:
 if papers.visible or not visible or not sheet.visible:return
 if (desk.themed or page==MAINTENANCE) and index>=0 and index<items.size() and papers.needs_review(items[index]):
  papers.begin();return
 activate()
 if visible and desk.themed and not confirmation.is_empty():papers.begin()

func request_parts() -> void:
 if papers.visible or not visible or not sheet.visible:return
 review_parts()
 if desk.themed and not confirmation.is_empty():papers.begin()

# MenuPad must retire held axes and pending clicks on a change of owner,
# including subpages that share the computer's page number.
func input_surface() -> String:
 var layer:=str(page)
 if engineering.visible:return layer+"/engineering/"+str(engineering.station)+"/"+str(engineering.armed)
 if splitter.visible:return layer+"/splitter"
 if dock_rig.visible:return layer+"/dock-rig/"+str(dock_rig.epoch)
 if page in [TAILOR,3]:
  return layer+"/"+str(boutique.call("input_surface")) if boutique.has_method("input_surface") else layer
 if papers.visible:return layer+"/review/"+str(papers.epoch)+"/"+str(papers.outdated)
 if page==LOCAL:return layer+"/supply/"+str(supply_desk.epoch)+"/"+str(not confirmation.is_empty())
 if page==ATLAS_OFFICE:return layer+"/atlas/"+str(atlas_office.epoch)
 if page==SIGNALS and receiver.scanning():
  var dial=receiver.tuner
  return "%s/tuner/%s/%s/%s"%[layer,dial.decoding,dial.showing_complete,dial.filters.retry]
 if page==BOARD:return layer+"/office/"+str(desk.selected)
 if page==WORKS:return layer+"/works/"+str(interchange.stage)
 if page==COMPANY:return layer+"/section/"+str(business.group)+"/"+business.return_hull
 if page==REPLY:return layer+"/"+letter_key
 if page==PASSAGE:
  return layer+"/camp/"+str(field_trip.meals.epoch) if field_only else layer+"/passage/"+waybill.review
 if page==TROPHIES:return layer+"/"+str(ship.trophies.pages.size())+"/"+str(ship.trophies.pending)
 return layer+"/"+str(not confirmation.is_empty())

func activate() -> void:
 if engineering.visible or splitter.visible or dock_rig.visible:return
 if access.device!="" and not access.valid(ship):close();return
 if page in [TAILOR,3]:boutique.pick();return
 if instrument==public_yard and page==2 and parts_button.visible and not action.visible:
  review_parts();return
 if page==SIGNALS and receiver.scanning() and receiver.tuner.scan_button.visible:
  if not receiver.tuner.scan_button.disabled:receiver.tuner.activate()
  return
 if not action.visible or action.disabled or items.is_empty():return
 if cargo_required(items[index]):draw_selection();return
 if terminal>=0 and terminal!=local_port():close();return
 if items[index].id==RefitDesk.ID:papers.begin();return
 if items[index].has("office_action"):supply_desk.act(self,items[index]);return
 if page==PORT_MAP and items[index].has("loader_order"):
  if not dock_rig.begin(items[index].loader_order):
   refresh();notice.text=Quay.Repair.t("The work order changed. Check the board again.")
  return
 if Quay.activate(self,items[index]):return
 if page==PASSAGE and field_only and items[index].has("meal"):
  field_trip.meals.activate(self,items[index]);return
 if page==TROPHIES:
  ship.trophies.exhibit("" if items[index].id=="empty" else items[index].id);return
 if page==ATLAS_OFFICE:atlas_office.activate();return
 if page==REPORTS and items[index].id=="atlas-office":atlas_office.enter();return
 if items[index].has("letter"):Mail.activate(self,items[index]);return
 if items[index].has("works"):TransitDesk.activate(self,items[index]);return
 if items[index].has("orchard"):PassageDesk.activate(self,items[index]);return
 if needs_local_ship(items[index]):return
 if page==LOUNGE and items[index].has("watch"):PortWatch.act(self,items[index]);return
 var row:Dictionary=items[index]
 if page==YARD_SALES:exchange.sell(row);return
 if row.get("mark_only",false):
  Forwarding.route(self,row.shipment);return
 if row.has("shipment") and freight.journal_action(row):
  freight.open_journal(row.shipment);return
 if page==BOARD and row.id=="native-freight" and row.has("shipment"):
  desk.submit_freight(row.shipment);return
 if row.has("shipment") and row.id!="native-freight" and freight.ready_to_fly(row.shipment):
  close()
  if ship.dock.visible:ship._show_dock("launch")
  return
 if row.id=="freight-result":
  if local_port()<0 or visiting():return
  if terminal<0:open_terminal()
  return_page=-1;open_service("jobs");return
 if row.id=="company":
  return_page=page;memory[COMPANY]=0;select_page(COMPANY);return
 if page==COMPANY:Business.activate(self,row);return
 if page==MAINTENANCE:
  if wallet.shift_step>=0 or row.get("shift",false):
   var receipt:=wallet.check_gauge(row)
   refresh()
   if receipt!="":notice.text=receipt
   return
  if wallet.terms(row).is_empty():
   refresh();notice.text=wallet.text("Review the new quote.");return
  var invoice:=wallet.pay(row.id,freight_port())
  refresh();notice.text=invoice;return
 if page==FLEET:Ships.activate(self,row.id);return
 if row.id=="foundry":FoundryDesk.activate(self);return
 if confirmation.has("yard"):complete_parts();return
 if row.id==BreadDesk.ID:BreadDesk.activate(self,row);return
 if row.id=="basket":
  var w=ship.flight.avionics.world
  var site:=local_port()
  var before=w.life.snapshot()
  if not w.life.basket(w,site):draw_selection();return
  if not ship.store.save(ship.rows):
   w.life.restore(before);w.ports[str(site)].stock[0]+=1;notice.text=PortNews.t("Couldn’t save. The basket stayed here.");return
  refresh();notice.text=PortNews.t("Basket stowed in the galley");return
 if row.id=="clan-course":
  ship.start_clan_course()
  return
 if page==SIGNALS:
  if receiver.scanning():receiver.tuner.activate();return
  if receiver.needs_refresh(ship.flight.avionics.world):
   refresh();notice.text="Signal changed. Check the current message.";return
  if receiver.Siskin.ticket(row):
   ship.menu.desk_journal(preload("siskin/notebook.gd").KEY);return
  if row.id in ["lark","black-cat"]:
   ship.menu.desk_journal("call/lark" if row.id=="lark" else "call/cat");return
 if row.id=="orbit-job":DriftBoard.activate(self,row);return
 if row.id=="logbook":select_page(LOGBOOK);return
 if row.id=="lounge":return_page=page;memory[page]=index;open_departures();return
 if row.id=="trade-link":
  if page!=LOCAL or visiting() or terminal!=local_port():return
  var nav=ship.flight.avionics
  nav.navigate_to(row.peer)
  notice.text=nav.reply
  return
 if row.id in ["staff","transmission","office"]:
  var point:int=receiver.destination(row) if page==SIGNALS else row.contact
  var tracked:bool=ship.flight.avionics.navigate_to(point)
  notice.text="Contact marked." if tracked else "Contact unavailable · Check sensors and range."
  if tracked and page in [CONTACTS,SIGNALS]:notice.text="Course set · "+str(ship.flight.avionics.CATALOG[point].name)
  return
 if row.has("salvage"):
  if access.local_only() and row.salvage not in ["ice","bauxite","magnetite"]:return
  if row.salvage==ship.store.drift.SCRAP:FoundryDesk.locate(self);return
  if row.salvage in YardParts.VEINS or row.salvage in YardParts.SALVAGE:
   var options:=YardParts.uses(row.salvage)
   var current:=options.find_custom(func(id):return id not in ship.flight.avionics.installed)
   memory[page]=index;return_page=page;open(2,KITS.find(options[maxi(current,0)]))
   return
  if row.salvage=="ice":open_splitter(true);return
  if row.salvage=="spares":
   ship.expedition_action("fighter-bay")
   if engineering.visible and engineering.station=="fighter-bay":
    var opts:Array=engineering.local.actions(engineering)
    engineering.local.selected=maxi(0,opts.find_custom(func(opt):return opt[0]=="spares"))
    get_viewport().disable_3d=false
   return
  var error:String=ship.store.drift.use(ship,row.salvage)
  refresh()
  notice.text=error if error!="" else ({"spares":"Kite repaired"}).get(row.salvage,"Sample sent to inventory")
  return
 if page==0 and row.id in ["fit-kits","deck-equipment"]:
  return_page=0
  select_page(2 if row.id=="fit-kits" else DECK)
  return
 if page==0 and (row.id=="engineering" or row.has("circuit")):
  open_engineering("computer")
  if row.has("circuit"):engineering.pick(row.circuit+3)
  return
 if row.id in ["industry-board","native-freight"] or (row.id=="freight-pallet" and use_shared_freight()):
  if page in [BOARD,LOGBOOK]:return_page=page;memory[page]=index
  elif page==LOCAL:remember_service(SHARED_FREIGHT)
  open_shared_freight(false,row.id=="industry-board",page in [DECK,LOGBOOK])
  if row.has("shipment"):
   var wanted:=items.find_custom(func(item):return item.get("lot","")==row.shipment.id)
   if wanted>=0:select(wanted)
  return
 if page==SHARED_FREIGHT:
  if row.has("production"):
   var order:=_production_order(row)
   if order>=0:select(order)
   return
  if not row.has("freight_op"):return
  if row.freight_op=="track":
   var a=ship.flight.avionics
   a.navigate_to(row.target);notice.text=a.reply
  elif row.has("station_pickup"):
   ship.instruments.radio.service_order(row.freight_op,row.station_pickup,freight_port())
   notice.text=ship.instruments.radio.notice;action.disabled=true
  else:captain_freight.submit(row,freight_port())
  return
 if row.id=="shared-dispatch":
  shared_dispatch.page=(shared_dispatch.page+1)%shared_dispatch.page_count
  update_dispatch()
  return
 if row.has("biology"):
  var survey=ship.survey
  if survey.complete(row.id) or row.active!=survey.accepted(row.id):
   refresh();notice.text=desk.t("Assignment changed.");return
  if row.active:
   ship.menu.desk_journal(row.id);return
  var issue:String=survey.set_accepted(row.id,true)
  if issue!="":notice.text=desk.t(issue);return
  refresh()
  var chosen:=items.find_custom(func(item):return item.id==row.id)
  if chosen>=0:select(chosen)
  notice.text=TradePanel.Words.t("Accepted  ·  Start → Journal","contact-signs");return
 if row.has("field_op"):
  var region=ship.flight.avionics.world
  if row.has("samples_needed") and not row.has("field_plan"):
   if row.samples_needed!=region.Trip.requested(region) or row.get("field_slot",-1)!=floori(float(region.now)/region.Trip.SHIFT):
    refresh();notice.text=FieldDuty.Copy.changed();return
   var field_issue:String=region.Trip.funding_problem(region,row.field_op)
   if field_issue!="":
    refresh();notice.text=field_issue;return
  if row.id=="field-status" and not row.field_op:
   if region.expedition.get("phase","done")!="done":ship.menu.desk_journal("case/"+str(region.expedition.slot))
   return
  var result:String=ship.expedition_action(row.field_op,row.leg,row.get("field_plan",{}))
  if visible:
   refresh()
   var active:=items.find_custom(func(r):return r.id=="field-status")
   if active>=0:select(active)
   # The new case already shows the right pier and sailing time. Do
   # not repeat the success as a red warning on a disabled action.
   if active>=0 and row.field_op=="researcher" and region.expedition.get("phase")=="ready":notice.text=""
   else:notice.text=FieldCounter.t(result)
  return
 if row.id=="recall":
  var message:String=ship.call_ship()
  refresh();notice.text=message
  return
 if row.id=="willow":
  if not ship.outside:notice.text="Visit the passenger hall or Pier 02 on foot.";return
  remember_service(PASSAGE)
  ship.ferry_menu();return
 if page==PASSAGE:
  if row.op=="buy" and (waybill.changed(row) or waybill.review==row.id):
   refresh();waybill.review="";draw_selection()
   notice.text=FerryJourney.t("Service changed. Check the timetable.");return
  var result:String=ship.passage_action(row.op,row.leg,row.site,row.get("dest",-1))
  if visible:
   if row.op in ["buy","cancel"]:index=0
   refresh();notice.text=FerryJourney.notice(result)
  return
 if page==PORT_MAP:
  if ship.island_trail():
   var trail=ship.island_trail()
   trail.track(row.stop,trail.frame.to_local(ship.walker.global_position))
   close();return
  if ship.echoes.on_crown():
   var pick:=int(row.get("bloom",0))
   if pick>0 and not ship.region_session.garden.entities.has(pick):refresh();return
   ship.echoes.tracked=0 if ship.echoes.tracked==pick else pick
   close();return
  var district=ship.flight.station_rooms[0].concourse
  district.track("" if district.destination==row.id else row.id);close();return
 if row.id=="flight-status" and page==0:
  return_page=page;memory[page]=index;open(MAINTENANCE,0);return
 elif row.id.begins_with("sounding-"):survey_order(int(row.id.trim_prefix("sounding-")))
 elif row.id=="black-cat":
  var a=ship.flight.avionics
  var id:int=a.Cat.CACHE if a.world.cat_phase()=="found" else a.Cat.CALLER
  if a.CATALOG[id].sector!=a.sector and id==a.Cat.CALLER:a.plot(a.Regions.GATE_CONTACT[a.CATALOG[id].sector])
  else:a.navigate_to(id)
  notice.text=a.reply
 elif row.id=="lark":
  var a=ship.flight.avionics
  if a.world.lark_phase()=="aboard" and freight_port()==a.Rescue.INFIRMARY:a.story_action("land");refresh()
  else:a.navigate_to(a.Rescue.INFIRMARY if a.world.lark_phase()=="aboard" else a.Rescue.POD)
  notice.text=a.reply
 elif row.id.begins_with("passenger-"):passenger_action(row)
 elif row.has("work_order"):
  var world=ship.flight.avionics.world;var key:=str(freight_port())
  var order:Dictionary=world.jobs.get(key,{})
  if not order.is_empty() and world.Board.freight_id(order)==row.work_order and (order.owner==world.CAPTAIN or (order.phase=="open" and world.cargo_contract()=="")):
   open_deck_station("freight-"+key)
  else:
   refresh();notice.text="Supply order changed."
 elif row.id=="fuel-supply":
  ship.flight.avionics.navigate_to(row.fuel_target);notice.text=ship.flight.avionics.reply
 elif row.id=="warehouse":
  if page==LOCAL:remember_service(SHARED_FREIGHT if use_shared_freight() else WAREHOUSE)
  open_warehouse(false)
 elif row.id=="dispatch":refresh()
 elif row.has("operation"):freight_action(row)
 elif row.id=="delivery-log":receipts_expanded=not receipts_expanded;refresh()
 elif page==1:
  if row.has("locker") and not parts_button.visible:retrieve(row.locker);return
  if row.has("pallet"):
   var pallet:=freight.manifest()
   if pallet!=row.pallet or pallet.get("stage")!=2:
    refresh();notice.text="Cargo changed. Check your current manifest.";return
   freight.open_journal(pallet)
  elif row.get("group")=="Blueprints":open_plan(row.id)
  elif row.id==ship.hare.HIDE:
   return_to_computer=true;hide();ship.fabricator.open(false,row.id)
  elif row.get("group")=="Cartridges":
   if ship.fabricator.holds_material(row.id):
    return_to_computer=true;hide();ship.fabricator.open(false,row.id)
  elif row.get("group")=="Colours":ship.try_pigment(row.id)
  else:
   return_to_computer=true;hide();ship.fabricator.open(true)
   var plant:int=ship.fabricator.Garden.PLANTS.find(row.id)
   ship.fabricator.select_page(1 if plant>=0 else 0)
   ship.fabricator.select_entry(plant if plant>=0 else ship.fabricator.Mine.ORES.find(row.id))
 elif page==2:
  if row.id in ship.flight.avionics.installed:
   var move:=Ships.Fleet.refit_offer(self,row.id)
   if not move.is_empty():confirmation={"yard":move}
   draw_selection();return
  if has_free_kit(row.id):
   var quote={"module":row.id,"player_id":workshop.inventory.player_id,"revision":workshop.inventory.revision}
   if confirmation!=quote:confirmation=quote;draw_selection();return
   confirmation.clear();workshop.commit("install",{"module":row.id,"player_id":workshop.inventory.player_id})
  elif row.id not in ship.flight.avionics.installed:
   var quote={"fit":row.id,"site":freight_port(),"price":YardParts.FITTINGS[row.id].cr}
   if confirmation!=quote:confirmation=quote;draw_selection();return
   confirmation.clear()
   var message:=wallet.pay(row.id,quote.site)
   refresh();notice.text=message

func open_plan(plan:String) -> void:
 confirmation.clear();return_to_computer=true;hide()
 ship.fabricator.open(false)
 ship.fabricator.select_entry(ship.fabricator.Garment.STYLES.size() if plan=="empty" else ship.fabricator.Garment.STYLES.find(plan))

func show_hints() -> void:
 var prompts=ship.prompts
 prompts.actions(action_hints())
 if instrument!=bridge or not sheet.visible or not prompts.strip.visible:return
 # Fit the controls into the instrument bezel even in a letterboxed viewport.
 var strip:Control=prompts.strip
 var factor:=minf(1.,sheet.scale.x*minf(1.,1160./strip.size.x))
 strip.scale=Vector2.ONE*factor
 strip.position=(sheet.position+Vector2(1236,695)*sheet.scale-strip.size*factor).round()

func action_hints() -> Array:
 if splitter.visible:return splitter.hints()
 if page in [TAILOR,3]:return []
 if ship.clan_course>0:return [["cancel_ship","Cancel autopilot"]]
 if page in [SERVICES,BOARD]:return []
 if engineering.visible:return engineering.hints()
 if desk.themed:return []
 var hints:Array=[]
 if not access.local_only() and page in TAB_PAGES and terminal<0 and ship.flight.avionics.world.devices.online("computer"):hints.append(["tab_pair","Pages"])
 if services_button.visible and not parts_button.visible:hints.append(["quick_ship","Services"])
 if page==SIGNALS and receiver.scanning() and receiver.tuner.scan_button.visible and not receiver.tuner.scan_button.disabled:
  hints.append(["interact","Scan 360°"])
 if page==SIGNALS and receiver.scanning() and receiver.tuner.decoding!="":
  if receiver.tuner.showing_complete:return [["cancel_ship","Scanner"]]
  if receiver.tuner.filters.retry:return [["interact","Retry save"],["cancel_ship","Leave"]]
  if receiver.tuner.linked():return [["interact","Switch polarity"],["pick_item",action.text],["cancel_ship","Leave"]]
  return [["interact","Switch polarity"],["cancel_ship","Scanner"]]
 if page==SIGNALS and receiver.reviewing():
  if index>=0 and index<items.size() and receiver.Siskin.ticket(items[index]):return receiver.ticket.siskin_hints()
  if items.size()>2:hints.append(["tab_pair","Signals"])
  if not action.disabled:hints.append(["interact","Accept"])
  return hints+[["pick_item","Later"],["cancel_ship","Scanner"]]
 if page==SIGNALS and receiver.can_choose():hints.append(["vertical","Target"])
 if items.size()>1:
  var axis:="horizontal" if collection.visible or instrument else "vertical"
  if page==0 or (page==FLEET and yard.selected==ship.store.model):axis="grid"
  if page in [2,BOARD,TAILOR] or (page==1 and items.size()>entries.columns):axis="grid"
  if page==SIGNALS:hints.append(["tab_pair","Signals"])
  else:hints.append([axis,"Select"])
 if collection.visible and collection.groups.size()>1:hints.append(["category_pair","Category"])
 if collection_button.visible:hints.append(["previous_item","Call hauler"])
 if parts_button.visible and not parts_button.disabled:hints.append(["quick_ship",DeckText.t("Transfer module") if parts_offer.has("move") else "Take one" if parts_offer.has("locker") else "Sell ×%d"%parts_offer.units if parts_offer.has("sale") else "Sell scrap" if parts_offer.has("kind") else "Use parts"])
 if action.visible and not action.disabled:hints.append(["interact",action.text])
 hints.append(["cancel_ship","Back"])
 if access.device=="cargo" or (page==THROUGH and ship.desktop_input):
  for entry in hints:entry[1]=DeckText.t(entry[1])
 elif page in TAB_PAGES or page in [DECK,MAINTENANCE]:
  for entry in hints:entry[1]=BridgeWords.t(entry[1])
 return hints

func _input(event:InputEvent) -> void:
 if visible and ship.clan_course>0:
  if event.is_action_pressed("cancel_ship") or event.is_action_pressed("ui_cancel"):
   ship.cancel_clan_course()
  if not (event is InputEventMouse or event is InputEventScreenTouch):get_viewport().set_input_as_handled()
  return
 if not is_visible_in_tree() or event.is_action_pressed("pause_ship"):return
 if access.device!="" and not access.valid(ship):
  get_viewport().set_input_as_handled();close();return
 if dock_rig.visible:
  if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:return
  get_viewport().set_input_as_handled()
  dock_rig.handle(event);return
 if papers.visible:
  if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:return
  get_viewport().set_input_as_handled()
  papers.handle(event);return
 if splitter.visible:
  if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:return
  splitter.handle(event);get_viewport().set_input_as_handled();return
 if page==SIGNALS and receiver.reviewing() and event.is_action_pressed("pick_item"):
  receiver.later();get_viewport().set_input_as_handled();return
 if page==SIGNALS and receiver.scanning():
  if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:
   if receiver.tuner.pointer(event):get_viewport().set_input_as_handled()
   return
  if receiver.tuner.input(event):get_viewport().set_input_as_handled();return
  if event.is_action_pressed("pick_item") and receiver.can_listen():
   receiver.listen();get_viewport().set_input_as_handled();return
 if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:return
 if page in [TAILOR,3]:
  boutique.handle(event);get_viewport().set_input_as_handled();return
 if page==SERVICES:
  portal.handle(event);get_viewport().set_input_as_handled();return
 if engineering.visible:
  engineering.handle(event);get_viewport().set_input_as_handled();return
 if event.is_action_pressed("cancel_ship") or event.is_action_pressed("ui_cancel"):
  if not confirmation.is_empty():confirmation.clear();draw_selection()
  else:leave_page()
 elif parts_button.visible and event.is_action_pressed("quick_ship"):request_parts()
 elif services_button.visible and event.is_action_pressed("quick_ship"):browse_services()
 elif page==SIGNALS and (event.is_action_pressed("previous_item") or event.is_action_pressed("next_item")):
  if items.size()>1:select(posmod(index+(1 if event.is_action_pressed("next_item") else -1),items.size()))
 elif page==ATLAS_OFFICE and (event.is_action_pressed("previous_item") or event.is_action_pressed("next_item")):
  atlas_office.turn(1 if event.is_action_pressed("next_item") else -1)
 elif page==TROPHIES and (event.is_action_pressed("previous_item") or event.is_action_pressed("next_item")):
  gallery.turn(1 if event.is_action_pressed("next_item") else -1)
 elif page==PORT_MAP and (event.is_action_pressed("previous_item") or event.is_action_pressed("next_item")):
  wayfinder.turn(1 if event.is_action_pressed("next_item") else -1)
 elif page==WORKS and (event.is_action_pressed("previous_item") or event.is_action_pressed("next_item")):
  interchange.cycle(1 if event.is_action_pressed("next_item") else -1)
 elif page==WORKS and event.is_action_pressed("pick_item"):
  if interchange.cancel.visible:interchange.review_release()
  elif interchange.overview.visible:interchange.open_overview()
 elif page in [LOGBOOK,RECORD] and (event.is_action_pressed("previous_item") or event.is_action_pressed("next_item")):
  instrument.turn(1 if event.is_action_pressed("next_item") else -1)
 elif page==BOARD and desk.journal.visible and (event.is_action_pressed("pick_item") or (event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_TAB)):
  desk.open_journal()
 elif page==BOARD and (event.is_action_pressed("previous_item") or event.is_action_pressed("next_item")):
  desk.cycle(1 if event.is_action_pressed("next_item") else -1)
 elif page==COMPANY and not ship.flight.avionics.world.company.book.is_empty() and (event.is_action_pressed("previous_item") or event.is_action_pressed("next_item")):
  business.cycle(1 if event.is_action_pressed("next_item") else -1)
 elif instrument==exchange and exchange.sales.visible and event.is_action_pressed("next_item"):exchange.open_sales()
 elif instrument==exchange and exchange.order.visible and event.is_action_pressed("previous_item"):exchange.view_order()
 elif page==WAREHOUSE and event.is_action_pressed("previous_item"):call_hauler()
 elif page in TAB_PAGES and terminal<0 and event.is_action_pressed("previous_item"):cycle_tab(-1)
 elif page in TAB_PAGES and terminal<0 and event.is_action_pressed("next_item"):cycle_tab(+1)
 elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
  var t:=int(event.axis==JOY_AXIS_TRIGGER_RIGHT)
  if event.axis_value>0.6 and not trigger_down[t]:trigger_down[t]=true;cycle_category(1 if t else -1)
  elif event.axis_value<0.3:trigger_down[t]=false
 elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_COMMA,KEY_PERIOD]:
  cycle_category(-1 if event.keycode==KEY_COMMA else 1)
 elif instrument and handle_strip(event):pass
 elif page==2 and (event.is_action_pressed("ui_left",true) or event.is_action_pressed("ui_right",true)):
  select(index%3+(3 if event.is_action_pressed("ui_right",true) else 0))
 elif event.is_action_pressed("ui_down",true):step(entries.columns)
 elif event.is_action_pressed("ui_up",true):step(-entries.columns)
 elif (entries.columns>1 or page==3) and event.is_action_pressed("ui_left",true):step(-1)
 elif (entries.columns>1 or page==3) and event.is_action_pressed("ui_right",true):step(1)
 elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):request_action()
 get_viewport().set_input_as_handled()


func handle_strip(event:InputEvent) -> bool:
 var dir:=Vector2i.ZERO
 for key in ["ui_left","ui_right","ui_up","ui_down"]:
  if event.is_action_pressed(key,true):
   dir={"ui_left":Vector2i.LEFT,"ui_right":Vector2i.RIGHT,"ui_up":Vector2i.UP,"ui_down":Vector2i.DOWN}[key];break
 if dir==Vector2i.ZERO:return false
 if page==SIGNALS and (receiver.scanning() or receiver.reviewing()):return true
 if page==SIGNALS and dir.y and receiver.can_choose():receiver.choose_target(dir.y>0);return true
 if page==0:bridge.move_selection(dir);return true
 if page==COMPANY:business.move_selection(dir);return true
 if page==PORT_MAP:wayfinder.move_selection(dir);return true
 if page==WORKS:interchange.move_selection(dir);return true
 if page==RECORD:service_album.move_selection(dir);return true
 if instrument==album and dir.x and album.arrows[0].visible:album.turn(dir.x);return true
 if instrument==public_yard:return public_yard.move_cursor(dir)
 if page!=FLEET or not yard.select_module(dir):step(dir.x+dir.y)
 return true

func step(delta:int) -> void:
 if items.is_empty():return
 if page in [1,BOARD] and items.size()<=entries.columns:delta=signi(delta)
 var next:=clampi(index+delta,0,items.size()-1)
 if next!=index:select(next)

func port_entries(a) -> void:
 var district=ship.flight.station_rooms[0].concourse
 latest_label.text=a.CATALOG[0].name;atlas_count.text="Berth 01"
 for stop:String in district.STOPS:
  if stop=="berth" and ship.visit_berth()!=ship.flight.berth:continue
  var info:String={"berth":"Return aboard using the lift.","departures":"Check the timetable and board passengers.","port_service":"Check production and reserve a supply run.","loading_bay":"Collect, dispatch or receive a shipment.","mess":"Prepare a meal with ingredients from your inventory.","pier":"Tickets and boarding for the Willow passenger shuttle."}[stop]
  add_entry(district.STOPS[stop][1],"",info,stop)

func sync_blooms() -> void:
 var g=ship.region_session.garden
 if items.is_empty() or port_chart.crown.is_empty():return
 latest_label.text=g.Lodge.watch_text("Everbloom · Moths down %d/%d")%[g.kills%g.GOAL,g.GOAL]
 if port_chart.crown.points.size()==g.buds+1:
  var unchanged:=true
  for id in port_chart.crown.points:
   if id>0 and not g.entities.has(id):unchanged=false;break
  if unchanged:return
 var chosen:String=items[index].id
 refresh()
 for i in items.size():
  if items[i].id==chosen:index=i;draw_selection();return

func crown_entries() -> void:
 var g=ship.region_session.garden
 var p:Vector3=ship.echoes.to_local(ship.walker.global_position)
 nameplate.text="Crown Isle"
 latest_label.text=g.Lodge.watch_text("Everbloom · Moths down %d/%d")%[g.kills%g.GOAL,g.GOAL]
 atlas_count.text=g.Lodge.watch_text("Closed buds %d")%g.buds
 for id in g.entities:
  var e:Dictionary=g.entities[id]
  if e.kind!=2:continue
  var rise:=roundi(e.p.y-g.TIP-p.y)
  add_entry(g.Lodge.watch_text("%s · Bud %02d")%[DeckText.L.t(g.NAMES[g.primary(id)],"goods"),id],
   g.Lodge.watch_text("%d m   ·   %s")%[ceili(p.distance_to(e.p)),(g.Lodge.watch_text("%+d m")%rise if abs(rise)>3 else g.Lodge.watch_text("Same level"))],
   g.Lodge.watch_text("Strike the closed bud to crack its shell. Every pilot within 36 m when it opens gets a full share."),"bloom-"+str(id))
  items.back().bloom=id
 add_entry(DeckText.L.t("Landing pad","atlas-office"),DeckText.L.t("%d m","atlas")%ceili(g.xz(p).distance_to(g.PAD)),
  g.Lodge.watch_text("The harbour is safe. Hunt inland, solo or together. Five moths down and a bud grows. It stays shut until someone cracks the shell."),"crown-pad")
 items.back().bloom=-1
 for code in g.Lodge.STOPS:
  var stop:Array=g.Lodge.STOPS[code]
  add_entry(g.Lodge.watch_text(stop[0]),DeckText.L.t("%d m","atlas")%ceili(p.distance_to(stop[1])),g.Lodge.watch_text(stop[2]),"crown"+str(code))
  items.back().bloom=code

func trail_entries(trail) -> void:
 nameplate.text=ship.flight.NAMES[ship.visit_berth()]
 latest_label.text=trail.title
 var at:Vector3=trail.frame.to_local(ship.walker.global_position)
 atlas_count.text="Elevation  %+d m"%roundi(at.y)
 for kind in trail.places:
  if not trail.stops.has(kind):continue
  var i:int=trail.stops[kind]
  var stop:Dictionary=trail.nodes[i]
  var length:float=trail.walk_distance(at,trail.route(at,i))
  add_entry(stop.name,"%d m on foot   ·   %+d m"%[ceili(length),roundi(stop.p.y-at.y)],trail.places[stop.kind],"trail-"+stop.kind)
  items.back().stop=i
 if local_port()<0:
  var call:=Quay.Repair.offer(self)
  if not call.is_empty() and call.scope.origin.kind=="ark":
   add_entry(call.name,call.measure,call.body,"loader-call")
   items.back().loader_order=call
