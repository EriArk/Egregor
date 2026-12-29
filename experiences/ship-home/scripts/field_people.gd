# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## The right side of Online. Looking up a person never opens a DM or sends a request.
const Deck=preload("res://scripts/world_paper.gd")
const People=preload("res://addons/avatar/comms/fluxer_people.gd")
var desk
var book
var entry:=Button.new()
var input:=LineEdit.new()
var go:=Button.new()
var results:=ScrollContainer.new()
var column:=VBoxContainer.new()
var keyboard=preload("res://scripts/link_keys.gd").new()
var own:=Label.new()
var identity:=Label.new()
var empty:=Label.new()
var signature:=[]
var confirm:={}

func setup(parent):
 desk=parent;book=desk.link.people
 size=Vector2(569,346);position=Vector2(361,99);hide()
 desk._button(entry,desk.thread,180,99,143,"Find","search",toggle)
 desk._pos(input,self,0,0,431,41)
 input.placeholder_text=desk.t("Name, username#1234 or Fluxer ID")
 input.max_length=64;input.clear_button_enabled=true
 input.add_theme_font_size_override("font_size",17)
 input.text_changed.connect(_edit)
 input.text_submitted.connect(func(_text):search())
 desk._button(go,self,440,0,127,"Search","search",search)
 desk._pos(results,self,0,51,567,232)
 results.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 results.follow_focus=true;results.add_child(column)
 column.size_flags_horizontal=SIZE_EXPAND_FILL;column.add_theme_constant_override("separation",5)
 desk._label(empty,self,0,116,565,95,18,Deck.MUTED)
 empty.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 empty.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 desk._label(own,self,3,288,563,28,17,Deck.AQUA)
 desk._label(identity,self,3,315,563,27,16,Deck.MUTED)
 keyboard.field=input;add_child(keyboard);keyboard.position=Vector2(0,74)
 keyboard.finished.connect(func():finish_keys(true))
 sync()

func toggle():
 if visible:back();return
 if desk.link.state!="linked":return
 desk.audio_panel.dismiss()
 if desk.invitations.visible:desk.invitations.toggle()
 desk.keys.hide();desk.message_scroll.show();desk.confirming=""
 desk.devices.hide();show();desk._update()
 input.grab_focus()
 if desk.ship.prompts.gamepad and not book.pending:show_keys()

func dismiss():
 if not visible:return
 keyboard.hide();hide();input.clear();confirm={};signature=[]
 book.cancel_lookup();desk._empty(column)
 own.text="";identity.text=""
 entry.text=desk.t("Find");Deck.selection(entry,false)

func back():
 dismiss();desk._update();entry.grab_focus()

func _edit(_value:String):
 book.cancel_lookup();confirm={}
 results.scroll_vertical=0
 sync()

func show_keys():
 keyboard.show_keys();results.hide();empty.hide();desk._hints()

func finish_keys(submit:bool):
 keyboard.hide();results.show();input.grab_focus();desk._hints()
 if submit:search()
 else:sync()

func search():
 confirm={}
 var id=People.query(input.text)
 if desk.link.snowflake(id) and id!=desk.link.account and not book.contacts.has(id) and book.found.get("id")!=id:
  empty.hide()
  await book.lookup(id)
  if not visible or People.query(input.text)!=id:return
 sync()
 var first=column.get_child(0) if column.get_child_count() else null
 if first and not first.disabled:first.grab_focus()
 else:input.grab_focus()

func choose(row:Dictionary):
 if book.busy:return
 if row.kind==People.FRIEND:
  dismiss();desk._pick(row.id);return
 if row.kind==People.OUTGOING:return
 if confirm!=row:
  confirm=row.duplicate();sync();return
 confirm={};book.respond(row)

func sync():
 entry.text=desk.t("Back" if visible else "Find")
 if not visible and book.pending:entry.text+="  "+str(book.pending)
 Deck.selection(entry,visible)
 if not visible:return
 desk.devices.hide();desk.face.empty_text="";desk.face.queue_redraw()
 own.text=desk.t("My tag")+"    "+(book.own_tag if book.own_tag else desk.link.handle)
 identity.text=desk.t("My ID")+"     "+desk.link.account
 var q=People.query(input.text)
 go.disabled=book.busy or not book.looking.is_empty()
 input.editable=not book.busy
 if confirm:
  desk.info.text=desk.t("Accept request from %s?" if confirm.kind==People.INCOMING else "Send friend request to %s?")%(confirm.tag if confirm.tag else confirm.name)
 elif book.notice:desk.info.text=desk.t(book.notice)
 elif not desk.link.voice:desk.info.text=desk.t("Search friends and chats by name. For someone new, use a full tag or ID.")
 if keyboard.visible:return
 results.show()
 var rows=book.matches(q)
 empty.visible=rows.is_empty()
 empty.text="No matches. Try a full tag or Fluxer ID."
 if not q:empty.text="Find someone by their Fluxer tag or ID."
 elif q in [book.own_tag.to_lower(),desk.link.account]:empty.text="This is your own account."
 elif book.looking:empty.text="Searching Fluxer…"
 elif desk.link.snowflake(q):empty.text=book.notice if book.notice else "Press Search to look up this ID."
 empty.text=desk.t(empty.text)
 var next=[rows,confirm,book.busy]
 if signature==next:return
 signature=next.duplicate(true)
 var focus=get_viewport().gui_get_focus_owner()
 var key=focus.get_meta("person","") if focus and focus.get_parent()==column else ""
 desk._empty(column)
 var restore:Button
 for row in rows:
  var b=Button.new()
  column.add_child(b)
  var id=row.id if row.id else row.tag
  b.set_meta("person",id)
  b.custom_minimum_size=Vector2(510,54)
  var action="Add friend" if row.id else "Request by tag"
  if row.kind==People.FRIEND:action="Chat"
  elif row.kind==People.INCOMING:action="Accept"
  elif row.kind==People.OUTGOING:action="Sent"
  if confirm==row:action="Confirm"
  action=desk.t(action)
  var colour=Deck.GOLD if row.kind==People.INCOMING or confirm==row else Deck.AQUA
  b.disabled=book.busy or row.kind==People.OUTGOING
  Deck.button(b,"chat" if row.kind==People.FRIEND else "user",colour,10)
  var details=row.tag if row.tag else "ID  "+row.id
  if not row.id:details=desk.t("Exact tag  ·  Unverified")
  elif q==row.id:details="ID  "+row.id
  elif row.kind==People.INCOMING:details=desk.t("Friend request")+"  ·  "+details
  elif row.kind==People.OUTGOING:details=desk.t("Request sent")+"  ·  "+details
  b.accessibility_name=row.name+"  ·  "+details+"  ·  "+action
  for item in [[row.name,42,2,340,27,18,Deck.INK],[details,42,27,340,23,15,Deck.MUTED],[action,384,3,150,48,17,colour]]:
   var l=Label.new();desk._label(l,b,item[1],item[2],item[3],item[4],item[5],item[6])
   l.text=item[0];l.mouse_filter=Control.MOUSE_FILTER_IGNORE
   if item[1]==384:l.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
  b.pressed.connect(choose.bind(row))
  if id==key:restore=b
 if key:
  if restore and not restore.disabled:restore.grab_focus()
  else:input.grab_focus()

func handle(e:InputEvent)->bool:
 if keyboard.visible:
  if e.is_action_pressed("ui_cancel") or e.is_action_pressed("cancel_ship"):finish_keys(false)
  elif e is InputEventJoypadButton or e is InputEventJoypadMotion or e is InputEventKey:keyboard.handle(e)
  else:return false
 elif e.is_action_pressed("ui_cancel") or e.is_action_pressed("cancel_ship"):
  if confirm:confirm={};sync()
  else:back()
 elif input.has_focus() and e is InputEventJoypadButton and e.is_action_pressed("ui_accept"):show_keys()
 elif e is InputEventJoypadMotion and e.axis==JOY_AXIS_RIGHT_Y:results.scroll_vertical+=int(e.axis_value*29)
 else:return false
 return true
