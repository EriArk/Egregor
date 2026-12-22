# SPDX-License-Identifier: GPL-3.0-or-later
extends "terminal_cards.gd"
## The in-game radio must work without revealing a job, starting tracking
## on lock, exposing an undiscovered visitor, or leaving a loop playing.
var pc
var tuner

func channel(kind:String)->Dictionary:
 for row in tuner.band.channels:
  if row.kind==kind:return row
 check(false,"Missing "+kind)
 quit(1)
 return {}

func mouse(at:Vector2,button:=MOUSE_BUTTON_LEFT):
 for down in [true,false]:
  var event:=InputEventMouseButton.new()
  event.position=tuner.get_global_transform()*at
  event.global_position=event.position
  event.pressed=down;event.button_index=button
  root.push_input(event,true)

func keypress(code:Key,fine:=false):
 for down in [true,false]:
  var k:=InputEventKey.new()
  k.keycode=code;k.physical_keycode=code;k.pressed=down;k.shift_pressed=fine
  root.push_input(k,true)

func trim_with_pad():
 var filters=tuner.filters
 for i in 3:
  if filters.mode==filters.target_mode:break
  press(JOY_BUTTON_B)
 for i in 26:
  if absf(filters.error().x)<=1.:break
  press(JOY_BUTTON_DPAD_LEFT if filters.error().x>0 else JOY_BUTTON_DPAD_RIGHT)
 for i in 31:
  if absf(filters.error().y)<=3.:break
  press(JOY_BUTTON_DPAD_DOWN if filters.error().y>0 else JOY_BUTTON_DPAD_UP)
 check(filters.efficiency()>.92,"Filter match with controller alone")

func panel_at(point:Vector2)->Vector2:
 return point+Vector2.DOWN*(tuner.size.y-400.)*.5

func touch_dial(i:int,down:bool):
 var e:=InputEventScreenTouch.new()
 e.index=i;e.pressed=down
 e.position=tuner.get_global_transform()*panel_at(tuner.filters.CENTRES[i])
 root.push_input(e,true)

func run():
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 ship.store.directory="user://receiver-"+str(Time.get_ticks_usec())
 ship._load_profile("operator");await frames(7);ship._pause(false);ship.training.dismiss_intro()
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 var f=ship.flight
 f.reset(0);ship.store.berth=0
 var a=f.avionics
 var w=a.world
 pc=ship.computer;tuner=pc.receiver.tuner
 pc.open(pc.SIGNALS,0)
 var before:int=a.target
 var port:=channel("station")
 check(pc.items.size()==1 and w.calls.heard.is_empty(),"No quest cards on entry")
 await frame("radio-search")
 check(tuner.band.channels.size()>=2 and tuner.sound.hiss.playing,"Local band with static")
 var search=tuner.search
 var freq:float=tuner.mhz
 keypress(KEY_RIGHT,true)
 check(is_equal_approx(tuner.mhz,freq+.05),"Fine key")
 mouse(panel_at(search.CENTRES[0]),MOUSE_BUTTON_WHEEL_DOWN)
 check(is_equal_approx(tuner.mhz,freq-.05),"Mouse wheel")
 mouse(panel_at(search.CENTRES[1]),MOUSE_BUTTON_WHEEL_UP)
 check(is_equal_approx(search.position.y,.9),"Elevation wheel")
 var start:Vector2=search.position
 search.steer(Vector2(.18,-.18),.05,{})
 check(search.position==start,"Ignore resting sticks")
 search.steer(Vector2(1.,-1.),.05,{})
 check(search.position.x>start.x and search.position.y<start.y,"Both axes steer independently")
 var analog:=InputEventJoypadMotion.new()
 analog.axis=JOY_AXIS_TRIGGER_RIGHT;analog.axis_value=.9
 root.push_input(analog,true)
 var before_trim:float=tuner.mhz
 tuner._process(.06)
 check(tuner.mhz>before_trim and tuner.mhz<before_trim+.1,"Right trigger trims upward")
 analog.axis_value=0.;root.push_input(analog,true)
 analog.axis=JOY_AXIS_TRIGGER_LEFT;analog.axis_value=.9;root.push_input(analog,true)
 tuner._process(.06)
 check(is_equal_approx(tuner.mhz,before_trim),"Left trigger trims downward")
 analog.axis_value=0.;root.push_input(analog,true)
 check(search.triggers==Vector2.ZERO,"Release stops fine tuning")
 for i in 2:
  var point:=InputEventScreenTouch.new()
  point.index=i;point.pressed=true
  point.position=tuner.get_global_transform()*panel_at(search.CENTRES[i])
  root.push_input(point,true)
 check(search.grips.size()==2,"Both search knobs are touch targets")
 for i in 2:
  var drag_event:=InputEventScreenDrag.new()
  drag_event.index=i
  drag_event.position=tuner.get_global_transform()*panel_at(search.CENTRES[i]+Vector2.RIGHT*15)
  root.push_input(drag_event,true)
  var point:=InputEventScreenTouch.new()
  point.index=i;point.pressed=false;point.position=drag_event.position
  root.push_input(point,true)
 check(search.grips.is_empty() and search.position.y>start.y-4.,"Release both dials")
 search.position=Vector2(port.mhz,port.elevation)
 for i in 50:tuner._process(.09)
 check(tuner.decoding=="" and not tuner.sound.voice.playing,"Dial alignment never bypasses the scan")
 click_item(tuner.scan_button)
 check(search.age==0. and tuner.sound.pulse.playing and tuner.scan_button.disabled,"Physical button triggers a single ping")
 var ping_clip:AudioStreamWAV=tuner.sound.pulse.stream
 check(ping_clip.loop_mode==AudioStreamWAV.LOOP_DISABLED and ping_clip.data.size()==24000 and ping_clip.data.decode_s16(0)==0 and ping_clip.data.decode_s16(23998)==0,"Clean non-looping pulse")
 tuner._process(.45)
 press(JOY_BUTTON_B)
 check(search.age==.45 and not search.revealed(port),"No bearings or second ping during wave")
 await frame("radio-pulse")
 search.position.y=port.elevation+16.
 for i in 49:tuner._process(.09)
 check(search.revealed(port) and search.proximity(port)==0. and tuner.decoding=="","Frequency alone cannot lock")
 var drift:Vector2=search.offset(port)
 search.position.y=port.elevation
 for i in 12:tuner._process(.09)
 check(search.offset(port)!=drift and search.elapsed>1. and tuner.decoding=="","Partial capture")
 search.position.y+=6.;tuner._process(.09)
 check(search.elapsed==0.,"Leaving the circle interrupts continuous capture")
 search.position.y=port.elevation
 for i in 27:tuner._process(.09)
 var filters=tuner.filters
 check(tuner.decoding==port.key and tuner.locked=="" and pc.visible,"Capture opens fine tuning")
 var signature:Vector2=filters.target
 var mode:int=filters.target_mode
 tuner.advance_decode(20.)
 check(tuner.elapsed==0. and tuner.locked=="","No passive lock")
 press(JOY_BUTTON_A)
 check(pc.visible and tuner.decoding=="" and tuner.ready_to_lock(),"Cancel fine tuning to same peak")
 press(JOY_BUTTON_B)
 for i in 44:tuner._process(.09)
 filters=tuner.filters
 check(tuner.decoding==port.key and filters.target==signature and filters.target_mode==mode,"Stable carrier on reacquisition")
 filters.steer(Vector2(.18,-.18),.06)
 check(filters.setting==Vector2.ZERO,"Both analog controls ignore stick drift")
 filters.steer(Vector2(1.,-1.),.05)
 check(filters.setting.x>2. and filters.setting.y>350.,"Two sticks move the filters independently")
 filters.adjust(-filters.setting)
 mouse(panel_at(filters.selector(mode).get_center()))
 mouse(panel_at(filters.CENTRES[0]),MOUSE_BUTTON_WHEEL_UP)
 mouse(panel_at(filters.CENTRES[1]),MOUSE_BUTTON_WHEEL_DOWN)
 check(filters.setting==Vector2(2,354) and filters.mode==mode,"Separate frequency and angle scroll targets")
 keypress(KEY_LEFT,true);keypress(KEY_UP,true)
 check(filters.setting==Vector2(1.5,355),"Keyboard trim")
 for i in 2:touch_dial(i,true)
 for i in 2:
  var drag_event:=InputEventScreenDrag.new()
  drag_event.index=i
  drag_event.position=tuner.get_global_transform()*panel_at(filters.CENTRES[i]+Vector2.RIGHT*15)
  root.push_input(drag_event,true)
 for i in 2:touch_dial(i,false)
 check(filters.grips.is_empty() and filters.setting.x>4 and filters.setting.y<12,"Two fingers on independent dials")
 filters.adjust(-filters.error())
 tuner.advance_decode(3.)
 check(tuner.locked==port.key and pc.action.text=="Set course" and a.target==before,"Inspect only")
 await frame("radio-port")
 press(JOY_BUTTON_A)
 check(tuner.locked.is_empty() and pc.visible,"Back to dial")
 var ship_channel:=channel("ship")
 search.position=Vector2(ship_channel.mhz-.1,ship_channel.elevation-.9)
 press(JOY_BUTTON_DPAD_UP)
 press(JOY_BUTTON_DPAD_RIGHT)
 check(tuner.ready_to_lock() and is_equal_approx(search.position.y,ship_channel.elevation),"D-pad steps")
 press(JOY_BUTTON_B)
 for i in 44:tuner._process(.09)
 trim_with_pad();tuner.advance_decode(3.)
 check(tuner.locked==ship_channel.key and w.calls.heard.is_empty(),"Decode trader, no assignment")
 await frame("radio-merchant")
 press(JOY_BUTTON_B)
 check(a.target==ship_channel.source,"Explicit course")
 a.enabled[2]=false;pc.refresh()
 check(not tuner.sound.hiss.playing and not tuner.sound.voice.playing and not pc.action.visible,"No reception without power")
 a.enabled[2]=true;pc.refresh()
 var request:=channel("request")
 preload("receiver_capture.gd").centre(tuner,request)
 check(tuner.decoding==request.key,"Acquired before jump")
 a.transit=1.
 tuner._process(.32)
 check(tuner.decoding=="" and w.calls.heard.is_empty() and w.orbital.job.is_empty(),"Lost carrier during confirmation")
 a.transit=0.;pc.refresh()
 preload("receiver_capture.gd").centre(tuner,request)
 filters=tuner.filters
 check(tuner.decoding==request.key and w.calls.heard.is_empty() and not pc.action.visible,"No quest before decode")
 await frame("radio-filters")
 filters.mode=(filters.target_mode+1)%3
 filters.adjust(-filters.error())
 tuner.advance_decode(10.);tuner.update_display()
 var hiss:float=tuner.sound.hiss.volume_db
 check(tuner.elapsed==0. and w.calls.heard.is_empty(),"Wrong polarity blocks a perfect offset and angle")
 press(JOY_BUTTON_B);press(JOY_BUTTON_B)
 check(filters.mode==filters.target_mode and filters.efficiency()==1. and tuner.sound.hiss.volume_db<hiss,"Clear reception after polarity change")
 filters.adjust(Vector2(filters.width.x*.2,0.))
 tuner.advance_decode(.5)
 var received:float=tuner.elapsed
 check(received>0 and received<.5,"Partial match receives at reduced speed")
 filters.adjust(Vector2(0.,-65.))
 tuner.advance_decode(10.)
 check(tuner.elapsed==received and w.calls.heard.is_empty(),"Retuning holds progress without awarding a mission")
 await frame("radio-fade")
 trim_with_pad()
 tuner.advance_decode(filters.duration*.45);await frame("radio-decode")
 tuner.advance_decode(filters.duration)
 check(tuner.showing_complete and filters.complete() and not pc.action.visible and not pc.receiver.reviewing(),"Visible download completion before decision")
 pc.ticket_second=-1;pc.update_dispatch()
 press(JOY_BUTTON_B)
 check(w.orbital.job.is_empty() and tuner.showing_complete,"Filter input and refresh never accept the offer")
 await frame("radio-downloaded")
 if tuner.showing_complete:tuner._process(1.)
 check(pc.receiver.reviewing() and pc.action.text=="Accept" and w.orbital.job.is_empty(),"Lock only")
 check(not tuner.sound.hiss.playing and not tuner.sound.voice.playing,"No continuing audio")
 await frame("radio-offer")
 press(JOY_BUTTON_RIGHT_SHOULDER)
 check(pc.receiver.scanning() and tuner.sound.hiss.playing,"Shoulder to tuner")
 await frame("radio-band")
 press(JOY_BUTTON_LEFT_SHOULDER)
 check(pc.receiver.reviewing() and pc.action.text=="Accept","Shoulder to captured offer")
 var saved:Dictionary=w.snapshot()
 click_item(pc.receiver.ticket.later_button)
 check(pc.receiver.scanning() and w.orbital.job.is_empty() and w.calls.inbox(w).size()==1,"Mouse saves for later")
 check(tuner.memory.visible and not pc.receiver.buttons.any(func(b):return b.visible) and not pc.receiver.arrows.any(func(b):return b.visible),"No old channel strip or invisible hit targets")
 click_item(tuner.memory)
 check(pc.receiver.reviewing() and not tuner.visible,"Reopen saved call from the panel")
 click_item(pc.action)
 check(pc.page==pc.SIGNALS and pc.receiver.scanning() and w.orbital.job.get("id")==request.key,"Mouse accepts exact decoded quest")
 w.restore(saved)
 pc.close()
 f.reset(2);ship.store.berth=2
 f.mode=f.Mode.FLYING
 f.location=a.position_of(a.Regions.BEACON)+Vector3.UP*500
 pc.open(pc.SIGNALS,0)
 pc.select(pc.items.size()-1)
 var visitor:=channel("visitor")
 preload("receiver_capture.gd").centre(tuner,visitor);trim_with_pad();tuner.advance_decode(3.)
 check(tuner.locked==visitor.key,"Visitor lock requires adjustment")
 check(not w.lumi and not str(tuner.Band.readout(a,visitor)).contains("Lumi"),"No optical unlock or name leak")
 await frame("radio-mystery")
 f.location=a.position_of(a.Regions.VEIL_RAY)
 tuner.resample()
 var creature:=channel("fauna")
 preload("receiver_capture.gd").centre(tuner,creature);trim_with_pad();tuner.advance_decode(3.)
 check(tuner.locked==creature.key,"Creature lock")
 check(tuner.sound.voice.playing and tuner.sound.current=="fauna","Field creature audio")
 await frame("radio-ray")
 pc.close()
 check(not tuner.sound.voice.playing and not tuner.sound.hiss.playing,"Close mutes receiver")
 var clips:={}
 for tone in ["noise","station","ship","rescue","hostile","fauna","echo","visitor","power","assay","recorder"]:
  var clip:AudioStreamWAV=tuner.sound.loop(a,tone)
  check(clip.get_length()>=1. and clip.loop_end==clip.data.size()/2,"Loop points "+tone)
  var samples:=clip.data
  var peak:=0
  for i in range(0,samples.size(),8):peak=maxi(peak,absi(samples.decode_s16(i)))
  check(peak>2000 and peak<32767 and not clips.has(hash(samples)),"Audible and distinct "+tone)
  clips[hash(samples)]=tone
 print("RADIO TUNER: ","PASS" if failures.is_empty() else failures)
 quit(int(not failures.is_empty()))
