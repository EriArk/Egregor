# SPDX-License-Identifier: GPL-3.0-or-later
extends "captain_strip.gd"
## The fitting stand uses only local meshes. The selected server row is still
## the sole source of ownership, price and the checkout id.
const Garment=preload("fitting_garment.gd")
const Plate=preload("fabricator_plate.gd")
const SLOTS:=["all","set","top","bottom","boots","hat"]
const NAMES:=["All","Sets","Tops","Bottoms","Boots","Hats"]
const SWATCHES:=[Color("81d7bd"),Color("c6abff"),Color("ffc884"),Color("8abaff"),Color("b9de79"),Color("99e4ff")]
var filters:Array[Button]=[]
var turns:Array[Button]=[]
var group:="all"
var visible_rows:Array[int]=[]
var view:SubViewport
var mannequin:Node3D
var mirror:TextureRect
var garment:Node3D
var concealed:Array[MeshInstance3D]=[]
var source:int
var angle:=-.28
var slot:=-1
var style:=-1
const Order=preload("shop_order.gd")
const Counter=preload("res://scripts/world_paper.gd")
const Words=preload("game_language.gd")
const Pointer=preload("menu_pointer.gd")
const PLATES=preload("res://assets/mise/plates.png")
const CREAM=Counter.CREAM
const PAPER=Counter.PAPER
const TEXT=Counter.TEXT
const SEA=Counter.SEA
const SOFT=Counter.SOFT
const SUN=Counter.SUN
const BROWN=Color("91501d")
const RED=Color("a44031")
var cart:=Order.new()
var groups:=[]
var names:=[]
var adds:Array[Button]=[]
var minus:Array[Button]=[]
var plus:Array[Button]=[]
var payment:Button
var back_button:Button
var alternate:Button
var discard:Button
var plan_filters:Array[Button]=[]
var plans=preload("blueprint_board.gd").new()
var paging:Array[Button]=[]
var confirm:Button
var cancel:Button
var cover:Control
var show_model:=true
var in_cart:=false
var cursor:=0
var tab_focus:=-1
var cart_action:=""
var offset:=0
var kind:=""
var pilot:=""
var result:=""
var timer:=0.
var confirm_focus:=false
var last_pointer:=false
var old_model:=""
var wallet:
 get:return pc.workshop

func t(source:String)->String:return Words.t(source,"stalls-paper")

func input_surface()->String:
 return "boutique/%s/%s/%s/%s/%s/%s"%[kind,group,first,in_cart,show_model,cart.phase]

func setup(computer):
 capacity=9
 super.setup(computer)
 heading_font=Counter.face()
 mouse_filter=MOUSE_FILTER_STOP
 for i in 3:plan_filters.append(hit(Rect2(320+i*123,136,116,42),"",filter_by.bind(["all","clothes","case"][i])))
 for i in 6:filters.append(hit(Rect2(),"",filter_index.bind(i)))
 for i in capacity:
  var r:=Rect2(Counter.GRID+Counter.PITCH*Vector2(i%3,floori(i/3.)),Counter.TILE)
  buttons[i].position=r.position;buttons[i].size=r.size
  adds.append(hit(Rect2(r.position+Vector2(142,0),Vector2(45,44)),t("Add"),change_at.bind(i)))
 for i in 4:
  minus.append(hit(Rect2(866,210+i*74,42,42),t("Remove"),adjust.bind(i,-1)))
  plus.append(hit(Rect2(934,210+i*74,42,42),t("Add"),adjust.bind(i,1)))
 for i in 2:
  turns.append(hit(Rect2(785+i*343,298,48,48),t("Turn"),rotate_model.bind(1 if i==0 else -1)))
  paging.append(hit(Rect2(1085+i*52,136,44,42),t("Scroll"),scroll_rows.bind(-1 if i==0 else 1)))
  arrows[i].position=Vector2(516+125*i,136);arrows[i].size=Vector2(45,42)
 mirror=TextureRect.new();add_child(mirror)
 mirror.mouse_filter=MOUSE_FILTER_IGNORE
 mirror.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 mirror.position=Vector2(855,175);mirror.size=Vector2(251,296)
 back_button=hit(Counter.BACK,t("Back"),go_back)
 payment=hit(Counter.ACTION,t("Buy"),main_button)
 alternate=hit(Rect2(779,132,213,50),t("Basket"),toggle)
 discard=hit(Rect2(1093,132,88,45),t("Clear"),clear)
 cover=Control.new();add_child(cover);cover.size=Counter.CANVAS;cover.hide()
 cancel=hit(Rect2(421,423,199,61),t("Back"),cancel_review)
 confirm=hit(Rect2(642,423,220,61),t("Confirm"),approve)
 visibility_changed.connect(dispose)
 set_process(false)

func dispose():
 if is_visible_in_tree():return
 mirror.texture=null
 if is_instance_valid(view):view.queue_free()
 view=null;mannequin=null;garment=null;concealed.clear()
 source=0;angle=-.28;group="all";kind="";old_model="";pilot=""
 tab_focus=-1;cart_action=""
 cart.reset();in_cart=false;show_model=true;cursor=0;offset=0;result=""
 set_process(false)
func ensure_model()->bool:
 var walker=pc.ship.walker
 if not is_instance_valid(walker.skeleton):return false
 if is_instance_valid(view) and source==walker.visual.get_instance_id():return true
 if is_instance_valid(view):view.queue_free()
 source=walker.visual.get_instance_id()
 view=SubViewport.new();view.own_world_3d=true;view.size=Vector2i(462,545)
 view.transparent_bg=true;view.render_target_update_mode=SubViewport.UPDATE_DISABLED
 add_child(view);mirror.texture=view.get_texture()
 mannequin=walker.fitting_copy()
 mannequin.scale=Vector3.ONE
 view.add_child(mannequin)
 var camera:=Camera3D.new()
 camera.projection=Camera3D.PROJECTION_ORTHOGONAL
 camera.size=1.25;camera.position=Vector3(0,.54,2.5)
 view.add_child(camera)
 for item in [[Vector3(-27,33,0),1.23,Color("fff4df")],[Vector3(15,-55,0),.69,Color("d5ecff")],[Vector3(-25,165,0),1.4,Color("b0efff")]]:
  var light:=DirectionalLight3D.new()
  view.add_child(light);light.rotation_degrees=item[0];light.light_energy=item[1];light.light_color=item[2]
 return true

func rotate_model(step:int):
 if not is_instance_valid(mannequin) or not mirror.visible:return
 angle+=step*PI/4
 mannequin.rotation.y=angle
 view.render_target_update_mode=SubViewport.UPDATE_ONCE

func dress():
 mirror.visible=show_model and kind=="tailor" and style>=0 and slot>0 and ensure_model()
 for b in turns:b.visible=mirror.visible
 if not mirror.visible:return
 var model_id:="%d:%d:%d"%[source,slot,style]
 if old_model==model_id:return
 old_model=model_id
 if is_instance_valid(garment):garment.release();garment.free()
 for part in concealed:
  if is_instance_valid(part):part.show()
 concealed.clear()
 var key:String=Garment.STYLES[style]
 var look:Dictionary=Garment.full_set(key) if slot==1 else {Garment.SLOTS[slot-2]:key}
 var worn:Array=pc.ship.walker.worn_items
 for part in mannequin.find_children("*","MeshInstance3D",true,false):
  if not part.visible:continue
  for entry in look:
   var i:int=Garment.SLOTS.find(entry)
   var index:int=[0,1,3,5][i]
   var name_on_body:String=str(worn[index]) if index<worn.size() else ""
   if str(part.name) in [name_on_body,["shirt","shorts","shoes","hat"][i]]:
    concealed.append(part);part.hide();break
 garment=Garment.new();mannequin.add_child(garment)
 garment.build(look,mannequin.find_children("*","Skeleton3D",true,false)[0])
 rotate_model(0)

func part_of(row:Dictionary)->String:
 var item:Dictionary=row.get("offer",{})
 if kind=="plans":return "case" if item.get("sku")=="empty" else "clothes"
 if kind=="curios":return "scenes" if item.get("kind")=="scene" else "goods"
 return str(item.get("sku","")).get_slice(".",1)

func select_tab(i:int):
 if kind=="plans":pc.choose_tab(i)
 else:filter_by(groups[i])

func filter_index(i:int):
 if cart.phase=="browse":select_tab(i)

func filter_by(value:String):
 tab_focus=-1;cart_action="";queue_redraw()
 if value==group or cart.phase!="browse":return
 var target:int=pc.items.find_custom(func(row):return value=="all" or part_of(row)==value)
 if target>=0:
  group=value;in_cart=false;show_model=true;pc.select(target)

func navigate(step:int):
 var n:int=visible_rows.find(pc.index)
 if n>=0:pc.select(visible_rows[clampi(n+step,0,visible_rows.size()-1)])

func wheel(e:InputEvent):
 if cart.phase!="browse":return
 if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
  var step:=1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
  if get_local_mouse_position().x>752:scroll_rows(step)
  else:turn(step)
  get_viewport().set_input_as_handled()

func _gui_input(e:InputEvent):wheel(e)

func choose(i:int):
 if cart.phase!="browse" or first+i>=visible_rows.size():return
 tab_focus=-1;cart_action=""
 in_cart=false;show_model=true;cart.message="";result=""
 pc.select(visible_rows[first+i])

func turn(dir:int):
 if cart.phase!="browse":return
 tab_focus=-1
 var n:=first+dir*capacity
 if n>=0 and n<visible_rows.size():pc.select(visible_rows[n])

func scroll_rows(step:int):
 if cart.phase!="browse":return
 cart_action=""
 offset=clampi(offset+step,0,maxi(0,cart.lines.size()-4))
 cursor=offset;present()

func toggle():
 if cart.phase!="browse":return
 tab_focus=-1;cart_action=""
 in_cart=not in_cart;show_model=not in_cart
 cursor=offset;present()

func clear():
 if cart.phase!="browse":return
 cart_action=""
 cart.lines.clear();cart.message="";result="";in_cart=false;empty_check();present()

func empty_check():
 if cart.lines.is_empty() and not in_cart:show_model=true
 cursor=clampi(cursor,0,maxi(0,cart.lines.size()-1))
 offset=clampi(offset,0,maxi(0,cart.lines.size()-4))

func adjust(i:int,delta:int):
 if cart.phase!="browse" or i<0 or i+offset>=cart.lines.size():return
 cart_action=""
 cart.change(cart.lines.values()[offset+i],delta)
 result="";empty_check();present()

func change_at(i:int):
 if first+i<visible_rows.size():choose(i);pick()

func balance()->int:
 return int(wallet.inventory.get("sparks",-1)) if wallet.profile_id==pc.ship.profile else -1

func open_for_business()->bool:
 if wallet.profile_id!=pc.ship.profile or pc.ship.profile.is_empty():return false
 if pc.terminal>=0 and pc.terminal!=pc.local_port():return false
 if kind=="plans":return pc.online() and wallet.inventory.has("revision") and not wallet.busy
 return wallet.tailor_checkout and wallet.tailor_request=="" and wallet.tailor_page.get("payments_available",false) and not wallet.tailor_page.get("checkout_pending",false) and wallet.inventory.get("player_id","")==wallet.tailor_page.get("player_id") and not wallet.receipt_pending

func pick():
 if cart.phase!="browse" or pc.items.is_empty():return
 var row:Dictionary=pc.items[pc.index]
 if row.id=="receipt" or row.id=="catalogue":
  if wallet.tailor_request=="":
   wallet.ask_tailor({"action":"resolve"} if row.id=="receipt" else {})
   if row.id=="catalogue":wallet.refresh_workshop()
  return
 if kind=="plans" and row.offer.owned:pc.open_plan(row.offer.sku);return
 if not open_for_business() or row.offer.get("owned",false):return
 var remove:bool=cart.lines.has(row.id) and not Order.repeatable(row.offer)
 cart.change(row.offer,-1 if remove else 1);result="";show_model=false
 offset=maxi(0,cart.lines.size()-4);empty_check();present()

func main_button():
 if cart.phase!="browse" or pc.items.is_empty() or payment.disabled:return
 tab_focus=-1
 if show_model and not cart.lines.is_empty():
  if cart.lines.has(pc.items[pc.index].id):toggle()
  else:pick()
 else:begin()

func begin():
 if cart.phase!="browse" or pc.items.is_empty():return
 tab_focus=-1
 if in_cart and cart.lines.is_empty():toggle();return
 if cart.lines.is_empty() or pc.items[pc.index].id=="catalogue":pick();return
 if not open_for_business() or balance()<cart.total():return
 in_cart=true;show_model=false;confirm_focus=false
 cart.start(wallet.inventory.player_id,kind=="plans");present()

func cancel_review():
 cart.cancel();present()

func approve():
 if cart.phase!="review":return
 if not open_for_business() or balance()<cart.total() or wallet.inventory.get("player_id")!=cart.player:
  cancel_review();cart.message="Check your balance and what’s still in stock.";return
 cart.buy();present()

func go_back():pc.leave_page()
func back()->bool:
 if cart.phase=="sending":return true
 if cart.phase!="browse":cancel_review();return true
 if tab_focus>=0:tab_focus=-1;queue_redraw();return true
 if in_cart:toggle();return true
 return false

func checkout_next():
 if cart.legacy_key!="" or wallet.busy or not wallet.tailor_request.is_empty():return
 if not open_for_business() or cart.player!=wallet.inventory.get("player_id"):
  cart.phase="stopped";cart.message="Check your account and what’s in stock.";return
 if cart.lines.is_empty():cart.phase="complete";return
 var item:Dictionary=cart.lines.values()[0]
 var i:int=pc.items.find_custom(func(row):return row.id==item.id)
 if i<0 or not Order.same(pc.items[i].offer,item) or pc.items[i].offer.get("owned",false) or balance()<item.price:
  cart.phase="stopped";cart.message="Stock or balance changed.";return
 if kind=="plans":
  if not wallet.pending_order(cart.player).is_empty():cart.phase="stopped";cart.message="Check your previous order.";return
  cart.legacy_key=str(wallet.serial+1)
  wallet.commit("buy",{"offer":item.id,"price":item.price,"player_id":cart.player})
 else:
  cart.legacy_key=str(wallet.serial+1)
  wallet.ask_tailor({"action":"store","offer":item.id,"price":item.price})

func receipt(key:String,problem:String):
 if cart.phase!="sending" or key!=cart.legacy_key:return
 cart.legacy_key=""
 if problem!="":
  cart.phase="stopped";cart.message=Order.reason(problem)
  if problem in ["connection_timeout","checkout_pending"]:cart.lines.clear();cart.message="Check your inventory before you order again."
 else:
  cart.acknowledge(cart.lines.keys()[0])
  if cart.lines.is_empty():cart.phase="complete"

func finish():
 var online:bool=cart.phase=="complete"
 var refresh_store:bool=not cart.request.is_empty() or cart.token!="" or cart.received>0 or wallet.receipt_pending or cart.phase=="uncertain"
 result=(t("Purchased  ·  %d items")%cart.received if cart.received>1 else t("Purchase complete")) if online else cart.message
 if cart.phase=="uncertain":
  wallet.receipt_pending=true;cart.lines.clear()
  result="Check your last receipt before you order again."
 elif not online and cart.received:result=t("%d delivered. ")%cart.received+t(result)
 cart.phase="browse";cart.request="";cart.message="";cart.legacy_key=""
 in_cart=false;empty_check()
 if kind!="plans" and wallet.tailor_request.is_empty() and refresh_store:
  wallet.ask_tailor()
  wallet.refresh_looks();wallet.refresh_workshop()
 present()

func _process(dt:float):
 timer-=dt
 if timer>0:return
 timer=.12
 if not is_visible_in_tree() or pc.items.is_empty():return
 if pilot!=pc.ship.profile:pc.close();return
 if cart.phase=="sending" and cart.request=="":
  if Time.get_ticks_msec()>cart.deadline:
   cart.phase="stopped";cart.lines.clear();cart.message="Check your inventory before you order again."
  else:checkout_next()
 var updated:=cart.poll()
 if cart.phase in ["complete","stopped","uncertain"]:finish()
 elif updated:present()
 if last_pointer!=Pointer.steering():queue_redraw()

func present():
 if pc.items.is_empty():return
 if not pc.ship.prompts.device_changed.is_connected(queue_redraw):pc.ship.prompts.device_changed.connect(queue_redraw)
 if not wallet.shop_receipt.is_connected(receipt):wallet.shop_receipt.connect(receipt)
 var service:String="plans" if pc.page==3 else pc.shop_kind
 if kind!=service or pilot!=pc.ship.profile:
  tab_focus=-1;cart_action="";heading_font=Counter.face()
  cart.reset();kind=service;pilot=pc.ship.profile;group="all"
  show_model=true;in_cart=false;offset=0;result=""
 set_process(true)
 groups=SLOTS if kind=="tailor" else ["all","goods","scenes"] if kind=="curios" else ["all"]
 names=NAMES if kind=="tailor" else ["All","Supplies","Decor"] if kind=="curios" else ["Meals"]
 if kind=="plans":names=pc.TABS;groups=["all","clothes","case"]
 for j in plan_filters.size():
  plan_filters[j].visible=kind=="plans"
  plan_filters[j].accessibility_name=t(pc.FILTERS[j])
 var row:Dictionary=pc.items[pc.index]
 if kind=="plans":plans.describe(pc,row)
 if wallet.tailor_page.get("checkout_pending",false) and kind!="plans" and cart.phase=="browse":
  cart.lines.clear();in_cart=false;empty_check()
 if group!=part_of(row):group="all"
 var slots:={}
 var stock:=[]
 visible_rows.clear()
 for i in pc.items.size():
  var item:Dictionary=pc.items[i]
  if item.has("offer"):stock.append(item.offer)
  var part:=part_of(item);slots[part]=true
  if group=="all" or part==group:visible_rows.append(i)
 if not stock.is_empty() and (kind!="plans" or pc.online()):
  cart.reconcile(stock);empty_check()
 for i in filters.size():
  var btn:=filters[i];btn.visible=i<names.size()
  if not btn.visible:continue
  btn.position=Counter.HEADER.position+Vector2(i*(720./names.size() if kind=="plans" else 120),0)
  btn.size=Vector2(720./names.size()-8 if kind=="plans" else 108,Counter.HEADER.size.y)
  btn.accessibility_name=t(names[i])
  btn.disabled=kind!="plans" and i>0 and not slots.has(groups[i])
 if tab_focus>=0 and (tab_focus>=groups.size() or (kind!="plans" and filters[tab_focus].disabled)):tab_focus=-1
 if cart.lines.is_empty() or not in_cart:cart_action=""
 var n:int=visible_rows.find(pc.index)
 first=n-n%capacity
 for i in capacity:
  var b:=buttons[i]
  b.visible=i+first<visible_rows.size()
  adds[i].hide()
  if not b.visible:continue
  var item:Dictionary=pc.items[visible_rows[i+first]]
  b.accessibility_name=item.name+" "+item.measure
  adds[i].visible=item.has("offer") and not item.offer.get("owned",false) and open_for_business()
  adds[i].accessibility_name=t("Remove %s" if cart.lines.has(item.id) and not Order.repeatable(item.offer) else "Add %s")%item.name
 for i in 2:
  var b:=arrows[i];b.visible=visible_rows.size()>capacity
  b.disabled=first==0 if i==0 else first+capacity>=visible_rows.size()
  # Leave the title row to the secondary filters on the ship's Market tab.
  b.position.y=22 if kind=="plans" else 136
  b.position.x=(751 if kind=="plans" else 516)+125*i
  paging[i].visible=not show_model and cart.lines.size()>4
  paging[i].disabled=offset==0 if i==0 else offset+4>=cart.lines.size()
 slot=SLOTS.find(part_of(row))
 style=Garment.STYLES.find(str(row.get("offer",{}).get("sku","")).get_slice(".",0))
 dress()
 alternate.visible=row.has("offer") or not cart.lines.is_empty()
 alternate.accessibility_name=t("Back to items") if in_cart else t("Open basket · %d items")%cart.units()
 discard.visible=not show_model and not cart.lines.is_empty()
 discard.position.x=996 if paging[0].visible else 1093
 discard.size.x=80 if paging[0].visible else 88
 # The same rects drive pointer input, touch and controller highlighting.
 alternate.size.x=211 if paging[0].visible else 286
 var stride:=cart_stride()
 for i in 4:
  minus[i].visible=not show_model and offset+i<cart.lines.size()
  for control in [minus[i],plus[i]]:control.position.y=188+stride*(i+.5)-(9 if stride==74 else 2)
  plus[i].visible=minus[i].visible and Order.repeatable(cart.lines.values()[offset+i])
  minus[i].size.x=42 if plus[i].visible else 119
 cover.visible=cart.phase!="browse"
 cancel.visible=cart.phase in ["quoting","review"];confirm.visible=cart.phase=="review"
 payment.disabled=not open_for_business() or balance()<cart.total()
 if cart.lines.is_empty():
  payment.disabled=wallet.tailor_request!="" if not row.has("offer") else not open_for_business() or (row.offer.get("owned",false) and kind!="plans")
 if in_cart and cart.lines.is_empty():payment.disabled=false
 if kind=="plans" and row.offer.price<=0 and not row.offer.owned and show_model:payment.disabled=true
 if show_model and row.has("offer") and not cart.lines.is_empty():
  payment.disabled=not open_for_business() or (row.offer.get("owned",false) and kind!="plans")
 if row.id=="catalogue":
  payment.disabled=wallet.tailor_request!="" or wallet.busy
 pc.action.disabled=payment.disabled or (kind!="plans" and row.get("offer",{}).get("owned",false)) or cover.visible
 pc.action.text=pay_label(row)
 pc.action.visible=true
 payment.accessibility_name=pay_label(row)
 queue_redraw()

func move_tab(dx:int):
 for i in range(1,groups.size()+1):
  var next:=posmod(tab_focus+i*dx,groups.size())
  if kind=="plans" or not filters[next].disabled:
   tab_focus=next;queue_redraw();return

func move_cart(dx:int,dy:int,ok:bool):
 if cart.lines.is_empty():
  if ok:toggle()
  return
 if cart_action!="":
  if (cart_action=="clear" and dy>0) or (cart_action=="pay" and dy<0):
   cart_action="";queue_redraw()
  elif ok:
   if cart_action=="clear":clear()
   elif not payment.disabled:begin()
  return
 if dy:
  var next:=cursor+dy
  if next<0:cart_action="clear"
  elif next>=cart.lines.size():cart_action="pay"
  else:
   cursor=next
   offset=clampi(offset,maxi(0,cursor-3),cursor)
  present()
 elif dx or ok:adjust(cursor-offset,-1 if ok else dx)

func handle(e:InputEvent):
 if e.is_action_pressed("cancel_ship") or e.is_action_pressed("ui_cancel"):go_back();return
 var ok:bool=e.is_action_pressed("interact") or e.is_action_pressed("ui_accept")
 var dx:=int(e.is_action_pressed("ui_right",true))-int(e.is_action_pressed("ui_left",true))
 var dy:=int(e.is_action_pressed("ui_down",true))-int(e.is_action_pressed("ui_up",true))
 if cover.visible:
  if cart.phase=="review":
   if dx:confirm_focus=dx>0;queue_redraw()
   if ok:
    if confirm_focus:approve()
    else:cancel_review()
  return
 if pc.items.is_empty():return
 if (e is InputEventJoypadButton and e.is_action_pressed("decorate")) or (e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_C):begin();return
 if e.is_action_pressed("pick_item") or (e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_TAB):toggle();return
 if e.is_action_pressed("next_item") or e.is_action_pressed("previous_item"):
  var step:=-1 if e.is_action_pressed("previous_item") else 1
  if kind=="plans":pc.cycle_tab(step)
  elif mirror.visible:rotate_model(-step)
  else:turn(step)
  return
 if e is InputEventJoypadMotion and e.axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
  var trigger:=int(e.axis==JOY_AXIS_TRIGGER_RIGHT)
  if e.axis_value>.6 and not pc.trigger_down[trigger]:pc.trigger_down[trigger]=true;pc.cycle_category(1 if trigger else -1)
  elif e.axis_value<.3:pc.trigger_down[trigger]=false
 elif e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_COMMA,KEY_PERIOD]:
  pc.cycle_category(-1 if e.keycode==KEY_COMMA else 1)
 elif in_cart:move_cart(dx,dy,ok)
 elif tab_focus>=0:
  if dx:move_tab(dx)
  elif dy>0:tab_focus=-1;queue_redraw()
  elif ok:filter_by(groups[tab_focus])
 elif dy<0 and visible_rows.find(pc.index)<3 and groups.size()>1:
  tab_focus=maxi(0,groups.find(group));queue_redraw()
 elif dx or dy:navigate(dx+dy*3)
 elif ok:pick()

func pay_label(row:Dictionary)->String:
 if row.id=="catalogue":return t("Checking…") if wallet.busy or wallet.tailor_request!="" else t("Refresh")
 if kind=="plans" and row.offer.price<=0 and not row.offer.owned and show_model:return t("Price unavailable")
 if show_model and row.has("offer") and not cart.lines.is_empty():
  if cart.lines.has(row.id):return t("View basket")
  if row.offer.get("owned",false):return t("Open in Fabricator") if kind=="plans" else t("Already owned")
  return t("Add to basket")
 if not cart.lines.is_empty():
  if balance()<0:return t("Balance unavailable")
  if balance()<cart.total():return t("Need %d more Sparks")%(cart.total()-balance())
  return t("Buy for %d Sparks")%cart.total() if open_for_business() else t("Shop unavailable")
 if in_cart:return t("Continue shopping")
 if row.id=="receipt":return t("Check last receipt")
 if not row.has("offer"):return t("Refresh")
 if row.offer.get("owned",false):return t("Open in Fabricator") if kind=="plans" else t("Already owned")
 return t("Add to basket") if open_for_business() else t("Shop unavailable")

func label(at:Vector2,words:String,w:float,px:int,ink:Color,align:=0):
 var font:=Counter.face(1000) if px>=30 else heading_font
 while px>14 and font.get_string_size(words,0,-1,px).x>w:px-=1
 draw_string(font,at,words,align,w,px,ink)

func pill(r:Rect2,words:String,fill:Color,ink:Color,px:=19,focus:=false):
 var radius:=int(r.size.y*.5)
 var lip:=Color("106451") if fill==SEA else Color("715b353d")
 box(Rect2(r.position+Vector2(0,3),r.size),lip,lip,radius,0)
 box(r,fill,CREAM if focus else fill,radius,3 if focus else 0)
 label(r.position+Vector2(6,r.size.y*.5+px*.34),words,r.size.x-12,px,ink,1)

func art(item:Dictionary,at:Vector2,side:float):
 var sku:String=item.get("sku","")
 var line:=Garment.STYLES.find(sku.get_slice(".",0))
 var column:=0 if item.kind=="blueprint" else SLOTS.find(sku.get_slice(".",1))-1
 if line>=0 and column>=0:
  var cell:=Plate.ATLAS.get_width()/5
  var dst:=Rect2(at-Vector2.ONE*side*.5,Vector2.ONE*side)
  var src:=Rect2(column*cell,line*cell,cell,cell)
  draw_texture_rect_region(Plate.ATLAS,Rect2(dst.position+Vector2(0,3),dst.size),src,Color("52422030"))
  draw_texture_rect_region(Plate.ATLAS,dst,src)
 elif item.kind=="food":
  var i:int=pc.ship.galley.BOOK.data.recipes.find_custom(func(d):return d.id==sku)
  if i>=0:
   var d:=Vector2(1.54,.963)*side
   draw_texture_rect_region(PLATES,Rect2(at-d*.5,d),Rect2((i%4)*512,(i/4)*320,512,320))
  else:S.Icons.draw(self,"tea",at,side*.64,SEA)
 elif sku.to_lower()=="empty":
  draw_set_transform(at,-.15,Vector2.ONE*side/119.)
  Plate.draw_cartridge(self,1,Color("74b9b2"))
  draw_set_transform(Vector2.ZERO)
 else:S.Icons.draw(self,"island" if item.kind=="scene" else "boost" if sku=="capacitor" else "tune",at,side*.7,SEA)

func benefits(item:Dictionary)->String:
 var info:=PackedStringArray()
 for key in item.get("effects",{}):
  info.append("+%d %s"%[int(item.effects[key]),t({"health":"HP","mana":"Mana","energy":"Energy"}.get(key,key))])
 if item.get("pieces_owned",0)>0:info.append(t("%d / 4 owned")%int(item.pieces_owned))
 return "    ".join(info)

func _draw():
 if not visible or not pc or pc.items.is_empty() or kind=="":return
 var row:Dictionary=pc.items[pc.index]
 var pad=pc.ship.prompts
 last_pointer=Pointer.steering()
 Counter.backdrop(self,kind=="plans")
 for b in filters:
  if not b.visible:continue
  var i:=filters.find(b)
  var chosen:bool=pc.TAB_PAGES[i]==pc.page if kind=="plans" else groups[i]==group
  pill(b.get_rect(),t(names[i]),SEA if chosen else CREAM,CREAM if chosen else Color("909c93") if b.disabled else TEXT,18,chosen)
 var money:="—" if balance()<0 else t("%d Sparks")%balance()
 pill(Counter.WALLET,"",Color("805537"),CREAM,18,true)
 label(Vector2(974,52),money,96,18,CREAM,1)
 Counter.coin(self,Vector2(954,46),1.17)
 pill(back_button.get_rect(),"‹   "+t("Back"),CREAM,TEXT,19)
 Counter.panels(self)
 Counter.badge(self,Vector2(122,158),{"tailor":"wardrobe","tea":"tea","curios":"market","plans":"ticket"}[kind])
 label(Vector2(156,168),{"tailor":t("Clothing shop"),"tea":t("Moss & Tea"),"curios":t("Curio shop"),"plans":t("Blueprints")}[kind],351 if kind!="plans" else 159,31,Counter.HEAD)
 if kind=="plans":
  for j in plan_filters.size():
   var active:bool=groups[j]==group
   pill(plan_filters[j].get_rect(),t(["All","Clothing","Supplies"][j]),SEA if active else PAPER,CREAM if active else TEXT,17)
 if arrows[0].visible:
  for i in 2:pill(arrows[i].get_rect(),"‹" if i==0 else "›",PAPER,Color("abaf9f") if arrows[i].disabled else TEXT,30)
  var pos:=arrows[0].position+Vector2(46,27)
  if kind=="plans":pill(Rect2(798,22,77,42),"",PAPER,TEXT)
  label(pos,"%d / %d"%[first/capacity+1,ceili(visible_rows.size()/float(capacity))],78,18,TEXT,1)
 for i in capacity:
  if not buttons[i].visible:continue
  var entry:Dictionary=pc.items[visible_rows[first+i]]
  var r:=buttons[i].get_rect()
  var selected:bool=pc.index==visible_rows[first+i] and not in_cart and tab_focus<0
  var chosen:bool=cart.lines.has(entry.id)
  Counter.cell(self,r,chosen,selected)
  if selected and not cover.visible:ring(r,22)
  var item:Dictionary=entry.get("offer",{})
  if item.is_empty():S.Icons.draw(self,"ticket" if entry.id=="receipt" else "market",r.get_center()+Vector2(0,-21),54,SEA)
  else:art(item,r.get_center()-Vector2(0,22),72)
  if adds[i].visible:
   var c:=adds[i].get_rect().get_center()
   draw_circle(c,13,Color("386959") if chosen else Color("fffdf2"),true,-1,true)
   if chosen and not Order.repeatable(item):draw_polyline(PackedVector2Array([c+Vector2(-6,0),c+Vector2(-2,4),c+Vector2(6,-4)]),CREAM,2.5,true)
   else:label(c+Vector2(-12,6),"+",24,20,CREAM if chosen else TEXT,1)
  var title:String=entry.name.trim_suffix(" (4 pieces)").trim_suffix(" blueprint") if not item.is_empty() else t(entry.name)
  label(r.position+Vector2(4,91),title,179,17,TEXT,1)
  var cost:String=t(entry.measure)
  if item.get("price",0)>0 and not item.get("owned",false):
   cost=str(int(item.price))
   var x:float=r.get_center().x-heading_font.get_string_size(cost,0,-1,18).x*.5
   Counter.coin(self,Vector2(x-11,r.position.y+108))
   label(Vector2(x+3,r.position.y+114),cost,90,18,TEXT)
  else:label(r.position+Vector2(4,114),cost,179,17,SEA,1)
 if in_cart and cart.lines.is_empty():
  S.Icons.draw(self,"bag",Vector2(980,301),131,SEA)
  label(Vector2(780,421),t("Your basket is empty"),401,25,TEXT,1)
 elif show_model or cart.lines.is_empty():
  if kind=="plans" and not plans.shell:draw_pieces(row)
  elif mirror.visible:
   for i in 2:pill(turns[i].get_rect(),"‹" if i==0 else "›",PAPER,TEXT,32)
   draw_set_transform(Vector2(980,441),0,Vector2(1,.14))
   draw_circle(Vector2.ZERO,117,Color("d3dfc8"));draw_set_transform(Vector2.ZERO)
  elif row.has("offer"):art(row.offer,Vector2(980,319),223.)
  else:S.Icons.draw(self,"bag",Vector2(980,316),132,Color("c5d7ba"))
  label(Vector2(780,488),row.name if row.has("offer") else t(row.name),401,23,TEXT,1)
  if not alternate.visible:label(Vector2(780,165),t("Try on") if kind=="tailor" else t("Details"),400,26,TEXT)
 else:draw_cart()
 if alternate.visible:
  var r:=alternate.get_rect()
  if show_model:
   pill(r,"",SOFT if cart.units()==0 else SUN,TEXT)
   Counter.badge(self,r.position+Vector2(26,25),"basket")
   label(r.position+Vector2(58,32),t("Basket  ·  %d  /  %d Sparks")%[cart.units(),cart.total()] if cart.units()>0 else t("Basket   ·   Empty"),195,19,TEXT)
   label(r.position+Vector2(259,32),"›",22,26,TEXT)
  else:
   Counter.badge(self,Vector2(803,157),"basket")
   label(Vector2(834,166),t("Basket"),80 if paging[0].visible else 114,31,Counter.HEAD)
   var hint:=t("‹ Items") if in_cart else t("Edit  ›")
   if paging[0].visible:
    pill(Rect2(917,135,73,41),hint,SOFT,TEXT,16)
   else:pill(Rect2(959,135,100,41),hint,SOFT,TEXT,17)
 if discard.visible:pill(discard.get_rect(),t("Clear"),PAPER,RED,17)
 var note:String=t(cart.message if cart.message!="" else result)
 if note=="" and not row.has("offer"):note=t(row.body)
 if note=="" and row.has("offer") and show_model:note=benefits(row.offer)
 if note=="" and kind=="plans" and show_model and plans.shell:note=t("One extra batch   ·   1 Plastic   ·   %d h")%plans.pieces[0].time
 if note=="" and not cart.lines.is_empty() and not show_model and balance()>=cart.total():
  label(Vector2(782,513),t("After purchase"),218,19,TEXT)
  var after:=str(balance()-cart.total())
  Counter.coin(self,Vector2(1164-heading_font.get_string_size(after,0,-1,19).x,507))
  label(Vector2(1000,513),after,179,19,TEXT,2)
 else:label(Vector2(772,515),note,417,17,RED if cart.message!="" else TEXT,1)
 draw_payment(pad,row)
 if cover.visible:draw_modal()
 else:
  if tab_focus>=0:ring((plan_filters if kind=="plans" else filters)[tab_focus].get_rect(),22)
  if cart_action!="":ring(discard.get_rect() if cart_action=="clear" else payment.get_rect(),26)
 Counter.legend(self,legend_items(pad))

func ring(rect:Rect2,radius:int):
 draw_style_box(Counter.frame(Color.TRANSPARENT,Counter.HONEY,0,0,radius,4),rect.grow(4))

func draw_pieces(row:Dictionary):
 for j in plans.pieces.size():
  var part:Dictionary=plans.pieces[j]
  var y:int=218+j*68
  art({"kind":"garment","sku":row.offer.sku+"."+SLOTS[j+2]},Vector2(820,y),65.)
  label(Vector2(872,y-4),part.label,260,20,TEXT)
  if part.time!=null:label(Vector2(1108,y-4),t("%d h")%part.time,68,17,SEA,2)
  var costs:=[]
  for key in part.costs:
   costs.append("%s %s/%d"%[key,str(wallet.units("material",key)) if pc.online() else "–",part.costs[key]])
  label(Vector2(865,y+22),"   ·   ".join(costs),320,17,BROWN)

func draw_payment(keys,row:Dictionary):
 var r:=payment.get_rect()
 var caption:=pay_label(row)
 if payment.disabled:
  pill(r,caption,Color("dde1ce"),TEXT,21)
  return
 var fill:=Color("14957c")
 var radius:=int(r.size.y*.5)
 box(Rect2(r.position+Vector2(0,4),r.size),Color("106451"),Color.TRANSPARENT,radius,0)
 box(r,fill,Color.TRANSPARENT,radius,0)
 var highlight:=S.frame(Color.TRANSPARENT,Color("ffffff42"),0,0,radius,0)
 highlight.border_width_top=3
 draw_style_box(highlight,r)
 if keys.touch or last_pointer or tab_focus>=0:
  label(r.position+Vector2(12,36),caption,r.size.x-24,22,CREAM,1)
  return
 var key:String=keys.menu_key(true) if keys.gamepad else "Enter"
 if not show_model and not cart.lines.is_empty() and cart_action!="pay":key=keys.glyph("decorate") if keys.gamepad else "C"
 elif show_model and cart.lines.has(row.id):key=keys.glyph("pick_item") if keys.gamepad else "Tab"
 var face:bool=keys.gamepad and face_key(key)
 var width:=28. if face else maxf(33.,heading_font.get_string_size(key,0,-1,16).x+14)
 var span:=minf(r.size.x-width-38,heading_font.get_string_size(caption,0,-1,22).x)
 var at:=r.get_center()-Vector2((width+11+span)*.5,0)
 if face:S.Icons.pad_button(self,key,at+Vector2(14,0),CREAM,Counter.HEAD)
 else:
  box(Rect2(at-Vector2(0,14),Vector2(width,28)),CREAM,CREAM,10,0)
  label(at+Vector2(0,6),key,width,16,Counter.HEAD,1)
 label(at+Vector2(width+11,8),caption,span+2,22,CREAM,1)

func cart_stride()->int:
 return 74 if cart.lines.size()>3 else 98 if cart.lines.size()==3 else 104

func draw_cart():
 for i in 2:
  if paging[i].visible:pill(paging[i].get_rect(),"↑" if i==0 else "↓",PAPER,Color("acae9a") if paging[i].disabled else TEXT,20)
 var stride:=cart_stride()
 for i in 4:
  if not minus[i].visible:continue
  var y:=188+stride*i+stride/2
  var item:Dictionary=cart.lines.values()[offset+i]
  if in_cart and cart_action=="" and cursor==offset+i:Counter.row(self,Rect2(772,y-stride/2+3,417,stride-6),true,false,false,19)
  art(item,Vector2(818,y),minf(54. if item.kind=="food" else 78.,stride-8))
  var amount:=str(int(item.price)*int(item.count))
  var price_x:=1178.-heading_font.get_string_size(amount,0,-1,19).x
  label(Vector2(871,y-(12 if stride==74 else 7)),item.title.trim_suffix(" (4 pieces)"),price_x-901,20,TEXT)
  Counter.coin(self,Vector2(price_x-17,y+1))
  label(Vector2(price_x,y+7),amount,1182-price_x,19,TEXT)
  if plus[i].visible:
   pill(minus[i].get_rect().grow(-4),"−",PAPER,TEXT,21)
   label(Vector2(909,minus[i].get_rect().get_center().y+6),str(item.count),26,18,TEXT,1)
   pill(plus[i].get_rect().grow(-4),"+",PAPER,TEXT,21)
  else:pill(minus[i].get_rect().grow(-4),"−  "+t("Remove"),PAPER,RED,16)
  draw_dashed_line(Vector2(780,y+stride/2),Vector2(1180,y+stride/2),Color("d6d2ba"),1.,3.)

func draw_modal():
 draw_rect(Rect2(Vector2.ZERO,size),Color("0b2f2b9e"))
 Counter.draw_sheet(self,Rect2(375,201,530,316),true)
 var review:=cart.phase=="review"
 var sending:=cart.phase=="sending"
 label(Vector2(400,270),t("Confirm purchase") if review else t("Delivering items") if sending else t("Checking prices…"),480,30,TEXT,1)
 label(Vector2(400,329),t("Items  ·  %d  /  %d Sparks")%[cart.units(),cart.total()] if not sending else t("%d delivered")%cart.received,480,25,BROWN,1)
 var caption:=t("Each item has its own receipt.") if cart.units()>1 else t("Your purchase will go to your inventory.")
 if not review:caption=t("Waiting for the shop…") if not sending else t("Please wait for the receipt.")
 label(Vector2(401,383),caption,478,18,TEXT,1)
 if cancel.visible:review_command(cancel,false,not review or not confirm_focus,t("Back"))
 if confirm.visible:review_command(confirm,true,confirm_focus,t("Buy now"))

func review_command(btn:Button,primary:bool,chosen:bool,caption:String):
 var area:=btn.get_rect()
 var ink:=Counter.command(self,area,primary,chosen,btn.is_hovered(),btn.button_pressed)
 label(area.position+Vector2(8.,area.size.y*.5+7.),caption,area.size.x-16.,21,ink,1)

func face_key(key:String)->bool:
 return key in ["A","B","X","Y","×","○","□","△"] or key in Counter.Icons.FACE_DIRECTIONS

func legend_items(keys)->Array:
 if cover.visible:
  if cart.phase=="review":return Counter.decision_hints(keys,confirm_focus,"horizontal",Pointer.steering())
  return []
 if keys.touch:return []
 var pad:bool=keys.gamepad
 var back:=[keys.menu_key(false) if pad else "Esc",t("Back"),pad]
 var hints:Array=[]
 if Pointer.steering():
  hints.append([keys.menu_key(true),Words.t("Click","notebook"),true])
  if arrows[0].visible or paging[0].visible:hints.append(["R3 ↕",Words.t("Scroll","notebook"),false])
  hints.append(back)
  return hints
 var caption:=t("Add to basket")
 var row:Dictionary=pc.items[pc.index]
 if cart_action=="clear":caption=t("Clear basket")
 elif cart_action=="pay":caption=t("Review order") if not payment.disabled else t("Unavailable")
 elif tab_focus>=0:caption=t("Choose")
 elif in_cart:caption=t("Return") if cart.lines.is_empty() else t("Remove")
 elif cart.lines.has(row.id) and not Order.repeatable(row.offer):caption=t("Remove")
 elif not row.has("offer") or row.offer.get("owned",false):caption=t("Choose")
 if tab_focus>=0 or in_cart or (not show_model and not pc.action.disabled):
  hints.append([keys.menu_key(true) if pad else "Enter",caption,pad])
 if alternate.visible:
  var basket:String=keys.glyph("pick_item") if pad else "Tab"
  hints.append([basket,t("Items") if in_cart else t("Basket"),pad and face_key(basket)])
 if not cart.lines.is_empty() and show_model:
  var review:String=keys.glyph("decorate") if pad else "C"
  hints.append([review,t("Review order"),pad and face_key(review)])
 if kind in ["tailor","curios","plans"]:hints.append([keys.glyph("category_pair"),t("Category"),false])
 if mirror.visible or kind=="plans":hints.append([keys.glyph("tab_pair"),t("Turn") if mirror.visible else t("Tabs"),false])
 elif arrows[0].visible:hints.append([keys.glyph("tab_pair"),Words.t("Pages","services-paper"),false])
 hints.append(back)
 return hints
