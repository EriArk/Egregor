# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Directly addressed game invitations. Never interpret private chat as an invitation.
const Deck=preload("res://scripts/world_paper.gd")
const Session=preload("res://addons/avatar/world_session.gd")
const Team=preload("link_team.gd")
const Language=preload("game_language.gd")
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
var leaving_group:=[]
var party_id:=""
var party_leader:=""
var policies:Array[Button]=[]

func setup(parent):
 desk=parent;ship=desk.ship
 size=Vector2(569,346);position=Vector2(361,99);hide()
 directory.updated.connect(_roster);directory.result.connect(_result)
 ship.region_session.link.invitation_result.connect(_joined)
 ship.crew.net.unavailable.connect(_crew_lost)
 add_child(directory)
 desk._button(entry,desk.face,222,21,175,"Invites","ticket",toggle)
 for i in 3:
  var b=Button.new();tabs.append(b)
  var rect:=Deck.tab_area(Vector2.ZERO,565.,3,i)
  desk._button(b,self,roundi(rect.position.x),0,roundi(rect.size.x),TITLES[i],ICONS[i],page.bind(i))
  b.size=rect.size
 desk._button(tune,self,0,52,567,"Voice","radio",_tune)
 desk._button(hang,self,409,52,158,"Leave voice","exit",desk.link.hang_up)
 Deck.button(hang,"exit",Deck.ROSE)
 tune.hide();hang.hide()
 for i in Session.MODES.size():
  var policy=Button.new()
  desk._button(policy,self,i*191,52,183,Session.MODES[i],["globe","friends","user"][i],_choose.bind(Session.MODES[i]))
  policy.hide();policies.append(policy)
 desk._pos(scroll,self,0,53,568,288);scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 scroll.follow_focus=true;scroll.add_child(rows);rows.size_flags_horizontal=SIZE_EXPAND_FILL
 rows.add_theme_constant_override("separation",7)
 sync()

func sync():
 var online=desk.link.state=="linked"
 entry.visible=online
 if not online:
  desk.radio_button.hide()
  if visible:hide()
  if directory.player:directory.clear()
  previous_count=0;queued={};latest="";signature=[];confirm=""
  return
 if ship.avatar_client.dispatch_player and desk.link.account:
  directory.bind(desk.link.account,ship.avatar_client.dispatch_player,ship.avatar_client.endpoint_override)
 if visible:
  desk.devices.hide();desk.face.empty_text="";desk.face.queue_redraw()
 _fresh()

func _crew_lost(reason:String):
 ship.crew.bridge.cancel_on_loss()
 if reason in ["crew_only","captain_away"]:directory.refresh()

func _roster():
 if confirm=="leave" and leaving_group!=directory.roster.filter(func(row):return row.kind==KINDS[section]):confirm=""
 var leaders=directory.roster.filter(func(row):return row.kind=="party" and row.captain)
 var team=str(leaders[0].get("team_id","")) if leaders else ""
 var leader=str(leaders[0].group_id) if leaders else ""
 if team and party_id==team and party_leader!=leader:
  ship.notify(desk.t("You are the new party leader") if leaders[0].me else desk.t("Party leader")+"  ·  "+str(leaders[0].name).left(32))
 party_id=team;party_leader=leader
 var radio=desk.link.radio
 radio.update(directory.roster,directory.snapshot_at)
 if confirm.begins_with("world:") and not directory.tickets.any(func(item):return "world:"+item.ticket==confirm):
  confirm="";latest="World invitation no longer active."
 if confirm=="radio" and confirmed_team!=radio.teams.get(KINDS[section],{}):confirm=""
 _fresh()

func _fresh():
 var radio=desk.link.radio
 desk.radio_button.visible=desk.link.state=="linked" and (desk.link.voice or not radio.teams.is_empty()) and not desk.routes.visible
 desk.account.position.x=549;desk.account.size.x=110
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
  desk._incoming(desk.t("Invites")+"  ·  "+str(count),false)
 previous_count=count
 entry.text=desk.t("Chats" if visible else "Invites")
 if count and not visible:entry.text+="  "+str(count)
 Deck.selection(entry,visible)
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
 latest=""
 if bridge.guest or bridge.waiting:
  bridge.return_home(desk.t("Back on your ship"))
 else:
  var reason=bridge.request_board()
  if reason:
   if visible:
    # The standing notice follows the captain's next checkpoint.
    if not bridge.unavailable():latest=reason
    redraw()
   else:ship.notify(reason)
   return
  ship.notify(desk.t("Boarding when the captain connects…"))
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
  var prior=desk.invite_return
  desk.invite_return=null
  desk._update()
  if desk._available(prior):desk._go(prior)
  elif desk._available(entry):desk._go(entry)
  return
 desk.confirming="";desk.audio_panel.dismiss();desk.people.dismiss();desk.message_scroll.show();desk.keys.hide();show();desk.devices.hide()
 desk.face.empty_text="";desk.face.queue_redraw()
 directory.watching=true;entry.text=desk.t("Chats");Deck.selection(entry,true);desk._hints()
 page(section);directory.refresh()

func page(i:int):
 section=i;signature=[];confirm="";latest="";scroll.scroll_vertical=0
 desk.link.radio.notice=""
 redraw();tabs[i].grab_focus()

func action(text:String,icon:String,callback:Callable,tint:=Deck.AQUA)->Button:
 var b=Button.new();b.text=desk.t(text);b.alignment=HORIZONTAL_ALIGNMENT_LEFT
 b.clip_text=true;b.custom_minimum_size.y=43;b.add_theme_font_size_override("font_size",18)
 Deck.button(b,icon,tint);b.pressed.connect(callback)
 b.set_meta("field_action",text);rows.add_child(b);return b

func note(text:String,tint:=Deck.MUTED):
 var label=Label.new();label.text=desk.t(text);label.add_theme_font_size_override("font_size",17)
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

func _policy()->String:
 return ship.preferences.values.get("World","Public")

func _save_policy(value:String)->bool:
 var next=ship.preferences.values.duplicate()
 next.World=value
 if ship.preferences.save(next)!=OK:
  latest="Could not save World. Your access is unchanged."
  return false
 queued={};latest=""
 return true

func _choose(value:String):
 latest=""
 if value==_policy():confirm=""
 elif value=="Public" and confirm!="public":confirm="public"
 else:
  confirm=""
  _save_policy(value)
 redraw()

func _world_note()->String:
 if ship.crew.bridge.guest:return desk.t("Return to your ship before joining another world.")
 if _policy()=="Solo":return desk.t("Solo   ·   Choose Friends or Public to share your region.")
 var reason:String=ship.region_session.friends_wait if _policy()=="Friends" else ""
 if reason:return desk.t("Friends")+"   ·   "+desk.t(reason)+"   ·   "+desk.t("Playing solo for now")
 var session=ship.region_session.link
 if session.releasing or session.visibility!=_policy().to_lower():return desk.t("Connecting…")
 if not session.instance:return desk.t(session.status)
 return desk.t("%s   ·   %d of 4 pilots")%[ship.flight.Regions.NAMES[ship.region_session.sector],session.members.size()]

func _controls(kind:String):
 var link=desk.link
 var radio=link.radio
 var team=radio.teams.get(kind,{})
 var here=radio.active==kind
 tune.visible=not team.is_empty();hang.visible=here
 var world=kind=="world"
 for i in policies.size():
  var button=policies[i]
  button.visible=world
  if world:
   button.text=desk.t("Confirm Public" if i==0 and confirm=="public" else Session.MODES[i])
   Deck.selection(button,_policy()==Session.MODES[i],Deck.AQUA)
 scroll.position.y=103 if team or world else 53
 scroll.size.y=238 if team or world else 288
 if not team:return
 var title:String=desk.t("Party voice" if kind=="party" else "Crew voice")
 tune.size.x=401 if here else 567
 tune.disabled=not link.online or not radio.fresh() or not radio.pending.is_empty()
 var icon="radio"
 if here:
  icon="mic_off" if link.muted else "mic"
  tune.disabled=not link.can_speak()
  tune.text=("%s   ·   %s"%[title,desk._voice_state()]) if tune.disabled else desk.t("%s   ·   %d in call   ·   %s")%[desk.t(kind.capitalize()),link.listeners,desk.t("Unmute" if link.muted else "Mute")]
  if link.prefs.push and not tune.disabled:
   tune.text=title+"   ·   "+desk.t("Hold %s to talk")%desk.talk_hint();tune.disabled=true
 elif radio.pending:tune.text=desk.t("Checking voice…")
 elif not link.online:tune.text=desk.t("Reconnecting to Fluxer…")
 elif not radio.fresh():tune.text=desk.t("Waiting for team roster…")
 elif radio.room_for(kind,radio.rooms):
  tune.text=desk.t("Switch to %s · Mic off" if link.voice else "Join %s · Mic off")%title
 elif team.owner!=link.account:
  tune.text=title+"   ·   "+desk.t("Waiting for captain" if kind=="crew" else "Waiting for leader")
  tune.disabled=true
 else:tune.text=desk.t("Confirm setup · %s" if confirm=="radio" else "Set up %s")%title
 Deck.mark(tune,icon,Deck.GOLD if here and link.muted else Deck.AQUA,21,10)
 Deck.selection(tune,here,Deck.AQUA)
 if confirm=="radio":
  desk.info.text=desk.t("Create a Fluxer group for the team and switch calls with your mic off?" if link.voice else "Create a Fluxer group for the team and join the call with your mic off?")
 elif radio.pending:desk.info.text=desk.t("Checking voice…")
 elif radio.notice:desk.info.text=radio.notice
 elif link.detail and (here or not latest):desk.info.text=link.detail
 elif here:desk.info.text=desk.t("Closing Online won’t end the call.")+"  ·  "+desk.t("Mic off" if link.muted else "Mic live")

func mark_speakers():
 if not visible:return
 var live=desk.link.radio.active==KINDS[section]
 for id in markers:
  var row=markers[id]
  var silent=live and id!=desk.link.account and desk.link.prefs.gain(id)==0
  var talking=live and not silent and id in desk.link.speakers
  var present=live and id in desk.link.present
  var icon="listen_off" if silent else "speaking" if talking else "radio" if present else "user"
  Deck.mark(row,icon,Deck.GOLD if talking or silent else Deck.AQUA if present else Deck.MUTED,19,5)
  row.add_theme_color_override("font_color",Deck.GOLD if talking else Deck.AQUA if present else Deck.INK)

func redraw():
 var kind=KINDS[section]
 var friend=desk.link.address_book.get(desk.link.target,{})
 var active=ship.region_session.link
 var world_ok=active.admitted and not active.releasing and not active.instance.is_empty() and active.visibility==_policy().to_lower() and not ship.region_session.friends_wait
 var place_status=_world_note() if kind=="world" else ""
 var peers=directory.tickets.map(func(row):return desk.link.address_book.get(row.peer,{}).get("name",""))
 var snapshot=[section,desk.link.target,friend.get("name",""),peers,directory.roster,directory.tickets,confirm,world_ok,place_status,_policy(),active.world,active.members.duplicate(),ship.crew.net.members.duplicate(),ship.crew.roles.duplicate(),ship.crew.bridge.guest,ship.crew.bridge.waiting]
 var bridge=ship.crew.bridge
 var closed=kind=="crew" and bridge.unavailable()
 snapshot.append(closed)
 snapshot.append(ship.outside)
 var shore=ship.region_session.shore
 var stops:Array=shore.campus.options(shore,kind)
 snapshot.append(stops)
 desk.info.text=latest if latest else "Choose a friend on the left to invite them."
 if closed and ship.crew.group and not latest:desk.info.text=desk.t(ship.crew.net.status)
 elif section==1 and ship.crew.group and not latest:
  var hint="Centre helm" if ship.crew.captain else ("Take a seat or use Stations" if ship.crew.bridge.guest else "Board from your parked ship")
  if ship.crew.bridge.waiting:hint="Boarding when the link is ready…"
  desk.info.text=desk.t(ship.crew.net.status)+"    /    "+desk.t(hint)
 if kind=="world" and not latest:desk.info.text=place_status
 if confirm=="public":desk.info.text="Open your region to everyone? Select Confirm Public."
 elif confirm.begins_with("world:"):desk.info.text=latest
 elif confirm:desk.info.text="Choose the highlighted action again to confirm."
 _controls(kind)
 desk.info.text=desk.t(desk.info.text)
 if signature==snapshot:return
 signature=snapshot
 for i in tabs.size():
  Deck.tab_button(tabs[i],section==i,ICONS[i])
  desk._fit(tabs[i])
 var focus=get_viewport().gui_get_focus_owner()
 var restore=focus.get_meta("field_action","") if focus and rows.is_ancestor_of(focus) else ""
 markers.clear();desk._empty(rows)
 var members=[]
 var leader=false
 for row in directory.roster:
  if row.kind==kind:
   members.append(row)
   if row.me:leader=row.captain
 if kind=="world":
  _world_card(active,world_ok)
  if _policy()=="Friends":
   note("Everyone in the region must be friends on Fluxer.")
   if OS.has_environment("EGREGORE_TITLE") and desk.link.address_book.size()>desk.link.access.LIMIT:
    note(desk.t("Only %d contacts can be synced at once.")%desk.link.access.LIMIT,Deck.GOLD)
  elif _policy()=="Public":note("Any pilot can drop by your region. You can invite a friend, too.")
 elif closed:
  note(bridge.access_notice(),Deck.GOLD)
 elif not members:
  if kind=="crew":_crew_card()
  else:_seats([],false)
  note(["Fly from region to region together, each in your own ship.","Invite friends aboard to navigate and manage power. The fourth seat is for the fighter pilot."][section])
 if kind=="crew" and members and not leader and (not closed or bridge.guest or bridge.waiting):
  action("Return to my ship" if bridge.guest else ("Cancel boarding" if bridge.waiting else "Board captain’s ship"),"ship",board,Deck.GOLD)
 shore.campus.buttons(self,kind,stops)
 var has_offer=false
 for row in directory.tickets:
  if row.kind!=kind or not desk.link.address_book.has(row.peer):continue
  var who=desk.link.address_book[row.peer].name
  if row.peer==desk.link.target:has_offer=true
  if row.sent:
   action(desk.t("Withdraw")+"   ·   "+who,"clear",send.bind("cancel",row),Deck.ROSE).set_meta("field_action","cancel"+row.ticket)
  else:
   var place:String="   ·   "+ship.flight.Regions.NAMES[int(row.world.get_slice(".",1))] if kind=="world" else ""
   var boarding=kind=="crew" and not ship.outside
   var caption=Language.t("Join & request boarding","crew-access") if boarding else "Join"
   if kind=="world":
    place+="   ·   "+desk.t(row.visibility.capitalize())
    if confirm=="world:"+row.ticket:caption="Confirm"
   var ticket:=HBoxContainer.new()
   ticket.add_theme_constant_override("separation",7);rows.add_child(ticket)
   var sender:=Label.new();ticket.add_child(sender)
   sender.size_flags_horizontal=SIZE_EXPAND_FILL;sender.clip_text=true;sender.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
   sender.text=who+("\n"+place.trim_prefix("   ·   ") if place else "")
   sender.tooltip_text=sender.text;sender.mouse_filter=MOUSE_FILTER_PASS
   sender.add_theme_color_override("font_color",Deck.INK);sender.add_theme_font_size_override("font_size",17)
   Deck.heading(sender,ICONS[section],Deck.HEAD,23)
   for accept in [true,false]:
    var op:="accept" if accept else "decline"
    var button:=Button.new()
    ticket.add_child(button);button.set_meta("field_action",op+row.ticket)
    button.text=desk.t(caption if accept else "Decline")
    button.custom_minimum_size=Vector2(257 if accept and boarding else 135,44)
    button.clip_text=true;button.add_theme_font_size_override("font_size",16)
    button.accessibility_name=button.text+"  "+who+place
    Deck.button(button,"next" if accept else "clear",Deck.GOLD if accept else Deck.ROSE,5)
    button.pressed.connect(send.bind(op,row))
 if friend and not has_offer and (not members or leader) and members.size()<4 and not members.any(func(m):return m.get("peer")==desk.link.target):
  var name=friend.name
  if kind!="world" or world_ok:action((desk.t("Confirm") if confirm==desk.link.target else desk.t("Invite %s")%name)+"   ·   "+desk.t(TITLES[section]),ICONS[section],send.bind("invite",{})).set_meta("field_action","invite"+desk.link.target)
 if members:
  if kind=="crew" and not closed:_crew_card()
  elif kind=="party" and not latest and not confirm and not desk.link.voice and not desk.link.radio.notice and not desk.link.detail:desk.info.text=desk.t("Party   ·   %d / 4 pilots   ·   Each pilot flies their own ship.")%members.size()
  _seats(members,kind=="crew")
  var caption:String=desk.t("Disband %s" if leader and members.size()==1 else "Leave %s")%desk.t(TITLES[section])
  action((desk.t("Confirm")+" · " if confirm=="leave" else "")+caption,"exit",send.bind("leave",{}),Deck.ROSE).set_meta("field_action","leave")
 if restore and visible:
  # A reordered or expired ticket must never move focus onto another pilot.
  for b in rows.find_children("*","Button",true,false):
   if b.get_meta("field_action","")==restore:
    b.grab_focus();return
  tabs[section].grab_focus()

# Display the same seats, coverage and live roster as the crew service.
# Keep the world-mode and seat IDs out of localized strings.
func _seats(roster:Array,crew:bool):
 Team.members(self,roster,crew)
 var line:=rows.get_child(-1)
 for i in line.get_child_count():
  var seat:=line.get_child(i) as Label
  if i>=roster.size():
   seat.text=desk.t("Open")
   seat.add_theme_color_override("font_color",Deck.MUTED)
   seat.add_theme_stylebox_override("normal",Deck.frame(Deck.PAPER,Deck.RULE,3,1,14))
   continue
  var person:Dictionary=roster[i]
  var tone:=Deck.GOLD if person.captain else Deck.HEAD
  var frame:=Deck.frame(Deck.SOFT if person.me else Deck.CREAM,Deck.RULE,6,1,14)
  frame.content_margin_left=30
  seat.add_theme_stylebox_override("normal",frame)
  seat.add_theme_color_override("font_color",Deck.DARK)
  Deck.mark(seat,"user",tone,19,5)
  if person.me:seat.text=desk.t("You")
  var role:String=("Captain" if crew else "Leader") if person.captain else ("Shipmate" if crew else "Pilot")
  seat.tooltip_text=person.name+"   ·   "+desk.t(role);seat.accessibility_name=seat.tooltip_text
 mark_speakers()

func _crew_card():
 var board:=Control.new()
 board.custom_minimum_size.y=115;board.mouse_filter=Control.MOUSE_FILTER_IGNORE
 rows.add_child(board)
 var crew=ship.crew
 var names:=PackedStringArray()
 var duties:Array=crew.duties(crew.roles)
 for i in 4:
  var name_text:String=crew.net.members.get(duties[i],"")
  if not name_text:name_text=desk.t("Waiting" if crew.group else ("You" if not i else "Pilot"))
  elif crew.net.visit==duties[i]:name_text=desk.t("You")
  if not crew.roles[i] and duties[i]:name_text+="  ·  "+desk.t("Cover")
  names.append(name_text)
 var hull:Texture2D
 if not crew.group or crew.captain:hull=Team.BISON if ship.store.model=="bison" else Team.HULL
 board.draw.connect(_crew_draw.bind(board,names,hull))

func _crew_draw(board:Control,names:PackedStringArray,hull:Texture2D):
 var centre:=board.size*.5
 Deck.card(board,Rect2(Vector2.ZERO,board.size),Deck.PAPER,17,false)
 for i in 4:
  var x:=8. if i%2==0 else board.size.x-188
  var y:=7. if i<2 else 61.
  var box:=Rect2(x,y,180,47)
  board.draw_line(box.get_center(),centre,Deck.SEA,1.5,true)
  Deck.card(board,box,Deck.CREAM,14,false)
  board.draw_circle(Vector2(x+22,y+23),17,Deck.LIGHTS[i],true,-1,true)
  Deck.Icons.draw(board,["ship","chart","tune","launch"][i],Vector2(x+22,y+23),23,Deck.HEAD)
  Deck.print_at(board,Vector2(x+44,y+18),desk.t(["Helm","Navigation","Engineering","Fighter"][i]),129,15,Deck.HEAD)
  Deck.print_at(board,Vector2(x+44,y+39),names[i],129,17,Deck.DARK)
 if hull:
  var dimensions:=hull.get_size()
  dimensions*=minf(139./dimensions.x,97./dimensions.y)
  board.draw_texture_rect(hull,Rect2(centre-dimensions*.5,dimensions),false)
 else:Deck.Icons.draw(board,"ship",centre,62,Deck.HEAD)

func _world_card(active,joined:bool):
 var world:=Control.new();world.custom_minimum_size.y=75
 rows.add_child(world)
 var title:String=ship.flight.Regions.NAMES[ship.region_session.sector]
 var names:Array=active.members.values() if joined else []
 var detail:String=desk.t("Local flight" if _policy()=="Solo" else "Waiting for a shared world")
 if joined:detail=desk.t("%d / 4 pilots")%names.size()
 world.draw.connect(func():
  Deck.card(world,Rect2(Vector2.ZERO,world.size),Deck.PAPER,16,false)
  var icon:=Vector2(39,37)
  world.draw_circle(icon,25,Deck.BLUE,true,-1,true)
  Deck.Icons.draw(world,"globe",icon,34,Deck.HEAD)
  Deck.print_at(world,Vector2(78,32),title,265,20,Deck.HEAD)
  Deck.print_at(world,Vector2(78,56),detail,265,17,Deck.DARK)
  for i in 4:
   var centre:=Vector2(world.size.x-174+i*46,37)
   world.draw_circle(centre,19,Deck.LIGHTS[i] if i<names.size() else Deck.CREAM,true,-1,true)
   if i<names.size():Deck.print_at(world,centre+Vector2(-14,6),str(names[i]).left(1).to_upper(),28,18,Deck.HEAD,HORIZONTAL_ALIGNMENT_CENTER)
   else:Deck.Icons.draw(world,"user",centre,18,Deck.MUTED))

func _current_offer(row:Dictionary)->bool:
 if not desk.link.address_book.has(row.peer):return false
 return directory.tickets.any(func(item):return not item.sent and item.kind=="world" and item.ticket==row.ticket and item.peer==row.peer and item.world==row.world and item.visibility==row.visibility)

func send(verb:String,row:Dictionary):
 var kind=KINDS[section]
 var session=ship.region_session.link
 if directory.busy:latest="Waiting for a reply…";redraw();return
 if verb in ["invite","leave"]:
  var id="leave" if verb=="leave" else desk.link.target
  if confirm!=id:
   if verb=="leave":leaving_group=directory.roster.filter(func(item):return item.kind==kind)
   confirm=id;redraw();return
 if verb=="accept" and kind=="world":
  if ship.crew.bridge.guest:latest="Return to your ship first.";redraw();return
  if row.visibility not in ["friends","public"] or not _current_offer(row):
   confirm="";latest="World invitation no longer active.";redraw();return
  if row.visibility!=_policy().to_lower():
   if confirm!="world:"+row.ticket:
    confirm="world:"+row.ticket
    latest="Switch to Public and join? Anyone can enter." if row.visibility=="public" else "Switch to Friends and join this region?"
    redraw();return
   confirm=""
   if not _save_policy(row.visibility.capitalize()):redraw();return
  confirm=""
  join_world(row);return
 confirm=""
 var msg={"action":verb,"kind":kind}
 if verb=="invite":
  if not desk.link.address_book.has(desk.link.target):return
  msg.friend=desk.link.target
 elif row:msg.ticket=row.ticket
 accepting_crew=kind=="crew" and verb=="accept" and not ship.outside
 latest="Sending…"
 var actual=kind=="world" and verb=="invite"
 if not directory.send(msg,session.world if actual else "egregore.0",session.visit if actual else ""):latest="Sign in to the OctoFox service."
 redraw()

func join_world(row:Dictionary):
 if ship.crew.bridge.guest:latest="Return to your ship before joining a different world.";redraw();return
 var session=ship.region_session.link
 if _policy().to_lower()!=row.visibility:return
 if row.world!="egregore."+str(ship.region_session.sector):
  var sector=int(row.world.get_slice(".",1))
  var id=ship.flight.Regions.GATE_CONTACT[sector]
  if ship.flight.avionics.navigate_to(id):
   queued=row;latest=desk.t("Route plotted. Join automatically on arrival in %s.")%ship.flight.Regions.NAMES[sector]
  else:latest="This region cannot be reached right now."
 elif session.request_seat(row.ticket,row.world,row.visibility):latest="Joining world…"
 else:
  queued=row;latest=desk.t("Connecting to %s…")%desk.t(row.visibility.capitalize())
 redraw()

func _joined(reason:String):
 latest=ERRORS.get(reason,"Could not join the world.") if reason else "Joined the same world"
 if visible:redraw()
 else:ship.notify(desk.t(latest))
 directory.refresh()

func _process(_dt):
 if visible and Time.get_ticks_msec()>=refresh_at:
  refresh_at=Time.get_ticks_msec()+500;redraw()
 if not queued:return
 if queued.visibility!=_policy().to_lower() or not _current_offer(queued):
  queued={};latest="World invitation no longer active.";return
 var session=ship.region_session.link
 if session.world==queued.world and session.visibility==queued.visibility and session.admitted and not session.releasing:
  var request=queued;queued={};join_world(request)
