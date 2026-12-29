# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## The live coach only draws. Simulators also use the footer under START,
## which owns input and the return path to the selected lesson.
const Paper=preload("res://scripts/world_paper.gd")
const L=preload("res://scripts/game_language.gd")
const FACES:=["A","B","X","Y","×","△","○","□","←","→","↑","↓"]
const DOMAINS:={
 "Disembark":"dock","Cockpit":"activities-paper","Kitchen":"activities-paper","Engineering":"activities-paper",
 "Signals":"activities-paper","Spacewalk":"pointer-options","Plot route":"atlas","Set course":"atlas",
 "Explore cluster":"atlas","Fly on autopilot":"atlas","Request docking clearance":"landing",
 "Slow below 2.5 m/s":"landing","Disengage cruise":"landing","Boarding lift":"mission","Sample in Inventory":"mission",
 "Use the freight counter":"mission","Find the freight counter":"mission","Open freight board":"station","Repair & refuel":"station",
 "Complete handover":"station","Unload freight":"payday","Load freight":"payday","Talk to Dr. Neri":"payday",
 "Freight exchange":"payday","Mission board":"payday"}
const NONE:=-1
const MOUSE:=-2
var flight:=false
var panel:=""
var hot:=""
var pressed:=""
var _finger:=NONE
var _device:=-1

static func t(source:String)->String:
 return L.t(source,"lesson-card")

# Use the same lesson names as Training. A source may already be translated
# by the current voyage or field activity.
static func title(source:String)->String:
 var value:=L.t(source,"voyage")
 return L.t(source,"pointer-options") if value==source else value

static func caption(source:String)->String:
 if source.is_empty() or L.current()=="en":return source
 if DOMAINS.has(source):return L.t(source,DOMAINS[source])
 for domain in ["lesson-card","voyage","shore","helm","atlas-paper","devices"]:
  var value:=L.t(source,domain)
  if value!=source:return value
 return source

static func visit(pattern:String,place:String)->String:
 var source:=pattern%place
 var authored:=L.t(source,"voyage")
 if authored!=source:return authored
 return caption(pattern)%caption(place)

# Field observers also supply live names and distances as part of the
# caption. Preserve their measurements and the names of actual targets.
static func field_action(source:String)->String:
 var translated:=caption(source)
 if translated!=source or L.current()=="en":return translated
 if source.begins_with("Coverage   "):return t("Coverage")+source.substr(8)
 var head:=source.get_slice("  ·  ",0)
 var rest:=source.substr(head.length())
 var verb:=caption(head)
 if verb!=head:return verb+rest
 for prefix:String in ["Inspect ","Reach ","Cast ","Charge ","Accept ","Open ","Choose ","Review ","Switch to ","Find the ","Use the "]:
  if head.begins_with(prefix):
   var pattern:=prefix.trim_suffix("the ")+"%s"
   return caption(pattern)%caption(head.trim_prefix(prefix))+rest
 return source

static func key_name(key:String)->String:
 if key in ["Arrows","D-pad"]:return L.t(key,"shore")
 if key=="Mouse":return L.t(key,"controls")
 for verb:String in ["Hold ","Release "]:
  if key.begins_with(verb):return L.t(verb+"%s","shore")%key.trim_prefix(verb)
 return key

static func button(ui,bindings,group:int,logical:int)->String:
 var physical:int=bindings.physical(group,logical) if bindings else logical
 match physical:
  JOY_BUTTON_DPAD_UP:return "↑"
  JOY_BUTTON_DPAD_DOWN:return "↓"
  JOY_BUTTON_DPAD_LEFT:return "←"
  JOY_BUTTON_DPAD_RIGHT:return "→"
 return ui.button_name(physical)

static func pause_key(ui,joy:bool)->String:
 if ui.gamepad==joy:
  var name_tag:String=ui.glyph("pause_ship")
  if not name_tag.is_empty():return name_tag
 return "Start" if joy else "P"

static func width(words:String,px:int,weight:=900)->float:
 return Paper.face(weight).get_string_size(words,0,-1,px).x

static func line(c:Control,r:Rect2,words:String,px:int,ink:=Paper.DARK,center:=false,weight:=900)->void:
 if words.is_empty() or r.size.x<=0:return
 var f:=Paper.face(weight)
 var natural:=f.get_string_size(words,0,-1,px).x
 if natural>r.size.x:px=maxi(14,floori(px*r.size.x/natural))
 var text:=TextLine.new()
 text.add_string(words,f,px,L.current())
 text.width=r.size.x
 text.alignment=HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
 text.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 text.draw(c.get_canvas_item(),Vector2(r.position.x,r.get_center().y-text.get_size().y*.5).round(),ink)

static func paragraph(words:String,extent:Vector2,px:int)->TextParagraph:
 var block:=TextParagraph.new()
 block.break_flags=TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE
 var f:=Paper.face(800)
 while true:
  block.clear()
  block.width=extent.x
  block.add_string(words,f,px,L.current())
  if block.get_size().y<=extent.y:break
  if px<=13:
   block.max_lines_visible=maxi(1,floori(extent.y/f.get_height(px)))
   block.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
   break
  px-=1
 return block

static func note(c:Control,r:Rect2,words:String,px:=17)->void:
 if words.is_empty():return
 var block:=paragraph(words,r.size,px)
 block.draw(c.get_canvas_item(),r.position,Paper.DARK)

static func emblem(c:Control,at:Vector2,symbol:String,fill:=Paper.SOFT,radius:=16.)->void:
 c.draw_circle(at,radius,fill,true,-1,true)
 Paper.Icons.draw(c,symbol,at,radius*1.34,Paper.HEAD)

static func keycap(c:Control,at:Vector2,key:String,pad:bool,limit:=148.,px:=17)->float:
 if key.is_empty():return at.x
 if pad and key in FACES:
  Paper.Icons.pad_button(c,key,at+Vector2(14,0),Paper.HEAD,Paper.CREAM)
  return at.x+28.
 if pad and key.contains(" + "):
  var keys:=key.split(" + ")
  var part:=(limit-(keys.size()-1)*16.)/keys.size()
  if part>=34.:
   for i in keys.size():
    if i:
     line(c,Rect2(at.x,at.y-14,16,28),"+",px,Paper.HEAD,true)
     at.x+=16.
    at.x=keycap(c,at,keys[i],pad,part,px)
   return at.x
 var words:=key_name(key)
 var span:=clampf(width(words,px)+20.,34.,limit)
 var box:=Rect2(at.x,at.y-14,span,28)
 Paper.pill(c,box,Paper.HEAD)
 line(c,box.grow_individual(-6,0,-6,0),words,px,Paper.CREAM,true)
 return box.end.x

static func progress(c:Control,end:Vector2,step:int,count:int)->void:
 for i in count:
  var at:=end-Vector2((count-i-1)*17,0)
  var active:=i==step
  c.draw_circle(at,6. if active else 4.,Paper.HEAD if i<=step else Paper.LINE,true,-1,true)
  if active:c.draw_circle(at,7.,Paper.HONEY,false,2.,true)

static func ribbon(c:Control,icon:String,fill:Color,key:String,action:String,pad:bool,step:int,count:int)->void:
 Paper.card(c,Rect2(Vector2.ZERO,c.size),Paper.CREAM,22)
 emblem(c,Vector2(29,32),icon,fill,20.)
 var x:=keycap(c,Vector2(59,32),key,pad,134.)+(9. if key!="" else 0.)
 var area:=Rect2(x,5,c.size.x-14.-x,54 if count<=1 else 44)
 if width(action,20)<=area.size.x:line(c,area,action,20,Paper.DARK,false,950)
 else:
  var block:=paragraph(action,area.size,18)
  block.draw(c.get_canvas_item(),Vector2(x,area.get_center().y-block.get_size().y*.5).round(),Paper.DARK)
 if count>1:
  var span:=(area.size.x-4.*(count-1))/count
  for i in count:
   var bar:=Rect2(x+i*(span+4.),51,span,5)
   Paper.pill(c,bar,Paper.HEAD if i<step else Paper.HONEY if i==step else Paper.LINE)

# The landmark is context, not a button. Show one real instruction and
# the same completed-goals count as the journal even with no route pinned.
static func objective(c:Control,story:Dictionary)->void:
 var box:=Rect2(Vector2.ZERO,c.size)
 Paper.card(c,box,Paper.CREAM,22)
 var x:=25.
 var w:=box.size.x-x*2.
 line(c,Rect2(x,4,w,27),story.title,20,Paper.HEAD,false,950)
 line(c,Rect2(x,29,w,24),story.hint,17,Paper.DARK)
 Paper.Icons.draw(c,"pin",Vector2(x+8,63),16,Paper.HEAD)
 line(c,Rect2(x+22,52,w-22,23),story.landmark,15,Paper.HEAD)

static func recording(c:Control,heading:String,fragment:String,detail:String)->void:
 Paper.card(c,Rect2(Vector2.ZERO,c.size),Paper.CREAM,21)
 emblem(c,Vector2(24,21),"radio",Paper.BLUE,15.)
 line(c,Rect2(46,5,c.size.x-62,31),heading,17,Paper.HEAD)
 line(c,Rect2(15,35,c.size.x-30,32),fragment,20,Paper.DARK,false,950)
 note(c,Rect2(15,68,c.size.x-30,47),detail)

func watch_speech(speech:Control)->void:
 speech.visibility_changed.connect(_speech_changed.bind(speech))
 _speech_changed(speech)

func _speech_changed(speech:Control)->void:
 if speech.visible:abort_contacts()
 visible=not speech.visible
 if visible:queue_redraw()

func fit(bounds:Vector2,air:bool)->void:
 flight=air
 mouse_filter=MOUSE_FILTER_IGNORE
 if bounds.x<=0 or bounds.y<=0:return
 var k:=minf(bounds.x/1152.,bounds.y/(648. if air else 630.))
 scale=Vector2.ONE*k
 size=bounds/k
 abort_contacts()

func areas()->Dictionary:
 var mid:=size.x*.5
 var y:=size.y-(42. if flight else 63.)
 if not flight:return {"retry":Rect2(mid-318,y,204,40),"leave":Rect2(mid+114,y,204,40)}
 var boxes:={"retry":Rect2(mid-406,y,184,38),"leave":Rect2(mid+148,y,258,38)}
 if panel!="":
  var actions:=["up","down","left","right"] if panel=="power" else (["up","down","ok"] if panel=="contacts" else ["left","right","ok"])
  var x:=mid-208.
  for action in actions:
   boxes[action]=Rect2(x,y,49,38)
   x+=54.
  boxes.back=Rect2(x,y,mid+135.-x,38)
 return boxes

func hit(point:Vector2)->String:
 var boxes:=areas()
 for id in boxes:
  if boxes[id].has_point(point):return id
 return ""

func abort_contacts()->void:
 _finger=NONE;_device=-1;pressed="";hot=""
 queue_redraw()

# Called only by the existing course.input path. Never capture real aiming
# motion or turn an emulated second click into a second restart.
func tap(e:InputEvent,virtual_mouse:bool)->String:
 if not is_visible_in_tree():return ""
 var touch:=e is InputEventScreenTouch or e is InputEventScreenDrag
 if not touch and not e is InputEventMouse:return ""
 if not touch and (e.device==InputEvent.DEVICE_ID_EMULATION or (not virtual_mouse and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED)):return ""
 if e is InputEventMouseButton and e.button_index!=MOUSE_BUTTON_LEFT:return ""
 var finger:int=e.index if touch else MOUSE
 if _finger!=NONE and (finger!=_finger or e.device!=_device):return ""
 var target:=hit(get_global_transform().affine_inverse()*e.position)
 if hot!=target:
  hot=target;queue_redraw()
 if e is InputEventMouseMotion or e is InputEventScreenDrag:
  if _finger!=NONE and target!=pressed:abort_contacts()
 elif e.pressed:
  if _finger==NONE and target!="":
   _finger=finger;_device=e.device;pressed=target;queue_redraw()
 elif _finger!=NONE:
  var result:=target if target==pressed and not e.canceled else ""
  abort_contacts()
  return result
 return ""

func footer(retry:String,leave:String,pad:bool,accept:="",back:="")->void:
 var boxes:=areas()
 var labels:={"retry":t("Retry"),"leave":t("Return to academy") if flight else t("Leave"),"back":L.t("Back","voyage")}
 var keys:={"retry":retry,"leave":leave,"back":back,"up":"↑","down":"↓","left":"←","right":"→","ok":accept}
 if not flight:
  var cost:=Rect2(size.x*.5-105.,size.y-63.,210,40)
  Paper.pill(self,cost,Paper.SOFT)
  line(self,cost,t("No real costs"),17,Paper.HEAD,true)
 for id in boxes:
  var r:Rect2=boxes[id]
  Paper.row(self,r,id==hot or id==pressed,false,false,18)
  if not labels.has(id):
   if pad:Paper.Icons.pad_button(self,keys[id],r.get_center(),Paper.HEAD,Paper.CREAM)
   else:line(self,r,keys[id],16,Paper.HEAD,true)
   continue
  var x:=keycap(self,Vector2(r.position.x+6.,r.get_center().y),keys[id],pad,minf(r.size.x*.5,111.),15)+6.
  line(self,Rect2(x,r.position.y,r.end.x-x-8,r.size.y),labels[id],17,Paper.DARK,true)
