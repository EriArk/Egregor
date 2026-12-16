# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Directly addressed game invitations. Never interpret private chat as an invitation.
const Deck=preload("res://addons/avatar/deck_ui.gd")
const Session=preload("res://addons/avatar/world_session.gd")
const KINDS=["party","crew","world"]
const TITLES=["Party","Crew","World"]
const ICONS=["user","ship","chart"]
const ERRORS={
 "invite_expired":"Invitation expired or already used.","leader_only":"Only the leader can invite.",
 "wrong_pilot":"Link the same Fluxer account as your pilot.","world_changed":"Host left or changed. Ask for a new invitation.",
 "captain_away":"Waiting for the captain.","world_full":"That world is full.","invite_pending":"Invitation already pending.",
 "invite_limit":"Wait for pending invitations to expire.","group_full":"All four seats are taken.",
 "already_here":"Already in the same world.","already_member":"Already a member of a group of this kind.",
 "world_unavailable":"Enter a shared world first.","friends_only":"All members must be mutual friends.",
 "invite_unavailable":"That friend needs an Egregore pilot first."}
var directory:=preload("res://addons/avatar/comms/field_directory.gd").new()
var desk
var ship
var entry:=Button.new()
var tabs:Array=[]
var rows:=VBoxContainer.new()
var scroll:=ScrollContainer.new()
var section:=0
var confirm:=""
var latest:=""
var signature:=[]
var queued:={}
var accepting_crew:=false
var previous_count:=0
var refresh_at:=0
var tune:=Button.new()
var hang:=Button.new()
var markers:={}
var confirmed_team:={}

func setup(parent):
 desk=parent;ship=desk.ship
 size=Vector2(569,346);position=Vector2(349,101);hide()
 directory.updated.connect(_roster);directory.result.connect(_result)
 ship.region_session.link.invitation_result.connect(_joined)
 add_child(directory)
 desk._button(entry,desk.face,308,46,166,"Invites","ticket",toggle)
 for i in 3:
  var b=Button.new();tabs.append(b)
  desk._button(b,self,i*191,0,183,TITLES[i],ICONS[i],page.bind(i))
 desk._button(tune,self,0,52,567,"Voice","radio",_tune)
 desk._button(hang,self,409,52,158,"Leave voice","exit",desk.link.hang_up)
 Deck.button(hang,"exit",Deck.ROSE)
 tune.hide();hang.hide()
 desk._pos(scroll,self,0,53,568,288);scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 scroll.follow_focus=true;scroll.add_child(rows);rows.size_flags_horizontal=SIZE_EXPAND_FILL
 rows.add_theme_constant_override("separation",7)
 sync()

func sync():
 var online=desk.link.state=="linked"
 entry.visible=online
 if not online:
  if visible:hide()
  if directory.player:directory.clear()
  previous_count=0;queued={};latest="";signature=[];confirm=""
  return
 if ship.avatar_client.dispatch_player and desk.link.account:
  directory.bind(desk.link.account,ship.avatar_client.dispatch_player,ship.avatar_client.endpoint_override)
 if visible:
  desk.devices.hide();desk.face.empty_text="";desk.face.queue_redraw()
 _fresh()

func _roster():
 var radio=desk.link.radio
 radio.update(directory.roster,directory.snapshot_at)
 if confirm=="radio" and confirmed_team!=radio.teams.get(KINDS[section],{}):confirm=""
 _fresh()

func _fresh():
 var radio=desk.link.radio
 desk.radio_button.visible=desk.link.state=="linked" and not radio.teams.is_empty()
 desk.account.position.x=516;desk.account.size.x=121
 desk.account.visible=not desk.radio_button.visible
 directory.watching=visible or not radio.active.is_empty()
 var count=0
 var first=""
 for row in directory.tickets:
  if not row.sent and desk.link.address_book.has(row.peer):
   count+=1
   if not first:first=row.kind
 if count>previous_count:
  if not visible and first:section=KINDS.find(first)
  desk._incoming("Invitation  •  "+str(count),false)
 previous_count=count
 entry.text="Chats" if visible else ("Invites  "+str(count) if count else "Invites")
 ship.crew.set_roster(directory.roster)
 if visible:redraw()

func _result(action:String,reason:String):
 if action=="accept" and accepting_crew:
  accepting_crew=false
  if not reason and ship.crew.group and not ship.crew.captain:
   board();return
 if reason:
  latest=ERRORS.get(reason,"Invitations unavailable. Refresh to retry.")
 elif action!="list":
  latest={"invite":"Invitation sent  •  valid for 15 minutes","accept":"Joined","decline":"Declined","leave":"Left group","cancel":"Invitation withdrawn"}.get(action,"")
 elif latest.begins_with("Invitations unavailable"):latest=""
 if visible:redraw()

func board():
 var bridge=ship.crew.bridge
 if bridge.guest or bridge.waiting:
  bridge.return_home("Back on your ship")
 else:
  var reason=bridge.request_board()
  if reason:latest=reason;redraw();return
  ship.notify("Boarding when the captain connects…")
 desk.in_menu=false;desk.close()

func open_for_friend():
 if not desk.link.address_book.has(desk.link.target):return
 section=0
 if not visible:toggle()
 else:page(0)

func toggle():
 if visible:
  hide();confirm="";directory.watching=not desk.link.radio.active.is_empty()
  if desk.link.radio.pending:desk.link.radio.cancel()
  desk._update();desk._focus_contact();return
 desk.audio_panel.dismiss();desk.people.dismiss();desk.message_scroll.show();desk.keys.hide();show();desk.devices.hide()
 desk.face.empty_text="";desk.face.queue_redraw()
 directory.watching=true;entry.text="Chats"
 page(section);directory.refresh()

func page(i:int):
 section=i;signature=[];confirm="";latest="";scroll.scroll_vertical=0
 desk.link.radio.notice=""
 redraw();tabs[i].grab_focus()

func action(text:String,icon:String,callback:Callable,tint:=Deck.AQUA)->Button:
 var b=Button.new();b.text=text;b.alignment=HORIZONTAL_ALIGNMENT_LEFT
 b.clip_text=true;b.custom_minimum_size.y=43;b.add_theme_font_size_override("font_size",18)
 Deck.button(b,icon,tint);b.pressed.connect(callback)
 rows.add_child(b);return b

func note(text:String,tint:=Deck.MUTED):
 var label=Label.new();label.text=text;label.add_theme_font_size_override("font_size",17)
 label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;label.add_theme_color_override("font_color",tint)
 rows.add_child(label)

func focus_radio():
 if tune.visible and not tune.disabled:tune.grab_focus()

func _tune():
 var kind=KINDS[section]
 var radio=desk.link.radio
 if radio.active==kind:
  desk.link.toggle_mic();return
 if not radio.fresh():directory.refresh();return
 var team=radio.teams.get(kind,{})
 if not team or radio.pending:return
 var create=not radio.room_for(kind,radio.rooms)
 if create and team.owner!=desk.link.account:return
 if create and (confirm!="radio" or confirmed_team!=team):
  confirm="radio";confirmed_team=team.duplicate(true);redraw();return
 confirm="";latest="";radio.join(kind,create)

func _controls(kind:String):
 var link=desk.link
 var radio=link.radio
 var team=radio.teams.get(kind,{})
 var here=radio.active==kind
 tune.visible=not team.is_empty();hang.visible=here
 scroll.position.y=103 if team else 53
 scroll.size.y=238 if team else 288
 if not team:return
 var title=kind.capitalize()+" voice"
 tune.size.x=401 if here else 567
 tune.disabled=not link.online or not radio.fresh() or not radio.pending.is_empty()
 var icon="radio"
 if here:
  icon="mic_off" if link.muted else "mic"
  tune.disabled=link.audio_state!="Connected"
  tune.text=("%s   ·   %s"%[title,desk._voice_state()]) if tune.disabled else "%s   ·   %d in call   ·   %s"%[kind.capitalize(),link.listeners,"Unmute" if link.muted else "Mute"]
  if link.prefs.push and not tune.disabled:
   tune.text=title+"   ·   Hold "+desk.talk_hint()+" to talk";tune.disabled=true
 elif radio.pending:tune.text="Checking "+radio.pending+" voice…"
 elif not link.online:tune.text="Reconnecting to Fluxer…"
 elif not radio.fresh():tune.text="Waiting for team roster…"
 elif radio.room_for(kind,radio.rooms):
  tune.text=("Switch to " if link.voice else "Join ")+title+"   ·   Mic off"
 elif team.owner!=link.account:
  tune.text=title+"   ·   Waiting for "+("captain" if kind=="crew" else "leader")
  tune.disabled=true
 else:tune.text=("Confirm setup   ·   " if confirm=="radio" else "Set up ")+title
 Deck.mark(tune,icon,Deck.GOLD if here and link.muted else Deck.AQUA,21,10)
 Deck.selection(tune,here,Deck.AQUA)
 if confirm=="radio":
  desk.info.text="Create a Fluxer group for this roster and "+("switch calls muted" if link.voice else "join muted")+"?"
 elif radio.notice:desk.info.text=radio.notice
 elif link.detail and (here or not latest):desk.info.text=link.detail
 elif here:desk.info.text="Voice stays on when you close Field link.   ·   "+("Mic off" if link.muted else "Mic live")

func mark_speakers():
 if not visible:return
 var live=desk.link.radio.active==KINDS[section]
 for id in markers:
  var row=markers[id]
  var talking=live and id in desk.link.speakers
  var present=live and id in desk.link.present
  Deck.mark(row,"speaking" if talking else "radio" if present else "user",Deck.GOLD if talking else Deck.AQUA if present else Deck.MUTED,19,2)
  row.add_theme_color_override("font_color",Deck.GOLD if talking else Deck.AQUA if present else Deck.INK)

func redraw():
 var kind=KINDS[section]
 var friend=desk.link.address_book.get(desk.link.target,{})
 var active=ship.region_session.link
 var world_ok=active.admitted and not active.releasing and not active.instance.is_empty()
 var snapshot=[section,desk.link.target,directory.roster,directory.tickets,confirm,world_ok,active.world,ship.crew.roles.duplicate(),ship.crew.bridge.guest,ship.crew.bridge.waiting]
 desk.info.text=latest if latest else "Choose a friend on the left to invite them."
 if section==1 and ship.crew.group and not latest:
  var hint="Centre helm" if ship.crew.captain else ("Take a seat or use Stations" if ship.crew.bridge.guest else "Board from your parked ship")
  desk.info.text=ship.crew.net.status+"    /    "+hint
 if confirm:desk.info.text="Choose the highlighted action again to confirm."
 _controls(kind)
 if signature==snapshot:return
 signature=snapshot
 for i in tabs.size():Deck.selection(tabs[i],section==i,Deck.AQUA)
 var focus=get_viewport().gui_get_focus_owner()
 var restore=rows.get_children().find(focus)
 markers.clear();desk._empty(rows)
 var members=[]
 var leader=false
 for row in directory.roster:
  if row.kind==kind:
   members.append(row)
   if row.me:leader=row.captain
 if not members:note(["Keep your group across regions. Each pilot keeps their ship.","Serve on one ship. Take a station to share duties.","Join this exact instance. Your party and crew stay as they are."][section])
 if kind=="crew" and members and not leader:
  var b=ship.crew.bridge
  action("Return to my ship" if b.guest else ("Cancel boarding" if b.waiting else "Board captain’s ship"),"ship",board,Deck.GOLD)
 var has_offer=false
 for row in directory.tickets:
  if row.kind!=kind or not desk.link.address_book.has(row.peer):continue
  var who=desk.link.address_book[row.peer].name
  if row.sent:
   action("Withdraw   ·   "+who,"clear",send.bind("cancel",row),Deck.ROSE)
   if row.peer==desk.link.target:has_offer=true
  else:
   var place="   ·   "+ship.flight.Regions.NAMES[int(row.world.get_slice(".",1))] if kind=="world" else ""
   action(("Join and board   ·   " if kind=="crew" else "Join   ·   ")+who+place,"next",send.bind("accept",row),Deck.GOLD)
   action("Decline   ·   "+who,"clear",send.bind("decline",row),Deck.ROSE)
 if friend and not has_offer and (not members or leader) and members.size()<4 and not members.any(func(m):return m.get("peer")==desk.link.target):
  var name=friend.name
  if kind=="world" and not world_ok:note("World   ·   "+active.status+"   ·   Check World in settings.",Deck.GOLD)
  else:action(("Confirm" if confirm==desk.link.target else "Invite "+name)+"   ·   "+TITLES[section],ICONS[section],send.bind("invite",{}))
 if members:
  note("%s   /   %d of 4"%[TITLES[section],members.size()],Deck.AQUA)
  for member in members:
   var post=("Captain" if kind=="crew" else "Leader") if member.captain else ("Shipmate" if kind=="crew" else "Pilot")
   note(member.name+("  (you)" if member.me else "")+"   ·   "+post,Deck.INK)
   if member.get("peer"):
    var label=rows.get_child(-1)
    markers[member.peer]=label
    var margin=StyleBoxEmpty.new();margin.content_margin_left=31;label.add_theme_stylebox_override("normal",margin)
  mark_speakers()
  if kind=="crew":note(ship.crew.outline(),Deck.GOLD)
  var caption="Disband" if leader else "Leave"
  action(("Confirm " if confirm=="leave" else "")+caption+" "+kind,"exit",send.bind("leave",{}),Deck.ROSE)
 if restore>=0 and visible:
  var next=rows.get_child(restore) if restore<rows.get_child_count() else null
  if next is Button:next.grab_focus()
  else:tabs[section].grab_focus()

func send(verb:String,row:Dictionary):
 var kind=KINDS[section]
 var session=ship.region_session.link
 if directory.busy:latest="Waiting for a reply…";redraw();return
 if verb in ["invite","leave"]:
  var id="leave" if verb=="leave" else desk.link.target
  if confirm!=id:confirm=id;redraw();return
 confirm=""
 if verb=="accept" and kind=="world":
  join_world(row);return
 var msg={"action":verb,"kind":kind}
 if verb=="invite":
  if not desk.link.address_book.has(desk.link.target):return
  msg.friend=desk.link.target
 elif row:msg.ticket=row.ticket
 accepting_crew=kind=="crew" and verb=="accept"
 latest="Sending…"
 var actual=kind=="world" and verb=="invite"
 if not directory.send(msg,session.world if actual else "egregore.0",session.visit if actual else ""):latest="Sign in to the OctoFox service."
 redraw()

func join_world(row:Dictionary):
 if ship.crew.bridge.guest:latest="Return to your ship before joining a different world.";redraw();return
 var session=ship.region_session.link
 if ship.region_session.mode.to_lower()!=row.visibility:
  latest="Set World to "+row.visibility.capitalize()+" before joining.";redraw();return
 if session.world!=row.world:
  var sector=int(row.world.get_slice(".",1))
  var id=ship.flight.Regions.GATE_CONTACT[sector]
  if ship.flight.avionics.navigate_to(id):
   queued=row;latest="Route plotted. Join automatically on arrival in "+ship.flight.Regions.NAMES[sector]+"."
  else:latest="This region cannot be reached right now."
 elif session.request_seat(row.ticket,row.world,row.visibility):latest="Joining world…"
 else:latest="Wait until your shared world is connected."
 redraw()

func _joined(reason:String):
 latest=ERRORS.get(reason,"Could not join the world.") if reason else "Joined the same world"
 if visible:redraw()
 else:ship.notify(latest)
 directory.refresh()

func _process(_dt):
 if visible and Time.get_ticks_msec()>=refresh_at:
  refresh_at=Time.get_ticks_msec()+500;redraw()
 if not queued:return
 if not directory.tickets.any(func(item):return item.ticket==queued.ticket):
  queued={};return
 var session=ship.region_session.link
 if session.world==queued.world and session.admitted and not session.releasing:
  var request=queued;queued={};join_world(request)
