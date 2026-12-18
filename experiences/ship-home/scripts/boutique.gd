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
const Book=preload("seeker_book.gd")
const PLATES=preload("res://assets/mise/plates.png")
const CREAM=Color("fffae9")
const PAPER=Color("f3ebd6")
const TEXT=Color("234f44")
const SEA=Color("107e6b")
const SOFT=Color("daeed9")
const SUN=Color("ffbc50")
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
var offset:=0
var kind:=""
var pilot:=""
var result:=""
var timer:=0.
var confirm_focus:=false
var last_pad:=false
var old_model:=""
var wallet:
 get:return pc.workshop

func setup(computer):
 capacity=9
 super.setup(computer)
 mouse_filter=MOUSE_FILTER_STOP
 for i in 3:plan_filters.append(hit(Rect2(323+i*129,104,124,43),"",filter_by.bind(["all","clothes","case"][i])))
 for i in 6:filters.append(hit(Rect2(),"",filter_index.bind(i)))
 for i in capacity:
  var r:=Rect2(63+215*(i%3),161+153*floori(i/3.),204,143)
  buttons[i].position=r.position;buttons[i].size=r.size
  adds.append(hit(Rect2(r.position+Vector2(159,2),Vector2(44,45)),"Add",change_at.bind(i)))
 for i in 4:
  minus.append(hit(Rect2(1123,178+i*75,42,43),"Remove",adjust.bind(i,-1)))
  plus.append(hit(Rect2(1174,178+i*75,42,43),"Add",adjust.bind(i,1)))
 for i in 2:
  turns.append(hit(Rect2(804+i*342,305,48,48),"Turn",rotate_model.bind(1 if i==0 else -1)))
  paging.append(hit(Rect2(1097+i*61,103,52,43),"Scroll",scroll_rows.bind(-1 if i==0 else 1)))
  arrows[i].position=Vector2(505+133*i,101);arrows[i].size=Vector2(54,48)
 mirror=TextureRect.new();add_child(mirror)
 mirror.mouse_filter=MOUSE_FILTER_IGNORE
 mirror.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 mirror.position=Vector2(861,151);mirror.size=Vector2(282,333)
 back_button=hit(Rect2(1093,22,147,51),"Back",go_back)
 payment=hit(Rect2(792,546,419,62),"Buy",main_button)
 alternate=hit(Rect2(789,99,288,48),"Basket",toggle)
 discard=hit(Rect2(1119,471,91,40),"Clear",clear)
 cover=Control.new();add_child(cover);cover.size=Vector2(1280,720);cover.hide()
 cancel=hit(Rect2(421,423,199,61),"Back",cancel_review)
 confirm=hit(Rect2(642,423,220,61),"Confirm",approve)
 visibility_changed.connect(dispose)
 set_process(false)

func dispose():
 if is_visible_in_tree():return
 mirror.texture=null
 if is_instance_valid(view):view.queue_free()
 view=null;mannequin=null;garment=null;concealed.clear()
 source=0;angle=-.28;group="all";kind="";old_model="";pilot=""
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
 if kind=="plans":pc.select_page(i)
 else:filter_by(groups[i])

func filter_index(i:int):
 if cart.phase=="browse":select_tab(i)

func filter_by(value:String):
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
 if first+i>=visible_rows.size():return
 in_cart=false;show_model=true;cart.message="";result=""
 pc.select(visible_rows[first+i])

func turn(dir:int):
 var n:=first+dir*capacity
 if n>=0 and n<visible_rows.size():pc.select(visible_rows[n])

func scroll_rows(step:int):
 offset=clampi(offset+step,0,maxi(0,cart.lines.size()-4))
 cursor=offset;present()

func toggle():
 if cart.phase!="browse":return
 in_cart=not in_cart;show_model=not in_cart
 cursor=offset;present()

func clear():
 if cart.phase!="browse":return
 cart.lines.clear();cart.message="";result="";in_cart=false;empty_check();present()

func empty_check():
 if cart.lines.is_empty() and not in_cart:show_model=true
 cursor=clampi(cursor,0,maxi(0,cart.lines.size()-1))
 offset=clampi(offset,0,maxi(0,cart.lines.size()-4))

func adjust(i:int,delta:int):
 if i+offset>=cart.lines.size():return
 cart.change(cart.lines.values()[offset+i],delta)
 result="";empty_check();present()

func change_at(i:int):
 choose(i);pick()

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
  if wallet.tailor_request=="":wallet.ask_tailor({"action":"resolve"} if row.id=="receipt" else {})
  return
 if kind=="plans" and row.offer.owned:pc.open_plan(row.offer.sku);return
 if not open_for_business() or row.offer.get("owned",false):return
 var remove:bool=cart.lines.has(row.id) and not Order.repeatable(row.offer)
 cart.change(row.offer,-1 if remove else 1);result="";show_model=false
 offset=maxi(0,cart.lines.size()-4);empty_check();present()

func main_button():
 if show_model and not cart.lines.is_empty():
  if cart.lines.has(pc.items[pc.index].id):toggle()
  else:pick()
 else:begin()

func begin():
 if cart.phase!="browse":return
 if in_cart and cart.lines.is_empty():toggle();return
 if cart.lines.is_empty():pick();return
 if not open_for_business() or balance()<cart.total():return
 in_cart=true;show_model=false;confirm_focus=false
 cart.start(wallet.inventory.player_id,kind=="plans");present()

func cancel_review():
 cart.cancel();present()

func approve():
 if cart.phase!="review":return
 if not open_for_business() or balance()<cart.total() or wallet.inventory.get("player_id")!=cart.player:
  cancel_review();cart.message="Check the balance and stock again.";return
 cart.buy();present()

func go_back():pc.leave_page()
func back()->bool:
 if cart.phase=="sending":return true
 if cart.phase!="browse":cancel_review();return true
 if in_cart:toggle();return true
 return false

func checkout_next():
 if cart.legacy_key!="" or wallet.busy or not wallet.tailor_request.is_empty():return
 if not open_for_business() or cart.player!=wallet.inventory.get("player_id"):
  cart.phase="stopped";cart.message="Check the account and stock.";return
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
  if problem in ["connection_timeout","checkout_pending"]:cart.lines.clear();cart.message="Check your inventory before retrying."
 else:
  cart.acknowledge(cart.lines.keys()[0])
  if cart.lines.is_empty():cart.phase="complete"

func finish():
 var online:bool=cart.phase=="complete"
 var refresh_store:bool=not cart.request.is_empty() or cart.token!="" or cart.received>0 or wallet.receipt_pending or cart.phase=="uncertain"
 result=("Purchased  ·  %d items"%cart.received if cart.received>1 else "Purchase complete") if online else cart.message
 if cart.phase=="uncertain":
  wallet.receipt_pending=true;cart.lines.clear()
  result="Check your last receipt before retrying."
 elif not online and cart.received:result="%d delivered. "%cart.received+result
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
   cart.phase="stopped";cart.lines.clear();cart.message="Check your inventory before retrying."
  else:checkout_next()
 var updated:=cart.poll()
 if cart.phase in ["complete","stopped","uncertain"]:finish()
 elif updated:present()
 if last_pad!=pc.ship.prompts.gamepad:queue_redraw()

func present():
 if pc.items.is_empty():return
 if not wallet.shop_receipt.is_connected(receipt):wallet.shop_receipt.connect(receipt)
 var service:String="plans" if pc.page==3 else pc.shop_kind
 if kind!=service or pilot!=pc.ship.profile:
  cart.reset();kind=service;pilot=pc.ship.profile;group="all"
  show_model=true;in_cart=false;offset=0;result=""
 set_process(true)
 groups=SLOTS if kind=="tailor" else ["all","goods","scenes"] if kind=="curios" else ["all"]
 names=NAMES if kind=="tailor" else ["All","Supplies","Decor"] if kind=="curios" else ["Meals"]
 if kind=="plans":names=pc.TABS;groups=["all","clothes","case"]
 for j in plan_filters.size():
  plan_filters[j].visible=kind=="plans"
  plan_filters[j].accessibility_name=pc.FILTERS[j]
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
  btn.position=Vector2(44+i*(168 if kind=="plans" else 118),24)
  btn.size=Vector2(158 if kind=="plans" else 111,48)
  btn.accessibility_name=names[i]
  btn.disabled=kind!="plans" and i>0 and not slots.has(groups[i])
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
  adds[i].accessibility_name="Remove "+item.name if cart.lines.has(item.id) and not Order.repeatable(item.offer) else "Add "+item.name
 for i in 2:
  var b:=arrows[i];b.visible=visible_rows.size()>capacity
  b.disabled=first==0 if i==0 else first+capacity>=visible_rows.size()
  paging[i].visible=not show_model and cart.lines.size()>4
  paging[i].disabled=offset==0 if i==0 else offset+4>=cart.lines.size()
 slot=SLOTS.find(part_of(row))
 style=Garment.STYLES.find(str(row.get("offer",{}).get("sku","")).get_slice(".",0))
 dress()
 alternate.visible=row.has("offer") or not cart.lines.is_empty()
 alternate.accessibility_name="Back to items" if in_cart else "Open basket · %d items"%cart.units()
 discard.visible=not show_model and not cart.lines.is_empty()
 for i in 4:
  minus[i].visible=not show_model and offset+i<cart.lines.size()
  plus[i].visible=minus[i].visible and Order.repeatable(cart.lines.values()[offset+i])
 cover.visible=cart.phase!="browse"
 cancel.visible=cart.phase in ["quoting","review"];confirm.visible=cart.phase=="review"
 payment.disabled=not open_for_business() or balance()<cart.total()
 if cart.lines.is_empty():
  payment.disabled=wallet.tailor_request!="" if not row.has("offer") else not open_for_business() or (row.offer.get("owned",false) and kind!="plans")
 if in_cart and cart.lines.is_empty():payment.disabled=false
 if kind=="plans" and row.offer.price<=0 and not row.offer.owned and show_model:payment.disabled=true
 if show_model and row.has("offer") and not cart.lines.is_empty():
  payment.disabled=not open_for_business() or (row.offer.get("owned",false) and kind!="plans")
 pc.action.disabled=payment.disabled or (kind!="plans" and row.get("offer",{}).get("owned",false)) or cover.visible
 pc.action.text=pay_label(row)
 pc.action.visible=true
 payment.accessibility_name=pay_label(row)
 queue_redraw()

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
 if (e is InputEventJoypadButton and e.is_action_pressed("decorate")) or (e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_C):begin();return
 if e.is_action_pressed("pick_item") or (e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_TAB):toggle();return
 if e.is_action_pressed("next_item") or e.is_action_pressed("previous_item"):
  var step:=-1 if e.is_action_pressed("previous_item") else 1
  if kind=="plans":pc.select_page(posmod(pc.page+step,4))
  elif mirror.visible:rotate_model(-step)
  else:turn(step)
  return
 if e is InputEventJoypadMotion and e.axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
  var t:=int(e.axis==JOY_AXIS_TRIGGER_RIGHT)
  if e.axis_value>.6 and not pc.trigger_down[t]:pc.trigger_down[t]=true;pc.cycle_category(1 if t else -1)
  elif e.axis_value<.3:pc.trigger_down[t]=false
 elif e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_COMMA,KEY_PERIOD]:
  pc.cycle_category(-1 if e.keycode==KEY_COMMA else 1)
 elif in_cart:
  if cart.lines.is_empty():
   if ok:toggle()
   return
  if dx or ok:adjust(cursor-offset,-1 if ok else dx)
  elif dy:
   cursor=clampi(cursor+dy,0,cart.lines.size()-1)
   offset=clampi(offset,maxi(0,cursor-3),cursor);present()
 elif dx or dy:navigate(dx+dy*3)
 elif ok:pick()

func pay_label(row:Dictionary)->String:
 if kind=="plans" and row.offer.price<=0 and not row.offer.owned and show_model:return "Price unavailable"
 if show_model and row.has("offer") and not cart.lines.is_empty():
  if cart.lines.has(row.id):return "View basket"
  if row.offer.get("owned",false):return "Open in Fabricator" if kind=="plans" else "Already owned"
  return "Add to basket"
 if not cart.lines.is_empty():
  if balance()<0:return "Balance unavailable"
  if balance()<cart.total():return "Need %d more Sparks"%(cart.total()-balance())
  return "Buy for %d Sparks"%cart.total() if open_for_business() else "Shop unavailable"
 if in_cart:return "Continue shopping"
 if row.id=="receipt":return "Check last receipt"
 if not row.has("offer"):return "Refresh"
 if row.offer.get("owned",false):return "Open in Fabricator" if kind=="plans" else "Already owned"
 return "Add to basket" if open_for_business() else "Shop unavailable"

func label(at:Vector2,words:String,w:float,px:int,ink:Color,align:=0):
 while px>14 and heading_font.get_string_size(words,0,-1,px).x>w:px-=1
 draw_string(heading_font,at,words,align,w,px,ink)

func pill(r:Rect2,words:String,fill:Color,ink:Color,px:=19,focus:=false):
 box(r,fill,SUN if focus else fill.darkened(.1),int(r.size.y*.44),3 if focus else 1)
 label(r.position+Vector2(6,r.size.y*.5+px*.34),words,r.size.x-12,px,ink,1)

func coin(at:Vector2):
 draw_circle(at,10,Color("ffe4a2"));draw_circle(at,8,Color("b07928"),false,1.5,true)
 draw_colored_polygon(PackedVector2Array([at+Vector2(0,-6),at+Vector2(3,0),at+Vector2(0,6),at+Vector2(-3,0)]),BROWN)

func art(item:Dictionary,at:Vector2,side:float):
 var sku:String=item.get("sku","")
 var line:=Garment.STYLES.find(sku.get_slice(".",0))
 var column:=0 if item.kind=="blueprint" else SLOTS.find(sku.get_slice(".",1))-1
 if line>=0 and column>=0:
  var cell:=Plate.ATLAS.get_width()/5
  draw_texture_rect_region(Plate.ATLAS,Rect2(at-Vector2.ONE*side*.5,Vector2.ONE*side),Rect2(column*cell,line*cell,cell,cell))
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
  info.append("+%d %s"%[int(item.effects[key]),{"health":"HP","mana":"Mana","energy":"Energy"}.get(key,key)])
 if item.get("pieces_owned",0)>0:info.append("%d / 4 owned"%int(item.pieces_owned))
 return "    ".join(info)

func _draw():
 if not visible or not pc or pc.items.is_empty() or kind=="":return
 var row:Dictionary=pc.items[pc.index]
 var pad=pc.ship.prompts
 last_pad=pad.gamepad
 # The blurred colour bands belong to the counter itself, without a viewport copy.
 var pic=Book.CABIN if kind=="plans" else Book.MARKET
 draw_texture_rect(pic,Rect2(-8,-5,1296,730),false,Color("7ea292"))
 draw_rect(Rect2(-8,-5,1296,730),Color("0c382fc6"))
 for b in filters:
  if not b.visible:continue
  var i:=filters.find(b)
  var chosen:bool=i==3 if kind=="plans" else groups[i]==group
  pill(b.get_rect(),names[i],SEA if chosen else CREAM,CREAM if chosen else Color("909c93") if b.disabled else TEXT,18,chosen)
 var money:="—" if balance()<0 else "%d Sparks"%balance()
 pill(Rect2(853,22,217,51),"    "+money,Color("75472c"),CREAM,20)
 coin(Vector2(882,48))
 pill(back_button.get_rect(),"‹   Back",CREAM,TEXT,20)
 for r:Rect2 in [Rect2(42,90,681,540),Rect2(749,90,489,540)]:
  box(Rect2(r.position+Vector2(0,6),r.size),Color("ddcaa3"),Color("ddcaa3"),31)
  box(r,CREAM,Color("f6e6c0"),31,2)
 draw_circle(Vector2(90,125),22,Color("ffe2a0"))
 S.Icons.draw(self,{"tailor":"wardrobe","tea":"tea","curios":"market","plans":"ticket"}[kind],Vector2(90,125),28,BROWN)
 label(Vector2(124,135),{"tailor":"Clothing shop","tea":"Moss & Tea","curios":"Curio shop","plans":"Blueprints"}[kind],365,29,TEXT)
 if kind=="plans":
  for j in plan_filters.size():
   var active:bool=groups[j]==group
   pill(plan_filters[j].get_rect(),["All","Clothing","Supplies"][j],SEA if active else PAPER,CREAM if active else TEXT,17)
 if arrows[0].visible:
  for i in 2:pill(arrows[i].get_rect(),"‹" if i==0 else "›",PAPER,Color("abaf9f") if arrows[i].disabled else TEXT,30)
  center(Vector2(598,132),"%d / %d"%[first/capacity+1,ceili(visible_rows.size()/float(capacity))],75,18,TEXT)
 for i in capacity:
  if not buttons[i].visible:continue
  var entry:Dictionary=pc.items[visible_rows[first+i]]
  var r:=buttons[i].get_rect()
  var selected:bool=pc.index==visible_rows[first+i] and not in_cart
  var chosen:bool=cart.lines.has(entry.id)
  box(r,SOFT if chosen else Color("fff1c9") if selected else PAPER,SEA if selected else Color("82bd9d") if chosen else Color("e8ddc5"),20,3 if selected else 1)
  var item:Dictionary=entry.get("offer",{})
  if item.is_empty():S.Icons.draw(self,"ticket" if entry.id=="receipt" else "market",r.get_center()+Vector2(0,-12),54,SEA)
  else:art(item,r.position+Vector2(102,45),84)
  if adds[i].visible:
   var c:=adds[i].get_rect().get_center()
   draw_circle(c,15,SEA if chosen else Color("fffdf2"))
   if chosen and not Order.repeatable(item):draw_polyline(PackedVector2Array([c+Vector2(-7,0),c+Vector2(-2,5),c+Vector2(7,-5)]),CREAM,3,true)
   else:center(c+Vector2(0,7),"+",25,24,CREAM if chosen else TEXT)
  label(r.position+Vector2(6,106),entry.name.trim_suffix(" (4 pieces)").trim_suffix(" blueprint"),192,19,TEXT,1)
  var cost:String=entry.measure
  if item.get("price",0)>0 and not item.get("owned",false):
   cost=str(int(item.price));coin(r.position+Vector2(78,127))
   label(r.position+Vector2(93,133),cost,85,17,BROWN)
  else:center(r.position+Vector2(102,132),cost,190,17,SEA)
 if in_cart and cart.lines.is_empty():
  S.Icons.draw(self,"bag",Vector2(993,277),131,SEA)
  label(Vector2(790,421),"Your basket is empty",411,25,TEXT,1)
 elif show_model or cart.lines.is_empty():
  if kind=="plans" and not plans.shell:draw_pieces(row)
  elif mirror.visible:
   for i in 2:pill(turns[i].get_rect(),"‹" if i==0 else "›",PAPER,TEXT,32)
   draw_set_transform(Vector2(1002,450),0,Vector2(1,.14))
   draw_circle(Vector2.ZERO,117,Color("d3dfc8"));draw_set_transform(Vector2.ZERO)
  elif row.has("offer"):art(row.offer,Vector2(993,307),223.)
  else:S.Icons.draw(self,"bag",Vector2(993,292),132,Color("c5d7ba"))
  label(Vector2(792,500),row.name,419,23,TEXT,1)
  if not alternate.visible:label(Vector2(792,135),"Try on" if kind=="tailor" else "Details",400,26,TEXT)
 else:draw_cart()
 if alternate.visible:
  var caption:="‹   Back to items" if in_cart else ""
  pill(alternate.get_rect(),caption,SUN if not in_cart and cart.units()>0 else SOFT,TEXT,20)
  if not in_cart:
   S.Icons.draw(self,"bag",Vector2(817,123),24,TEXT)
   label(Vector2(841,130),"Basket  ·  %d    /    %d Sparks"%[cart.units(),cart.total()] if cart.units()>0 else "Basket   ·   Empty",218,19,TEXT)
 if discard.visible:pill(discard.get_rect(),"Clear",PAPER,RED,17)
 var note:String=cart.message if cart.message!="" else result
 if note=="" and not row.has("offer"):note=row.body
 if note=="" and row.has("offer") and show_model:note=benefits(row.offer)
 if note=="" and kind=="plans" and show_model and plans.shell:note="One extra batch   ·   1 Plastic   ·   %d h"%plans.pieces[0].time
 if note=="" and not cart.lines.is_empty() and not show_model and balance()>=cart.total():note="After purchase     %d Sparks"%(balance()-cart.total())
 label(Vector2(786,529),note,422,17,RED if cart.message!="" else TEXT,1)
 pill(payment.get_rect(),pay_label(row),Color("d8dbc9") if payment.disabled else SEA,TEXT if payment.disabled else CREAM,24)
 if cover.visible:draw_modal()
 else:footer(pad)

func draw_pieces(row:Dictionary):
 for j in plans.pieces.size():
  var part:Dictionary=plans.pieces[j]
  var y:int=190+j*76
  art({"kind":"garment","sku":row.offer.sku+"."+SLOTS[j+2]},Vector2(820,y),65.)
  label(Vector2(872,y-4),part.label,260,20,TEXT)
  if part.time!=null:label(Vector2(1135,y-4),"%d h"%part.time,68,17,SEA,2)
  var costs:=[]
  for key in part.costs:
   costs.append("%s %s/%d"%[key,str(wallet.units("material",key)) if pc.online() else "–",part.costs[key]])
  label(Vector2(872,y+22),"   ·   ".join(costs),338,17,BROWN)

func draw_cart():
 if not alternate.visible:label(Vector2(790,135),"Basket  ·  %d"%cart.units(),300,26,TEXT)
 for i in 2:
  if paging[i].visible:pill(paging[i].get_rect(),"↑" if i==0 else "↓",PAPER,TEXT,20)
 for i in 4:
  if not minus[i].visible:continue
  var y:=199+75*i
  var item:Dictionary=cart.lines.values()[offset+i]
  if in_cart and cursor==offset+i:box(Rect2(769,y-35,452,70),SOFT,SEA,15,2)
  art(item,Vector2(811,y),54.)
  label(Vector2(854,y-3),item.title.trim_suffix(" (4 pieces)"),262,18,TEXT)
  coin(Vector2(863,y+17))
  label(Vector2(879,y+23),str(int(item.price))+("  × %d  =  %d"%[item.count,item.price*item.count] if item.count>1 else ""),200,17,BROWN)
  pill(minus[i].get_rect(),"−",PAPER,RED,23)
  if plus[i].visible:pill(plus[i].get_rect(),"+",SOFT,TEXT,23)
  draw_line(Vector2(790,y+37),Vector2(1205,y+37),Color("d7d9c2"))
 label(Vector2(789,499),"%d item%s"%[cart.units(),"" if cart.units()==1 else "s"],298,20,TEXT)

func draw_modal():
 draw_rect(Rect2(Vector2.ZERO,size),Color("0b2f2b9e"))
 box(Rect2(375,201,530,316),CREAM,SUN,29,3)
 var review:=cart.phase=="review"
 var sending:=cart.phase=="sending"
 label(Vector2(400,270),"Confirm purchase" if review else "Delivering items" if sending else "Checking prices…",480,30,TEXT,1)
 label(Vector2(400,329),"%d item%s  ·  %d Sparks"%[cart.units(),"" if cart.units()==1 else "s",cart.total()] if not sending else "%d delivered"%cart.received,480,25,BROWN,1)
 var caption:="Each item has its own receipt." if cart.units()>1 else "Your purchase will go to your inventory."
 if not review:caption="Waiting for the shop…" if not sending else "Please wait for the receipt."
 center(Vector2(640,383),caption,478,18,TEXT)
 if cancel.visible:pill(cancel.get_rect(),"Back",PAPER,TEXT,21,not confirm_focus)
 if confirm.visible:pill(confirm.get_rect(),"Buy now",SEA,CREAM,21,confirm_focus)

func footer(keys):
 var pad:bool=keys.gamepad
 var x:=Book.keycap(self,Vector2(50,679),keys.menu_key(true) if pad else "Enter","Return" if in_cart and cart.lines.is_empty() else "Remove" if in_cart else "Choose",pad)
 if alternate.visible:
  x=Book.keycap(self,Vector2(x,679),keys.glyph("pick_item") if pad else "Tab","Items" if in_cart else "Basket",pad)
 if not cart.lines.is_empty():
  x=Book.keycap(self,Vector2(x,679),keys.glyph("decorate") if pad else "C","Buy",pad)
 if kind in ["tailor","curios","plans"]:x=Book.keycap(self,Vector2(x,679),keys.glyph("category_pair"),"Category",false)
 if mirror.visible or kind=="plans":x=Book.keycap(self,Vector2(x,679),keys.glyph("tab_pair"),"Turn" if mirror.visible else "Tabs",false)
 Book.keycap(self,Vector2(1119,679),keys.menu_key(false) if pad else "Esc","Back",pad)
