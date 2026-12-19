# SPDX-License-Identifier: GPL-3.0-or-later
extends "seeker_book.gd"
## A loose sheet on top of the current spread. No terminal transition or
## change of pause state, including when the journal came from a desk.
const Mail=preload("letter_desk.gd")
const Post=Mail.Post
const SHEET=Color("fff6dd")
const TEAL=Color("187766")
const CARD=Rect2(260,76,760,528)
var journal
var job:Dictionary
var tale:Array
var choice:=-1
var error:=""
var send:Button
var sheets:Array=[]
var leaf:=0
var previous:Button
var options:Array[Button]=[]

func _ready():
 mouse_filter=MOUSE_FILTER_STOP
 add_button("×",Rect2(928,112,50,46),hide)
 for i in 2:
  var b:=add_button("",Rect2(303+i*343,286,330,86),choose.bind(i))
  b.flat=true
  for style in ["normal","hover","pressed"]:b.add_theme_stylebox_override(style,StyleBoxEmpty.new())
  options.append(b)
 send=add_button("",Rect2(664,491,310,47),confirm)
 journal.tint(send,TEAL,PAPER,true)
 previous=add_button("‹   Previous",Rect2(303,491,209,47),turn.bind(-1))

func add_button(caption:String,rect:Rect2,action:Callable)->Button:
 var b:=Button.new()
 add_child(b)
 b.position=rect.position;b.size=rect.size;b.text=caption
 b.focus_mode=FOCUS_NONE;b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
 b.add_theme_font_override("font",heavy);b.add_theme_font_size_override("font_size",22)
 journal.tint(b,Color("eee3c6"),INK)
 b.pressed.connect(action)
 return b

func open_letter(row:Dictionary)->String:
 var h=journal.ship
 var w=h.flight.avionics.world
 var book=w.record
 var state:Dictionary=w.replays.get(row.key,book.post.get(row.letter,{}))
 if h.crew.bridge.guest or h.flight.remote_helm or not Post.active(state) or state.step!=row.step or not Post.ready(book,row.letter):return "This letter has changed."
 tale=Post.story(book.post,row.letter)
 if h.passage_site()!=Post.destination(tale,state):return "Visit "+Post.place(row.goal)+" to reply."
 sheets.clear();previous.hide()
 job=row;choice=0 if job.step==1 else -1;error=""
 for b in options:b.visible=job.step==1
 send.text=["","Send reply","Keep the postcard","File in album"][job.step]
 show();queue_redraw()
 return ""

func read_history(row:Dictionary)->String:
 var h=journal.ship
 var book=h.flight.avionics.world.record
 var state:Dictionary=book.post.get(row.letter,{})
 if h.crew.bridge.guest or state.get("step")!=4:return "This letter is unavailable."
 job=row;choice=-1;error=""
 tale=Post.story(book.post,row.letter)
 sheets=[["First letter",tale[3],tale[2]]]
 for path in [state.path,1-state.path]:
  if path!=state.path and not state.get("both",false):break
  var branch:Array=tale[6+path]
  sheets.append([branch[0],str(tale[5])+"\n\n"+branch[1],tale[4]])
  sheets.append([branch[4],branch[3],branch[2]])
  sheets.append(["Postscript",branch[5],tale[2]])
 for b in options:b.hide()
 leaf=0;turn(0);show()
 return ""

func turn(step:int):
 leaf=clampi(leaf+step,0,sheets.size()-1)
 previous.visible=leaf>0
 send.text="Close" if leaf==sheets.size()-1 else "Next   ›"
 queue_redraw()

func choose(i:int):
 if job.step!=1:return
 choice=posmod(i,2);queue_redraw()

func step_by(amount:int):
 if sheets.is_empty():choose(choice+amount)
 else:turn(amount)

func confirm():
 var h=journal.ship
 if not is_visible_in_tree() or not h.paused:return
 if h.flight.remote_helm or h.crew.bridge.guest:return
 if not sheets.is_empty():
  if leaf==sheets.size()-1:hide()
  else:turn(1)
  return
 var reply:={"letter":"answer","key":job.letter,"step":job.step,"choice":choice}
 var replay:bool=job.get("replay",false)
 error=journal.Entries.answer_again(h,job,choice) if replay else Mail.commit(h,reply,job.goal)
 if error!="":queue_redraw();return
 hide()
 var pc=h.computer
 if pc.visible and pc.page in [pc.LETTERS,pc.REPLY,pc.CONTACTS,pc.LOGBOOK]:journal.Entries.refresh_desk(h)
 journal.section(journal.HISTORY if job.step==3 else journal.ACTIVE)
 journal.select_job(job.key)
 if job.step!=3:journal.present(1)
 elif replay:
  journal.message="Replay complete  ·  +%d credits"%job.pay
  journal.queue_redraw()

func _input(e:InputEvent):
 if not is_visible_in_tree() or not journal.ship.paused:return
 if e is InputEventMouseMotion:return
 if e is InputEventMouseButton or e is InputEventScreenTouch:
  var at:Vector2=get_global_transform_with_canvas().affine_inverse()*e.position
  if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
   if e.pressed:step_by(1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
  elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_RIGHT:
   if e.pressed:hide()
  elif CARD.has_point(at):return
  elif e.pressed:hide()
 elif e.is_action_pressed("cancel_ship") or e.is_action_pressed("ui_cancel") or e.is_action_pressed("pause_ship"):hide()
 elif e.is_action_pressed("ui_left") or e.is_action_pressed("ui_up"):step_by(-1)
 elif e.is_action_pressed("ui_right") or e.is_action_pressed("ui_down"):step_by(1)
 elif e.is_action_pressed("ui_accept") or e.is_action_pressed("interact"):confirm()
 elif e is InputEventKey and e.keycode==KEY_F11:return
 get_viewport().set_input_as_handled()

static func postmark(canvas,rect:Rect2,stamp:Vector2,sender:String):
 var n:=floori(rect.size.x/19)
 for i in n:
  var x:=rect.position.x+6+i*(rect.size.x-8)/n
  for y in [rect.position.y+9,rect.end.y-10]:
   canvas.draw_line(Vector2(x,y+4),Vector2(x+9,y-2),TEAL if i%2 else RUST,3,true)
 for i in 22:canvas.draw_circle(stamp+Vector2.from_angle(i*TAU/22.)*30,5,RUST,true,-1,true)
 canvas.draw_circle(stamp,31,RUST,true,-1,true)
 canvas.draw_circle(stamp,27,PAPER,false,1.4,true)
 canvas.text(stamp+Vector2(-25,9),sender.left(1),27,PAPER,50,HORIZONTAL_ALIGNMENT_CENTER)

func _draw():
 if not visible or job.is_empty():return
 draw_rect(get_global_transform_with_canvas().affine_inverse()*get_viewport_rect(),Color("1029239c"))
 box(Rect2(257,89,766,529),Color("13252570"),18)
 box(Rect2(263,83,757,528),Color("d1b890"),13)
 box(CARD,SHEET,14)
 postmark(self,Rect2(275,82,730,516),Vector2(332,140),tale[1])
 text(Vector2(387,134),job.title,28,INK,516)
 text(Vector2(388,162),tale[1]+"   ·   "+Post.place(job.goal if sheets.is_empty() else sheets[leaf][2]),20,TEAL,512)
 draw_dashed_line(Vector2(306,184),Vector2(975,184),Color("c6ba96"),1.6,6.)
 if not sheets.is_empty():
  text(Vector2(306,236),sheets[leaf][0],26,RUST,659)
  journal_text(266,186,sheets[leaf][1],24)
  text(Vector2(515,521),"%d / %d"%[leaf+1,sheets.size()],19,INK,142,HORIZONTAL_ALIGNMENT_CENTER)
 elif job.step==1:
  journal_text(200,76,tale[5])
  for i in 2:
   var r:=options[i].get_rect()
   var branch:Array=tale[6+i]
   var picked:=choice==i
   box(r,Color("d7edda") if picked else Color("f4eccf"),15,TEAL if picked else Color("d4caa8"),3 if picked else 1)
   var c:=r.position+Vector2(30,43)
   draw_circle(c,12,TEAL if picked else Color("c2b998"),false,2.,true)
   if picked:draw_circle(c,7,TEAL,true,-1,true)
   text(r.position+Vector2(55,37),branch[0],21,INK,261)
   text(r.position+Vector2(55,64),Post.place(branch[2]),18,TEAL,260)
  journal_text(395,68,tale[6+choice][1])
 else:
  var path:int=job.path
  var end:Array=tale[6+path]
  text(Vector2(306,236),end[4] if job.step==2 else "Postscript",26,RUST,659)
  journal_text(266,176,end[3] if job.step==2 else end[5],24)
 draw_dashed_line(Vector2(306,477),Vector2(975,477),Color("c6ba96"),1.6,6.)
 if error!="":journal_text(489,72,error,18,338,RUST)
 elif sheets.is_empty():text(Vector2(307,521),"Choose your reply" if choice>=0 else "From  "+str(tale[1]),20,INK,332)
 var prompts=journal.ship.prompts
 var pad:bool=prompts.gamepad
 box(Rect2(0,647,1280,74),Color("102923"),0)
 var x:=keycap(self,Vector2(106,683),prompts.menu_key(false) if pad else "Esc","Close",pad)
 if not sheets.is_empty():x=keycap(self,Vector2(x,683),"← →","Pages",false)
 elif choice>=0:x=keycap(self,Vector2(x,683),"← →","Replies",false)
 keycap(self,Vector2(x,683),prompts.menu_key(true) if pad else "Enter",send.text,pad)

func journal_text(y:int,height:int,caption:String,px:=21,width:=667,ink:=INK):
 var font:=ThemeDB.fallback_font
 while px>14 and font.get_multiline_string_size(caption,0,width,px).y>height:px-=1
 draw_multiline_string(font,Vector2(307,y+font.get_ascent(px)),caption,0,width,px,-1,ink)
