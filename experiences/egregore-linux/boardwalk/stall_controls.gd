# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local focus routes for the native controls in a single open counter.
## MenuPad owns layout, stick repeat, pointer capture and the two face keys.
const Words=preload("res://scripts/game_language.gd")

# Translate the pinned plaza captions here, alongside the other boardwalk text.
const PLAZA_COPY := {
 "5 shots · Knock down 3 different toys to keep the third.": "You get 5 shots. Knock down 3 different toys and the third is yours.",
 "3 rings · Land on a peg for 1, 2 or 3 points.": "You’ve got 3 rings. Each peg is worth 1, 2 or 3 points.",
 "Two players share one controller for three holes.": "Two players, three holes. Pass the controller back and forth.",
 "One ticket per player for the three-hole cup.": "Each player needs one ticket for all three holes.",
 "Local pair shares a controller. For online play, open a two-player Pocket Golf lobby.": "Playing side by side? Share one controller. For online play, open a Pocket Golf lobby for two.",
 "Build a home together or join your crew.\nOne clan per account.": "Build a home with your clan or join friends by invitation.\nOne clan per account.",
 "Clan name    ·    choose a permanent site": "Name your clan    ·    You can’t change the site later",
 "Make this person owner? You become a builder.": "Transfer ownership to this member? You’ll become a builder.",
 "Leave this clan and lose access to this space?": "Leave the clan? You’ll lose access to this space.",
 "Choose a member to manage access.": "Choose whose permissions to change.",
 "Donation is permanent. Everyone shares this stock.": "The clan shares these supplies. You can’t take them back.",
 "Stall rentals are not open on this island yet.": "You can’t rent a stall on this island yet.",
 "Server unavailable. Availability and balances cannot be confirmed.": "Server unavailable. We can’t verify availability or balances.",
 "Valid for 15 minutes. A new code replaces this one.": "Valid for 15 minutes. Requesting a new code cancels this one.",
 "Manage members, build and fund projects.": "Can manage members, build and fund projects from clan stores.",
 "Build and fund projects.": "Can build and fund projects from clan stores.",
 "Visit and contribute resources.": "Can visit and add supplies to clan storage.",
 "Choose a site to manage its bridge.": "Choose a site to build or remove a bridge.",
 "Choose a connected site to travel.": "Pick a site with a bridge to go straight there.",
 "Changing style keeps your buildings.": "Change the look of the site. Your buildings stay put.",
 "Connect a bridge and a 24 m building area.": "Connect the bridge to open a building plot 24 m across.",
 "Choose a resource and quantity to donate.": "What will you put in clan storage? Pick a resource and amount.",
 "Collect ore or plants on Egregore islands first.": "Bring back some ore or plants from the islands of Egregore first.",
 "Online registration needs a festival-enabled OctoFox OS host.": "To sign up online, your OctoFox OS host must support the festival.",
}

static func t(source:String)->String:
 return Words.t(str(PLAZA_COPY.get(source, source)),"stalls-paper")

static func direction(e:InputEvent)->Vector2i:
 if not (e is InputEventKey or e is InputEventJoypadButton):return Vector2i.ZERO
 return Vector2i(int(e.is_action_pressed("ui_right",true))-int(e.is_action_pressed("ui_left",true)),
  int(e.is_action_pressed("ui_down",true))-int(e.is_action_pressed("ui_up",true)))

static func available(b:Control)->bool:
 return is_instance_valid(b) and b.is_visible_in_tree() and b.focus_mode!=Control.FOCUS_NONE and not (b is BaseButton and b.disabled)

static func buttons(parent:Node)->Array[Button]:
 var result:Array[Button]=[]
 for node in parent.find_children("*","Button",true,false):
  var b:=node as Button
  if available(b):result.append(b)
 return result

static func focus(b:Control):
 if not available(b):return
 b.grab_focus()
 # A rebuild can change the size of a scroll page after focus_entered.
 var p:=b.get_parent_control()
 while p:
  if p is ScrollContainer:p.ensure_control_visible(b)
  p=p.get_parent_control()

static func step(row:Array,current:Control,delta:int):
 if row.is_empty():return
 var index:=row.find(current)
 focus(row[clampi(index+delta,0,row.size()-1)] if index>=0 else row[0])

static func grid_index(index:int,columns:int,count:int,d:Vector2i)->int:
 if d.y:
  var start:=index-index%columns+d.y*columns
  if start<0 or start>=count:return -1
  return mini(start+index%columns,count-1)
 var next:=index+d.x
 if next<0 or next>=count or next/columns!=index/columns:return -1
 return next
