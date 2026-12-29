# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## One field note above the shared binding strip. The activity owns selection
## and all work. This card only reports a completed tap to its caller.
const Paper=preload("res://scripts/world_paper.gd")
const Language=preload("res://scripts/game_language.gd")
const BOTTOM:=68.
const INSET:=16.
const GAP:=8.
const ROW_HEIGHT:=54.
const NONE:=-1
const LEAVE:=-2
var caption:=Label.new()
var detail:=Label.new()
var gauge:=ProgressBar.new()
var symbol:=""
var tint:=Paper.SOFT
var counter:=""
var warning:=false
var choices:Array=[]
var selected:=-1
var taken:=-1
var leave:=""
var pressed:=NONE
var finger:=-1
var device:=-1
var hover:=NONE
var locale:=""
var bar:=false

func mount(layer:CanvasLayer,key:String,tone:Color)->void:
 symbol=key;tint=tone
 mouse_filter=MOUSE_FILTER_IGNORE
 for child in [caption,detail,gauge]:
  child.mouse_filter=MOUSE_FILTER_IGNORE
  add_child(child)
 gauge.show_percentage=false
 gauge.hide()
 for label in [caption,detail]:
  # The card owns height. A wrapped Label's minimum uses its previous
  # width (zero on first presentation) until the next layout pass.
  label.clip_text=true
  label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
  label.add_theme_constant_override("line_spacing",0)
  label.add_theme_color_override("font_color",Paper.DARK)
 hide();layer.add_child(self)
 get_viewport().size_changed.connect(layout)

func present(title:String,note:String,count:="",alert:=false,items:Array=[],focus:=-1,empty:=-1,back:="")->void:
 var language:=Language.current()
 var changed:=locale!=language or caption.text!=title or detail.text!=note or counter!=count or bar!=gauge.visible or choices!=items or leave!=back
 if not changed and selected==focus and taken==empty and warning==alert:return
 if locale!=language:
  locale=language
  caption.add_theme_font_override("font",Paper.face(950))
  detail.add_theme_font_override("font",Paper.face(800))
 if bar!=gauge.visible or warning!=alert:
  if gauge.visible:Paper.meter(gauge,Paper.ROSE if alert else Paper.SEA)
 caption.text=title;detail.text=note;detail.visible=note!=""
 counter=count;warning=alert;bar=gauge.visible
 choices=items;selected=focus;taken=empty;leave=back
 if changed:layout()
 queue_redraw()

func _label(label:Label,at:Vector2,width:float,px:int,min_height:float)->float:
 label.add_theme_font_size_override("font_size",px)
 label.position=at;label.size=Vector2(width,min_height)
 # Measure with the same shaped lines, including smart breaks and fallbacks.
 var height:=0.
 for i in label.get_line_count():height+=label.get_line_height(i)
 label.size.y=maxf(min_height,ceilf(height)+4.)
 return label.size.y

func layout()->void:
 if not is_inside_tree() or locale=="":return
 abort_contacts()
 var viewport:=get_viewport_rect().size
 var w:=minf(viewport.x-48.,610. if choices.size()==3 else 526. if not choices.is_empty() or detail.visible else 406.)
 var end:=w-INSET-(86. if counter!="" else 0.)
 var y:=12.+_label(caption,Vector2(70,12),end-70.,24,44.)
 if detail.visible:y+=4.+_label(detail,Vector2(INSET+3.,y+4.),w-2.*INSET-6.,20,28.)
 if bar:
  gauge.position=Vector2(INSET,y+8.);gauge.size=Vector2(w-2.*INSET,13.)
  y+=24.
 if not choices.is_empty():y+=GAP+ROW_HEIGHT
 size=Vector2(w,y+INSET)
 position=Vector2(24,viewport.y-BOTTOM-size.y)
 queue_redraw()

func item_rect(index:int)->Rect2:
 var y:=size.y-INSET-ROW_HEIGHT
 var exit_width:=112. if leave!="" else 0.
 if index==LEAVE:return Rect2(size.x-INSET-exit_width,y,exit_width,ROW_HEIGHT)
 var pitch:=(size.x-INSET*2.-exit_width)/maxi(1,choices.size())
 return Rect2(INSET+index*pitch,y,pitch-GAP,ROW_HEIGHT)

func hit(point:Vector2)->int:
 var local:=get_global_transform_with_canvas().affine_inverse()*point
 if leave!="" and item_rect(LEAVE).has_point(local):return LEAVE
 for i in choices.size():
  if item_rect(i).has_point(local):return i
 return NONE

func abort_contacts()->void:
 pressed=NONE;finger=-1;device=-1;hover=NONE
 queue_redraw()

func _notification(what:int)->void:
 if what in [NOTIFICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT] or (what==NOTIFICATION_VISIBILITY_CHANGED and not visible):
  abort_contacts()

static func pointer(event:InputEvent)->bool:
 return event is InputEventMouseMotion or event is InputEventScreenDrag or event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT)

# Non-negative targets may include a flower in the world. An interrupted
# gesture, a second finger or a release over a neighbour never picks it.
func tap(event:InputEvent,target:int)->int:
 if event.device==InputEvent.DEVICE_ID_EMULATION:return NONE
 var touch:=event is InputEventScreenTouch or event is InputEventScreenDrag
 var id:int=event.index if touch else -1
 if pressed!=NONE and (finger!=id or device!=event.device):
  if touch and finger>=0:return NONE
  # MenuPointer cancels a drag without posting mouse-up when a real
  # pointer takes over. A late release cannot own the new gesture.
  if not (event is InputEventMouseMotion or event.is_pressed()):return NONE
  abort_contacts()
 if event is InputEventMouseMotion or event is InputEventScreenDrag:
  if pressed!=NONE and target!=pressed:abort_contacts()
  if hover!=target:hover=target;queue_redraw()
  return NONE
 if not (event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT)):return NONE
 if event.pressed and not event.canceled:
  pressed=target;finger=id;device=event.device;hover=target;queue_redraw()
  return NONE
 var result:=pressed if pressed==target and not event.canceled else NONE
 abort_contacts()
 return result

func _draw()->void:
 Paper.card(self,Rect2(Vector2.ZERO,size))
 Paper.pill(self,Rect2(INSET,12,44,44),Paper.PEACH if warning else tint)
 Paper.Icons.draw(self,symbol,Vector2(INSET+22.,34.),27,Paper.ROSE if warning else Paper.HEAD)
 if counter!="":
  Paper.pill(self,Rect2(size.x-INSET-78.,16,78,36),Paper.HEAD)
  Paper.print_at(self,Vector2(size.x-INSET-78.,41),counter,78,20,Paper.CREAM,HORIZONTAL_ALIGNMENT_CENTER)
 for i in choices.size():
  var r:=item_rect(i)
  Paper.row(self,r,selected==i,i==taken)
  if i==taken:draw_line(r.get_center()+Vector2(-12,0),r.get_center()+Vector2(12,0),Paper.MUTED,3.,true)
  else:Paper.print_at(self,r.position+Vector2(6,35),choices[i],r.size.x-12,21,Paper.DARK,HORIZONTAL_ALIGNMENT_CENTER)
  _edge(i,r)
 if leave!="":
  var r:=item_rect(LEAVE)
  Paper.row(self,r,false)
  Paper.Icons.draw(self,"back",r.position+Vector2(21,27),19,Paper.HEAD)
  Paper.print_at(self,r.position+Vector2(36,34),leave,r.size.x-43,19,Paper.HEAD,HORIZONTAL_ALIGNMENT_CENTER)
  _edge(LEAVE,r)

func _edge(index:int,r:Rect2)->void:
 if index==hover or index==pressed:
  draw_style_box(Paper.frame(Color.TRANSPARENT,Paper.HEAD if index==pressed else Paper.SEA,0,0,13,2),r.grow(-4.))
