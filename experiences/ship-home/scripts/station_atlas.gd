# SPDX-License-Identifier: GPL-3.0-or-later
extends "station_counter.gd"
## The station and the portable atlas read the same discoveries as Reports.
## Neither switching filters nor paging through plates sets a course.
const Book=preload("field_catalogue.gd")
const Palette=preload("field_collection.gd")
const COLS:=3
const TABS:=4
const TINTS={"Wildlife":P.SOFT,"Flora":P.PEACH,"Minerals":P.LILAC,"Field signs":P.SOFT,"Technology":P.BLUE,"Places":P.BLUE,"Requests":P.SUN}
var filters:Array[Button]=[]
var step_buttons:Array[Button]=[]
var pictures:=Control.new()
var plates:Array[bool]=[]
var start:=0
var hero:=false

func setup(computer):
 capacity=COLS*2
 super.setup(computer)
 for i in TABS:filters.append(hit(Rect2(),"",filter_at.bind(i)))
 for d in [-1,1]:
  step_buttons.append(hit(Rect2(99 if d<0 else 642,192,44,42),"Previous category" if d<0 else "Next category",pc.cycle_category.bind(d)))
 pictures.mouse_filter=MOUSE_FILTER_IGNORE
 add_child(pictures)

func filter_at(i:int):
 if start+i>=pc.atlas_groups.size():return
 pc.atlas_group=pc.atlas_groups[start+i]
 pc.index=0;pc.confirmation.clear();pc.refresh()

func move_cursor(dir:Vector2i):
 if dir.x:pc.step(dir.x);return
 var next:int=pc.index+dir.y*COLS
 if next<0:return
 if next>=pc.items.size() and pc.index/COLS==(pc.items.size()-1)/COLS:return
 pc.select(mini(next,pc.items.size()-1))

func picture(row:Dictionary,r:Rect2)->bool:
 var key:String="reedhare" if row.id=="hare-note" else str(row.id).trim_prefix("scan-")
 var art:Control
 if key in pc.collection.plates:
  var crop:=AtlasTexture.new()
  crop.atlas=Palette.PORTRAITS;crop.region=pc.collection.plates[key]
  var img:=TextureRect.new()
  img.texture=crop;img.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
  img.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
  art=img
 else:art=pc.item_art(row)
 if not art:return false
 art.mouse_filter=MOUSE_FILTER_IGNORE;art.position=r.position;art.size=r.size
 pictures.add_child(art)
 return true

func exhibit(row:Dictionary,r:Rect2)->bool:
 if row.id!="survey":return picture(row,r)
 picture({"id":"glassfin"},Rect2(r.position+r.size*Vector2(.05,0),r.size*.71))
 picture({"id":"loach"},Rect2(r.position+r.size*Vector2(.42,.38),r.size*.57))
 return true

func present():
 arrange_counter()
 var count:=mini(pc.atlas_groups.size(),TABS)
 start=clampi(pc.atlas_groups.find(pc.atlas_group)-1,0,pc.atlas_groups.size()-count)
 var many:bool=pc.atlas_groups.size()>count
 for b in step_buttons:b.visible=many
 var pitch:=(489. if many else 595.)/count
 for i in filters.size():
  var b:=filters[i]
  b.visible=i<count
  if not b.visible:continue
  b.accessibility_name=pc.atlas_groups[start+i]
  b.position=Vector2((152 if many else 99)+i*pitch,192);b.size=Vector2(pitch-8,42)
 for art in pictures.get_children():pictures.remove_child(art);art.queue_free()
 plates.clear()
 for i in buttons.size():
  var b:=buttons[i]
  if not b.visible:continue
  b.position=Vector2(99+(i%COLS)*200,249+(i/COLS)*179)
  b.size=Vector2(187,166)
  var row:Dictionary=pc.items[first+i]
  plates.append(exhibit(row,Rect2(b.position+Vector2(14,9),Vector2(159,112))))
 var selected:Dictionary=pc.items[pc.index]
 hero=exhibit(selected,Rect2(813,190,335,133))
 if selected.has("site"):
  var slide:=ColorRect.new()
  slide.mouse_filter=MOUSE_FILTER_IGNORE;slide.material=pc.reference_slide.material
  slide.position=Vector2(1092,217);slide.size=Vector2(75,75);pictures.add_child(slide)

func _draw():
 if not visible or pc.instrument!=self or pc.items.is_empty():return
 paper("Field atlas","scan",pc.latest_label.text)
 var keys=pc.ship.prompts
 P.hint(self,Vector2(429,P.FOOTER.get_center().y),keys.glyph("category_pair"),"Category",false)
 if arrows[0].visible:P.hint(self,Vector2(695,P.FOOTER.get_center().y),keys.glyph("tab_pair"),"Page",false)
 for i in step_buttons.size():
  var b:=step_buttons[i]
  if b.visible:
   P.pill(self,b.get_rect(),P.PAPER)
   S.Icons.draw(self,"back" if i==0 else "next",b.get_rect().get_center(),20,P.HEAD)
 for b in filters:
  if not b.visible:continue
  var active:bool=b.accessibility_name==pc.atlas_group
  var r:=b.get_rect()
  P.pill(self,r,P.SEA if active else P.PAPER)
  centered(r.get_center().x,219,b.accessibility_name,r.size.x-12,18,P.CREAM if active else INK)
 for i in plates.size():
  var item:Dictionary=pc.items[first+i]
  var rect:=buttons[i].get_rect()
  var chosen:bool=first+i==pc.index
  var tint:Color=TINTS.get(item.get("group",""),P.BLUE)
  box(rect,P.SOFT if chosen else P.PAPER,P.SEA if chosen else P.RULE,21,3 if chosen else 1)
  var mid:=rect.position+Vector2(93,65)
  draw_circle(mid,52,tint.lerp(P.CREAM,.36),true,-1,true)
  if not plates[i]:S.Icons.draw(self,pc.collection.symbol(item),mid,62,P.HEAD)
  if chosen:
   draw_circle(rect.position+Vector2(164,22),13,P.SEA,true,-1,true)
   S.Icons.draw(self,"assigned",rect.position+Vector2(164,22),17,P.CREAM)
  centered(mid.x,rect.position.y+146,item.name,172,19,INK)
 var row:Dictionary=pc.items[pc.index]
 var symbol:String=pc.collection.symbol(row)
 var hue:Color=TINTS.get(row.get("group",""),P.BLUE)
 heading(row.name,symbol,hue,P.HEAD)
 box(Rect2(780,190,401,134),hue.lerp(P.CREAM,.37),hue,22)
 if not hero:S.Icons.draw(self,symbol,Vector2(980,257),81,P.HEAD)
 if row.has("site"):centered(1129,312,"40×",72,16)
 var key:=str(row.id).trim_prefix("scan-")
 var product:=Book.product(key)
 P.print_at(self,Vector2(780,353),pc.figures.text,401,19,P.HEAD)
 var end:=469 if pc.action.visible or message!="" else 593
 if not product.is_empty():
  P.lines(self,Rect2(780,363,401,78),Book.technique(key),18,INK)
  S.Icons.draw(self,"work",Vector2(794,456),23,PLUM)
  P.print_at(self,Vector2(816,462),"Refinery  ·  "+product+" cartridge",365,18,PLUM)
 else:
  P.lines(self,Rect2(780,363,401,end-363),row.body,19,INK)
 note()
