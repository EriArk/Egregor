# SPDX-License-Identifier: GPL-3.0-or-later
extends "instrument_panel.gd"
const Band=preload("radio_band.gd")
const H=preload("instrument_hardware.gd")
const Type=preload("station_paper.gd")
const DIAL=Vector2(964,205)
const SCREEN=Rect2(47,50,709,249)
const TINT=Color("79f8da")
const BRASS=Color("f4cd89")
var pc
var band:=Band.new()
var sound:=preload("radio_sound.gd").new()
var mhz:=96.0
var picked:Dictionary={}
const DECODE_SECONDS:=1.35
var decoding:=""
var elapsed:=0.
var locked:=""
var drag:=""
var grip:=Vector2.ZERO
var clock:=0.
var refresh_in:=0.
var repaint:=0.
var key_shift:=0
var pressure:=Vector2.ZERO
var last_pad:=false
var settle:=0.
var tuned_key:=""

func setup(computer):
 pc=computer
 add_child(sound)
 hide()
 visibility_changed.connect(stop_if_hidden)

func stop_if_hidden():
 if not is_visible_in_tree():silence()

func silence():
 sound.silence()
 decoding="";elapsed=0.;settle=0.;tuned_key=""
 key_shift=0;pressure=Vector2.ZERO;drag="";locked=""

func present():
 var extra:=0 if pc.items.size()>1 else 96
 position=Vector2(60,92)
 size=Vector2(1160,400+extra)
 show()
 resample()
 update_display()

func resample():
 band.sample(pc.ship.flight.avionics)
 refresh_in=.4
 picked=band.closest(mhz)
 if picked.get("key")!=tuned_key:tuned_key=""
 if decoding!="" and (picked.get("key")!=decoding or not ready_to_lock()):
  decoding="";pc.notice.text="Signal lost. Tune again."
 if locked!="" and picked.get("key")!=locked:
  locked="";pc.notice.text="Signal lost. Tune again."

func ready_to_lock()->bool:
 return Band.aligned(mhz,picked)

func update_display():
 var a=pc.ship.flight.avionics
 var ready:=ready_to_lock() and decoding=="" and tuned_key==""
 pc.action.visible=ready
 pc.action.disabled=not ready
 pc.action.text="Set course" if locked!="" else "Decode" if picked.get("kind")=="request" else "Lock signal"
 sound.mix(a,picked,Band.quality(mhz,picked))
 queue_redraw()

func turn_to(value:float):
 if not pc.ship.flight.avionics.enabled[2] or pc.ship.flight.avionics.transit>0:return
 mhz=clampf(value,Band.LOW,Band.HIGH)
 locked="";pc.notice.text=""
 picked=band.closest(mhz)
 if decoding!="" and (picked.get("key")!=decoding or not ready_to_lock()):decoding=""
 # A deliberate turn is required. Neither opening the receiver nor a
 # newly arriving signal starts a quest in the background.
 tuned_key=picked.key if ready_to_lock() and picked.kind=="request" else ""
 settle=0.
 update_display()

func release_lock():
 locked="";pc.notice.text="";update_display()

func activate():
 if decoding!="":return
 var key:String=picked.get("key","")
 resample()
 update_display()
 if not ready_to_lock() or key!=picked.key:
  pc.notice.text="Signal changed. Tune again.";return
 var a=pc.ship.flight.avionics
 if picked.kind=="request":
  tuned_key="";decoding=key;elapsed=0.;mhz=picked.mhz;pc.notice.text=""
  key_shift=0;pressure=Vector2.ZERO;drag=""
  update_display()
 elif locked=="":
  locked=key;mhz=picked.mhz;pc.notice.text="";update_display()
 else:
  var tracked:bool=a.navigate_to(picked.source)
  pc.notice.text="Course set  ·  "+Band.readout(a,picked)[0] if tracked else "Contact unavailable"

func advance_decode(delta:float):
 if decoding=="":return
 elapsed+=delta
 if elapsed<DECODE_SECONDS:return
 var key:=decoding
 var a=pc.ship.flight.avionics
 var calls=a.world.calls
 resample()
 if decoding!=key or not calls.decode(a,key):
  decoding="";pc.notice.text="Signal lost. Tune again.";update_display();return
 decoding=""
 if not pc.save_order():
  calls.heard.erase(str(a.sector))
  pc.notice.text="Could not save signal. Try again.";update_display();return
 pc.refresh()
 var index:int=pc.items.find_custom(func(row):return row.get("id_check")==key)
 if index>=0:pc.select(index)

func _process(delta:float):
 if not is_visible_in_tree() or pc.page!=pc.SIGNALS:return
 if pc.ship.paused or pc.ship.suspended_for_focus:
  sound.silence();key_shift=0;pressure=Vector2.ZERO;drag="";refresh_in=0.;return
 var a=pc.ship.flight.avionics
 clock+=delta
 refresh_in-=delta
 repaint-=delta
 var pad=pc.ship.prompts
 if not pad.gamepad or pad.active_pad<0:pressure=Vector2.ZERO
 if refresh_in<=0 or (not a.enabled[2] or a.transit>0) and not band.channels.is_empty():
  resample();update_display()
 var axis:=0.
 if pad.gamepad and pad.active_pad>=0:
  axis=Input.get_joy_axis(pad.active_pad,JOY_AXIS_LEFT_X)
  axis=signf(axis)*pow(maxf(0.,absf(axis)-.2)/.8,1.6)
 var speed:float=axis*9.+key_shift*6.+(pressure.y-pressure.x)*1.35
 if absf(speed)>.001:
  var brake:=.43 if absf(speed)>2. and not picked.is_empty() and absf(mhz-picked.mhz)<.39 else 1.
  turn_to(mhz+speed*brake*minf(delta,.06))
 if decoding!="":advance_decode(delta)
 elif tuned_key!="" and absf(speed)<.001 and drag=="":
  settle+=delta
  if settle>=.28:activate()
 if repaint<=0. or last_pad!=pad.gamepad:
  last_pad=pad.gamepad
  repaint=.05
  queue_redraw()

func input(event:InputEvent)->bool:
 if event is InputEventJoypadMotion:
  if event.axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
   var i:=int(event.axis==JOY_AXIS_TRIGGER_RIGHT)
   pressure[i]=maxf(0.,event.axis_value-.12)/.88
   return true
  return event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]
 if event is InputEventKey and event.keycode in [KEY_LEFT,KEY_RIGHT]:
  if event.echo:return true
  var dir:=1 if event.keycode==KEY_RIGHT else -1
  if not event.pressed:
   if key_shift==dir:key_shift=0
  elif event.shift_pressed:turn_to(mhz+dir*.1)
  else:
   key_shift=dir
   turn_to(mhz+dir*.2)
  return true
 if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
  # MenuPad also delivers digital pulses while the analog stick is held.
  if event is InputEventJoypadButton and absf(Input.get_joy_axis(event.device,JOY_AXIS_LEFT_X))>.2:return true
  turn_to(mhz+(.2 if event.is_action_pressed("ui_right") else -.2));return true
 if (locked!="" or decoding!="") and (event.is_action_pressed("cancel_ship") or event.is_action_pressed("ui_cancel")):
  decoding="";tuned_key="";release_lock();return true
 return false

func pointer(event:InputEvent)->bool:
 var p:Vector2=get_global_transform_with_canvas().affine_inverse()*event.position
 p.y-=(size.y-400.)*.5
 if event is InputEventMouseButton or event is InputEventScreenTouch:
  if event is InputEventMouseButton:
   if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and Rect2(Vector2.ZERO,Vector2(1160,400)).has_point(p):
    if event.pressed:turn_to(mhz+(.1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -.1))
    return true
   if event.button_index!=MOUSE_BUTTON_LEFT:return false
  if not event.pressed:
   var used:=drag!=""
   drag="";return used
  if p.distance_to(DIAL)<132.:
   drag="dial";grip=p;return true
  if not SCREEN.has_point(p):return false
  var call:=signal_peak()
  if not call.is_empty() and absf(p.x-remap(call.mhz,Band.LOW,Band.HIGH,73.,730.))<18.:
   turn_to(call.mhz);return true
  drag="screen"
 if drag=="screen":turn_to(remap(p.x,73.,730.,Band.LOW,Band.HIGH))
 elif drag=="dial":
  var diff:=p-grip
  if grip.distance_to(DIAL)>38. and p.distance_to(DIAL)>38.:
   turn_to(mhz+(grip-DIAL).angle_to(p-DIAL)*4.1)
  else:turn_to(mhz+(diff.x-diff.y)*.035)
  grip=p
 else:return false
 return true

func label_at(p:Vector2,s:String,w:int,px:int,ink:Color,align:=HORIZONTAL_ALIGNMENT_LEFT):
 Type.print_at(self,p,s,w,px,ink,align,800)

func _draw():
 if not is_visible_in_tree():return
 var a=pc.ship.flight.avionics
 var online:bool=a.enabled[2] and a.transit<=0
 var dial_colour:=TINT if ready_to_lock() else BRASS
 var y:=(size.y-400.)*.5
 # Brushed metal, inset glass and physical controls stay in the console frame.
 H.bezel(self,Rect2(Vector2.ZERO,size),25,Color("76939a"))
 H.plate(self,Rect2(12,12,1136,size.y-24),16,Color("24404a"),Color("102831"))
 for x in [29.,1131.]:
  for sy in [30.,size.y-30.]:H.screw(self,Vector2(x,sy),x+sy)
 H.vents(self,Vector2(888,32),20)
 H.vents(self,Vector2(888,size.y-46),20)
 draw_set_transform(Vector2(0,y))
 var call:=signal_peak()
 var searching:=not call.is_empty() and locked=="" and decoding==""
 var on_call:=searching and Band.aligned(mhz,call)
 label_at(Vector2(59,35),"Incoming signal" if on_call else "Find the gold signal" if searching else "Radio scanner",455,23,BRASS)
 H.lamp(self,Vector2(578,28),TINT,online)
 label_at(Vector2(597,35),"Sensors online" if online else "No reception",159,18,S.INK)
 H.bezel(self,SCREEN,14,Color("587d82"))
 draw_set_transform(Vector2(0,y))
 if not online:
  label_at(Vector2(65,165),"Sensors offline" if not a.enabled[2] else "Jump in progress",674,32,S.INK,HORIZONTAL_ALIGNMENT_CENTER)
  label_at(Vector2(65,209),"Enable sensors at power distribution." if not a.enabled[2] else "Reception resumes on arrival.",674,20,S.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
 elif decoding!="":
  var fraction:=clampf(elapsed/DECODE_SECONDS,0.,1.)
  var signature:String={"rescue":"Emergency pulse","power":"Private channel","recorder":"Phase echo","assay":"Spectral trace"}[picked.tone]
  S.Icons.draw(self,"radio",Vector2(103,107),39,TINT)
  label_at(Vector2(141,117),signature,400,29,S.INK)
  label_at(Vector2(537,116),"%.1f MHz"%mhz,188,22,TINT,HORIZONTAL_ALIGNMENT_RIGHT)
  label_at(Vector2(85,181),"Decoding transmission",470,23,S.INK)
  label_at(Vector2(518,181),"%d %%"%roundi(100*fraction),192,23,TINT,HORIZONTAL_ALIGNMENT_RIGHT)
  H.meter(self,Rect2(85,201,625,13),fraction,48,TINT)
  waveform()
 elif locked!="":
  var message:=Band.readout(a,picked)
  S.Icons.draw(self,"radio",Vector2(103,107),39,TINT)
  label_at(Vector2(141,117),message[0],412,30,S.INK)
  label_at(Vector2(537,116),"%.1f MHz"%mhz,188,22,TINT,HORIZONTAL_ALIGNMENT_RIGHT)
  draw_line(Vector2(80,144),Vector2(726,144),S.LINE,2.)
  Type.lines(self,Rect2(83,157,625,82),message[1],22,S.INK,700)
  waveform()
 else:spectrum(dial_colour,call)
 var level:=Band.quality(mhz,picked)*float(picked.get("power",0.))
 H.meter(self,Rect2(59,320,377,15),level,36,TINT)
 var status:="Off air" if not online else "Locked" if locked!="" else "In tune" if ready_to_lock() else "Tuning" if level>=.01 else "Static"
 label_at(Vector2(465,335),status,141,20,dial_colour)
 label_at(Vector2(619,335),"%d %%"%roundi(level*100),123,20,S.INK,HORIZONTAL_ALIGNMENT_RIGHT)
 var pads=pc.ship.prompts
 var fine:String=pads.trigger(true)+" / "+pads.trigger(false) if pads.gamepad else "Wheel / Shift + arrows"
 var guide:="Left stick   ·   Tune       "+fine+"   ·   Fine" if pads.gamepad else "Drag or ← →   ·   Tune       "+fine+"   ·   Fine"
 if locked!="":guide="Turn the dial to keep listening to other frequencies."
 if pads.touch:guide="Drag the dial or touch a peak to tune in." if locked=="" else "Turn the dial to listen to another channel."
 if searching:
  guide="Left stick   ·   Tune to the gold marker" if pads.gamepad else "Click the gold peak or tune with the arrow keys."
  if pads.touch:guide="Tap the gold peak or turn the dial."
  if on_call:guide="Release the dial to receive the message." if tuned_key!="" else "Choose Decode to receive this call."
 elif decoding!="":guide="The message will open automatically."
 elif online and locked=="" and not ready_to_lock():guide="No new calls nearby. Tune in to listen to local traffic."
 if not online:guide=""
 label_at(Vector2(59,378),guide,705,19,S.MUTED)
 draw_line(Vector2(787,32),Vector2(787,368),Color("0b1e29"),2.)
 draw_line(Vector2(790,32),Vector2(790,368),Color("38535b"))
 knob(dial_colour,mhz)
 draw_set_transform(Vector2.ZERO)

func waveform():
 # The carrier has a real waveform. Show the next tenth of a second.
 var clip:=sound.voice.stream as AudioStreamWAV
 if not clip or not sound.voice.playing:return
 var samples:=clip.data
 var start:=int(sound.voice.get_playback_position()*clip.mix_rate)
 draw_line(Vector2(83,261),Vector2(708,261),Color(TINT,.25),1.)
 for i in 156:
  var value:=0
  for j in 8:
   var sample:=(start+i*8+j)%clip.loop_end
   value=maxi(value,absi(samples.decode_s16(sample*2)))
  var h:=maxf(.7,value/1024.)
  draw_line(Vector2(83+i*4,261-h),Vector2(83+i*4,261+h),TINT,2.)

func signal_peak()->Dictionary:
 for row in band.channels:
  if row.kind=="request":return row
 return {}

func spectrum(ink:Color,call:Dictionary):
 for i in 21:
  var x:=73.+i*32.85
  draw_line(Vector2(x,131),Vector2(x,250),Color(TINT,.1))
  draw_line(Vector2(x,250),Vector2(x,257 if i%2 else 261),Color(TINT,.62))
  if i%2==0:label_at(Vector2(x-22,281),str(88+i),44,16,S.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
 for i in 5:
  var y:=134.+i*29
  draw_line(Vector2(73,y),Vector2(730,y),Color(TINT,.11))
 label_at(Vector2(76,111),"%.1f"%mhz,161,45,S.INK)
 label_at(Vector2(222,107),"MHz",92,21,TINT)
 var tip:="Listen" if ready_to_lock() else "No local carriers" if band.channels.is_empty() else "Tune to a peak"
 if not call.is_empty():
  var aligned:=Band.aligned(mhz,call)
  tip="In tune" if aligned else "Turn right" if call.mhz>mhz else "Turn left"
  if not aligned:S.Icons.draw(self,"next" if call.mhz>mhz else "back",Vector2(697,98),31,BRASS)
  label_at(Vector2(320,105),tip,348,25,BRASS,HORIZONTAL_ALIGNMENT_RIGHT)
 else:label_at(Vector2(321,105),tip,406,22,ink,HORIZONTAL_ALIGNMENT_RIGHT)
 var trace:=PackedVector2Array()
 for i in 329:
  var x:=73.+657.*i/328.
  var f:=Band.LOW+20.*i/328.
  var amp:=0.
  for ch in band.channels:
   var q:=absf(ch.mhz-f)
   if q<1.1:amp=maxf(amp,ch.power*(.70*exp(-q*q*18.)+.3*exp(-q*q*3.)))
  var noise:=sin(x*.48+clock*6.)+cos(x*1.7-clock*5.)+sin(x*.071+clock*2.)
  var y:=237.-amp*95.+noise*(2.3+2.1*amp)
  trace.append(Vector2(x,y))
  draw_line(Vector2(x,y),Vector2(x,250),Color(TINT,.045+.18*amp),2.)
 draw_polyline(trace,Color(TINT,.11),7.,true)
 draw_polyline(trace,TINT,1.75,true)
 if not call.is_empty():
  var x:=remap(call.mhz,Band.LOW,Band.HIGH,73.,730.)
  var gold:=Color("ffcf69")
  var at:=Vector2(x,135)
  draw_rect(Rect2(x-11,141,22,109),Color(gold,.16))
  draw_line(at,Vector2(x,250),gold,2.)
  draw_circle(at,17.+sin(clock*4.)*3,Color(gold,.23),true,-1,true)
  draw_circle(at,13,gold,true,-1,true)
  S.Icons.draw(self,"radio",at,20,WELL)
 var needle:=remap(mhz,Band.LOW,Band.HIGH,73.,730.)
 var aligned:=Band.aligned(mhz,call)
 var top:=153 if aligned else 130
 var cursor:=TINT if aligned else S.INK
 draw_line(Vector2(needle,top),Vector2(needle,253),Color(cursor,.18),10.)
 draw_line(Vector2(needle,top),Vector2(needle,254),cursor,2.)
 if not aligned:
  draw_colored_polygon(PackedVector2Array([Vector2(needle-8,124),Vector2(needle+8,124),Vector2(needle,137)]),cursor)

func knob(ink:Color,frequency:float):
 var angle:=remap(frequency,Band.LOW,Band.HIGH,-PI*1.28,PI*.28)
 draw_arc(DIAL,129,-PI*1.28,PI*.28,96,Color("0d2129"),7.,true)
 draw_arc(DIAL,129,-PI*1.28,angle,96,ink,3.,true)
 for i in 61:
  var dir:=Vector2.from_angle(lerpf(-PI*1.28,PI*.28,i/60.))
  draw_line(DIAL+dir*112.,DIAL+dir*(124. if i%5==0 else 118.),ink if i%5==0 else H.STEEL,2.)
 draw_circle(DIAL+Vector2.DOWN*9.,105,Color("05111c"),true,-1,true)
 draw_circle(DIAL,105,Color("081b23"),true,-1,true)
 draw_circle(DIAL,99,Color("81492c"),true,-1,true)
 for i in 96:
  var v:=Vector2.from_angle(TAU*i/96.)
  draw_line(DIAL+v*90.,DIAL+v*98.,Color("edbd85").lerp(Color("854a30"),v.y*.46+.5),3.)
 H.plate(self,Rect2(DIAL-Vector2(91,91),Vector2(182,182)),91,Color("ffd7a4"),Color("ae6742"))
 H.plate(self,Rect2(DIAL-Vector2(85,85),Vector2(170,170)),85,Color("47616a"),Color("0d222f"))
 for radius in range(56,82,4):draw_arc(DIAL,radius,0,TAU,96,Color("152d36"),1.3,true)
 H.plate(self,Rect2(DIAL-Vector2(55,55),Vector2(110,110)),55,Color("102330"),Color("233c46"))
 S.Icons.draw(self,"radio",DIAL,46,ink)
 var d:=Vector2.from_angle(angle)
 draw_line(DIAL+d*62.,DIAL+d*104.,Color(ink,.20),14.,true)
 draw_line(DIAL+d*62.,DIAL+d*104.,ink,5.,true)
 label_at(Vector2(839,343),"TUNE",250,18,BRASS,HORIZONTAL_ALIGNMENT_CENTER)
