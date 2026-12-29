# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## The field terminal is a pause surface, so opening it never advances a
## docking manoeuvre, fires equipment or throws away another panel's focus.
const Paper=preload("res://scripts/world_paper.gd")
const Display=preload("res://scripts/link_display.gd")
const Link=preload("res://addons/avatar/comms/fluxer_link.gd")
const PING="Egregore • Meet at "
const QUICK=["On my way!","Ready when you are.","Give me a minute.","Call me?"]
var ship
var link:=Link.new()
var people=preload("field_people.gd").new()
var audio_panel=preload("field_audio.gd").new()
var invitations=preload("res://scripts/field_invites.gd").new()
var face:=Display.new()
var routes=preload("link_routes.gd").new()
var rise:Tween
var indicator:=Button.new()
var signal_strip=Display.VoiceBar.new()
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
var status:=Control.new()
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
var locale:=""
var invite_return:Control
var remembered:Control
var remembered_right:Control
var thread_revision:=0
var selection_revision:=0

func t(words:String)->String:
 return Display.t(words)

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
 locale=Display.Language.current()
 Paper.stationery(self,17)
 face.size=Display.PAGE;add_child(face)
 face.add_child(thread);thread.size=face.size;thread.mouse_filter=MOUSE_FILTER_IGNORE
 face.hardware.scrolled.connect(_scroll)
 _label(title,face,102,18,118,46,23,Paper.HEAD)
 _button(radio_button,face,549,21,110,"Voice","radio",_radio)
 _label(account,face,549,21,110,40,17,Paper.HEAD);account.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 _button(back_button,face,800,21,128,"Back","back",_back)
 _label(info,face,59,468,864,41,16,Paper.HEAD)
 info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 _pos(status,face,55,508,872,31)
 status.mouse_filter=MOUSE_FILTER_IGNORE
 status.draw.connect(_badges)
 ship.prompts.device_changed.connect(_hints)
 _label(station,face,451,143,448,53,30,Paper.HEAD)
 _label(banner,face,452,201,444,119,19,Paper.DARK);banner.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 _button(enter,face,451,343,222,"Connect Fluxer","radio",_link_button)
 _button(browser,face,686,343,212,"Open Fluxer","exit",open_browser)
 _pos(contact_scroll,thread,54,149,269,245)
 contact_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 contact_scroll.follow_focus=true;contact_scroll.add_child(column)
 column.size_flags_horizontal=SIZE_EXPAND_FILL;column.add_theme_constant_override("separation",5)
 _button(refresh,thread,54,403,128,"Refresh","refresh",_refresh_all)
 _button(disconnect_link,thread,189,403,134,"Unlink","exit",_unlink)
 Paper.button(disconnect_link,"exit",Paper.ROSE,5)
 _pos(devices,thread,361,99,569,348)
 _label(face.heading,devices,2,0,254,42,22,Paper.HEAD)
 _button(dial,devices,267,0,157,"Call","radio",_dial)
 _button(leave,devices,432,0,135,"Hang up","exit",link.hang_up)
 Paper.button(leave,"exit",Paper.ROSE,5)
 _pos(message_scroll,devices,0,52,568,182)
 message_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 message_scroll.follow_focus=true
 message_scroll.add_child(feed);feed.size_flags_horizontal=SIZE_EXPAND_FILL
 feed.add_theme_constant_override("separation",7)
 _pos(field,devices,0,246,440,42)
 field.placeholder_text=t("Write a message");field.max_length=1000
 field.add_theme_font_size_override("font_size",18)
 field.text_submitted.connect(func(_text):_send())
 _button(ok_send,devices,448,246,119,"Send","chat",_send)
 keys.field=field;devices.add_child(keys);keys.position=Vector2(0,52)
 keys.finished.connect(_keys_done)
 _button(replies,devices,0,301,169,"Quick reply","chat",_quick)
 _button(beacon,devices,177,301,209,"Share stop","pin",_beacon)
 _button(face.contacts,devices,394,301,173,"Invite","ticket",_invite)
 indicator.text="Fluxer";indicator.focus_mode=FOCUS_NONE;Paper.button(indicator,"radio")
 indicator.add_theme_font_size_override("font_size",17);indicator.hide()
 indicator.clip_text=true
 get_parent().add_child(indicator)
 get_parent().add_child(signal_strip);signal_strip.hide();signal_strip.pressed.connect(_open_signal)
 indicator.set_anchors_preset(PRESET_CENTER_TOP);indicator.offset_top=15;indicator.offset_bottom=54
 indicator.pressed.connect(func():if not ship.paused:open(false))
 thread.add_child(invitations);invitations.setup(self)
 thread.add_child(people);people.setup(self)
 thread.add_child(audio_panel);audio_panel.setup(self)
 face.add_child(routes);routes.setup(self)
 for panel:ScrollContainer in [contact_scroll,message_scroll,people.results,audio_panel.scroll,invitations.scroll,routes.scroll]:
  for contents in panel.get_children():
   if contents is Container:contents.sort_children.connect(_sorted.bind(panel))
 for keyboard in [keys,people.keyboard]:
  keyboard.visibility_changed.connect(_hints)
 for view in [invitations,people,audio_panel,routes]:
  view.visibility_changed.connect(_hints)
 get_viewport().gui_focus_changed.connect(_focused)
 resized.connect(_layout);_layout()
 if Link.native_field():link.restore.call_deferred()
 _update()

func _pos(item:Control,parent:Control,x:int,y:int,w:int,h:int):
 parent.add_child(item);item.position=Vector2(x,y);item.size=Vector2(w,h)

func _label(l:Label,parent:Control,x:int,y:int,w:int,h:int,px:int,color:Color):
 _pos(l,parent,x,y,w,h);l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 l.add_theme_font_size_override("font_size",px)
 l.add_theme_color_override("font_color",color)
 l.clip_text=true;l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

func _button(b:Button,parent:Control,x:int,y:int,w:int,words:String,icon:String,action:Callable):
 _pos(b,parent,x,y,w,41)
 if words:b.set_meta("online_word",words)
 b.text=t(words);b.clip_text=true;b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 b.add_theme_font_size_override("font_size",17)
 Paper.button(b,icon,Paper.HEAD,5)
 _fit(b)
 b.pressed.connect(action)

func _fit(b:Button):
 var px:=17
 var space:=b.size.x-b.get_theme_stylebox("normal").get_minimum_size().x
 while px>14 and Paper.face().get_string_size(b.text,0,-1,px).x>space:px-=1
 if b.get_theme_font_size("font_size")!=px:b.add_theme_font_size_override("font_size",px)

func _language():
 var current:=Display.Language.current()
 if current==locale:return
 locale=current
 Paper.stationery(self,17)
 # Only retranslate controls authored here. A name or a chat line may itself
 # match an English catalogue key and must never pass through the catalogue.
 for node in face.find_children("*","Button",true,false):
  if not node.has_meta("online_word"):continue
  var b:=node as Button
  b.text=t(b.get_meta("online_word"))
  b.add_theme_font_override("font",Paper.face())
  _fit(b)
 field.placeholder_text=t("Write a message")
 people.input.placeholder_text=t("Name, username#1234 or Fluxer ID")
 audio_panel.empty.text=t("Join a call to adjust each voice.")
 for i in 4:
  face.hardware.get_child(i).tooltip_text=t("Scroll up" if i%2==0 else "Scroll down")
 indicator.add_theme_font_override("font",Paper.face())
 contact_state=[];thread_state=[]

func _layout():
 var fit:=maxf(.1,minf(size.x/Paper.CANVAS.x,size.y/Paper.CANVAS.y))
 face.scale=Vector2.ONE*fit*1.24
 if is_instance_valid(rise):rise.kill()
 face.position=((size-face.size*face.scale)*.5).round()

func _draw():
 draw_rect(Rect2(Vector2.ZERO,size),Color(Paper.DARK,.48))

func _scroll(channel:int,step:int):
 var panel:=contact_scroll
 if routes.visible:panel=routes.scroll
 elif not thread.visible:return
 elif channel==1:
  if keys.visible or people.keyboard.visible:return
  panel=audio_panel.scroll if audio_panel.visible else people.results if people.visible else invitations.scroll if invitations.visible else message_scroll
 if panel.is_visible_in_tree():panel.scroll_vertical+=step*(61 if panel==contact_scroll else 67)

func _lift():
 if is_instance_valid(rise):rise.kill()
 var goal:=face.position
 face.position.y+=size.y*.035
 rise=create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
 rise.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
 rise.tween_property(face,"position",goal,.14)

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
 if confirming!="unlink":
  if invitations.visible:invitations.toggle()
  people.dismiss();audio_panel.dismiss();keys.hide();message_scroll.show()
  confirming="unlink";_update();disconnect_link.grab_focus()
  return
 clear_session(true)
 enter.grab_focus()

func clear_session(unlink:=false):
 remembered=null;remembered_right=null;invite_return=null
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
 _language()
 in_menu=via_menu
 back_to=get_viewport().gui_get_focus_owner() if via_menu else null
 ship.menu.hide()
 show();_wear();_layout();_lift()
 invitations.directory.refresh()
 _update()
 if pending_call and link.calls.has(pending_call):
  _pick(pending_call);pending_call=""
  if not dial.disabled:dial.grab_focus()
 elif link.state=="linked":
  if _available(remembered):remembered.grab_focus()
  else:_focus_contact()
 else:enter.grab_focus()

func close():
 if not visible:return
 var focus:=get_viewport().gui_get_focus_owner()
 if _available(focus) and not confirming and (focus==people.entry or focus.get_parent()==column or focus==refresh or focus==replies or focus==beacon or focus==face.contacts or focus==field or focus in [audio_panel.entry,invitations.entry,routes.entry]):
  remembered=focus
 else:remembered=null
 confirming="";invite_return=null
 if is_instance_valid(cuff):cuff.queue_free()
 cuff=null;hide()
 keys.hide();message_scroll.show();people.dismiss();audio_panel.dismiss()
 if routes.visible:routes.dismiss()
 if link.state in ["pairing","verifying"]:link.reset()
 if link.radio.pending:link.radio.cancel()
 if invitations.visible:invitations.toggle()
 if in_menu:
  ship.menu.show()
  if is_instance_valid(back_to) and back_to.is_visible_in_tree() and back_to.focus_mode!=FOCUS_NONE:back_to.grab_focus()
 else:ship._pause(false)
 back_to=null
 _update_indicator()

func _invite():
 invite_return=face.contacts
 invitations.open_for_friend()

# menu_pad can use this suffix to cancel a held gesture on a change of
# recipient, confirmation, nested keyboard or page. No account IDs in it.
func input_surface()->String:
 if routes.visible:return "routes/"+str(routes.category)
 if people.visible:return "find/%s/%s"%[people.keyboard.visible,not people.confirm.is_empty()]
 if audio_panel.visible:return "audio"
 if invitations.visible:return "invites/%d/%s"%[invitations.section,not invitations.confirm.is_empty()]
 if keys.visible:return "typing"
 return "%s/%d/%s"%[link.state,selection_revision,confirming]

func _back():
 if people.keyboard.visible:people.finish_keys(false)
 elif keys.visible:
  keys.hide();message_scroll.show();field.grab_focus()
 elif routes.visible:routes.back()
 elif audio_panel.visible:audio_panel.toggle()
 elif people.visible:
  if people.confirm:people.confirm={};_update()
  else:people.back()
 elif invitations.visible:
  if invitations.confirm:
   invitations.confirm="";invitations.latest="";invitations.redraw()
  else:invitations.toggle()
 elif confirming:confirming="";_update()
 elif field.has_focus():replies.grab_focus()
 else:close()
 _hints()

func _wear():
 var rig=ship.walker.skeleton
 if not is_instance_valid(rig) or rig.find_bone("hand.L")<0:return
 cuff=BoneAttachment3D.new();rig.add_child(cuff);cuff.bone_name="forearm.L" if rig.find_bone("forearm.L")>=0 else "hand.L"
 Display.wrist(cuff)

func _focus_contact():
 var b=_contact()
 if not visible or not thread.is_visible_in_tree():return
 if b:b.grab_focus()
 else:people.entry.grab_focus()

func _contact()->Button:
 for b in column.get_children():
  if b.get_meta("id")==link.target:return b
 return column.get_child(0) if column.get_child_count() else null

func _pick(key:String):
 if not link.entry(key):return
 audio_panel.dismiss()
 people.dismiss()
 keys.hide();message_scroll.show()
 if last_target:drafts[last_target]=field.text
 selection_revision+=1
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
 if link.posting or not link.entry(link.target):return
 if not field.text.strip_edges():field.grab_focus();return
 confirming="";link.send_text(field.text)

func _sent(key:String,value:String):
 if key==link.target and field.text.strip_edges()==value:field.clear()
 if str(drafts.get(key,"")).strip_edges()==value:drafts.erase(key)

func _keys_done():
 message_scroll.show()
 ok_send.grab_focus();_hints()

func _quick():
 var i:=-1
 for j in QUICK.size():
  if field.text==t(QUICK[j]):i=j
 field.text=t(QUICK[(i+1)%QUICK.size()]);field.caret_column=field.text.length()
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
  info.text=t("Course set")+"  ·  "+ship.flight.Regions.CONTACTS[id].name
  return true
 info.text=t("Course unavailable right now.")
 return false

func _incoming(who:String,is_call:bool):
 if is_call:pending_call=link._find(link.last_incoming)
 if not visible or is_call:
  unread_notice=t("Incoming call" if is_call else "New message")+"  ·  "+who.left(21)
  notice_until=Time.get_ticks_msec()+6500;_update_indicator()

func _voice_state()->String:
 if link.can_speak() and link.listeners>0:
  return t("Waiting for others") if link.listeners==1 else t("%d in call")%link.listeners
 return t(link.voice_status())

func _open_signal():
 if ship.paused or visible:return
 open(false)
 if not visible:return
 if link.radio.active:_radio()
 elif link.voice:_radio()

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
 if link.voice and not link.radio.active:
  if invitations.visible:invitations.toggle()
  if link.target!=link.voice or not devices.is_visible_in_tree():_pick(link.voice)
  if not dial.disabled:dial.grab_focus()
  elif leave.is_visible_in_tree():leave.grab_focus()
  return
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
 var connected:bool=not link.voice.is_empty()
 if face.mic_on!=live or face.speaking!=talking or face.voice!=connected:
  face.voice=connected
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
 var linked:bool=link.state=="linked"
 title.text=t("Online")
 account.text=link.handle if linked else "Fluxer"
 account.tooltip_text=account.text
 thread.visible=linked and not routes.visible
 for item in [station,banner,enter]:item.visible=not linked and not routes.visible
 browser.visible=not link.code.is_empty() and not routes.visible
 face.linked=linked;face.active=link.online;_lights();face.queue_redraw()
 face.hardware.visible=linked or routes.visible
 info.size.x=783 if link.voice else 864
 info.text=t(link.detail)
 if not linked:
  people.dismiss();invitations.sync();audio_panel.dismiss();audio_panel.sync()
  keys.hide();message_scroll.show()
  station.text=t("Stay in touch") if not link.code else link.code
  banner.text=t("Approve chat and calls once for this pilot. This device will remember Fluxer. The microphone starts muted." if Link.native_field() else "Approve chat and calls for this session. The microphone starts muted.")
  if link.code:banner.text=t("Enter this code in Fluxer on your phone at fluxer.com/login?handoff=1")
  enter.text=t("Connect Fluxer" if link.state=="offline" else "Cancel")
  if not info.text and not link.code:info.text=t("You can browse nearby stops and plan a route without linking Fluxer.")
  contact_state=[];thread_state=[];field.clear();drafts.clear();confirming="";last_target=""
  remembered=null;remembered_right=null;invite_return=null
  _empty(column);_empty(feed)
  if routes.visible:routes.sync()
  elif visible and not _available(get_viewport().gui_get_focus_owner()):enter.grab_focus()
  _hints()
  return
 face.heading.text=link.entry(link.target).get("name",t("Choose a contact"))
 disconnect_link.text=t("Confirm" if confirming=="unlink" else "Unlink")
 devices.visible=not link.entry(link.target).is_empty() and not (people.visible or audio_panel.visible or invitations.visible)
 if link.target.is_empty() and last_target:
  selection_revision+=1
  keys.hide();message_scroll.show();last_target="";field.clear();confirming=""
 face.empty_text=""
 if not devices.visible:face.empty_text=t("Choose a friend or group" if link.address_book or link.groups else "Find a friend by name, tag or ID")
 dial.position.x=267 if link.voice else 410
 face.heading.size.x=254 if link.voice else 401
 if not link.voice:
  dial.text=t("Confirm" if confirming=="call" else ("Join" if link.calls.has(link.target) else "Call"))
  dial.disabled=not link.online;leave.visible=false
 else:
  dial.text=t("Unmute" if link.muted else "Mute")
  if link.prefs.push:dial.text=t("Hold %s")%talk_hint()
  dial.disabled=not link.can_speak() or link.prefs.push;leave.visible=true
  info.text="%s  ·  %s  ·  %s"%[_voice_state(),link.entry(link.voice).get("name",""),t("Mic off" if link.muted else "Mic live")]
  if link.audio_state=="Preparing audio" and not link.media.native():info.text=t("Enable audio in the browser tab. Keep it open and return here.")
  if link.detail:info.text=t(link.detail)
 if confirming=="call":
  info.text=t("Join this call?") if link.calls.has(link.target) else t("Ring %s? Your microphone starts off.")%face.heading.text
  if not link.media.native() and not link.media._desktop():info.text+="  "+t("Audio uses a browser tab.")
 if confirming=="unlink":info.text=t("Disconnect from Fluxer and clear chats on this device?")
 if not link.online and not info.text:info.text=t("Reconnecting to live updates…")
 beacon.disabled=ship.passage_site()<0
 ok_send.disabled=link.posting
 face.contacts.disabled=not link.address_book.has(link.target)
 _contacts();_messages();invitations.sync();people.sync();audio_panel.sync()
 if routes.visible:routes.sync()
 elif visible and not keys.visible and not people.keyboard.visible and not _available(get_viewport().gui_get_focus_owner()):
  if people.visible:people.input.grab_focus()
  elif audio_panel.visible:audio_panel.mode.grab_focus()
  elif invitations.visible:invitations.tabs[invitations.section].grab_focus()
  elif link.posting and devices.visible:field.grab_focus()
  else:_focus_contact()
 _hints()

func _empty(container:Control):
 for child in container.get_children():container.remove_child(child);child.queue_free()

func _contacts():
 var ids:Array=link.address_book.keys()+link.groups.keys()
 var rows:=[]
 for k in ids:rows.append([k,link.entry(k).name,link.unread.has(k),link.calls.has(k),k==link.target,link.groups.has(k)])
 if rows==contact_state:return
 contact_state=rows
 var focus:=get_viewport().gui_get_focus_owner()
 var restore:String=focus.get_meta("id","") if focus and focus.get_parent()==column else ""
 var match_button:Button
 _empty(column)
 for row in rows:
  var key:String=row[0]
  var b:=Button.new();column.add_child(b);b.set_meta("id",key)
  var detail:=t("Incoming call" if row[3] else "Unread" if row[2] else "Group chat" if row[5] else "Direct message")
  b.custom_minimum_size=Vector2(220,56);b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
  b.tooltip_text=row[1];b.accessibility_name=row[1]+", "+detail
  for part in ["normal","hover","pressed","hover_pressed","focus"]:b.add_theme_stylebox_override(part,StyleBoxEmpty.new())
  b.draw.connect(Display.contact.bind(b,key,row[1],detail,row[4],row[2],row[3],row[5]))
  b.pressed.connect(_pick.bind(key))
  if key==restore:match_button=b
 if visible and not routes.visible and restore:
  if match_button:match_button.grab_focus()
  else:people.entry.grab_focus()

func _messages():
 var state:=[link.target,link.history.duplicate(true),link.loading]
 if state==thread_state:return
 var focus:=get_viewport().gui_get_focus_owner()
 var keep:String=focus.get_meta("message","") if focus and feed.is_ancestor_of(focus) else ""
 var same:bool=not thread_state.is_empty() and thread_state[0]==link.target
 var bar:=message_scroll.get_v_scroll_bar()
 var end:bool=not same or (not keep and bar.value+bar.page>=bar.max_value-5)
 var offset:=message_scroll.scroll_vertical
 thread_revision+=1
 thread_state=state;_empty(feed)
 var restore:Control
 if not link.history:
  var empty:=Label.new();feed.add_child(empty)
  empty.text=t("Loading…" if link.loading else "No recent text messages")
  empty.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
  empty.add_theme_color_override("font_color",Paper.MUTED)
 for row in link.history:
  var wrap:=HBoxContainer.new();feed.add_child(wrap)
  wrap.alignment=BoxContainer.ALIGNMENT_END if row.mine else BoxContainer.ALIGNMENT_BEGIN
  var id:=destination(row.text)
  var bubble:=PanelContainer.new();wrap.add_child(bubble)
  var skin:=Paper.frame(Paper.SELECTED if row.mine else Paper.PAPER,Paper.GOLD if id>=0 else Color.TRANSPARENT,13,7,16,1)
  bubble.add_theme_stylebox_override("panel",skin)
  var stack:=VBoxContainer.new();bubble.add_child(stack)
  if not row.mine and link.groups.has(link.target):
   var sender:=Label.new();stack.add_child(sender);sender.text=row.name.left(28)
   sender.add_theme_color_override("font_color",Paper.HEAD)
   sender.clip_text=true;sender.custom_minimum_size.x=215
  var item:Control=bubble
  if id>=0:
   var port:Dictionary=ship.flight.Regions.CONTACTS[id]
   var plot:=Button.new();stack.add_child(plot)
   plot.text=port.name+"    ›";plot.clip_text=true;plot.custom_minimum_size=Vector2(325,41)
   plot.tooltip_text=t("Review route")+"   /   "+ship.flight.Regions.NAMES[port.sector]
   plot.accessibility_name=t("Review route to %s")%port.name
   Paper.button(plot,Paper.Icons.contact(port.kind),Paper.GOLD)
   plot.pressed.connect(routes.open.bind(id))
   item=plot
  else:
   var msg:=Label.new();stack.add_child(msg);msg.text=row.text;msg.add_theme_color_override("font_color",Paper.DARK)
   msg.add_theme_font_size_override("font_size",18)
   msg.custom_minimum_size.x=clampf(Paper.face(850).get_string_size(msg.text,0,-1,18).x+5,20,460)
   msg.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
   bubble.focus_mode=FOCUS_ALL;bubble.accessibility_name=row.text
   bubble.focus_entered.connect(_bubble_focus.bind(skin,true))
   bubble.focus_exited.connect(_bubble_focus.bind(skin,false))
  item.set_meta("message",str(row.get("id","")))
  wrap.set_meta("item",item)
  if same and keep and item.get_meta("message")==keep:restore=item
 if visible and devices.is_visible_in_tree() and keep:
  if restore:restore.grab_focus()
  else:replies.grab_focus()
 _position_feed.call_deferred(thread_revision,end,offset)

func _bubble_focus(skin:StyleBoxFlat,on:bool):
 skin.border_color=Paper.HONEY if on else Color.TRANSPARENT
 skin.set_border_width_all(3 if on else 1)

func _position_feed(revision:int,end:bool,offset:int):
 if not is_inside_tree():return
 await get_tree().process_frame
 if revision!=thread_revision or not is_instance_valid(message_scroll):return
 var focus:=get_viewport().gui_get_focus_owner()
 if focus and feed.is_ancestor_of(focus):
  if not end:message_scroll.ensure_control_visible(focus)
 elif end:message_scroll.scroll_vertical=int(message_scroll.get_v_scroll_bar().max_value)
 else:message_scroll.scroll_vertical=offset

func _hints():
 if not is_instance_valid(status):return
 if link.voice and link.prefs.push and dial.visible:dial.text=t("Hold %s")%talk_hint()
 if visible:
  for b in [dial,disconnect_link,people.entry,invitations.entry]:
   if b.is_visible_in_tree():_fit(b)
 status.queue_redraw()

func _badges():
 var pad:bool=ship.prompts.gamepad
 var keyboard:bool=keys.visible or people.keyboard.visible
 var owner_node:=get_viewport().gui_get_focus_owner()
 var action:="Choose"
 if owner_node is LineEdit:
  action="Type" if pad else ("Send" if owner_node==field else "Search")
 elif owner_node is HSlider:action="Reset"
 elif owner_node is PanelContainer:action="Write"
 var hints:=[[ship.prompts.menu_key(true) if pad else "Enter",action],[ship.prompts.menu_key(false) if pad else "Esc","Back"]]
 if keyboard:
  if pad:
   hints.append([ship.prompts.button_name(JOY_BUTTON_X),"Erase"])
   hints.append([ship.prompts.button_name(JOY_BUTTON_Y),"Space"])
   hints.append([ship.prompts.glyph("next_item"),"Language"])
 elif routes.visible or invitations.visible:
  hints.append([ship.prompts.glyph("tab_pair"),"Switch tab"])
 elif thread.visible and not people.visible:
  hints.append([ship.prompts.button_name(JOY_BUTTON_X) if pad else "Ctrl+F","Find"])
 if link.voice and not keyboard:
  if link.prefs.push:hints.append([talk_hint(),"Hold to talk"])
  elif pad:hints.append([ship.prompts.button_name(JOY_BUTTON_Y),"Microphone"])
 if pad and not keyboard and ship.preferences.values.get("Menu pointer","Auto")!="Focus":
  hints.append([ship.prompts.button_name(JOY_BUTTON_RIGHT_STICK),"Pointer / scroll"])
 var pitch:=status.size.x/hints.size()
 for i in hints.size():
  var pos:=Vector2(i*pitch+3,15)
  var key:String=hints[i][0]
  var wide:=maxf(34,Paper.face().get_string_size(key,0,-1,16).x+16)
  if pad and key.length()<3:
   Paper.Icons.pad_button(status,key,pos+Vector2(14,0),Paper.HEAD,Paper.CREAM)
   wide=29
  else:
   Paper.pill(status,Rect2(pos-Vector2(0,13),Vector2(wide,26)),Paper.SOFT)
   Paper.print_at(status,pos+Vector2(0,6),key,wide,16,Paper.HEAD,HORIZONTAL_ALIGNMENT_CENTER)
  Paper.print_at(status,pos+Vector2(wide+8,6),t(hints[i][1]),pitch-wide-15,17,Paper.DARK)

func _available(item)->bool:
 return is_instance_valid(item) and item is Control and item.is_visible_in_tree() and is_ancestor_of(item) and item.focus_mode!=FOCUS_NONE and not (item is BaseButton and item.disabled)

func _focused(item:Control):
 if not visible or not is_ancestor_of(item):return
 _pending_focus=weakref(item)
 if thread.is_ancestor_of(item) and item not in [people.entry,refresh,disconnect_link] and not column.is_ancestor_of(item):
  remembered_right=item
 _hints()

func _row(rows:Array,items:Array):
 var enabled:=items.filter(_available)
 if enabled:rows.append(enabled)

func _left()->Array:
 var rows:=[]
 _row(rows,[people.entry])
 for b in column.get_children():_row(rows,[b])
 _row(rows,[refresh,disconnect_link])
 return rows

func _right()->Array:
 var rows:=[]
 if not thread.visible:
  _row(rows,[enter,browser])
 elif people.visible:
  _row(rows,[people.input,people.go])
  for b in people.column.get_children():_row(rows,[b])
 elif audio_panel.visible:
  _row(rows,[audio_panel.mode,audio_panel.noise])
  for b in audio_panel.routes.values():_row(rows,[b])
  for id in audio_panel.labels:
   _row(rows,[audio_panel.labels[id],audio_panel.levels[id]])
 elif invitations.visible:
  _row(rows,invitations.tabs)
  _row(rows,invitations.policies)
  _row(rows,[invitations.tune,invitations.hang])
  for item in invitations.rows.get_children():
   if item is Button:_row(rows,[item])
   elif item is HBoxContainer:_row(rows,item.get_children().filter(func(c):return c is Button))
 elif devices.visible:
  _row(rows,[dial,leave])
  for item in feed.get_children():
   if item.has_meta("item"):_row(rows,[item.get_meta("item")])
  _row(rows,[field,ok_send])
  _row(rows,[replies,beacon,face.contacts])
 return rows

# Containers queue their first sort after populating a contact, invite or
# route page. Follow its new owner after layout too. A scroll gesture made
# later must not snap back to a previously focused item.
var _pending_focus:WeakRef
func _sorted(panel:ScrollContainer)->void:
 if _pending_focus and panel.is_visible_in_tree():_follow_layout(panel)

func _follow_layout(panel:ScrollContainer)->void:
 if not _pending_focus or not is_inside_tree() or not visible or not is_instance_valid(panel):return
 var item=_pending_focus.get_ref()
 if not _available(item) or not item.has_focus() or not panel.is_ancestor_of(item):return
 var rect:Rect2=panel.get_global_transform().affine_inverse()*item.get_global_rect()
 var bar:=panel.get_v_scroll_bar()
 if rect.size.y<1. or bar.page<=0. or bar.max_value<=0.:return
 if rect.position.y<0.:panel.scroll_vertical+=floori(rect.position.y)
 elif rect.end.y>bar.page:panel.scroll_vertical+=ceili(rect.end.y-bar.page)
 _pending_focus=null

func _go(item:Control):
 if not _available(item):return
 item.grab_focus()
 for panel in [contact_scroll,message_scroll,people.results,audio_panel.scroll,invitations.scroll,routes.scroll]:
  if panel.is_ancestor_of(item):
   panel.ensure_control_visible(item)
   _pending_focus=weakref(item)
   _follow_layout.call_deferred(panel)
   break

func _header()->Array:
 return [invitations.entry,routes.entry,radio_button,audio_panel.entry,back_button].filter(_available)

func _enter_right(rows:Array):
 if _available(remembered_right):_go(remembered_right)
 elif invitations.visible:_go(invitations.tabs[invitations.section])
 elif rows:_go(rows[0][0])
 else:_go(invitations.entry)

func _chart_move(item:Control,x:int,y:int):
 var tabs:Array=routes.tabs
 var nodes:VBoxContainer=routes.list
 if item in tabs:
  if x:_go(tabs[posmod(tabs.find(item)+x,tabs.size())])
  elif y<0:_go(routes.entry)
  elif nodes.get_child_count():
   for b in nodes.get_children():
    if b.get_meta("berth")==routes.selected:_go(b);return
   _go(nodes.get_child(0))
 elif item==routes.plot:
  if x<0 or y<0:
   for b in nodes.get_children():
    if b.get_meta("berth")==routes.selected:_go(b);return
 elif item and item.get_parent()==nodes:
  if x>0:_go(routes.plot)
  elif x<0:_go(tabs[routes.category])
  elif y:
   var next:=item.get_index()+y
   if next<0:_go(tabs[routes.category])
   elif next<nodes.get_child_count():_go(nodes.get_child(next))
   else:_go(routes.plot)
 else:_go(tabs[routes.category])

func _move(x:int,y:int):
 var item:=get_viewport().gui_get_focus_owner()
 var head:=_header()
 if item in head:
  if x:_go(head[posmod(head.find(item)+x,head.size())])
  elif routes.visible:_go(routes.tabs[routes.category])
  elif not thread.visible:_go(enter)
  elif item==invitations.entry and not invitations.visible:_focus_contact()
  elif not devices.visible and not (people.visible or audio_panel.visible or invitations.visible):_focus_contact()
  else:_enter_right(_right())
  return
 if routes.visible:_chart_move(item,x,y);return
 var left:Array=_left() if thread.visible else []
 var right:=_right()
 for rows in [left,right]:
  for index in rows.size():
   var row:Array=rows[index]
   var col:=row.find(item)
   if col<0:continue
   if x:
    if item is HSlider:
     item.value+=x*item.step
    elif col+x>=0 and col+x<row.size():_go(row[col+x])
    elif x<0 and rows==right and left:_focus_contact()
    elif x>0 and rows==left:_enter_right(right)
    elif not left:_go(routes.entry if x<0 else back_button)
    return
   if feed.is_ancestor_of(item) and item.size.y>message_scroll.size.y:
    var area:=message_scroll.get_global_rect()
    var box:=item.get_global_rect()
    if (y<0 and box.position.y<area.position.y-1) or (y>0 and box.end.y>area.end.y+1):
     message_scroll.scroll_vertical+=y*130
     return
   if rows==right and _scroll_edge(index,rows.size(),y):return
   var j:int=index+y
   if j<0:
    if rows==left:_go(invitations.entry)
    elif invitations.visible:_go(invitations.entry)
    elif audio_panel.visible:_go(audio_panel.entry)
    elif people.visible:_go(people.entry)
    else:_go(routes.entry)
   elif j<rows.size():_go(rows[j][mini(col,rows[j].size()-1)])
   else:_go(back_button)
   return
 if thread.visible:_focus_contact()
 else:_go(enter)

# Disabled search results, crew diagrams and explanatory notes can extend
# beyond the last button. Finish scrolling before leaving that panel.
func _scroll_edge(index:int,count:int,step:int)->bool:
 if (step>0 and index<count-1) or (step<0 and index>0):return false
 var panel:ScrollContainer
 if invitations.visible:panel=invitations.scroll
 elif people.visible:panel=people.results
 elif audio_panel.visible:panel=audio_panel.scroll
 else:return false
 if not panel.is_visible_in_tree():return false
 var original:=panel.scroll_vertical
 panel.scroll_vertical+=step*120
 return original!=panel.scroll_vertical

func _cycle(reverse:bool):
 var order:=_header()
 if routes.visible:
  order.append_array(routes.tabs)
  order.append_array(routes.list.get_children())
  if _available(routes.plot):order.append(routes.plot)
 else:
  for row in _left()+_right():order.append_array(row)
 var current:=order.find(get_viewport().gui_get_focus_owner())
 _go(order[posmod(current+(-1 if reverse else 1),order.size())])

func _accept(item:Control):
 if not _available(item):
  if routes.visible:_go(routes.tabs[routes.category])
  elif thread.visible:_focus_contact()
  else:_go(enter)
 elif item==field:
  message_scroll.hide();keys.show_keys()
 elif item==people.input:
  if people.input.editable:people.show_keys()
 elif item is Button:item.pressed.emit()
 elif item is HSlider and item in audio_panel.levels.values():item.value=100
 elif feed.is_ancestor_of(item):_go(field)

# menu_pad has already mapped the two face buttons to ui_accept / ui_cancel.
# Mouse and touch (including the common pointer) use native Control dispatch.
func _input(e:InputEvent):
 if not visible or ship.suspended_for_focus:return
 if e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag:return
 if e is InputEventJoypadMotion:
  if e.axis==JOY_AXIS_RIGHT_Y and absf(e.axis_value)>.3 and not (keys.visible or people.keyboard.visible):
   var scroll:ScrollContainer=routes.scroll if routes.visible else audio_panel.scroll if audio_panel.visible else invitations.scroll if invitations.visible else people.results if people.visible else message_scroll
   if scroll.is_visible_in_tree():scroll.scroll_vertical+=int(e.axis_value*29)
   get_viewport().set_input_as_handled()
  return
 if not (e is InputEventKey or e is InputEventJoypadButton or e is InputEventAction) or not e.is_pressed():return
 var item:=get_viewport().gui_get_focus_owner()
 var editing:bool=e is InputEventKey and item is LineEdit
 var shortcut:bool=e is InputEventKey and e.keycode==KEY_F4 and not e.alt_pressed and not e.echo
 var search:bool=e is InputEventKey and e.ctrl_pressed and e.keycode==KEY_F and not e.echo
 if e.is_action_pressed("ui_cancel") or e.is_action_pressed("cancel_ship") or shortcut or (not editing and e.is_action_pressed("pause_ship")):
  _back()
 elif keys.visible or people.keyboard.visible:
  var keyboard=keys if keys.visible else people.keyboard
  keyboard.handle(e)
 elif search and thread.visible:people.toggle()
 elif e is InputEventKey and e.keycode==KEY_TAB and not e.ctrl_pressed:_cycle(e.shift_pressed)
 elif editing and not (e.is_action_pressed("ui_up",true) or e.is_action_pressed("ui_down",true)):
  return
 elif e is InputEventJoypadButton and e.button_index==JOY_BUTTON_X and thread.visible and not people.visible:people.toggle()
 elif e is InputEventJoypadButton and e.button_index==JOY_BUTTON_Y and link.voice:link.toggle_mic()
 elif e.is_action_pressed("next_item") or e.is_action_pressed("previous_item"):
  var step:=1 if e.is_action_pressed("next_item") else -1
  if routes.visible:routes.filter(posmod(routes.category+step,routes.tabs.size()))
  elif invitations.visible:invitations.page(posmod(invitations.section+step,invitations.tabs.size()))
  else:
   var head:=_header()
   var current:=head.find(item)
   _go(head[posmod(current+step,head.size())] if current>=0 else (head.front() if step>0 else head.back()))
 elif e.is_action_pressed("ui_up",true):_move(0,-1)
 elif e.is_action_pressed("ui_down",true):_move(0,1)
 elif e.is_action_pressed("ui_left",true):_move(-1,0)
 elif e.is_action_pressed("ui_right",true):_move(1,0)
 elif e.is_action_pressed("ui_accept"):_accept(item)
 elif e.is_action("ui_accept") or e.is_action("ui_cancel"):pass
 else:return
 get_viewport().set_input_as_handled()
 _hints()
