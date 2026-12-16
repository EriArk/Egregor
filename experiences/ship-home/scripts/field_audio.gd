# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Only the local mix changes. No remote gain or mute commands.
const Deck=preload("res://addons/avatar/deck_ui.gd")
var desk
var link
var entry:=Button.new()
var mode:=Button.new()
var noise:=Button.new()
var hint:=Label.new()
var title:=Label.new()
var empty:=Label.new()
var scroll:=ScrollContainer.new()
var rows:=VBoxContainer.new()
var levels:={}
var labels:={}
var last:=[]
var dirty:=false
var save_at:=0

func setup(parent):
 desk=parent;link=desk.link
 size=Vector2(569,346);position=Vector2(349,101);hide()
 desk._button(entry,desk.face,649,46,126,"Audio","tune",toggle)
 desk._button(mode,self,0,0,278,"","mic",_mode)
 desk._button(noise,self,288,0,279,"","speaking",_noise)
 desk._label(hint,self,2,49,562,28,16,Deck.MUTED)
 desk._label(title,self,2,88,562,26,17,Deck.AQUA)
 desk._label(empty,self,0,157,564,66,18,Deck.MUTED)
 empty.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 empty.text="Join a call to adjust each voice."
 desk._pos(scroll,self,0,121,567,219)
 scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 scroll.follow_focus=true;scroll.add_child(rows)
 rows.size_flags_horizontal=SIZE_EXPAND_FILL
 rows.add_theme_constant_override("separation",5)
 sync()

func toggle():
 if visible:
  dismiss();desk._update();entry.grab_focus();return
 if link.state!="linked":return
 if desk.invitations.visible:desk.invitations.toggle()
 desk.people.dismiss();desk.keys.hide();desk.message_scroll.show()
 desk.confirming="";show();desk._update();mode.grab_focus()

func dismiss():
 if not visible:return
 flush();hide();last=[];levels.clear();labels.clear();desk._empty(rows)
 Deck.selection(entry,false)

func _mode():
 link.push_mode(not link.prefs.push)
 sync()

func _noise():
 link.prefs.suppress=not link.prefs.suppress
 link.save_mix();sync()

func _gain(value:float,id:String,label:Label):
 label.text="Muted" if value==0 else "%d%%"%int(value)
 label.add_theme_color_override("font_color",Deck.INK if value else Deck.GOLD)
 if int(value)==link.prefs.gain(id):return
 link.prefs.adjust(id,int(value));link.update_mix()
 dirty=true;save_at=Time.get_ticks_msec()+280

func flush():
 if not dirty:return
 dirty=false
 if link.prefs.owner and not link.prefs.save():link._note("Audio settings apply until you exit.")

func _process(_delta):
 if dirty and Time.get_ticks_msec()>=save_at:flush()

func _exit_tree():
 flush()

func _row(id:String):
 var row=Control.new();row.custom_minimum_size=Vector2(536,48);rows.add_child(row)
 var label=Label.new();labels[id]=label
 desk._label(label,row,1,0,191,48,17,Deck.INK)
 var offset=StyleBoxEmpty.new();offset.content_margin_left=31
 label.add_theme_stylebox_override("normal",offset)
 var slider=HSlider.new();levels[id]=slider
 desk._pos(slider,row,197,4,257,40)
 slider.min_value=0;slider.max_value=200;slider.step=10
 slider.value=link.prefs.gain(id);slider.tick_count=3;slider.ticks_on_borders=false
 slider.add_theme_stylebox_override("slider",Deck.frame(Color("0b1c25"),Deck.LINE,0,4,4,1))
 for style in ["grabber_area","grabber_area_highlight"]:
  slider.add_theme_stylebox_override(style,Deck.frame(Deck.AQUA,Deck.AQUA,0,4,4,0))
 slider.add_theme_stylebox_override("focus",Deck.frame(Color.TRANSPARENT,Deck.GOLD,0,0,10,2))
 slider.focus_mode=FOCUS_ALL;slider.tooltip_text="Choose to reset to 100%"
 var value=Label.new()
 desk._label(value,row,460,0,79,48,17,Deck.INK)
 value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
 slider.value_changed.connect(_gain.bind(id,value))
 _gain(slider.value,id,value)

func handle(e:InputEvent)->bool:
 if e.is_action_pressed("ui_cancel") or e.is_action_pressed("cancel_ship"):
  toggle();return true
 var focus=get_viewport().gui_get_focus_owner()
 if focus is HSlider and focus in levels.values():
  if e.is_action_pressed("ui_accept"):
   focus.value=100;return true
  if e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right"):
   focus.value+=10 if e.is_action_pressed("ui_right") else -10
   return true
 return false

func audience():
 if not visible:return
 var ids=link.audience()
 if last!=ids:
  var focus=levels.find_key(get_viewport().gui_get_focus_owner())
  last=ids.duplicate();levels.clear();labels.clear();desk._empty(rows)
  for id in ids:_row(id)
  if focus:levels.get(focus,mode).grab_focus()
 empty.visible=not ids;scroll.visible=not empty.visible
 var team=link.radio.teams.get(link.radio.active,{}).get("labels",{})
 title.text=(link.radio.active.capitalize()+"  /  " if team else "")+"Listening volume"
 for id in ids:
  var label=labels[id]
  var speaking=id in link.speakers
  label.text=team.get(id,link.people.contacts.get(id,{}).get("name","Pilot"))
  var color=Deck.GOLD if speaking else Deck.INK if id in link.present else Deck.MUTED
  label.add_theme_color_override("font_color",color)
  Deck.mark(label,"speaking" if speaking else "radio" if id in link.present else "user",color,19,2)

func sync():
 entry.visible=link.state=="linked"
 desk.account.visible=not desk.radio_button.visible
 Deck.selection(entry,visible)
 if not visible:return
 desk.devices.hide();desk.face.empty_text="";desk.face.queue_redraw()
 mode.text="Push to talk" if link.prefs.push else "Toggle microphone"
 noise.text="Noise filter   ·   "+("On" if link.prefs.suppress else "Off")
 Deck.selection(mode,link.prefs.push,Deck.AQUA);Deck.selection(noise,link.prefs.suppress,Deck.AQUA)
 hint.text="Hold "+desk.talk_hint()+" to speak. Release to mute." if link.prefs.push else "Use Unmute in a call. You always join muted."
 noise.disabled=not link.media.native()
 if noise.disabled:noise.text="Filter unavailable"
 desk.info.text=link.detail if link.detail else "Only you hear these changes. Choose a slider to reset it."
 audience()
 for slider in levels.values():slider.editable=not noise.disabled
