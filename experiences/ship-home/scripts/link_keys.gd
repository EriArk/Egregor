# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Compact pad composer. The preview is the actual draft. Done never sends it.
signal finished
const Deck=preload("world_paper.gd")
const L=preload("game_language.gd")
const LETTERS=["qwertyuiop-asdfghjkl;'zxcvbnm,.?!","йцукенгшщзхфывапролджэячсмитьбюёъ","1234567890+@#$%&*()=_:/!?.,-;'\"~^"]
var page:=0
var shift:=false
var cursor:=0
var field:LineEdit

func _ready():
 size=Vector2(568,185);hide()
 for i in 38:
  var b:=Button.new()
  b.focus_mode=FOCUS_NONE;b.add_theme_font_size_override("font_size",19)
  b.position=Vector2(51.5*(i%11),i/11*46) if i<33 else Vector2(113*(i-33),138)
  b.size=Vector2(48 if i<33 else 108,42)
  add_child(b);Deck.button(b,"",Deck.AQUA,2)
  b.pressed.connect(press.bind(i))
 refresh()

func refresh():
 for i in get_child_count():
  var b:=get_child(i) as Button
  b.text=LETTERS[page][i] if i<33 else L.t(["RU" if page==0 else ("123" if page==1 else "EN"),"Shift","Space","Erase","Done"][i-33],"companion")
  if shift and i<33:b.text=b.text.to_upper()
  Deck.selection(b,cursor==i or (i==34 and shift),Deck.HEAD)
  var font_size:=19
  while font_size>14 and Deck.face().get_string_size(b.text,0,-1,font_size).x>b.size.x-6.:font_size-=1
  b.add_theme_font_size_override("font_size",font_size)

func show_keys():
 show();cursor=0;refresh()
 get_viewport().gui_release_focus()
 field.caret_column=field.text.length()

func press(i:int):
 match i:
  33:page=(page+1)%3
  34:shift=not shift
  35:field.insert_text_at_caret(" ")
  36:field.delete_char_at_caret()
  37:hide();finished.emit()
  _:field.insert_text_at_caret(get_child(i).text);shift=false
 refresh()

func handle(e:InputEvent):
 var width=11 if cursor<33 else 5
 if e.is_action_pressed("ui_cancel") or e.is_action_pressed("cancel_ship"):press(37)
 elif e.is_action_pressed("ui_accept"):press(cursor)
 elif e.is_action_pressed("ui_left",true):cursor=cursor-cursor%width+posmod(cursor%width-1,width) if width==11 else 33+posmod(cursor-34,5)
 elif e.is_action_pressed("ui_right",true):cursor=cursor-cursor%width+posmod(cursor%width+1,width) if width==11 else 33+posmod(cursor-32,5)
 elif e.is_action_pressed("ui_up",true):cursor=22+2*(cursor-33) if cursor>=33 else (cursor-11 if cursor>=11 else 33+mini(4,cursor/2))
 elif e.is_action_pressed("ui_down",true):cursor=2*(cursor-33) if cursor>=33 else (cursor+11 if cursor<22 else 33+mini(4,(cursor-22)/2))
 elif e is InputEventJoypadButton and e.pressed:
  if e.button_index==JOY_BUTTON_X:press(36)
  elif e.button_index==JOY_BUTTON_Y:press(35)
  elif e.button_index==JOY_BUTTON_RIGHT_SHOULDER:press(33)
 refresh()
