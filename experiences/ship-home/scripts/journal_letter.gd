# SPDX-License-Identifier: GPL-3.0-or-later
extends "seeker_book.gd"
## A loose sheet on top of the current spread. No terminal transition or
## change of pause state, including when the journal came from a desk.
const Mail=preload("letter_desk.gd")
const Post=Mail.Post
const Language=preload("game_language.gd")
const TEAL=Paper.HEAD
const CARD=Rect2(260,76,760,528)
var journal
var job:Dictionary
var tale:Array
var choice:=-1
var error:=""
var send:Button
var sheets:Array=[]
var leaf:=0
var pilot:=""
var close_button:Button
var previous:Button
var options:Array[Button]=[]

func t(source:String)->String:
 var caption:=Language.t(source,"insets-paper")
 return Post.caption(source) if caption==source else caption

# The parent journal retains the actual replay offer, amount and actions.
# Paint on the right-hand page above its existing Back / Start replay row.
func draw_replay(intro:String,credits:int,lift:=0):
 Paper.card(journal,Rect2(680,117,461,332),Paper.CREAM,22)
 Paper.Icons.draw(journal,"refresh",Vector2(716,155),27,TEAL)
 Paper.print_at(journal,Vector2(744,164),t("Replay story?"),376,27,Paper.DARK)
 Paper.lines(journal,Rect2(700,187,420,144),intro,21,Paper.DARK)
 if lift>0 and lift!=credits:
  Paper.pill(journal,Rect2(698,330,423,60),Paper.SELECTED)
  Paper.print_at(journal,Vector2(711,354),Language.t("Fly her there · +%d cr","orchard")%credits,397,20,TEAL,HORIZONTAL_ALIGNMENT_CENTER)
  Paper.print_at(journal,Vector2(711,379),Language.t("Find her a lift · +%d cr","orchard")%lift,397,20,TEAL,HORIZONTAL_ALIGNMENT_CENTER)
 else:
  Paper.pill(journal,Rect2(698,338,423,48),Paper.SELECTED)
  Paper.print_at(journal,Vector2(711,370),t("+%d credits on success")%credits,397,21,TEAL,HORIZONTAL_ALIGNMENT_CENTER)
 Paper.lines(journal,Rect2(701,394,419,51),t("Your original ending stays in History."),18,Paper.MUTED)

func _ready():
 mouse_filter=MOUSE_FILTER_STOP
 close_button=add_button("×",Rect2(928,112,50,46),hide)
 for i in 2:
  var b:=add_button("",Rect2(303+i*343,286,330,86),choose.bind(i))
  b.flat=true
  b.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
  for style in ["hover","pressed","hover_pressed"]:
   b.add_theme_stylebox_override(style,Paper.frame(Color.TRANSPARENT,Paper.HONEY,0,0,16,3))
  options.append(b)
 send=add_button("",Rect2(664,491,310,47),confirm)
 for state in ["normal","hover","pressed","hover_pressed"]:
  send.add_theme_stylebox_override(state,Paper.frame(TEAL if state=="normal" else Paper.SEA,Paper.HONEY,10,3,18,3))
 for key in ["font_color","font_pressed_color","font_hover_color","font_hover_pressed_color"]:
  send.add_theme_color_override(key,Paper.CREAM)
 previous=add_button("",Rect2(303,491,209,47),turn.bind(-1))

func add_button(caption:String,rect:Rect2,action:Callable)->Button:
 var b:=Button.new()
 add_child(b)
 b.position=rect.position;b.size=rect.size;b.text=caption
 b.focus_mode=FOCUS_NONE;b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
 Paper.button(b)
 b.add_theme_font_size_override("font_size",22)
 b.pressed.connect(action)
 return b

func prepare(row:Dictionary):
 pilot=journal.ship.profile
 heavy.base_font=Paper.face(850)
 job=row;error=""
 close_button.accessibility_name=t("Close")
 previous.text="‹   "+t("Previous")
 for b in [close_button,send,previous]:b.add_theme_font_override("font",Paper.face())

func send_caption(words:String):
 send.text=words
 var px:=21
 while px>15 and Paper.face().get_string_size(words,0,-1,px).x>282:px-=1
 send.add_theme_font_size_override("font_size",px)

func open_letter(row:Dictionary)->String:
 var h=journal.ship
 var w=h.flight.avionics.world
 var book=w.record
 var state:Dictionary=w.replays.get(row.key,book.post.get(row.letter,{}))
 if h.crew.bridge.guest or h.flight.remote_helm or not Post.active(state) or state.step!=row.step or not Post.ready(book,row.letter):return t("This letter has changed.")
 tale=Post.reading(book.post,row.letter)
 if h.passage_site()!=Post.destination(tale,state):return t("You can send your reply from %s.")%Post.place(row.goal)
 prepare(row)
 sheets.clear();previous.hide();leaf=0
 choice=0 if job.step==1 else -1
 for i in options.size():
  options[i].visible=job.step==1
  if job.step==1:options[i].accessibility_name=t(tale[6+i][0])+"  ·  "+Post.place(tale[6+i][2])
 send_caption(t(["","Send reply","Keep the postcard","File in album"][job.step]))
 show();queue_redraw()
 return ""

func read_history(row:Dictionary)->String:
 var h=journal.ship
 var book=h.flight.avionics.world.record
 var state:Dictionary=book.post.get(row.letter,{})
 if h.crew.bridge.guest or state.get("step")!=4:return t("This letter is unavailable.")
 prepare(row);choice=-1
 tale=Post.reading(book.post,row.letter)
 sheets=[["First letter",tale[3],tale[2]]]
 for path in [state.path,1-state.path]:
  if path!=state.path and not state.get("both",false):break
  var branch:Array=tale[6+path]
  sheets.append([branch[0],str(tale[5])+"\n\n"+Post.display_route(branch[1],Post.place(branch[2])),tale[4]])
  sheets.append([branch[4],branch[3],branch[2]])
  sheets.append(["Postscript",branch[5],tale[2]])
 for b in options:b.hide()
 leaf=0;turn(0);show()
 return ""

func turn(step:int):
 leaf=clampi(leaf+step,0,sheets.size()-1)
 previous.visible=leaf>0
 send_caption(t("Close") if leaf==sheets.size()-1 else t("Next")+"   ›")
 queue_redraw()

func choose(i:int):
 if not sheets.is_empty() or job.step!=1:return
 choice=posmod(i,2);queue_redraw()

func step_by(amount:int):
 if sheets.is_empty():choose(choice+amount)
 else:turn(amount)

func confirm():
 var h=journal.ship
 if not is_visible_in_tree() or not h.paused or pilot!=h.profile:return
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
  journal.message=t("Replay complete  ·  +%d credits")%job.pay
  journal.queue_redraw()

func _input(e:InputEvent):
 if not is_visible_in_tree() or not journal.ship.paused:return
 if pilot!=journal.ship.profile:hide();get_viewport().set_input_as_handled();return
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
 elif e.is_action_pressed("ui_left",true) or e.is_action_pressed("ui_up",true):step_by(-1)
 elif e.is_action_pressed("ui_right",true) or e.is_action_pressed("ui_down",true):step_by(1)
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
 if not visible or job.is_empty() or pilot!=journal.ship.profile:return
 draw_rect(get_global_transform_with_canvas().affine_inverse()*get_viewport_rect(),Color(Paper.DARK,.56))
 Paper.card(self,CARD,Paper.CREAM,24)
 var sender:=Post.display_writer(tale[1])
 postmark(self,Rect2(275,82,730,516),Vector2(332,140),sender)
 text(Vector2(387,134),job.title,28,INK,516)
 text(Vector2(388,162),sender+"   ·   "+Post.place(job.goal if sheets.is_empty() else sheets[leaf][2]),20,TEAL,512)
 draw_dashed_line(Vector2(306,184),Vector2(975,184),Paper.RULE,1.6,6.)
 if not sheets.is_empty():
  text(Vector2(306,236),t(sheets[leaf][0]),26,RUST,659)
  journal_text(266,186,sheets[leaf][1],24)
  Paper.pill(self,Rect2(531,497,110,36),Paper.FERN)
  text(Vector2(515,521),"%d / %d"%[leaf+1,sheets.size()],19,INK,142,HORIZONTAL_ALIGNMENT_CENTER)
 elif job.step==1:
  journal_text(200,76,tale[5])
  for i in 2:
   var r:=options[i].get_rect()
   var branch:Array=tale[6+i]
   var picked:=choice==i
   Paper.row(self,r,picked)
   var c:=r.position+Vector2(30,43)
   draw_circle(c,12,TEAL if picked else Paper.MUTED,false,2.,true)
   if picked:draw_circle(c,7,TEAL,true,-1,true)
   text(r.position+Vector2(55,37),t(branch[0]),21,INK,261)
   text(r.position+Vector2(55,64),Post.place(branch[2]),18,TEAL,260)
  var selected:Array=tale[6+choice]
  journal_text(395,68,Post.display_route(selected[1],Post.place(selected[2])))
 else:
  var path:int=job.path
  var end:Array=tale[6+path]
  text(Vector2(306,236),t(end[4] if job.step==2 else "Postscript"),26,RUST,659)
  journal_text(266,176,end[3] if job.step==2 else end[5],24)
 draw_dashed_line(Vector2(306,477),Vector2(975,477),Paper.RULE,1.6,6.)
 if error!="":journal_text(489,72,t(error),18,338,RUST)
 elif sheets.is_empty():text(Vector2(307,521),t("Choose your reply") if choice>=0 else t("From %s")%sender,20,INK,332)
 var prompts=journal.ship.prompts
 var pad:bool=prompts.gamepad
 Paper.pill(self,Rect2(78,654,1124,54),Paper.HEAD)
 var x:=Paper.hint(self,Vector2(112,681),prompts.menu_key(false) if pad else "Esc",t("Close"),pad)
 if not sheets.is_empty():x=Paper.hint(self,Vector2(x,681),"← →",t("Pages"),false)
 elif choice>=0:x=Paper.hint(self,Vector2(x,681),"← →",t("Replies"),false)
 Paper.hint(self,Vector2(x,681),prompts.menu_key(true) if pad else "Enter",send.text,pad)

func journal_text(y:int,height:int,caption:String,px:=21,width:=667,ink:=INK):
 Paper.lines(self,Rect2(307,y,width,height),caption,px,ink)
