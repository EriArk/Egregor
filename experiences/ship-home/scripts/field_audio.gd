# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Only the local mix changes. No remote gain or mute commands.
const Deck=preload("res://scripts/world_paper.gd")
var desk
var link
var entry:=Button.new()
var mode:=Button.new()
var noise:=Button.new()
var devices=preload("res://addons/avatar/comms/voice_devices.gd").new()
var routes:={"input":Button.new(),"output":Button.new()}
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
 size=Vector2(569,346);position=Vector2(361,99);hide()
 desk._button(entry,desk.face,667,21,125,"Audio","tune",toggle)
 desk._button(mode,self,0,0,278,"","mic",_mode)
 desk._button(noise,self,288,0,279,"","speaking",_noise)
 add_child(devices);devices.updated.connect(_routes)
 for kind in routes:
  var b=routes[kind]
  desk._button(b,self,0,48 if kind=="input" else 96,567,"","mic" if kind=="input" else "listen",_cycle.bind(kind))
  b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
  b.focus_entered.connect(_hint);b.focus_exited.connect(_hint)
 desk._label(title,self,2,141,562,26,17,Deck.AQUA)
 desk._label(empty,self,0,196,564,66,18,Deck.MUTED)
 empty.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 empty.text=desk.t("Join a call to adjust each voice.")
 desk._pos(scroll,self,0,171,567,169)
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
 desk.confirming="";show();desk._update();mode.grab_focus();scan()

func dismiss():
 if not visible:return
 devices.stop();flush();hide();last=[];levels.clear();labels.clear();desk._empty(rows)
 Deck.selection(entry,false)

func scan():
 devices.scan(link.media)

func _cycle(kind:String):
 var ids=devices.choices[kind].keys()
 ids.push_front("")
 var index=ids.find(link.prefs.routes[kind])
 link.route_device(kind,ids[(index+1)%ids.size()])

func _routes():
 for kind in routes:
  var b=routes[kind]
  var id=link.prefs.routes[kind]
  var items=devices.choices[kind]
  var name=items.get(id,desk.t("Disconnected")) if id else desk.t("System default")
  b.disabled=not link.media.native() or (not id and items.is_empty())
  b.text=desk.t("Mic" if kind=="input" else "Output")+"   ·   "+name+("    ›" if not b.disabled else "")
  b.tooltip_text=b.text
  Deck.selection(b,id!="" and not items.has(id),Deck.GOLD)
 _hint()

func _hint():
 if not visible:return
 var focus=get_viewport().gui_get_focus_owner()
 if focus in routes.values():
  desk.info.text="Choose to switch. Changing the mic mutes it. Refresh scans devices."
 elif link.media.has_mixer():desk.info.text="Choose a name to mute or restore. Select a slider to reset."
 else:desk.info.text="Choose a name to mute or restore." if link.media.native() else "Volume controls require in-game audio."
 if link.detail:desk.info.text=link.detail
 desk.info.text=desk.t(desk.info.text)

func _mode():
 link.push_mode(not link.prefs.push)
 sync()

func _noise():
 link.prefs.suppress=not link.prefs.suppress
 link.save_mix();sync()

func _toggle_voice(id:String):
 if not levels.has(id) or not link.media.native():return
 var level=levels[id]
 level.value=0 if level.value else link.prefs.restore_level(id)

func _gain(value:float,id:String,label:Label):
 label.text=desk.t("Muted") if value==0 else ("%d%%"%int(value) if link.media.has_mixer() else desk.t("On"))
 label.add_theme_color_override("font_color",Deck.INK if value else Deck.GOLD)
 if int(value)==link.prefs.gain(id):return
 var toggled=(value==0)!=(link.prefs.gain(id)==0)
 link.prefs.adjust(id,int(value));link.update_mix()
 if toggled:link.speakers_changed.emit()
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
 var label=Button.new();labels[id]=label
 desk._button(label,row,1,3,184,"","listen",_toggle_voice.bind(id))
 label.alignment=HORIZONTAL_ALIGNMENT_LEFT
 label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 var slider=HSlider.new();levels[id]=slider
 desk._pos(slider,row,200,4,254,40)
 label.focus_neighbor_right=label.get_path_to(slider)
 slider.focus_neighbor_left=slider.get_path_to(label)
 slider.min_value=0;slider.max_value=200;slider.step=10
 slider.value=link.prefs.gain(id);slider.tick_count=3;slider.ticks_on_borders=false
 slider.add_theme_stylebox_override("slider",Deck.frame(Deck.PAPER,Deck.LINE,0,4,4,1))
 for style in ["grabber_area","grabber_area_highlight"]:
  slider.add_theme_stylebox_override(style,Deck.frame(Deck.AQUA,Deck.AQUA,0,4,4,0))
 slider.add_theme_stylebox_override("focus",Deck.frame(Color.TRANSPARENT,Deck.HONEY,0,0,10,3))
 slider.focus_mode=FOCUS_ALL;slider.tooltip_text=desk.t("Choose to reset to 100%")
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
  var current=get_viewport().gui_get_focus_owner()
  var on_name=current in labels.values()
  var focus=(labels if on_name else levels).find_key(current)
  last=ids.duplicate();levels.clear();labels.clear();desk._empty(rows)
  for id in ids:_row(id)
  if focus:(labels if on_name else levels).get(focus,mode).grab_focus()
 empty.visible=not ids;scroll.visible=not empty.visible
 var team=link.radio.teams.get(link.radio.active,{}).get("labels",{})
 title.text=(desk.t(link.radio.active.capitalize())+"  /  " if team else "")+desk.t("Listening volume")
 for id in ids:
  var label=labels[id]
  var silent=link.prefs.gain(id)==0
  var speaking=not silent and id in link.speakers
  label.text=team.get(id,link.people.contacts.get(id,{}).get("name","Pilot"))
  label.disabled=not link.media.native()
  label.tooltip_text=desk.t("Restore %s for me" if silent else "Mute %s for me")%label.text
  var color=Deck.GOLD if silent or speaking else Deck.AQUA if id in link.present else Deck.MUTED
  Deck.mark(label,"listen_off" if silent else "speaking" if speaking else "listen",color,20,9)
  Deck.selection(label,silent,Deck.GOLD)

func sync():
 entry.visible=link.state=="linked"
 desk.account.visible=not desk.radio_button.visible
 Deck.selection(entry,visible)
 if not visible:return
 desk.devices.hide();desk.face.empty_text="";desk.face.queue_redraw()
 mode.text=desk.t("Push to talk" if link.prefs.push else "Toggle microphone")
 noise.text=desk.t("Noise filter")+"  ·  "+desk.t("On" if link.prefs.suppress else "Off")
 Deck.selection(mode,link.prefs.push,Deck.AQUA);Deck.selection(noise,link.prefs.suppress,Deck.AQUA)
 _routes()
 noise.disabled=not link.media.has_mixer()
 if noise.disabled:noise.text=desk.t("Filter unavailable")
 audience()
 for slider in levels.values():
  slider.editable=not noise.disabled
  slider.visible=not noise.disabled
