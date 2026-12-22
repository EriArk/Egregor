# SPDX-License-Identifier: GPL-3.0-or-later
extends Marker3D
## Attach a catalogue key at the point a surveyor should aim at.
const GROUP=&"field_scan_targets"
var key:String
var observation:=""
var surface:Node3D

static func attach(parent:Node3D,identity:String,at:=Vector3.ZERO,body:Node3D=null):
 var marker:=new()
 marker.key=identity;marker.position=at;marker.surface=body
 parent.add_child(marker);marker.add_to_group(GROUP)
 return marker
