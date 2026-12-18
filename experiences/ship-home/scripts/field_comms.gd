# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## The field terminal is a pause surface, so opening it never advances a
## docking manoeuvre, fires equipment or throws away another panel's focus.
const Deck=preload("res://addons/avatar/deck_ui.gd")
const Display=preload("res://scripts/link_display.gd")
const Link=preload("res://addons/avatar/comms/fluxer_link.gd")
const AQUA=Deck.AQUA
const GOLD=Deck.GOLD
const INK=Deck.INK
const MUTED=Deck.MUTED
const PING="Egregore • Meet at "
const QUICK=["On my way!","Ready when you are.","Give me a minute.","Call me?"]
var ship
var link:=Link.new()
var people=preload("res://scripts/field_people.gd").new()
var audio_panel=preload("res://scripts/field_audio.gd").new()
var invitations=preload("res://scripts/field_invites.gd").new()
var face:=Display.new()
var library=preload("seeker_library.gd").new()
var routes=preload("link_routes.gd").new()
var strip=preload("seeker_book.gd").new()
var rise:Tween
var indicator:=Button.new()
var signal_strip=preload("res://scripts/field_signal.gd").new()
var radio_button:=Button.new()
var column:=VBoxContainer.new()
var feed:=VBoxContainer.new()
var contact_scroll:=ScrollContainer.new()
var message_scroll:=ScrollContainer.new()
var field:=LineEdit.new()
var thread:=Control.new()
var title:=Label.new()
var info:=Label.new()
var account:=Label.new()
var station:=Label.new()
var banner:=Label.new()
var status:=Label.new()
var dial:=Button.new()
var leave:=Button.new()
var replies:=Button.new()
var beacon:=Button.new()
var enter:=Button.new()
var browser:=Button.new()
var refresh:=Button.new()
var disconnect_link:=Button.new()
var ok_send:=Button.new()
var back_button:=Button.new()
var devices:=Control.new()
var in_menu:=false
var keys=preload("res://scripts/link_keys.gd").new()
var confirming:=""
var back_to:Control
var drafts:Dictionary={}
var contact_state:=[]
var thread_state:=[]
var last_target:=""
var unread_notice:=""
var notice_until:=0
var pending_call:=""
var cuff:BoneAttachment3D


func _ready():
 process_mode=Node.PROCESS_MODE_ALWAYS
 set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 hide()
 add_child(link)
 var path=OS.get_environment("EGREGORE_TITLE")
 if path and FileAccess.file_exists(path):
  var view=JSON.parse_string(FileAccess.get_file_as_string(path))
  if view is Dictionary:link.expected_owner=str(view.get("commsOwner",""))
 link.changed.connect(_update)
 link.incoming.connect(_incoming)
 link.speakers_changed.connect(_speakers)
 link.delivered.connect(_sent)
 add_child(face);face.size=Vector2(982,556)
 face.add_child(thread);thread.size=face.size;thread.mouse_filter=MOUSE_FILTER_IGNORE
 face.hardware.scrolled.connect(_scroll)
 _label(title,face,109,44,130,44,24,INK)
 _button(radio_button,face,549,46,110,"Voice","radio",_radio)
 _label(account,face,549,45,110,40,19,AQUA);account.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
 _button(back_button,face,806,46,113,"Close","back",close)
 _label(info,face,65,445,845,36,17,GOLD)
 _label(status,face,70,484,782,34,16,MUTED)
 status.draw.connect(_badges)
 ship.prompts.device_changed.connect(_hints)
 _label(station,face,449,184,415,47,30,INK)
 _label(banner,face,450,239,411,112,19,MUTED);banner.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 _button(enter,face,450,365,217,"Connect Fluxer","radio",_link_button)
 _button(browser,face,684,365,184,"Open Fluxer","exit",open_browser)
 _pos(contact_scroll,thread,62,146,265,249)
 contact_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 contact_scroll.follow_focus=true;contact_scroll.add_child(column)
 column.size_flags_horizontal=SIZE_EXPAND_FILL;column.add_theme_constant_override("separation",6)
 _button(refresh,thread,62,403,123,"Refresh","refresh",_refresh_all)
 _button(disconnect_link,thread,191,403,135,"Unlink","exit",_unlink)
 _pos(devices,thread,349,101,570,348)
 _label(face.heading,devices,2,0,254,42,22,INK)
 _button(dial,devices,267,0,157,"Call","radio",_dial)
 _button(leave,devices,432,0,135,"Hang up","exit",link.hang_up)
 Deck.button(leave,"exit",Deck.ROSE)
 _pos(message_scroll,devices,0,54,569,179)
 message_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;message_scroll.follow_focus=true
 message_scroll.add_child(feed);feed.size_flags_horizontal=SIZE_EXPAND_FILL
 feed.add_theme_constant_override("separation",7)
 _pos(field,devices,0,246,440,42)
 field.placeholder_text="Write a message";field.max_length=1000
 field.add_theme_font_size_override("font_size",18)
 for part in ["normal","focus"]:
  field.add_theme_stylebox_override(part,Deck.frame(Color("091c25"),GOLD if part=="focus" else Deck.LINE,11,3,9,2))
 field.text_submitted.connect(func(_text):_send())
 _button(ok_send,devices,448,246,119,"Send","chat",_send)
 keys.field=field;devices.add_child(keys);keys.position=Vector2(0,54)
 keys.finished.connect(_keys_done)
 _button(replies,devices,0,301,155,"Quick reply","chat",_quick)
 _button(beacon,devices,164,301,236,"Share stop","pin",_beacon)
 _button(face.contacts,devices,408,301,159,"Invite","ticket",invitations.open_for_friend)
 indicator.text="Fluxer";indicator.focus_mode=FOCUS_NONE;Deck.button(indicator,"radio",AQUA)
 indicator.add_theme_font_size_override("font_size",17);indicator.hide()
 get_parent().add_child(indicator)
 get_parent().add_child(signal_strip);signal_strip.hide();signal_strip.pressed.connect(_open_signal)
 indicator.set_anchors_preset(PRESET_CENTER_TOP);indicator.offset_top=15;indicator.offset_bottom=54
 indicator.pressed.connect(func():if not ship.paused:open(false))
 thread.add_child(invitations);invitations.setup(self)
 thread.add_child(people);people.setup(self)
 thread.add_child(audio_panel);audio_panel.setup(self)
 face.add_child(routes);routes.setup(self)
 face.add_child(library);library.setup(self)
 strip.menu=ship.menu;strip.strip_only=true;add_child(strip);strip.hide()
 var paper=ColorRect.new()
 paper.position=Vector2(37,29);paper.size=Vector2(908,494)
 paper.mouse_filter=MOUSE_FILTER_IGNORE;paper.z_index=100
 var ink:=ShaderMaterial.new()
 ink.shader=preload("link_ink.gdshader")
 paper.material=ink;face.add_child(paper)
 library.visibility_changed.connect(func():paper.visible=not library.visible)
 resized.connect(_layout);_layout()
 if Link.native_field():link.restore.call_deferred()
 _update()

func _pos(item:Control,parent:Control,x:int,y:int,w:int,h:int):
 parent.add_child(item);item.position=Vector2(x,y);item.size=Vector2(w,h)

func _label(l:Label,parent:Control,x:int,y:int,w:int,h:int,px:int,color:Color):
 _pos(l,parent,x,y,w,h);l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 l.add_theme_font_size_override("font_size",px);l.add_theme_color_override("font_color",color)
 l.clip_text=true;l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

func _button(b:Button,parent:Control,x:int,y:int,w:int,text:String,icon:String,action:Callable):
 _pos(b,parent,x,y,w,41)
 b.text=text;b.clip_text=true;b.add_theme_font_size_override("font_size",17)
 Deck.button(b,icon,AQUA,8)
 b.pressed.connect(action)

func _layout():
 var head:=0.
 if strip.visible:
  strip.fit(size);head=strip.position.y+strip.scale.y*71.
 var zoom:=maxf(.1,minf((size.x-22)/face.hardware.BOUNDS.x,(size.y-head-22)/face.hardware.BOUNDS.y))
 face.scale=Vector2.ONE*zoom
 if is_instance_valid(rise):rise.kill()
 face.rotation=0.;face.pivot_offset=face.size*.5
 face.position=((size+Vector2(0,head)-face.size)/2).round()

func _draw():
 draw_rect(Rect2(Vector2.ZERO,size),Color("020b15a6"))

func _scroll(channel:int,step:int):
 if library.visible:library.change(step);return
 var panel:=contact_scroll
 if routes.visible:panel=routes.scroll
 elif not thread.visible:return
 elif channel==1:
  if keys.visible or people.keyboard.visible:return
  panel=audio_panel.scroll if audio_panel.visible else people.results if people.visible else invitations.scroll if invitations.visible else message_scroll
 panel.scroll_vertical+=step*(59 if panel==contact_scroll else 67)

func _lift():
 if is_instance_valid(rise):rise.kill()
 face.pivot_offset=Vector2(491,278)
 # Keep hit boxes and their visual controls on the same transform.
 var goal:=face.position
 face.position.y+=size.y*.1;face.rotation=-.038
 rise=create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel()
 rise.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
 rise.tween_property(face,"position",goal,.2)
 rise.tween_property(face,"rotation",0.,.18)

func _refresh_all():
 if audio_panel.visible:audio_panel.scan();return
 link.refresh();invitations.directory.refresh()

func _link_button():
 if link.state=="offline":
  if OS.has_environment("EGREGORE_TITLE") and not link.expected_owner:
   link._note("Restart Egregore and sign in again to verify your pilot.");return
  link.link()
 else:link.reset()

func open_browser():
 if link.code:OS.shell_open(Link.APPROVE)

func _unlink():
 if confirming!="unlink":confirming="unlink";_update();return
 clear_session(true)
 enter.grab_focus()

func clear_session(unlink:=false):
 if library.visible:library.dismiss()
 if routes.visible:routes.dismiss()
 audio_panel.dismiss()
 people.dismiss()
 keys.hide();message_scroll.show();confirming="";drafts.clear();last_target="";field.clear()
 unread_notice="";pending_call="";notice_until=0
 if unlink:link.forget()
 else:
  if Link.native_field():link._token=""
  link.reset()

func open(via_menu:=true):
 if visible or not ship.cabin_ready or ship.transit_locked or ship.suspended_for_focus:return
 if not ship.paused:ship._pause(true)
 if not ship.paused:return
 invitations.directory.refresh()
 in_menu=via_menu
 back_to=get_viewport().gui_get_focus_owner()
 ship.menu.hide();show()
 strip.hide()
 if via_menu and ship.menu.page=="root":
  strip.menu=ship.menu
  ship.menu.draw_strip(strip)
 _wear();_layout();_lift();_update()
 if pending_call and link.calls.has(pending_call):
  _pick(pending_call);pending_call=""
  if not dial.disabled:dial.grab_focus()
 elif link.state=="linked":_focus_contact()
 else:enter.grab_focus()

func close():
 if not visible:return
 if library.visible:library.dismiss()
 keys.hide();message_scroll.show()
 confirming=""
 if is_instance_valid(cuff):cuff.queue_free()
 cuff=null;hide();people.dismiss();audio_panel.dismiss()
 if routes.visible:routes.dismiss()
 if link.state in ["pairing","verifying"]:link.reset()
 if link.radio.pending:link.radio.cancel()
 if invitations.visible:invitations.toggle()
 if in_menu:
  ship.menu.show()
  if is_instance_valid(back_to):back_to.grab_focus()
 else:ship._pause(false)
 _update_indicator()

func _wear():
 var rig=ship.walker.skeleton
 if not is_instance_valid(rig) or rig.find_bone("hand.L")<0:return
 cuff=BoneAttachment3D.new();rig.add_child(cuff);cuff.bone_name="forearm.L" if rig.find_bone("forearm.L")>=0 else "hand.L"
 Display.wrist(cuff)

func _focus_contact():
 if library.visible:return
 var b=_contact()
 if b:b.grab_focus()
 else:people.entry.grab_focus()

func _contact()->Button:
 for b in column.get_children():
  if b.get_meta("id")==link.target:return b
 return column.get_child(0) if column.get_child_count() else null

func _pick(key:String):
 audio_panel.dismiss()
 people.dismiss()
 keys.hide();message_scroll.show()
 if last_target:drafts[last_target]=field.text
 confirming="";last_target=key
 field.text=drafts.get(key,"")
 if invitations.visible:
  invitations.confirm="";invitations.latest=""
 link.select(key)
 if invitations.visible:invitations.tabs[invitations.section].grab_focus()
 else:replies.grab_focus()

func _dial():
 if link.voice:link.toggle_mic();return
 if not link.target:return
 if confirming!="call":confirming="call";_update();return
 confirming="";link.call_peer()

func _send():
 if not field.text.strip_edges():field.grab_focus();return
 confirming="";link.send_text(field.text)

func _sent(key:String,value:String):
 if key==link.target and field.text.strip_edges()==value:field.clear()
 if str(drafts.get(key,"")).strip_edges()==value:drafts.erase(key)

func _keys_done():
 message_scroll.show()
 ok_send.grab_focus();_hints()

func _quick():
 var i=QUICK.find(field.text)
 field.text=QUICK[(i+1)%QUICK.size()];field.caret_column=field.text.length()
 ok_send.grab_focus()

func _beacon():
 var stop:int=ship.passage_site()
 if stop<0:return
 field.text=PING+ship.flight.Regions.CONTACTS[stop].name
 ok_send.grab_focus()

func destination(text:String)->int:
 if text.begins_with(PING):
  for i in ship.flight.Regions.BERTH_CONTACT:
   if text==PING+ship.flight.Regions.CONTACTS[i].name:return i
 return -1

func _navigate(id:int)->bool:
 if id not in ship.flight.Regions.BERTH_CONTACT or ship.crew.bridge.guest:return false
 if ship.flight.avionics.navigate_to(id):
  info.text="Route set  •  "+ship.flight.Regions.CONTACTS[id].name
  return true
 info.text="Course unavailable right now."
 return false

func _incoming(who:String,is_call:bool):
 if is_call:pending_call=link._find(link.last_incoming)
 if not visible or is_call:
  unread_notice=("Incoming call  •  " if is_call else "New message  •  ")+who.left(21)
  notice_until=Time.get_ticks_msec()+6500;_update_indicator()

func _voice_state()->String:
 if link.can_speak() and link.listeners>0:
  return "Waiting for others" if link.listeners==1 else str(link.listeners)+" in call"
 return link.voice_status()

func _open_signal():
 if ship.paused:return
 open(false)
 if not visible:return
 if link.radio.active:_radio()
 elif link.voice:
  _pick(link.voice)
  if not dial.disabled:dial.grab_focus()

func talk_key()->int:
 var bindings=ship.get("desktop_input")
 if bindings:
  for code in [KEY_F8,KEY_F7,KEY_F9,KEY_F6,KEY_F5,KEY_F10,KEY_F12]:
   if code not in bindings.slots[0] and code not in bindings.slots[1]:return code
  return KEY_NONE
 return KEY_F8

func talk_hint()->String:
 if ship.prompts.gamepad or talk_key()==KEY_NONE:return ship.prompts.button_name(JOY_BUTTON_BACK)
 return OS.get_keycode_string(talk_key())

func _radio():
 audio_panel.dismiss()
 var kind=link.radio.active
 if not kind:kind="party" if link.radio.teams.has("party") else "crew"
 if not invitations.visible:invitations.toggle()
 invitations.page(invitations.KINDS.find(kind))
 invitations.focus_radio()

func _speakers():
 if not is_node_ready():return
 _lights()
 if link.voice:signal_strip.update_call(link,_voice_state(),talk_hint() if link.prefs.push else "")
 invitations.mark_speakers();audio_panel.audience()

func _lights():
 var talking:bool=not link.voice.is_empty() and not link.speakers.is_empty()
 var live:bool=link.can_speak() and not link.muted
 if face.mic_on!=live or face.speaking!=talking:
  face.mic_on=live;face.speaking=talking;face.queue_redraw()

func _update_indicator():
 if not is_instance_valid(indicator):return
 var text=unread_notice if Time.get_ticks_msec()<notice_until else ""
 signal_strip.visible=not visible and not ship.paused and not link.voice.is_empty()
 indicator.visible=not visible and not ship.paused and not text.is_empty() and not link.voice
 if indicator.visible:
  indicator.text=text;indicator.offset_left=-184;indicator.offset_right=184

func _process(_delta):
 if notice_until or link.voice or indicator.visible:
  if Time.get_ticks_msec()>=notice_until:notice_until=0
  _update_indicator()

func _update():
 if not is_node_ready() and not face.is_inside_tree():return
 _update_indicator()
 if link.voice:signal_strip.update_call(link,_voice_state(),talk_hint() if link.prefs.push else "")
 var linked=link.state=="linked"
 var arrived=linked and not thread.visible
 title.text="Field link"
 account.text=link.handle if linked else "Fluxer"
 thread.visible=linked
 for item in [station,banner,enter]:item.visible=not linked
 browser.visible=not link.code.is_empty()
 face.linked=linked;face.active=link.online;_lights();face.queue_redraw()
 _hints()
 info.text=link.detail
 if not linked:
  people.dismiss();invitations.sync();audio_panel.dismiss();audio_panel.sync()
  keys.hide();message_scroll.show()
  station.text="Stay in touch" if not link.code else link.code
  banner.text="Approve chat and calls once for this pilot. This device will remember Fluxer. The microphone starts muted." if Link.native_field() else "Approve chat and calls for this session. The microphone starts muted."
  if link.code:banner.text="Enter this code in Fluxer on your phone at fluxer.com/login?handoff=1"
  enter.text="Connect Fluxer" if link.state=="offline" else "Cancel"
  contact_state=[];thread_state=[];field.clear();drafts.clear()
  if routes.visible:routes.sync()
  elif visible and not get_viewport().gui_get_focus_owner():enter.grab_focus()
  _empty(column);_empty(feed)
  return
 face.heading.text=link.entry(link.target).get("name","Choose a contact")
 disconnect_link.text="Confirm" if confirming=="unlink" else "Unlink"
 devices.visible=not link.entry(link.target).is_empty()
 if not devices.visible:face.empty_text="Choose a friend or group" if link.address_book or link.groups else "Find a friend by name, tag or ID"
 else:face.empty_text=""
 dial.position.x=267 if link.voice else 410
 face.heading.size.x=254 if link.voice else 401
 if not link.voice:
  dial.text="Confirm" if confirming=="call" else ("Join" if link.calls.has(link.target) else "Call")
  dial.disabled=not link.online;leave.visible=false
 else:
  dial.text="Unmute" if link.muted else "Mute"
  if link.prefs.push:dial.text="Hold "+talk_hint()
  dial.disabled=not link.can_speak() or link.prefs.push;leave.visible=true
  info.text="%s  •  %s  •  %s"%[_voice_state(),link.entry(link.voice).get("name",""),"Mic off" if link.muted else "Mic live"]
  if link.audio_state=="Preparing audio" and not link.media.native():info.text="Enable audio in the browser tab. Keep it open and return here."
  if link.detail:info.text=link.detail
 if confirming=="call":
  info.text="Join this call?" if link.calls.has(link.target) else "Ring %s? Your microphone starts off."%face.heading.text
  if not link.media.native() and not link.media._desktop():info.text+="  Audio uses a browser tab."
 if confirming=="unlink":info.text="Disconnect from Fluxer and clear chats on this device?"
 if not link.online and not info.text:info.text="Reconnecting to live updates…"
 beacon.disabled=ship.passage_site()<0
 ok_send.disabled=link.posting
 face.contacts.disabled=not link.address_book.has(link.target)
 _contacts();_messages();invitations.sync();people.sync();audio_panel.sync()
 if routes.visible:routes.sync();return
 if linked and visible and not people.visible and (arrived or not get_viewport().gui_get_focus_owner()):_focus_contact()

func _empty(container:Control):
 for child in container.get_children():container.remove_child(child);child.queue_free()

func _contacts():
 var keys=link.address_book.keys()+link.groups.keys()
 var rows=[]
 for k in keys:rows.append([k,link.entry(k).name,link.unread.has(k),link.calls.has(k),k==link.target,link.groups.has(k)])
 if rows==contact_state:return
 contact_state=rows
 var focus=get_viewport().gui_get_focus_owner()
 var restore=focus!=null and focus.get_parent()==column
 _empty(column)
 for row in rows:
  var key:String=row[0]
  var b:=Button.new();column.add_child(b);b.set_meta("id",key)
  var detail:String="Incoming call" if row[3] else "Unread" if row[2] else "Group chat" if row[5] else "Direct message"
  b.custom_minimum_size=Vector2(220,55);b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
  b.tooltip_text=row[1];b.accessibility_name=row[1]+", "+detail
  for part in ["normal","hover","pressed","hover_pressed","focus"]:b.add_theme_stylebox_override(part,StyleBoxEmpty.new())
  b.draw.connect(Display.contact.bind(b,key,row[1],detail,row[4],row[2],row[3],row[5]))
  b.pressed.connect(_pick.bind(key))
 if visible and not routes.visible and not people.visible and (restore or (refresh.has_focus() and not link.target)):_focus_contact()

func _messages():
 var state=[link.target,link.history.duplicate(true),link.loading]
 if state==thread_state:return
 thread_state=state;_empty(feed)
 if not link.history:
  var empty=Label.new();feed.add_child(empty)
  empty.text="Loading…" if link.loading else "No recent text messages"
  empty.add_theme_color_override("font_color",MUTED)
 for row in link.history:
  var wrap=HBoxContainer.new();feed.add_child(wrap)
  wrap.alignment=BoxContainer.ALIGNMENT_END if row.mine else BoxContainer.ALIGNMENT_BEGIN
  var id=destination(row.text)
  var bubble=PanelContainer.new();wrap.add_child(bubble)
  bubble.add_theme_stylebox_override("panel",Deck.frame(Color("144c4d") if row.mine else Color("1c3747"),GOLD if id>=0 else Color.TRANSPARENT,13,7,13,1))
  var stack=VBoxContainer.new();bubble.add_child(stack)
  if not row.mine and link.groups.has(link.target):
   var sender=Label.new();stack.add_child(sender);sender.text=row.name.left(28);sender.add_theme_color_override("font_color",AQUA)
  if id>=0:
   var port:Dictionary=ship.flight.Regions.CONTACTS[id]
   var plot:=Button.new();stack.add_child(plot)
   plot.text=port.name+"    ›";plot.clip_text=true;plot.custom_minimum_size=Vector2(290,38)
   plot.tooltip_text="Review route   /   "+ship.flight.Regions.NAMES[port.sector]
   plot.accessibility_name="Review route to "+port.name
   Deck.button(plot,Deck.Icons.contact(port.kind),GOLD)
   plot.pressed.connect(routes.open.bind(id))
   continue
  var msg=Label.new();stack.add_child(msg);msg.text=row.text;msg.add_theme_color_override("font_color",INK)
  msg.add_theme_font_size_override("font_size",17)
  msg.custom_minimum_size.x=clampf(msg.get_theme_font("font").get_string_size(msg.text,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+4,16,433)
  msg.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

 _bottom.call_deferred()

func _bottom():
 if is_inside_tree():
  await get_tree().process_frame
  if is_instance_valid(message_scroll):message_scroll.scroll_vertical=int(message_scroll.get_v_scroll_bar().max_value)

func _hints():
 if audio_panel.visible:audio_panel.sync()
 status.text="" if ship.prompts.gamepad else "F4   Field link      /      Ctrl+F   Find      /      Enter   Choose      /      Esc   Back"
 if link.voice and link.prefs.push and not ship.prompts.gamepad:status.text+="      /      Hold "+talk_hint()+" to talk"
 if routes.visible and not ship.prompts.gamepad:status.text=ship.prompts.glyph("tab_pair")+"   Tabs      /      ↑ ↓   Stop      /      Enter   Choose      /      Esc   Back"
 if not ship.prompts.gamepad:
  if invitations.visible:status.text=ship.prompts.glyph("tab_pair")+"    Switch group      /      Enter    Choose      /      Esc    Chats"
  elif not thread.visible and not routes.visible:status.text="Enter   Choose      /      Esc   Back"
 status.queue_redraw()

func _badges():
 if not ship.prompts.gamepad:return
 var bindings=[[ship.prompts.menu_key(true),"Choose"],[ship.prompts.menu_key(false),"Back"]]
 if routes.visible or invitations.visible:
  bindings.append([JOY_BUTTON_LEFT_SHOULDER,"Previous"])
  bindings.append([JOY_BUTTON_RIGHT_SHOULDER,"Next"])
 elif keys.visible or people.keyboard.visible:bindings.append_array([[JOY_BUTTON_X,"Erase"],[JOY_BUTTON_Y,"Space"],[JOY_BUTTON_RIGHT_SHOULDER,"Language"]])
 else:
  if link.state=="linked" and not people.visible and not routes.visible:bindings.append([JOY_BUTTON_X,"Find"])
 if link.voice and not (keys.visible or people.keyboard.visible):bindings.append([JOY_BUTTON_BACK,"Hold to talk"] if link.prefs.push else [JOY_BUTTON_Y,"Microphone"])
 for i in bindings.size():
  var pos=Vector2(18+i*(150 if bindings.size()<5 else 148),18)
  var key=bindings[i][0]
  Deck.Icons.pad_button(status,key if key is String else ship.prompts.button_name(key),pos,AQUA,Deck.BG)
  status.draw_string(ThemeDB.fallback_font,pos+Vector2(23,6),bindings[i][1],HORIZONTAL_ALIGNMENT_LEFT,-1,17,MUTED)

func _input(e:InputEvent):
 if not visible or ship.suspended_for_focus:return
 if library.visible:
  if library.handle(e):get_viewport().set_input_as_handled()
  return
 if strip.visible and not (audio_panel.visible or people.visible or routes.visible or keys.visible or invitations.visible or (e is InputEventKey and field.has_focus())) and ship.menu.turn_page(e):
  get_viewport().set_input_as_handled();return
 if audio_panel.visible and audio_panel.handle(e):pass
 elif people.visible and people.handle(e):pass
 elif routes.visible and (e.is_action_pressed("next_item") or e.is_action_pressed("previous_item")):
  routes.filter(posmod(routes.category+(1 if e.is_action_pressed("next_item") else -1),3))
 elif not routes.visible and link.state=="linked" and not keys.visible and ((e is InputEventKey and e.pressed and not e.echo and e.ctrl_pressed and e.keycode==KEY_F) or (not people.visible and e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_X)):
  people.toggle()
 elif invitations.visible and (e.is_action_pressed("next_item") or e.is_action_pressed("previous_item")):
  invitations.page(posmod(invitations.section+(1 if e.is_action_pressed("next_item") else -1),3))
 elif keys.visible and (e is InputEventJoypadButton or e is InputEventJoypadMotion or e is InputEventKey):
  keys.handle(e)
 elif e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_B and field.has_focus():
  message_scroll.hide();keys.show_keys();_hints()
 elif e.is_action_pressed("ui_cancel") or e.is_action_pressed("cancel_ship") or (e.is_action_pressed("pause_ship") and not (field.has_focus() and e is InputEventKey)) or (e is InputEventKey and e.pressed and e.keycode==KEY_F4):
  if routes.visible:routes.back()
  elif audio_panel.visible:audio_panel.toggle()
  elif people.visible:people.back()
  elif invitations.visible:invitations.toggle()
  elif confirming:confirming="";_update()
  elif field.has_focus():replies.grab_focus()
  else:close()
 elif e is InputEventJoypadMotion and e.axis==JOY_AXIS_RIGHT_Y:
  var panel=routes.scroll if routes.visible else audio_panel.scroll if audio_panel.visible else invitations.scroll if invitations.visible else message_scroll
  panel.scroll_vertical+=int(e.axis_value*29)
 elif e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_Y and link.voice:link.toggle_mic()
 elif e.is_action_pressed("ui_accept") and get_viewport().gui_get_focus_owner() is Button:
  var button:=get_viewport().gui_get_focus_owner() as Button
  if not button.disabled:button.pressed.emit()
 else:return
 get_viewport().set_input_as_handled()
