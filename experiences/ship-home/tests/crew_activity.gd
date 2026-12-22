# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
## Optional visual checks consume two locally resolved SDK descriptors.
func run():
 h=load("res://main.tscn").instantiate();root.add_child(h)
 var client=h.avatar_client
 client.unavailable.disconnect(h._identity_lost);client.disconnect_host()
 h.store.directory="user://test-activity-"+str(Time.get_ticks_usec())
 h._load_profile("crew-activity");h._pause(false);await frames(5)
 var b=h.crew.bridge
 var db=b.visitors
 var a=b.activity.capture(h,0.)
 check(b.Activity.valid(a),"Activity accepted")
 for i in a.size():
  var invalid=a.duplicate()
  invalid[i]=100000
  check(not b.Activity.valid(invalid),"Reject illegal field %d"%i)
 check(not db.public_recipe({"glb":"/file"}) and not db.public_recipe({"schema":1,"packRevision":"a".repeat(64),"appearance":{"object":[]}}),"Reject foreign descriptor")
 check(not b.field.valid([1,32,[0]]) and not b.field.accepts([1,10,5,0,1]),"Bound survey input")
 var traversal:=[]
 for move in b.Activity.Parkour.GAITS:
  h.walker.motor.gait=move;h.walker.parkour.phase=.73
  h.walker.parkour.side=-1. if move in ["wall_run","wall_kick"] else 0.
  var state=b.activity.capture(h,0.)
  check(b.Activity.valid(state) and state.size()==16 and state[14]==73,"Compact "+move)
  check(state[13]==-1-b.Activity.Parkour.GAITS.find(move),"Encode "+move)
  check(b.Activity.movement(state)==move,"Decode "+move)
  traversal.append(state)
 h.walker.stop_maneuvers()
 var peer="one"
 b.net.members[peer]="Pilot"
 db._spawn(peer,false)
 var actor=db.actors[peer]
 check(actor.body==null and actor.root.get_child_count()==1,"Only a name until a verified avatar arrives")
 var fixtures=OS.get_environment("WORLD_AVATARS_DIR")
 if fixtures:
  client.set_process(false);client.active=true;client.recipe_supported=true
  for i in 2:
   var d=JSON.parse_string(FileAccess.get_file_as_string(fixtures+"/p"+str(i)+".json"))
   b.details[peer]={"recipe":d.recipe}
   db.retry_at=0;actor.retry=0;db._appearance(peer,actor)
   if i==0:
    client._packet({"id":str(client.serial),"error":{"code":"avatar_busy"}})
    check(actor.recipe.is_empty() and not actor.body,"Failed load stays retryable")
    db.retry_at=0;actor.retry=0;db._appearance(peer,actor)
   client._packet({"id":str(client.serial),"result":{"avatar":d}})
   check(actor.body!=null and actor.recipe==d.recipe,"Apply verified crew appearance")
   if not actor.body:quit(2);return
   var idle=b.Activity.EMPTY.duplicate()
   db._animate(actor,0,0.,.05,false,idle)
   actor.transfer.capture(actor.body,actor.motion)
   actor.change_seat=true
   db._animate(actor,4,0.,.1,false,idle)
   check(actor.transfer.active and actor.motion.current=="Sitting_Enter","Remote sit starts before idle")
   for j in 8:db._animate(actor,4,0.,.1,false,idle)
   check(not actor.transfer.active and actor.motion.current=="Sitting_Idle","Remote reaches seat")
   actor.transfer.capture(actor.body,actor.motion)
   actor.change_seat=true
   db._animate(actor,0,0.,.1,false,idle)
   check(actor.motion.current=="Sitting_Exit","Remote stand")
   idle[0]=b.Activity.GAITS.find("sprint")
   db._animate(actor,0,7.4,.05,false,idle)
   check(actor.motion.current=="Sprint" and not actor.transfer.active,"Remote sprint cancels stand")
   db._animate(actor,1,0.,.1,false,a)
   db._animate(actor,2,0.,.1,false,a)
   for slot in b.Activity.Kit.ITEMS.size():
    a[2]=slot
    for j in 10:db._animate(actor,0,1.25,.05,false,a)
    check(actor.gear.definition==b.Activity.Kit.ITEMS[slot],"Remote equipment %d"%slot)
   for state in traversal:
    state[2]=1
    for j in 5:db._animate(actor,0,4.35,.025,true,state)
    check(actor.motion.current==("Jog_Fwd" if b.Activity.movement(state)=="wall_run" else "Jump"),"Remote traversal clip")
    check(not actor.gear.equipped_model().is_visible_in_tree(),"Free hands for remote grip")
   var restored=b.Activity.EMPTY.duplicate()
   restored[2]=1
   db._animate(actor,0,0.,.05,false,restored)
   check(actor.gear.equipped_model().is_visible_in_tree(),"Resume remote device")
   var rod=b.Activity.EMPTY.duplicate()
   rod[3]=1
   rod.append_array([1,-1,0,80,60,0,-10,610])
   check(b.Activity.valid(rod),"Fishing pose allowed")
   db._animate(actor,0,0.,.05,false,rod)
   check(actor.bob.visible and actor.line.visible,"Fishing float and line")
   rod[17]=1
   db._animate(actor,0,0.,.05,false,rod)
   check(actor.fish!=null and not actor.bob.visible,"Catch replaces float")
   for event in range(1,b.Activity.EVENTS.size()):
    a[8]=event;a[9]=event;a[12]=120
    db._animate(actor,0,0,.05,false,a)
    check(actor.serial==event,"Play event %d"%event)
   a=b.Activity.EMPTY.duplicate()
   for gait in b.Activity.GAITS.size():
    a[0]=gait
    db._animate(actor,0,2.,.05,gait>=7,a)
   await frames(3)
  client.disconnect_host()
 db.clear();h.queue_free();await process_frame
 print("CREW ACTIVITY: ","PASS" if errors.is_empty() else str(errors))
 quit(0 if errors.is_empty() else 1)
