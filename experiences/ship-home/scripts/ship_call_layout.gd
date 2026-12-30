# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Share the two existing radio strips. Keep each data field intact where
## possible and leave short replies and the missile warning at normal size.
var lines:=PackedStringArray()
var px:=19
var _message:=""
var _font:Font
var _width:=0

func set_message(value:String,face:Font,width:int)->void:
	if value==_message and _font==face and _width==width:return
	_message=value
	_font=face
	_width=width
	px=19
	lines=PackedStringArray([value])
	if measure(value)<=width:return
	# A reply consists of a spoken line followed by the same fields that
	# appear in the ship log. Prefer the nearest complete field boundary.
	var split:=break_at(value," · ")
	if split==0 or measure(value.left(split))>width or measure(value.substr(split).strip_edges().trim_prefix("· "))>width:
		split=break_at(value," ")
	if split>0:
		lines=PackedStringArray([value.left(split).strip_edges(),value.substr(split).strip_edges().trim_prefix("· ")])
		px=18 if width>600 else 16
	while px>10 and (measure(lines[0])>width or (lines.size()==2 and measure(lines[1])>width)):
		px-=1

func measure(value:String)->float:
	return _font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

func break_at(value:String,delimiter:String)->int:
	var best:=0
	var score:=INF
	var at:=value.find(delimiter)
	while at>=0:
		var tail:=value.substr(at+delimiter.length())
		var head:=value.left(at)
		if not tail.is_empty() and not head.is_empty() and not head.ends_with("·"):
			var peak:=maxf(measure(head),measure(tail))
			if peak<score:
				best=at
				score=peak
		at=value.find(delimiter,at+delimiter.length())
	return best
